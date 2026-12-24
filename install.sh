#!/usr/bin/env bash

# ==============================================================================
# Imperative Dots - System & Environment Installer
# ==============================================================================
DOTS_VERSION="2.0.0"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_CONFIG_DIR="$HOME/.config"
BACKUP_DIR="$HOME/.config-backup-$(date +%Y%m%d_%H%M%S)"
DRY_RUN=false

# Terminal UI Colors & Styling
RESET="\e[0m"
BOLD="\e[1m"
DIM="\e[2m"
C_BLUE="\e[34m"
C_CYAN="\e[36m"
C_GREEN="\e[32m"
C_YELLOW="\e[33m"
C_RED="\e[31m"
C_MAGENTA="\e[35m"

# System Information
USER_NAME="$USER"
OS_NAME=$(grep '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2 | tr -d '"' || echo "Arch Linux")
CPU_INFO=$(grep -m 1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | xargs || echo "Unknown CPU")
GPU_RAW=$(lspci -nn 2>/dev/null | grep -iE 'vga|3d|display' || true)
GPU_INFO=$(echo "$GPU_RAW" | cut -d: -f3 | sed -E 's/ \(rev [0-9a-f]+\)//g' | xargs || echo "Unknown GPU")
[[ -z "$GPU_INFO" ]] && GPU_INFO="Generic Graphics"

GPU_VENDOR="Generic"
if echo "$GPU_INFO" | grep -qi "nvidia"; then
  GPU_VENDOR="NVIDIA"
elif echo "$GPU_INFO" | grep -qi "amd\|radeon"; then
  GPU_VENDOR="AMD"
elif echo "$GPU_INFO" | grep -qi "intel"; then
  GPU_VENDOR="Intel"
fi

draw_header() {
  clear 2>/dev/null || true
  printf "${C_BLUE}=================================================================${RESET}\n"
  printf " ${BOLD}${C_MAGENTA}IMPERATIVE DOTS${RESET} ${DIM}v%s${RESET} — Personal Arch / Hyprland Setup\n" "$DOTS_VERSION"
  printf "${C_BLUE}-----------------------------------------------------------------${RESET}\n"
  printf " ${BOLD}User:${RESET}     %-16s ${BOLD}OS:${RESET}  %s\n" "$USER_NAME" "$OS_NAME"
  printf " ${BOLD}CPU:${RESET}      %s\n" "$CPU_INFO"
  printf " ${BOLD}GPU:${RESET}      %s (${C_YELLOW}%s${RESET})\n" "$GPU_INFO" "$GPU_VENDOR"
  if [ "$DRY_RUN" = true ]; then
    printf "${C_BLUE}-----------------------------------------------------------------${RESET}\n"
    printf " ${BOLD}${C_YELLOW}MODE:${RESET}     DRY RUN (Simulation only, no system changes applied)\n"
  fi
  printf "${C_BLUE}=================================================================${RESET}\n\n"
}

log_info()    { printf "${C_CYAN}[ INFO ]${RESET} %s\n" "$1"; }
log_ok()      { printf "  -> %-38s ${C_GREEN}[ OK ]${RESET}\n" "$1"; }
log_skip()    { printf "  -> %-38s ${C_YELLOW}[ SKIP ]${RESET}\n" "$1"; }
log_fail()    { printf "  -> %-38s ${C_RED}[ FAILED ]${RESET}\n" "$1"; }
log_section() { printf "\n${C_BLUE}::${RESET} ${BOLD}%s${RESET}\n" "$1"; }

# ------------------------------------------------------------------------------
# Package Management & Dependencies
# ------------------------------------------------------------------------------
detect_pkg_manager() {
  if command -v yay &>/dev/null; then
    PKG_MGR="yay -S --noconfirm --needed"
  elif command -v paru &>/dev/null; then
    PKG_MGR="paru -S --noconfirm --needed"
  else
    PKG_MGR="sudo pacman -S --noconfirm --needed"
  fi
}

enable_multilib() {
  if ! grep -q "^\[multilib\]" /etc/pacman.conf; then
    if [ "$DRY_RUN" = true ]; then
      log_ok "[DRY RUN] Would enable multilib repository in /etc/pacman.conf"
      return 0
    fi
    log_info "Enabling multilib repository in /etc/pacman.conf..."
    sudo sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
    sudo pacman -Sy --noconfirm >/dev/null 2>&1
    log_ok "Multilib repository enabled"
  fi
}

ensure_aur_helper() {
  if ! command -v yay &>/dev/null && ! command -v paru &>/dev/null; then
    if [ "$DRY_RUN" = true ]; then
      log_ok "[DRY RUN] Would build and install 'yay' AUR helper"
      return 0
    fi
    log_info "Installing 'yay' AUR helper..."
    sudo pacman -S --noconfirm --needed base-devel git >/dev/null 2>&1
    git clone https://aur.archlinux.org/yay-bin.git /tmp/yay-bin >/dev/null 2>&1
    (cd /tmp/yay-bin && makepkg -si --noconfirm >/dev/null 2>&1)
    rm -rf /tmp/yay-bin
    log_ok "yay-bin installed"
  fi
}

install_packages() {
  log_section "Checking & Installing System Packages"
  enable_multilib
  ensure_aur_helper
  detect_pkg_manager

  local manifest="$REPO_DIR/packages.txt"
  if [ ! -f "$manifest" ]; then
    log_fail "packages.txt not found at $manifest"
    return 1
  fi

  local pkgs=()
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"       # Strip comments
    line="$(echo "$line" | xargs)" # Trim whitespace
    [[ -n "$line" ]] && pkgs+=("$line")
  done < "$manifest"

  local missing=()
  for pkg in "${pkgs[@]}"; do
    if ! pacman -Q "$pkg" &>/dev/null; then
      missing+=("$pkg")
    fi
  done

  if [ ${#missing[@]} -eq 0 ]; then
    log_ok "All ${#pkgs[@]} packages are already installed"
    return 0
  fi

  log_info "Found ${#missing[@]} missing packages out of ${#pkgs[@]} total"
  if [ "$DRY_RUN" = true ]; then
    for pkg in "${missing[@]}"; do
      printf "  -> [DRY RUN] Would install %-25s ${C_YELLOW}[ SIMULATED ]${RESET}\n" "$pkg"
    done
    return 0
  fi

  for pkg in "${missing[@]}"; do
    printf "  -> Installing %-32s " "$pkg"
    if $PKG_MGR "$pkg" >/dev/null 2>&1; then
      printf "${C_GREEN}[ OK ]${RESET}\n"
    else
      printf "${C_RED}[ FAILED ]${RESET}\n"
    fi
  done
}

# ------------------------------------------------------------------------------
# Themes & Fonts
# ------------------------------------------------------------------------------
install_themes_and_fonts() {
  log_section "Installing WhiteSur Themes & Nerd Fonts"

  if [ "$DRY_RUN" = true ]; then
    log_ok "[DRY RUN] Would clone and install WhiteSur GTK & Icon themes"
    log_ok "[DRY RUN] Would download and install Iosevka and SFMono Nerd Fonts"
    log_ok "[DRY RUN] Would update system font cache"
    return 0
  fi

  # WhiteSur GTK Theme
  local theme_dir="/tmp/WhiteSur-gtk-theme"
  rm -rf "$theme_dir"
  if git clone --depth=1 https://github.com/vinceliuice/WhiteSur-gtk-theme "$theme_dir" >/dev/null 2>&1; then
    (cd "$theme_dir" && chmod +x install.sh && ./install.sh -c dark -c light -t default -N mojave -l --darker >/dev/null 2>&1)
    rm -rf "$theme_dir"
    log_ok "WhiteSur GTK theme installed"
  else
    log_fail "Could not clone WhiteSur GTK theme"
  fi

  # WhiteSur Icon Theme
  local icon_dir="/tmp/WhiteSur-icon-theme"
  rm -rf "$icon_dir"
  if git clone --depth=1 https://github.com/vinceliuice/WhiteSur-icon-theme "$icon_dir" >/dev/null 2>&1; then
    (cd "$icon_dir" && chmod +x install.sh && ./install.sh -t default -a >/dev/null 2>&1)
    rm -rf "$icon_dir"
    log_ok "WhiteSur icon theme installed"
  else
    log_fail "Could not clone WhiteSur icon theme"
  fi

  # Fonts
  local user_fonts="$HOME/.local/share/fonts"
  mkdir -p "$user_fonts"

  # Iosevka Nerd Font
  if [ ! -d "$user_fonts/IosevkaNerdFont" ] || [ -z "$(ls -A "$user_fonts/IosevkaNerdFont" 2>/dev/null | grep -i '\.ttf')" ]; then
    mkdir -p /tmp/iosevka-pack "$user_fonts/IosevkaNerdFont"
    if curl -sLo /tmp/iosevka-pack/Iosevka.zip https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Iosevka.zip; then
      unzip -q /tmp/iosevka-pack/Iosevka.zip -d /tmp/iosevka-pack/
      mv /tmp/iosevka-pack/*.ttf "$user_fonts/IosevkaNerdFont/" 2>/dev/null || true
      rm -f "$user_fonts/IosevkaNerdFont/"*Mono*.ttf
      sudo mkdir -p /usr/share/fonts/IosevkaNerdFont
      sudo cp -r "$user_fonts/IosevkaNerdFont/"* /usr/share/fonts/IosevkaNerdFont/ 2>/dev/null || true
      rm -rf /tmp/iosevka-pack
      log_ok "Iosevka Nerd Font installed"
    fi
  else
    log_skip "Iosevka Nerd Font already installed"
  fi

  # SFMono Ligaturized Nerd Font
  if [ ! -d "$user_fonts/LigaSFMonoNerdFont" ] || [ -z "$(ls -A "$user_fonts/LigaSFMonoNerdFont" 2>/dev/null | grep -i '\.otf')" ]; then
    local sfmono_dir="/tmp/SFMono-Nerd-Font-Ligaturized"
    rm -rf "$sfmono_dir"
    if git clone --depth=1 https://github.com/shaunsingh/SFMono-Nerd-Font-Ligaturized.git "$sfmono_dir" >/dev/null 2>&1; then
      mkdir -p "$user_fonts/LigaSFMonoNerdFont"
      mv "$sfmono_dir"/*.otf "$user_fonts/LigaSFMonoNerdFont/" 2>/dev/null || true
      sudo mkdir -p /usr/share/fonts/LigaSFMonoNerdFont
      sudo cp -r "$user_fonts/LigaSFMonoNerdFont/"* /usr/share/fonts/LigaSFMonoNerdFont/ 2>/dev/null || true
      rm -rf "$sfmono_dir"
      log_ok "SFMono Ligaturized Nerd Font installed"
    fi
  else
    log_skip "SFMono Nerd Font already installed"
  fi

  if command -v fc-cache &>/dev/null; then
    fc-cache -f "$user_fonts" >/dev/null 2>&1
    log_ok "System font cache updated"
  fi
}

# ------------------------------------------------------------------------------
# Display Manager & SDDM Setup
# ------------------------------------------------------------------------------
setup_sddm() {
  log_section "Configuring SDDM Display Manager"

  if [ "$DRY_RUN" = true ]; then
    log_ok "[DRY RUN] Would disable conflicting display managers"
    log_ok "[DRY RUN] Would copy SDDM matugen-minimal theme to /usr/share/sddm/themes/"
    log_ok "[DRY RUN] Would write /etc/sddm.conf.d/10-wayland-matugen.conf and enable sddm.service"
    return 0
  fi

  # Disable conflicting DMs if present
  local dms=("lightdm" "gdm" "gdm3" "lxdm" "ly")
  for dm in "${dms[@]}"; do
    if systemctl is-enabled "$dm.service" &>/dev/null || systemctl is-active "$dm.service" &>/dev/null; then
      sudo systemctl disable "$dm.service" >/dev/null 2>&1 || true
      log_ok "Disabled conflicting display manager ($dm)"
    fi
  done

  # Deploy matugen-minimal SDDM theme
  if [ -d "$REPO_DIR/.config/sddm/themes/matugen-minimal" ]; then
    sudo mkdir -p /usr/share/sddm/themes/matugen-minimal
    sudo cp -r "$REPO_DIR/.config/sddm/themes/matugen-minimal/"* /usr/share/sddm/themes/matugen-minimal/

    # Ensure default Colors.qml exists and allow the user's wallpaper hook to sync
    # wallpaper.jpg and Colors.qml without sudo (while keeping both world-readable for sddm).
    if [ ! -f /usr/share/sddm/themes/matugen-minimal/Colors.qml ]; then
      cat <<'EOF' | sudo tee /usr/share/sddm/themes/matugen-minimal/Colors.qml >/dev/null
pragma Singleton
import QtQuick
QtObject {
    readonly property color base: "#1e1e2e"
    readonly property color crust: "#11111b"
    readonly property color mantle: "#181825"
    readonly property color text: "#cdd6f4"
    readonly property color subtext0: "#a6adc8"
    readonly property color surface0: "#313244"
    readonly property color surface1: "#45475a"
    readonly property color surface2: "#585b70"
    readonly property color mauve: "#cba6f7"
    readonly property color red: "#f38ba8"
    readonly property color peach: "#fab387"
    readonly property color blue: "#89b4fa"
    readonly property color green: "#a6e3a1"
}
EOF
    fi
    sudo chown "$USER:$(id -gn)" /usr/share/sddm/themes/matugen-minimal/wallpaper.jpg /usr/share/sddm/themes/matugen-minimal/Colors.qml
    sudo chmod 644 /usr/share/sddm/themes/matugen-minimal/wallpaper.jpg /usr/share/sddm/themes/matugen-minimal/Colors.qml

    sudo mkdir -p /etc/sddm.conf.d
    cat <<EOF | sudo tee /etc/sddm.conf.d/10-wayland-matugen.conf >/dev/null
[Theme]
Current=matugen-minimal

[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_DISABLE_WINDOWDECORATION=1
EOF
    sudo systemctl enable sddm.service -f >/dev/null 2>&1 || true
    log_ok "SDDM matugen-minimal theme enabled (Wayland)"
  else
    log_skip "SDDM theme source directory not found"
  fi
}

# ------------------------------------------------------------------------------
# GRUB Bootloader Theme Configuration
# ------------------------------------------------------------------------------
setup_grub() {
  log_section "Configuring GRUB Bootloader Theme"

  local theme_src="$REPO_DIR/.config/grub/themes/morpheus-arch"
  local theme_dst="/boot/grub/themes/morpheus-arch"
  local grub_default="/etc/default/grub"

  if [ ! -d "$theme_src" ]; then
    log_skip "GRUB theme source directory not found"
    return 0
  fi

  if ! command -v grub-mkconfig &>/dev/null || [ ! -f "$grub_default" ]; then
    log_skip "GRUB not detected on this system"
    return 0
  fi

  if [ "$DRY_RUN" = true ]; then
    log_ok "[DRY RUN] Would install GRUB theme to $theme_dst"
    log_ok "[DRY RUN] Would set GRUB_THEME & GRUB_GFXMODE in $grub_default"
    log_ok "[DRY RUN] Would run grub-mkconfig -o /boot/grub/grub.cfg"
    return 0
  fi

  sudo mkdir -p "$theme_dst/icons"
  sudo cp "$theme_src/theme.txt" "$theme_src/"*.pf2 "$theme_src/"*.png "$theme_dst/"
  sudo cp "$theme_src/icons/"*.png "$theme_dst/icons/"

  # Copy neutral fallback frame for non-Arch/Windows classes (FAT32-safe, no symlinks)
  local fallback_class
  for fallback_class in efi os submenu recovery unset; do
    sudo cp "$theme_dst/icons/neutral.png" "$theme_dst/icons/${fallback_class}.png"
  done

  # Safely set GRUB_THEME without touching kernel/resume parameters
  if grep -qE '^#?GRUB_THEME=' "$grub_default"; then
    sudo sed -i -E "s|^#?GRUB_THEME=.*|GRUB_THEME=\"${theme_dst}/theme.txt\"|" "$grub_default"
  else
    printf '\nGRUB_THEME="%s/theme.txt"\n' "$theme_dst" | sudo tee -a "$grub_default" >/dev/null
  fi

  # Prefer native 1080p on modern/Intel UEFI GOP, fall back cleanly to 1280x1024x32 on Pascal NVIDIA GOP
  local gfxmode="1920x1080x32,1920x1080,1280x1024x32,1280x720x32,auto"
  if grep -qE '^#?GRUB_GFXMODE=' "$grub_default"; then
    sudo sed -i -E "s|^#?GRUB_GFXMODE=.*|GRUB_GFXMODE=${gfxmode}|" "$grub_default"
  else
    printf 'GRUB_GFXMODE=%s\n' "$gfxmode" | sudo tee -a "$grub_default" >/dev/null
  fi

  # Ensure graphical terminal output is not forced to plain console
  sudo sed -i -E 's|^GRUB_TERMINAL_OUTPUT=console|#GRUB_TERMINAL_OUTPUT=console|' "$grub_default"

  # Hide the unused "Advanced options / recovery" submenu so Arch -> Windows are adjacent
  if grep -qE '^#?GRUB_DISABLE_RECOVERY=' "$grub_default"; then
    sudo sed -i -E 's|^#?GRUB_DISABLE_RECOVERY=.*|GRUB_DISABLE_RECOVERY=true|' "$grub_default"
  else
    printf 'GRUB_DISABLE_RECOVERY=true\n' | sudo tee -a "$grub_default" >/dev/null
  fi

  if grep -qE '^#?GRUB_DISABLE_SUBMENU=' "$grub_default"; then
    sudo sed -i -E 's|^#?GRUB_DISABLE_SUBMENU=.*|GRUB_DISABLE_SUBMENU=y|' "$grub_default"
  else
    printf 'GRUB_DISABLE_SUBMENU=y\n' | sudo tee -a "$grub_default" >/dev/null
  fi

  if sudo grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1; then
    log_ok "GRUB morpheus-arch theme enabled (/boot/grub/grub.cfg updated)"
  else
    log_fail "grub-mkconfig failed — check /etc/default/grub"
    return 1
  fi
}

# ------------------------------------------------------------------------------
# External Repositories Deployment (Neovim, Yazi)
# ------------------------------------------------------------------------------
deploy_repo() {
  local url="$1"
  local dest="$2"
  local desc="$3"

  if [ -d "$dest/.git" ]; then
    if git -C "$dest" diff --quiet 2>/dev/null; then
      git -C "$dest" pull --ff-only -q 2>/dev/null || true
      log_ok "$desc up to date"
    else
      log_skip "$desc has local modifications (skipped pull)"
    fi
  elif [ -d "$dest" ]; then
    log_info "Existing non-git directory found at $dest; backing up to $BACKUP_DIR"
    mkdir -p "$BACKUP_DIR"
    mv "$dest" "$BACKUP_DIR/$(basename "$dest")"
    if git clone "$url" "$dest" 2>/dev/null; then
      log_ok "Cloned $desc"
    else
      log_fail "Failed to clone $desc from $url"
    fi
  else
    if git clone "$url" "$dest" 2>/dev/null; then
      log_ok "Cloned $desc"
    else
      log_fail "Failed to clone $desc from $url"
    fi
  fi
}

# ------------------------------------------------------------------------------
# Dotfiles Deployment (Copy Approach)
# ------------------------------------------------------------------------------
deploy_dotfiles() {
  log_section "Deploying Dotfiles to ~/.config & ~/.local"

  if [ "$DRY_RUN" = true ]; then
    [ -f "$TARGET_CONFIG_DIR/hypr/settings.json" ] && log_ok "[DRY RUN] Would backup hypr/settings.json to $BACKUP_DIR"
    local config_folders=("btop" "darkman" "fastfetch" "fontconfig" "hypr" "kitty" "matugen" "sddm")
    for folder in "${config_folders[@]}"; do
      if [ -d "$REPO_DIR/.config/$folder" ]; then
        log_ok "[DRY RUN] Would deploy ~/.config/$folder"
      fi
    done
    log_ok "[DRY RUN] Would sync external repositories (LazyVim, Yazi)"
    log_ok "[DRY RUN] Would deploy ~/.local hierarchy"
    log_ok "[DRY RUN] Would deploy ~/.zshrc & ~/.p10k.zsh"
    log_ok "[DRY RUN] Would initialize settings and compile Hyprland Lua templates"
    log_ok "[DRY RUN] Would build and install Rust helper binaries (qs-switcher)"
    log_ok "[DRY RUN] Would deploy Hyprland AI skills"
    return 0
  fi

  mkdir -p "$TARGET_CONFIG_DIR" "$HOME/.local/bin" "$HOME/.local/share" "$HOME/.local/share/kitty/sessions"

  # Backup hypr/settings.json if it exists
  if [ -f "$TARGET_CONFIG_DIR/hypr/settings.json" ]; then
    mkdir -p "$BACKUP_DIR/hypr"
    cp "$TARGET_CONFIG_DIR/hypr/settings.json" "$BACKUP_DIR/hypr/"
  fi

  # Deploy .config folders (static dotfiles)
  local config_folders=("btop" "darkman" "fastfetch" "fontconfig" "hypr" "kitty" "matugen" "sddm")
  for folder in "${config_folders[@]}"; do
    local src="$REPO_DIR/.config/$folder"
    local dst="$TARGET_CONFIG_DIR/$folder"
    if [ -d "$src" ]; then
      mkdir -p "$dst"
      cp -r "$src/"* "$dst/" 2>/dev/null || true
      log_ok "Deployed ~/.config/$folder"
    fi
  done

  # Deploy external modular repositories
  deploy_repo "https://github.com/eyengabompongo8/lazyvim-dotfiles.git" "$TARGET_CONFIG_DIR/nvim" "Neovim (LazyVim)"
  deploy_repo "git@github.com:eyengabompongo8/yazi-config.git" "$TARGET_CONFIG_DIR/yazi" "Yazi File Manager"

  # Deploy .local tree
  if [ -d "$REPO_DIR/.local" ]; then
    cp -rP "$REPO_DIR/.local/"* "$HOME/.local/" 2>/dev/null || true
    log_ok "Deployed ~/.local hierarchy"
  fi

  # Deploy Terminal files
  local term_dir="$REPO_DIR/terminal"
  if [ -d "$term_dir" ]; then
    [ -f "$term_dir/.zshrc" ] && cp "$term_dir/.zshrc" "$HOME/.zshrc"
    [ -f "$term_dir/.p10k.zsh" ] && cp "$term_dir/.p10k.zsh" "$HOME/.p10k.zsh"
    log_ok "Deployed ~/.zshrc & ~/.p10k.zsh"
  fi

  # Initialize hypr/settings.json if not present
  if [ ! -f "$TARGET_CONFIG_DIR/hypr/settings.json" ] && [ -f "$REPO_DIR/.config/hypr/default_settings.json" ]; then
    cp "$REPO_DIR/.config/hypr/default_settings.json" "$TARGET_CONFIG_DIR/hypr/settings.json"
    log_ok "Initialized settings.json from defaults"
  elif [ -f "$BACKUP_DIR/hypr/settings.json" ]; then
    cp "$BACKUP_DIR/hypr/settings.json" "$TARGET_CONFIG_DIR/hypr/settings.json"
    log_ok "Restored user settings.json"
  fi

  # Bake Hardware variables into template
  if [ "$GPU_VENDOR" == "NVIDIA" ]; then
    local nva="\"ELECTRON_OZONE_PLATFORM_HINT,auto\",\\\\n\"__NV_PRIME_RENDER_OFFLOAD,1\",\\\\n\"__NV_PRIME_RENDER_OFFLOAD_PROVIDER,NVIDIA-G0\",\\\\n\"__GL_GSYNC_ALLOWED,0\",\\\\n\"__GL_VRR_ALLOWED,0\",\\\\n\"__GL_SHADER_DISK_CACHE,1\",\\\\n\"__GL_SHADER_DISK_CACHE_PATH,$HOME/.cache/nvidia\",\\\\n\"__GLX_VENDOR_LIBRARY_NAME,nvidia\",\\\\n\"LIBVA_DRIVER_NAME,nvidia\","
    sed -i "s|{{HARDWARE_ENV}}|$nva|g" "$TARGET_CONFIG_DIR/hypr/templates/env.lua.template" 2>/dev/null || true
  else
    sed -i "s|{{HARDWARE_ENV}}||g" "$TARGET_CONFIG_DIR/hypr/templates/env.lua.template" 2>/dev/null || true
  fi

  # Compile Hyprland Lua templates
  if [ -x "$TARGET_CONFIG_DIR/hypr/scripts/settings_watcher.sh" ]; then
    bash "$TARGET_CONFIG_DIR/hypr/scripts/settings_watcher.sh" --compile >/dev/null 2>&1 || true
    log_ok "Compiled Hyprland templates -> config/*.lua"
  fi

  # Build & install Rust helper binaries
  build_rust_tools

  # Ensure scripts are executable
  find "$TARGET_CONFIG_DIR/hypr/scripts" -type f -name "*.sh" -exec chmod +x {} + 2>/dev/null || true
  [ -d "$HOME/.local/bin" ] && chmod +x "$HOME/.local/bin/"* 2>/dev/null || true

  # Configure local git hooks if in a git repository
  if [ -d "$REPO_DIR/.git" ] && [ -d "$REPO_DIR/.githooks" ]; then
    git -C "$REPO_DIR" config core.hooksPath .githooks 2>/dev/null || true
    chmod +x "$REPO_DIR/.githooks/"* 2>/dev/null || true
    log_ok "Git repository pre-commit hooks configured (.githooks)"
  fi

  # Deploy agent skills
  deploy_skills
}

build_rust_tools() {
  local manifest="$REPO_DIR/tools/qs-switcher/Cargo.toml"
  if [ ! -f "$manifest" ]; then
    return 0
  fi

  if ! command -v cargo &>/dev/null; then
    log_skip "cargo not found; skipped building qs-switcher"
    return 0
  fi

  if cargo build --release --manifest-path "$manifest" >/dev/null 2>&1 && \
     install -Dm755 "$REPO_DIR/tools/qs-switcher/target/release/qs-switcher" "$HOME/.local/bin/qs-switcher"; then
    log_ok "Built & installed qs-switcher (~/.local/bin)"
  else
    log_fail "Failed to build qs-switcher"
  fi
}

deploy_skills() {
  if [ "$DRY_RUN" = true ]; then
    log_ok "[DRY RUN] Would deploy external AI skills (hyprland, hyprland-lua-migration, qt-qml)"
    return 0
  fi

  local skill_roots=("$TARGET_CONFIG_DIR/hypr/.agents/skills")
  if [ -d "$REPO_DIR/.git" ]; then
    skill_roots+=("$REPO_DIR/.agents/skills")
  fi

  local skills=(
    "hyprland:https://github.com/marceloeatworld/hyprland-ai-skill"
    "hyprland-lua-migration:https://github.com/dabstractor/hyprland-lua-migration"
  )

  for target_skills in "${skill_roots[@]}"; do
    mkdir -p "$target_skills"

    for entry in "${skills[@]}"; do
      local name="${entry%%:*}"
      local url="${entry#*:}"
      local dest="$target_skills/$name"

      if [ -d "$dest/.git" ]; then
        git -C "$dest" pull --ff-only -q 2>/dev/null || true
      elif [ ! -d "$dest" ]; then
        git clone --depth 1 -q "$url" "$dest" 2>/dev/null || true
      fi
    done

    # Sparse-clone official Qt QML skill from TheQtCompanyRnD/agent-skills
    local qt_repo="$target_skills/.qt-agent-skills"
    if [ -d "$qt_repo/.git" ]; then
      git -C "$qt_repo" pull --ff-only -q 2>/dev/null || true
    elif [ ! -d "$qt_repo" ]; then
      git clone --depth 1 --filter=blob:none --sparse -q \
        "https://github.com/TheQtCompanyRnD/agent-skills.git" "$qt_repo" 2>/dev/null || true
      git -C "$qt_repo" sparse-checkout set skills/qt-qml 2>/dev/null || true
    fi
    if [ -d "$qt_repo/skills/qt-qml" ]; then
      ln -sfn ".qt-agent-skills/skills/qt-qml" "$target_skills/qt-qml"
    fi
  done
  log_ok "External AI skills deployed (hyprland, hyprland-lua-migration, qt-qml)"
}

# ------------------------------------------------------------------------------
# System Services & Settings
# ------------------------------------------------------------------------------
configure_services() {
  log_section "Enabling System Services & User Daemons"

  if [ "$DRY_RUN" = true ]; then
    log_ok "[DRY RUN] Would configure GTK & Qt appearance (prefer-dark, WhiteSur-Dark)"
    log_ok "[DRY RUN] Would enable user daemons (pipewire, wireplumber, darkman)"
    log_ok "[DRY RUN] Would enable system services (NetworkManager, power-profiles-daemon)"
    return 0
  fi

  # GTK & Qt appearance
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface icon-theme 'WhiteSur-dark' 2>/dev/null || true

  # User services
  systemctl --user enable --now pipewire wireplumber pipewire-pulse 2>/dev/null || true
  systemctl --user enable --now darkman.service 2>/dev/null || true
  log_ok "User daemons enabled (pipewire, wireplumber, darkman)"

  # System services
  sudo systemctl enable NetworkManager.service >/dev/null 2>&1 || true
  sudo systemctl enable --now power-profiles-daemon.service >/dev/null 2>&1 || true
  log_ok "System services enabled (NetworkManager, power-profiles-daemon)"
}

# ------------------------------------------------------------------------------
# Execution Modes & Interactive Menu
# ------------------------------------------------------------------------------
run_full() {
  [ "$DRY_RUN" != true ] && sudo -v
  install_packages
  install_themes_and_fonts
  setup_sddm
  setup_grub
  deploy_dotfiles
  configure_services
  log_section "Installation Complete!"
  if [ "$DRY_RUN" = true ]; then
    printf " ${C_YELLOW}Dry run complete: no changes were applied to your system.${RESET}\n\n"
  else
    printf " ${C_GREEN}Your desktop environment is fully configured and ready.${RESET}\n\n"
  fi
}

run_sync() {
  deploy_dotfiles
  log_section "Sync Complete!"
  if [ "$DRY_RUN" = true ]; then
    printf " ${C_YELLOW}Dry run complete: simulated sync of configurations.${RESET}\n\n"
  else
    printf " ${C_GREEN}Configurations cleanly synchronized to ~/.config and compiled.${RESET}\n\n"
  fi
}

interactive_menu() {
  draw_header

  local options=(
    "1. 🚀 Full Installation / Update  (Packages, Themes, Fonts, SDDM, GRUB, Configs)"
    "2. ⚡ Fast Sync (Configs Only)     (Instantly copy .config & compile templates)"
    "3. 📦 Install Packages Only       (Read & install from packages.txt)"
    "4. 🎨 Install Themes & Fonts Only (WhiteSur GTK/Icons & Nerd Fonts)"
    "5. 🖥️ Configure SDDM Theme Only   (matugen-minimal Wayland login)"
    "6. 💊 Configure GRUB Theme Only   (morpheus-arch Red/Blue Pill bootloader)"
    "7. 🚪 Exit"
  )

  local choice=""
  if command -v fzf &>/dev/null; then
    choice=$(printf "%s\n" "${options[@]}" | fzf \
      --ansi \
      --layout=reverse \
      --border=rounded \
      --margin=1,2 \
      --height=13 \
      --prompt=" Select Action > " \
      --header=" Use ARROW KEYS and ENTER to choose ")
  else
    printf "Choose an option:\n"
    for opt in "${options[@]}"; do printf "  %s\n" "$opt"; done
    read -rp "Enter choice [1-7]: " raw_choice
    case "$raw_choice" in
      1) choice="1" ;;
      2) choice="2" ;;
      3) choice="3" ;;
      4) choice="4" ;;
      5) choice="5" ;;
      6) choice="6" ;;
      *) choice="7" ;;
    esac
  fi

  case "$choice" in
    *"1."* | "1") run_full ;;
    *"2."* | "2") run_sync ;;
    *"3."* | "3") [ "$DRY_RUN" != true ] && sudo -v; install_packages ;;
    *"4."* | "4") [ "$DRY_RUN" != true ] && sudo -v; install_themes_and_fonts ;;
    *"5."* | "5") [ "$DRY_RUN" != true ] && sudo -v; setup_sddm ;;
    *"6."* | "6") [ "$DRY_RUN" != true ] && sudo -v; setup_grub ;;
    *) log_info "Exiting."; exit 0 ;;
  esac
}

# ------------------------------------------------------------------------------
# Entrypoint & CLI Argument Parser
# ------------------------------------------------------------------------------
ACTION=""
for arg in "$@"; do
  case "$arg" in
    --dry-run | -n)
      DRY_RUN=true
      ;;
    --all | -a)
      ACTION="all"
      ;;
    --sync | -s | --skip-pkgs)
      ACTION="sync"
      ;;
    --pkgs | -p)
      ACTION="pkgs"
      ;;
    --themes | -t)
      ACTION="themes"
      ;;
    --sddm)
      ACTION="sddm"
      ;;
    --grub)
      ACTION="grub"
      ;;
    --help | -h)
      ACTION="help"
      ;;
  esac
done

if [ -z "$ACTION" ]; then
  if [ "$DRY_RUN" = true ]; then
    ACTION="all"
  else
    interactive_menu
    exit 0
  fi
fi

case "$ACTION" in
  all)
    draw_header
    run_full
    ;;
  sync)
    draw_header
    run_sync
    ;;
  pkgs)
    draw_header
    [ "$DRY_RUN" != true ] && sudo -v
    install_packages
    ;;
  themes)
    draw_header
    [ "$DRY_RUN" != true ] && sudo -v
    install_themes_and_fonts
    ;;
  sddm)
    draw_header
    [ "$DRY_RUN" != true ] && sudo -v
    setup_sddm
    ;;
  grub)
    draw_header
    [ "$DRY_RUN" != true ] && sudo -v
    setup_grub
    ;;
  help)
    printf "Usage: ./install.sh [OPTION] [--dry-run|-n]\n\n"
    printf "Options:\n"
    printf "  (none)              Launch interactive menu\n"
    printf "  --all, -a           Run complete installation non-interactively\n"
    printf "  --sync, -s          Fast sync configs only (skips packages & themes)\n"
    printf "  --skip-pkgs         Alias for --sync\n"
    printf "  --pkgs, -p          Install packages from packages.txt only\n"
    printf "  --themes, -t        Install WhiteSur themes and Nerd Fonts only\n"
    printf "  --sddm              Configure SDDM matugen-minimal theme only\n"
    printf "  --grub              Configure GRUB morpheus-arch theme only\n"
    printf "  --dry-run, -n       Simulate actions without modifying files or system\n"
    printf "  --help, -h          Show this help message\n"
    ;;
esac
