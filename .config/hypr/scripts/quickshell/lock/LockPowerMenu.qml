import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Io
import "../"

Item {
    id: pmRoot
    anchors.fill: parent

    property real sc: 1.0
    property var screenRoot
    property var lockSettings
    property var authView

    readonly property bool isPasswordHidden: (pmRoot.lockSettings && pmRoot.lockSettings.hidePassword !== undefined) ? Boolean(pmRoot.lockSettings.hidePassword) : true
    readonly property int currentRevealDuration: (pmRoot.lockSettings && pmRoot.lockSettings.revealDuration !== undefined) ? pmRoot.lockSettings.revealDuration : 300

    MatugenColors { id: _theme }
    readonly property color base: _theme ? _theme.base : "#0b0f12"
    readonly property color crust: _theme ? _theme.crust : "#101418"
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color subtext0: _theme ? _theme.subtext0 : "#c2c7ce"
    readonly property color surface0: _theme ? _theme.surface0 : "#1c2024"
    readonly property color surface1: _theme ? _theme.surface1 : "#272a2e"
    readonly property color surface2: _theme ? _theme.surface2 : "#313539"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"
    readonly property color red: _theme ? _theme.red : "#ffb4ab"
    readonly property color peach: _theme ? _theme.peach : "#d2bfe7"
    readonly property color blue: _theme ? _theme.blue : "#99ccfa"

    Process {
        id: suspendProcess
        command: ["systemctl", "suspend-then-hibernate"]
    }

    Process {
        id: hibernateProcess
        command: ["systemctl", "hibernate"]
    }

    Process {
        id: reloadProcess
        command: ["hyprshutdown", "-t", "Restarting...", "--post-cmd", "reboot"]
    }

    Process {
        id: poweroffProcess
        command: ["hyprshutdown", "-t", "Shutting down...", "--post-cmd", "shutdown -P 0"]
    }

    Rectangle {
        id: powerMenu
        anchors.bottom: powerBtn.top
        anchors.right: parent.right
        anchors.bottomMargin: 15 * pmRoot.sc
        anchors.rightMargin: 40 * pmRoot.sc
        width: 280 * pmRoot.sc
        height: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? (menuLayout.implicitHeight + (20 * pmRoot.sc)) : 0
        radius: 18 * pmRoot.sc
        clip: true
        opacity: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? 1 : 0

        color: Qt.rgba(pmRoot.surface0.r, pmRoot.surface0.g, pmRoot.surface0.b, 0.95)
        border.color: Qt.rgba(pmRoot.mauve.r, pmRoot.mauve.g, pmRoot.mauve.b, 0.25)
        border.width: Math.max(1, 1 * pmRoot.sc)

        Behavior on height { NumberAnimation { duration: 350; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 250 } }

        ColumnLayout {
            id: menuLayout
            anchors.top: parent.top
            anchors.topMargin: 10 * pmRoot.sc
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 6 * pmRoot.sc

            // --- SETTINGS SECTION ---
            Text {
                text: "SETTINGS"
                font.family: "SF Pro Text"
                font.weight: Font.Black
                font.pixelSize: 12 * pmRoot.sc
                font.letterSpacing: 1.5
                color: pmRoot.mauve
                Layout.leftMargin: 18 * pmRoot.sc; Layout.topMargin: 4 * pmRoot.sc; Layout.bottomMargin: 4 * pmRoot.sc
            }

            // Hide Password Toggle
            RowLayout {
                Layout.fillWidth: true; Layout.leftMargin: 18 * pmRoot.sc; Layout.rightMargin: 18 * pmRoot.sc; Layout.topMargin: 4 * pmRoot.sc
                Text {
                    text: "Hide password"
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * pmRoot.sc
                    font.weight: Font.Medium
                    color: pmRoot.text
                    Layout.fillWidth: true
                }

                Rectangle {
                    width: 40 * pmRoot.sc; height: 22 * pmRoot.sc; radius: height / 2
                    color: pmRoot.isPasswordHidden ? pmRoot.mauve : pmRoot.surface2
                    Behavior on color { ColorAnimation { duration: 250 } }

                    Rectangle {
                        width: height; height: 18 * pmRoot.sc; radius: height / 2
                        x: pmRoot.isPasswordHidden ? parent.width - width - (2 * pmRoot.sc) : (2 * pmRoot.sc)
                        y: (parent.height - height) / 2
                        color: pmRoot.base
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (pmRoot.lockSettings) {
                                pmRoot.lockSettings.hidePassword = !pmRoot.lockSettings.hidePassword;
                                if (pmRoot.lockSettings.hidePassword && pmRoot.authView) {
                                    pmRoot.authView.maskAllPassDots();
                                }
                            }
                        }
                    }
                }
            }

            // Reveal Delay Slider
            ColumnLayout {
                Layout.fillWidth: true; Layout.leftMargin: 18 * pmRoot.sc; Layout.rightMargin: 18 * pmRoot.sc; Layout.topMargin: 8 * pmRoot.sc; Layout.bottomMargin: 8 * pmRoot.sc; spacing: 8 * pmRoot.sc
                opacity: pmRoot.isPasswordHidden ? 0.3 : 1.0
                Behavior on opacity { NumberAnimation { duration: 200 } }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Reveal delay"
                        font.family: "SF Pro Text"
                        font.pixelSize: 14 * pmRoot.sc
                        font.weight: Font.Medium
                        color: pmRoot.blue
                        Layout.fillWidth: true
                    }
                    Text {
                        text: pmRoot.currentRevealDuration >= 1000 ? (pmRoot.currentRevealDuration / 1000).toFixed(1) + " s" : pmRoot.currentRevealDuration + " ms"
                        font.family: "SF Pro Text"
                        font.pixelSize: 13 * pmRoot.sc
                        font.weight: Font.Bold
                        color: pmRoot.peach
                    }
                }

                Item {
                    Layout.fillWidth: true; Layout.preferredHeight: 28 * pmRoot.sc

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 8 * pmRoot.sc; radius: height / 2; color: pmRoot.surface2
                        Rectangle {
                            width: ((pmRoot.currentRevealDuration - 100) / 2900) * parent.width
                            height: parent.height; radius: height / 2; color: pmRoot.mauve
                        }
                    }

                    Rectangle {
                        id: sliderThumb
                        width: 20 * pmRoot.sc
                        height: width
                        radius: height / 2
                        color: pmRoot.peach
                        border.color: pmRoot.crust; border.width: Math.max(1, 2 * pmRoot.sc)
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(((pmRoot.currentRevealDuration - 100) / 2900) * parent.width - (width / 2), parent.width - width))

                        scale: sliderMouse.pressed ? 1.3 : (sliderMouse.containsMouse ? 1.15 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                    }

                    MultiEffect {
                        source: sliderThumb
                        anchors.fill: sliderThumb
                        shadowEnabled: true
                        shadowBlur: 0.5
                        shadowColor: "#000000"
                        shadowOpacity: 0.4
                        shadowVerticalOffset: 2 * pmRoot.sc
                    }

                    MouseArea {
                        id: sliderMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !pmRoot.isPasswordHidden
                        preventStealing: true

                        function updateVal(mouseX) {
                            let pct = Math.max(0, Math.min(1, mouseX / width));
                            let ms = Math.round(100 + (pct * 2900));
                            if (ms % 100 < 10) ms -= (ms % 100);
                            else if (ms % 100 > 90) ms += (100 - (ms % 100));
                            pmRoot.lockSettings.revealDuration = ms;
                        }

                        onPositionChanged: (mouse) => {
                            if (pressed) {
                                updateVal(mouse.x);
                            }
                        }
                        onPressed: (mouse) => updateVal(mouse.x)
                    }
                }
            }

            // Separator
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: Math.max(1, 1 * pmRoot.sc)
                color: Qt.rgba(pmRoot.mauve.r, pmRoot.mauve.g, pmRoot.mauve.b, 0.2)
                Layout.leftMargin: 18 * pmRoot.sc; Layout.rightMargin: 18 * pmRoot.sc; Layout.topMargin: 4 * pmRoot.sc; Layout.bottomMargin: 4 * pmRoot.sc
            }

            // --- SYSTEM ACTIONS SECTION ---
            Text {
                text: "SYSTEM"
                font.family: "SF Pro Text"
                font.weight: Font.Black
                font.pixelSize: 12 * pmRoot.sc
                font.letterSpacing: 1.5
                color: pmRoot.mauve
                Layout.leftMargin: 18 * pmRoot.sc; Layout.bottomMargin: 4 * pmRoot.sc
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 48 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; radius: 12 * pmRoot.sc
                color: ma2.containsMouse ? Qt.rgba(pmRoot.mauve.r, pmRoot.mauve.g, pmRoot.mauve.b, 0.1) : "transparent"
                scale: ma2.pressed ? 0.95 : (ma2.containsMouse ? 1.02 : 1.0)
                Behavior on color { ColorAnimation { duration: 200 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 16 * pmRoot.sc; anchors.rightMargin: 16 * pmRoot.sc; spacing: 0
                    Text { text: "󰒲"; font.family: "SF Pro "; font.pixelSize: 18 * pmRoot.sc; color: ma2.containsMouse ? pmRoot.mauve : Qt.rgba(pmRoot.mauve.r, pmRoot.mauve.g, pmRoot.mauve.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Suspend"; font.family: "SF Pro Text"; font.pixelSize: 15 * pmRoot.sc; font.weight: Font.Medium; color: ma2.containsMouse ? pmRoot.mauve : Qt.rgba(pmRoot.mauve.r, pmRoot.mauve.g, pmRoot.mauve.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                }
                MouseArea {
                    id: ma2; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (pmRoot.screenRoot) pmRoot.screenRoot.powerMenuOpen = false;
                        suspendProcess.running = true;
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 48 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; radius: 12 * pmRoot.sc
                color: maHibernate.containsMouse ? Qt.rgba(pmRoot.peach.r, pmRoot.peach.g, pmRoot.peach.b, 0.1) : "transparent"
                scale: maHibernate.pressed ? 0.95 : (maHibernate.containsMouse ? 1.02 : 1.0)
                Behavior on color { ColorAnimation { duration: 200 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 16 * pmRoot.sc; anchors.rightMargin: 16 * pmRoot.sc; spacing: 0
                    Text { text: ""; font.family: "SF Pro "; font.pixelSize: 18 * pmRoot.sc; color: maHibernate.containsMouse ? pmRoot.peach : Qt.rgba(pmRoot.peach.r, pmRoot.peach.g, pmRoot.peach.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Hibernate"; font.family: "SF Pro Text"; font.pixelSize: 15 * pmRoot.sc; font.weight: Font.Medium; color: maHibernate.containsMouse ? pmRoot.peach : Qt.rgba(pmRoot.peach.r, pmRoot.peach.g, pmRoot.peach.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                }
                MouseArea {
                    id: maHibernate; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (pmRoot.screenRoot) pmRoot.screenRoot.powerMenuOpen = false;
                        hibernateProcess.running = true;
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 48 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; radius: 12 * pmRoot.sc
                color: ma1.containsMouse ? Qt.rgba(pmRoot.blue.r, pmRoot.blue.g, pmRoot.blue.b, 0.1) : "transparent"
                scale: ma1.pressed ? 0.95 : (ma1.containsMouse ? 1.02 : 1.0)
                Behavior on color { ColorAnimation { duration: 200 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 16 * pmRoot.sc; anchors.rightMargin: 16 * pmRoot.sc; spacing: 0
                    Text { text: "󰜉"; font.family: "SF Pro "; font.pixelSize: 18 * pmRoot.sc; color: ma1.containsMouse ? pmRoot.blue : Qt.rgba(pmRoot.blue.r, pmRoot.blue.g, pmRoot.blue.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Reboot"; font.family: "SF Pro Text"; font.pixelSize: 15 * pmRoot.sc; font.weight: Font.Medium; color: ma1.containsMouse ? pmRoot.blue : Qt.rgba(pmRoot.blue.r, pmRoot.blue.g, pmRoot.blue.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                }
                MouseArea {
                    id: ma1; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (pmRoot.screenRoot) pmRoot.screenRoot.powerMenuOpen = false;
                        reloadProcess.running = true;
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 48 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; Layout.bottomMargin: 8 * pmRoot.sc; radius: 12 * pmRoot.sc
                color: ma3.containsMouse ? Qt.rgba(pmRoot.red.r, pmRoot.red.g, pmRoot.red.b, 0.1) : "transparent"
                scale: ma3.pressed ? 0.95 : (ma3.containsMouse ? 1.02 : 1.0)
                Behavior on color { ColorAnimation { duration: 200 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 16 * pmRoot.sc; anchors.rightMargin: 16 * pmRoot.sc; spacing: 0
                    Text { text: "󰐥"; font.family: "SF Pro "; font.pixelSize: 18 * pmRoot.sc; color: ma3.containsMouse ? pmRoot.red : Qt.rgba(pmRoot.red.r, pmRoot.red.g, pmRoot.red.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Power Off"; font.family: "SF Pro Text"; font.pixelSize: 15 * pmRoot.sc; font.weight: Font.Medium; color: ma3.containsMouse ? pmRoot.red : Qt.rgba(pmRoot.red.r, pmRoot.red.g, pmRoot.red.b, 0.6); Behavior on color { ColorAnimation { duration: 200 } } }
                }
                MouseArea {
                    id: ma3; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (pmRoot.screenRoot) pmRoot.screenRoot.powerMenuOpen = false;
                        poweroffProcess.running = true;
                    }
                }
            }
        }
    }

    // Enlarged Power Button
    Rectangle {
        id: powerBtn
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 40 * pmRoot.sc
        width: 52 * pmRoot.sc
        height: width
        radius: height / 2

        color: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen)
                ? pmRoot.surface2
                : (powerBtnMa.containsMouse ? Qt.rgba(pmRoot.surface1.r, pmRoot.surface1.g, pmRoot.surface1.b, 0.8) : Qt.rgba(pmRoot.surface0.r, pmRoot.surface0.g, pmRoot.surface0.b, 0.4))
        border.color: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? pmRoot.text : Qt.rgba(pmRoot.text.r, pmRoot.text.g, pmRoot.text.b, 0.15)
        border.width: Math.max(1, 1 * pmRoot.sc)

        opacity: pmRoot.screenRoot ? pmRoot.screenRoot.introState : 1.0
        transform: Translate { y: (20 * pmRoot.sc) * (1.0 - (pmRoot.screenRoot ? pmRoot.screenRoot.introState : 1.0)) }

        scale: powerBtnMa.pressed ? 0.9 : (powerBtnMa.containsMouse ? 1.08 : 1.0)

        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on border.color { ColorAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }

        Text {
            anchors.centerIn: parent
            text: "󰐥"
            font.family: "SF Pro "
            font.pixelSize: 22 * pmRoot.sc
            color: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? pmRoot.red : (powerBtnMa.containsMouse ? pmRoot.text : pmRoot.subtext0)
            Behavior on color { ColorAnimation { duration: 200 } }
        }

        MouseArea {
            id: powerBtnMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: pmRoot.screenRoot && !pmRoot.screenRoot.isPlayingIntro
            onClicked: {
                if (pmRoot.screenRoot) {
                    pmRoot.screenRoot.powerMenuOpen = !pmRoot.screenRoot.powerMenuOpen;
                    if (!pmRoot.screenRoot.powerMenuOpen && pmRoot.authView) {
                        pmRoot.authView.forceInputFocus();
                    }
                }
            }
        }
    }
}
