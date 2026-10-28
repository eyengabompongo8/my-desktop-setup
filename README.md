# imperative-dots

Personal Arch Linux dotfiles tailored for Hyprland and Quickshell.

## 🚀 Quick Start

### Installation & Sync
Clone the repository and run the installer:
```bash
git clone https://github.com/eyengabompongo8/imperative-dots.git ~/.hyprland-dots
cd ~/.hyprland-dots
./install.sh
```

### Command Line Options
You can run `install.sh` interactively or pass flags for direct operations:

| Command | Action |
|---|---|
| `./install.sh` | Open the interactive menu (Full install, sync, packages, themes, SDDM) |
| `./install.sh --all` | Run full installation non-interactively |
| `./install.sh --sync` | Fast sync: copy `.config` & `.local` and recompile templates (instant) |
| `./install.sh --pkgs` | Install or update packages from `packages.txt` |
| `./install.sh --themes` | Install WhiteSur GTK & icon themes and Nerd Fonts |
| `./install.sh --sddm` | Deploy SDDM matugen-minimal theme |

---

## 📦 Package Management (`packages.txt`)

All system tools, wayland daemons, fonts, and user applications are maintained in a clean manifest file: [`packages.txt`](file:///home/eyenga/builds/dotfiles/packages.txt).
- Lines starting with `#` are comments.
- To add a new package or application, add its package name to `packages.txt` and run `./install.sh --pkgs`.

---

## ⚙️ Architecture & Template System

This configuration uses a dynamic, template-driven architecture for Hyprland to support live updates via the UI (Quickshell) and wallpaper theming (Matugen).

### 1. Single Source of Truth
The primary source of truth for dynamic settings (keybinds, monitors, autostart, etc.) is `~/.config/hypr/settings.json`. The repository provides base defaults in `.config/hypr/default_settings.json`.

### 2. The Template System
Hyprland's configuration is modularized into `~/.config/hypr/config/*.lua`. 
**These files are compiled automatically** from `.lua.template` files in `~/.config/hypr/templates/`.

### 3. Settings Watcher (`settings_watcher.sh`)
The background script `settings_watcher.sh` monitors `settings.json` and updates the compiled `.lua` files on the fly. To manually force a compilation:
```bash
~/.config/hypr/scripts/settings_watcher.sh --compile
```

### 4. Dynamic Theming (Matugen)
System colors are dynamically extracted from wallpapers using **Matugen**. Matugen outputs the active palette to `~/.config/hypr/colors.lua` and updates GTK/Qt themes.
