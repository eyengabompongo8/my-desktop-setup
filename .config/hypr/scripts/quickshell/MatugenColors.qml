import QtQuick

Item {
    id: root
    visible: false

    readonly property real glassAlpha: MatugenTheme.glassAlpha

    // Explicitly typed as 'color' for strict QML binding
    readonly property color base: MatugenTheme.base
    readonly property color mantle: MatugenTheme.mantle
    readonly property color crust: MatugenTheme.crust
    readonly property color text: MatugenTheme.text
    readonly property color subtext0: MatugenTheme.subtext0
    readonly property color subtext1: MatugenTheme.subtext1
    readonly property color surface0: MatugenTheme.surface0
    readonly property color surface1: MatugenTheme.surface1
    readonly property color surface2: MatugenTheme.surface2
    readonly property color overlay0: MatugenTheme.overlay0
    readonly property color overlay1: MatugenTheme.overlay1
    readonly property color overlay2: MatugenTheme.overlay2
    readonly property color blue: MatugenTheme.blue
    readonly property color sapphire: MatugenTheme.sapphire
    readonly property color peach: MatugenTheme.peach
    readonly property color green: MatugenTheme.green
    readonly property color red: MatugenTheme.red
    readonly property color mauve: MatugenTheme.mauve
    readonly property color pink: MatugenTheme.pink
    readonly property color yellow: MatugenTheme.yellow
    readonly property color maroon: MatugenTheme.maroon
    readonly property color teal: MatugenTheme.teal

    readonly property string themeMode: MatugenTheme.themeMode
    readonly property string rawJson: MatugenTheme.rawJson

    function setThemeMode(mode) {
        MatugenTheme.setThemeMode(mode);
    }

    function cycleThemeMode() {
        MatugenTheme.cycleThemeMode();
    }
}
