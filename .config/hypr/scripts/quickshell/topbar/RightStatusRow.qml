import QtQuick
import Quickshell
import "../"

Row {
    id: sysLayout

    property var barWindow
    property var state
    property var rightBox
    property int pillHeight: sysLayout.barWindow.s(32)

    MatugenColors { id: mocha }

    anchors.top: parent.top
    anchors.topMargin: (sysLayout.barWindow.barHeight - pillHeight) / 2
    anchors.right: parent.right
    anchors.rightMargin: sysLayout.barWindow.s(11)
    spacing: sysLayout.barWindow.s(8)

    opacity: sysLayout.barWindow.isRightPillHidden ? 0.0 : ((sysLayout.rightBox && sysLayout.rightBox.showLayout) ? 1 : 0)
    visible: opacity > 0.01

    transform: Translate {
        x: sysLayout.barWindow.isRightPillHidden ? sysLayout.barWindow.s(100) : 0
        y: sysLayout.barWindow.isRightPillHidden ? sysLayout.barWindow.s(-20) : 0
        Behavior on x {
            NumberAnimation { duration: 400; easing.type: Easing.OutExpo }
        }
        Behavior on y {
            SpringAnimation {
                spring: 3.8
                damping: 0.32
                epsilon: 0.25
            }
        }
    }
    Behavior on opacity { NumberAnimation { duration: sysLayout.barWindow.isRightPillHidden ? 500 : 250; easing.type: Easing.OutCubic } }

    // High Resource Usage Alert Pill (CPU, RAM, Disk I/O)
    Rectangle {
        id: resourceAlertPill
        property bool isHovered: resAlertMouse.containsMouse

        readonly property bool isCpuHigh: SysData.cpu >= 80
        readonly property bool isRamHigh: SysData.ramPercent >= 85
        readonly property bool isDiskHigh: SysData.diskIoRate >= (25 * 1024 * 1024)
        readonly property bool hasAlert: isCpuHigh || isRamHigh || isDiskHigh

        property real targetWidth: hasAlert ? resAlertLayoutRow.implicitWidth + sysLayout.barWindow.s(24) : 0
        width: targetWidth
        height: sysLayout.pillHeight
        radius: sysLayout.barWindow.s(10)
        clip: true

        visible: targetWidth > 0 || opacity > 0
        opacity: hasAlert ? 1.0 : 0.0

        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
        border.width: 1
        border.color: isHovered ? Qt.rgba(mocha.red.r, mocha.red.g, mocha.red.b, 0.85) : Qt.rgba(mocha.red.r, mocha.red.g, mocha.red.b, 0.45)

        scale: isHovered ? 1.05 : 1.0
        Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on border.color { ColorAnimation { duration: 200 } }

        Row {
            id: resAlertLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(8)

            // CPU Indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: sysLayout.barWindow.s(6)
                visible: resourceAlertPill.isCpuHigh
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(16)
                    color: mocha.red
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SysData.cpu + "%"
                    font.family: "SF Pro Text"
                    font.pixelSize: sysLayout.barWindow.s(13)
                    font.weight: Font.Black
                    color: mocha.text
                }
            }

            // RAM Indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: sysLayout.barWindow.s(6)
                visible: resourceAlertPill.isRamHigh
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(16)
                    color: mocha.peach
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SysData.ramPercent + "%"
                    font.family: "SF Pro Text"
                    font.pixelSize: sysLayout.barWindow.s(13)
                    font.weight: Font.Black
                    color: mocha.text
                }
            }

            // Disk I/O Indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: sysLayout.barWindow.s(6)
                visible: resourceAlertPill.isDiskHigh
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰋊"
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(16)
                    color: mocha.yellow
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (SysData.diskIoRate / (1024 * 1024)).toFixed(0) + "M/s"
                    font.family: "SF Pro Text"
                    font.pixelSize: sysLayout.barWindow.s(13)
                    font.weight: Font.Black
                    color: mocha.text
                }
            }
        }

        MouseArea {
            id: resAlertMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["kitty", "-e", "btop"])
        }
    }

    Rectangle {
        id: wifiPill
        property bool isHovered: wifiMouse.containsMouse
        radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: sysLayout.barWindow.s(10)
            opacity: (sysLayout.state && sysLayout.state.showEthernet) ? (sysLayout.state.ethStatus === "Connected" ? 1.0 : 0.0) : ((sysLayout.state && sysLayout.state.isWifiOn) ? 1.0 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 300 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: mocha.mauve }
                GradientStop { position: 1.0; color: Qt.lighter(mocha.mauve, 1.3) }
            }
        }

        property real targetWidth: wifiLayoutRow.implicitWidth + sysLayout.barWindow.s(24)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Row {
            id: wifiLayoutRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: sysLayout.barWindow.s(12)
            spacing: sysLayout.barWindow.s(8)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (sysLayout.state && sysLayout.state.showEthernet) ? "󰈀" : ((sysLayout.state && sysLayout.state.wifiIcon) || "󰤮")
                font.family: "SF Pro "; font.pixelSize: sysLayout.barWindow.s(16)
                color: (sysLayout.state && sysLayout.state.showEthernet) ? (sysLayout.state.ethStatus === "Connected" ? mocha.crust : mocha.text) : ((sysLayout.state && sysLayout.state.isWifiOn) ? mocha.crust : mocha.text)
            }
            Text {
                id: wifiText
                anchors.verticalCenter: parent.verticalCenter
                text: !sysLayout.state ? "Off" : (sysLayout.state.showEthernet ? sysLayout.state.ethStatus : ((sysLayout.state.isWifiOn ? (sysLayout.state.wifiSsid !== "" ? sysLayout.state.wifiSsid : "On") : "Off")))
                visible: text !== ""
                font.family: "SF Pro Text"; font.pixelSize: sysLayout.barWindow.s(13); font.weight: Font.Black
                color: (sysLayout.state && sysLayout.state.showEthernet) ? (sysLayout.state.ethStatus === "Connected" ? mocha.crust : mocha.text) : ((sysLayout.state && sysLayout.state.isWifiOn) ? mocha.crust : mocha.text)
                width: Math.min(implicitWidth, sysLayout.barWindow.s(100)); elide: Text.ElideRight
            }
        }
        MouseArea {
            id: wifiMouse; hoverEnabled: true; anchors.fill: parent
            onEntered: sysLayout.rightBox.handlePillHover("network", true)
            onExited: sysLayout.rightBox.handlePillHover("network", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle network wifi"])
        }
    }

    Rectangle {
        id: btPill
        property bool isHovered: btMouse.containsMouse
        radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
        clip: true
        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)

        Rectangle {
            anchors.fill: parent
            radius: sysLayout.barWindow.s(10)
            opacity: (sysLayout.state && sysLayout.state.isBtOn) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: mocha.mauve }
                GradientStop { position: 1.0; color: Qt.lighter(mocha.mauve, 1.3) }
            }
        }

        property real targetWidth: (sysLayout.state && sysLayout.state.isDesktop) ? 0 : btLayoutRow.implicitWidth + sysLayout.barWindow.s(24)
        width: targetWidth
        visible: targetWidth > 0
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Row {
            id: btLayoutRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: sysLayout.barWindow.s(12)
            spacing: sysLayout.barWindow.s(8)
            Text { anchors.verticalCenter: parent.verticalCenter; text: (sysLayout.state && sysLayout.state.btIcon) || "󰂲"; font.family: "SF Pro "; font.pixelSize: sysLayout.barWindow.s(16); color: (sysLayout.state && sysLayout.state.isBtOn) ? mocha.crust : mocha.text }
            Text {
                id: btText
                anchors.verticalCenter: parent.verticalCenter
                text: sysLayout.state ? sysLayout.state.btDevice : ""
                visible: text !== ""
                font.family: "SF Pro Text"; font.pixelSize: sysLayout.barWindow.s(13); font.weight: Font.Black
                color: (sysLayout.state && sysLayout.state.isBtOn) ? mocha.crust : mocha.text
                width: Math.min(implicitWidth, sysLayout.barWindow.s(100)); elide: Text.ElideRight
            }
        }
        MouseArea {
            id: btMouse; hoverEnabled: true; anchors.fill: parent
            onEntered: sysLayout.rightBox.handlePillHover("network", true)
            onExited: sysLayout.rightBox.handlePillHover("network", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle network bt"])
        }
    }

    Rectangle {
        id: volPill
        property bool isHovered: volMouse.containsMouse
        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
        radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: sysLayout.barWindow.s(10)
            opacity: (sysLayout.state && sysLayout.state.isSoundActive) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: mocha.mauve }
                GradientStop { position: 1.0; color: Qt.lighter(mocha.mauve, 1.3) }
            }
        }

        property real targetWidth: volLayoutRow.implicitWidth + sysLayout.barWindow.s(24)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Row {
            id: volLayoutRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: sysLayout.barWindow.s(12)
            spacing: sysLayout.barWindow.s(8)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (sysLayout.state && sysLayout.state.volIcon) || "󰕾"; font.family: "SF Pro "; font.pixelSize: sysLayout.barWindow.s(16)
                color: (sysLayout.state && sysLayout.state.isSoundActive) ? mocha.crust : mocha.text
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: sysLayout.state ? sysLayout.state.volPercent : "0%"
                font.family: "SF Pro Text"; font.pixelSize: sysLayout.barWindow.s(13); font.weight: Font.Black
                color: (sysLayout.state && sysLayout.state.isSoundActive) ? mocha.crust : mocha.text
            }
        }
        MouseArea {
            id: volMouse; hoverEnabled: true; anchors.fill: parent
            onEntered: sysLayout.rightBox.handlePillHover("volume", true)
            onExited: sysLayout.rightBox.handlePillHover("volume", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle volume"])
        }
    }

    Rectangle {
        id: monPill
        property bool isHovered: monMouse.containsMouse
        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
        radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
        clip: true

        property real targetWidth: monLayoutRow.implicitWidth + sysLayout.barWindow.s(24)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Row {
            id: monLayoutRow
            anchors.centerIn: parent
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰍹"
                font.family: "SF Pro "; font.pixelSize: sysLayout.barWindow.s(16)
                color: mocha.text
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
        MouseArea { id: monMouse; hoverEnabled: true; anchors.fill: parent; onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle monitors"]) }
    }

    // Notification Pill
    Item {
        id: notifPillItem
        property int unreadNotifCount: NotificationService.unseenCount
        property int totalNotifCount: NotificationService.history.count
        width: notifPillRect.width
        height: sysLayout.pillHeight

        Rectangle {
            id: notifPillRect
            property bool isHovered: notifMouse.containsMouse
            property bool hasUnread: notifPillItem.unreadNotifCount > 0

            color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
            radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
            clip: true

            property real targetWidth: notifLayoutRow.implicitWidth + sysLayout.barWindow.s(24)
            width: targetWidth
            Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }

            Row {
                id: notifLayoutRow
                anchors.centerIn: parent
                spacing: sysLayout.barWindow.s(6)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰂚"
                    font.family: "SF Pro "; font.pixelSize: sysLayout.barWindow.s(16)
                    color: notifPillRect.hasUnread ? mocha.mauve : mocha.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: notifPillItem.totalNotifCount > 0
                    text: notifPillItem.totalNotifCount
                    font.family: "SF Pro Text"; font.pixelSize: sysLayout.barWindow.s(12); font.weight: Font.Bold
                    color: notifPillRect.hasUnread ? mocha.mauve : mocha.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
            }
            MouseArea {
                id: notifMouse; hoverEnabled: true; anchors.fill: parent
                onEntered: sysLayout.rightBox.handlePillHover("notifications", true)
                onExited: sysLayout.rightBox.handlePillHover("notifications", false)
                onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle notifications"])
            }
        }
    }

    Rectangle {
        id: batPill
        property bool isHovered: batMouse.containsMouse
        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
        radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: sysLayout.barWindow.s(10)
            opacity: 1.0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: (sysLayout.state && sysLayout.state.isDesktop) ? mocha.mauve : (sysLayout.state ? sysLayout.state.batDynamicColor : mocha.mauve); Behavior on color { ColorAnimation { duration: 300 } } }
                GradientStop { position: 1.0; color: (sysLayout.state && sysLayout.state.isDesktop) ? Qt.lighter(mocha.mauve, 1.3) : Qt.lighter(sysLayout.state ? sysLayout.state.batDynamicColor : mocha.mauve, 1.3); Behavior on color { ColorAnimation { duration: 300 } } }
            }
        }

        property real targetWidth: (sysLayout.state && sysLayout.state.isDesktop) ? sysLayout.barWindow.s(32) : batLayoutRow.implicitWidth + sysLayout.barWindow.s(24)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Row {
            id: batLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(8)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (sysLayout.state && sysLayout.state.isDesktop) ? "" : ((sysLayout.state && sysLayout.state.batIcon) || "󰁹")
                font.family: "SF Pro "; font.pixelSize: (sysLayout.state && sysLayout.state.isDesktop) ? sysLayout.barWindow.s(18) : sysLayout.barWindow.s(16)
                color: mocha.crust
                Behavior on color { ColorAnimation { duration: 300 } }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: sysLayout.state && !sysLayout.state.isDesktop
                text: sysLayout.state ? sysLayout.state.batPercent : "100%"; font.family: "SF Pro Text"; font.pixelSize: sysLayout.barWindow.s(13); font.weight: Font.Black
                color: mocha.crust
                Behavior on color { ColorAnimation { duration: 300 } }
            }
        }
        MouseArea {
            id: batMouse; hoverEnabled: true; anchors.fill: parent
            onEntered: sysLayout.rightBox.handlePillHover("battery", true)
            onExited: sysLayout.rightBox.handlePillHover("battery", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle battery"])
        }
    }

    // Hardware / Power Settings Pill
    Rectangle {
        id: hwPill
        property bool isHovered: hwMouse.containsMouse
        color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : Qt.rgba(mocha.surface0.r, mocha.surface0.g, mocha.surface0.b, 0.4)
        radius: sysLayout.barWindow.s(10); height: sysLayout.pillHeight
        clip: true

        property real targetWidth: (sysLayout.state && sysLayout.state.hasHwFeatures) ? hwLayoutRow.implicitWidth + sysLayout.barWindow.s(24) : 0
        width: targetWidth
        visible: targetWidth > 0
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Row {
            id: hwLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(6)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ""
                font.family: "SF Pro "
                font.pixelSize: sysLayout.barWindow.s(16)
                color: mocha.text
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
        MouseArea {
            id: hwMouse
            hoverEnabled: true
            anchors.fill: parent
            onEntered: sysLayout.rightBox.handlePillHover("hardware", true)
            onExited: sysLayout.rightBox.handlePillHover("hardware", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle hardware"])
        }
    }

    // Screen Recording Indicator inside the Right Pill
    Rectangle {
        id: recPill
        property bool isHovered: recMouse.containsMouse

        property real targetWidth: (sysLayout.state && sysLayout.state.isRecording) ? sysLayout.barWindow.s(32) : 0
        width: targetWidth
        height: sysLayout.pillHeight
        radius: sysLayout.barWindow.s(10)
        color: isHovered ? Qt.rgba(mocha.red.r, mocha.red.g, mocha.red.b, 0.3) : Qt.rgba(mocha.red.r, mocha.red.g, mocha.red.b, 0.15)
        border.width: 1
        border.color: Qt.rgba(mocha.red.r, mocha.red.g, mocha.red.b, 0.4)

        visible: targetWidth > 0 || opacity > 0
        opacity: (sysLayout.state && sysLayout.state.isRecording) ? 1.0 : 0.0

        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 300 } }
        Behavior on color { ColorAnimation { duration: 200 } }

        scale: isHovered ? 1.05 : 1.0
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

        Text {
            id: recIcon
            anchors.centerIn: parent
            text: ""
            font.family: "SF Pro "
            font.pixelSize: sysLayout.barWindow.s(18)
            color: mocha.red

            SequentialAnimation on opacity {
                running: sysLayout.state && sysLayout.state.isRecording && !recPill.isHovered
                loops: Animation.Infinite
                NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
            }
            SequentialAnimation on scale {
                running: sysLayout.state && sysLayout.state.isRecording && !recPill.isHovered
                loops: Animation.Infinite
                NumberAnimation { to: 1.15; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
            }
        }

        MouseArea {
            id: recMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                if (sysLayout.state) sysLayout.state.isRecording = false;
                Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/screenshot.sh"]);
            }
        }
    }
}
