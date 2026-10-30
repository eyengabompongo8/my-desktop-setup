import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: barRoot
    anchors.fill: parent

    property real sc: 1.0
    property real introState: 1.0
    property bool isPlayingIntro: false
    property var lockState

    MatugenColors { id: _theme }
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color overlay2: _theme ? _theme.overlay2 : "#e0e2e8"
    readonly property color surface0: _theme ? _theme.surface0 : "#1c2024"
    readonly property color surface1: _theme ? _theme.surface1 : "#272a2e"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"
    readonly property color red: _theme ? _theme.red : "#ffb4ab"
    readonly property color peach: _theme ? _theme.peach : "#d2bfe7"
    readonly property color blue: _theme ? _theme.blue : "#99ccfa"
    readonly property color green: _theme ? _theme.green : "#b8c8da"

    // ---------------------------------------------------------
    // 3A. BOTTOM-LEFT HARDWARE & BATTERY PILLS
    // ---------------------------------------------------------
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * barRoot.sc
        anchors.left: parent.left
        anchors.leftMargin: 40 * barRoot.sc
        spacing: 12 * barRoot.sc

        opacity: barRoot.introState
        transform: Translate { y: (20 * barRoot.sc) * (1.0 - barRoot.introState) }

        // CPU Usage Pill
        Rectangle {
            id: cpuPill
            property bool isHovered: cpuMouse.containsMouse
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: cpuLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? (SysData.cpu >= 80 ? barRoot.red : (SysData.cpu >= 50 ? barRoot.peach : barRoot.mauve)) : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: cpuLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc
                Text {
                    text: "󰍛"
                    font.family: "SF Pro "
                    font.pixelSize: 18 * barRoot.sc
                    color: SysData.cpu >= 80 ? barRoot.red : (SysData.cpu >= 50 ? barRoot.peach : (cpuPill.isHovered ? barRoot.mauve : barRoot.overlay2))
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    text: (SysData.cpu || 0) + "%"
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * barRoot.sc
                    font.weight: Font.Black
                    color: SysData.cpu >= 80 ? barRoot.red : barRoot.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
            }
            MouseArea { id: cpuMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }

        // CPU Temp Pill
        Rectangle {
            id: tempPill
            property bool isHovered: tempMouse.containsMouse
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: tempLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? (SysData.temp >= 80 ? barRoot.red : (SysData.temp >= 65 ? barRoot.peach : barRoot.blue)) : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: tempLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc
                Text {
                    text: SysData.temp >= 80 ? "󱃂" : ""
                    font.family: "SF Pro "
                    font.pixelSize: 18 * barRoot.sc
                    color: SysData.temp >= 80 ? barRoot.red : (SysData.temp >= 65 ? barRoot.peach : (tempPill.isHovered ? barRoot.blue : barRoot.overlay2))
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    text: (SysData.temp || 0) + "°C"
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * barRoot.sc
                    font.weight: Font.Black
                    color: SysData.temp >= 80 ? barRoot.red : (SysData.temp >= 65 ? barRoot.peach : barRoot.text)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
            }
            MouseArea { id: tempMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }

        // Battery Pill
        Rectangle {
            property bool isHovered: batMouse.containsMouse
            visible: barRoot.lockState && !barRoot.lockState.isDesktop
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: batLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? batLayoutRow.dynamicBatColor : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: batLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc

                property color dynamicBatColor: {
                    if (!barRoot.lockState) return barRoot.green;
                    if (barRoot.lockState.batStatus === "Charging") return barRoot.green;
                    let pct = parseInt(barRoot.lockState.batPct);
                    if (pct >= 60) return barRoot.green;
                    if (pct >= 25) return barRoot.peach;
                    return barRoot.red;
                }

                Text {
                    text: (barRoot.lockState && barRoot.lockState.batStatus === "Charging") ? "󰂄" : ((barRoot.lockState && parseInt(barRoot.lockState.batPct) < 20) ? "󰂃" : "󰁹")
                    font.family: "SF Pro "
                    font.pixelSize: 20 * barRoot.sc
                    color: batLayoutRow.dynamicBatColor
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    text: {
                        if (!barRoot.lockState) return "100%";
                        let base = barRoot.lockState.batPct + "%";
                        if (barRoot.lockState.batTime !== "" && barRoot.lockState.batTime !== "Full") {
                            if (barRoot.lockState.batStatus === "Charging") {
                                return base + " (" + barRoot.lockState.batTime + " to full)";
                            } else if (barRoot.lockState.batStatus === "Discharging") {
                                return base + " (" + barRoot.lockState.batTime + " left)";
                            } else {
                                return base + " (" + barRoot.lockState.batTime + ")";
                            }
                        }
                        return base;
                    }
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * barRoot.sc
                    font.weight: Font.Black
                    color: batLayoutRow.dynamicBatColor
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
            }
            MouseArea { id: batMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }
    }

    // ---------------------------------------------------------
    // 3B. BOTTOM-CENTER SYSTEM & CONNECTIVITY PILLS
    // ---------------------------------------------------------
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * barRoot.sc
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 12 * barRoot.sc

        opacity: barRoot.introState
        transform: Translate { y: (20 * barRoot.sc) * (1.0 - barRoot.introState) }

        // KB Layout Pill
        Rectangle {
            property bool isHovered: kbMouse.containsMouse
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: kbLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2 // Dynamic pill shape

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? barRoot.mauve : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: kbLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc
                Text { text: "󰌌"; font.family: "SF Pro "; font.pixelSize: 18 * barRoot.sc; color: parent.parent.isHovered ? barRoot.mauve : barRoot.overlay2; Behavior on color { ColorAnimation { duration: 200 } } }
                Text { text: barRoot.lockState ? barRoot.lockState.kbLayout : "US"; font.family: "SF Pro Text"; font.pixelSize: 14 * barRoot.sc; font.weight: Font.Black; color: barRoot.text }
            }
            MouseArea { id: kbMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }

        // Network Pill
        Rectangle {
            id: netPill
            property bool isHovered: netMouse.containsMouse
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: netLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? barRoot.blue : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: netLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc
                Text {
                    text: (barRoot.lockState && barRoot.lockState.ethStatus === "Connected") ? "󰈀" : ((barRoot.lockState && barRoot.lockState.wifiIcon) || "󰤮")
                    font.family: "SF Pro "
                    font.pixelSize: 18 * barRoot.sc
                    color: (barRoot.lockState && (barRoot.lockState.ethStatus === "Connected" || barRoot.lockState.wifiSsid !== "")) ? barRoot.blue : (netPill.isHovered ? barRoot.blue : barRoot.overlay2)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    text: !barRoot.lockState ? "Offline" : (barRoot.lockState.ethStatus === "Connected" ? "Ethernet" : (barRoot.lockState.wifiSsid !== "" ? barRoot.lockState.wifiSsid : (barRoot.lockState.wifiStatus === "enabled" ? "Disconnected" : "Offline")))
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * barRoot.sc
                    font.weight: Font.Black
                    color: barRoot.text
                    elide: Text.ElideRight
                    Layout.maximumWidth: 160 * barRoot.sc
                }
            }
            MouseArea { id: netMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }

        // Bluetooth Pill
        Rectangle {
            id: btPill
            property bool isHovered: btMouse.containsMouse
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: btLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? barRoot.mauve : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: btLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc
                Text {
                    text: (barRoot.lockState && barRoot.lockState.btIcon) || "󰂲"
                    font.family: "SF Pro "
                    font.pixelSize: 18 * barRoot.sc
                    color: (barRoot.lockState && barRoot.lockState.btDevice !== "" && barRoot.lockState.btDevice !== "Disconnected" && barRoot.lockState.btDevice !== "Off") ? barRoot.mauve : ((barRoot.lockState && barRoot.lockState.btStatus === "on") ? barRoot.blue : (btPill.isHovered ? barRoot.mauve : barRoot.overlay2))
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    text: !barRoot.lockState ? "Bluetooth Off" : ((barRoot.lockState.btDevice !== "" && barRoot.lockState.btDevice !== "Disconnected" && barRoot.lockState.btDevice !== "Off") ? barRoot.lockState.btDevice : (barRoot.lockState.btStatus === "on" ? "Bluetooth On" : "Bluetooth Off"))
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * barRoot.sc
                    font.weight: Font.Black
                    color: barRoot.text
                    elide: Text.ElideRight
                    Layout.maximumWidth: 160 * barRoot.sc
                }
            }
            MouseArea { id: btMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }

        // Weather Pill
        Rectangle {
            property bool isHovered: weatherMouse.containsMouse
            Layout.preferredHeight: 48 * barRoot.sc
            Layout.preferredWidth: weatherLayoutRow.implicitWidth + (36 * barRoot.sc)
            radius: height / 2

            color: isHovered ? Qt.rgba(barRoot.surface1.r, barRoot.surface1.g, barRoot.surface1.b, 0.6) : Qt.rgba(barRoot.surface0.r, barRoot.surface0.g, barRoot.surface0.b, 0.4)
            border.color: isHovered ? barRoot.blue : Qt.rgba(barRoot.text.r, barRoot.text.g, barRoot.text.b, 0.08)
            border.width: Math.max(1, 1 * barRoot.sc)

            scale: isHovered ? 1.05 : 1.0
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on border.color { ColorAnimation { duration: 200 } }

            RowLayout {
                id: weatherLayoutRow; anchors.centerIn: parent; spacing: 8 * barRoot.sc
                Text {
                    text: barRoot.lockState ? barRoot.lockState.weatherIcon : ""
                    font.family: "SF Pro "
                    font.pixelSize: 20 * barRoot.sc
                    color: parent.parent.isHovered ? barRoot.blue : barRoot.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                Text {
                    text: barRoot.lockState ? barRoot.lockState.weatherTemp : "--°C"
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * barRoot.sc
                    font.weight: Font.Black
                    color: barRoot.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
            }
            MouseArea { id: weatherMouse; anchors.fill: parent; hoverEnabled: true; enabled: !barRoot.isPlayingIntro }
        }
    }
}
