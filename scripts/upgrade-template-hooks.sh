#!/usr/bin/env bash
# The hook revs in the template's pre-commit config are the only versions the template
# pins (generated pyproject deps are unpinned), but `pre-commit autoupdate` cannot read
# a .jinja file. So: render with every option on, autoupdate the rendered config, and
# copy each repo's new rev back into the template line for that repo.
set -euo pipefail
cd "$(dirname "$0")/.."

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT

uvx copier copy -q --trust --defaults --vcs-ref HEAD . "$root/r" 2>/dev/null
(cd "$root/r" && git init -q && uvx pre-commit autoupdate >/dev/null)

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
