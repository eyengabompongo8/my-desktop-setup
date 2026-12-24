pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"
import "../WindowRegistry.js" as LayoutMath

Scope {
    id: switcherScope

    property bool isOpen: false
    property int selectedIndex: 0
    property bool isSpecialActive: false
    property string targetMonitor: ""

    property real glassAlpha: 0.70
    property color base: "#1e1e2e"
    property color text: "#cdd6f4"
    property color subtext0: "#a6adc8"
    property color subtext1: "#bac2de"
    property color surface1: "#45475a"
    property color blue: "#89b4fa"

    readonly property color cardBg: Qt.rgba(0.12, 0.12, 0.15, 0.70)
    readonly property color cardSelectedBg: Qt.rgba(0.20, 0.21, 0.26, 0.95)
    readonly property color cardBorderSelected: switcherScope.blue
    readonly property color cardBorderNormal: Qt.rgba(0.3, 0.3, 0.35, 0.35)

    readonly property string activeScreenName: {
        if (switcherScope.targetMonitor !== "") {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === switcherScope.targetMonitor) {
                    return switcherScope.targetMonitor;
                }
            }
        }
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            for (let j = 0; j < Quickshell.screens.length; j++) {
                if (Quickshell.screens[j].name === Hyprland.focusedMonitor.name) {
                    return Hyprland.focusedMonitor.name;
                }
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "";
    }

    ListModel {
        id: windowsModel
    }

    readonly property var iconOverrides: ({
        "zen": "zen-browser",
        "code": "com.visualstudio.code",
        "code-oss": "com.visualstudio.code.oss",
        "obs": "com.obsproject.Studio",
        "kitty": "kitty",
        "alacritty": "Alacritty",
        "discord": "discord",
        "spotify": "spotify",
        "nautilus": "org.gnome.Nautilus"
    })

    function resolveIcon(cls) {
        if (!cls) return "application-x-executable";
        let raw = cls.toString().trim();
        let key = raw.toLowerCase();
        if (switcherScope.iconOverrides[key]) return switcherScope.iconOverrides[key];

        if (typeof DesktopEntries !== "undefined") {
            let entry = DesktopEntries.heuristicLookup(raw) || DesktopEntries.byId(raw) || DesktopEntries.byId(key);
            if (entry && entry.icon) return entry.icon;

            if (DesktopEntries.applications && DesktopEntries.applications.values) {
                let apps = DesktopEntries.applications.values;
                for (let i = 0; i < apps.length; i++) {
                    let app = apps[i];
                    if (app && app.startupClass && app.startupClass.toLowerCase() === key) {
                        if (app.icon) return app.icon;
                    }
                }
            }
        }

        if (key.indexOf(".") !== -1) {
            let parts = key.split(".");
            let last = parts[parts.length - 1];
            if (switcherScope.iconOverrides[last]) return switcherScope.iconOverrides[last];
            if (typeof DesktopEntries !== "undefined") {
                let entry = DesktopEntries.heuristicLookup(last) || DesktopEntries.byId(last);
                if (entry && entry.icon) return entry.icon;
            }
            if (last && last.length > 2) return last;
        }

        return key;
    }

    function sendAction(args) {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/qs-switcher"].concat(args));
    }

    function applyTheme(themeObj) {
        if (!themeObj) return;
        if (typeof themeObj.glassAlpha === "number") switcherScope.glassAlpha = themeObj.glassAlpha;
        if (themeObj.base) switcherScope.base = themeObj.base;
        if (themeObj.text) switcherScope.text = themeObj.text;
        if (themeObj.subtext0) switcherScope.subtext0 = themeObj.subtext0;
        if (themeObj.subtext1) switcherScope.subtext1 = themeObj.subtext1;
        if (themeObj.surface1) switcherScope.surface1 = themeObj.surface1;
        if (themeObj.blue) switcherScope.blue = themeObj.blue;
    }

    function applySnapshot(rawLine) {
        let line = rawLine.trim();
        if (!line) return;
        let parsed;
        try {
            parsed = JSON.parse(line);
        } catch (e) {
            return;
        }

        applyTheme(parsed.theme);

        if (!parsed.visible) {
            // Keep windowsModel intact so the exit fade/scale animation shows cards smoothly.
            switcherScope.isOpen = false;
            return;
        }

        switcherScope.targetMonitor = parsed.monitor || "";
        switcherScope.isSpecialActive = Boolean(parsed.isSpecial);

        let list = Array.isArray(parsed.windows) ? parsed.windows : [];
        let sameCount = windowsModel.count === list.length;
        let needsRebuild = !sameCount;
        if (sameCount) {
            for (let i = 0; i < list.length; i++) {
                let cur = windowsModel.get(i);
                let nxt = list[i];
                if (!cur || !nxt || cur.address !== (nxt.address || "") || cur.title !== (nxt.title || "") || cur.isFloating !== Boolean(nxt.isFloating)) {
                    needsRebuild = true;
                    break;
                }
            }
        }

        if (needsRebuild) {
            windowsModel.clear();
            for (let j = 0; j < list.length; j++) {
                let w = list[j];
                let cls = w.className || "Window";
                windowsModel.append({
                    address: w.address || "",
                    className: cls,
                    title: w.title || cls,
                    icon: resolveIcon(cls),
                    isFloating: Boolean(w.isFloating)
                });
            }
        }

        let idx = typeof parsed.selectedIndex === "number" ? parsed.selectedIndex : 0;
        if (idx < 0) idx = 0;
        if (windowsModel.count > 0 && idx >= windowsModel.count) idx = windowsModel.count - 1;
        switcherScope.selectedIndex = idx;
        switcherScope.isOpen = true;
    }

    Process {
        id: switcherDaemon
        command: [Quickshell.env("HOME") + "/.local/bin/qs-switcher", "daemon"]
        running: true
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => switcherScope.applySnapshot(data)
        }
        onExited: {
            daemonRestartTimer.restart();
        }
    }

    Timer {
        id: daemonRestartTimer
        interval: 300
        repeat: false
        onTriggered: {
            switcherDaemon.running = true;
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: monitorWin
            required property var modelData
            screen: modelData

            readonly property bool isTargetScreen: monitorWin.modelData.name === switcherScope.activeScreenName
            readonly property bool isActiveOnScreen: switcherScope.isOpen && monitorWin.isTargetScreen

            property real revealOpacity: monitorWin.isActiveOnScreen ? 1.0 : 0.0
            Behavior on revealOpacity {
                NumberAnimation {
                    duration: monitorWin.isActiveOnScreen ? 135 : 95
                    easing.type: monitorWin.isActiveOnScreen ? Easing.OutCubic : Easing.InCubic
                }
            }

            property real revealScale: monitorWin.isActiveOnScreen ? 1.0 : 0.92
            Behavior on revealScale {
                NumberAnimation {
                    duration: monitorWin.isActiveOnScreen ? 200 : 100
                    easing.type: monitorWin.isActiveOnScreen ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 1.15
                }
            }

            WlrLayershell.namespace: "qs-switcher"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            focusable: false
            color: "transparent"
            visible: monitorWin.isActiveOnScreen || monitorWin.revealOpacity > 0.01

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            mask: Region {
                x: 0
                y: 0
                width: monitorWin.isActiveOnScreen ? monitorWin.width : 0
                height: monitorWin.isActiveOnScreen ? monitorWin.height : 0
            }

            readonly property real screenW: monitorWin.modelData.width > 0 ? monitorWin.modelData.width : 1920
            readonly property real screenH: monitorWin.modelData.height > 0 ? monitorWin.modelData.height : 1080
            readonly property real baseScale: LayoutMath.getScale(monitorWin.screenW, monitorWin.screenH, Config.uiScale)

            function s(val) {
                return LayoutMath.s(val, monitorWin.baseScale);
            }

            readonly property int cardWidth: monitorWin.s(96)
            readonly property int cardHeight: monitorWin.s(88)
            readonly property int cardGap: monitorWin.s(8)
            readonly property int containerPadding: monitorWin.s(10)

            readonly property int windowCount: windowsModel.count
            readonly property real maxMasterWidth: Math.max(monitorWin.s(240), monitorWin.screenW - monitorWin.s(64))
            readonly property real rawMasterWidth: monitorWin.windowCount > 0
                ? (monitorWin.windowCount * monitorWin.cardWidth) + ((monitorWin.windowCount - 1) * monitorWin.cardGap) + (monitorWin.containerPadding * 2)
                : monitorWin.s(200)
            readonly property real targetMasterWidth: Math.min(monitorWin.rawMasterWidth, monitorWin.maxMasterWidth)
            readonly property real targetMasterHeight: monitorWin.cardHeight + (monitorWin.containerPadding * 2)

            Connections {
                target: switcherScope
                function onSelectedIndexChanged() {
                    if (monitorWin.isActiveOnScreen && windowsModel.count > 0) {
                        cardList.positionViewAtIndex(switcherScope.selectedIndex, ListView.Contain);
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: monitorWin.isActiveOnScreen
                onClicked: switcherScope.sendAction(["cancel"])
            }

            Rectangle {
                id: panelBackground
                anchors.centerIn: parent
                width: monitorWin.targetMasterWidth
                height: monitorWin.targetMasterHeight
                radius: monitorWin.s(12)
                color: Qt.rgba(switcherScope.base.r, switcherScope.base.g, switcherScope.base.b, Math.max(0.75, switcherScope.glassAlpha))
                border.color: Qt.rgba(switcherScope.surface1.r, switcherScope.surface1.g, switcherScope.surface1.b, 0.55)
                border.width: 1
                clip: true
                opacity: monitorWin.revealOpacity
                scale: monitorWin.revealScale
                transformOrigin: Item.Center

                Behavior on width {
                    enabled: monitorWin.revealOpacity > 0.95
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: windowsModel.count === 0
                    text: switcherScope.isSpecialActive ? "Special Workspace Empty" : "Workspace Empty"
                    font.family: "SF Pro Text"
                    font.pixelSize: monitorWin.s(11)
                    font.weight: Font.DemiBold
                    color: switcherScope.subtext0
                }

                ListView {
                    id: cardList
                    anchors.fill: parent
                    anchors.margins: monitorWin.containerPadding
                    orientation: ListView.Horizontal
                    spacing: monitorWin.cardGap
                    model: windowsModel
                    currentIndex: switcherScope.selectedIndex
                    interactive: false
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: cardDelegate
                        required property int index
                        required property string className
                        required property string title
                        required property string icon
                        required property bool isFloating

                        width: monitorWin.cardWidth
                        height: monitorWin.cardHeight

                        readonly property bool isSelected: cardDelegate.index === switcherScope.selectedIndex

                        Rectangle {
                            anchors.fill: parent
                            radius: monitorWin.s(10)
                            color: cardDelegate.isSelected ? switcherScope.cardSelectedBg : (cardHover.containsMouse ? Qt.rgba(0.18, 0.19, 0.23, 0.8) : switcherScope.cardBg)
                            border.color: cardDelegate.isSelected ? switcherScope.cardBorderSelected : (cardHover.containsMouse ? Qt.rgba(0.4, 0.4, 0.5, 0.5) : switcherScope.cardBorderNormal)
                            border.width: cardDelegate.isSelected ? 2 : 1
                            scale: cardDelegate.isSelected ? 1.04 : 1.0
                            transformOrigin: Item.Center

                            Behavior on color { ColorAnimation { duration: 100 } }
                            Behavior on border.color { ColorAnimation { duration: 100 } }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutCubic
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: monitorWin.s(7)
                                spacing: monitorWin.s(3)

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: monitorWin.s(34)
                                    Layout.preferredHeight: monitorWin.s(34)

                                    Image {
                                        anchors.centerIn: parent
                                        width: monitorWin.s(32)
                                        height: monitorWin.s(32)
                                        source: cardDelegate.icon.startsWith("/") ? "file://" + cardDelegate.icon : "image://icon/" + cardDelegate.icon
                                        sourceSize: Qt.size(64, 64)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignHCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: cardDelegate.className
                                    font.family: "SF Pro Text"
                                    font.pixelSize: monitorWin.s(11)
                                    font.weight: cardDelegate.isSelected ? Font.Bold : Font.DemiBold
                                    color: cardDelegate.isSelected ? switcherScope.text : switcherScope.subtext0
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignHCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: cardDelegate.title
                                    font.family: "SF Pro Text"
                                    font.pixelSize: monitorWin.s(9)
                                    color: cardDelegate.isSelected ? switcherScope.subtext1 : Qt.rgba(switcherScope.subtext0.r, switcherScope.subtext0.g, switcherScope.subtext0.b, 0.65)
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                visible: cardDelegate.isFloating
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: monitorWin.s(4)
                                width: monitorWin.s(14)
                                height: monitorWin.s(14)
                                radius: monitorWin.s(7)
                                color: Qt.rgba(switcherScope.surface1.r, switcherScope.surface1.g, switcherScope.surface1.b, 0.8)

                                Text {
                                    anchors.centerIn: parent
                                    text: "F"
                                    font.family: "SF Pro Text"
                                    font.pixelSize: monitorWin.s(8)
                                    font.weight: Font.Bold
                                    color: switcherScope.text
                                }
                            }

                            MouseArea {
                                id: cardHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: switcherScope.sendAction(["select", cardDelegate.index.toString()])
                            }
                        }
                    }
                }
            }
        }
    }
}
