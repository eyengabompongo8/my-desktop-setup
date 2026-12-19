import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import QtQuick.Window
import "../"

Item {
    id: window

    property bool standaloneWindow: false
    property bool isDetached: false
    property real pulseGlow: 0
    property var dragContainer: null
    signal requestClose()
    signal requestRedock()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragEnded()

    Caching { id: paths }

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
        currentHeight: Screen.height
    }

    readonly property real sf: scaler.baseScale

    function s(val) {
        return Math.round(val * window.sf);
    }

    // -------------------------------------------------------------------------
    // DYNAMIC MASTER WINDOW SCALING
    // -------------------------------------------------------------------------
    property real targetMasterHeight: window.scheduleModuleExists ? window.s(620) : window.s(440)
    property real targetMasterWidth: window.s(940)

    onTargetMasterHeightChanged: {
        if (typeof masterWindow !== "undefined") {
            masterWindow.animH = window.targetMasterHeight;
            masterWindow.targetH = window.targetMasterHeight;
        }
    }

    onTargetMasterWidthChanged: {
        if (typeof masterWindow !== "undefined") {
            masterWindow.animW = window.targetMasterWidth;
            masterWindow.targetW = window.targetMasterWidth;
            let newX = Math.floor((Screen.width / 2) - (window.targetMasterWidth / 2));
            masterWindow.targetX = newX;
            masterWindow.animX = newX;
        }
    }

    // -------------------------------------------------------------------------
    // KEYBOARD SHORTCUTS
    // -------------------------------------------------------------------------
    Shortcut {
        sequence: "Left"
        onActivated: {
            if (calHover.hovered) {
                window.setMonthOffset(window.targetMonthOffset - 1);
            } else {
                window.setWeatherView(window.targetWeatherView - 1);
            }
        }
    }

    Shortcut {
        sequence: "Right"
        onActivated: {
            if (calHover.hovered) {
                window.setMonthOffset(window.targetMonthOffset + 1);
            } else {
                window.setWeatherView(window.targetWeatherView + 1);
            }
        }
    }

    // -------------------------------------------------------------------------
    // COLORS (Dynamic Matugen Palette)
    // -------------------------------------------------------------------------
    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext1: _theme.subtext1
    readonly property color subtext0: _theme.subtext0
    readonly property color overlay2: _theme.overlay2
    readonly property color overlay1: _theme.overlay1
    readonly property color overlay0: _theme.overlay0
    readonly property color surface2: _theme.surface2
    readonly property color surface1: _theme.surface1
    readonly property color surface0: _theme.surface0

    readonly property color mauve: _theme.mauve
    readonly property color pink: _theme.pink
    readonly property color blue: _theme.blue
    readonly property color sapphire: _theme.sapphire
    readonly property color peach: _theme.peach
    readonly property color yellow: _theme.yellow
    readonly property color teal: _theme.teal
    readonly property color green: _theme.green
    readonly property color red: _theme.red

    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/calendar"

    // -------------------------------------------------------------------------
    // TIME OF DAY ACCENT COLORS
    // -------------------------------------------------------------------------
    readonly property color timeColor: {
        let h = window.currentTime.getHours();
        if (h >= 5 && h < 12) return window.peach;
        if (h >= 12 && h < 17) return window.sapphire;
        if (h >= 17 && h < 21) return window.mauve;
        return window.blue;
    }

    readonly property color timeAccent: {
        let h = window.currentTime.getHours();
        if (h >= 5 && h < 12) return window.yellow;
        if (h >= 12 && h < 17) return window.teal;
        if (h >= 17 && h < 21) return window.pink;
        return window.mauve;
    }

    readonly property color textAccent: Qt.tint(window.timeAccent, Qt.alpha(window.text, 0.35))

    // -------------------------------------------------------------------------
    // CRISP ENTRANCE
    // -------------------------------------------------------------------------
    property bool startupComplete: false
    property real introProgress: 0
    NumberAnimation {
        running: true
        target: window
        property: "introProgress"
        from: 0
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
        onFinished: window.startupComplete = true
    }

    // -------------------------------------------------------------------------
    // LIVE CLOCK STATE
    // -------------------------------------------------------------------------
    property var currentTime: new Date()
    property real currentEpoch: currentTime.getTime() / 1000

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            window.currentTime = new Date();
            if (window.currentTime.getHours() === 0 && window.currentTime.getMinutes() === 0 && window.currentTime.getSeconds() === 0) {
                updateCalendarGrid();
            }
        }
    }

    // -------------------------------------------------------------------------
    // WEATHER DATA & TRANSITIONS
    // -------------------------------------------------------------------------
    property var weatherData: null
    property int weatherView: 0
    property int targetWeatherView: 0
    property real weatherContentOpacity: 1.0
    property real weatherContentOffset: 0.0
    property int weatherAnimDirection: 1

    readonly property color activeWeatherHex: {
        if (!window.weatherData) return window.blue;
        if (window.weatherView === 0 && window.weatherData.current_hex) return window.weatherData.current_hex;
        if (window.weatherData.forecast && window.weatherData.forecast[window.weatherView]) return window.weatherData.forecast[window.weatherView].hex;
        return window.blue;
    }

    readonly property var currentForecast: {
        if (!window.weatherData || !window.weatherData.forecast) return null;
        return window.weatherData.forecast[window.weatherView] || null;
    }

    readonly property real targetTemp: {
        if (!window.weatherData) return 0;
        if (window.targetWeatherView === 0 && window.weatherData.current_temp !== undefined) {
            return Number(window.weatherData.current_temp);
        }
        if (window.weatherData.forecast && window.weatherData.forecast[window.targetWeatherView]) {
            return Number(window.weatherData.forecast[window.targetWeatherView].max);
        }
        return 0;
    }

    property real displayedTemp: targetTemp
    Behavior on displayedTemp {
        NumberAnimation {
            duration: 450
            easing.type: Easing.OutCubic
        }
    }

    SequentialAnimation {
        id: weatherTransitionAnim
        ParallelAnimation {
            NumberAnimation { target: window; property: "weatherContentOpacity"; to: 0.0; duration: 130; easing.type: Easing.InCubic }
            NumberAnimation { target: window; property: "weatherContentOffset"; to: window.s(-14) * weatherAnimDirection; duration: 130; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                window.weatherView = window.targetWeatherView;
                window.weatherContentOffset = window.s(14) * weatherAnimDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: window; property: "weatherContentOpacity"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { target: window; property: "weatherContentOffset"; to: 0.0; duration: 200; easing.type: Easing.OutCubic }
        }
    }

    function setWeatherView(idx) {
        if (idx < 0 || idx > 4 || !window.weatherData) return;
        if (idx === window.targetWeatherView) return;
        if (weatherTransitionAnim.running) {
            weatherTransitionAnim.stop();
            window.weatherView = window.targetWeatherView;
        }
        window.weatherAnimDirection = idx > window.weatherView ? 1 : -1;
        window.targetWeatherView = idx;
        weatherTransitionAnim.start();
    }

    readonly property int activeHourIndex: {
        if (window.weatherView !== 0 || !window.weatherData || !window.weatherData.forecast || !window.weatherData.forecast[0] || !window.weatherData.forecast[0].hourly) return -1;
        let ch = window.currentTime.getHours();
        let hrArr = window.weatherData.forecast[0].hourly.slice(0, 8);
        let bestIdx = -1;
        let minDiff = 999;
        for (let i = 0; i < hrArr.length; i++) {
            let timeStr = hrArr[i].time || "00:00";
            let h = parseInt(timeStr.split(":")[0]);
            let diff = Math.abs(h - ch);
            if (diff < minDiff) {
                minDiff = diff;
                bestIdx = i;
            }
        }
        return bestIdx !== -1 ? bestIdx : 0;
    }

    Process {
        id: weatherPoller
        command: ["bash", window.scriptsDir + "/weather.sh", "--json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try { window.weatherData = JSON.parse(txt); } catch (e) {}
                }
            }
        }
    }

    Timer {
        interval: 150000
        running: true
        repeat: true
        onTriggered: weatherPoller.running = true
    }

    // -------------------------------------------------------------------------
    // SCHEDULE DATA & CONDITIONAL RENDERING
    // -------------------------------------------------------------------------
    property bool scheduleModuleExists: false
    property var scheduleData: ({ "header": "Loading Schedule...", "link": "", "lessons": [] })

    Process {
        id: schedulePathChecker
        command: ["bash", "-c", "[ -f '" + window.scriptsDir + "/schedule/schedule_manager.sh' ] && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() === "1") {
                    window.scheduleModuleExists = true;
                    schedulePoller.running = true;
                } else {
                    window.scheduleModuleExists = false;
                }
            }
        }
    }

    Process {
        id: schedulePoller
        command: ["bash", window.scriptsDir + "/schedule/schedule_manager.sh"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try { window.scheduleData = JSON.parse(txt); } catch (e) {}
                }
            }
        }
    }

    Timer {
        interval: 600000
        running: window.scheduleModuleExists
        repeat: true
        onTriggered: schedulePoller.running = true
    }

    // -------------------------------------------------------------------------
    // CALENDAR GRID LOGIC
    // -------------------------------------------------------------------------
    property int monthOffset: 0
    property int targetMonthOffset: 0
    property string targetMonthName: ""
    property string selectedDateKey: ""
    property var selectedDateObj: new Date()
    ListModel { id: calendarModel }

    function formatDateKey(y, m, d) {
        let mm = (m + 1).toString().padStart(2, "0");
        let dd = d.toString().padStart(2, "0");
        return y + "-" + mm + "-" + dd;
    }

    function dayDiffFromToday(y, m, d) {
        let now = new Date();
        let todayMidnight = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        let targetMidnight = new Date(y, m, d);
        return Math.round((targetMidnight.getTime() - todayMidnight.getTime()) / 86400000);
    }

    readonly property string selectedDateSummary: {
        if (!window.selectedDateObj) return "";
        let d = window.selectedDateObj;
        let diff = window.dayDiffFromToday(d.getFullYear(), d.getMonth(), d.getDate());
        let dateStr = Qt.formatDateTime(d, "ddd, MMM d");
        if (diff === 0) return "Today · " + dateStr;
        if (diff === 1) return dateStr + " · Tomorrow";
        if (diff === -1) return dateStr + " · Yesterday";
        if (diff > 1) return dateStr + " · In " + diff + " days";
        return dateStr + " · " + Math.abs(diff) + " days ago";
    }

    readonly property bool isSelectedToday: {
        if (!window.selectedDateObj) return true;
        let d = window.selectedDateObj;
        return window.dayDiffFromToday(d.getFullYear(), d.getMonth(), d.getDate()) === 0;
    }

    function selectCalendarDay(y, m, d, monthDelta) {
        window.selectedDateObj = new Date(y, m, d);
        window.selectedDateKey = formatDateKey(y, m, d);

        if (monthDelta !== 0) {
            window.setMonthOffset(window.targetMonthOffset + monthDelta);
        }

        let diff = dayDiffFromToday(y, m, d);
        if (diff >= 0 && diff <= 4) {
            window.setWeatherView(diff);
        }
    }

    function resetToToday() {
        let now = new Date();
        window.selectedDateObj = now;
        window.selectedDateKey = formatDateKey(now.getFullYear(), now.getMonth(), now.getDate());
        if (window.targetMonthOffset !== 0) {
            window.setMonthOffset(0);
        }
        window.setWeatherView(0);
    }

    property real calendarContentOpacity: 1.0
    property real calendarContentOffset: 0.0
    property int calendarAnimDirection: 1

    SequentialAnimation {
        id: calendarTransitionAnim
        ParallelAnimation {
            NumberAnimation { target: window; property: "calendarContentOpacity"; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { target: window; property: "calendarContentOffset"; to: window.s(-12) * calendarAnimDirection; duration: 120; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                window.monthOffset = window.targetMonthOffset;
                window.calendarContentOffset = window.s(12) * calendarAnimDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: window; property: "calendarContentOpacity"; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: window; property: "calendarContentOffset"; to: 0.0; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    function setMonthOffset(newOffset) {
        if (newOffset === window.targetMonthOffset) return;
        if (calendarTransitionAnim.running) {
            calendarTransitionAnim.stop();
            window.monthOffset = window.targetMonthOffset;
        }
        window.calendarAnimDirection = newOffset > window.targetMonthOffset ? 1 : -1;
        window.targetMonthOffset = newOffset;
        calendarTransitionAnim.start();
    }

    function updateCalendarGrid() {
        let d = new Date(window.currentTime.getTime());
        d.setDate(1);
        d.setMonth(d.getMonth() + window.monthOffset);

        let targetMonth = d.getMonth();
        let targetYear = d.getFullYear();

        let actualToday = new Date();
        let isRealCurrentMonth = (actualToday.getMonth() === targetMonth && actualToday.getFullYear() === targetYear);
        let todayDate = actualToday.getDate();

        window.targetMonthName = Qt.formatDateTime(d, "MMMM yyyy");

        let firstDay = new Date(targetYear, targetMonth, 1).getDay();
        firstDay = (firstDay === 0) ? 6 : firstDay - 1;

        let daysInMonth = new Date(targetYear, targetMonth + 1, 0).getDate();
        let daysInPrevMonth = new Date(targetYear, targetMonth, 0).getDate();

        calendarModel.clear();

        let prevDate = new Date(targetYear, targetMonth - 1, 1);
        let prevYear = prevDate.getFullYear();
        let prevMonth = prevDate.getMonth();

        let nextDate = new Date(targetYear, targetMonth + 1, 1);
        let nextYear = nextDate.getFullYear();
        let nextMonth = nextDate.getMonth();

        for (let i = firstDay - 1; i >= 0; i--) {
            let dayVal = daysInPrevMonth - i;
            calendarModel.append({
                dayNum: dayVal.toString(),
                dateKey: formatDateKey(prevYear, prevMonth, dayVal),
                year: prevYear, month: prevMonth, day: dayVal, monthDelta: -1,
                isCurrentMonth: false, isToday: false
            });
        }
        for (let i = 1; i <= daysInMonth; i++) {
            calendarModel.append({
                dayNum: i.toString(),
                dateKey: formatDateKey(targetYear, targetMonth, i),
                year: targetYear, month: targetMonth, day: i, monthDelta: 0,
                isCurrentMonth: true, isToday: (isRealCurrentMonth && i === todayDate)
            });
        }
        let remaining = 42 - calendarModel.count;
        for (let i = 1; i <= remaining; i++) {
            calendarModel.append({
                dayNum: i.toString(),
                dateKey: formatDateKey(nextYear, nextMonth, i),
                year: nextYear, month: nextMonth, day: i, monthDelta: 1,
                isCurrentMonth: false, isToday: false
            });
        }
    }

    onMonthOffsetChanged: updateCalendarGrid()

    Component.onCompleted: {
        let now = new Date();
        window.selectedDateObj = now;
        window.selectedDateKey = formatDateKey(now.getFullYear(), now.getMonth(), now.getDate());
        updateCalendarGrid();
    }

    // -------------------------------------------------------------------------
    // REUSABLE WEATHER METRIC TILE
    // -------------------------------------------------------------------------
    component WeatherMetricTile: Rectangle {
        id: wTile
        property string label: ""
        property string icon: ""
        property string valueText: "--"
        property real ratio: 0.0
        property color accent: window.blue

        property real animRatio: ratio
        Behavior on animRatio { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: window.s(72)
        Layout.maximumHeight: window.s(72)
        radius: window.s(11)
        color: wTileMa.containsMouse ? window.cardBgHover : window.cardBg
        border.width: 1
        border.color: wTileMa.containsMouse ? Qt.alpha(wTile.accent, 0.45) : window.hairline
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: window.s(12)
            anchors.rightMargin: window.s(12)
            anchors.topMargin: window.s(9)
            anchors.bottomMargin: window.s(9)
            spacing: window.s(5)

            RowLayout {
                Layout.fillWidth: true
                spacing: window.s(4)

                Text {
                    text: wTile.label
                    font.family: "SF Pro Text"
                    font.weight: Font.DemiBold
                    font.pixelSize: window.s(9)
                    font.letterSpacing: window.s(0.8)
                    color: window.subtext0
                    Layout.fillWidth: true
                }

                Text {
                    text: wTile.icon
                    font.family: "SF Pro "
                    font.pixelSize: window.s(12)
                    color: wTile.accent
                }
            }

            Text {
                text: wTile.valueText
                font.family: "SF Pro Display"
                font.weight: Font.Bold
                font.pixelSize: window.s(18)
                color: window.text
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            // Recessed Meter Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(5)
                radius: window.s(2.5)
                color: Qt.alpha(window.crust, 0.55)
                border.width: 1
                border.color: Qt.alpha(window.text, 0.08)

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    width: wTile.animRatio > 0.01 ? Math.max(height, parent.width * Math.min(1.0, wTile.animRatio)) : 0
                    radius: parent.radius

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: wTile.accent }
                        GradientStop { position: 1.0; color: Qt.lighter(wTile.accent, 1.2) }
                    }
                }
            }
        }

        MouseArea {
            id: wTileMa
            anchors.fill: parent
            hoverEnabled: true
        }
    }

    // -------------------------------------------------------------------------
    // MAIN UI LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: window.introProgress
        transform: Translate { y: window.s(8) * (1.0 - window.introProgress) }

        Rectangle {
            anchors.fill: parent
            radius: window.s(18)
            color: Qt.alpha(window.base, 0.90)
            border.color: window.pulseGlow > 0.01
                ? Qt.rgba(
                    window.timeColor.r,
                    window.timeColor.g,
                    window.timeColor.b,
                    0.25 + 0.75 * window.pulseGlow
                  )
                : (window.isDetached ? Qt.alpha(window.timeColor, 0.28) : window.hairline)
            border.width: window.pulseGlow > 0.01 ? 2 : 1
            clip: true

            // Pulse highlight sheen overlay
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Qt.alpha(window.timeColor, 0.14 * window.pulseGlow)
                visible: window.pulseGlow > 0.005
                z: 50
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: window.s(16)
                anchors.rightMargin: window.s(16)
                anchors.bottomMargin: window.s(16)
                anchors.topMargin: window.s(6)
                spacing: window.s(6)

                // =============================================================
                // 0. DRAGGABLE HEADER BAR (Tear-off Detach Handle)
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: window.s(20)
                    visible: window.standaloneWindow
                    radius: window.s(6)
                    color: calDragArea.pressed
                        ? Qt.alpha(window.timeColor, 0.16)
                        : (calDragArea.containsMouse ? Qt.alpha(window.text, 0.05) : "transparent")
                    border.color: calDragArea.pressed
                        ? Qt.alpha(window.timeColor, 0.34)
                        : (calDragArea.containsMouse ? Qt.alpha(window.text, 0.08) : "transparent")
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    MouseArea {
                        id: calDragArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real lastStageX: 0
                        property real lastStageY: 0

                        onPressed: function(mouse) {
                            if (window.dragContainer) {
                                var pt = calDragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
                                lastStageX = pt.x
                                lastStageY = pt.y
                            }
                            window.dragStarted()
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed || !window.dragContainer) return
                            var pt = calDragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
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

                    // Left title badge + detached indicator
                    RowLayout {
                        anchors.left: parent.left
                        anchors.leftMargin: window.s(4)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: window.s(5)

                        Text {
                            text: "󰃭"
                            color: window.timeColor
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(11)
                        }

                        Text {
                            text: "Calendar"
                            color: window.subtext0
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(10)
                            font.weight: Font.DemiBold
                        }
                    }

                    // Center tactile 6-dot drag grip
                    Grid {
                        anchors.centerIn: parent
                        columns: 3
                        rowSpacing: window.s(2)
                        columnSpacing: window.s(4)

                        Repeater {
                            model: 6
                            delegate: Rectangle {
                                width: window.s(2.5)
                                height: window.s(2.5)
                                radius: width / 2
                                color: calDragArea.pressed
                                    ? window.timeColor
                                    : (calDragArea.containsMouse ? Qt.alpha(window.text, 0.65) : Qt.alpha(window.text, 0.25))

                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    // Right controls: Re-dock (when detached) + Close
                    RowLayout {
                        anchors.right: parent.right
                        anchors.rightMargin: window.s(3)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: window.s(4)

                        Rectangle {
                            visible: window.isDetached
                            Layout.preferredWidth: redockRow.implicitWidth + window.s(8)
                            Layout.preferredHeight: window.s(16)
                            radius: window.s(4)
                            color: redockMouse.containsMouse ? Qt.alpha(window.timeColor, 0.22) : Qt.alpha(window.surface0, 0.45)
                            border.color: redockMouse.containsMouse ? Qt.alpha(window.timeColor, 0.40) : Qt.alpha(window.text, 0.08)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            RowLayout {
                                id: redockRow
                                anchors.centerIn: parent
                                spacing: window.s(3)

                                Text {
                                    text: "󰁝"
                                    color: redockMouse.containsMouse ? window.timeColor : window.subtext0
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(9)
                                }

                                Text {
                                    text: "Dock"
                                    color: redockMouse.containsMouse ? window.timeColor : window.subtext0
                                    font.family: "SF Compact Display"
                                    font.pixelSize: window.s(9)
                                    font.weight: Font.DemiBold
                                }
                            }

                            MouseArea {
                                id: redockMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.requestRedock()
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: window.s(16)
                            Layout.preferredHeight: window.s(16)
                            radius: window.s(4)
                            color: calCloseMouse.containsMouse ? Qt.alpha(window.text, 0.12) : Qt.alpha(window.surface0, 0.45)
                            border.color: calCloseMouse.containsMouse ? Qt.alpha(window.text, 0.16) : Qt.alpha(window.text, 0.08)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: calCloseMouse.containsMouse ? window.text : window.subtext0
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(9)
                            }

                            MouseArea {
                                id: calCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.requestClose()
                            }
                        }
                    }
                }

                // =============================================================
                // TOP WORKSPACE: CALENDAR (LEFT) + CLOCK & WEATHER (RIGHT)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: window.s(12)

                    // ---------------------------------------------------------
                    // LEFT COLUMN: PRECISION CALENDAR CARD
                    // ---------------------------------------------------------
                    Rectangle {
                        id: calendarRect
                        Layout.preferredWidth: window.s(316)
                        Layout.fillHeight: true
                        radius: window.s(13)
                        color: window.cardBg
                        border.width: 1
                        border.color: window.hairline

                        HoverHandler { id: calHover }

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
                            opacity: 0.75
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.15; color: window.timeAccent; Behavior on color { ColorAnimation { duration: 400 } } }
                                GradientStop { position: 0.85; color: Qt.alpha(window.timeColor, 0.45); Behavior on color { ColorAnimation { duration: 400 } } }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: window.s(14)
                            spacing: window.s(10)

                            // Month Header Row
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: window.s(30)
                                spacing: window.s(4)

                                // Return to Today Button
                                Rectangle {
                                    Layout.preferredWidth: window.s(28)
                                    Layout.preferredHeight: window.s(28)
                                    radius: window.s(7)
                                    color: homeMa.containsMouse ? window.cardBgHover : Qt.alpha(window.timeAccent, 0.15)
                                    border.width: 1
                                    border.color: Qt.alpha(window.timeAccent, 0.4)
                                    visible: window.targetMonthOffset !== 0 || !window.isSelectedToday

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰃭"
                                        font.family: "SF Pro "
                                        font.pixelSize: window.s(13)
                                        color: window.timeAccent
                                    }

                                    MouseArea {
                                        id: homeMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.resetToToday()
                                    }
                                }

                                // Prev Month
                                Rectangle {
                                    Layout.preferredWidth: window.s(28)
                                    Layout.preferredHeight: window.s(28)
                                    radius: window.s(7)
                                    color: prevMa.containsMouse ? window.cardBgHover : "transparent"
                                    border.width: prevMa.containsMouse ? 1 : 0
                                    border.color: window.hairline

                                    Text {
                                        anchors.centerIn: parent
                                        text: ""
                                        font.family: "SF Pro "
                                        font.pixelSize: window.s(13)
                                        color: prevMa.containsMouse ? window.text : window.subtext0
                                    }

                                    MouseArea {
                                        id: prevMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.setMonthOffset(window.targetMonthOffset - 1)
                                    }
                                }

                                // Month Title
                                Text {
                                    Layout.fillWidth: true
                                    text: window.targetMonthName
                                    font.family: "SF Pro Display"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(14)
                                    color: window.text
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    opacity: window.calendarContentOpacity
                                    transform: Translate { x: window.calendarContentOffset }
                                }

                                // Next Month
                                Rectangle {
                                    Layout.preferredWidth: window.s(28)
                                    Layout.preferredHeight: window.s(28)
                                    radius: window.s(7)
                                    color: nextMa.containsMouse ? window.cardBgHover : "transparent"
                                    border.width: nextMa.containsMouse ? 1 : 0
                                    border.color: window.hairline

                                    Text {
                                        anchors.centerIn: parent
                                        text: ""
                                        font.family: "SF Pro "
                                        font.pixelSize: window.s(13)
                                        color: nextMa.containsMouse ? window.text : window.subtext0
                                    }

                                    MouseArea {
                                        id: nextMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.setMonthOffset(window.targetMonthOffset + 1)
                                    }
                                }

                                // Diary Shortcut Button
                                Rectangle {
                                    Layout.preferredWidth: window.s(28)
                                    Layout.preferredHeight: window.s(28)
                                    radius: window.s(7)
                                    color: diaryMa.containsMouse ? Qt.alpha(window.mauve, 0.2) : Qt.alpha(window.text, 0.06)
                                    border.width: 1
                                    border.color: diaryMa.containsMouse ? Qt.alpha(window.mauve, 0.5) : window.hairline
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.family: "SF Pro Display"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(16)
                                        color: diaryMa.containsMouse ? window.mauve : window.text
                                    }

                                    MouseArea {
                                        id: diaryMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Quickshell.execDetached(["bash", window.scriptsDir + "/diary_manager.sh"])
                                    }
                                }
                            }

                            // Weekday Labels
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: window.s(4)

                                Repeater {
                                    model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.6)
                                        color: window.overlay1
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                }
                            }

                            // Hairline separator
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: window.hairline
                            }

                            // 7x6 Day Grid
                            GridLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                columns: 7
                                rowSpacing: window.s(4)
                                columnSpacing: window.s(4)
                                opacity: window.calendarContentOpacity
                                transform: Translate { x: window.calendarContentOffset }

                                Repeater {
                                    model: calendarModel

                                    Rectangle {
                                        id: dayCell
                                        readonly property bool isSelected: window.selectedDateKey === model.dateKey

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: window.s(8)
                                        color: {
                                            if (model.isToday) return window.timeAccent;
                                            if (dayCell.isSelected) return Qt.alpha(window.timeAccent, 0.22);
                                            if (dayMa.containsMouse) return window.cardBgHover;
                                            return "transparent";
                                        }
                                        border.width: (model.isToday || dayCell.isSelected || dayMa.containsMouse) ? 1 : 0
                                        border.color: {
                                            if (model.isToday) return Qt.lighter(window.timeAccent, 1.15);
                                            if (dayCell.isSelected) return Qt.alpha(window.timeAccent, 0.75);
                                            return window.hairlineStrong;
                                        }
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                        Behavior on border.color { ColorAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: model.dayNum
                                            font.family: "SF Mono"
                                            font.weight: (model.isToday || dayCell.isSelected) ? Font.Bold : Font.Medium
                                            font.pixelSize: window.s(12)
                                            color: {
                                                if (model.isToday) return window.crust;
                                                if (dayCell.isSelected) return window.text;
                                                return model.isCurrentMonth ? window.text : Qt.alpha(window.overlay0, 0.45);
                                            }
                                        }

                                        MouseArea {
                                            id: dayMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: window.selectCalendarDay(model.year, model.month, model.day, model.monthDelta)
                                        }
                                    }
                                }
                            }

                            // Selected Date Footer Strip
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: window.s(26)
                                radius: window.s(7)
                                color: Qt.alpha(window.crust, 0.35)
                                border.width: 1
                                border.color: window.hairline

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: window.s(10)
                                    anchors.rightMargin: window.s(10)
                                    spacing: window.s(6)

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: window.selectedDateSummary
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Medium
                                        font.pixelSize: window.s(10)
                                        color: window.subtext0
                                    }

                                    Text {
                                        visible: !window.isSelectedToday
                                        text: "Today"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(10)
                                        color: resetLinkMa.containsMouse ? window.text : window.timeAccent

                                        MouseArea {
                                            id: resetLinkMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: window.resetToToday()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // RIGHT COLUMN: CLOCK + WEATHER HERO, METRICS & HOURLY
                    // ---------------------------------------------------------
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: window.s(10)

                        // 1. COMBINED CLOCK & WEATHER HERO CARD
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: window.s(134)
                            Layout.maximumHeight: window.s(134)
                            radius: window.s(13)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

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
                                opacity: 0.8
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.15; color: window.activeWeatherHex; Behavior on color { ColorAnimation { duration: 400 } } }
                                    GradientStop { position: 0.85; color: Qt.alpha(window.timeColor, 0.45); Behavior on color { ColorAnimation { duration: 400 } } }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(16)
                                spacing: window.s(16)

                                // Left Half: Digital Clock
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: window.s(4)

                                    RowLayout {
                                        spacing: window.s(3)

                                        Text {
                                            text: Qt.formatTime(window.currentTime, "HH:mm")
                                            font.family: "SF Pro Display"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(46)
                                            color: window.text
                                            lineHeight: 0.95
                                        }

                                        Text {
                                            text: Qt.formatTime(window.currentTime, ":ss")
                                            font.family: "SF Mono"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(18)
                                            color: window.timeAccent
                                            Layout.alignment: Qt.AlignBottom
                                            Layout.bottomMargin: window.s(6)
                                        }
                                    }

                                    Text {
                                        text: Qt.formatDateTime(window.currentTime, "dddd, MMMM dd")
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(12)
                                        color: window.subtext0
                                    }
                                }

                                // Vertical Hairline Divider
                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    Layout.topMargin: window.s(4)
                                    Layout.bottomMargin: window.s(4)
                                    color: window.hairlineStrong
                                }

                                // Right Half: Active Weather Day & Temperature
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: window.s(6)

                                    // Day Switcher Row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: window.s(6)

                                        Rectangle {
                                            Layout.preferredWidth: window.s(24)
                                            Layout.preferredHeight: window.s(24)
                                            radius: window.s(6)
                                            color: wPrevMa.containsMouse ? window.cardBgHover : Qt.alpha(window.text, 0.05)
                                            opacity: window.targetWeatherView > 0 ? 1.0 : 0.35

                                            Text {
                                                anchors.centerIn: parent
                                                text: ""
                                                font.family: "SF Pro "
                                                font.pixelSize: window.s(11)
                                                color: wPrevMa.containsMouse ? window.text : window.subtext0
                                            }

                                            MouseArea {
                                                id: wPrevMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: window.targetWeatherView > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: window.setWeatherView(window.targetWeatherView - 1)
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: window.currentForecast ? window.currentForecast.day_full.toUpperCase() : "LOADING..."
                                            font.family: "SF Pro Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(10)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: window.s(24)
                                            Layout.preferredHeight: window.s(24)
                                            radius: window.s(6)
                                            color: wNextMa.containsMouse ? window.cardBgHover : Qt.alpha(window.text, 0.05)
                                            opacity: window.targetWeatherView < 4 ? 1.0 : 0.35

                                            Text {
                                                anchors.centerIn: parent
                                                text: ""
                                                font.family: "SF Pro "
                                                font.pixelSize: window.s(11)
                                                color: wNextMa.containsMouse ? window.text : window.subtext0
                                            }

                                            MouseArea {
                                                id: wNextMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: window.targetWeatherView < 4 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: window.setWeatherView(window.targetWeatherView + 1)
                                            }
                                        }
                                    }

                                    // Temperature + Icon + Description
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: window.s(12)
                                        opacity: window.weatherContentOpacity
                                        transform: Translate { x: window.weatherContentOffset }

                                        Text {
                                            text: {
                                                if (!window.weatherData) return "";
                                                if (window.weatherView === 0 && window.weatherData.current_icon) return window.weatherData.current_icon;
                                                if (window.currentForecast && window.currentForecast.icon) return window.currentForecast.icon;
                                                return "";
                                            }
                                            font.family: "SF Pro "
                                            font.pixelSize: window.s(36)
                                            color: window.activeWeatherHex
                                            Behavior on color { ColorAnimation { duration: 300 } }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: window.s(1)

                                            Text {
                                                text: window.weatherData ? (Math.round(window.displayedTemp) + "°") : "--°"
                                                font.family: "SF Pro Display"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(34)
                                                color: window.text
                                                lineHeight: 0.95
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: window.currentForecast ? (window.currentForecast.desc || "") : ""
                                                font.family: "SF Pro Text"
                                                font.weight: Font.Medium
                                                font.pixelSize: window.s(11)
                                                color: window.subtext0
                                            }
                                        }
                                    }

                                    // 5-Day Indicator Dots (clickable)
                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: window.s(5)

                                        Repeater {
                                            model: 5
                                            Rectangle {
                                                required property int index
                                                Layout.preferredWidth: index === window.targetWeatherView ? window.s(16) : window.s(5)
                                                Layout.preferredHeight: window.s(4)
                                                radius: window.s(2)
                                                color: index === window.targetWeatherView ? window.activeWeatherHex : Qt.alpha(window.text, 0.16)
                                                Behavior on Layout.preferredWidth { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                Behavior on color { ColorAnimation { duration: 180 } }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    anchors.margins: window.s(-4)
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: window.setWeatherView(index)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 2. FOUR WEATHER METRICS ROW
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: window.s(72)
                            Layout.maximumHeight: window.s(72)
                            spacing: window.s(8)

                            readonly property var fc: window.weatherData && window.weatherData.forecast && window.weatherData.forecast[window.targetWeatherView]
                                ? window.weatherData.forecast[window.targetWeatherView] : null

                            WeatherMetricTile {
                                label: "WIND"
                                icon: ""
                                valueText: parent.fc ? (parent.fc.wind + " m/s") : "--"
                                ratio: parent.fc ? Math.min(1.0, parent.fc.wind / 25.0) : 0
                                accent: window.sapphire
                            }

                            WeatherMetricTile {
                                label: "HUMIDITY"
                                icon: ""
                                valueText: parent.fc ? (parent.fc.humidity + "%") : "--"
                                ratio: parent.fc ? (parent.fc.humidity / 100.0) : 0
                                accent: window.blue
                            }

                            WeatherMetricTile {
                                label: "RAIN"
                                icon: ""
                                valueText: parent.fc ? (parent.fc.pop + "%") : "--"
                                ratio: parent.fc ? (parent.fc.pop / 100.0) : 0
                                accent: window.teal
                            }

                            WeatherMetricTile {
                                label: "FEELS LIKE"
                                icon: ""
                                valueText: parent.fc ? (parent.fc.feels_like + "°") : "--"
                                ratio: parent.fc ? Math.max(0.0, Math.min(1.0, (parent.fc.feels_like + 15) / 55.0)) : 0
                                accent: window.peach
                            }
                        }

                        // 3. HOURLY FORECAST STRIP
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: window.s(13)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(12)
                                spacing: window.s(8)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    spacing: window.s(6)

                                    Text {
                                        text: "HOURLY FORECAST"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(9)
                                        font.letterSpacing: window.s(0.9)
                                        color: window.subtext0
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: window.currentForecast && window.currentForecast.min !== undefined && window.currentForecast.max !== undefined
                                        text: window.currentForecast ? ("L " + window.currentForecast.min + "°  ·  H " + window.currentForecast.max + "°") : ""
                                        font.family: "SF Mono"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(10)
                                        color: window.overlay1
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: window.s(6)
                                    opacity: window.weatherContentOpacity
                                    transform: Translate { x: window.weatherContentOffset }

                                    Repeater {
                                        model: window.currentForecast && window.currentForecast.hourly ? window.currentForecast.hourly.slice(0, 8) : []

                                        delegate: Rectangle {
                                            required property var modelData
                                            required property int index
                                            readonly property bool isHighlighted: window.weatherView === 0 && index === window.activeHourIndex

                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: window.s(9)
                                            color: isHighlighted
                                                ? Qt.alpha(window.timeAccent, 0.18)
                                                : (hrMa.containsMouse ? window.cardBgHover : Qt.alpha(window.crust, 0.32))
                                            border.width: 1
                                            border.color: isHighlighted
                                                ? Qt.alpha(window.timeAccent, 0.55)
                                                : (hrMa.containsMouse ? window.hairlineStrong : window.hairline)
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Behavior on border.color { ColorAnimation { duration: 140 } }

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: window.s(5)

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: modelData.time || ""
                                                    font.family: "SF Mono"
                                                    font.weight: isHighlighted ? Font.Bold : Font.Medium
                                                    font.pixelSize: window.s(10)
                                                    color: isHighlighted ? window.timeAccent : window.subtext0
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: modelData.icon || (window.currentForecast ? window.currentForecast.icon : "")
                                                    font.family: "SF Pro "
                                                    font.pixelSize: window.s(18)
                                                    color: isHighlighted ? window.text : (modelData.hex || window.text)
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: modelData.temp + "°"
                                                    font.family: "SF Pro Display"
                                                    font.weight: Font.Bold
                                                    font.pixelSize: window.s(13)
                                                    color: window.text
                                                }
                                            }

                                            MouseArea {
                                                id: hrMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // BOTTOM SECTION: SCHEDULE TIMELINE (CONDITIONAL)
                // =============================================================
                Rectangle {
                    id: bottomSection
                    visible: window.scheduleModuleExists
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: window.s(164)
                    Layout.maximumHeight: window.s(164)
                    radius: window.s(13)
                    color: window.cardBg
                    border.width: 1
                    border.color: window.hairline

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: window.s(14)
                        spacing: window.s(10)

                        // Schedule Header
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            spacing: window.s(10)

                            Rectangle {
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(28)
                                radius: window.s(7)
                                color: Qt.alpha(window.mauve, 0.16)

                                Text {
                                    anchors.centerIn: parent
                                    text: ""
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(13)
                                    color: window.mauve
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: window.scheduleData ? window.scheduleData.header : "Loading Schedule..."
                                font.family: "SF Pro Text"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(13)
                                color: window.text
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.preferredHeight: window.s(28)
                                Layout.preferredWidth: openWebRow.implicitWidth + window.s(18)
                                radius: window.s(7)
                                color: schLinkMa.containsMouse ? window.mauve : Qt.alpha(window.mauve, 0.16)
                                border.width: 1
                                border.color: Qt.alpha(window.mauve, 0.45)
                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    id: openWebRow
                                    anchors.centerIn: parent
                                    spacing: window.s(6)
                                    Text {
                                        text: "Open Web"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(11)
                                        color: schLinkMa.containsMouse ? window.crust : window.mauve
                                    }
                                    Text {
                                        text: ""
                                        font.family: "SF Pro "
                                        font.pixelSize: window.s(11)
                                        color: schLinkMa.containsMouse ? window.crust : window.mauve
                                    }
                                }

                                MouseArea {
                                    id: schLinkMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (window.scheduleData && window.scheduleData.link) Quickshell.execDetached(["xdg-open", window.scheduleData.link])
                                }
                            }
                        }

                        // Timeline Body
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                text: "No scheduled events."
                                font.family: "SF Pro Text"
                                font.pixelSize: window.s(12)
                                color: window.subtext0
                                visible: window.scheduleData && window.scheduleData.lessons.length === 0
                                anchors.centerIn: parent
                            }

                            ScrollView {
                                id: schedScroll
                                anchors.fill: parent
                                clip: true
                                ScrollBar.vertical.policy: ScrollBar.AlwaysOff
                                ScrollBar.horizontal.policy: ScrollBar.AsNeeded
                                visible: window.scheduleData && window.scheduleData.lessons.length > 0
                                contentWidth: scheduleRow.width
                                contentHeight: parent.height

                                Row {
                                    id: scheduleRow
                                    height: parent.height
                                    spacing: 0

                                    property real ppm: schedScroll.width / 430.0

                                    Repeater {
                                        model: window.scheduleData ? window.scheduleData.lessons : []

                                        delegate: Item {
                                            required property var modelData
                                            property bool isClass: modelData.type === "class"
                                            property real durationMinutes: ((modelData.end || 0) - (modelData.start || 0)) / 60.0
                                            width: Math.max(1, Math.round(durationMinutes * scheduleRow.ppm))
                                            height: parent.height

                                            // Class Block
                                            Rectangle {
                                                id: classNode
                                                anchors.fill: parent
                                                anchors.topMargin: window.s(4)
                                                anchors.bottomMargin: window.s(4)
                                                anchors.rightMargin: window.s(4)
                                                visible: parent.isClass
                                                radius: window.s(9)

                                                property bool isActive: parent.isClass && window.currentEpoch >= (modelData.start || 0) && window.currentEpoch <= (modelData.end || 0)
                                                property bool isPast: parent.isClass && window.currentEpoch > (modelData.end || 0)

                                                color: isActive
                                                    ? Qt.alpha(window.mauve, 0.16)
                                                    : (classMa.containsMouse ? window.cardBgHover : Qt.alpha(window.crust, 0.35))
                                                border.width: 1
                                                border.color: isActive ? Qt.alpha(window.mauve, 0.55) : window.hairline

                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    anchors.topMargin: window.s(8)
                                                    anchors.bottomMargin: window.s(8)
                                                    width: window.s(3)
                                                    radius: window.s(1.5)
                                                    color: classNode.isActive ? window.mauve : (classNode.isPast ? window.overlay0 : window.sapphire)
                                                }

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: window.s(11)
                                                    anchors.rightMargin: window.s(8)
                                                    anchors.topMargin: window.s(6)
                                                    anchors.bottomMargin: window.s(6)
                                                    spacing: window.s(3)

                                                    Text {
                                                        text: modelData.subject || ""
                                                        font.family: "SF Pro Display"
                                                        font.weight: Font.Bold
                                                        font.pixelSize: window.s(12)
                                                        color: classNode.isActive ? window.mauve : (classNode.isPast ? window.overlay0 : window.text)
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }

                                                    RowLayout {
                                                        visible: !modelData.is_compact
                                                        spacing: window.s(5)
                                                        Text { text: "󰅐"; font.family: "SF Pro "; font.pixelSize: window.s(10); color: classNode.isActive ? window.mauve : window.overlay1 }
                                                        Text { text: modelData.time || ""; font.family: "SF Mono"; font.pixelSize: window.s(10); color: window.subtext0; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    }

                                                    RowLayout {
                                                        visible: !modelData.is_compact && (modelData.room || "") !== ""
                                                        spacing: window.s(5)
                                                        Text { text: ""; font.family: "SF Pro "; font.pixelSize: window.s(10); color: classNode.isPast ? window.overlay0 : window.peach }
                                                        Text { text: modelData.room || ""; font.family: "SF Pro Text"; font.weight: Font.Medium; font.pixelSize: window.s(10); color: window.subtext0; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    }
                                                }

                                                MouseArea {
                                                    id: classMa
                                                    anchors.fill: parent
                                                    hoverEnabled: parent.visible
                                                }
                                            }

                                            // Break Gap Indicator
                                            Item {
                                                anchors.fill: parent
                                                visible: !parent.isClass

                                                Rectangle {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    height: gapMa.containsMouse ? window.s(3) : window.s(1)
                                                    color: gapMa.containsMouse ? window.mauve : window.hairlineStrong
                                                    Behavior on height { NumberAnimation { duration: 140 } }
                                                }

                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: breakText.implicitWidth + window.s(12)
                                                    height: window.s(20)
                                                    radius: window.s(5)
                                                    color: window.mantle
                                                    border.color: window.hairlineStrong
                                                    border.width: 1
                                                    opacity: gapMa.containsMouse ? 1.0 : 0.0
                                                    Behavior on opacity { NumberAnimation { duration: 140 } }

                                                    Text {
                                                        id: breakText
                                                        anchors.centerIn: parent
                                                        text: modelData.desc || ""
                                                        font.family: "SF Pro Text"
                                                        font.weight: Font.Bold
                                                        font.pixelSize: window.s(10)
                                                        color: window.mauve
                                                    }
                                                }

                                                MouseArea {
                                                    id: gapMa
                                                    anchors.fill: parent
                                                    hoverEnabled: parent.visible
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
    }
}
