import QtQuick
import Quickshell.Io

Item {
    id: root

    property real glassAlpha: 0.70

    // Explicitly typed as 'color' for strict QML binding
    property color base: Qt.alpha("#1e1e2e", glassAlpha)
    property color mantle: "#181825"
    property color crust: "#11111b"
    property color text: "#cdd6f4"
    property color subtext0: "#a6adc8"
    property color subtext1: "#bac2de"
    property color surface0: Qt.alpha("#313244", 0.25)
    property color surface1: Qt.alpha("#45475a", 0.35)
    property color surface2: Qt.alpha("#585b70", 0.45)
    property color overlay0: "#6c7086"
    property color overlay1: "#7f849c"
    property color overlay2: "#9399b2"
    property color blue: "#89b4fa"
    property color sapphire: "#74c7ec"
    property color peach: "#fab387"
    property color green: "#a6e3a1"
    property color red: "#f38ba8"
    property color mauve: "#cba6f7"
    property color pink: "#f5c2e7"
    property color yellow: "#f9e2af"
    property color maroon: "#eba0ac"
    property color teal: "#94e2d5"

    property string themeMode: "wallpaper"
    property string rawJson: ""

    function setThemeMode(mode) {
        let valid = (mode === "dark" || mode === "light") ? mode : "wallpaper";
        root.themeMode = valid;
        themeWriter.command = [
            "bash", "-c",
            "mkdir -p \"$HOME/.local/state/quickshell\" && printf '%s\\n' \"$1\" > \"$HOME/.local/state/quickshell/theme_mode.tmp\" && mv \"$HOME/.local/state/quickshell/theme_mode.tmp\" \"$HOME/.local/state/quickshell/theme_mode\"",
            "_", valid
        ];
        themeWriter.running = true;
    }

    function cycleThemeMode() {
        let next = "wallpaper";
        if (root.themeMode === "wallpaper") next = "dark";
        else if (root.themeMode === "dark") next = "light";
        setThemeMode(next);
    }

    Process {
        id: themeWriter
        running: false
        onExited: {
            themeReader.running = false;
            themeReader.running = true;
        }
    }

    Process {
        id: themeReader
        command: [
            "bash", "-c",
            "mode=$(cat \"$HOME/.local/state/quickshell/theme_mode\" 2>/dev/null | tr -d '[:space:]'); " +
            "case \"$mode\" in " +
            "dark) file=\"$HOME/.config/hypr/scripts/quickshell/themes/dark.json\" ;; " +
            "light) file=\"$HOME/.config/hypr/scripts/quickshell/themes/light.json\" ;; " +
            "*) mode='wallpaper'; file=\"$HOME/.config/hypr/scripts/quickshell/qs_colors.json\" ;; " +
            "esac; " +
            "printf '%s\\n' \"$mode\"; " +
            "cat \"$file\" 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = this.text;
                if (!raw || raw.trim() === "") return;
                let nlIdx = raw.indexOf("\n");
                if (nlIdx === -1) return;

                let mode = raw.substring(0, nlIdx).trim();
                let txt = raw.substring(nlIdx + 1).trim();

                if (mode !== "" && mode !== root.themeMode) {
                    root.themeMode = mode;
                }

                let cacheKey = mode + "\n" + txt;
                if (txt !== "" && cacheKey !== root.rawJson) {
                    root.rawJson = cacheKey;
                    try {
                        let c = JSON.parse(txt);
                        root.glassAlpha = (c.glassAlpha !== undefined) ? c.glassAlpha : 0.70;
                        if (c.base) root.base = Qt.alpha(c.base, root.glassAlpha);
                        if (c.mantle) root.mantle = c.mantle;
                        if (c.crust) root.crust = c.crust;
                        if (c.text) root.text = c.text;
                        if (c.subtext0) root.subtext0 = c.subtext0;
                        if (c.subtext1) root.subtext1 = c.subtext1;
                        if (c.surface0) root.surface0 = Qt.alpha(c.surface0, 0.25);
                        if (c.surface1) root.surface1 = Qt.alpha(c.surface1, 0.35);
                        if (c.surface2) root.surface2 = Qt.alpha(c.surface2, 0.45);
                        if (c.overlay0) root.overlay0 = c.overlay0;
                        if (c.overlay1) root.overlay1 = c.overlay1;
                        if (c.overlay2) root.overlay2 = c.overlay2;
                        if (c.blue) root.blue = c.blue;
                        if (c.sapphire) root.sapphire = c.sapphire;
                        if (c.peach) root.peach = c.peach;
                        if (c.green) root.green = c.green;
                        if (c.red) root.red = c.red;
                        if (c.mauve) root.mauve = c.mauve;
                        if (c.pink) root.pink = c.pink;
                        if (c.yellow) root.yellow = c.yellow;
                        if (c.maroon) root.maroon = c.maroon;
                        if (c.teal) root.teal = c.teal;
                    } catch(e) {}
                }
            }
        }
    }

    Timer {
        interval: 1000 
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: themeReader.running = true
    }
}
