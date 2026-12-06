import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: pmRoot
    anchors.fill: parent

    property real sc: 1.0
    property var screenRoot
    property var lockUI
    property var lockSettings
    property var authView

    function requestPowerAction(action, label) {
        if (pmRoot.screenRoot) {
            pmRoot.screenRoot.powerMenuOpen = false;
            pmRoot.screenRoot.inputActive = true;
        }
        if (pmRoot.lockUI) {
            pmRoot.lockUI.pendingPowerAction = action;
            pmRoot.lockUI.failed = false;
            pmRoot.lockUI.statusText = label;
        }
        if (pmRoot.authView) {
            pmRoot.authView.resetInputAndFocus();
        }
    }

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

    Rectangle {
        id: powerMenu
        anchors.bottom: powerBtn.top
        anchors.right: parent.right
        anchors.bottomMargin: 10 * pmRoot.sc
        anchors.rightMargin: 40 * pmRoot.sc
        width: 264 * pmRoot.sc
        height: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? (menuLayout.implicitHeight + (20 * pmRoot.sc)) : 0
        radius: 12 * pmRoot.sc
        clip: true
        opacity: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? 1 : 0

        color: Qt.alpha(pmRoot.base, 0.86)
        border.color: Qt.alpha(pmRoot.text, 0.10)
        border.width: Math.max(1, 1 * pmRoot.sc)

        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        // Block clicks on menu padding/headers from falling through to the lock backdrop
        MouseArea {
            anchors.fill: parent
        }

        // Inset top accent hairline
        Rectangle {
            height: 1
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: parent.radius
            anchors.rightMargin: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(pmRoot.mauve, 0.60) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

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
                font.family: "SF Compact Display"
                font.weight: Font.Bold
                font.pixelSize: 11 * pmRoot.sc
                font.letterSpacing: 1.2
                color: pmRoot.mauve
                Layout.leftMargin: 16 * pmRoot.sc; Layout.topMargin: 4 * pmRoot.sc; Layout.bottomMargin: 2 * pmRoot.sc
            }

            // Hide Password Toggle
            RowLayout {
                Layout.fillWidth: true; Layout.leftMargin: 16 * pmRoot.sc; Layout.rightMargin: 16 * pmRoot.sc; Layout.topMargin: 2 * pmRoot.sc
                Text {
                    text: "Hide password"
                    font.family: "SF Compact Text"
                    font.pixelSize: 13 * pmRoot.sc
                    font.weight: Font.Medium
                    color: pmRoot.text
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.preferredWidth: 36 * pmRoot.sc; Layout.preferredHeight: 20 * pmRoot.sc; radius: 6 * pmRoot.sc
                    color: pmRoot.isPasswordHidden ? pmRoot.mauve : Qt.alpha(pmRoot.crust, 0.60)
                    border.width: Math.max(1, 1 * pmRoot.sc)
                    border.color: pmRoot.isPasswordHidden ? Qt.alpha(pmRoot.mauve, 0.40) : Qt.alpha(pmRoot.text, 0.12)
                    Behavior on color { ColorAnimation { duration: 160 } }

                    Rectangle {
                        width: 14 * pmRoot.sc; height: 14 * pmRoot.sc; radius: 4 * pmRoot.sc
                        x: pmRoot.isPasswordHidden ? parent.width - width - (3 * pmRoot.sc) : (3 * pmRoot.sc)
                        y: (parent.height - height) / 2
                        color: pmRoot.base
                        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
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
                Layout.fillWidth: true; Layout.leftMargin: 16 * pmRoot.sc; Layout.rightMargin: 16 * pmRoot.sc; Layout.topMargin: 6 * pmRoot.sc; Layout.bottomMargin: 6 * pmRoot.sc; spacing: 6 * pmRoot.sc
                opacity: pmRoot.isPasswordHidden ? 0.35 : 1.0
                Behavior on opacity { NumberAnimation { duration: 160 } }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Reveal delay"
                        font.family: "SF Compact Text"
                        font.pixelSize: 13 * pmRoot.sc
                        font.weight: Font.Medium
                        color: pmRoot.subtext0
                        Layout.fillWidth: true
                    }
                    Text {
                        text: pmRoot.currentRevealDuration >= 1000 ? (pmRoot.currentRevealDuration / 1000).toFixed(1) + " s" : pmRoot.currentRevealDuration + " ms"
                        font.family: "JetBrainsMono"
                        font.pixelSize: 12 * pmRoot.sc
                        font.weight: Font.Bold
                        color: pmRoot.peach
                    }
                }

                Item {
                    Layout.fillWidth: true; Layout.preferredHeight: 22 * pmRoot.sc

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 6 * pmRoot.sc; radius: 3 * pmRoot.sc; color: Qt.alpha(pmRoot.crust, 0.60)
                        Rectangle {
                            width: ((pmRoot.currentRevealDuration - 100) / 2900) * parent.width
                            height: parent.height; radius: 3 * pmRoot.sc; color: pmRoot.mauve
                        }
                    }

                    Rectangle {
                        id: sliderThumb
                        width: 14 * pmRoot.sc
                        height: 14 * pmRoot.sc
                        radius: 4 * pmRoot.sc
                        color: pmRoot.peach
                        border.color: pmRoot.base; border.width: Math.max(1, 1 * pmRoot.sc)
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(((pmRoot.currentRevealDuration - 100) / 2900) * parent.width - (width / 2), parent.width - width))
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
                color: Qt.alpha(pmRoot.text, 0.08)
                Layout.leftMargin: 16 * pmRoot.sc; Layout.rightMargin: 16 * pmRoot.sc; Layout.topMargin: 2 * pmRoot.sc; Layout.bottomMargin: 2 * pmRoot.sc
            }

            // --- SYSTEM ACTIONS SECTION ---
            Text {
                text: "SYSTEM"
                font.family: "SF Compact Display"
                font.weight: Font.Bold
                font.pixelSize: 11 * pmRoot.sc
                font.letterSpacing: 1.2
                color: pmRoot.mauve
                Layout.leftMargin: 16 * pmRoot.sc; Layout.bottomMargin: 2 * pmRoot.sc
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 38 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; radius: 7 * pmRoot.sc
                color: ma2.containsMouse ? Qt.alpha(pmRoot.mauve, 0.12) : "transparent"
                border.width: Math.max(1, 1 * pmRoot.sc)
                border.color: ma2.containsMouse ? Qt.alpha(pmRoot.mauve, 0.25) : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12 * pmRoot.sc; anchors.rightMargin: 12 * pmRoot.sc; spacing: 0
                    Text { text: "󰒲"; font.family: "SF Pro "; font.pixelSize: 16 * pmRoot.sc; color: ma2.containsMouse ? pmRoot.mauve : pmRoot.subtext0; Behavior on color { ColorAnimation { duration: 150 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Suspend"; font.family: "SF Compact Text"; font.pixelSize: 13 * pmRoot.sc; font.weight: Font.Medium; color: ma2.containsMouse ? pmRoot.mauve : pmRoot.text; Behavior on color { ColorAnimation { duration: 150 } } }
                }
                MouseArea {
                    id: ma2; anchors.fill: parent; hoverEnabled: true
                    onClicked: pmRoot.requestPowerAction("suspend", "Confirm Suspend")
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 38 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; radius: 7 * pmRoot.sc
                color: maHibernate.containsMouse ? Qt.alpha(pmRoot.peach, 0.12) : "transparent"
                border.width: Math.max(1, 1 * pmRoot.sc)
                border.color: maHibernate.containsMouse ? Qt.alpha(pmRoot.peach, 0.25) : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12 * pmRoot.sc; anchors.rightMargin: 12 * pmRoot.sc; spacing: 0
                    Text { text: ""; font.family: "SF Pro "; font.pixelSize: 16 * pmRoot.sc; color: maHibernate.containsMouse ? pmRoot.peach : pmRoot.subtext0; Behavior on color { ColorAnimation { duration: 150 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Hibernate"; font.family: "SF Compact Text"; font.pixelSize: 13 * pmRoot.sc; font.weight: Font.Medium; color: maHibernate.containsMouse ? pmRoot.peach : pmRoot.text; Behavior on color { ColorAnimation { duration: 150 } } }
                }
                MouseArea {
                    id: maHibernate; anchors.fill: parent; hoverEnabled: true
                    onClicked: pmRoot.requestPowerAction("hibernate", "Confirm Hibernate")
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 38 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; radius: 7 * pmRoot.sc
                color: ma1.containsMouse ? Qt.alpha(pmRoot.blue, 0.12) : "transparent"
                border.width: Math.max(1, 1 * pmRoot.sc)
                border.color: ma1.containsMouse ? Qt.alpha(pmRoot.blue, 0.25) : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12 * pmRoot.sc; anchors.rightMargin: 12 * pmRoot.sc; spacing: 0
                    Text { text: "󰜉"; font.family: "SF Pro "; font.pixelSize: 16 * pmRoot.sc; color: ma1.containsMouse ? pmRoot.blue : pmRoot.subtext0; Behavior on color { ColorAnimation { duration: 150 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Reboot"; font.family: "SF Compact Text"; font.pixelSize: 13 * pmRoot.sc; font.weight: Font.Medium; color: ma1.containsMouse ? pmRoot.blue : pmRoot.text; Behavior on color { ColorAnimation { duration: 150 } } }
                }
                MouseArea {
                    id: ma1; anchors.fill: parent; hoverEnabled: true
                    onClicked: pmRoot.requestPowerAction("reboot", "Unlock to Reboot")
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 38 * pmRoot.sc; Layout.leftMargin: 10 * pmRoot.sc; Layout.rightMargin: 10 * pmRoot.sc; Layout.bottomMargin: 6 * pmRoot.sc; radius: 7 * pmRoot.sc
                color: ma3.containsMouse ? Qt.alpha(pmRoot.red, 0.12) : "transparent"
                border.width: Math.max(1, 1 * pmRoot.sc)
                border.color: ma3.containsMouse ? Qt.alpha(pmRoot.red, 0.25) : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12 * pmRoot.sc; anchors.rightMargin: 12 * pmRoot.sc; spacing: 0
                    Text { text: "󰐥"; font.family: "SF Pro "; font.pixelSize: 16 * pmRoot.sc; color: ma3.containsMouse ? pmRoot.red : pmRoot.subtext0; Behavior on color { ColorAnimation { duration: 150 } } }
                    Item { Layout.fillWidth: true }
                    Text { text: "Power Off"; font.family: "SF Compact Text"; font.pixelSize: 13 * pmRoot.sc; font.weight: Font.Medium; color: ma3.containsMouse ? pmRoot.red : pmRoot.text; Behavior on color { ColorAnimation { duration: 150 } } }
                }
                MouseArea {
                    id: ma3; anchors.fill: parent; hoverEnabled: true
                    onClicked: pmRoot.requestPowerAction("poweroff", "Unlock to Power Off")
                }
            }
        }
    }

    // Power Button
    Rectangle {
        id: powerBtn
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 40 * pmRoot.sc
        width: 40 * pmRoot.sc
        height: width
        radius: 8 * pmRoot.sc

        color: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen)
            ? Qt.alpha(pmRoot.base, 0.90)
            : (powerBtnMa.containsMouse ? Qt.alpha(pmRoot.base, 0.88) : Qt.alpha(pmRoot.base, 0.80))
        border.color: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen)
            ? Qt.alpha(pmRoot.red, 0.35)
            : (powerBtnMa.containsMouse ? Qt.alpha(pmRoot.text, 0.22) : Qt.alpha(pmRoot.text, 0.10))
        border.width: Math.max(1, 1 * pmRoot.sc)

        opacity: pmRoot.screenRoot ? pmRoot.screenRoot.introState : 1.0
        transform: Translate { y: (20 * pmRoot.sc) * (1.0 - (pmRoot.screenRoot ? pmRoot.screenRoot.introState : 1.0)) }

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        Text {
            anchors.centerIn: parent
            text: "󰐥"
            font.family: "SF Pro "
            font.pixelSize: 18 * pmRoot.sc
            color: (pmRoot.screenRoot && pmRoot.screenRoot.powerMenuOpen) ? pmRoot.red : (powerBtnMa.containsMouse ? pmRoot.text : pmRoot.subtext0)
            Behavior on color { ColorAnimation { duration: 160 } }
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
