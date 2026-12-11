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
    property bool unifiedMode: false
    property real leftBound: 0
    property real rightBound: 0

    property bool isHovered: centerMouse.containsMouse || centerHoverTracker.hovered
    readonly property bool isPillHovered: centerHoverTracker.hovered ||
                                          centerMouse.containsMouse ||
                                          mediaInfoMouse.containsMouse ||
                                          centerBoxDragArea.containsMouse ||
                                          centerBoxDragArea.pressed

    MatugenColors { id: mocha }

    readonly property real pillRadius: centerBox.barWindow.s(8)
    readonly property color pillBg: Qt.alpha(mocha.surface0, 0.52)
    readonly property color pillBgHover: Qt.alpha(mocha.surface1, 0.72)
    readonly property color hairline: Qt.alpha(mocha.text, 0.09)
    readonly property color hairlineHover: Qt.alpha(mocha.text, 0.18)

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
    width: centerRow.implicitWidth + centerBox.barWindow.s(24)
    Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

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

    Item {
        id: centerBgHost
        z: -1
        readonly property real t: centerBox.barWindow.unifiedExpand
        readonly property real targetX: centerBox.leftBound - centerBox.x
        readonly property real targetWidth: Math.max(centerBox.width, centerBox.rightBound - centerBox.leftBound)
        x: targetX * t
        y: 0
        width: centerBox.width + (targetWidth - centerBox.width) * t
        height: centerBox.height

        IslandBackground {
            overshootExtension: centerBox.barWindow.s(40)
            hasTopLeftEar: true
            hasTopRightEar: true
            hasBottomLeftEar: false
            hasBottomRightEar: false
            earRadius: centerBox.barWindow.s(14)
            bottomRadius: centerBox.barWindow.s(14)
            fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, centerBox.isHovered ? 0.80 : 0.75)
            strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, centerBox.isHovered ? 0.18 : 0.12)
            opacity: centerBox.barWindow.unifiedSettled ? 0.0 : 1.0
            visible: opacity > 0.01
            Behavior on fillColor { ColorAnimation { duration: 180 } }
            Behavior on strokeColor { ColorAnimation { duration: 180 } }
        }
    }

    x: centerBox.unifiedMode
        ? (centerBox.leftBound + centerBox.barWindow.s(2))
        : Math.max(centerBox.leftBound + centerBox.barWindow.s(16), (centerBox.leftBound + centerBox.rightBound - width) / 2)
    Behavior on x { enabled: !centerBox.barWindow.isCenterHidden; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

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
            spacing: centerBox.barWindow.s(10)

            // 1. Dynamic Media Section
            Row {
                id: mediaSection
                anchors.verticalCenter: parent.verticalCenter
                spacing: centerBox.barWindow.s(8)
                visible: centerBox.state && centerBox.state.isMediaActive
                opacity: (centerBox.state && centerBox.state.isMediaActive) ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 240 } }

                Rectangle {
                    id: mediaInfoPill
                    width: infoLayout.implicitWidth + centerBox.barWindow.s(12)
                    height: centerBox.barWindow.s(30)
                    anchors.verticalCenter: parent.verticalCenter
                    radius: centerBox.pillRadius
                    readonly property bool isMusicOpen: Boolean(centerBox.state && centerBox.state.activeWidget === "music")

                    color: isMusicOpen
                        ? Qt.alpha(mocha.blue, 0.16)
                        : (mediaInfoMouse.containsMouse ? centerBox.pillBgHover : "transparent")
                    border.width: 1
                    border.color: isMusicOpen
                        ? Qt.alpha(mocha.blue, 0.45)
                        : (mediaInfoMouse.containsMouse ? centerBox.hairlineHover : "transparent")
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Row {
                        id: infoLayout
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: centerBox.barWindow.s(4)
                        spacing: centerBox.barWindow.s(8)

                        Item {
                            id: mediaThumbWrapper
                            width: centerBox.barWindow.s(24)
                            height: centerBox.barWindow.s(24)
                            anchors.verticalCenter: parent.verticalCenter

                            readonly property bool hasRealArt: Boolean(centerBox.state && centerBox.state.displayArtUrl && centerBox.state.displayArtUrl !== "" && !String(centerBox.state.displayArtUrl).endsWith("placeholder_blank.png"))
                            readonly property bool isPlaying: Boolean(centerBox.state && centerBox.state.musicData.status === "Playing")

                            // Base placeholder background & default player icon
                            Rectangle {
                                anchors.fill: parent
                                radius: centerBox.barWindow.s(6)
                                color: mediaThumbWrapper.hasRealArt ? mocha.surface1 : Qt.alpha(mocha.blue, 0.16)
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    text: centerBox.getPlayerIcon(centerBox.state ? (centerBox.state.displaySource || (centerBox.state.musicData && centerBox.state.musicData.source) || "") : "", centerBox.state ? (centerBox.state.displayPlayerName || (centerBox.state.musicData && centerBox.state.musicData.playerName) || "") : "")
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: centerBox.barWindow.s(14)
                                    color: mediaThumbWrapper.isPlaying ? mocha.blue : mocha.subtext0
                                    visible: !mediaThumbWrapper.hasRealArt
                                }
                            }

                            // Rounded Mask for art & tint
                            Rectangle {
                                id: mediaArtMask
                                anchors.fill: parent
                                radius: centerBox.barWindow.s(6)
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
                                    color: Qt.alpha(mocha.blue, 0.12)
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
                                radius: centerBox.barWindow.s(6)
                                color: "transparent"
                                border.width: 1
                                border.color: mediaThumbWrapper.isPlaying ? Qt.alpha(mocha.blue, 0.70) : centerBox.hairline
                            }
                        }

                        Column {
                            spacing: -1
                            anchors.verticalCenter: parent.verticalCenter
                            property real maxColWidth: centerBox.barWindow.width < 1920 ? centerBox.barWindow.s(110) : centerBox.barWindow.s(150)
                            width: Math.min(Math.max(titleTxt.implicitWidth, timeTxt.implicitWidth), maxColWidth)

                            Text {
                                id: titleTxt
                                text: centerBox.state ? centerBox.state.displayTitle : ""
                                font.family: "SF Compact Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: centerBox.barWindow.s(13)
                                color: mocha.text
                                width: parent.width
                                elide: Text.ElideRight
                            }
                            Text {
                                id: timeTxt
                                text: centerBox.state ? centerBox.state.displayTime : ""
                                font.family: "SF Compact Text"
                                font.weight: Font.Medium
                                font.pixelSize: centerBox.barWindow.s(10)
                                color: mocha.subtext0
                                width: parent.width
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: mediaInfoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: centerBox.barWindow.handleCenterHover("music", true)
                        onExited: centerBox.barWindow.handleCenterHover("music", false)
                        onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle music"])
                    }
                }

                // Transport Controls
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: centerBox.barWindow.s(3)

                    Rectangle {
                        width: centerBox.barWindow.s(24)
                        height: centerBox.barWindow.s(24)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: centerBox.barWindow.s(6)
                        color: prevMouse.containsMouse ? centerBox.pillBgHover : "transparent"
                        border.width: 1
                        border.color: prevMouse.containsMouse ? centerBox.hairlineHover : "transparent"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰒮"
                            font.family: "SF Pro "
                            font.pixelSize: centerBox.barWindow.s(16)
                            color: prevMouse.containsMouse ? mocha.text : mocha.subtext1
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                        MouseArea {
                            id: prevMouse
                            hoverEnabled: true
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["playerctl", "previous"]);
                                if (centerBox.state) centerBox.state.refreshMusic();
                            }
                        }
                    }

                    Rectangle {
                        readonly property bool isPlaying: Boolean(centerBox.state && centerBox.state.musicData.status === "Playing")
                        width: centerBox.barWindow.s(26)
                        height: centerBox.barWindow.s(26)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: centerBox.barWindow.s(7)
                        color: playMouse.containsMouse
                            ? Qt.alpha(mocha.blue, 0.24)
                            : (isPlaying ? Qt.alpha(mocha.blue, 0.14) : centerBox.pillBg)
                        border.width: 1
                        border.color: playMouse.containsMouse
                            ? Qt.alpha(mocha.blue, 0.55)
                            : (isPlaying ? Qt.alpha(mocha.blue, 0.34) : centerBox.hairline)
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: parent.isPlaying ? "󰏤" : "󰐊"
                            font.family: "SF Pro "
                            font.pixelSize: centerBox.barWindow.s(17)
                            color: parent.isPlaying ? mocha.blue : mocha.text
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                        MouseArea {
                            id: playMouse
                            hoverEnabled: true
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["playerctl", "play-pause"]);
                                if (centerBox.state) centerBox.state.refreshMusic();
                            }
                        }
                    }

                    Rectangle {
                        width: centerBox.barWindow.s(24)
                        height: centerBox.barWindow.s(24)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: centerBox.barWindow.s(6)
                        color: nextMouse.containsMouse ? centerBox.pillBgHover : "transparent"
                        border.width: 1
                        border.color: nextMouse.containsMouse ? centerBox.hairlineHover : "transparent"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰒭"
                            font.family: "SF Pro "
                            font.pixelSize: centerBox.barWindow.s(16)
                            color: nextMouse.containsMouse ? mocha.text : mocha.subtext1
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                        MouseArea {
                            id: nextMouse
                            hoverEnabled: true
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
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
                height: centerBox.barWindow.s(16)
                color: Qt.alpha(mocha.text, 0.10)
                visible: centerBox.state && centerBox.state.isMediaActive
            }

            // 2. Clock & Weather Section
            Rectangle {
                id: clockWeatherSection
                width: centerLayout.implicitWidth + centerBox.barWindow.s(14)
                height: centerBox.barWindow.s(30)
                anchors.verticalCenter: parent.verticalCenter
                radius: centerBox.pillRadius
                readonly property bool isCalendarOpen: Boolean(centerBox.state && centerBox.state.activeWidget === "calendar")

                color: isCalendarOpen
                    ? Qt.alpha(mocha.blue, 0.16)
                    : (centerMouse.containsMouse ? centerBox.pillBgHover : "transparent")
                border.width: 1
                border.color: isCalendarOpen
                    ? Qt.alpha(mocha.blue, 0.45)
                    : (centerMouse.containsMouse ? centerBox.hairlineHover : "transparent")
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                MouseArea {
                    id: centerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: centerBox.barWindow.handleCenterHover("calendar", true)
                    onExited: centerBox.barWindow.handleCenterHover("calendar", false)
                    onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle calendar"])
                }

                RowLayout {
                    id: centerLayout
                    anchors.centerIn: parent
                    spacing: centerBox.barWindow.s(12)

                    ColumnLayout {
                        spacing: -2
                        Text {
                            text: centerBox.state ? centerBox.state.timeStr : ""
                            Layout.alignment: Qt.AlignLeft
                            font.family: "SF Compact Display"
                            font.pixelSize: centerBox.barWindow.s(16)
                            font.weight: Font.Bold
                            color: mocha.text
                        }
                        Text {
                            text: centerBox.state ? centerBox.state.dateStr : ""
                            Layout.alignment: Qt.AlignLeft
                            font.family: "SF Compact Text"
                            font.pixelSize: centerBox.barWindow.s(11)
                            font.weight: Font.Medium
                            color: mocha.subtext0
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: centerBox.barWindow.s(14)
                        Layout.alignment: Qt.AlignVCenter
                        color: Qt.alpha(mocha.text, 0.10)
                    }

                    RowLayout {
                        spacing: centerBox.barWindow.s(5)
                        Text {
                            text: centerBox.state ? centerBox.state.weatherIcon : ""
                            Layout.alignment: Qt.AlignVCenter
                            font.family: "SF Pro "
                            font.pixelSize: centerBox.barWindow.s(19)
                            color: centerBox.state ? centerBox.state.weatherHex : mocha.yellow
                        }
                        Text {
                            text: centerBox.state ? centerBox.state.weatherTemp : "--°"
                            Layout.alignment: Qt.AlignVCenter
                            font.family: "SF Compact Display"
                            font.pixelSize: centerBox.barWindow.s(15)
                            font.weight: Font.Bold
                            color: mocha.peach
                        }
                    }
                }
            }

            // Divider 2 (between clock and tray)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: centerBox.barWindow.s(16)
                color: Qt.alpha(mocha.text, 0.10)
                visible: trayRepeater.count > 0
            }

            // 3. System Tray Section
            Row {
                id: traySection
                anchors.verticalCenter: parent.verticalCenter
                spacing: centerBox.barWindow.s(4)
                visible: trayRepeater.count > 0

                Repeater {
                    id: trayRepeater
                    model: SystemTray.items
                    delegate: Rectangle {
                        id: trayBtn
                        property bool isHovered: trayMouse.containsMouse
                        property bool initAnimTrigger: false

                        width: centerBox.barWindow.s(26)
                        height: centerBox.barWindow.s(26)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: centerBox.barWindow.s(7)
                        color: isHovered ? centerBox.pillBgHover : "transparent"
                        border.width: 1
                        border.color: isHovered ? centerBox.hairlineHover : "transparent"

                        opacity: initAnimTrigger ? 1.0 : 0.0

                        Component.onCompleted: {
                            if (centerBox.state && !centerBox.state.startupCascadeFinished) {
                                trayAnimTimer.interval = index * 45;
                                trayAnimTimer.start();
                            } else {
                                initAnimTrigger = true;
                            }
                        }
                        Timer {
                            id: trayAnimTimer
                            running: false
                            repeat: false
                            onTriggered: trayBtn.initAnimTrigger = true
                        }

                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Image {
                            id: trayIcon
                            anchors.centerIn: parent
                            source: modelData.icon || ""
                            fillMode: Image.PreserveAspectFit
                            sourceSize: Qt.size(centerBox.barWindow.s(15), centerBox.barWindow.s(15))
                            width: centerBox.barWindow.s(15)
                            height: centerBox.barWindow.s(15)
                            opacity: trayBtn.isHovered ? 1.0 : 0.88
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }

                        QsMenuAnchor {
                            id: menuAnchor
                            anchor.window: centerBox.barWindow
                            anchor.item: trayBtn
                            menu: modelData.menu
                        }

                        MouseArea {
                            id: trayMouse
                            anchors.fill: parent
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
