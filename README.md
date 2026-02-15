# Copier Python + uv Template

A [Copier](https://copier.readthedocs.io/) template for Python projects using **uv** as the package manager.

## Features

- **uv** for dependency management
- **Ruff** for linting and formatting
- **pytest** + **pytest-cov** + **diff-cover** for testing
- **Pre-commit** hooks (ruff, gitleaks, commitizen, pytest+diff-cover on pre-push)
- **Commitizen** for conventional commits
- **Justfile** with common development targets
- **CLAUDE.md** for AI-assisted development
- Optional **GitHub Actions** CI workflow

## Usage

Install copier if you haven't already:

```bash
pipx install copier
```

Generate a new project:

```bash
copier copy /path/to/copier-python-uv my-new-project
```

Or from a git remote:

```bash
copier copy gh:your-username/copier-python-uv my-new-project
```

## Template Variables

| Variable | Type | Default | Description |
|---|---|---|---|
| `project_name` | str | My Project | Human-readable project name |
| `project_description` | str | Add your description here | Short project description |
| `author_name` | str | Your Name | Author name |
| `python_version` | str | 3.12 | Python version |
| `include_github_actions` | bool | false | Include GitHub Actions CI workflow |

`project_slug` is automatically derived from `project_name` (lowercased, spaces/hyphens replaced with underscores).

## Post-Generation Setup

After generating a project:

```bash
cd my-new-project
git init
just setup
```

This will install dependencies and configure pre-commit hooks.
