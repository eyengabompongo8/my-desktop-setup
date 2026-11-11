import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import "../"

Item {
    id: centerBox
    y: 0

    property var barWindow
    property var state
    property var centerHideTimer
    property var centerHoverCloseTimer
    property real leftBound: 0
    property real rightBound: 0

    property bool isHovered: centerMouse.containsMouse || centerHoverTracker.hovered
    readonly property bool isPillHovered: centerHoverTracker.hovered ||
                                          centerMouse.containsMouse ||
                                          mediaInfoMouse.containsMouse ||
                                          centerBoxDragArea.containsMouse ||
                                          centerBoxDragArea.pressed

    MatugenColors { id: mocha }

    function getPlayerIcon(source, playerName) {
        var s = (source || playerName || "").toLowerCase();
        if (s.indexOf("spotify") !== -1) return "󰓇";
        if (s.indexOf("firefox") !== -1 || s.indexOf("librewolf") !== -1 || s.indexOf("waterfox") !== -1) return "󰈹";
        if (s.indexOf("chrome") !== -1 || s.indexOf("chromium") !== -1 || s.indexOf("brave") !== -1 || s.indexOf("edge") !== -1) return "󰊯";
        if (s.indexOf("mpv") !== -1 || s.indexOf("celluloid") !== -1 || s.indexOf("vlc") !== -1) return "󰕼";
        if (s.indexOf("amberol") !== -1 || s.indexOf("rhythmbox") !== -1 || s.indexOf("audacious") !== -1 || s.indexOf("music") !== -1) return "󰎆";
        if (s.indexOf("discord") !== -1 || s.indexOf("vesktop") !== -1) return "󰙯";
        return "󰎈";
    }

    readonly property real targetHeight: (centerBox.barWindow.isCenterHidden || !showLayout) ? 0 : centerBox.barWindow.barHeight
    property real animHeight: targetHeight
    Behavior on animHeight {
        SpringAnimation {
            spring: 3.6
            damping: 0.32
            epsilon: 0.25
        }
    }

    height: animHeight
    width: centerRow.implicitWidth + centerBox.barWindow.s(28)
    Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

    HoverHandler {
        id: centerHoverTracker
        onHoveredChanged: {
            if (hovered) {
                if (centerBox.centerHoverCloseTimer) centerBox.centerHoverCloseTimer.stop();
                centerBox.barWindow.useCenterGraceTimer = false;
                if (centerBox.centerHideTimer) centerBox.centerHideTimer.stop();
            } else {
                if (!centerBox.isPillHovered) {
                    if (centerBox.centerHoverCloseTimer) centerBox.centerHoverCloseTimer.restart();
                    centerBox.barWindow.kickCenterTimer();
                }
            }
        }
    }

    MouseArea {
        id: centerBoxDragArea
        anchors.fill: parent
        anchors.margins: -centerBox.barWindow.s(6)
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        z: -1
        onEntered: {
            if (centerBox.centerHoverCloseTimer) centerBox.centerHoverCloseTimer.stop();
            centerBox.barWindow.useCenterGraceTimer = false;
            if (centerBox.centerHideTimer) centerBox.centerHideTimer.stop();
        }
        onExited: {
            if (!centerBox.isPillHovered) {
                if (centerBox.centerHoverCloseTimer) centerBox.centerHoverCloseTimer.restart();
                centerBox.barWindow.kickCenterTimer();
            }
        }
    }

    IslandBackground {
        overshootExtension: centerBox.barWindow.s(40)
        hasTopLeftEar: true
        hasTopRightEar: true
        hasBottomLeftEar: false
        hasBottomRightEar: false
        earRadius: centerBox.barWindow.s(14)
        bottomRadius: centerBox.barWindow.s(14)
        fillColor: centerBox.isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.85) : Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, centerBox.isHovered ? 0.18 : 0.12)
        Behavior on fillColor { ColorAnimation { duration: 200 } }
        Behavior on strokeColor { ColorAnimation { duration: 200 } }
    }

    x: Math.max(centerBox.leftBound + centerBox.barWindow.s(16), (centerBox.leftBound + centerBox.rightBound - width) / 2)
    Behavior on x { enabled: !centerBox.barWindow.isCenterHidden; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

    property bool showLayout: false
    opacity: showLayout ? Math.max(0, Math.min(1.0, animHeight / centerBox.barWindow.s(30))) : 0.0
    scale: 0.94 + 0.06 * opacity
    transformOrigin: Item.Top
    visible: animHeight > 1

    Timer {
        running: centerBox.state && centerBox.state.isStartupReady
        interval: 150
        onTriggered: centerBox.showLayout = true
    }

    Item {
        id: centerContentContainer
        anchors.fill: parent
        clip: true

        Row {
            id: centerRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            height: centerBox.barWindow.barHeight
            spacing: centerBox.barWindow.s(12)

        // 1. Dynamic Media Section
        Row {
            id: mediaSection
            anchors.verticalCenter: parent.verticalCenter
            spacing: centerBox.barWindow.s(10)
            visible: centerBox.state && centerBox.state.isMediaActive
            opacity: (centerBox.state && centerBox.state.isMediaActive) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 300 } }

            MouseArea {
                id: mediaInfoMouse
                width: infoLayout.width
                height: centerBox.barWindow.barHeight
                hoverEnabled: true
                onEntered: centerBox.barWindow.handleCenterHover("music", true)
                onExited: centerBox.barWindow.handleCenterHover("music", false)
                onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle music"])

                Row {
                    id: infoLayout
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: centerBox.barWindow.s(10)

                    scale: mediaInfoMouse.containsMouse ? 1.02 : 1.0
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

                    Item {
                        id: mediaThumbWrapper
                        width: centerBox.barWindow.s(28); height: centerBox.barWindow.s(28)

                        readonly property bool hasRealArt: Boolean(centerBox.state && centerBox.state.displayArtUrl && centerBox.state.displayArtUrl !== "" && !String(centerBox.state.displayArtUrl).endsWith("placeholder_blank.png"))

                        // Base placeholder background & default player icon
                        Rectangle {
                            anchors.fill: parent
                            radius: centerBox.barWindow.s(8)
                            color: mediaThumbWrapper.hasRealArt ? mocha.surface1 : Qt.rgba(mocha.blue.r, mocha.blue.g, mocha.blue.b, 0.15)
                            clip: true

                            Text {
                                anchors.centerIn: parent
                                text: centerBox.getPlayerIcon(centerBox.state ? (centerBox.state.displaySource || (centerBox.state.musicData && centerBox.state.musicData.source) || "") : "", centerBox.state ? (centerBox.state.displayPlayerName || (centerBox.state.musicData && centerBox.state.musicData.playerName) || "") : "")
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: centerBox.barWindow.s(16)
                                color: (centerBox.state && centerBox.state.musicData.status === "Playing") ? mocha.blue : mocha.subtext0
                                visible: !mediaThumbWrapper.hasRealArt
                            }
                        }

                        // Rounded Mask for art & tint
                        Rectangle {
                            id: mediaArtMask
                            anchors.fill: parent
                            radius: centerBox.barWindow.s(8)
                            visible: false
                            layer.enabled: true
                        }

                        // Content Layer
                        Item {
                            id: mediaArtContent
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true

                            Image {
                                anchors.fill: parent
                                source: mediaThumbWrapper.hasRealArt ? centerBox.state.displayArtUrl : ""
                                fillMode: Image.PreserveAspectCrop
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(mocha.blue.r, mocha.blue.g, mocha.blue.b, 0.2)
                            }
                        }

                        // Masked Effect
                        MultiEffect {
                            anchors.fill: parent
                            source: mediaArtContent
                            maskEnabled: true
                            maskSource: mediaArtMask
                            opacity: (mediaThumbWrapper.hasRealArt && centerBox.state && centerBox.state.displayArtUrl && centerBox.state.displayArtUrl !== "") ? 1.0 : 0.0
                        }

                        // Border overlay with matching corner radius
                        Rectangle {
                            anchors.fill: parent
                            radius: centerBox.barWindow.s(8)
                            color: "transparent"
                            border.width: (centerBox.state && centerBox.state.musicData.status === "Playing") ? 1 : 0
                            border.color: mocha.blue
                        }
                    }
                    Column {
                        spacing: -2
                        anchors.verticalCenter: parent.verticalCenter
                        property real maxColWidth: centerBox.barWindow.width < 1920 ? centerBox.barWindow.s(110) : centerBox.barWindow.s(160)
                        width: maxColWidth

                        Text {
                            text: centerBox.state ? centerBox.state.displayTitle : "";
                            font.family: "SF Pro Text";
                            font.weight: Font.Black;
                            font.pixelSize: centerBox.barWindow.s(12);
                            color: mocha.text;
                            width: parent.width
                            elide: Text.ElideRight;
                        }
                        Text {
                            text: centerBox.state ? centerBox.state.displayTime : "";
                            font.family: "SF Pro Text";
                            font.weight: Font.Black;
                            font.pixelSize: centerBox.barWindow.s(9);
                            color: mocha.text;
                            width: parent.width
                            elide: Text.ElideRight;
                        }
                    }
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: centerBox.barWindow.s(6)
                Item {
                    width: centerBox.barWindow.s(20); height: centerBox.barWindow.s(20);
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        anchors.centerIn: parent; text: "󰒮"; font.family: "SF Pro "; font.pixelSize: centerBox.barWindow.s(22);
                        color: mocha.text;
                        Behavior on color { ColorAnimation { duration: 150 } }
                        scale: prevMouse.containsMouse ? 1.1 : 1.0
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        id: prevMouse; hoverEnabled: true; anchors.fill: parent
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "previous"]);
                            if (centerBox.state) centerBox.state.refreshMusic();
                        }
                    }
                }
                Item {
                    width: centerBox.barWindow.s(24); height: centerBox.barWindow.s(24);
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        anchors.centerIn: parent; text: (centerBox.state && centerBox.state.musicData.status === "Playing") ? "󰏤" : "󰐊"; font.family: "SF Pro "; font.pixelSize: centerBox.barWindow.s(26);
                        color: mocha.text;
                        Behavior on color { ColorAnimation { duration: 150 } }
                        scale: playMouse.containsMouse ? 1.15 : 1.0
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        id: playMouse; hoverEnabled: true; anchors.fill: parent
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "play-pause"]);
                            if (centerBox.state) centerBox.state.refreshMusic();
                        }
                    }
                }
                Item {
                    width: centerBox.barWindow.s(20); height: centerBox.barWindow.s(20);
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        anchors.centerIn: parent; text: "󰒭"; font.family: "SF Pro "; font.pixelSize: centerBox.barWindow.s(22);
                        color: mocha.text;
                        Behavior on color { ColorAnimation { duration: 150 } }
                        scale: nextMouse.containsMouse ? 1.1 : 1.0
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        id: nextMouse; hoverEnabled: true; anchors.fill: parent
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "next"]);
                            if (centerBox.state) centerBox.state.refreshMusic();
                        }
                    }
                }
            }
        }

        // Divider 1 (between media and clock)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: centerBox.barWindow.s(18)
            color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.15)
            visible: centerBox.state && centerBox.state.isMediaActive
        }

        // 2. Clock & Weather Section
        Item {
            id: clockWeatherSection
            width: centerLayout.implicitWidth
            height: centerBox.barWindow.barHeight

            MouseArea {
                id: centerMouse
                anchors.fill: parent
                hoverEnabled: true
                onEntered: centerBox.barWindow.handleCenterHover("calendar", true)
                onExited: centerBox.barWindow.handleCenterHover("calendar", false)
                onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle calendar"])
            }

            RowLayout {
                id: centerLayout
                anchors.centerIn: parent
                spacing: centerBox.barWindow.s(18)

                ColumnLayout {
                    spacing: -2
                    Text {
                        text: centerBox.state ? centerBox.state.timeStr : "";
                        Layout.alignment: Qt.AlignLeft;
                        font.family: "SF Pro Display";
                        font.pixelSize: centerBox.barWindow.s(15);
                        font.weight: Font.Black;
                        color: mocha.blue
                    }
                    Text {
                        text: centerBox.state ? centerBox.state.dateStr : "";
                        Layout.alignment: Qt.AlignLeft;
                        font.family: "SF Pro Text";
                        font.pixelSize: centerBox.barWindow.s(10);
                        font.weight: Font.Bold;
                        color: mocha.subtext0
                    }
                }

                RowLayout {
                    spacing: centerBox.barWindow.s(6)
                    Text {
                        text: centerBox.state ? centerBox.state.weatherIcon : "";
                        Layout.alignment: Qt.AlignVCenter;
                        font.family: "SF Pro ";
                        font.pixelSize: centerBox.barWindow.s(20);
                        color: Qt.tint(centerBox.state ? centerBox.state.weatherHex : mocha.yellow, Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.4))
                    }
                    Text {
                        text: centerBox.state ? centerBox.state.weatherTemp : "--°";
                        Layout.alignment: Qt.AlignVCenter;
                        font.family: "SF Pro Text";
                        font.pixelSize: centerBox.barWindow.s(14);
                        font.weight: Font.Black;
                        color: mocha.peach
                    }
                }
            }
        }

        // Divider 2 (between clock and tray)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: centerBox.barWindow.s(18)
            color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.15)
            visible: trayRepeater.count > 0
        }

        // 3. System Tray Section
        Row {
            id: traySection
            anchors.verticalCenter: parent.verticalCenter
            spacing: centerBox.barWindow.s(8)
            visible: trayRepeater.count > 0

            Repeater {
                id: trayRepeater
                model: SystemTray.items
                delegate: Image {
                    id: trayIcon
                    source: modelData.icon || ""
                    fillMode: Image.PreserveAspectFit

                    sourceSize: Qt.size(centerBox.barWindow.s(16), centerBox.barWindow.s(16))
                    width: centerBox.barWindow.s(16)
                    height: centerBox.barWindow.s(16)
                    anchors.verticalCenter: parent.verticalCenter

                    property bool isHovered: trayMouse.containsMouse
                    property bool initAnimTrigger: false
                    opacity: initAnimTrigger ? (isHovered ? 1.0 : 0.8) : 0.0
                    scale: initAnimTrigger ? (isHovered ? 1.15 : 1.0) : 0.0

                    Component.onCompleted: {
                        if (centerBox.state && !centerBox.state.startupCascadeFinished) {
                            trayAnimTimer.interval = index * 50;
                            trayAnimTimer.start();
                        } else {
                            initAnimTrigger = true;
                        }
                    }
                    Timer {
                        id: trayAnimTimer
                        running: false
                        repeat: false
                        onTriggered: trayIcon.initAnimTrigger = true
                    }

                    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                    QsMenuAnchor {
                        id: menuAnchor
                        anchor.window: centerBox.barWindow
                        anchor.item: trayIcon
                        menu: modelData.menu
                    }

                    MouseArea {
                        id: trayMouse
                        anchors.fill: parent
                        anchors.margins: -centerBox.barWindow.s(4)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                if (modelData.onlyMenu) {
                                    menuAnchor.open();
                                } else if (modelData.id && modelData.id.toLowerCase().indexOf("spotify") !== -1 && (modelData.hasMenu || modelData.menu)) {
                                    menuAnchor.open();
                                } else if (typeof modelData.activate === "function") {
                                    modelData.activate();
                                } else if (modelData.hasMenu || modelData.menu) {
                                    menuAnchor.open();
                                }
                            } else if (mouse.button === Qt.MiddleButton) {
                                if (typeof modelData.secondaryActivate === "function") {
                                    modelData.secondaryActivate();
                                }
                            } else if (mouse.button === Qt.RightButton) {
                                if (modelData.hasMenu || modelData.menu) {
                                    menuAnchor.open();
                                } else if (typeof modelData.activate === "function") {
                                    modelData.activate();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
}
