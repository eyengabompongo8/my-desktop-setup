# Agent Guidelines for imperative-dots

Welcome to the `imperative-dots` repository! This repository contains my dotfiles for setting up my Arch Linux machines, particularly focused on configuring the Hyprland Wayland compositor.

As an AI agent working in this repository, please adhere to the following guidelines:

## Overview

- **Project:** Arch Linux Dotfiles & Hyprland configuration (`imperative-dots`)
- **Primary OS:** Arch Linux
- **Window Manager / Compositor:** Hyprland
- **Installer Script:** `install.sh` handles the automated installation and configuration process.
- **Deployment Model:** Live configs are **copied** (not symlinked) by `install.sh`, so files under `~/.config` and files in this repository are separate.

## Key Directories & Files

- `install.sh`: The main installation script. When modifying this, ensure the script is robust, well-commented, and handles edge cases properly.
- `.config/`: Contains user-specific configuration files (e.g., Hyprland, terminals, bars, etc.).
- `.local/`: User-local assets (fonts, `darkman` hooks, scripts).
- `terminal/`: Shell configuration files (`.zshrc`, `.p10k.zsh`).
- `scripts/`: Utility scripts used in the system (including `scripts/check.sh`, the unified linter/validator).
- `packages.txt`: Arch/AUR package manifest.
- `DEVELOPMENT.md`: Detailed tooling, linter, and CI documentation.
- `README.md`: Basic instructions for installation and contact info.

---

## Default Development Workflow (Live-First)

> **Default behavior:** Follow this workflow whenever the user does not specify otherwise. If the user explicitly asks for a different approach (e.g., editing the repo directly), follow what the user says.

