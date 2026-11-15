set shell := ["bash", "-c"]

default:
    @just --list

# Hooks cannot ship with a clone, so this is the one step each checkout needs.
# Install the commit, commit-msg and pre-push hooks
setup:
    uvx pre-commit install

# Render every option set and lint, format-check and parse the output (seconds)
check-render:
    scripts/check-render.sh

# Bugs live in the generated output, not in the template source: this generates three
# projects from the working tree (every option on, only the justfile, every option off)
# into a temp dir and runs each one's own gate there, first commit and release included.
# Generate projects from the working tree and run their gates
test-template:
    #!/usr/bin/env bash
    set -euo pipefail
    root=$(mktemp -d)
    echo "generating into $root"
    off=(-d include_ruff=false -d include_mypy=false -d include_pytest=false
         -d include_commitizen=false -d include_pre_commit=false -d include_justfile=false)
    gen() { uvx copier copy -q --trust --defaults --vcs-ref HEAD "${@:2}" . "$root/$1" 2>/dev/null; }

    echo "== every option on"
    gen on
    (
        cd "$root/on"
        git init -q -b main
        uv sync --dev -q
        uv run pre-commit install >/dev/null
        git add -A
        just check-all                                   # on main: every hook, types, tests
        git switch -q -c chore/scaffold
        git commit -q -m "chore: scaffold project"       # pre-commit + commit-msg hooks
        uv run pre-commit run --hook-stage pre-push --all-files
        just release patch                               # no remote: tags locally
        test "$(git tag)" = "v0.1.1" || { echo "expected one tag v0.1.1, got: $(git tag)"; exit 1; }
        just upgrade
        test -z "$(git status --porcelain --untracked-files=no)" || { echo "upgrade left changes"; exit 1; }
        just outdated
    )

    echo "== only the justfile"
    gen just-only "${off[@]}" -d include_justfile=true
    (
        cd "$root/just-only"
        git init -q -b main
        uv sync -q
        git add -A && git commit -q -m "chore: scaffold project"
        just run
        just upgrade
        test -z "$(git status --porcelain --untracked-files=no)" || { echo "upgrade left changes"; exit 1; }
    )

    echo "== every option off"
    gen off "${off[@]}"
    (
        cd "$root/off"
        uv sync -q
        uv run python -m my_project.main
    )
    for d in on just-only off; do                       # what `copier update` needs
        grep -q '^_commit: ' "$root/$d/.copier-answers.yml" \
            || { echo "$d: .copier-answers.yml missing or has no _commit"; exit 1; }
    done
    echo "template OK ($root)"

# Refuses on a dirty tree: `cz bump` commits and would sweep uncommitted work in.
# Bump the template version from the commits (or by increment), tag it, push if there is a remote
release increment="": _hooks-installed test-template
    @git diff --quiet && git diff --cached --quiet \
        || { echo "release refused: uncommitted changes would be swept into the bump commit" >&2; exit 1; }
    uvx --from commitizen cz bump --yes --no-verify {{ if increment != "" { "--increment " + increment } else { "" } }}
    @git remote | grep -q . && git push --no-verify && git push --tags --no-verify \
        || echo "no remote configured: push the tag later"

# A release from a clone without hooks would skip every check made at commit time.
_hooks-installed:
    #!/usr/bin/env bash
    for h in pre-commit commit-msg pre-push; do
        grep -q pre-commit "$(git rev-parse --git-path hooks/$h)" 2>/dev/null \
            || { echo "release refused: the $h hook is not installed, run 'just setup'" >&2; exit 1; }
    done
