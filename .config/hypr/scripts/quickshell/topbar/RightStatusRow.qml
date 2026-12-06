import QtQuick
import Quickshell
import "../"
import "../nba"

Row {
    id: sysLayout

    property var barWindow
    property var state
    property var rightBox
    property int pillHeight: sysLayout.barWindow.s(30)

    MatugenColors { id: mocha }

    readonly property real pillRadius: sysLayout.barWindow.s(8)
    readonly property color pillHover: Qt.alpha(mocha.surface1, 0.58)
    readonly property color hairlineHover: Qt.alpha(mocha.text, 0.14)

    anchors.top: parent.top
    anchors.topMargin: (sysLayout.barWindow.barHeight - pillHeight) / 2
    anchors.right: parent.right
    anchors.rightMargin: sysLayout.barWindow.s(10)
    spacing: sysLayout.barWindow.s(4)

    readonly property real statusProgress: (sysLayout.rightBox && sysLayout.rightBox.showLayout)
        ? Math.max(0, Math.min(1.0, Math.min(sysLayout.rightBox.effectiveTopBarHeight / sysLayout.barWindow.s(30), sysLayout.rightBox.effectiveTopBarWidth / sysLayout.barWindow.s(60))))
        : 0.0
    opacity: statusProgress
    visible: opacity > 0.01

    // NBA Ticker Mode Toggle Pill
    Rectangle {
        id: nbaTogglePill
        property bool isHovered: nbaToggleMouse.containsMouse
        readonly property bool isOn: Boolean(sysLayout.barWindow && sysLayout.barWindow.nbaTickerEnabled)

        width: sysLayout.barWindow.s(30)
        height: sysLayout.pillHeight
        radius: sysLayout.pillRadius

        color: isOn
            ? Qt.alpha(mocha.peach, isHovered ? 0.28 : 0.18)
            : (isHovered ? sysLayout.pillHover : "transparent")
        border.width: 1
        border.color: isOn
            ? Qt.alpha(mocha.peach, isHovered ? 0.65 : 0.42)
            : (isHovered ? sysLayout.hairlineHover : "transparent")

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        // Official NBA league logo toggle icon
        Image {
            id: nbaToggleLogo
            anchors.centerIn: parent
            width: sysLayout.barWindow.s(20)
            height: sysLayout.barWindow.s(20)
            source: NbaService.leagueLogo || ("file://" + Quickshell.env("HOME") + "/.cache/quickshell/nba/img/nba_league.png")
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            asynchronous: true
            opacity: nbaTogglePill.isOn ? 1.0 : (nbaTogglePill.isHovered ? 0.95 : 0.72)
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        MouseArea {
            id: nbaToggleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (sysLayout.barWindow) {
                    sysLayout.barWindow.toggleNbaTicker();
                }
            }
        }
    }

    // High Resource Usage Alert Pill (CPU, RAM, Disk I/O)
    Rectangle {
        id: resourceAlertPill
        property bool isHovered: resAlertMouse.containsMouse

        readonly property bool isCpuHigh: SysData.cpu >= 80
        readonly property bool isRamHigh: SysData.ramPercent >= 85
        readonly property bool isDiskHigh: SysData.diskIoRate >= (25 * 1024 * 1024)
        readonly property bool hasAlert: isCpuHigh || isRamHigh || isDiskHigh

        property real targetWidth: hasAlert ? resAlertLayoutRow.implicitWidth + sysLayout.barWindow.s(18) : 0
        width: targetWidth
        height: sysLayout.pillHeight
        radius: sysLayout.pillRadius
        clip: true

        visible: targetWidth > 0 || opacity > 0
        opacity: hasAlert ? 1.0 : 0.0

        color: isHovered ? Qt.alpha(mocha.red, 0.24) : Qt.alpha(mocha.red, 0.14)
        border.width: 1
        border.color: isHovered ? Qt.alpha(mocha.red, 0.65) : Qt.alpha(mocha.red, 0.38)

        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Row {
            id: resAlertLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(8)

            // CPU Indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: sysLayout.barWindow.s(5)
                visible: resourceAlertPill.isCpuHigh
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(17)
                    color: mocha.red
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SysData.cpu + "%"
                    font.family: "SF Compact Text"
                    font.pixelSize: sysLayout.barWindow.s(14)
                    font.weight: Font.Bold
                    color: mocha.text
                }
            }

            // RAM Indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: sysLayout.barWindow.s(5)
                visible: resourceAlertPill.isRamHigh
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(17)
                    color: mocha.peach
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SysData.ramPercent + "%"
                    font.family: "SF Compact Text"
                    font.pixelSize: sysLayout.barWindow.s(14)
                    font.weight: Font.Bold
                    color: mocha.text
                }
            }

            // Disk I/O Indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: sysLayout.barWindow.s(5)
                visible: resourceAlertPill.isDiskHigh
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰋊"
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(17)
                    color: mocha.yellow
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (SysData.diskIoRate / (1024 * 1024)).toFixed(0) + "M/s"
                    font.family: "SF Compact Text"
                    font.pixelSize: sysLayout.barWindow.s(14)
                    font.weight: Font.Bold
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

    // Network (Ethernet / Wi-Fi) Pill
    Rectangle {
        id: wifiPill
        property bool isHovered: wifiMouse.containsMouse
        readonly property bool isPanelOpen: sysLayout.barWindow.rightPanelWidget === "network"
        readonly property bool isEth: Boolean(sysLayout.state && sysLayout.state.showEthernet)
        readonly property bool isActive: isEth ? (sysLayout.state.ethStatus === "Connected") : Boolean(sysLayout.state && sysLayout.state.isWifiOn)
        readonly property color accentColor: isEth ? mocha.green : mocha.blue

        radius: sysLayout.pillRadius
        height: sysLayout.pillHeight
        clip: true

        color: isPanelOpen
            ? Qt.alpha(accentColor, 0.16)
            : (isHovered ? sysLayout.pillHover : "transparent")
        border.width: 1
        border.color: isPanelOpen
            ? Qt.alpha(accentColor, 0.45)
            : (isHovered ? sysLayout.hairlineHover : "transparent")

        property real targetWidth: wifiLayoutRow.implicitWidth + sysLayout.barWindow.s(16)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Row {
            id: wifiLayoutRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: sysLayout.barWindow.s(8)
            spacing: sysLayout.barWindow.s(6)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: wifiPill.isEth ? "󰈀" : ((sysLayout.state && sysLayout.state.wifiIcon) || "󰤮")
                font.family: "SF Pro "
                font.pixelSize: sysLayout.barWindow.s(17)
                color: wifiPill.isActive ? wifiPill.accentColor : mocha.overlay1
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                id: wifiText
                anchors.verticalCenter: parent.verticalCenter
                text: !sysLayout.state ? "Off" : (wifiPill.isEth ? sysLayout.state.ethStatus : (sysLayout.state.isWifiOn ? (sysLayout.state.wifiSsid !== "" ? sysLayout.state.wifiSsid : "On") : "Off"))
                visible: text !== ""
                font.family: "SF Compact Text"
                font.pixelSize: sysLayout.barWindow.s(14)
                font.weight: Font.DemiBold
                color: wifiPill.isActive ? mocha.text : mocha.overlay1
                width: Math.min(implicitWidth, sysLayout.barWindow.s(100))
                elide: Text.ElideRight
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }
        MouseArea {
            id: wifiMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onEntered: sysLayout.rightBox.handlePillHover("network", true)
            onExited: sysLayout.rightBox.handlePillHover("network", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle network wifi"])
        }
    }

    // Bluetooth Pill
    Rectangle {
        id: btPill
        property bool isHovered: btMouse.containsMouse
        readonly property bool isPanelOpen: sysLayout.barWindow.rightPanelWidget === "network"
        readonly property bool isActive: Boolean(sysLayout.state && sysLayout.state.isBtOn)

        radius: sysLayout.pillRadius
        height: sysLayout.pillHeight
        clip: true

        color: isPanelOpen
            ? Qt.alpha(mocha.mauve, 0.16)
            : (isHovered ? sysLayout.pillHover : "transparent")
        border.width: 1
        border.color: isPanelOpen
            ? Qt.alpha(mocha.mauve, 0.45)
            : (isHovered ? sysLayout.hairlineHover : "transparent")

        property real targetWidth: (sysLayout.state && sysLayout.state.isDesktop)
            ? 0
            : (btText.visible ? btLayoutRow.implicitWidth + sysLayout.barWindow.s(16) : sysLayout.barWindow.s(30))
        width: targetWidth
        visible: targetWidth > 0
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Row {
            id: btLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(5)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (sysLayout.state && sysLayout.state.btIcon) || "󰂲"
                font.family: "SF Pro "
                font.pixelSize: sysLayout.barWindow.s(17)
                color: btPill.isActive ? mocha.mauve : mocha.overlay1
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                id: btText
                anchors.verticalCenter: parent.verticalCenter
                text: sysLayout.state ? sysLayout.state.btDevice : ""
                visible: text !== ""
                font.family: "SF Compact Text"
                font.pixelSize: sysLayout.barWindow.s(14)
                font.weight: Font.DemiBold
                color: btPill.isActive ? mocha.text : mocha.overlay1
                width: Math.min(implicitWidth, sysLayout.barWindow.s(100))
                elide: Text.ElideRight
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }
        MouseArea {
            id: btMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onEntered: sysLayout.rightBox.handlePillHover("network", true)
            onExited: sysLayout.rightBox.handlePillHover("network", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle network bt"])
        }
    }

    // Volume Pill
    Rectangle {
        id: volPill
        property bool isHovered: volMouse.containsMouse
        readonly property bool isPanelOpen: sysLayout.barWindow.rightPanelWidget === "volume"
        readonly property bool isActive: Boolean(sysLayout.state && sysLayout.state.isSoundActive)
        readonly property bool isMuted: Boolean(sysLayout.state && sysLayout.state.isMuted)

        radius: sysLayout.pillRadius
        height: sysLayout.pillHeight
        clip: true

        color: isPanelOpen
            ? Qt.alpha(mocha.blue, 0.16)
            : (isHovered ? sysLayout.pillHover : "transparent")
        border.width: 1
        border.color: isPanelOpen
            ? Qt.alpha(mocha.blue, 0.45)
            : (isHovered ? sysLayout.hairlineHover : "transparent")

        property real targetWidth: volLayoutRow.implicitWidth + sysLayout.barWindow.s(16)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Row {
            id: volLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(5)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (sysLayout.state && sysLayout.state.volIcon) || "󰕾"
                font.family: "SF Pro "
                font.pixelSize: sysLayout.barWindow.s(17)
                color: volPill.isMuted ? mocha.red : (volPill.isActive ? mocha.blue : mocha.overlay1)
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: sysLayout.state ? sysLayout.state.volPercent : "0%"
                font.family: "SF Compact Text"
                font.pixelSize: sysLayout.barWindow.s(14)
                font.weight: Font.DemiBold
                color: volPill.isMuted ? mocha.red : (volPill.isActive ? mocha.text : mocha.overlay1)
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }
        MouseArea {
            id: volMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onEntered: sysLayout.rightBox.handlePillHover("volume", true)
            onExited: sysLayout.rightBox.handlePillHover("volume", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle volume"])
        }
    }

    // Monitors Pill
    Rectangle {
        id: monPill
        property bool isHovered: monMouse.containsMouse
        readonly property bool isPanelOpen: Boolean(sysLayout.state && sysLayout.state.activeWidget === "monitors")

        radius: sysLayout.pillRadius
        height: sysLayout.pillHeight
        width: sysLayout.barWindow.s(30)
        clip: true

        color: isPanelOpen
            ? Qt.alpha(mocha.blue, 0.16)
            : (isHovered ? sysLayout.pillHover : "transparent")
        border.width: 1
        border.color: isPanelOpen
            ? Qt.alpha(mocha.blue, 0.45)
            : (isHovered ? sysLayout.hairlineHover : "transparent")

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Text {
            anchors.centerIn: parent
            text: "󰍹"
            font.family: "SF Pro "
            font.pixelSize: sysLayout.barWindow.s(17)
            color: monPill.isPanelOpen ? mocha.blue : (monPill.isHovered ? mocha.text : mocha.subtext1)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
        MouseArea {
            id: monMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle monitors"])
        }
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
            readonly property bool isPanelOpen: sysLayout.barWindow.rightPanelWidget === "notifications"
            property bool hasUnread: notifPillItem.unreadNotifCount > 0

            radius: sysLayout.pillRadius
            height: sysLayout.pillHeight
            clip: true

            color: isPanelOpen
                ? Qt.alpha(mocha.mauve, 0.16)
                : (isHovered ? sysLayout.pillHover : (hasUnread ? Qt.alpha(mocha.mauve, 0.12) : "transparent"))
            border.width: 1
            border.color: isPanelOpen
                ? Qt.alpha(mocha.mauve, 0.45)
                : (isHovered ? sysLayout.hairlineHover : (hasUnread ? Qt.alpha(mocha.mauve, 0.30) : "transparent"))

            property real targetWidth: notifPillItem.totalNotifCount > 0
                ? notifLayoutRow.implicitWidth + sysLayout.barWindow.s(16)
                : sysLayout.barWindow.s(30)
            width: targetWidth
            Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            Row {
                id: notifLayoutRow
                anchors.centerIn: parent
                spacing: sysLayout.barWindow.s(5)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰂚"
                    font.family: "SF Pro "
                    font.pixelSize: sysLayout.barWindow.s(17)
                    color: (notifPillRect.hasUnread || notifPillRect.isPanelOpen) ? mocha.mauve : (notifPillRect.isHovered ? mocha.text : mocha.subtext1)
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: notifPillItem.totalNotifCount > 0
                    text: notifPillItem.totalNotifCount
                    font.family: "SF Compact Text"
                    font.pixelSize: sysLayout.barWindow.s(14)
                    font.weight: Font.DemiBold
                    color: notifPillRect.hasUnread ? mocha.mauve : mocha.subtext1
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
            }
            MouseArea {
                id: notifMouse
                hoverEnabled: true
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onEntered: sysLayout.rightBox.handlePillHover("notifications", true)
                onExited: sysLayout.rightBox.handlePillHover("notifications", false)
                onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle notifications"])
            }
        }
    }

    // Hardware / Power Settings Pill
    Rectangle {
        id: hwPill
        property bool isHovered: hwMouse.containsMouse
        readonly property bool isPanelOpen: sysLayout.barWindow.rightPanelWidget === "hardware"
        readonly property bool isTurbo: Boolean(sysLayout.state && sysLayout.state.isHwTurboOn)

        radius: sysLayout.pillRadius
        height: sysLayout.pillHeight
        clip: true

        color: isPanelOpen
            ? Qt.alpha(mocha.peach, 0.16)
            : (isHovered ? sysLayout.pillHover : (isTurbo ? Qt.alpha(mocha.peach, 0.12) : "transparent"))
        border.width: 1
        border.color: isPanelOpen
            ? Qt.alpha(mocha.peach, 0.45)
            : (isHovered ? sysLayout.hairlineHover : (isTurbo ? Qt.alpha(mocha.peach, 0.30) : "transparent"))

        property real targetWidth: (sysLayout.state && sysLayout.state.hasHwFeatures) ? sysLayout.barWindow.s(30) : 0
        width: targetWidth
        visible: targetWidth > 0
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Text {
            anchors.centerIn: parent
            text: ""
            font.family: "SF Pro "
            font.pixelSize: sysLayout.barWindow.s(17)
            color: (hwPill.isTurbo || hwPill.isPanelOpen) ? mocha.peach : (hwPill.isHovered ? mocha.text : mocha.subtext1)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
        MouseArea {
            id: hwMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onEntered: sysLayout.rightBox.handlePillHover("hardware", true)
            onExited: sysLayout.rightBox.handlePillHover("hardware", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle hardware"])
        }
    }

    // Subtle divider before Battery/Power anchor
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: sysLayout.barWindow.s(14)
        color: Qt.alpha(mocha.text, 0.10)
    }

    // Battery / Power Control Center Pill
    Rectangle {
        id: batPill
        property bool isHovered: batMouse.containsMouse
        readonly property bool isPanelOpen: sysLayout.barWindow.rightPanelWidget === "battery"
        readonly property bool isDesktopMode: Boolean(sysLayout.state && sysLayout.state.isDesktop)
        readonly property color accentColor: isDesktopMode ? mocha.mauve : (sysLayout.state ? sysLayout.state.batDynamicColor : mocha.mauve)

        radius: sysLayout.pillRadius
        height: sysLayout.pillHeight
        clip: true

        color: isPanelOpen
            ? Qt.alpha(accentColor, 0.24)
            : (isHovered ? Qt.alpha(accentColor, 0.22) : Qt.alpha(accentColor, 0.14))
        border.width: 1
        border.color: isPanelOpen
            ? Qt.alpha(accentColor, 0.60)
            : (isHovered ? Qt.alpha(accentColor, 0.45) : Qt.alpha(accentColor, 0.28))

        property real targetWidth: isDesktopMode ? sysLayout.barWindow.s(30) : batLayoutRow.implicitWidth + sysLayout.barWindow.s(18)
        width: targetWidth
        Behavior on width { enabled: sysLayout.state && sysLayout.state.startupCascadeFinished; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Row {
            id: batLayoutRow
            anchors.centerIn: parent
            spacing: sysLayout.barWindow.s(6)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: batPill.isDesktopMode ? "" : ((sysLayout.state && sysLayout.state.batIcon) || "󰁹")
                font.family: "SF Pro "
                font.pixelSize: sysLayout.barWindow.s(17)
                color: batPill.accentColor
                Behavior on color { ColorAnimation { duration: 200 } }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !batPill.isDesktopMode
                text: sysLayout.state ? sysLayout.state.batPercent : "100%"
                font.family: "SF Compact Text"
                font.pixelSize: sysLayout.barWindow.s(14)
                font.weight: Font.Bold
                color: mocha.text
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
        MouseArea {
            id: batMouse
            hoverEnabled: true
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onEntered: sysLayout.rightBox.handlePillHover("battery", true)
            onExited: sysLayout.rightBox.handlePillHover("battery", false)
            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle battery"])
        }
    }

    // Screen Recording Indicator inside the Right Pill
    Rectangle {
        id: recPill
        property bool isHovered: recMouse.containsMouse

        property real targetWidth: (sysLayout.state && sysLayout.state.isRecording) ? sysLayout.barWindow.s(30) : 0
        width: targetWidth
        height: sysLayout.pillHeight
        radius: sysLayout.pillRadius
        color: isHovered ? Qt.alpha(mocha.red, 0.28) : Qt.alpha(mocha.red, 0.16)
        border.width: 1
        border.color: isHovered ? Qt.alpha(mocha.red, 0.65) : Qt.alpha(mocha.red, 0.42)

        visible: targetWidth > 0 || opacity > 0
        opacity: (sysLayout.state && sysLayout.state.isRecording) ? 1.0 : 0.0

        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Text {
            id: recIcon
            anchors.centerIn: parent
            text: ""
            font.family: "SF Pro "
            font.pixelSize: sysLayout.barWindow.s(17)
            color: mocha.red

            SequentialAnimation on opacity {
                running: sysLayout.state && sysLayout.state.isRecording && !recPill.isHovered
                loops: Animation.Infinite
                NumberAnimation { to: 0.4; duration: 650; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 650; easing.type: Easing.InOutSine }
            }
        }

        MouseArea {
            id: recMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (sysLayout.state) sysLayout.state.isRecording = false;
                Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/screenshot.sh"]);
            }
        }
    }
}