1. **Consult relevant skills first** (see [Key Skills](#key-skills)) before proposing or writing config changes—especially for Hyprland v0.55+ Lua syntax.
2. **Implement directly on the live system (`~/.config`, `~/.local`, `~`)**:
   - Apply changes directly to the live config files so the user can test them immediately. Do **not** modify this git repository yet.
   - If editing Hyprland templates, recompile them live with `~/.config/hypr/scripts/settings_watcher.sh --compile`.
3. **Wait for user verification & iterate**:
   - Stop after applying the live changes and tell the user what to test or reload.
   - Iterate on the live files based on feedback until the user confirms they like the result.
4. **Replicate approved changes to this repository**:
   - Once the user approves, port the finalized live changes into the corresponding repository paths (see [Live ↔ Repo Mapping & Gotchas](#live--repo-mapping--gotchas)).
5. **Run all linters and checks**:
   - Run `./scripts/check.sh` from the repository root and fix every error.
   - If `install.sh` or the folder layout changed, also verify `./install.sh --dry-run`.
6. **Wait to commit**:
   - **Never run `git commit` until the user explicitly tells you to.**
   - When instructed to commit, stage and commit with a clear message (the `.githooks/pre-commit` hook runs `./scripts/check.sh` automatically). Do not push unless explicitly asked.

---

## Live ↔ Repo Mapping & Gotchas

| Live Path | Repo Path | Notes |
| --- | --- | --- |
| `~/.config/<app>/` | `.config/<app>/` | `btop`, `darkman`, `fastfetch`, `fontconfig`, `hypr`, `kitty`, `matugen`, `sddm`, `snappy-switcher` |
| `~/.local/` | `.local/` | Fonts, `darkman` hooks, user scripts |
| `~/.zshrc`, `~/.p10k.zsh` | `terminal/.zshrc`, `terminal/.p10k.zsh` | Shell configs |
| `/usr/share/sddm/themes/matugen-minimal/` | `.config/sddm/themes/matugen-minimal/` | Deployed via `sudo` in `install.sh` |
| `~/.config/nvim`, `~/.config/yazi` | *(external repos)* | Managed in separate git repos (`lazyvim-dotfiles`, `yazi-config`); do **not** copy here |

### Critical Sync Gotchas
- **Hyprland generated Lua files:** Never edit `~/.config/hypr/config/*.lua` directly—they are overwritten on compile. Edit `~/.config/hypr/templates/*.template` and run `~/.config/hypr/scripts/settings_watcher.sh --compile`.
- **`env.lua.template` hardware placeholder:** `install.sh` bakes GPU/NVIDIA variables into `{{HARDWARE_ENV}}` in the live `~/.config/hypr/templates/env.lua.template`. When syncing back to `.config/hypr/templates/env.lua.template`, **preserve `{{HARDWARE_ENV}}`** instead of committing machine-specific GPU environment variables.
- **`settings.json` vs `default_settings.json`:** Live `~/.config/hypr/settings.json` holds machine-local user state. Only update `.config/hypr/default_settings.json` when intentionally adding or changing defaults.
- **Executable bits:** Keep `.sh` scripts executable (`chmod +x`).

---

## Linters, Validation & Code Style

Before finishing repo edits (and before any commit), run the unified check suite (see `DEVELOPMENT.md` for details):

```bash
./scripts/check.sh
```

This validates:
- **Shell (`.sh`):** `bash -n` and `shellcheck`
- **QML (`.qml`):** `qmllint` (`.qmllint.ini`)
- **Python (`.py`):** `ast.parse` and `ruff check --config pyproject.toml`
- **Lua (`.lua`):** `luac -p`
- **Structured Data:** JSON (`jq`), YAML (`PyYAML`), TOML (`tomllib`)
- **Packages:** `packages.txt` (no duplicates or internal spaces)
- **Hyprland Templates:** Isolated `settings_watcher.sh --compile` + `luac -p` smoke test
- **Installer:** `./install.sh --dry-run`

### Common Pitfalls to Avoid
- **QML:** Do not use TypeScript return annotations (`function foo(): void` fails `qmllint`); use standard JavaScript `function foo()`.
- **Python:** Avoid bare `except:` or broad `except Exception:`; catch specific exceptions and follow `pyproject.toml` (line length 100, Python 3.10+).
- **Bash:** Always quote variable expansions (`"$var"`).
- **Formatting:** Follow `.editorconfig` (2 spaces for Shell/Lua/JSON/YAML/TOML; 4 spaces for QML/Python).

---

## Guidelines for Modification

1. **Hyprland Configurations:** When updating Hyprland configurations in `.config/hypr/`, ensure compatibility with recent Hyprland releases and maintain the existing visual and structural style.
2. **Installation Script (`install.sh`):**
   - Ensure the script remains safe to run (e.g., proper error handling, idempotency where possible, and `--dry-run` compatibility).
   - If adding new packages, ensure they are available in the official Arch repositories or the AUR.
3. **Packages:** Do not introduce new packages without being explicitly asked.
4. **Documentation:** Keep `README.md` clean. If new significant features are added, document them.
5. **Code Style:** Follow standard bash scripting practices for scripts (e.g., `install.sh` and files in `scripts/`). Use clear, descriptive variable names and comments.

---

## Key Skills

The following AI agent skills are installed in `.agents/skills/` to assist with Hyprland configuration and migration tasks. Always consult the relevant skill before working in its domain:

1. **Hyprland Documentation Skill (`hyprland`)**
   - **Path:** [`.agents/skills/hyprland/SKILL.md`](file://.agents/skills/hyprland/SKILL.md)
   - **Source:** [marceloeatworld/hyprland-ai-skill](https://github.com/marceloeatworld/hyprland-ai-skill)
   - **Description:** Complete, auto-updated reference for the Hyprland Wayland compositor based on the official wiki. Covers Hyprland 0.55+ Lua configuration format (`hyprland.lua`), options, dispatchers, binds, window/layer rules, animations, and ecosystem tools (`hyprlock`, `hypridle`, `hyprpaper`, `hyprpicker`, `hyprsunset`, `xdg-desktop-portal-hyprland`).

2. **Hyprland Lua Migration Skill (`hyprland-lua-migration`)**
   - **Path:** [`.agents/skills/hyprland-lua-migration/SKILL.md`](file://.agents/skills/hyprland-lua-migration/SKILL.md)
   - **Source:** [dabstractor/hyprland-lua-migration](https://github.com/dabstractor/hyprland-lua-migration)
   - **Description:** Step-by-step migration guide and reference table for converting legacy Hyprland `hyprland.conf` (hyprlang syntax) to the modern v0.55 Lua API (`hl.*` functions).

### Updating Skills

To pull the latest updates for installed skills:
```bash
git -C .agents/skills/hyprland pull
git -C .agents/skills/hyprland-lua-migration pull
```
