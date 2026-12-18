import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Effects
import QtCore
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: window

    Caching { id: paths }

    // --- RECEIVE THE DBUS LIST FROM MAIN.QML ---
    property var notifModel
    property var liveNotifs

    Component.onCompleted: SysData.subscribe()
    Component.onDestruction: SysData.unsubscribe()
    property int cpuUsage: SysData.cpu
    property int ramUsage: SysData.ramPercent
    property int sysTemp: SysData.temp
    property int diskUsage: widgetCache.diskUsage

    Settings {
        id: widgetCache
        category: "SystemMonitorCache"
        property bool hasBattery: false
        property int batCapacity: 0
        property string batStatus: "Unknown"
        property string batTime: "--:--"
        property bool hasBacklight: true
        property int diskUsage: 0
        property string powerProfile: "balanced"
        property int upHours: 0
        property int upMins: 0
        property real sysVolume: 0
        property bool sysMuted: false
        property real sysBrightness: 0
        property string caffeineIdle: "off"
        property bool caffeineMonitor: false
        property bool caffeineLid: false
        property bool sunsetActive: false
        property string currentUserName: "User"
        property bool dndEnabled: false
    }

    // Ensure actionable notifications are continually bubbled to the top
    onNotifModelChanged: Qt.callLater(window.enforceNotificationSort)

    Connections {
        target: window.notifModel
        function onCountChanged() {
            Qt.callLater(window.enforceNotificationSort);
        }
    }

    function enforceNotificationSort() {
        if (!notifModel || notifModel.count <= 1) return;
        let firstNonAction = -1;
        for (let i = 0; i < notifModel.count; i++) {
            let item = notifModel.get(i);
            let hasAction = false;
            try {
                let parsed = item.actionsJson ? JSON.parse(item.actionsJson) : [];
                hasAction = parsed.length > 0;
            } catch (e) {}

            if (hasAction) {
                if (firstNonAction !== -1 && i > firstNonAction) {
                    notifModel.move(i, firstNonAction, 1);
                    firstNonAction++;
                }
            } else {
                if (firstNonAction === -1) {
                    firstNonAction = i;
                }
            }
        }
    }

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    readonly property real targetMasterHeight: window.s(
        28 + 54 + 34 + (window.hasBattery ? 92 : 56) + 144 + (window.hasBacklight ? 80 : 42) + 81 + 38 + 54
    )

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

    // Crisp hairline borders & subtle card surfaces
    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & POLLING
    // -------------------------------------------------------------------------
    property bool hasBattery: widgetCache.hasBattery
    property int batCapacity: widgetCache.batCapacity
    property string batStatus: widgetCache.batStatus
    property string batTime: widgetCache.batTime
    property string powerProfile: widgetCache.powerProfile

    property int upHours: widgetCache.upHours
    property int upMins: widgetCache.upMins

    property real sysVolume: widgetCache.sysVolume
    property bool sysMuted: widgetCache.sysMuted
    property real sysBrightness: widgetCache.sysBrightness
    property bool hasBacklight: widgetCache.hasBacklight

    property string caffeineIdle: widgetCache.caffeineIdle
    property bool caffeineMonitor: widgetCache.caffeineMonitor
    property bool caffeineLid: widgetCache.caffeineLid
    property bool sunsetActive: widgetCache.sunsetActive

    property string currentUserName: widgetCache.currentUserName
    property bool dndEnabled: widgetCache.dndEnabled

    property var collapsedGroups: ({})

    function toggleGroup(groupName) {
        let temp = Object.assign({}, collapsedGroups);
        temp[groupName] = !temp[groupName];
        collapsedGroups = temp;
    }

    function isCollapsed(groupName) {
        return collapsedGroups[groupName] === true;
    }

    // Anti-Jitter Sync States
    property bool isDraggingVol: false
    property bool isDraggingBri: false

    Timer { id: volSyncDelay; interval: 800; onTriggered: window.isDraggingVol = false; triggeredOnStart: true }
    Timer { id: briSyncDelay; interval: 800; onTriggered: window.isDraggingBri = false; triggeredOnStart: true }

    readonly property bool isCharging: batStatus === "Charging"
    readonly property bool isLowBattery: hasBattery && !isCharging && batCapacity > 0 && batCapacity < 20

    // Unified accent hue for Battery
    readonly property color batAccent: {
        if (!window.hasBattery) return window.blue;
        if (isCharging) return window.green;
        if (batCapacity >= 70) return window.blue;
        if (batCapacity >= 25) return window.yellow;
        return window.red;
    }
    readonly property color batAccentEnd: Qt.lighter(batAccent, 1.18)

    // Unified accent hue for Performance Profile
    readonly property color profileAccent: {
        if (powerProfile === "performance") return window.red;
        if (powerProfile === "power-saver") return window.green;
        return window.blue;
    }
    readonly property color profileAccentEnd: Qt.lighter(profileAccent, 1.15)

    property real animCapacity: widgetCache.batCapacity
    Behavior on animCapacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }

    // --- INIT DND STATE FROM CACHE ---
    Process {
        id: dndInit
        running: true
        command: ["bash", "-c", "cat " + paths.getCacheDir("dnd") + "/state 2>/dev/null || echo '0'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let dnd = (this.text.trim() === "1");
                window.dndEnabled = dnd;
                widgetCache.dndEnabled = dnd;
            }
        }
    }

    Process {
        id: userPoller
        command: ["bash", "-c", "echo $USER"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let uname = this.text.trim();
                window.currentUserName = uname;
                widgetCache.currentUserName = uname;
            }
        }
    }

    property bool animationsReady: false
    property bool isSettingProfile: false

    Timer {
        id: profileSyncDelay
        interval: 1200
        repeat: false
        onTriggered: {
            window.isSettingProfile = false;
            sysPoller.running = true;
        }
    }

    Timer {
        id: animReadyTimer
        interval: 120
        repeat: false
        onTriggered: window.animationsReady = true
    }

    Process {
        id: sysPoller
        command: ["bash", "-c",
            "ls /sys/class/power_supply/BAT* 1>/dev/null 2>&1 && echo '1' || echo '0'; " +
            "(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 | grep .) || echo '0'; " +
            "(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n1 | grep .) || echo 'Unknown'; " +
            "(powerprofilesctl get 2>/dev/null | head -n1 | grep .) || echo 'balanced'; " +
            "(awk '{print int($1/3600)\"h \"int(($1%3600)/60)\"m\"}' /proc/uptime 2>/dev/null | grep .) || echo '0h 0m'; " +
            "(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print int($2*100), ($3==\"[MUTED]\"?\"off\":\"on\")}' | grep .) || echo '0 on'; " +
            "(brightnessctl -m 2>/dev/null | awk -F, '{print substr($4, 1, length($4)-1)}' | grep .) || echo '0'; " +
            "caff=$(hyprcaffeine status 2>/dev/null); echo \"$caff\" | python3 -c \"import sys,re; line=sys.stdin.read(); m=re.search(r'Idle: (.+?) \\\\S+ Monitor:', line); idle=m.group(1).strip() if m else 'off'; idle=re.sub(r'[^\\\\x00-\\\\x7F\\\\s]','',idle).strip() or 'off'; mm=re.search(r'Monitor: (\\\\S+)',line); lm=re.search(r'Lid: (\\\\S+)',line); print(idle); print((mm.group(1) if mm else 'off').lower()); print((lm.group(1) if lm else 'off').lower())\"; " +
            "pidof hyprsunset >/dev/null && echo 'on' || echo 'off'; " +
            "(df -h / 2>/dev/null | awk 'NR==2 {print $5}' | tr -d '%' | grep .) || echo '0'; " +
            "ls -A /sys/class/backlight 2>/dev/null | grep -q . && echo '1' || echo '0'; " +
            "python3 -c \"import glob; f=lambda p: int(open(glob.glob(p)[0]).read().strip()) if glob.glob(p) else 0; s=lambda p: open(glob.glob(p)[0]).read().strip() if glob.glob(p) else ''; cn=f('/sys/class/power_supply/BAT*/charge_now') or f('/sys/class/power_supply/BAT*/energy_now'); cf=f('/sys/class/power_supply/BAT*/charge_full') or f('/sys/class/power_supply/BAT*/energy_full'); cr=f('/sys/class/power_supply/BAT*/current_now') or f('/sys/class/power_supply/BAT*/power_now'); st=s('/sys/class/power_supply/BAT*/status'); m=((cf-cn)*60//cr) if (cr>0 and st=='Charging') else ((cn*60//cr) if (cr>0 and st=='Discharging') else -1); print(f'{m//60:02d}:{m%60:02d}' if m>=0 else ('Full' if st=='Full' else '--:--'))\""
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = this.text.trim().split("\n");
                if (lines.length >= 7) {
                    window.hasBattery = (lines[0] === "1");
                    widgetCache.hasBattery = window.hasBattery;
                    let batCap = parseInt(lines[1]) || 0;
                    if (window.batCapacity !== batCap) {
                        window.batCapacity = batCap;
                        window.animCapacity = window.batCapacity;
                    }
                    widgetCache.batCapacity = batCap;
                    window.batStatus = lines[2];
                    widgetCache.batStatus = window.batStatus;
                    if (!window.isSettingProfile) {
                        window.powerProfile = lines[3];
                        widgetCache.powerProfile = window.powerProfile;
                    }

                    let upParts = lines[4].split("h ");
                    if (upParts.length === 2) {
                        window.upHours = parseInt(upParts[0]) || 0;
                        window.upMins = parseInt(upParts[1].replace("m", "")) || 0;
                        widgetCache.upHours = window.upHours;
                        widgetCache.upMins = window.upMins;
                    }

                    if (!window.isDraggingVol) {
                        let volParts = (lines[5] || "0 on").trim().split(" ");
                        window.sysVolume = parseInt(volParts[0]) || 0;
                        window.sysMuted = (volParts[1] === "off");
                        widgetCache.sysVolume = window.sysVolume;
                        widgetCache.sysMuted = window.sysMuted;
                    }

                    if (!window.isDraggingBri) {
                        window.sysBrightness = parseInt(lines[6]) || 0;
                        widgetCache.sysBrightness = window.sysBrightness;
                    }
                    if (lines.length >= 10) {
                        window.caffeineIdle = (lines[7] || "off").trim();
                        window.caffeineMonitor = ((lines[8] || "off").trim() === "on");
                        window.caffeineLid = ((lines[9] || "off").trim() === "on");
                        window.sunsetActive = ((lines[10] || "off").trim().toLowerCase() === "on");
                        widgetCache.caffeineIdle = window.caffeineIdle;
                        widgetCache.caffeineMonitor = window.caffeineMonitor;
                        widgetCache.caffeineLid = window.caffeineLid;
                        widgetCache.sunsetActive = window.sunsetActive;
                    }
                    if (lines.length >= 12) {
                        widgetCache.diskUsage = parseInt(lines[11]) || 0;
                    }
                    if (lines.length >= 13) {
                        window.hasBacklight = (lines[12] === "1");
                        widgetCache.hasBacklight = window.hasBacklight;
                    }
                    if (!window.animationsReady) {
                        animReadyTimer.restart();
                    }
                    if (lines.length >= 14) {
                        window.batTime = lines[13].trim() || "--:--";
                        widgetCache.batTime = window.batTime;
                    }
                }
            }
        }
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: sysPoller.running = true
    }

    // --- CRISP, FAST ENTRANCE / EXIT ---
    property real introProgress: 0
    NumberAnimation {
        id: enterAnim
        running: true
        target: window
        property: "introProgress"
        from: 0
        to: 1.0
        duration: 260
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: exitAnim
        target: window
        property: "introProgress"
        to: 0.0
        duration: 180
        easing.type: Easing.InCubic
    }

    // Helper: Safely clear an entire group of notifications by AppName
    function clearGroup(appName) {
        if (!notifModel) return;
        for (let i = notifModel.count - 1; i >= 0; i--) {
            if (notifModel.get(i).appName === appName) {
                let uid = notifModel.get(i).uid;
                if (window.liveNotifs && window.liveNotifs[uid]) {
                    delete window.liveNotifs[uid];
                }
                notifModel.remove(i);
            }
        }
    }

    // -------------------------------------------------------------------------
    // REUSABLE PRECISION TELEMETRY CARD COMPONENT
    // -------------------------------------------------------------------------
    component TelemetryTile: Rectangle {
        id: tile
        property string label: ""
        property string icon: ""
        property real value: 0
        property string suffix: "%"
        property color accent: window.blue
        property color accentEnd: Qt.lighter(accent, 1.18)
        property real maxVal: 100

        property real animVal: value
        Behavior on animVal { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: window.s(68)
        Layout.maximumHeight: window.s(68)
        radius: window.s(11)
        color: tileMa.containsMouse ? window.cardBgHover : window.cardBg
        border.width: 1
        border.color: tileMa.containsMouse ? Qt.alpha(tile.accent, 0.45) : window.hairline
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: window.s(13)
            anchors.rightMargin: window.s(13)
            anchors.topMargin: window.s(9)
            anchors.bottomMargin: window.s(10)
            spacing: window.s(5)

            // Label + Icon
            RowLayout {
                Layout.fillWidth: true
                spacing: window.s(6)

                Text {
                    text: tile.label
                    font.family: "SF Pro Text"
                    font.weight: Font.DemiBold
                    font.pixelSize: window.s(9)
                    font.letterSpacing: window.s(0.8)
                    color: window.subtext0
                    Layout.fillWidth: true
                }

                Text {
                    text: tile.icon
                    font.family: "SF Pro "
                    font.pixelSize: window.s(13)
                    color: tile.accent
                }
            }

            // Primary Value
            Text {
                text: Math.round(tile.animVal) + tile.suffix
                font.family: "SF Pro Display"
                font.weight: Font.Bold
                font.pixelSize: window.s(20)
                color: window.text
                Layout.fillWidth: true
            }

            // Precision Recessed Meter Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(6)
                radius: window.s(3)
                color: Qt.alpha(window.crust, 0.55)
                border.width: 1
                border.color: Qt.alpha(window.text, 0.08)

                Rectangle {
                    property real ratio: Math.min(1.0, Math.max(0.0, tile.animVal / tile.maxVal))
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    width: ratio > 0.005 ? Math.max(height, parent.width * ratio) : 0
                    radius: parent.radius

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: tile.accent }
                        GradientStop { position: 1.0; color: Qt.lighter(tile.accentEnd, 1.15) }
                    }
                }
            }
        }

        MouseArea {
            id: tileMa
            anchors.fill: parent
            hoverEnabled: true
        }
    }

    // -------------------------------------------------------------------------
    // MAIN CONTENT LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: window.introProgress
        transform: Translate { y: window.s(8) * (1.0 - window.introProgress) }

        ColumnLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: window.s(14)
            spacing: window.s(9)

            // =================================================================
            // 1. HEADER: UPTIME & SESSION LOGOUT
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(34)
                Layout.maximumHeight: window.s(34)
                spacing: window.s(10)

                // Uptime Pill
                Rectangle {
                    Layout.preferredHeight: window.s(34)
                    Layout.preferredWidth: uptimeRow.implicitWidth + window.s(20)
                    radius: window.s(9)
                    color: window.cardBg
                    border.width: 1
                    border.color: window.hairline

                    RowLayout {
                        id: uptimeRow
                        anchors.centerIn: parent
                        spacing: window.s(8)

                        // Live indicator dot
                        Rectangle {
                            Layout.preferredWidth: window.s(6)
                            Layout.preferredHeight: window.s(6)
                            radius: window.s(3)
                            color: window.green

                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                running: true
                                NumberAnimation { to: 0.35; duration: 1200; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
                            }
                        }

                        Text {
                            text: "UPTIME"
                            font.family: "SF Pro Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(10)
                            font.letterSpacing: window.s(0.8)
                            color: window.subtext0
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: window.s(12)
                            color: window.hairlineStrong
                        }

                        Text {
                            text: window.upHours.toString().padStart(2, "0") + "h " + window.upMins.toString().padStart(2, "0") + "m"
                            font.family: "SF Mono"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(12)
                            color: window.text
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Hold-to-Confirm Logout Pill
                Rectangle {
                    id: logoutBtn
                    Layout.preferredHeight: window.s(34)
                    Layout.preferredWidth: logoutMa.containsMouse || logoutBtn.fillLevel > 0
                        ? logoutRow.implicitWidth + window.s(20)
                        : window.s(36)
                    radius: window.s(9)
                    color: logoutMa.containsMouse ? Qt.alpha(window.red, 0.12) : window.cardBg
                    border.width: 1
                    border.color: logoutMa.containsMouse || logoutBtn.fillLevel > 0 ? Qt.alpha(window.red, 0.6) : window.hairline
                    clip: true

                    Behavior on Layout.preferredWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    property real fillLevel: 0.0
                    property bool triggered: false
                    property real flashOpacity: 0.0

                    // Rounded inner mask for fill & flash overlays
                    Rectangle {
                        id: logoutFillMask
                        anchors.fill: logoutFillLayer
                        radius: Math.max(0, logoutBtn.radius - logoutBtn.border.width)
                        visible: false
                        layer.enabled: true
                    }

                    Item {
                        id: logoutFillLayer
                        anchors.fill: parent
                        anchors.margins: logoutBtn.border.width
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: logoutFillMask
                        }

                        // Linear hold fill bar
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * logoutBtn.fillLevel
                            color: window.red

                            Rectangle {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: window.s(2)
                                color: Qt.lighter(window.red, 1.3)
                                visible: logoutBtn.fillLevel > 0.01 && logoutBtn.fillLevel < 0.99
                            }
                        }

                        // Flash overlay
                        Rectangle {
                            anchors.fill: parent
                            color: "#ffffff"
                            opacity: logoutBtn.flashOpacity
                        }
                    }

                    // Base layer
                    Row {
                        id: logoutRow
                        anchors.right: parent.right
                        anchors.rightMargin: window.s(11)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: window.s(8)

                        Text {
                            id: usernameText
                            text: logoutBtn.fillLevel > 0.02 ? "HOLD" : (window.currentUserName || "Logout")
                            font.family: "SF Pro Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(12)
                            color: window.text
                            anchors.verticalCenter: parent.verticalCenter
                            opacity: logoutMa.containsMouse || logoutBtn.fillLevel > 0 ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                        }

                        Text {
                            text: "󰍃"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(15)
                            color: logoutMa.containsMouse ? window.red : window.subtext0
                            anchors.verticalCenter: parent.verticalCenter
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                    }

                    // Inverted contrast layer clipped to fill progress
                    Item {
                        anchors.left: logoutFillLayer.left
                        anchors.top: logoutFillLayer.top
                        anchors.bottom: logoutFillLayer.bottom
                        width: logoutFillLayer.width * logoutBtn.fillLevel
                        clip: true

                        Row {
                            x: logoutRow.x - logoutFillLayer.x
                            y: logoutRow.y - logoutFillLayer.y
                            spacing: logoutRow.spacing

                            Text {
                                text: usernameText.text
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(12)
                                color: window.crust
                                anchors.verticalCenter: parent.verticalCenter
                                opacity: usernameText.opacity
                            }

                            Text {
                                text: "󰍃"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(15)
                                color: window.crust
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    MouseArea {
                        id: logoutMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: logoutBtn.triggered ? Qt.ArrowCursor : Qt.PointingHandCursor

                        onPressed: {
                            if (!logoutBtn.triggered) {
                                logoutDrainAnim.stop();
                                logoutFillAnim.start();
                            }
                        }
                        onReleased: {
                            if (!logoutBtn.triggered && logoutBtn.fillLevel < 1.0) {
                                logoutFillAnim.stop();
                                logoutDrainAnim.start();
                            }
                        }
                        onCanceled: {
                            if (!logoutBtn.triggered && logoutBtn.fillLevel < 1.0) {
                                logoutFillAnim.stop();
                                logoutDrainAnim.start();
                            }
                        }
                    }

                    NumberAnimation {
                        id: logoutFlashAnim
                        target: logoutBtn
                        property: "flashOpacity"
                        to: 0
                        duration: 350
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        id: logoutFillAnim
                        target: logoutBtn
                        property: "fillLevel"
                        to: 1.0
                        duration: 900 * (1.0 - logoutBtn.fillLevel)
                        easing.type: Easing.InSine
                        onFinished: {
                            logoutBtn.triggered = true;
                            logoutBtn.flashOpacity = 0.55;
                            logoutFlashAnim.start();
                            exitAnim.start();
                            logoutExitTimer.start();
                        }
                    }

                    NumberAnimation {
                        id: logoutDrainAnim
                        target: logoutBtn
                        property: "fillLevel"
                        to: 0.0
                        duration: 600 * logoutBtn.fillLevel
                        easing.type: Easing.OutCubic
                    }

                    Timer {
                        id: logoutExitTimer
                        interval: 500
                        onTriggered: {
                            Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/exit.sh"]);
                            Quickshell.execDetached(["sh", "-c", "echo 'close' > " + paths.runDir + "/widget_state"]);
                        }
                    }
                }
            }

            // =================================================================
            // 2. BATTERY HERO CARD
            // =================================================================
            Rectangle {
                id: batteryCard
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.hasBattery ? window.s(92) : window.s(56)
                Layout.maximumHeight: window.hasBattery ? window.s(92) : window.s(56)
                radius: window.s(12)
                color: window.cardBg
                border.width: 1
                border.color: window.isLowBattery ? Qt.alpha(window.red, 0.5) : window.hairline
                clip: true
                Behavior on border.color { ColorAnimation { duration: 300 } }

                // Subtle top edge accent hairline (inset inside rounded corners)
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: parent.radius
                    anchors.rightMargin: parent.radius
                    height: window.s(2)
                    radius: height / 2
                    opacity: 0.85
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.15; color: window.batAccent; Behavior on color { ColorAnimation { duration: 350 } } }
                        GradientStop { position: 0.85; color: Qt.alpha(window.batAccentEnd, 0.45); Behavior on color { ColorAnimation { duration: 350 } } }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Desktop / AC Power Fallback (no battery detected)
                RowLayout {
                    visible: !window.hasBattery
                    anchors.fill: parent
                    anchors.leftMargin: window.s(16)
                    anchors.rightMargin: window.s(16)
                    spacing: window.s(12)

                    Rectangle {
                        Layout.preferredWidth: window.s(36)
                        Layout.preferredHeight: window.s(36)
                        radius: window.s(10)
                        color: Qt.alpha(window.blue, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(window.blue, 0.3)

                        Text {
                            anchors.centerIn: parent
                            text: "󰚥"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(18)
                            color: window.blue
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(2)
                        Text {
                            text: "AC Power"
                            font.family: "SF Pro Display"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(15)
                            color: window.text
                        }
                        Text {
                            text: "Direct line supply · No battery detected"
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(11)
                            color: window.subtext0
                        }
                    }
                }

                // Battery Active Layout
                ColumnLayout {
                    visible: window.hasBattery
                    anchors.fill: parent
                    anchors.leftMargin: window.s(14)
                    anchors.rightMargin: window.s(14)
                    anchors.topMargin: window.s(11)
                    anchors.bottomMargin: window.s(11)
                    spacing: window.s(8)

                    // Top Row: Percentage + Status Badge (Left) | Time Remaining (Right)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(10)

                        // Left: Big crisp percentage + status pill
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: window.s(2)

                            RowLayout {
                                spacing: window.s(8)

                                Text {
                                    text: Math.round(window.animCapacity) + "%"
                                    font.family: "SF Pro Display"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(28)
                                    color: window.text
                                    lineHeight: 0.95
                                }

                                // Status micro-badge
                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.preferredHeight: window.s(19)
                                    Layout.preferredWidth: statusBadgeRow.implicitWidth + window.s(12)
                                    radius: window.s(5)
                                    color: Qt.alpha(window.batAccent, 0.14)
                                    border.width: 1
                                    border.color: Qt.alpha(window.batAccent, 0.35)
                                    Behavior on color { ColorAnimation { duration: 300 } }
                                    Behavior on border.color { ColorAnimation { duration: 300 } }

                                    RowLayout {
                                        id: statusBadgeRow
                                        anchors.centerIn: parent
                                        spacing: window.s(5)

                                        Text {
                                            text: window.isCharging ? "󰂄" : (window.batStatus === "Full" ? "󰁹" : "󰂀")
                                            font.family: "SF Pro "
                                            font.pixelSize: window.s(12)
                                            color: window.batAccent
                                            Behavior on color { ColorAnimation { duration: 300 } }
                                        }

                                        Text {
                                            text: {
                                                if (window.isCharging) return "CHARGING";
                                                if (window.batStatus === "Full") return "CHARGED";
                                                if (window.isLowBattery) return "LOW";
                                                return "ON BATTERY";
                                            }
                                            font.family: "SF Pro Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.6)
                                            color: window.batAccent
                                            Behavior on color { ColorAnimation { duration: 300 } }
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "BATTERY POWER"
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(10)
                                font.letterSpacing: window.s(1.0)
                                color: window.subtext0
                            }
                        }

                        // Right: Time Remaining Readout
                        ColumnLayout {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            spacing: window.s(1)

                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                spacing: window.s(5)

                                Text {
                                    text: "󰅐"
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(12)
                                    color: window.batAccent
                                    Behavior on color { ColorAnimation { duration: 300 } }
                                }

                                Text {
                                    text: window.batTime
                                    font.family: "SF Mono"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(16)
                                    color: window.text
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignRight
                                text: window.isCharging ? "UNTIL FULL" : (window.batStatus === "Full" ? "AC CONNECTED" : "REMAINING")
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(9)
                                font.letterSpacing: window.s(0.8)
                                color: window.subtext0
                            }
                        }
                    }

                    // Bottom: Single Continuous Battery Bar
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(10)
                        radius: window.s(5)
                        color: Qt.alpha(window.crust, 0.55)
                        border.width: 1
                        border.color: Qt.alpha(window.text, 0.08)
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * Math.max(0.0, Math.min(1.0, window.animCapacity / 100.0))
                            radius: parent.radius
                            color: window.batAccent
                            Behavior on color { ColorAnimation { duration: 350 } }
                        }

                        // Subtle charging sweep highlight clipped to the bar
                        Rectangle {
                            visible: window.isCharging
                            property real sweepPos: -0.25
                            NumberAnimation on sweepPos {
                                running: window.isCharging
                                loops: Animation.Infinite
                                from: -0.25
                                to: 1.0
                                duration: 2000
                                easing.type: Easing.InOutQuad
                            }

                            x: parent.width * sweepPos
                            y: 0
                            width: parent.width * 0.25
                            height: parent.height
                            radius: parent.radius
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.5; color: Qt.alpha("#ffffff", 0.22) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3. SYSTEM TELEMETRY (2x2 PRECISION GRID)
            // =================================================================
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                columns: 2
                rowSpacing: window.s(8)
                columnSpacing: window.s(8)

                TelemetryTile {
                    label: "CPU LOAD"
                    icon: ""
                    value: window.cpuUsage
                    suffix: "%"
                    accent: window.blue
                    accentEnd: window.sapphire
                }

                TelemetryTile {
                    label: "MEMORY"
                    icon: "󰍛"
                    value: window.ramUsage
                    suffix: "%"
                    accent: window.mauve
                    accentEnd: window.pink
                }

                TelemetryTile {
                    label: "STORAGE"
                    icon: "󰋊"
                    value: window.diskUsage
                    suffix: "%"
                    accent: window.peach
                    accentEnd: window.yellow
                }

                TelemetryTile {
                    label: "SYSTEM TEMP"
                    icon: ""
                    value: window.sysTemp
                    suffix: "°"
                    accent: window.sysTemp >= 75 ? window.red : (window.sysTemp >= 55 ? window.peach : window.teal)
                    accentEnd: window.sysTemp >= 75 ? window.maroon : window.yellow
                }
            }

            // =================================================================
            // 4. HARDWARE SLIDERS (BRIGHTNESS & VOLUME)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.hasBacklight ? window.s(80) : window.s(42)
                Layout.maximumHeight: window.hasBacklight ? window.s(80) : window.s(42)
                radius: window.s(11)
                color: window.cardBg
                border.width: 1
                border.color: window.hairline

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(12)
                    anchors.topMargin: window.s(4)
                    anchors.bottomMargin: window.s(4)
                    spacing: window.s(2)

                    // Brightness Row
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(32)
                        visible: window.hasBacklight
                        spacing: window.s(10)

                        Item {
                            Layout.preferredWidth: window.s(26)
                            Layout.preferredHeight: window.s(26)

                            Text {
                                anchors.centerIn: parent
                                text: window.sysBrightness > 66 ? "󰃠" : (window.sysBrightness > 33 ? "󰃟" : "󰃞")
                                font.family: "SF Pro "
                                font.pixelSize: window.s(16)
                                color: window.batAccent
                                Behavior on color { ColorAnimation { duration: 200 } }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(24)

                            Timer {
                                id: briCmdThrottle
                                interval: 50
                                property int targetPct: -1
                                onTriggered: {
                                    if (targetPct >= 0) {
                                        Quickshell.execDetached(["brightnessctl", "set", targetPct + "%"]);
                                        targetPct = -1;
                                    }
                                }
                            }

                            // Recessed precision track
                            Rectangle {
                                id: briTrack
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: briMa.containsMouse || window.isDraggingBri ? window.s(9) : window.s(8)
                                radius: height / 2
                                color: Qt.alpha(window.crust, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(window.text, 0.10)
                                Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: parent.height
                                    width: window.sysBrightness > 0 ? Math.max(height, parent.width * (window.sysBrightness / 100)) : 0
                                    radius: parent.radius
                                    Behavior on width {
                                        enabled: window.animationsReady
                                        NumberAnimation {
                                            duration: briMa.pressed ? 55 : 180
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: window.batAccent; Behavior on color { ColorAnimation { duration: 300 } } }
                                        GradientStop { position: 1.0; color: Qt.lighter(window.batAccentEnd, 1.12); Behavior on color { ColorAnimation { duration: 300 } } }
                                    }
                                }
                            }

                            // Crisp Thumb
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, (parent.width * (window.sysBrightness / 100)) - (width / 2)))
                                width: briMa.containsMouse || window.isDraggingBri ? window.s(15) : window.s(13)
                                height: width
                                radius: width / 2
                                color: window.text
                                border.width: window.s(2)
                                border.color: window.crust
                                scale: briMa.pressed ? 1.12 : 1.0
                                Behavior on x {
                                    enabled: window.animationsReady
                                    NumberAnimation {
                                        duration: briMa.pressed ? 55 : 180
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: briMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: (mouse) => { briSyncDelay.stop(); window.isDraggingBri = true; updateBri(mouse.x); }
                                onPositionChanged: (mouse) => { if (pressed) updateBri(mouse.x); }
                                onReleased: { briSyncDelay.restart(); }

                                function updateBri(mx) {
                                    let pct = Math.max(0, Math.min(100, Math.round((mx / width) * 100)));
                                    window.sysBrightness = pct;
                                    briCmdThrottle.targetPct = pct;
                                    if (!briCmdThrottle.running) briCmdThrottle.start();
                                }
                            }
                        }

                        Text {
                            Layout.preferredWidth: window.s(36)
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(window.sysBrightness) + "%"
                            font.family: "SF Mono"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(11)
                            color: window.subtext0
                        }
                    }

                    // Hairline divider between sliders
                    Rectangle {
                        visible: window.hasBacklight
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: window.hairline
                    }

                    // Volume Row
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(32)
                        spacing: window.s(10)

                        Rectangle {
                            Layout.preferredWidth: window.s(26)
                            Layout.preferredHeight: window.s(26)
                            radius: window.s(7)
                            color: volIconMa.containsMouse ? Qt.alpha(window.profileAccent, 0.16) : "transparent"
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: window.sysMuted || window.sysVolume === 0 ? "󰖁" : (window.sysVolume > 50 ? "󰕾" : "󰖀")
                                font.family: "SF Pro "
                                font.pixelSize: window.s(16)
                                color: window.sysMuted ? window.overlay0 : window.profileAccent
                                Behavior on color { ColorAnimation { duration: 200 } }
                            }

                            MouseArea {
                                id: volIconMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    volSyncDelay.stop();
                                    window.isDraggingVol = true;
                                    window.sysMuted = !window.sysMuted;
                                    Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
                                    volSyncDelay.restart();
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(24)

                            Timer {
                                id: volCmdThrottle
                                interval: 50
                                property int targetPct: -1
                                onTriggered: {
                                    if (targetPct >= 0) {
                                        if (targetPct > 0 && window.sysMuted) {
                                            window.sysMuted = false;
                                            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"]);
                                        }
                                        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", targetPct + "%"]);
                                        targetPct = -1;
                                    }
                                }
                            }

                            Rectangle {
                                id: volTrack
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: volMa.containsMouse || window.isDraggingVol ? window.s(9) : window.s(8)
                                radius: height / 2
                                color: Qt.alpha(window.crust, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(window.text, 0.10)
                                Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: parent.height
                                    width: window.sysVolume > 0 ? Math.max(height, parent.width * (window.sysVolume / 100)) : 0
                                    radius: parent.radius
                                    opacity: window.sysMuted ? 0.45 : 1.0
                                    Behavior on width {
                                        enabled: window.animationsReady
                                        NumberAnimation {
                                            duration: volMa.pressed ? 55 : 180
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                    Behavior on opacity { NumberAnimation { duration: 180 } }

                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: window.sysMuted ? window.overlay0 : window.profileAccent; Behavior on color { ColorAnimation { duration: 300 } } }
                                        GradientStop { position: 1.0; color: window.sysMuted ? window.overlay1 : Qt.lighter(window.profileAccentEnd, 1.12); Behavior on color { ColorAnimation { duration: 300 } } }
                                    }
                                }
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, (parent.width * (window.sysVolume / 100)) - (width / 2)))
                                width: volMa.containsMouse || window.isDraggingVol ? window.s(15) : window.s(13)
                                height: width
                                radius: width / 2
                                color: window.sysMuted ? window.overlay0 : window.text
                                border.width: window.s(2)
                                border.color: window.crust
                                scale: volMa.pressed ? 1.12 : 1.0
                                Behavior on x {
                                    enabled: window.animationsReady
                                    NumberAnimation {
                                        duration: volMa.pressed ? 55 : 180
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }

                            MouseArea {
                                id: volMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: (mouse) => { volSyncDelay.stop(); window.isDraggingVol = true; updateVol(mouse.x); }
                                onPositionChanged: (mouse) => { if (pressed) updateVol(mouse.x); }
                                onReleased: { volSyncDelay.restart(); }

                                function updateVol(mx) {
                                    let pct = Math.max(0, Math.min(100, Math.round((mx / width) * 100)));
                                    window.sysVolume = pct;
                                    volCmdThrottle.targetPct = pct;
                                    if (!volCmdThrottle.running) volCmdThrottle.start();
                                }
                            }
                        }

                        Text {
                            Layout.preferredWidth: window.s(36)
                            horizontalAlignment: Text.AlignRight
                            text: window.sysMuted ? "MUTE" : (Math.round(window.sysVolume) + "%")
                            font.family: "SF Mono"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(11)
                            color: window.sysMuted ? window.overlay0 : window.subtext0
                        }
                    }
                }
            }

            // =================================================================
            // 5. DISPLAY, THEME & CAFFEINE CONTROLS
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: window.s(7)

                // Row A: Night Light & Theme Mode
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: window.s(36)
                    Layout.maximumHeight: window.s(36)
                    spacing: window.s(8)

                    // Hyprsunset Toggle Tile
                    Rectangle {
                        id: sunsetBtn
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: window.s(10)
                        color: window.sunsetActive
                            ? Qt.alpha(window.blue, 0.18)
                            : (sunsetMa.containsMouse ? window.cardBgHover : window.cardBg)
                        border.width: 1
                        border.color: window.sunsetActive
                            ? Qt.alpha(window.blue, 0.65)
                            : (sunsetMa.containsMouse ? window.hairlineStrong : window.hairline)
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: window.s(12)
                            anchors.rightMargin: window.s(12)
                            spacing: window.s(8)

                            Text {
                                text: "󰈈"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(16)
                                color: window.sunsetActive ? window.blue : window.subtext0
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            Text {
                                text: "Night Light"
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(12)
                                color: window.sunsetActive ? window.text : window.subtext0
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(18)
                                radius: window.s(5)
                                color: window.sunsetActive ? window.blue : Qt.alpha(window.text, 0.08)
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: window.sunsetActive ? "ON" : "OFF"
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(8)
                                    color: window.sunsetActive ? window.crust : window.subtext0
                                }
                            }
                        }

                        MouseArea {
                            id: sunsetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["sh", "-c", "(pidof hyprsunset && pkill hyprsunset) || hyprsunset"]);
                                sysPoller.running = true;
                            }
                        }
                    }

                    // Theme Cycle Tile (Wallpaper -> Dark -> Light)
                    Rectangle {
                        id: themeBtn
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: window.s(10)

                        readonly property bool isStaticTheme: _theme.themeMode !== "wallpaper"
                        readonly property color accentColor: _theme.themeMode === "light" ? window.peach : window.mauve

                        color: isStaticTheme
                            ? Qt.alpha(accentColor, 0.18)
                            : (themeMa.containsMouse ? window.cardBgHover : window.cardBg)
                        border.width: 1
                        border.color: isStaticTheme
                            ? Qt.alpha(accentColor, 0.65)
                            : (themeMa.containsMouse ? window.hairlineStrong : window.hairline)
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: window.s(12)
                            anchors.rightMargin: window.s(12)
                            spacing: window.s(8)

                            Text {
                                text: _theme.themeMode === "dark" ? "󰖔" : (_theme.themeMode === "light" ? "󰖙" : "󰏘")
                                font.family: "SF Pro "
                                font.pixelSize: window.s(16)
                                color: themeBtn.isStaticTheme ? themeBtn.accentColor : window.subtext0
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            Text {
                                text: "Theme"
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(12)
                                color: themeBtn.isStaticTheme ? window.text : window.subtext0
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                Layout.preferredWidth: themeBadgeTxt.implicitWidth + window.s(12)
                                Layout.preferredHeight: window.s(18)
                                radius: window.s(5)
                                color: themeBtn.isStaticTheme ? themeBtn.accentColor : Qt.alpha(window.text, 0.08)
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Text {
                                    id: themeBadgeTxt
                                    anchors.centerIn: parent
                                    text: _theme.themeMode === "dark" ? "DARK" : (_theme.themeMode === "light" ? "LIGHT" : "WALL")
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(8)
                                    color: themeBtn.isStaticTheme ? window.crust : window.subtext0
                                }
                            }
                        }

                        MouseArea {
                            id: themeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: _theme.cycleThemeMode()
                        }
                    }
                }

                // Row B: Caffeine Control Strip
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: window.s(38)
                    Layout.maximumHeight: window.s(38)
                    radius: window.s(10)
                    color: window.cardBg
                    border.width: 1
                    border.color: window.hairline

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: window.s(6)
                        anchors.rightMargin: window.s(6)
                        anchors.topMargin: window.s(5)
                        anchors.bottomMargin: window.s(5)
                        spacing: window.s(5)

                        // Lid Toggle
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.minimumWidth: window.s(42)
                            Layout.fillHeight: true
                            radius: window.s(7)
                            color: window.caffeineLid ? window.mauve : (lidMa.containsMouse ? window.cardBgHover : "transparent")
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: window.s(5)
                                Text {
                                    text: "󰌢"
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(14)
                                    color: window.caffeineLid ? window.crust : window.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: "LID"
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(9)
                                    color: window.caffeineLid ? window.crust : window.subtext0
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: lidMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["hyprcaffeine", "lid", "toggle"]);
                                    sysPoller.running = true;
                                }
                            }
                        }

                        // Monitor Toggle
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.minimumWidth: window.s(42)
                            Layout.fillHeight: true
                            radius: window.s(7)
                            color: window.caffeineMonitor ? window.mauve : (monMa.containsMouse ? window.cardBgHover : "transparent")
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: window.s(5)
                                Text {
                                    text: "󰍹"
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(14)
                                    color: window.caffeineMonitor ? window.crust : window.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: "DISP"
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(9)
                                    color: window.caffeineMonitor ? window.crust : window.subtext0
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: monMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["hyprcaffeine", "monitor", "toggle"]);
                                    sysPoller.running = true;
                                }
                            }
                        }

                        // Idle Toggle
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.minimumWidth: window.s(42)
                            Layout.fillHeight: true
                            radius: window.s(7)
                            color: window.caffeineIdle !== "off" ? window.mauve : (idleMa.containsMouse ? window.cardBgHover : "transparent")
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: window.s(5)
                                Text {
                                    text: "󰛊"
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(14)
                                    color: window.caffeineIdle !== "off" ? window.crust : window.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: {
                                        let raw = window.caffeineIdle;
                                        if (raw === "off") return "IDLE";
                                        if (raw === "infinite") return "∞";
                                        return raw;
                                    }
                                    font.family: window.caffeineIdle === "off" ? "SF Pro Text" : "SF Mono"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(9)
                                    color: window.caffeineIdle !== "off" ? window.crust : window.subtext0
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: idleMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["hyprcaffeine", "toggle"]);
                                    sysPoller.running = true;
                                }
                            }
                        }

                        // Subtle Separator
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: window.s(20)
                            color: window.hairlineStrong
                        }

                        // Inline Caffeine Timer Control
                        Rectangle {
                            Layout.preferredWidth: window.s(108)
                            Layout.fillHeight: true
                            radius: window.s(7)
                            color: Qt.alpha(window.text, 0.05)
                            border.width: 1
                            border.color: timerValInput.activeFocus ? Qt.alpha(window.mauve, 0.6) : window.hairline
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(3)
                                spacing: window.s(2)

                                TextInput {
                                    id: timerValInput
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: "SF Mono"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(12)
                                    color: window.text
                                    selectionColor: Qt.alpha(window.mauve, 0.35)
                                    text: "30"
                                    validator: IntValidator { bottom: 1; top: 999 }
                                }

                                Rectangle {
                                    Layout.preferredWidth: window.s(24)
                                    Layout.fillHeight: true
                                    radius: window.s(5)
                                    color: unitMa.containsMouse ? Qt.alpha(window.text, 0.1) : "transparent"

                                    Text {
                                        id: timerUnitTxt
                                        anchors.centerIn: parent
                                        text: "m"
                                        font.family: "SF Mono"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(11)
                                        color: window.subtext0
                                    }

                                    MouseArea {
                                        id: unitMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { timerUnitTxt.text = timerUnitTxt.text === "m" ? "h" : "m"; }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: window.s(28)
                                    Layout.fillHeight: true
                                    radius: window.s(5)
                                    color: applyMa.containsMouse ? window.mauve : Qt.alpha(window.mauve, 0.22)
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰄬"
                                        font.family: "SF Pro "
                                        font.pixelSize: window.s(14)
                                        color: applyMa.containsMouse ? window.crust : window.mauve
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }

                                    MouseArea {
                                        id: applyMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Quickshell.execDetached(["hyprcaffeine", "on", timerValInput.text + timerUnitTxt.text]);
                                            sysPoller.running = true;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 6. POWER PROFILES (SEGMENTED CONTROL)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(38)
                Layout.maximumHeight: window.s(38)
                radius: window.s(10)
                color: window.cardBg
                border.width: 1
                border.color: window.hairline

                // Sliding Active Pill
                Rectangle {
                    id: sliderPill
                    property real inset: window.s(3)
                    width: (parent.width - (inset * 2)) / 3
                    height: parent.height - (inset * 2)
                    y: inset
                    radius: window.s(8)
                    x: {
                        if (window.powerProfile === "performance") return inset;
                        if (window.powerProfile === "balanced") return inset + width;
                        return inset + (width * 2);
                    }
                    Behavior on x {
                        enabled: window.animationsReady
                        SpringAnimation {
                            spring: 4.5
                            damping: 0.36
                            epsilon: 0.25
                        }
                    }

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: window.profileAccent; Behavior on color { ColorAnimation { duration: 260 } } }
                        GradientStop { position: 1.0; color: window.profileAccentEnd; Behavior on color { ColorAnimation { duration: 260 } } }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: window.s(3)
                    spacing: 0

                    Repeater {
                        model: ListModel {
                            ListElement { name: "performance"; icon: "󰓅"; label: "Perform" }
                            ListElement { name: "balanced"; icon: "󰗑"; label: "Balance" }
                            ListElement { name: "power-saver"; icon: "󰌪"; label: "Saver" }
                        }

                        delegate: Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool isActive: window.powerProfile === name

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: window.s(6)
                                scale: profileMa.pressed ? 0.94 : (profileMa.containsMouse && !isActive ? 1.03 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                Text {
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(15)
                                    color: isActive ? window.crust : (profileMa.containsMouse ? window.text : window.subtext0)
                                    text: icon
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }

                                Text {
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(12)
                                    color: isActive ? window.crust : (profileMa.containsMouse ? window.text : window.subtext0)
                                    text: label
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }
                            }

                            MouseArea {
                                id: profileMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    profileSyncDelay.stop();
                                    window.isSettingProfile = true;
                                    window.powerProfile = name;
                                    widgetCache.powerProfile = name;
                                    Quickshell.execDetached(["powerprofilesctl", "set", name]);
                                    profileSyncDelay.restart();
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 7. SYSTEM POWER ACTIONS (HOLD-TO-CONFIRM DOCK)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(54)
                Layout.maximumHeight: window.s(54)
                spacing: window.s(8)

                Repeater {
                    model: ListModel {
                        ListElement { cmd: "bash ~/.config/hypr/scripts/lock.sh"; icon: ""; label: "LOCK"; baseColor: "mauve"; weight: 1.0 }
                        ListElement { cmd: "bash ~/.config/hypr/scripts/suspend.sh"; icon: "ᶻ 𝗓 𝗓"; label: "SLEEP"; baseColor: "blue"; weight: 1.5 }
                        ListElement { cmd: "bash ~/.config/hypr/scripts/suspend.sh hibernate"; icon: ""; label: "HIBER"; baseColor: "sapphire"; weight: 1.5 }
                        ListElement { cmd: "hyprshutdown -t 'Restarting...' --post-cmd 'reboot'"; icon: "󰑓"; label: "REBOOT"; baseColor: "yellow"; weight: 2.5 }
                        ListElement { cmd: "hyprshutdown -t 'Shutting down...' --post-cmd 'shutdown -P 0'"; icon: ""; label: "POWER"; baseColor: "red"; weight: 3.5 }
                    }

                    delegate: Rectangle {
                        id: actionCapsule
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: window.s(11)
                        clip: true

                        property color c1: window[baseColor] || window.blue
                        property color c2: Qt.lighter(c1, 1.15)

                        color: actionMa.containsMouse ? Qt.alpha(c1, 0.12) : window.cardBg
                        border.width: 1
                        border.color: actionMa.containsMouse || actionCapsule.fillLevel > 0 ? Qt.alpha(c1, 0.6) : window.hairline
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        scale: actionMa.pressed ? 0.96 : 1.0
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        property real fillLevel: 0.0
                        property bool triggered: false
                        property real flashOpacity: 0.0

                        // Rounded inner mask for fill & flash overlays
                        Rectangle {
                            id: actionFillMask
                            anchors.fill: actionFillLayer
                            radius: Math.max(0, actionCapsule.radius - actionCapsule.border.width)
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            id: actionFillLayer
                            anchors.fill: parent
                            anchors.margins: actionCapsule.border.width
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: actionFillMask
                            }

                            // Crisp bottom-to-top progress fill
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: parent.height * actionCapsule.fillLevel

                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0.0; color: actionCapsule.c2 }
                                    GradientStop { position: 1.0; color: actionCapsule.c1 }
                                }

                                // Bright leading edge hairline
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: window.s(2)
                                    color: Qt.lighter(actionCapsule.c2, 1.25)
                                    visible: actionCapsule.fillLevel > 0.01 && actionCapsule.fillLevel < 0.99
                                }
                            }

                            // Completion flash
                            Rectangle {
                                anchors.fill: parent
                                color: "#ffffff"
                                opacity: actionCapsule.flashOpacity
                            }
                        }

                        // Base content
                        Column {
                            id: actionBaseCol
                            anchors.centerIn: parent
                            spacing: window.s(2)

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.family: "SF Pro "
                                font.pixelSize: window.s(16)
                                color: actionMa.containsMouse ? actionCapsule.c1 : window.text
                                text: icon
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.family: "SF Pro Text"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(8)
                                font.letterSpacing: window.s(0.6)
                                color: actionMa.containsMouse ? window.text : window.subtext0
                                text: label
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }

                        // Inverted contrast content clipped to fill height
                        Item {
                            anchors.left: actionFillLayer.left
                            anchors.right: actionFillLayer.right
                            anchors.bottom: actionFillLayer.bottom
                            height: actionFillLayer.height * actionCapsule.fillLevel
                            clip: true

                            Column {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: actionBaseCol.y - (actionFillLayer.y + actionFillLayer.height - parent.height)
                                spacing: actionBaseCol.spacing

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(16)
                                    color: window.crust
                                    text: icon
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(8)
                                    font.letterSpacing: window.s(0.6)
                                    color: window.crust
                                    text: label
                                }
                            }
                        }

                        MouseArea {
                            id: actionMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: actionCapsule.triggered ? Qt.ArrowCursor : Qt.PointingHandCursor

                            onPressed: {
                                if (!actionCapsule.triggered) {
                                    drainAnim.stop();
                                    fillAnim.start();
                                }
                            }
                            onReleased: {
                                if (!actionCapsule.triggered && actionCapsule.fillLevel < 1.0) {
                                    fillAnim.stop();
                                    drainAnim.start();
                                }
                            }
                            onCanceled: {
                                if (!actionCapsule.triggered && actionCapsule.fillLevel < 1.0) {
                                    fillAnim.stop();
                                    drainAnim.start();
                                }
                            }
                        }

                        NumberAnimation {
                            id: cardFlashAnim
                            target: actionCapsule
                            property: "flashOpacity"
                            to: 0
                            duration: 350
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            id: fillAnim
                            target: actionCapsule
                            property: "fillLevel"
                            to: 1.0
                            duration: (550 * weight) * (1.0 - actionCapsule.fillLevel)
                            easing.type: Easing.InSine
                            onFinished: {
                                actionCapsule.triggered = true;
                                actionCapsule.flashOpacity = 0.55;
                                cardFlashAnim.start();
                                exitAnim.start();
                                exitTimer.start();
                            }
                        }

                        NumberAnimation {
                            id: drainAnim
                            target: actionCapsule
                            property: "fillLevel"
                            to: 0.0
                            duration: 700 * actionCapsule.fillLevel
                            easing.type: Easing.OutCubic
                        }

                        Timer {
                            id: exitTimer
                            interval: 500
                            onTriggered: {
                                Quickshell.execDetached(["sh", "-c", cmd]);
                                Quickshell.execDetached(["sh", "-c", "echo 'close' > " + paths.runDir + "/widget_state"]);
                            }
                        }
                    }
                }
            }
        }
    }
}
