import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import Quickshell
import Quickshell.Io
import QtQuick.Window
import "../"

Item {
    id: window
    focus: true

    property bool standaloneWindow: false
    property var dragContainer: null
    signal requestClose()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragEnded()

    Caching { id: paths }

    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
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
    readonly property color overlay0: _theme.overlay0 || "#6c7086"
    readonly property color overlay1: _theme.overlay1 || "#7f849c"
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2

    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color pink: _theme.pink
    readonly property color red: _theme.red
    readonly property color peach: _theme.peach
    readonly property color yellow: _theme.yellow
    readonly property color green: _theme.green
    readonly property color sapphire: _theme.sapphire
    readonly property color blue: _theme.blue || "#89b4fa"

    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    // -------------------------------------------------------------------------
    // STATE & POLLING
    // -------------------------------------------------------------------------
    property var globalDate: new Date()
    property var appDate: new Date()
    readonly property var activeDate: window.selectedAppClass === "" ? window.globalDate : window.appDate

    property string selectedDateStr: ""
    property string selectedAppClass: ""
    property string selectedAppName: ""
    property string selectedAppIcon: ""
    property int totalSeconds: 0
    property int averageSeconds: 0
    property int yesterdaySeconds: 0
    property string weekRangeStr: ""
    property string liveActiveApp: "Desktop"

    property bool isWeekView: false
    property var topApps: []
    property var weekData: []
    property real maxWeekTotal: 1
    property var monthData: []
    property real maxMonthTotal: 1

    property var weekAppsData: []
    property var weekHeatmapData: [[], [], [], [], [], [], []]
    property real maxWeekHour: 1
    property string peakUsageHours: "N/A"

    property var hourlyData: new Array(48).fill(0)
    property real maxHourlyTotal: 1

    property real animatedTotalSeconds: 0
    Behavior on animatedTotalSeconds {
        NumberAnimation { duration: 450; easing.type: Easing.OutCubic }
    }
    onTotalSecondsChanged: animatedTotalSeconds = totalSeconds

    readonly property bool isTodaySelected: getIsoDate(window.activeDate) === getIsoDate(new Date())
    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/focustime"
    readonly property string stateFilePath: paths.getRunDir("focustime") + "/focustime_state.json"

    // --- CRISP ENTRANCE ---
    property real introProgress: 0
    NumberAnimation on introProgress {
        id: introAnim
        from: 0
        to: 1.0
        duration: 220
        easing.type: Easing.OutCubic
        running: true
    }

    Component.onCompleted: {
        window.globalDate = new Date();
        requestDataUpdate();
    }

    onVisibleChanged: {
        if (visible) {
            // Ensure current date is never stale if session crossed midnight
            if (window.selectedAppClass === "" && !window.isWeekView) {
                window.globalDate = new Date();
            }
            introAnim.restart();
            requestDataUpdate();
        }
    }

    // --- SHARED DATA INGESTION ---
    function updateFromData(data) {
        if (!data) return;
        window.selectedDateStr = data.selected_date || getIsoDate(window.activeDate);
        window.totalSeconds = data.total || 0;
        window.averageSeconds = data.average || 0;
        window.yesterdaySeconds = data.yesterday || 0;
        window.weekRangeStr = data.week_range || "";
        window.liveActiveApp = data.current || "Desktop";

        window.topApps = data.apps || [];
        syncAppsModel();

        window.weekAppsData = data.week_apps || [];
        syncWeekAppsModel();

        window.weekHeatmapData = data.week_heatmap || [[], [], [], [], [], [], []];
        let mwh = 1;
        let hourSums = new Array(24).fill(0);

        for (let i = 0; i < 7; i++) {
            if (!window.weekHeatmapData[i]) continue;
            for (let j = 0; j < 24; j++) {
                let v = window.weekHeatmapData[i][j] || 0;
                if (v > mwh) mwh = v;
                hourSums[j] += v;
            }
        }
        window.maxWeekHour = mwh;

        let max2HourVal = -1;
        let peakStart = 0;
        for (let h = 0; h < 23; h++) {
            let current2H = hourSums[h] + hourSums[h + 1];
            if (current2H > max2HourVal) {
                max2HourVal = current2H;
                peakStart = h;
            }
        }

        function formatAMPM(hour) {
            let ampm = hour >= 12 ? "PM" : "AM";
            let h12 = hour % 12;
            h12 = h12 ? h12 : 12;
            return h12 + " " + ampm;
        }

        window.peakUsageHours = max2HourVal > 0
            ? (formatAMPM(peakStart) + " – " + formatAMPM(peakStart + 2))
            : "N/A";

        let parsedWeek = data.week || [];
        if (JSON.stringify(window.weekData) !== JSON.stringify(parsedWeek)) {
            window.weekData = parsedWeek;
            syncWeekModel();
        }

        let parsedMonth = data.month || [];
        if (JSON.stringify(window.monthData) !== JSON.stringify(parsedMonth)) {
            window.monthData = parsedMonth;
            syncMonthModel();
        }

        window.hourlyData = data.hourly || new Array(48).fill(0);
        let currentMaxHour = 1;
        for (let i = 0; i < 48; i++) {
            if (window.hourlyData[i] > currentMaxHour) currentMaxHour = window.hourlyData[i];
        }
        window.maxHourlyTotal = currentMaxHour;
    }

    function runStatsPoller() {
        let cmd = ["python3", window.scriptsDir + "/get_stats.py", getIsoDate(window.activeDate)];
        if (window.selectedAppClass !== "") {
            cmd.push("--app");
            cmd.push(window.selectedAppClass);
        }
        cmd.push("--db-dir");
        cmd.push(paths.getStateDir("focustime"));
        statsPoller.command = cmd;
        statsPoller.running = true;
    }

    // --- DATA FETCHING ROUTING (WITH ROBUST FALLBACK FOR TODAY) ---
    function requestDataUpdate() {
        if (window.selectedAppClass === "" && getIsoDate(window.activeDate) === getIsoDate(new Date())) {
            liveFileReader.running = true;
        } else {
            runStatsPoller();
        }
    }

    // Reads XDG runtime state file first, falls back to /tmp/quickshell/focustime, then falls back to get_stats.py
    Process {
        id: liveFileReader
        command: [
            "bash", "-c",
            "if [ -s '" + window.stateFilePath + "' ]; then cat '" + window.stateFilePath + "'; " +
            "elif [ -s '/tmp/quickshell/focustime/focustime_state.json' ]; then cat '/tmp/quickshell/focustime/focustime_state.json'; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = this.text.trim();
                if (raw !== "") {
                    try {
                        let data = JSON.parse(raw);
                        if (data.selected_date === window.getIsoDate(new Date())) {
                            window.updateFromData(data);
                            return;
                        }
                    } catch (e) {}
                }
                // Fallback to SQLite query via get_stats.py if live state file is missing or stale
                window.runStatsPoller();
            }
        }
    }

    Timer {
        interval: 2000
        running: window.visible && window.isTodaySelected
        repeat: true
        onTriggered: window.requestDataUpdate()
    }

    Process {
        id: statsPoller
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = this.text.trim();
                if (raw === "") return;
                try {
                    let data = JSON.parse(raw);
                    window.updateFromData(data);
                } catch (e) {}
            }
        }
    }

    // --- DATE HELPERS ---
    function getIsoDate(d) {
        let z = d.getTimezoneOffset() * 60000;
        return (new Date(d - z)).toISOString().slice(0, 10);
    }

    function getFancyDate(d) {
        let monthName = window.monthNames[d.getMonth()];
        let dateNum = d.getDate();
        let isToday = getIsoDate(d) === getIsoDate(new Date());
        return isToday ? "Today" : `${monthName} ${dateNum}`;
    }

    function changeDay(offsetDays) {
        let d = new Date(window.activeDate);
        d.setDate(d.getDate() + offsetDays);
        if (window.selectedAppClass === "") {
            window.globalDate = d;
        } else {
            window.appDate = d;
        }
        window.requestDataUpdate();
    }

    function jumpToToday() {
        let now = new Date();
        if (window.selectedAppClass === "") {
            window.globalDate = now;
        } else {
            window.appDate = now;
        }
        window.requestDataUpdate();
    }

    function changeToDate(clickedDateStr) {
        if (!clickedDateStr) return;
        let currentIso = getIsoDate(window.activeDate);
        if (clickedDateStr === currentIso) return;
        let dCurrent = new Date(currentIso + "T12:00:00");
        let dClicked = new Date(clickedDateStr + "T12:00:00");
        let diffDays = Math.round((dClicked - dCurrent) / (1000 * 60 * 60 * 24));
        if (diffDays !== 0) changeDay(diffDays);
    }

    ListModel { id: appListModel }
    ListModel { id: weekAppListModel }
    ListModel { id: weekListModel }
    ListModel { id: monthListModel }

    function syncAppsModel() {
        for (let i = 0; i < window.topApps.length; i++) {
            let app = window.topApps[i];
            if (i < appListModel.count) {
                appListModel.setProperty(i, "name", app.name);
                appListModel.setProperty(i, "appClass", app.class);
                appListModel.setProperty(i, "icon", app.icon || "");
                appListModel.setProperty(i, "seconds", app.seconds);
                appListModel.setProperty(i, "percent", app.percent);
            } else {
                appListModel.append({
                    name: app.name,
                    appClass: app.class,
                    icon: app.icon || "",
                    seconds: app.seconds,
                    percent: app.percent
                });
            }
        }
        while (appListModel.count > window.topApps.length) {
            appListModel.remove(appListModel.count - 1);
        }
    }

    function syncWeekAppsModel() {
        for (let i = 0; i < window.weekAppsData.length; i++) {
            let app = window.weekAppsData[i];
            if (i < weekAppListModel.count) {
                weekAppListModel.setProperty(i, "name", app.name);
                weekAppListModel.setProperty(i, "appClass", app.class);
                weekAppListModel.setProperty(i, "icon", app.icon || "");
                weekAppListModel.setProperty(i, "seconds", app.seconds);
                weekAppListModel.setProperty(i, "percent", app.percent);
            } else {
                weekAppListModel.append({
                    name: app.name,
                    appClass: app.class,
                    icon: app.icon || "",
                    seconds: app.seconds,
                    percent: app.percent
                });
            }
        }
        while (weekAppListModel.count > window.weekAppsData.length) {
            weekAppListModel.remove(weekAppListModel.count - 1);
        }
    }

    function syncWeekModel() {
        let currentMax = 1;
        for (let i = 0; i < window.weekData.length; i++) {
            if (window.weekData[i].total > currentMax) currentMax = window.weekData[i].total;
        }
        window.maxWeekTotal = currentMax;

        for (let i = 0; i < window.weekData.length; i++) {
            let w = window.weekData[i];
            if (i < weekListModel.count) {
                weekListModel.setProperty(i, "dateStr", w.date);
                weekListModel.setProperty(i, "dayName", w.day);
                weekListModel.setProperty(i, "total", w.total);
                weekListModel.setProperty(i, "isTarget", w.is_target);
            } else {
                weekListModel.append({
                    dateStr: w.date,
                    dayName: w.day,
                    total: w.total,
                    isTarget: w.is_target
                });
            }
        }
        while (weekListModel.count > window.weekData.length) {
            weekListModel.remove(weekListModel.count - 1);
        }
    }

    function syncMonthModel() {
        let currentMax = 1;
        for (let i = 0; i < window.monthData.length; i++) {
            if (window.monthData[i].total > currentMax) currentMax = window.monthData[i].total;
        }
        window.maxMonthTotal = currentMax;

        for (let i = 0; i < window.monthData.length; i++) {
            let m = window.monthData[i];
            if (i < monthListModel.count) {
                monthListModel.setProperty(i, "dateStr", m.date);
                monthListModel.setProperty(i, "total", m.total);
                monthListModel.setProperty(i, "isTarget", m.is_target);
            } else {
                monthListModel.append({
                    dateStr: m.date,
                    total: m.total,
                    isTarget: m.is_target
                });
            }
        }
        while (monthListModel.count > window.monthData.length) {
            monthListModel.remove(monthListModel.count - 1);
        }
    }

    function formatTimeLarge(secs) {
        let h = Math.floor(secs / 3600);
        let m = Math.floor((secs % 3600) / 60);
        if (h > 0) return h + "h " + m + "m";
        return m + "m";
    }

    function formatTimeList(secs) {
        let h = Math.floor(secs / 3600);
        let m = Math.floor((secs % 3600) / 60);
        if (h > 0) return h + "h " + m.toString().padStart(2, "0") + "m";
        return m + "m";
    }

    // -------------------------------------------------------------------------
    // KEYBOARD SHORTCUTS
    // -------------------------------------------------------------------------
    Shortcut { sequence: "Left"; onActivated: changeDay(window.isWeekView ? -7 : -1) }
    Shortcut { sequence: "Right"; onActivated: changeDay(window.isWeekView ? 7 : 1) }
    Shortcut { sequence: "Home"; onActivated: changeDay(-7) }
    Shortcut { sequence: "End"; onActivated: changeDay(7) }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: window.selectedAppClass !== "" || window.isWeekView || window.standaloneWindow
        onActivated: {
            if (window.selectedAppClass !== "") {
                window.selectedAppClass = "";
                window.selectedAppName = "";
                window.selectedAppIcon = "";
                window.requestDataUpdate();
            } else if (window.isWeekView) {
                window.isWeekView = false;
            } else if (window.standaloneWindow) {
                window.requestClose();
            }
        }
    }

    // -------------------------------------------------------------------------
    // REUSABLE APP USAGE ROW COMPONENT
    // -------------------------------------------------------------------------
    component AppUsageRow: Rectangle {
        id: rowItem
        property string appName: ""
        property string appIcon: ""
        property int seconds: 0
        property real percent: 0
        signal clicked()

        height: window.s(44)
        radius: window.s(9)
        color: rowMa.containsMouse ? window.cardBgHover : "transparent"
        border.width: 1
        border.color: rowMa.containsMouse ? window.hairlineStrong : "transparent"
        Behavior on color { ColorAnimation { duration: 130 } }
        Behavior on border.color { ColorAnimation { duration: 130 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: window.s(10)
            anchors.rightMargin: window.s(10)
            anchors.topMargin: window.s(6)
            anchors.bottomMargin: window.s(6)
            spacing: window.s(5)

            RowLayout {
                Layout.fillWidth: true
                spacing: window.s(9)

                Rectangle {
                    Layout.preferredWidth: window.s(22)
                    Layout.preferredHeight: window.s(22)
                    radius: window.s(6)
                    color: Qt.alpha(window.text, 0.06)
                    visible: rowItem.appIcon !== ""

                    Image {
                        anchors.centerIn: parent
                        width: window.s(16)
                        height: window.s(16)
                        source: rowItem.appIcon.startsWith("/") ? "file://" + rowItem.appIcon : "image://icon/" + rowItem.appIcon
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                }

                Text {
                    Layout.fillWidth: true
                    font.family: "SF Pro Text"
                    font.weight: Font.DemiBold
                    font.pixelSize: window.s(13)
                    color: window.text
                    text: rowItem.appName
                    elide: Text.ElideRight
                }

                Text {
                    font.family: "SF Mono"
                    font.weight: Font.DemiBold
                    font.pixelSize: window.s(11)
                    color: window.text
                    text: window.formatTimeList(rowItem.seconds)
                }

                Text {
                    Layout.preferredWidth: window.s(36)
                    horizontalAlignment: Text.AlignRight
                    font.family: "SF Mono"
                    font.pixelSize: window.s(10)
                    color: window.overlay1
                    text: Math.round(rowItem.percent) + "%"
                }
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
                    property real ratio: Math.min(1.0, Math.max(0.0, rowItem.percent / 100.0))
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    width: ratio > 0.005 ? Math.max(height, parent.width * ratio) : 0
                    radius: parent.radius
                    Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: window.mauve }
                        GradientStop { position: 1.0; color: window.blue }
                    }
                }
            }
        }

        MouseArea {
            id: rowMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rowItem.clicked()
        }
    }

    // -------------------------------------------------------------------------
    // UI LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: window.introProgress
        transform: Translate { y: window.s(10) * (1.0 - window.introProgress) }

        Rectangle {
            anchors.fill: parent
            radius: window.s(14)
            color: Qt.alpha(window.base, 0.90)
            border.color: window.hairlineStrong
            border.width: 1
            clip: true

            // Inset Top Accent Hairline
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
                    GradientStop { position: 0.15; color: window.mauve }
                    GradientStop { position: 0.85; color: Qt.alpha(window.blue, 0.50) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: window.s(14)
                anchors.rightMargin: window.s(14)
                anchors.bottomMargin: window.s(14)
                anchors.topMargin: window.s(10)
                spacing: window.s(10)

                // =============================================================
                // 0. DRAGGABLE HEADER BAR (Standalone PanelWindow)
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: window.s(32)
                    visible: window.standaloneWindow
                    radius: window.s(8)
                    color: focusDragArea.pressed
                        ? Qt.alpha(window.mauve, 0.14)
                        : (focusDragArea.containsMouse ? Qt.alpha(window.text, 0.05) : "transparent")
                    border.color: focusDragArea.pressed
                        ? Qt.alpha(window.mauve, 0.30)
                        : (focusDragArea.containsMouse ? Qt.alpha(window.text, 0.08) : "transparent")
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    MouseArea {
                        id: focusDragArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real lastStageX: 0
                        property real lastStageY: 0

                        onPressed: function(mouse) {
                            if (window.dragContainer) {
                                var pt = focusDragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
                                lastStageX = pt.x
                                lastStageY = pt.y
                            }
                            window.dragStarted()
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed || !window.dragContainer) return
                            var pt = focusDragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
                            var dx = pt.x - lastStageX
                            var dy = pt.y - lastStageY
                            lastStageX = pt.x
                            lastStageY = pt.y
                            if (dx !== 0 || dy !== 0) {
                                window.dragMoved(dx, dy)
                            }
                        }

                        onReleased: window.dragEnded()
                        onCanceled: window.dragEnded()
                    }

                    // Left title badge
                    RowLayout {
                        anchors.left: parent.left
                        anchors.leftMargin: window.s(6)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: window.s(7)

                        Rectangle {
                            Layout.preferredWidth: window.s(22)
                            Layout.preferredHeight: window.s(22)
                            radius: window.s(6)
                            color: Qt.alpha(window.mauve, 0.16)
                            border.color: Qt.alpha(window.mauve, 0.28)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰥔"
                                color: window.mauve
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(13)
                            }
                        }

                        Text {
                            text: "Focus Time"
                            color: window.text
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.DemiBold
                        }
                    }

                    // Center tactile 6-dot drag grip
                    Grid {
                        anchors.centerIn: parent
                        columns: 3
                        rowSpacing: window.s(3)
                        columnSpacing: window.s(4)

                        Repeater {
                            model: 6
                            delegate: Rectangle {
                                width: window.s(3)
                                height: window.s(3)
                                radius: width / 2
                                color: focusDragArea.pressed
                                    ? window.mauve
                                    : (focusDragArea.containsMouse ? Qt.alpha(window.text, 0.65) : Qt.alpha(window.text, 0.25))

                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    // Right close button
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: window.s(4)
                        anchors.verticalCenter: parent.verticalCenter
                        width: window.s(24)
                        height: window.s(24)
                        radius: window.s(6)
                        color: focusCloseMouse.containsMouse ? Qt.alpha(window.text, 0.12) : Qt.alpha(window.surface0, 0.45)
                        border.color: focusCloseMouse.containsMouse ? Qt.alpha(window.text, 0.16) : Qt.alpha(window.text, 0.08)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: focusCloseMouse.containsMouse ? window.text : window.subtext0
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(12)
                        }

                        MouseArea {
                            id: focusCloseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.requestClose()
                        }
                    }
                }

                // =============================================================
                // 1. HEADER BAR
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: window.s(36)
                    Layout.maximumHeight: window.s(36)
                    spacing: window.s(8)

                    // Back / Week View Toggle Button
                    Rectangle {
                        Layout.preferredWidth: window.s(34)
                        Layout.preferredHeight: window.s(34)
                        radius: window.s(9)
                        color: navLeftMa.containsMouse ? window.cardBgHover : window.cardBg
                        border.width: 1
                        border.color: navLeftMa.containsMouse ? window.hairlineStrong : window.hairline
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            font.family: "SF Pro "
                            font.pixelSize: window.s(16)
                            color: window.text
                            text: (window.selectedAppClass !== "" || window.isWeekView) ? "󰁍" : "󰃭"
                        }

                        MouseArea {
                            id: navLeftMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (window.selectedAppClass !== "") {
                                    window.selectedAppClass = "";
                                    window.selectedAppName = "";
                                    window.selectedAppIcon = "";
                                    window.requestDataUpdate();
                                } else if (window.isWeekView) {
                                    window.isWeekView = false;
                                } else {
                                    window.isWeekView = true;
                                }
                            }
                        }
                    }

                    // Jump to Today Pill (shown when browsing history)
                    Rectangle {
                        visible: !window.isTodaySelected && !window.isWeekView
                        Layout.preferredHeight: window.s(34)
                        Layout.preferredWidth: todayBtnTxt.implicitWidth + window.s(18)
                        radius: window.s(9)
                        color: todayBtnMa.containsMouse ? Qt.alpha(window.mauve, 0.24) : Qt.alpha(window.mauve, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(window.mauve, 0.45)

                        Text {
                            id: todayBtnTxt
                            anchors.centerIn: parent
                            text: "TODAY"
                            font.family: "SF Mono"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(10)
                            color: window.mauve
                        }

                        MouseArea {
                            id: todayBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.jumpToToday()
                        }
                    }

                    // Live Active Indicator (when on Today)
                    Rectangle {
                        visible: window.isTodaySelected && !window.isWeekView && window.selectedAppClass === ""
                        Layout.preferredHeight: window.s(26)
                        Layout.preferredWidth: Math.min(window.s(170), liveRow.implicitWidth + window.s(16))
                        radius: window.s(7)
                        color: Qt.alpha(window.crust, 0.45)
                        border.width: 1
                        border.color: window.hairline

                        RowLayout {
                            id: liveRow
                            anchors.centerIn: parent
                            spacing: window.s(6)

                            Rectangle {
                                Layout.preferredWidth: window.s(6)
                                Layout.preferredHeight: window.s(6)
                                radius: window.s(3)
                                color: window.green
                            }

                            Text {
                                Layout.maximumWidth: window.s(135)
                                elide: Text.ElideRight
                                text: window.liveActiveApp
                                font.family: "SF Mono"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(10)
                                color: window.subtext0
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Center Title
                    RowLayout {
                        spacing: window.s(8)

                        Image {
                            visible: window.selectedAppClass !== "" && window.selectedAppIcon !== "" && !window.isWeekView
                            source: window.selectedAppIcon.startsWith("/") ? "file://" + window.selectedAppIcon : "image://icon/" + window.selectedAppIcon
                            sourceSize: Qt.size(32, 32)
                            Layout.preferredWidth: window.s(20)
                            Layout.preferredHeight: window.s(20)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                        }

                        Text {
                            font.family: "SF Pro Display"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(17)
                            color: window.text
                            text: window.isWeekView
                                ? (window.weekRangeStr !== "" ? window.weekRangeStr : "Week Overview")
                                : (window.selectedAppClass !== ""
                                    ? (window.selectedAppName + " · " + window.getFancyDate(window.activeDate))
                                    : window.getFancyDate(window.activeDate))
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Prev / Next Segmented Pair
                    Rectangle {
                        Layout.preferredHeight: window.s(34)
                        Layout.preferredWidth: window.s(72)
                        radius: window.s(9)
                        color: window.cardBg
                        border.width: 1
                        border.color: window.hairline

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: window.s(8)
                                color: prevDayMa.containsMouse ? window.cardBgHover : "transparent"
                                Text { anchors.centerIn: parent; font.family: "SF Pro "; text: "󰅁"; color: window.text; font.pixelSize: window.s(16) }
                                MouseArea {
                                    id: prevDayMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.changeDay(window.isWeekView ? -7 : -1)
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: window.s(16)
                                color: window.hairlineStrong
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: window.s(8)
                                color: nextDayMa.containsMouse ? window.cardBgHover : "transparent"
                                Text { anchors.centerIn: parent; font.family: "SF Pro "; text: "󰅂"; color: window.text; font.pixelSize: window.s(16) }
                                MouseArea {
                                    id: nextDayMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.changeDay(window.isWeekView ? 7 : 1)
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 2. VIEW STACK (DAILY / APP VIEW vs WEEK OVERVIEW)
                // =============================================================
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // ---------------------------------------------------------
                    // DAILY & APP DRILL-DOWN VIEW
                    // ---------------------------------------------------------
                    ColumnLayout {
                        visible: !window.isWeekView
                        anchors.fill: parent
                        spacing: window.s(10)

                        // 2.1 KPI METRICS ROW
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: window.s(68)
                            Layout.maximumHeight: window.s(68)
                            spacing: window.s(8)

                            // Daily Average
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: window.s(190)
                                radius: window.s(10)
                                color: window.cardBg
                                border.width: 1
                                border.color: window.hairline

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(2)

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "DAILY AVERAGE"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.8)
                                        color: window.subtext0
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: window.formatTimeList(window.averageSeconds)
                                        font.family: "SF Pro Display"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(18)
                                        color: window.text
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: window.weekRangeStr !== ""
                                        text: window.weekRangeStr
                                        font.family: "SF Mono"
                                        font.pixelSize: window.s(8)
                                        color: window.overlay1
                                    }
                                }
                            }

                            // Hero Total Time
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: window.s(250)
                                radius: window.s(10)
                                color: Qt.alpha(window.mauve, 0.10)
                                border.width: 1
                                border.color: Qt.alpha(window.mauve, 0.35)

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(1)

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: window.selectedAppClass !== "" ? "APP FOCUS TIME" : "TOTAL FOCUS"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.9)
                                        color: window.mauve
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: window.formatTimeLarge(window.animatedTotalSeconds)
                                        font.family: "SF Pro Display"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(28)
                                        color: window.text
                                    }
                                }
                            }

                            // vs Yesterday
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: window.s(190)
                                radius: window.s(10)
                                color: window.cardBg
                                border.width: 1
                                border.color: window.hairline

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(3)

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "VS YESTERDAY"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.8)
                                        color: window.subtext0
                                    }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: window.s(4)
                                        visible: !(window.totalSeconds === 0 && window.yesterdaySeconds === 0) && window.totalSeconds !== window.yesterdaySeconds

                                        Text {
                                            font.family: "SF Pro Display"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(18)
                                            color: (window.totalSeconds - window.yesterdaySeconds) > 0 ? window.peach : window.green
                                            text: (window.totalSeconds - window.yesterdaySeconds) > 0 ? "↑" : "↓"
                                        }

                                        Text {
                                            font.family: "SF Pro Display"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(18)
                                            color: (window.totalSeconds - window.yesterdaySeconds) > 0 ? window.peach : window.green
                                            text: window.formatTimeList(Math.abs(window.totalSeconds - window.yesterdaySeconds))
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: (window.totalSeconds === 0 && window.yesterdaySeconds === 0) || window.totalSeconds === window.yesterdaySeconds
                                        text: (window.totalSeconds === 0 && window.yesterdaySeconds === 0) ? "No data" : "Same"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(13)
                                        color: window.overlay1
                                    }
                                }
                            }
                        }

                        // 2.2 MIDDLE ANALYTICS ROW (WEEK BARS + MONTH HEATMAP)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: window.s(154)
                            Layout.maximumHeight: window.s(154)
                            spacing: window.s(8)

                            // Weekly Bar Chart
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: window.s(380)
                                radius: window.s(10)
                                color: window.cardBg
                                border.width: 1
                                border.color: window.hairline

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: window.s(10)
                                    spacing: window.s(6)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "THIS WEEK"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: window.weekRangeStr
                                            font.family: "SF Mono"
                                            font.pixelSize: window.s(9)
                                            color: window.overlay1
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        RowLayout {
                                            anchors.fill: parent
                                            spacing: window.s(6)

                                            Repeater {
                                                model: weekListModel
                                                delegate: Item {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true

                                                    MouseArea {
                                                        id: barMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: window.changeToDate(model.dateStr)
                                                    }

                                                    // Always-visible compact duration readout
                                                    Text {
                                                        anchors.top: parent.top
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: model.total > 0 ? window.formatTimeLarge(model.total) : "–"
                                                        font.family: "SF Mono"
                                                        font.pixelSize: window.s(8)
                                                        font.weight: (model.isTarget || barMa.containsMouse) ? Font.Bold : Font.Medium
                                                        color: model.isTarget ? window.mauve : (barMa.containsMouse ? window.text : window.overlay1)
                                                    }

                                                    // Bar track + fill
                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.topMargin: window.s(14)
                                                        anchors.bottom: dayLbl.top
                                                        anchors.bottomMargin: window.s(5)
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: parent.width
                                                        radius: window.s(5)
                                                        color: Qt.alpha(window.crust, 0.45)
                                                        border.width: 1
                                                        border.color: model.isTarget ? Qt.alpha(window.mauve, 0.45) : (barMa.containsMouse ? window.hairlineStrong : window.hairline)

                                                        Rectangle {
                                                            property real ratio: Math.min(1.0, Math.max(0.0, model.total / Math.max(window.maxWeekTotal, 1)))
                                                            anchors.bottom: parent.bottom
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            height: ratio > 0.005 ? Math.max(window.s(6), parent.height * ratio) : 0
                                                            radius: parent.radius
                                                            Behavior on height { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

                                                            gradient: Gradient {
                                                                GradientStop { position: 0.0; color: model.isTarget ? window.mauve : Qt.alpha(window.blue, 0.65) }
                                                                GradientStop { position: 1.0; color: model.isTarget ? window.blue : Qt.alpha(window.mauve, 0.40) }
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        id: dayLbl
                                                        anchors.bottom: parent.bottom
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        font.family: "SF Mono"
                                                        font.weight: model.isTarget ? Font.Bold : Font.Medium
                                                        font.pixelSize: window.s(9)
                                                        color: model.isTarget ? window.text : window.overlay1
                                                        text: model.dayName
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Month Heatmap Card
                            Rectangle {
                                Layout.fillWidth: false
                                Layout.fillHeight: true
                                Layout.preferredWidth: window.s(190)
                                radius: window.s(10)
                                color: window.cardBg
                                border.width: 1
                                border.color: window.hairline

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: window.s(9)
                                    spacing: window.s(4)

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.8)
                                        color: window.subtext0
                                        text: window.monthNames[window.activeDate.getMonth()].toUpperCase()
                                    }

                                    // Day-of-week micro headers
                                    Row {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: window.s(3)
                                        Repeater {
                                            model: ["M", "T", "W", "T", "F", "S", "S"]
                                            Text {
                                                width: window.s(20)
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData
                                                font.family: "SF Mono"
                                                font.pixelSize: window.s(7)
                                                font.weight: Font.Bold
                                                color: window.overlay0
                                            }
                                        }
                                    }

                                    Grid {
                                        Layout.alignment: Qt.AlignCenter
                                        columns: 7
                                        flow: Grid.LeftToRight
                                        spacing: window.s(3)

                                        Repeater {
                                            model: monthListModel
                                            delegate: Rectangle {
                                                readonly property real intensity: model.total > 0 ? Math.min(1.0, 0.28 + 0.72 * (model.total / Math.max(window.maxMonthTotal, 1))) : 0
                                                width: window.s(20)
                                                height: window.s(17)
                                                radius: window.s(4)
                                                visible: model.total !== -1
                                                color: model.total <= 0
                                                    ? Qt.alpha(window.crust, 0.55)
                                                    : Qt.rgba(window.mauve.r, window.mauve.g, window.mauve.b, intensity)
                                                border.width: 1
                                                border.color: model.isTarget ? window.text : window.hairline
                                                Behavior on color { ColorAnimation { duration: 250 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: model.dateStr ? parseInt(model.dateStr.slice(8, 10), 10).toString() : ""
                                                    font.family: "SF Mono"
                                                    font.pixelSize: window.s(8)
                                                    font.weight: model.isTarget ? Font.Bold : Font.Medium
                                                    color: parent.intensity > 0.55 ? window.crust : (model.isTarget ? window.text : window.overlay1)
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    enabled: model.total !== -1
                                                    onClicked: window.changeToDate(model.dateStr)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 2.3 BOTTOM CARD (TOP APPS LIST OR 24H APP CHART)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: window.s(11)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

                            // VIEW A: Top Apps List
                            ColumnLayout {
                                visible: window.selectedAppClass === ""
                                anchors.fill: parent
                                anchors.margins: window.s(10)
                                spacing: window.s(6)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: window.s(4)
                                    Layout.rightMargin: window.s(4)

                                    Text {
                                        text: "TOP APPLICATIONS"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.8)
                                        color: window.subtext0
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: appListModel.count.toString()
                                        font.family: "SF Mono"
                                        font.pixelSize: window.s(9)
                                        color: window.overlay1
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.centerIn: parent
                                        visible: appListModel.count === 0
                                        text: "No recorded activity for this day"
                                        font.family: "SF Pro Text"
                                        font.pixelSize: window.s(12)
                                        color: window.overlay1
                                    }

                                    ListView {
                                        id: appList
                                        anchors.fill: parent
                                        model: appListModel
                                        clip: true
                                        spacing: window.s(2)
                                        boundsBehavior: Flickable.StopAtBounds

                                        ScrollBar.vertical: ScrollBar {
                                            id: appScrollBar
                                            policy: appList.contentHeight > appList.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                            width: window.s(6)
                                            background: Item {}
                                            contentItem: Rectangle {
                                                implicitWidth: window.s(4)
                                                radius: window.s(2)
                                                color: appScrollBar.pressed || appScrollBar.hovered ? window.mauve : window.overlay1
                                                opacity: appScrollBar.pressed ? 0.95 : (appScrollBar.hovered ? 0.75 : 0.40)
                                            }
                                        }

                                        readonly property real rowWidth: appList.width - (appScrollBar.visible ? window.s(10) : 0)

                                        delegate: AppUsageRow {
                                            width: appList.rowWidth
                                            appName: model.name
                                            appIcon: model.icon
                                            seconds: model.seconds
                                            percent: model.percent
                                            onClicked: {
                                                window.selectedAppClass = model.appClass;
                                                window.selectedAppName = model.name;
                                                window.selectedAppIcon = model.icon;
                                                window.appDate = new Date(window.globalDate);
                                                window.requestDataUpdate();
                                            }
                                        }
                                    }
                                }
                            }

                            // VIEW B: 24-Hour App Activity Chart (48 x 30m)
                            ColumnLayout {
                                visible: window.selectedAppClass !== ""
                                anchors.fill: parent
                                anchors.margins: window.s(14)
                                spacing: window.s(10)

                                Text {
                                    text: "HOURLY ACTIVITY (30-MIN INTERVALS)"
                                    font.family: "SF Pro Text"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: window.s(9)
                                    font.letterSpacing: window.s(0.8)
                                    color: window.subtext0
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: window.s(3)

                                    Repeater {
                                        model: 48
                                        delegate: Item {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                width: parent.width
                                                height: Math.max(window.s(3), parent.height * ((window.hourlyData[index] || 0) / Math.max(window.maxHourlyTotal, 1)))
                                                radius: window.s(2)
                                                color: (window.hourlyData[index] || 0) > 0 ? window.blue : Qt.alpha(window.crust, 0.55)
                                                Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "00:00" }
                                    Item { Layout.fillWidth: true }
                                    Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "06:00" }
                                    Item { Layout.fillWidth: true }
                                    Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "12:00" }
                                    Item { Layout.fillWidth: true }
                                    Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "18:00" }
                                    Item { Layout.fillWidth: true }
                                    Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "23:00" }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // WEEK OVERVIEW VIEW
                    // ---------------------------------------------------------
                    ColumnLayout {
                        visible: window.isWeekView
                        anchors.fill: parent
                        spacing: window.s(12)

                        // Week 7x24 Heatmap Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: window.s(210)
                            Layout.maximumHeight: window.s(210)
                            radius: window.s(10)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(12)
                                spacing: window.s(12)

                                // 7x24 Heatmap Grid + X-Axis
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: window.s(6)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: window.s(4)

                                        Repeater {
                                            model: 7
                                            delegate: RowLayout {
                                                property int dayIndex: index
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                spacing: window.s(8)

                                                Text {
                                                    text: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][dayIndex]
                                                    font.family: "SF Mono"
                                                    font.weight: Font.DemiBold
                                                    font.pixelSize: window.s(10)
                                                    color: window.subtext0
                                                    Layout.preferredWidth: window.s(30)
                                                    verticalAlignment: Text.AlignVCenter
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    spacing: window.s(2)

                                                    Repeater {
                                                        model: 24
                                                        delegate: Rectangle {
                                                            Layout.fillWidth: true
                                                            Layout.fillHeight: true
                                                            radius: window.s(3)

                                                            property real val: (window.weekHeatmapData[dayIndex] && window.weekHeatmapData[dayIndex][index]) ? window.weekHeatmapData[dayIndex][index] : 0
                                                            property real intensity: Math.min(1.0, 0.22 + 0.78 * (val / Math.max(window.maxWeekHour, 1)))
                                                            color: val === 0 ? Qt.alpha(window.crust, 0.55) : Qt.rgba(window.mauve.r, window.mauve.g, window.mauve.b, intensity)
                                                            Behavior on color { ColorAnimation { duration: 250 } }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Item { Layout.preferredWidth: window.s(38) }
                                        Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "00:00" }
                                        Item { Layout.fillWidth: true }
                                        Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "06:00" }
                                        Item { Layout.fillWidth: true }
                                        Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "12:00" }
                                        Item { Layout.fillWidth: true }
                                        Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "18:00" }
                                        Item { Layout.fillWidth: true }
                                        Text { font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.overlay1; text: "23:00" }
                                    }
                                }

                                // Right Stats Column
                                ColumnLayout {
                                    Layout.preferredWidth: window.s(118)
                                    Layout.fillHeight: true
                                    spacing: window.s(8)

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: window.s(9)
                                        color: Qt.alpha(window.crust, 0.40)
                                        border.width: 1
                                        border.color: window.hairline

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: window.s(4)
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: "DAILY AVG"
                                                font.family: "SF Pro Text"
                                                font.weight: Font.DemiBold
                                                font.pixelSize: window.s(9)
                                                font.letterSpacing: window.s(0.8)
                                                color: window.subtext0
                                            }
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: window.formatTimeList(window.averageSeconds)
                                                font.family: "SF Pro Display"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(20)
                                                color: window.text
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: window.s(9)
                                        color: Qt.alpha(window.crust, 0.40)
                                        border.width: 1
                                        border.color: window.hairline

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: window.s(4)
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: "PEAK HOURS"
                                                font.family: "SF Pro Text"
                                                font.weight: Font.DemiBold
                                                font.pixelSize: window.s(9)
                                                font.letterSpacing: window.s(0.8)
                                                color: window.subtext0
                                            }
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: window.peakUsageHours
                                                font.family: "SF Mono"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(12)
                                                color: window.mauve
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Week Top Apps Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: window.s(11)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(10)
                                spacing: window.s(6)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: window.s(4)
                                    Layout.rightMargin: window.s(4)
                                    Text {
                                        text: "WEEKLY TOP APPLICATIONS"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.8)
                                        color: window.subtext0
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: weekAppListModel.count.toString()
                                        font.family: "SF Mono"
                                        font.pixelSize: window.s(9)
                                        color: window.overlay1
                                    }
                                }

                                ListView {
                                    id: weekAppList
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: weekAppListModel
                                    clip: true
                                    spacing: window.s(2)
                                    boundsBehavior: Flickable.StopAtBounds

                                    ScrollBar.vertical: ScrollBar {
                                        id: weekScrollBar
                                        policy: weekAppList.contentHeight > weekAppList.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                        width: window.s(6)
                                        background: Item {}
                                        contentItem: Rectangle {
                                            implicitWidth: window.s(4)
                                            radius: window.s(2)
                                            color: weekScrollBar.pressed || weekScrollBar.hovered ? window.mauve : window.overlay1
                                            opacity: weekScrollBar.pressed ? 0.95 : (weekScrollBar.hovered ? 0.75 : 0.40)
                                        }
                                    }

                                    readonly property real rowWidth: weekAppList.width - (weekScrollBar.visible ? window.s(10) : 0)

                                    delegate: AppUsageRow {
                                        width: weekAppList.rowWidth
                                        appName: model.name
                                        appIcon: model.icon
                                        seconds: model.seconds
                                        percent: model.percent
                                        onClicked: {
                                            window.selectedAppClass = model.appClass;
                                            window.selectedAppName = model.name;
                                            window.selectedAppIcon = model.icon;
                                            window.appDate = new Date(window.globalDate);
                                            window.isWeekView = false;
                                            window.requestDataUpdate();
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
}
