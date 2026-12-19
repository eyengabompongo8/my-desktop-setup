---
name: quickshell
description: >-
  Use this skill when creating, editing, debugging, linting, or porting
  Quickshell QML components, panels, popups, services, or IPC handlers in this
  dotfiles repository (e.g. Shell.qml, TopBar.qml, Main.qml, Floating.qml,
  Config.qml, MatugenColors.qml, WindowRegistry.js, qs_manager.sh).
---

# Quickshell Development Guide (`imperative-dots`)

Use this skill alongside `qt-qml` (general Qt6/QML best practices) whenever working on the Quickshell desktop shell in this repository.

## Workflow & Paths

- **Live path (edit & test here first):** `~/.config/hypr/scripts/quickshell/`
- **Repo path (sync after user approval):** `.config/hypr/scripts/quickshell/`
- **IPC / launcher wrapper:** `~/.config/hypr/scripts/qs_manager.sh` (logs calls to `/tmp/hypr_qs_debug.log`)
- Follow the **Live-First** workflow in `AGENTS.md`: apply edits to `~/.config/hypr/scripts/quickshell/`, let the user verify live, then copy approved changes into `.config/hypr/scripts/quickshell/` and run `./scripts/check.sh`.

---

## Architecture Map

### Entry Point (`Shell.qml`)
`ShellRoot` instantiates the core shell surfaces and standalone windows:
- **Core surfaces:** `Main` (central morphing popup host), `TopBar`, `Floating` (edge-triggered floating panels), `ScreenCorners`, `Osd`
- **Standalone windows:** `MonitorWindow` (`monitors/`), `EmojiWindow` (`emoji/`), `FocusTimeWindow` (`focustime/`), `CalendarWindow` (`calendar/`), `MusicWindow` (`music/`), `NbaWindow` (`nba/`)

### Popup Routing (`WindowRegistry.js`, `Main.qml`, `TopBar.qml`, `qs_manager.sh`)
- **TopBar right-panel popups** (`topbarOnly: true` in `WindowRegistry.js`): `notifications`, `battery`, `hardware`, `network`, `volume` — handled by `TopBar` (`ipc call topbar ...`), ignored by `Main`.
- **Main central/full popups:** `applauncher`, `clipboard`, `guide`, `overview`, `windowswitcher`, `windowpicker`, `wallpaper`, `settings` — registered with size/position in `WindowRegistry.js` and hosted in `Main.qml`.
- **Standalone windows:** Have their own `IpcHandler` targets (`emoji`, `monitors`, `focustime`, `calendar`, `music`, `nba`).

### Shared Helpers & Singletons
- **`Config.qml` (`pragma Singleton`):**
  - Paths: `homeDir`, `hyprDir`, `qsScriptsDir`, `cacheDir`, `settingsJsonPath` (`~/.config/hypr/settings.json`).
  - Helpers: `sh(cmd)` (via `Quickshell.execDetached`), `getSetting(key, fallback)`, `setSetting(key, value)`, `updateJsonBulk(obj)`, `getEnv(key, fallback)`, `updateEnvBulk(filePath, dict)`.
- **`MatugenColors.qml`:**
  - Reactive palette backed by `~/.config/hypr/scripts/quickshell/qs_colors.json` (mode `wallpaper`) or `themes/dark.json` / `themes/light.json`.
  - Always bind to tokens (`base`, `mantle`, `crust`, `text`, `subtext0`, `subtext1`, `surface0`–`surface2`, `overlay0`–`overlay2`, `blue`, `sapphire`, `peach`, `green`, `red`, `mauve`, `pink`, `yellow`, `maroon`, `teal`) rather than hardcoding hex colors.
- **`Scaler.qml` + `WindowRegistry.js`:**
  - Scales dimensions by resolution and `settings.json` `uiScale` via `scaler.s(px)`. Use this for widths, heights, radii, padding, and font sizes so layouts adapt cleanly across monitors.
- **Services:** `NotificationService.qml`, `SoundService.qml`, `SysData.qml`, `Caching.qml`.

---

## Live Testing, IPC & Reloading

```bash
# Force-reload Quickshell after edits
quickshell -p ~/.config/hypr/scripts/quickshell/Shell.qml ipc call main forceReload

# Toggle / open / close widgets through the standard wrapper
~/.config/hypr/scripts/qs_manager.sh toggle applauncher
~/.config/hypr/scripts/qs_manager.sh close all
```

---

## QML & Linting Guardrails

1. **No TypeScript return annotations:** `function foo(): void` fails `qmllint`. Write plain JS `function foo()`.
   - *Exception:* `IpcHandler` method **parameters** require QML types (e.g., `function handleCommand(cmd: string, arg: string)`).
2. **Formatting:** 4-space indentation (`.editorconfig`).
3. **Async I/O:** Use `Quickshell.Io` (`Process` + `StdioCollector`, `FileView`) or `Config.sh(...)`; never block the QML UI thread.
4. **Lint before finishing:**
   ```bash
   # Quick single-file check (uses repo .qmllint.ini)
   /usr/lib/qt6/bin/qmllint ~/.config/hypr/scripts/quickshell/<path/to/File.qml>

   # Full repo suite (after syncing to dotfiles)
   ./scripts/check.sh
   ```
5. **Porting from upstream repos (e.g. `serpantinum`):**
   - Adapt upstream color tokens to `MatugenColors.qml`.
   - Adapt fixed pixel sizes to `Scaler.qml` (`s(...)`).
   - Register new central or topbar popups in `WindowRegistry.js` and wire toggles into `qs_manager.sh` (or add a standalone window to `Shell.qml`).
