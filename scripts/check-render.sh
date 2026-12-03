#!/usr/bin/env bash
# Fast static check of the generated output (seconds, unlike test-template's minutes):
# renders every option on (the default-off ones too), every option off, and each option
# turned off alone from all-on, then
# checks the renders the way a consumer's first commit would. Ruff reads each render's
# own pyproject, so lint and format follow the config the template ships.
set -euo pipefail
cd "$(dirname "$0")/.."

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT

# Read from copier.yaml so a new option is covered without touching this script.
# (Word-split on purpose: option names have no spaces, and macOS bash 3.2 has no mapfile.)
# shellcheck disable=SC2207
opts=($(grep -oE '^include_[a-z0-9_]+' copier.yaml))
on=() off=()
for o in "${opts[@]}"; do on+=(-d "$o=true") off+=(-d "$o=false"); done

render() {
    uvx copier copy -q --trust --defaults --vcs-ref HEAD "${@:2}" . "$root/$1" 2>/dev/null \
        || { echo "render failed: $1 (rerun without -q to see the Jinja error)" >&2; exit 1; }
}

render all-on "${on[@]}"
render all-off "${off[@]}"
render defaults
for o in "${opts[@]}"; do render "no-$o" "${on[@]}" -d "$o=false"; done
echo "rendered $(ls "$root" | wc -l | tr -d ' ') option sets"

fail=0
check() { "$@" || { echo "FAILED: $*" >&2; fail=1; }; }

# Only renders that ship ruff config: without it ruff falls back to defaults (or a user
# config) the consumer never runs. Parse errors surface here too, since ruff refuses a
# file that does not compile.
ruffed=()
for d in "$root"/*/; do
    grep -q '^\[tool\.ruff\]' "$d/pyproject.toml" && ruffed+=("$d")
done
check uvx ruff check --no-cache --quiet "${ruffed[@]}"
check uvx ruff format --check --no-cache --quiet "${ruffed[@]}"

for j in "$root"/*/justfile; do
    [ -e "$j" ] && check just --justfile "$j" --summary >/dev/null
done

files() { find "$root" -type f \( "$@" \) -print0; }
check_files() { local pat=("${@:2}"); files "${pat[@]}" | xargs -0 uvx --from pre-commit-hooks "$1"; }
check check_files check-yaml -name '*.yaml' -o -name '*.yml'
check check_files check-toml -name '*.toml'
# The fixers exit 1 when they would rewrite a file: exactly the Jinja whitespace slips
# that would otherwise land as a fixup in the consumer's first commit.
check check_files end-of-file-fixer -name '*'
check check_files trailing-whitespace-fixer -name '*'

[ "$fail" -eq 0 ] && echo "renders OK"
exit "$fail"
