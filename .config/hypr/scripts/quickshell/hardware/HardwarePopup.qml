import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import QtCore
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: window
    focus: true

    Caching { id: paths }

    // --- RECEIVE FROM MAIN.QML (Required by widgetStack) ---
    property var notifModel
    property var liveNotifs
    property real layoutWidth: 0
    property real layoutHeight: 0

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    readonly property real targetMasterWidth: s(350)
    readonly property real targetMasterHeight: {
        let count = (hasBatteryThreshold ? 1 : 0) + (hasTurbo ? 1 : 0);
        if (count >= 2) return s(272);
        if (count === 1) return s(218);
        return s(168);
    }

    // -------------------------------------------------------------------------
    // COLORS (Dynamic Matugen Palette)
    // -------------------------------------------------------------------------
    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color overlay0: _theme.overlay0
    readonly property color overlay1: _theme.overlay1
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2

    readonly property color mauve: _theme.mauve
    readonly property color pink: _theme.pink
    readonly property color red: _theme.red
    readonly property color maroon: _theme.maroon
    readonly property color peach: _theme.peach
    readonly property color yellow: _theme.yellow
    readonly property color green: _theme.green
    readonly property color teal: _theme.teal
    readonly property color sapphire: _theme.sapphire
    readonly property color blue: _theme.blue

    // --- Precision Surface Tokens ---
    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & CONFIG
    // -------------------------------------------------------------------------
    readonly property string ctlScript: "~/.config/hypr/scripts/quickshell/hardware/hw_ctl.sh"

    property bool hasBatteryThreshold: false
    property int currentBatteryThreshold: 100
    property int selectedBatteryThreshold: 100

    property bool hasTurbo: false
    property bool currentTurboEnabled: false
    property bool selectedTurboEnabled: false

    property bool userModifiedBat: false
    property bool userModifiedTurbo: false

    readonly property bool hasPendingBat: window.hasBatteryThreshold && (window.selectedBatteryThreshold !== window.currentBatteryThreshold)
    readonly property bool hasPendingTurbo: window.hasTurbo && (window.selectedTurboEnabled !== window.currentTurboEnabled)
    readonly property bool hasPendingChanges: hasPendingBat || hasPendingTurbo

    property string userPassword: ""
    property bool showPassword: false
    property bool isApplying: false
    property string statusMessage: ""
    property bool isStatusSuccess: false
    property bool showStatus: false

    // -------------------------------------------------------------------------
    // DATA FETCHING & LIVE SYNC
    // -------------------------------------------------------------------------
    function refresh() {
        if (!window.isApplying) {
            hwFetcher.running = false;
            hwFetcher.running = true;
        }
    }

    onVisibleChanged: {
        if (visible) {
            window.userModifiedBat = false;
            window.userModifiedTurbo = false;
            refresh();
        } else {
            window.userModifiedBat = false;
            window.userModifiedTurbo = false;
            passInput.text = "";
            window.userPassword = "";
            window.showStatus = false;
        }
    }

    StackView.onStatusChanged: {
        if (StackView.status === StackView.Active) {
            refresh();
        }
    }

    // Live poller while window is open
    Timer {
        id: livePoller
        interval: 3000
        repeat: true
        running: window.visible
        onTriggered: window.refresh()
    }

    Process {
        id: hwFetcher
        command: ["bash", "-c", ctlScript + " get 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let txt = this.text ? this.text.trim() : "";
                    if (!txt || txt.charAt(0) !== '{') return;
                    let d = JSON.parse(txt);
                    window.hasBatteryThreshold = !!d.hasBatteryThreshold;
                    if (d.batteryThreshold !== undefined) {
                        let bt = parseInt(d.batteryThreshold);
                        if (bt >= 50 && bt <= 100) {
                            window.currentBatteryThreshold = bt;
                            if (!window.userModifiedBat && !batteryInput.activeFocus && !window.isApplying) {
                                window.selectedBatteryThreshold = bt;
                                batteryInput.text = bt.toString();
                            }
                        }
                    }
                    window.hasTurbo = !!d.hasTurbo;
                    if (d.turbo !== undefined) {
                        let t = (d.turbo === "on");
                        window.currentTurboEnabled = t;
                        if (!window.userModifiedTurbo && !window.isApplying) {
                            window.selectedTurboEnabled = t;
                        }
                    }
                } catch(e) {
                    console.log("Error parsing hw_ctl get output:", e);
                }
            }
        }
    }

    property var nextActionCallback: null

    Process {
        id: batSetter
        property string targetVal: ""
        command: ["bash", "-c", "echo '" + window.userPassword.replace(/'/g, "'\\''") + "' | " + ctlScript + " set-battery " + targetVal]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let txt = this.text ? this.text.trim() : "";
                    if (!txt || txt.charAt(0) !== '{') return;
                    let res = JSON.parse(txt);
                    if (res.success) {
                        window.currentBatteryThreshold = parseInt(batSetter.targetVal);
                        if (window.nextActionCallback) {
                            let cb = window.nextActionCallback;
                            window.nextActionCallback = null;
                            cb();
                        } else {
                            window.isApplying = false;
                            window.userModifiedBat = false;
                            window.userModifiedTurbo = false;
                            passInput.text = "";
                            window.userPassword = "";
                            triggerStatus("Saved", true);
                            window.refresh();
                        }
                    } else {
                        window.isApplying = false;
                        window.nextActionCallback = null;
                        triggerStatus(res.error || "Incorrect password", false);
                    }
                } catch(e) {
                    window.isApplying = false;
                    window.nextActionCallback = null;
                    triggerStatus("Execution error", false);
                }
            }
        }
    }

    Process {
        id: turboSetter
        property string targetVal: ""
        command: ["bash", "-c", "echo '" + window.userPassword.replace(/'/g, "'\\''") + "' | " + ctlScript + " set-turbo " + targetVal]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let txt = this.text ? this.text.trim() : "";
                    if (!txt || txt.charAt(0) !== '{') return;
                    let res = JSON.parse(txt);
                    if (res.success) {
                        window.currentTurboEnabled = (turboSetter.targetVal === "on");
                        if (window.nextActionCallback) {
                            let cb = window.nextActionCallback;
                            window.nextActionCallback = null;
                            cb();
                        } else {
                            window.isApplying = false;
                            window.userModifiedBat = false;
                            window.userModifiedTurbo = false;
                            passInput.text = "";
                            window.userPassword = "";
                            triggerStatus("Saved", true);
                            window.refresh();
                        }
                    } else {
                        window.isApplying = false;
                        window.nextActionCallback = null;
                        triggerStatus(res.error || "Incorrect password", false);
                    }
                } catch(e) {
                    window.isApplying = false;
                    window.nextActionCallback = null;
                    triggerStatus("Execution error", false);
                }
            }
        }
    }

    function applyChanges() {
        if (isApplying) return;

        if (!window.hasPendingBat && !window.hasPendingTurbo) {
            triggerStatus("No changes", false);
            return;
        }

        window.isApplying = true;
        window.showStatus = false;

        if (window.hasPendingBat && window.hasPendingTurbo) {
            turboSetter.targetVal = window.selectedTurboEnabled ? "on" : "off";
            window.nextActionCallback = function() {
                batSetter.targetVal = window.selectedBatteryThreshold.toString();
                batSetter.running = false;
                batSetter.running = true;
            };
            turboSetter.running = false;
            turboSetter.running = true;
        } else if (window.hasPendingTurbo) {
            window.nextActionCallback = null;
            turboSetter.targetVal = window.selectedTurboEnabled ? "on" : "off";
            turboSetter.running = false;
            turboSetter.running = true;
        } else if (window.hasPendingBat) {
            window.nextActionCallback = null;
            batSetter.targetVal = window.selectedBatteryThreshold.toString();
            batSetter.running = false;
            batSetter.running = true;
        }
    }

    function triggerStatus(msg, isSuccess) {
        window.statusMessage = msg;
        window.isStatusSuccess = isSuccess;
        window.showStatus = true;
        statusTimer.restart();
    }

    Timer {
        id: statusTimer
        interval: 3500
        repeat: false
        onTriggered: window.showStatus = false
    }

    // -------------------------------------------------------------------------
    // CRISP ENTRANCE
    // -------------------------------------------------------------------------
    property real introProgress: 0
    NumberAnimation {
        running: true
        target: window
        property: "introProgress"
        from: 0
        to: 1.0
        duration: 220
        easing.type: Easing.OutCubic
    }

    // -------------------------------------------------------------------------
    // UI LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: window.introProgress
        transform: Translate { y: window.s(6) * (1.0 - window.introProgress) }

        ColumnLayout {
            id: mainLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: window.s(12)
            spacing: window.s(6)

            // =================================================================
            // HEADER
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(28)
                Layout.maximumHeight: window.s(28)
                spacing: window.s(7)

                Rectangle {
                    Layout.preferredWidth: window.s(24)
                    Layout.preferredHeight: window.s(24)
                    radius: window.s(6)
                    color: Qt.alpha(window.mauve, 0.16)
                    border.color: Qt.alpha(window.mauve, 0.36)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.family: "SF Pro "
                        font.pixelSize: window.s(12)
                        color: window.mauve
                    }
                }

                Text {
                    text: "HARDWARE"
                    font.family: "SF Pro Display"
                    font.pixelSize: window.s(11.5)
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    color: window.text
                }

                Item { Layout.fillWidth: true }

                // Pending Changes Pill
                Rectangle {
                    visible: window.hasPendingChanges && !window.showStatus
                    Layout.preferredHeight: window.s(18)
                    Layout.preferredWidth: pendingText.implicitWidth + window.s(10)
                    radius: window.s(5)
                    color: Qt.alpha(window.peach, 0.16)
                    border.color: Qt.alpha(window.peach, 0.42)
                    border.width: 1

                    Text {
                        id: pendingText
                        anchors.centerIn: parent
                        text: "UNSAVED"
                        font.family: "SF Compact Text"
                        font.pixelSize: window.s(8.5)
                        font.weight: Font.Bold
                        color: window.peach
                    }
                }

                // Status Notification Pill
                Rectangle {
                    visible: window.showStatus
                    Layout.preferredHeight: window.s(20)
                    Layout.preferredWidth: statusRow.implicitWidth + window.s(12)
                    radius: window.s(5)
                    color: window.isStatusSuccess ? Qt.alpha(window.green, 0.16) : Qt.alpha(window.red, 0.16)
                    border.color: window.isStatusSuccess ? Qt.alpha(window.green, 0.5) : Qt.alpha(window.red, 0.5)
                    border.width: 1

                    RowLayout {
                        id: statusRow
                        anchors.centerIn: parent
                        spacing: window.s(4)

                        Text {
                            text: window.isStatusSuccess ? "✓" : "✗"
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(9.5)
                            font.weight: Font.Bold
                            color: window.isStatusSuccess ? window.green : window.red
                        }

                        Text {
                            id: headerStatusText
                            text: window.statusMessage
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(10)
                            font.weight: Font.Bold
                            color: window.isStatusSuccess ? window.green : window.red
                        }
                    }
                }

            }

            // Crisp Hairline Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: window.hairline
            }

            // =================================================================
            // 0. DISPLAYS & MONITORS CARD
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(44)
                radius: window.s(10)
                color: displaysMa.containsMouse ? window.cardBgHover : window.cardBg
                border.color: displaysMa.containsMouse ? Qt.alpha(window.blue, 0.45) : window.hairline
                border.width: 1
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(9)
                    anchors.rightMargin: window.s(9)
                    spacing: window.s(8)

                    Rectangle {
                        Layout.preferredWidth: window.s(28)
                        Layout.preferredHeight: window.s(28)
                        radius: window.s(7)
                        color: Qt.alpha(window.blue, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(window.blue, 0.30)

                        Text {
                            anchors.centerIn: parent
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(15)
                            color: window.blue
                            text: "󰍹"
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: "Displays & Monitors"
                            font.family: "SF Pro Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(12)
                            color: window.text
                        }
                        Text {
                            text: "Resolution, refresh rate, scale & arrangement"
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(10)
                            color: window.subtext0
                        }
                    }

                    Text {
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(14)
                        color: displaysMa.containsMouse ? window.blue : window.subtext0
                        text: "󰅂"
                    }
                }

                MouseArea {
                    id: displaysMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle monitors"])
                }
            }

            // =================================================================
            // 1. BATTERY CHARGING LIMIT CARD
            // =================================================================
            Rectangle {
                visible: window.hasBatteryThreshold
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(48)
                radius: window.s(9)
                color: window.cardBg
                border.color: window.hasPendingBat ? Qt.alpha(window.mauve, 0.48) : window.hairline
                border.width: 1
                Behavior on border.color { ColorAnimation { duration: 160 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(9)
                    anchors.rightMargin: window.s(9)
                    spacing: window.s(8)

                    Rectangle {
                        Layout.preferredWidth: window.s(26)
                        Layout.preferredHeight: window.s(26)
                        radius: window.s(7)
                        color: Qt.alpha(window.mauve, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(window.mauve, 0.3)

                        Text {
                            anchors.centerIn: parent
                            text: "󰂄"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(13)
                            color: window.mauve
                        }
                    }

                    ColumnLayout {
                        spacing: window.s(1)

                        Text {
                            text: "Charge Limit"
                            font.family: "SF Pro Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.Bold
                            color: window.text
                        }

                        Text {
                            text: window.hasPendingBat
                                ? (window.currentBatteryThreshold + "% → " + window.selectedBatteryThreshold + "%")
                                : ("Active: " + window.currentBatteryThreshold + "%")
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(9.5)
                            color: window.hasPendingBat ? window.peach : window.subtext0
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Segmented Stepper Well (50 - 100%)
                    Rectangle {
                        Layout.preferredWidth: window.s(100)
                        Layout.preferredHeight: window.s(26)
                        radius: window.s(6)
                        color: Qt.alpha(window.crust, 0.55)
                        border.color: batteryInput.activeFocus ? Qt.alpha(window.mauve, 0.7) : window.hairlineStrong
                        border.width: 1
                        clip: true
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Minus Stepper
                            Rectangle {
                                Layout.preferredWidth: window.s(24)
                                Layout.fillHeight: true
                                color: minusMouse.containsMouse ? window.cardBgHover : "transparent"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "−"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: window.s(12)
                                    font.weight: Font.Bold
                                    color: window.selectedBatteryThreshold <= 50 ? window.overlay0 : window.text
                                }

                                MouseArea {
                                    id: minusMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        let cur = parseInt(batteryInput.text) || 100;
                                        let next = Math.max(50, cur - 5);
                                        window.userModifiedBat = true;
                                        batteryInput.text = next.toString();
                                        window.selectedBatteryThreshold = next;
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                color: window.hairline
                            }

                            // Numeric Input
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 1

                                    TextInput {
                                        id: batteryInput
                                        text: window.selectedBatteryThreshold.toString()
                                        font.family: "SF Compact Text"
                                        font.pixelSize: window.s(11.5)
                                        font.weight: Font.Bold
                                        color: window.text
                                        horizontalAlignment: TextInput.AlignHCenter
                                        verticalAlignment: TextInput.AlignVCenter
                                        selectByMouse: true
                                        maximumLength: 3

                                        validator: IntValidator {
                                            bottom: 50
                                            top: 100
                                        }

                                        onTextEdited: {
                                            window.userModifiedBat = true;
                                            let val = parseInt(text);
                                            if (!isNaN(val) && val >= 50 && val <= 100) {
                                                window.selectedBatteryThreshold = val;
                                            }
                                        }

                                        onEditingFinished: {
                                            let val = parseInt(text);
                                            if (isNaN(val) || val < 50) {
                                                text = "50";
                                                window.selectedBatteryThreshold = 50;
                                            } else if (val > 100) {
                                                text = "100";
                                                window.selectedBatteryThreshold = 100;
                                            } else {
                                                window.selectedBatteryThreshold = val;
                                            }
                                            window.userModifiedBat = true;
                                        }
                                    }

                                    Text {
                                        text: "%"
                                        font.family: "SF Compact Text"
                                        font.pixelSize: window.s(9.5)
                                        font.weight: Font.Bold
                                        color: window.overlay1
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                color: window.hairline
                            }

                            // Plus Stepper
                            Rectangle {
                                Layout.preferredWidth: window.s(24)
                                Layout.fillHeight: true
                                color: plusMouse.containsMouse ? window.cardBgHover : "transparent"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: window.s(12)
                                    font.weight: Font.Bold
                                    color: window.selectedBatteryThreshold >= 100 ? window.overlay0 : window.text
                                }

                                MouseArea {
                                    id: plusMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        let cur = parseInt(batteryInput.text) || 80;
                                        let next = Math.min(100, cur + 5);
                                        window.userModifiedBat = true;
                                        batteryInput.text = next.toString();
                                        window.selectedBatteryThreshold = next;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 2. CPU TURBO BOOST CARD
            // =================================================================
            Rectangle {
                visible: window.hasTurbo
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(48)
                radius: window.s(9)
                color: window.cardBg
                border.color: window.hasPendingTurbo ? Qt.alpha(window.mauve, 0.48) : window.hairline
                border.width: 1
                Behavior on border.color { ColorAnimation { duration: 160 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(9)
                    anchors.rightMargin: window.s(9)
                    spacing: window.s(8)

                    Rectangle {
                        Layout.preferredWidth: window.s(26)
                        Layout.preferredHeight: window.s(26)
                        radius: window.s(7)
                        color: window.selectedTurboEnabled ? Qt.alpha(window.mauve, 0.14) : Qt.alpha(window.crust, 0.45)
                        border.width: 1
                        border.color: window.selectedTurboEnabled ? Qt.alpha(window.mauve, 0.3) : window.hairline
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰓅"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(13)
                            color: window.selectedTurboEnabled ? window.mauve : window.overlay1
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }

                    ColumnLayout {
                        spacing: window.s(1)

                        Text {
                            text: "CPU Turbo Boost"
                            font.family: "SF Pro Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.Bold
                            color: window.text
                        }

                        Text {
                            text: window.hasPendingTurbo
                                ? ((window.currentTurboEnabled ? "On" : "Off") + " → " + (window.selectedTurboEnabled ? "On" : "Off"))
                                : (window.selectedTurboEnabled ? "Enabled" : "Disabled")
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(9.5)
                            color: window.hasPendingTurbo ? window.peach : (window.selectedTurboEnabled ? window.mauve : window.subtext0)
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Precision Toggle Switch
                    Rectangle {
                        id: turboSwitch
                        Layout.preferredWidth: window.s(38)
                        Layout.preferredHeight: window.s(20)
                        radius: height / 2
                        color: window.selectedTurboEnabled ? window.mauve : Qt.alpha(window.crust, 0.6)
                        border.width: 1
                        border.color: window.selectedTurboEnabled ? window.mauve : window.hairlineStrong
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        Rectangle {
                            id: switchThumb
                            width: window.s(14)
                            height: window.s(14)
                            radius: width / 2
                            color: window.selectedTurboEnabled ? window.crust : window.subtext0
                            anchors.verticalCenter: parent.verticalCenter
                            x: window.selectedTurboEnabled ? (parent.width - width - window.s(3)) : window.s(3)
                            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                window.userModifiedTurbo = true;
                                window.selectedTurboEnabled = !window.selectedTurboEnabled;
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3. AUTHENTICATION & APPLY ACTION BAR
            // =================================================================
            Rectangle {
                visible: window.hasBatteryThreshold || window.hasTurbo
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(40)
                radius: window.s(9)
                color: window.cardBg
                border.color: window.showStatus
                    ? (window.isStatusSuccess ? Qt.alpha(window.green, 0.55) : Qt.alpha(window.red, 0.55))
                    : window.hairlineStrong
                border.width: 1
                Behavior on border.color { ColorAnimation { duration: 160 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: window.s(5)
                    spacing: window.s(5)

                    // Recessed Password Input
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(28)
                        radius: window.s(6)
                        color: Qt.alpha(window.crust, 0.55)
                        border.color: window.showStatus && !window.isStatusSuccess
                            ? Qt.alpha(window.red, 0.7)
                            : (passInput.activeFocus ? Qt.alpha(window.mauve, 0.7) : window.hairline)
                        border.width: 1
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: window.s(7)
                            anchors.rightMargin: window.s(4)
                            spacing: window.s(5)

                            Text {
                                text: window.showStatus ? (window.isStatusSuccess ? "✓" : "✗") : "󰌾"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(11)
                                color: window.showStatus
                                    ? (window.isStatusSuccess ? window.green : window.red)
                                    : (passInput.activeFocus ? window.mauve : window.overlay1)
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            TextInput {
                                id: passInput
                                Layout.fillWidth: true
                                echoMode: window.showPassword ? TextInput.Normal : TextInput.Password
                                font.family: "SF Pro Text"
                                font.pixelSize: window.s(11.5)
                                color: window.text
                                selectByMouse: true
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true

                                Text {
                                    anchors.fill: parent
                                    text: window.showStatus ? window.statusMessage : "Sudo password..."
                                    font.family: "SF Pro Text"
                                    font.pixelSize: window.s(11)
                                    color: window.showStatus ? (window.isStatusSuccess ? window.green : window.red) : window.overlay0
                                    visible: !passInput.text && !passInput.activeFocus
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }

                                onTextChanged: window.userPassword = text
                                onAccepted: window.applyChanges()
                            }

                            // Password Visibility Toggle
                            Rectangle {
                                Layout.preferredWidth: window.s(20)
                                Layout.preferredHeight: window.s(20)
                                radius: window.s(4)
                                color: eyeMouse.containsMouse ? window.cardBgHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: window.showPassword ? "󰈈" : "󰈉"
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(11)
                                    color: window.showPassword ? window.mauve : window.overlay1
                                }

                                MouseArea {
                                    id: eyeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.showPassword = !window.showPassword
                                }
                            }
                        }
                    }

                    // Apply Button
                    Rectangle {
                        Layout.preferredWidth: Math.max(window.s(74), applyRow.implicitWidth + window.s(14))
                        Layout.preferredHeight: window.s(28)
                        radius: window.s(6)
                        scale: applyMouse.pressed ? 0.96 : 1.0
                        color: window.showStatus
                            ? (window.isStatusSuccess ? window.green : window.red)
                            : (window.hasPendingChanges
                                ? (applyMouse.containsMouse ? Qt.lighter(window.mauve, 1.1) : window.mauve)
                                : (applyMouse.containsMouse ? window.cardBgHover : Qt.alpha(window.surface1, 0.7)))
                        border.width: window.hasPendingChanges || window.showStatus ? 0 : 1
                        border.color: window.hairlineStrong
                        opacity: window.isApplying ? 0.7 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                        RowLayout {
                            id: applyRow
                            anchors.centerIn: parent
                            spacing: window.s(4)

                            Text {
                                visible: !window.isApplying
                                text: window.showStatus ? (window.isStatusSuccess ? "✓" : "✗") : "󰄬"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(10)
                                font.weight: Font.Bold
                                color: (window.hasPendingChanges || window.showStatus) ? window.crust : window.subtext0
                            }

                            Text {
                                text: window.isApplying ? "Saving..." : (window.showStatus ? (window.isStatusSuccess ? "Saved" : "Error") : "Apply")
                                font.family: "SF Pro Text"
                                font.pixelSize: window.s(11)
                                font.weight: Font.Bold
                                color: (window.hasPendingChanges || window.showStatus) ? window.crust : window.subtext0
                            }
                        }

                        MouseArea {
                            id: applyMouse
                            anchors.fill: parent
                            hoverEnabled: !window.isApplying
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.applyChanges()
                        }
                    }
                }
            }

            // =================================================================
            // 4. FALLBACK / NO FEATURES DETECTED
            // =================================================================
            Rectangle {
                visible: !window.hasBatteryThreshold && !window.hasTurbo
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(44)
                radius: window.s(9)
                color: window.cardBg
                border.color: window.hairline
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(10)
                    anchors.rightMargin: window.s(10)
                    spacing: window.s(8)

                    Rectangle {
                        Layout.preferredWidth: window.s(26)
                        Layout.preferredHeight: window.s(26)
                        radius: window.s(7)
                        color: Qt.alpha(window.crust, 0.45)
                        border.width: 1
                        border.color: window.hairline

                        Text {
                            anchors.centerIn: parent
                            text: "󰅙"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(14)
                            color: window.overlay1
                        }
                    }

                    Text {
                        text: "No hardware controls available."
                        font.family: "SF Pro Text"
                        font.pixelSize: window.s(11.5)
                        color: window.subtext0
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
