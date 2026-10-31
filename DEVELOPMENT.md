# Developer Tooling & Workflow Guide

Welcome to the development documentation for `imperative-dots`. This document details the linters, automated test runners, git hooks, CI integration, and recommended workflows for safely developing and maintaining this configuration.

---

## 📌 Table of Contents

- [Overview](#overview)
- [Tooling Architecture](#tooling-architecture)
- [Development Workflow](#development-workflow)
- [Unified Test Runner (`scripts/check.sh`)](#unified-test-runner-scriptschecksh)
- [Running Individual Linters](#running-individual-linters)
  - [Shell Scripts](#1-shell-scripts)
  - [QML Files](#2-qml-files-quickshell--sddm)
  - [Python Daemons & Scripts](#3-python-daemons--scripts)
  - [Lua Configurations & Templates](#4-lua-configurations--templates)
  - [Structured Data (JSON / YAML / TOML)](#5-structured-data-json--yaml--toml)
  - [Package Manifest (`packages.txt`)](#6-package-manifest-packagestxt)
- [Pre-Commit Hooks](#pre-commit-hooks)
- [Continuous Integration (CI)](#continuous-integration-ci)
- [Safe Testing with Dry-Run Mode](#safe-testing-with-dry-run-mode)
- [Code Style & Editor Configuration](#code-style--editor-configuration)
- [Common Pitfalls & Best Practices](#common-pitfalls--best-practices)

---

## Overview

Unlike standard software applications, dotfiles configure desktop compositors (Hyprland), status bars / overlays (Quickshell), and system login managers (SDDM). A single syntax error or runtime exception can cause lockouts, frozen user interfaces, or silent daemon failures.

To ensure safety and reliability, this repository integrates a multi-tier developer tooling system:
1. **Local Pre-Flight Checks**: Fast, unified linting suite via `scripts/check.sh`.
2. **Commit Gatekeepers**: Native Git hooks and pre-commit configuration.
3. **Automated Remote Verification**: GitHub Actions CI running on all branches and pull requests.
4. **Safe Sandbox Execution**: Dry-run mode in `install.sh` to test installer logic without touching system files.

---

## Tooling Architecture

| Technology | Scope / Files | Verification Tools | Purpose |
|---|---|---|---|
| **Bash / Shell** | `install.sh`, `scripts/*.sh` | `bash -n`, `shellcheck` | Catches syntax errors, unquoted expansions, and POSIX portability traps. |
| **QML** | Quickshell UI, SDDM themes | `qmllint` | Validates tokenization, property types, component bindings, and JavaScript semantics. |
| **Python** | Background daemons, watchers | `ruff check`, `ast.parse` | Enforces modern Python best practices, exception hygiene, and import ordering. |
| **Lua** | Hyprland config & templates | `luac -p` | Validates Hyprland Lua syntax and catches table/function typos. |
| **JSON / YAML / TOML** | Dynamic settings, Matugen | `jq`, `PyYAML`, `tomllib` | Ensures data files are parseable by watchers and external tools. |
| **Package Manifest** | `packages.txt` | Custom validator | Prevents duplicate package names and whitespace formatting bugs. |
| **Template Pipeline** | `.config/hypr/templates/` | `settings_watcher.sh --compile` | Tests the template compilation pipeline in an isolated temporary sandbox. |
| **Installer** | `install.sh` | `--dry-run` smoke test | Simulates full installation and sync cycles non-destructively. |

---

## Development Workflow

Follow this step-by-step workflow when making changes to the repository:

```mermaid
flowchart LR
    A[Create Feature Branch] --> B[Edit Code / Configs]
    B --> C[Run ./scripts/check.sh]
    C -->|Errors Found| B
    C -->|All Pass| D[Test with install.sh --dry-run]
    D --> E[Commit with Pre-Commit Hook]
    E --> F[Push & Verify GitHub Actions CI]
```

1. **Create or checkout a branch**:
   ```bash
   git checkout -b feat/my-improvement
   ```
2. **Make your modifications**: Edit scripts, QML widgets, templates, or manifests.
3. **Run local validation**:
   ```bash
   ./scripts/check.sh
   ```
4. **Verify installer safety**:
   ```bash
   ./install.sh --dry-run
   ```
5. **Commit your changes**: The pre-commit hook will run checks automatically before recording the commit.
6. **Push and verify CI**: GitHub Actions runs the entire validation suite on Ubuntu.

---

## Unified Test Runner (`scripts/check.sh`)

[`scripts/check.sh`](file:///home/eyenga/builds/feat/developer-tools/scripts/check.sh) is the central validation runner. It runs all checks sequentially with formatted, color-coded output:

```bash
# From repository root:
./scripts/check.sh
```

### Exit Codes
- `0`: All checks passed. Safe to commit and push.
- `1`: One or more checks failed. Detailed error logs and file locations will be printed to stdout.

---

## Running Individual Linters

You can also run specific linters manually for quick iterations while working on a single file:

### 1. Shell Scripts
Validate syntax:
```bash
# Syntax check all scripts
find . -type f -name "*.sh" -not -path "./.agents/*" -exec bash -n {} +

# Run static analysis (if shellcheck is installed)
shellcheck -x install.sh .config/hypr/scripts/*.sh
```

### 2. QML Files (Quickshell & SDDM)
Run the Qt 6 QML linter:
```bash
qmllint $(find . -type f -name "*.qml" -not -path "./.agents/*")
```

### 3. Python Daemons & Scripts
Lint Python code using Ruff with repository settings:
```bash
# Check code style, bug patterns, and imports
ruff check --no-cache --config pyproject.toml .config

# Auto-fix safe issues
ruff check --no-cache --config pyproject.toml --fix .config

# Format code according to repository standards
ruff format --no-cache --config pyproject.toml .config
```

### 4. Lua Configurations & Templates
Check Lua syntax:
```bash
find . -type f -name "*.lua" -not -path "./.agents/*" -exec luac -p {} +
```

### 5. Structured Data (JSON / YAML / TOML)
Validate configuration schemas:
```bash
# JSON
find . -type f -name "*.json" -not -path "./.agents/*" -exec jq . {} + >/dev/null

# YAML
python3 -c "import glob, yaml; [yaml.safe_load(open(f)) for f in glob.glob('.config/**/*.yaml', recursive=True)]"

# TOML
python3 -c "import glob, tomllib; [tomllib.load(open(f, 'rb')) for f in glob.glob('.config/**/*.toml', recursive=True)]"
```

### 6. Package Manifest (`packages.txt`)
Check for duplicates or malformed package names:
```bash
grep -v '^[[:space:]]*#' packages.txt | grep -v '^[[:space:]]*$' | sort | uniq -d
```

---

## Pre-Commit Hooks

Git pre-commit hooks ensure that unvalidated code never enters your commit history.

### Option A: Native Git Hook (Recommended)
This method requires **zero external tools** or Python packages:
- **Automatic**: When you run `./install.sh` or `./install.sh --sync`, it automatically runs `git config core.hooksPath .githooks` for this repo.
- **Manual**: You can enable it directly anytime with:
  ```bash
  git config core.hooksPath .githooks
  ```
This points git directly to [`.githooks/pre-commit`](.githooks/pre-commit), which executes `./scripts/check.sh` on every `git commit`. If needed, bypass using `git commit --no-verify`.

### Option B: Pre-Commit Framework
If you prefer the standard Python `pre-commit` framework:
```bash
pre-commit install
```
This uses [`.pre-commit-config.yaml`](file:///home/eyenga/builds/feat/developer-tools/.pre-commit-config.yaml) to run linters in isolated environments.

---

## Continuous Integration (CI)

Every commit pushed to GitHub automatically triggers the CI workflow defined in [`.github/workflows/ci.yml`](file:///home/eyenga/builds/feat/developer-tools/.github/workflows/ci.yml). It can also be manually dispatched anytime via the GitHub Actions tab (`Run workflow`) or the `gh` CLI.

### CI Matrix Steps
1. **Dependency Setup**: Installs `shellcheck`, `qmllint`, `luac`, `ruff`, and `jq` on Ubuntu.
2. **Validation Suite**: Executes `./scripts/check.sh`.
3. **Installer Smoke Tests**:
   - Tests `./install.sh --dry-run`
   - Tests `./install.sh --sync --dry-run`
   - Tests `./install.sh --help`

---

## Safe Testing with Dry-Run Mode

The installer script [install.sh](file:///home/eyenga/builds/feat/developer-tools/install.sh) supports a non-destructive dry-run mode via `--dry-run` or `-n`.

In dry-run mode:
* `sudo -v` is never requested or executed.
* Pacman / AUR package manager operations are simulated.
* External git repositories and fonts are not cloned or overwritten.
* System configuration files (`/etc/sddm.conf.d/`) and services are not touched.
* A simulation summary displays all actions that would take place on the target system.

### Common Dry-Run Commands
```bash
# Full installation simulation
./install.sh --dry-run

# Config-only synchronization simulation
./install.sh --sync --dry-run

# Package installation simulation
./install.sh --pkgs -n

# SDDM theme configuration simulation
./install.sh --sddm -n
```

---

## Code Style & Editor Configuration

The repository root includes a [`.editorconfig`](file:///home/eyenga/builds/feat/developer-tools/.editorconfig) file recognized by Neovim, VSCode, Zed, and most modern editors.

### Indentation Rules
* **Shell Scripts (`.sh`, `.zsh`)**: 2 spaces
* **Lua Configurations (`.lua`)**: 2 spaces
* **JSON / YAML / TOML**: 2 spaces
* **QML (`.qml`)**: 4 spaces
* **Python (`.py`)**: 4 spaces

### Python Rules ([`pyproject.toml`](file:///home/eyenga/builds/feat/developer-tools/pyproject.toml))
* Line length: 100 characters.
* Python version target: `3.10+`.
* Standard rules enforced: `E`, `F`, `W`, `I`, `B`, `UP`.

---

## Common Pitfalls & Best Practices

1. **QML Function Return Types**:
   * ❌ **Do not use TypeScript return annotations**: `function foo(): void { ... }` will fail under `qmllint`.
   * ✅ **Use standard JavaScript function syntax**: `function foo() { ... }`.

2. **Python Exception Handling**:
   * ❌ **Avoid bare `except:` or blind `except Exception:`**:
     ```python
     # Bad
     try:
         os.remove(path)
     except:
         pass
     ```
   * ✅ **Catch specific exceptions**:
     ```python
     # Good
     try:
         os.remove(path)
     except OSError:
         pass
     ```

3. **Shell Script Quoting**:
   * ❌ **Unquoted variables**: `cp -r $src $dst`
   * ✅ **Always quote paths**: `cp -r "$src" "$dst"`

4. **Dynamic Hyprland Templates**:
   * Do not edit generated files in `~/.config/hypr/config/*.lua` directly; they are overwritten on template compilation.
   * Edit templates in `.config/hypr/templates/*.template` and verify changes with:
     ```bash
     ~/.config/hypr/scripts/settings_watcher.sh --compile
     ```
