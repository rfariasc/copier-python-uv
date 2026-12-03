#!/usr/bin/env bash
# The hook revs in the template's pre-commit config are the versions the template pins
# (generated pyproject deps resolve under its exclude-newer date), but `pre-commit
# autoupdate` cannot read a .jinja file. So: render with every option on, autoupdate the
# rendered config, hold back any release under a week old with the rendered project's
# own `_hold-young-hooks`, and copy each repo's new rev back into the template line for
# that repo. The same recipe holds this repo's own hooks, and the shipped exclude-newer
# date moves to a week ago, so a new project starts with the same one-week rule.
set -euo pipefail
cd "$(dirname "$0")/.."

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT

opts=()  # every option on, the default-off ones too, so every shipped hook is rendered
# shellcheck disable=SC2207
for o in $(grep -oE '^include_[a-z0-9_]+' copier.yaml); do opts+=(-d "$o=true"); done
uvx copier copy -q --trust --defaults --vcs-ref HEAD "${opts[@]}" . "$root/r" 2>/dev/null
export GIT_AUTHOR_NAME=upgrade GIT_AUTHOR_EMAIL=upgrade@localhost
export GIT_COMMITTER_NAME=upgrade GIT_COMMITTER_EMAIL=upgrade@localhost
(
    cd "$root/r"
    git init -q && git add -A && git commit -q --no-verify -m render
    uvx pre-commit autoupdate >/dev/null
    just _hold-young-hooks
)
# this repo's own hooks, autoupdated by the caller: held to the same week
just --justfile "$root/r/justfile" --working-directory . _hold-young-hooks

template=$(ls template/*pre-commit-config.yaml*.jinja)
uv run --no-project python -I - "$root/r/.pre-commit-config.yaml" "$template" <<'EOF'
import re
import sys
from pathlib import Path

rendered, template = Path(sys.argv[1]), Path(sys.argv[2])


def revs(text: str) -> dict[str, str]:
    """Map each `- repo:` URL to the `rev:` that follows it."""
    out, repo = {}, None
    for line in text.splitlines():
        if m := re.match(r"\s*- repo: (\S+)", line):
            repo = m[1]
        elif (m := re.match(r"\s*rev: (\S+)", line)) and repo:
            out[repo] = m[1]
    return out


new = revs(rendered.read_text())
lines, repo = template.read_text().splitlines(keepends=True), None
for i, line in enumerate(lines):
    if m := re.match(r"\s*- repo: (\S+)", line):
        repo = m[1]
    elif (m := re.match(r"(\s*rev: )(\S+)", line)) and repo in new and m[2] != new[repo]:
        print(f"- {repo} {m[2]} -> {new[repo]} (template hook)")
        lines[i] = f"{m[1]}{new[repo]}\n"
template.write_text("".join(lines))
EOF

# the cutoff a new project's uv starts from
pyproject=template/pyproject.toml.jinja
before=$(grep '^exclude-newer = ' "$pyproject")
# _move-cutoff edits a file named pyproject.toml, so move the date on a copy
cp "$pyproject" "$root/pyproject.toml"
just --justfile "$root/r/justfile" --working-directory "$root" _move-cutoff
cp "$root/pyproject.toml" "$pyproject"
after=$(grep '^exclude-newer = ' "$pyproject")
[ "$before" = "$after" ] || echo "- uv exclude-newer ${before#exclude-newer = } -> ${after#exclude-newer = } (template pyproject)"
