# Project: copier-python-uv

This is a Copier template repository — it generates Python + uv projects. It has no Python source code itself.

## Project Structure
- `template/` — Copier template files (Jinja-templated)
- `copier.yaml` — Copier configuration and questions
- `.github/workflows/release.yml` — version bump via `cz bump` (manual dispatch)
- `.github/workflows/test.yml` — generates a project and runs it

## Testing Changes
Linting the template source proves nothing — bugs live in the *generated output*.
`.github/workflows/test.yml` generates a project (both all-toggles-on and
all-toggles-off) and then runs `uv sync`, the pre-commit hooks, pytest and mypy
against it. Any change to `template/` or `copier.yaml` must keep that green.

To reproduce locally, generate into a temp dir with `--vcs-ref=HEAD` (without it
copier uses the latest tag, not your working changes) and run the gate there.

## Jinja Whitespace
Generated files must end with exactly one newline or `end-of-file-fixer` rewrites
them on the consumer's first commit. Use the attach style — `{%- if ... %}` /
`{%- endif %}` with a blank line inside the block — rather than bare `{% if %}` on
its own line, and never end a template with a conditional block that can render empty.

## Working Directory
- The working directory is always `/Users/rfariasc/dev/projects/copier-python-uv` — do not use `git -C`, just run commands directly.
