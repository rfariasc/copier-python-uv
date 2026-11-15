# Copier Python + uv Template

A [Copier](https://copier.readthedocs.io/) template for Python projects using **uv** as the package manager.

## Features

Every option below defaults to **on** — accepting the defaults gives you the full
quality-gate stack. Answer `n` to anything you don't want.

- **uv** for dependency management
- **Ruff** for linting and formatting
- **mypy** `--strict` for type checking
- **pytest** + **pytest-cov** for testing
- **diff-cover** for coverage enforcement (requires pytest)
- **Pre-commit** hooks, split across the `pre-commit`, `commit-msg` and `pre-push` stages
- **Gitleaks** secret scanning, staged files on commit and full history on push (requires pre-commit)
- **Commitizen** for conventional commits
- **Justfile** with common development targets
- **GitHub Actions** CI workflow

Generated projects use a `src/<project_slug>/` package layout.

## Usage

Install copier if you haven't already:

```bash
brew install copier
```

Or with uv:

```bash
uv tool install copier
```

Generate a new project:

```bash
copier copy gh:rfariasc/copier-python-uv my-new-project
```

Or from a local checkout:

```bash
copier copy /path/to/copier-python-uv my-new-project
```

## Template Variables

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | str | My Project | Human-readable project name |
| `project_description` | str | Add your description here | Short project description |
| `python_version` | str | 3.12 | Python version |
| `include_ruff` | bool | true | Include Ruff linting and formatting |
| `include_mypy` | bool | true | Include mypy `--strict` type checking |
| `include_pytest` | bool | true | Include pytest with coverage |
| `include_diff_cover` | bool | true | Include diff-cover for coverage enforcement (requires `include_pytest`) |
| `include_pytest_xdist` | bool | true | Include pytest-xdist for parallel test runs (requires `include_pytest`) |
| `include_commitizen` | bool | true | Include Commitizen for conventional commits |
| `include_pre_commit` | bool | true | Include pre-commit hooks |
| `include_gitleaks` | bool | true | Include Gitleaks secret scanning (requires `include_pre_commit`) |
| `include_justfile` | bool | true | Include Justfile task runner |
| `include_github_actions` | bool | true | Include GitHub Actions CI workflow |

`project_slug` is automatically derived from `project_name` (lowercased, spaces/hyphens replaced with underscores).

## Post-Generation Setup

After generating a project:

```bash
cd my-new-project
git init
just setup
```

This will install dependencies and configure pre-commit hooks (if enabled).

The `no-commit-to-branch` hook guards `main`, so the scaffold commit needs a branch:

```bash
git checkout -b chore/scaffold
git add -A
git commit -m "chore: scaffold project"
```

(Or `git commit --no-verify` if you'd rather commit straight to `main`.)

## Adopting for Existing Projects

If you have an existing Python project that wasn't created with this template, you can still adopt it. Make sure your working tree is clean first:

```bash
cd my-existing-project
git status  # ensure no uncommitted changes

copier copy gh:rfariasc/copier-python-uv .
```

Copier will prompt you for the template variables and overlay the template files onto your project. Review the changes carefully:

```bash
git diff
```

Resolve any conflicts with your existing files, then commit:

```bash
git add .
git commit -m "chore: adopt copier-python-uv template"
```

This creates a `.copier-answers.yml` file in your repo, which enables future `copier update` runs to keep your project in sync with template improvements.

## Updating a Generated Project

When this template gets updated (new features, bug fixes, improved defaults), you can pull those changes into your existing project using `copier update`. This performs a three-way merge between the old template version, the new template version, and your local changes — so your customizations are preserved.

```bash
cd my-existing-project
copier update
```

Copier will re-ask any questions whose answers affect the merge, then apply the diff. If there are conflicts between your changes and the template update, Copier writes `.rej` files next to the affected files. Resolve them manually, then delete the `.rej` files:

```bash
# Find all rejection files
find . -name "*.rej"

# After resolving, clean up
find . -name "*.rej" -delete
```

For this to work, the template repository must have git tags. This repo uses a [GitHub Actions workflow](.github/workflows/release.yml) to automate releases:

```bash
# Auto-detect bump type from conventional commits
gh workflow run release.yml

# Or specify explicitly
gh workflow run release.yml -f version=minor
```
