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
- **Justfile** with common development targets, plus `upgrade`, `outdated` and `release`
- An autouse **test-isolation fixture** in `tests/conftest.py`
- **Upgrades wait a week**: uv's `exclude-newer` date and a hook cooldown in `just upgrade`
- Optional (off by default): a **web page** served by a stdlib server, gated by
  **Biome** and **`tsc --checkJs --strict`**, with a strict Content-Security-Policy, and
  **Playwright** browser tests in Chromium and WebKit with vendored **axe-core**
  accessibility checks

Generated projects use a `src/<project_slug>/` package layout and default to the newest
stable Python. Quality gates run locally on `pre-push`, not in CI: there are no GitHub
Actions.

### Day-to-day recipes in a generated project

| Recipe | What it does |
|---|---|
| `just check` / `just check-all` | the hooks on staged files / every hook on every file, then types and tests |
| `just test` | pytest, then diff-cover at 90% on the lines changed since `main` (`origin/main` once there is a remote): new code only, so an older codebase never has to catch up. Without a remote the hook runs at every commit, since pre-push never fires; skipped with a note only before the first commit |
| `just upgrade` | on a clean tracked tree only: upgrades dependencies and hooks, runs `check-all`, and commits **only** `pyproject.toml`, `uv.lock` and `.pre-commit-config.yaml`, every bump listed in the message. Nothing published in the last week gets in: uv's `exclude-newer` date moves to a week ago, and a hook bump to a younger release (or one GitHub gives no date for) is put back |
| `just outdated` | lists direct dependencies with newer releases; never fails |
| `just run` | runs the app, then prints an upgrade nudge only when dependencies are outdated (`just _nudge`, reusable in your own entry points) |
| `just release [patch\|minor\|major]` | on a clean tree: `cz bump` from the conventional commits, a `v`-prefixed tag, and a push when a remote exists |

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
| `python_version` | str | 3.15 | Python version (newest stable) |
| `include_ruff` | bool | true | Include Ruff linting and formatting |
| `include_mypy` | bool | true | Include mypy `--strict` type checking |
| `include_pytest` | bool | true | Include pytest with coverage |
| `include_diff_cover` | bool | true | Include diff-cover for coverage enforcement (requires `include_pytest`) |
| `include_pytest_xdist` | bool | true | Include pytest-xdist for parallel test runs (requires `include_pytest`) |
| `include_commitizen` | bool | true | Include Commitizen for conventional commits |
| `include_pre_commit` | bool | true | Include pre-commit hooks |
| `include_gitleaks` | bool | true | Include Gitleaks secret scanning (requires `include_pre_commit`) |
| `include_justfile` | bool | true | Include Justfile task runner |
| `include_web` | bool | false | Gate hand-written pages: Biome, `tsc --checkJs`, and tests that fail on anything a strict CSP blocks |
| `include_web_starter` | bool | true | A starter page and its stdlib server in `src/<slug>/web/` (requires `include_web`); answer no in a project with its own pages |
| `include_web_e2e` | bool | true | Playwright fixtures for Chromium and WebKit with axe-core checks, as a pytest plugin (requires `include_web` and `include_pytest`) |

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

Copier will re-ask any questions whose answers affect the merge, then apply the diff. Where your changes and the template's touch the same lines, Copier leaves inline `<<<<<<<` / `>>>>>>>` markers in the file (its default `--conflict inline`); the `check-merge-conflict` hook refuses a commit that still has them:

```bash
git diff --check          # lists leftover markers
```

Where both sides add the same block in different places, there is no marker: the block
lands twice (a second `[tool.uv]` table, a recipe defined twice). After resolving, render
a fresh copy with the same answers and diff the files the template owns against it.
`README.md` is never rewritten by an update (`_skip_if_exists`): it is the project's own.

For this to work, the template repository must have git tags: see *Releasing* below.

## Developing the template

Run `just setup` once per clone: it installs the hooks, and `just release` refuses
without them.

Bugs live in the *generated output*, so the checks run on renders, at two speeds:

| When | Check | What it does |
|---|---|---|
| commit | `just check-render` | renders every option on, every option off and each option off alone, then runs ruff (lint and format), justfile parsing, YAML/TOML parsing and the newline and whitespace fixers on the output; seconds |
| push | `just test-template` | the full run below; minutes |

`just upgrade` bumps this repo's hooks and the hook revs the template ships (the only
versions it pins; generated dependencies are unpinned), runs both checks, and commits
just the two configs with every bump listed. Run it on a clean tree.

Both hooks fire only when `template/`, `copier.yaml` or their own scripts changed.

```bash
just test-template
```

generates three projects from the working tree (every option on, only the justfile,
every option off) into a temp dir and runs each one's own gate: `check-all` on `main`,
the first commit through every hook, the pre-push stage, `release`, `upgrade` (which
must find nothing to bump in a fresh project) and `outdated`. Any change to `template/`
or `copier.yaml` must keep it green. To poke at a render by hand, generate with
`--vcs-ref=HEAD`: without it Copier uses the latest tag, not your working changes.

**Jinja whitespace.** Generated files must end with exactly one newline, or
`end-of-file-fixer` rewrites them on the consumer's first commit. Use the attach style
(`{%- if ... %}` / `{%- endif %}` with a blank line inside the block) rather than a bare
`{% if %}` on its own line, and never end a template with a conditional block that can
render empty. A just recipe's own `{{ ... }}` must be escaped as
`{{ '{{' }} ... {{ '}}' }}`, since Copier renders the justfile with Jinja first.

## Releasing

```bash
just release            # bump from the conventional commits
just release minor      # or name the increment
```

runs `test-template` first, then `cz bump` (tag `v<version>`), and pushes when a remote
exists.
