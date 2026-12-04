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
# projects from the working tree (every option on, the default-off ones too; the web
# gates without the starter page, as an existing project adds them; only the justfile;
# every option off)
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
    gen on -d include_web=true -d include_web_starter=true -d include_web_e2e=true
    (
        cd "$root/on"
        git init -q -b main
        just setup >/dev/null                            # deps, hooks, browsers, axe
        test -f tests/vendor/axe.min.js || { echo "setup did not vendor axe"; exit 1; }
        git add -A
        just check-all                                   # on main: every hook, types, tests
        git switch -q -c chore/scaffold
        git commit -q -m "chore: scaffold project"       # pre-commit + commit-msg hooks
        git branch -f main                               # diff-cover's baseline from here
        # No remote: the commit itself gates coverage of the new lines.
        printf 'def untested() -> int:\n    return 1\n' > src/my_project/extra.py
        git add -A
        if git commit -q -m "feat: add untested code" >/dev/null 2>&1; then
            echo "expected the commit to refuse uncovered new lines"; exit 1
        fi
        # With a remote, the commit leaves the gate to the push.
        git remote add origin "$root/nowhere.git"
        git commit -q -m "feat: add untested code" >/dev/null
        git reset -q --hard HEAD~1 && git remote remove origin
        uv run pre-commit run --hook-stage pre-push --all-files
        just release patch                               # no remote: tags locally
        test "$(git tag)" = "v0.1.1" || { echo "expected one tag v0.1.1, got: $(git tag)"; exit 1; }
        just upgrade
        test -z "$(git status --porcelain --untracked-files=no)" || { echo "upgrade left changes"; exit 1; }
        just outdated
    )

    echo "== web gates, no starter page"
    gen web-gates -d include_web=true -d include_web_starter=false -d include_web_e2e=true
    (
        cd "$root/web-gates"
        test ! -e src/my_project/web && test ! -e tests/test_web.py \
            || { echo "web-gates: the starter page was generated"; exit 1; }
        test -f tests/browser_fixtures.py && test -f tests/test_web_gates.py \
            || { echo "web-gates: a gate file is missing"; exit 1; }
        git init -q -b main
        just setup >/dev/null
        git add -A
        just check-all                                   # tsc with no .js yet must pass
        git switch -q -c chore/scaffold
        git commit -q -m "chore: scaffold project"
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
    for d in on web-gates just-only off; do                       # what `copier update` needs
        grep -q '^_commit: ' "$root/$d/.copier-answers.yml" \
            || { echo "$d: .copier-answers.yml missing or has no _commit"; exit 1; }
    done
    echo "template OK ($root)"

# Refuses on a dirty tracked tree, so the checks test exactly what gets committed and the
# commit holds only the two configs. test-template doubles as the proof: a generated
# project's own `just upgrade` must then find nothing left to bump.
# Upgrade this repo's hooks and the hook revs the template ships, check, commit the bumps
upgrade:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
        echo "upgrade: commit or stash your changes first (it commits only on a clean tree)" >&2
        git status --short --untracked-files=no >&2
        exit 1
    fi
    files=(.pre-commit-config.yaml template/*pre-commit-config.yaml*.jinja template/pyproject.toml.jinja)
    uvx pre-commit autoupdate >/dev/null
    own=$(git diff -- .pre-commit-config.yaml | awk '/repo:/{repo=$NF} /^-[[:space:]]+rev:/{old=$NF} /^\+[[:space:]]+rev:/{print "- " repo " " old " -> " $NF " (repo hook)"}')
    shipped=$(scripts/upgrade-template-hooks.sh)
    if git diff --quiet -- "${files[@]}"; then
        echo "upgrade: already up to date, nothing to commit"
        exit 0
    fi
    printf '%s\n' "$own" "$shipped" | grep .
    just check-render
    just test-template
    # --no-verify: the checks have just passed, and a bump commit belongs on main.
    git commit -q --no-verify -m "chore(deps): upgrade pre-commit hooks" \
        -m "$(printf '%s\n' "$own" "$shipped" | grep .)" -- "${files[@]}"
    git log --stat --oneline -1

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
