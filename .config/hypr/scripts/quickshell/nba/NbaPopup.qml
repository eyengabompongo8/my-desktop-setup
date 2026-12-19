pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Window
import Quickshell
import "../"

Item {
    id: root

    property bool standaloneWindow: false
    property bool isDetached: false
    property real pulseGlow: 0
    property var dragContainer: null
    signal requestClose()
    signal requestRedock()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragEnded()

    // --- Responsive Scaling ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
        currentHeight: Screen.height
    }

    function s(val) {
        return Math.round(val * scaler.baseScale);
    }

    // --- Palette (Matugen) ---
    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2
    readonly property color overlay0: _theme.overlay0
    readonly property color overlay1: _theme.overlay1
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color subtext1: _theme.subtext1
    readonly property color blue: _theme.blue
    readonly property color green: _theme.green
    readonly property color red: _theme.red
    readonly property color peach: _theme.peach
    readonly property color mauve: _theme.mauve

    readonly property color cardBg: Qt.alpha(root.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(root.surface1, 0.72)
    readonly property color hairline: Qt.alpha(root.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(root.text, 0.16)

    // Reusable thin pill scrollbar matching Quickshell glass aesthetic
    component ThinScrollBar: ScrollBar {
        id: thinSb
        policy: ScrollBar.AsNeeded
        implicitWidth: root.s(5)
        padding: 0
        background: Item {}
        contentItem: Rectangle {
            implicitWidth: root.s(4)
            radius: width / 2
            color: thinSb.pressed
                ? Qt.alpha(root.blue, 0.85)
                : (thinSb.hovered ? Qt.alpha(root.overlay1, 0.75) : Qt.alpha(root.overlay0, 0.42))
            opacity: thinSb.size < 1.0 ? 1.0 : 0.0
            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
    }

    // --- Tab, Calendar & Boxscore State ---
    property string activeMode: "games"
    onActiveModeChanged: NbaService.currentPopupTab = activeMode
    property bool calendarOpen: false
    property int calYear: (new Date()).getFullYear()
    property int calMonth: (new Date()).getMonth() // 0-indexed
    property int boxTeamIndex: 0

    readonly property bool isViewingCustomDate: NbaService.selectedDate !== ""
    readonly property bool inBoxscore: NbaService.boxscoreEventId !== ""

    function pad2(n) {
        return n < 10 ? ("0" + n) : ("" + n);
    }

    function dateToKey(d) {
        return "" + d.getFullYear() + pad2(d.getMonth() + 1) + pad2(d.getDate());
    }

    function keyToDate(key) {
        if (!key || key.length !== 8) return new Date();
        let y = parseInt(key.substring(0, 4), 10);
        let m = parseInt(key.substring(4, 6), 10) - 1;
        let d = parseInt(key.substring(6, 8), 10);
        return new Date(y, m, d);
    }

    function todayKey() {
        return dateToKey(new Date());
    }

    function formatDateLabel(key) {
        let d = key ? keyToDate(key) : new Date();
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        let label = days[d.getDay()] + ", " + months[d.getMonth()] + " " + d.getDate();
        if (!key || key === todayKey()) return "Today · " + label;
        return label + ", " + d.getFullYear();
    }

    function formatMonthTitle(y, m) {
        let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return months[m] + " " + y;
    }

    function selectDateObj(y, m, day) {
        let d = new Date(y, m, day);
        let key = dateToKey(d);
        root.calYear = d.getFullYear();
        root.calMonth = d.getMonth();
        root.calendarOpen = false;
        NbaService.clearBoxscore();
        if (key === todayKey()) {
            NbaService.resetToToday();
        } else {
            NbaService.fetchDate(key, false);
        }
    }

    function stepDate(deltaDays) {
        let cur = root.isViewingCustomDate ? keyToDate(NbaService.selectedDate) : new Date();
        cur.setDate(cur.getDate() + deltaDays);
        selectDateObj(cur.getFullYear(), cur.getMonth(), cur.getDate());
    }

    function stepCalMonth(delta) {
        let d = new Date(root.calYear, root.calMonth + delta, 1);
        root.calYear = d.getFullYear();
        root.calMonth = d.getMonth();
    }

    // 7-day horizontal strip centered around the selected date (-3 .. +3)
    readonly property var weekStripDays: {
        let days = [];
        let center = root.isViewingCustomDate ? root.keyToDate(NbaService.selectedDate) : new Date();
        let tKey = root.todayKey();
        let selKey = root.isViewingCustomDate ? NbaService.selectedDate : tKey;
        let dows = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        let mons = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        for (let offset = -3; offset <= 3; offset++) {
            let d = new Date(center.getFullYear(), center.getMonth(), center.getDate() + offset);
            let k = root.dateToKey(d);
            days.push({
                "year": d.getFullYear(),
                "month": d.getMonth(),
                "day": d.getDate(),
                "dow": dows[d.getDay()],
                "mon": mons[d.getMonth()],
                "key": k,
                "isToday": k === tKey,
                "isSelected": k === selKey
            });
        }
        return days;
    }

    // 42-cell calendar grid (Monday-first)
    readonly property var calendarCells: {
        let cells = [];
        let first = new Date(root.calYear, root.calMonth, 1);
        let startDow = (first.getDay() + 6) % 7; // 0 = Mon .. 6 = Sun
        let startDate = new Date(root.calYear, root.calMonth, 1 - startDow);
        let tKey = root.todayKey();
        let selKey = root.isViewingCustomDate ? NbaService.selectedDate : tKey;
        for (let i = 0; i < 42; i++) {
            let d = new Date(startDate.getFullYear(), startDate.getMonth(), startDate.getDate() + i);
            let k = root.dateToKey(d);
            cells.push({
                "year": d.getFullYear(),
                "month": d.getMonth(),
                "day": d.getDate(),
                "key": k,
                "inMonth": d.getMonth() === root.calMonth,
                "isToday": k === tKey,
                "isSelected": k === selKey
            });
        }
        return cells;
    }

    function openUrl(url) {
        if (!url || url === "") return;
        Quickshell.execDetached(["xdg-open", url]);
    }

    function openBoxscore(eventId) {
        if (!eventId || eventId === "") return;
        root.activeMode = "games";
        root.calendarOpen = false;
        root.boxTeamIndex = 0;
        NbaService.fetchBoxscore(eventId, false);
    }

    function formattedUpdatedAt() {
        let raw = NbaService.updatedAt || "";
        let idx = raw.indexOf("T");
        if (idx !== -1 && raw.length >= idx + 6) {
            return raw.substring(idx + 1, idx + 6);
        }
        return "";
    }

    readonly property var activeGamesSource: root.isViewingCustomDate ? NbaService.dateGames : NbaService.games

    // Sorted games: live -> upcoming -> final
    readonly property var sortedGames: {
        let src = root.activeGamesSource;
        if (!src || src.length === 0) return [];
        let live = [];
        let upcoming = [];
        let fin = [];
        for (let i = 0; i < src.length; i++) {
            let g = src[i];
            if (g.status === "live") live.push(g);
            else if (g.status === "upcoming") upcoming.push(g);
            else fin.push(g);
        }
        return live.concat(upcoming).concat(fin);
    }

    readonly property int liveCount: {
        let c = 0;
        let src = NbaService.games;
        if (!src) return 0;
        for (let i = 0; i < src.length; i++) {
            if (src[i].status === "live") c++;
        }
        return c;
    }

    // Flat ranked list of top performers across active games
    readonly property var leaderEntries: {
        let list = [];
        let src = root.activeGamesSource;
        if (!src) return list;
        for (let i = 0; i < src.length; i++) {
            let g = src[i];
            if (!g.leaders || g.leaders.length === 0) continue;
            let matchup = g.away.abbr + " " + g.away.score + " – " + g.home.score + " " + g.home.abbr;
            for (let j = 0; j < g.leaders.length; j++) {
                let p = g.leaders[j];
                let teamLogo = (p.team === g.away.abbr) ? g.away.logo : g.home.logo;
                list.push({
                    "gameId": g.id || "",
                    "name": p.name || "",
                    "team": p.team || "",
                    "teamLogo": teamLogo || "",
                    "headshot": p.headshot || "",
                    "stats": p.stats || "",
                    "pts": p.pts || 0,
                    "reb": p.reb || 0,
                    "ast": p.ast || 0,
                    "matchup": matchup,
                    "status": g.status || "final",
                    "statusText": g.status_text || "",
                    "espnUrl": g.espn_url || ""
                });
            }
        }
        list.sort(function(a, b) {
            if (b.pts !== a.pts) return b.pts - a.pts;
            return (b.reb + b.ast) - (a.reb + a.ast);
        });
        return list;
    }

    readonly property var activeBoxTeam: {
        let data = NbaService.boxscoreData;
        if (!data || !data.teams || data.teams.length === 0) return null;
        let idx = Math.min(root.boxTeamIndex, data.teams.length - 1);
        return data.teams[idx];
    }

    function applyRequestedTab() {
        if (NbaService.requestedTab !== "") {
            NbaService.clearBoxscore();
            root.calendarOpen = false;
            root.activeMode = NbaService.requestedTab;
            NbaService.requestedTab = "";
        }
    }

    Connections {
        target: NbaService
        function onRequestedTabChanged() {
            if (root.visible) {
                root.applyRequestedTab();
            }
        }
    }

    Component.onCompleted: {
        NbaService.currentPopupTab = root.activeMode;
        root.applyRequestedTab();
        if ((!NbaService.games || NbaService.games.length === 0) && !NbaService.loading) {
            NbaService.refreshNow();
        }
    }

    onVisibleChanged: {
        if (visible) {
            root.applyRequestedTab();
            if ((!NbaService.games || NbaService.games.length === 0) && !NbaService.loading) {
                NbaService.refreshNow();
            }
        }
    }

    // Keyboard shortcuts
    Shortcut { sequence: "1"; onActivated: { NbaService.clearBoxscore(); root.activeMode = "games"; } }
    Shortcut { sequence: "2"; onActivated: { NbaService.clearBoxscore(); root.activeMode = "leaders"; } }
    Shortcut { sequence: "3"; onActivated: { NbaService.clearBoxscore(); root.activeMode = "news"; } }
    Shortcut { sequence: "Backspace"; enabled: root.inBoxscore; onActivated: NbaService.clearBoxscore() }
    Shortcut {
        sequence: "R"
        onActivated: {
            if (root.inBoxscore) NbaService.fetchBoxscore(NbaService.boxscoreEventId, true);
            else if (root.isViewingCustomDate) NbaService.fetchDate(NbaService.selectedDate, true);
            else NbaService.refreshNow();
        }
    }

    // =========================================================================
    // MAIN PANEL BACKGROUND (matches MusicPopup / CalendarPopup)
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        radius: root.s(18)
        color: Qt.alpha(root.base, 0.90)
        border.color: root.pulseGlow > 0.01
            ? Qt.rgba(
                root.peach.r,
                root.peach.g,
                root.peach.b,
                0.25 + 0.75 * root.pulseGlow
              )
            : (root.isDetached ? Qt.alpha(root.peach, 0.28) : root.hairline)
        border.width: root.pulseGlow > 0.01 ? 2 : 1
        clip: true

        // Pulse highlight sheen overlay
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.alpha(root.peach, 0.14 * root.pulseGlow)
            visible: root.pulseGlow > 0.005
            z: 50
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(12)
            anchors.rightMargin: root.s(12)
            anchors.bottomMargin: root.s(12)
            anchors.topMargin: root.s(6)
            spacing: root.s(6)

            // =================================================================
            // 0. DRAGGABLE HEADER BAR (Tear-off Detach Handle)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(20)
                visible: root.standaloneWindow
                radius: root.s(6)
                color: nbaDragArea.pressed
                    ? Qt.alpha(root.peach, 0.16)
                    : (nbaDragArea.containsMouse ? Qt.alpha(root.text, 0.05) : "transparent")
                border.color: nbaDragArea.pressed
                    ? Qt.alpha(root.peach, 0.34)
                    : (nbaDragArea.containsMouse ? Qt.alpha(root.text, 0.08) : "transparent")
                border.width: 1

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                MouseArea {
                    id: nbaDragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                    property real lastStageX: 0
                    property real lastStageY: 0

                    onPressed: function(mouse) {
                        if (root.dragContainer) {
                            let pt = nbaDragArea.mapToItem(root.dragContainer, mouse.x, mouse.y)
                            lastStageX = pt.x
                            lastStageY = pt.y
                        }
                        root.dragStarted()
                    }

                    onPositionChanged: function(mouse) {
                        if (!pressed || !root.dragContainer) return
                        let pt = nbaDragArea.mapToItem(root.dragContainer, mouse.x, mouse.y)
                        let dx = pt.x - lastStageX
                        let dy = pt.y - lastStageY
                        lastStageX = pt.x
                        lastStageY = pt.y
                        if (dx !== 0 || dy !== 0) {
                            root.dragMoved(dx, dy)
                        }
                    }

                    onReleased: root.dragEnded()
                    onCanceled: root.dragEnded()
                }

                // Left title badge + detached indicator
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: root.s(4)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.s(5)

                    Text {
                        text: "󰠆"
                        color: root.peach
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: root.s(11)
                    }

                    Text {
                        text: "NBA"
                        color: root.subtext0
                        font.family: "SF Compact Display"
                        font.pixelSize: root.s(10)
                        font.weight: Font.DemiBold
                    }
                }

                // Center tactile 6-dot drag grip
                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    rowSpacing: root.s(2)
                    columnSpacing: root.s(4)

                    Repeater {
                        model: 6
                        delegate: Rectangle {
                            width: root.s(2.5)
                            height: root.s(2.5)
                            radius: width / 2
                            color: nbaDragArea.pressed
                                ? root.peach
                                : (nbaDragArea.containsMouse ? Qt.alpha(root.text, 0.65) : Qt.alpha(root.text, 0.25))

                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }
                    }
                }

                // Right controls: Re-dock (when detached) + Close
                RowLayout {
                    anchors.right: parent.right
                    anchors.rightMargin: root.s(3)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.s(4)

                    Rectangle {
                        visible: root.isDetached
                        Layout.preferredWidth: nbaRedockRow.implicitWidth + root.s(8)
                        Layout.preferredHeight: root.s(16)
                        radius: root.s(4)
                        color: nbaRedockMouse.containsMouse ? Qt.alpha(root.peach, 0.22) : Qt.alpha(root.surface0, 0.45)
                        border.color: nbaRedockMouse.containsMouse ? Qt.alpha(root.peach, 0.40) : Qt.alpha(root.text, 0.08)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        RowLayout {
                            id: nbaRedockRow
                            anchors.centerIn: parent
                            spacing: root.s(3)

                            Text {
                                text: "󰁝"
                                color: nbaRedockMouse.containsMouse ? root.peach : root.subtext0
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: root.s(9)
                            }

                            Text {
                                text: "Dock"
                                color: nbaRedockMouse.containsMouse ? root.peach : root.subtext0
                                font.family: "SF Compact Display"
                                font.pixelSize: root.s(9)
                                font.weight: Font.DemiBold
                            }
                        }

                        MouseArea {
                            id: nbaRedockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.requestRedock()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: root.s(16)
                        Layout.preferredHeight: root.s(16)
                        radius: root.s(4)
                        color: nbaCloseMouse.containsMouse ? Qt.alpha(root.text, 0.12) : Qt.alpha(root.surface0, 0.45)
                        border.color: nbaCloseMouse.containsMouse ? Qt.alpha(root.text, 0.16) : Qt.alpha(root.text, 0.08)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: nbaCloseMouse.containsMouse ? root.text : root.subtext0
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: root.s(9)
                        }

                        MouseArea {
                            id: nbaCloseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.requestClose()
                        }
                    }
                }
            }

            // =================================================================
            // HEADER BAR
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(10)

                // NBA Logo + Title + Live / Updated Status
                Row {
                    spacing: root.s(8)
                    Layout.alignment: Qt.AlignVCenter

                    Image {
                        visible: NbaService.leagueLogo !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.s(18)
                        height: root.s(26)
                        source: NbaService.leagueLogo
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        asynchronous: true
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.s(1)

                        Row {
                            spacing: root.s(6)

                            Text {
                                text: "NBA"
                                font.family: "SF Compact Text"
                                font.weight: Font.Bold
                                font.pixelSize: root.s(15)
                                color: root.text
                            }

                            Rectangle {
                                visible: root.liveCount > 0
                                anchors.verticalCenter: parent.verticalCenter
                                height: root.s(18)
                                width: livePillRow.implicitWidth + root.s(10)
                                radius: root.s(5)
                                color: Qt.alpha(root.red, 0.20)
                                border.width: 1
                                border.color: Qt.alpha(root.red, 0.45)

                                Row {
                                    id: livePillRow
                                    anchors.centerIn: parent
                                    spacing: root.s(4)

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: root.s(6)
                                        height: root.s(6)
                                        radius: width / 2
                                        color: root.red

                                        SequentialAnimation on opacity {
                                            running: root.visible && root.liveCount > 0
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine }
                                            NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                                        }
                                    }

                                    Text {
                                        text: root.liveCount + " LIVE"
                                        font.family: "SF Compact Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: root.s(10)
                                        color: root.red
                                    }
                                }
                            }
                        }

                        Text {
                            text: {
                                if (NbaService.loading || NbaService.dateLoading || NbaService.boxscoreLoading) return "Updating feed...";
                                let t = root.formattedUpdatedAt();
                                if (NbaService.stale) return t ? ("Offline · cached " + t) : "Offline";
                                return t ? ("Updated " + t) : "ESPN Live Feed";
                            }
                            font.family: "SF Compact Text"
                            font.weight: Font.Medium
                            font.pixelSize: root.s(10)
                            color: NbaService.stale ? root.peach : root.subtext0
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Segmented Tab Switcher
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    height: root.s(32)
                    width: tabRow.implicitWidth + root.s(6)
                    radius: root.s(9)
                    color: Qt.alpha(root.crust, 0.55)
                    border.width: 1
                    border.color: root.hairline

                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: root.s(3)

                        Repeater {
                            model: [
                                { "id": "games", "label": "Games", "count": root.sortedGames.length },
                                { "id": "leaders", "label": "Leaders", "count": root.leaderEntries.length },
                                { "id": "news", "label": "News", "count": NbaService.news ? NbaService.news.length : 0 }
                            ]

                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool isActive: root.activeMode === modelData.id

                                height: root.s(26)
                                width: tabLabelRow.implicitWidth + root.s(18)
                                radius: root.s(7)
                                color: isActive ? Qt.alpha(root.surface1, 0.92) : (tabMa.containsMouse ? Qt.alpha(root.surface0, 0.55) : "transparent")
                                border.width: isActive ? 1 : 0
                                border.color: isActive ? root.hairlineStrong : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Row {
                                    id: tabLabelRow
                                    anchors.centerIn: parent
                                    spacing: root.s(5)

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tabBtn.modelData.label
                                        font.family: "SF Compact Text"
                                        font.weight: tabBtn.isActive ? Font.DemiBold : Font.Medium
                                        font.pixelSize: root.s(12)
                                        color: tabBtn.isActive ? root.text : root.subtext0
                                    }

                                    Text {
                                        visible: tabBtn.modelData.count > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tabBtn.modelData.count
                                        font.family: "SF Compact Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: root.s(10)
                                        color: tabBtn.isActive ? root.blue : root.overlay1
                                    }
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (tabBtn.modelData.id !== "games") NbaService.clearBoxscore();
                                        root.activeMode = tabBtn.modelData.id;
                                    }
                                }
                            }
                        }
                    }
                }

                // Refresh Button
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    width: root.s(32)
                    height: root.s(32)
                    radius: root.s(9)
                    color: refreshMa.containsMouse ? root.cardBgHover : root.cardBg
                    border.width: 1
                    border.color: refreshMa.containsMouse ? root.hairlineStrong : root.hairline
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: root.s(15)
                        color: (NbaService.loading || NbaService.dateLoading || NbaService.boxscoreLoading)
                            ? root.blue
                            : (refreshMa.containsMouse ? root.text : root.subtext1)

                        RotationAnimator on rotation {
                            from: 0
                            to: 360
                            duration: 800
                            loops: Animation.Infinite
                            running: NbaService.loading || NbaService.dateLoading || NbaService.boxscoreLoading
                        }
                    }

                    MouseArea {
                        id: refreshMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.inBoxscore) NbaService.fetchBoxscore(NbaService.boxscoreEventId, true);
                            else if (root.isViewingCustomDate) NbaService.fetchDate(NbaService.selectedDate, true);
                            else NbaService.refreshNow();
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.hairline
            }

            // =================================================================
            // 7-DAY HORIZONTAL DATE STRIP + FLOATING CALENDAR TRIGGER
            // =================================================================
            RowLayout {
                visible: (root.activeMode === "games" || root.activeMode === "leaders") && !root.inBoxscore
                Layout.fillWidth: true
                spacing: root.s(6)

                // Prev Week / Day
                Rectangle {
                    Layout.preferredWidth: root.s(24)
                    Layout.preferredHeight: root.s(32)
                    radius: root.s(7)
                    color: prevDayMa.containsMouse ? root.cardBgHover : root.cardBg
                    border.width: 1
                    border.color: prevDayMa.containsMouse ? root.hairlineStrong : root.hairline

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        font.family: "SF Compact Text"
                        font.weight: Font.Bold
                        font.pixelSize: root.s(14)
                        color: root.text
                    }

                    MouseArea {
                        id: prevDayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.stepDate(-1)
                    }
                }

                // 7-Day Interactive Strip
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(4)

                    Repeater {
                        model: root.weekStripDays

                        delegate: Rectangle {
                            id: stripDay
                            required property var modelData
                            readonly property bool sel: modelData.isSelected
                            readonly property bool tod: modelData.isToday

                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(32)
                            radius: root.s(8)
                            color: sel
                                ? root.blue
                                : (stripMa.containsMouse ? root.cardBgHover : root.cardBg)
                            border.width: 1
                            border.color: sel
                                ? Qt.lighter(root.blue, 1.15)
                                : (tod ? Qt.alpha(root.peach, 0.55) : (stripMa.containsMouse ? root.hairlineStrong : root.hairline))
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: stripDay.tod ? "TODAY" : stripDay.modelData.dow.toUpperCase()
                                    font.family: "SF Compact Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: root.s(8)
                                    font.letterSpacing: 0.4
                                    color: stripDay.sel ? root.crust : (stripDay.tod ? root.peach : root.subtext0)
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: stripDay.modelData.mon + " " + stripDay.modelData.day
                                    font.family: "SF Compact Text"
                                    font.weight: stripDay.sel ? Font.Bold : Font.DemiBold
                                    font.pixelSize: root.s(11)
                                    color: stripDay.sel ? root.crust : root.text
                                }
                            }

                            MouseArea {
                                id: stripMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectDateObj(stripDay.modelData.year, stripDay.modelData.month, stripDay.modelData.day)
                            }
                        }
                    }
                }

                // Next Day
                Rectangle {
                    Layout.preferredWidth: root.s(24)
                    Layout.preferredHeight: root.s(32)
                    radius: root.s(7)
                    color: nextDayMa.containsMouse ? root.cardBgHover : root.cardBg
                    border.width: 1
                    border.color: nextDayMa.containsMouse ? root.hairlineStrong : root.hairline

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        font.family: "SF Compact Text"
                        font.weight: Font.Bold
                        font.pixelSize: root.s(14)
                        color: root.text
                    }

                    MouseArea {
                        id: nextDayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.stepDate(1)
                    }
                }

                // Floating Calendar Popover Trigger Button
                Rectangle {
                    id: calTriggerBtn
                    Layout.preferredWidth: root.s(32)
                    Layout.preferredHeight: root.s(32)
                    radius: root.s(8)
                    color: root.calendarOpen
                        ? Qt.alpha(root.blue, 0.22)
                        : (calTriggerMa.containsMouse ? root.cardBgHover : root.cardBg)
                    border.width: 1
                    border.color: root.calendarOpen
                        ? Qt.alpha(root.blue, 0.55)
                        : (calTriggerMa.containsMouse ? root.hairlineStrong : root.hairline)
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰃭"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: root.s(14)
                        color: root.calendarOpen ? root.blue : root.peach
                    }

                    MouseArea {
                        id: calTriggerMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!root.calendarOpen) {
                                let d = root.isViewingCustomDate ? root.keyToDate(NbaService.selectedDate) : new Date();
                                root.calYear = d.getFullYear();
                                root.calMonth = d.getMonth();
                            }
                            root.calendarOpen = !root.calendarOpen;
                        }
                    }
                }

                // Quick Jump to Today (only when viewing another date)
                Rectangle {
                    visible: root.isViewingCustomDate
                    Layout.preferredHeight: root.s(32)
                    Layout.preferredWidth: todayTxt.implicitWidth + root.s(14)
                    radius: root.s(8)
                    color: todayMa.containsMouse ? Qt.alpha(root.peach, 0.25) : Qt.alpha(root.peach, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(root.peach, 0.42)

                    Text {
                        id: todayTxt
                        anchors.centerIn: parent
                        text: "Today"
                        font.family: "SF Compact Text"
                        font.weight: Font.Bold
                        font.pixelSize: root.s(11)
                        color: root.peach
                    }

                    MouseArea {
                        id: todayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.calendarOpen = false;
                            NbaService.resetToToday();
                        }
                    }
                }
            }

            // =================================================================
            // MAIN CONTENT AREA
            // =================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // -------------------------------------------------------------
                // SUBVIEW: FULL GAME BOXSCORE (inside Games tab)
                // -------------------------------------------------------------
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.activeMode === "games" && root.inBoxscore
                    spacing: root.s(10)

                    // Boxscore Top Bar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.s(8)

                        // Back Button
                        Rectangle {
                            height: root.s(28)
                            width: backTxt.implicitWidth + root.s(16)
                            radius: root.s(7)
                            color: backMa.containsMouse ? root.cardBgHover : root.cardBg
                            border.width: 1
                            border.color: backMa.containsMouse ? root.hairlineStrong : root.hairline

                            Text {
                                id: backTxt
                                anchors.centerIn: parent
                                text: "← Games"
                                font.family: "SF Compact Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: root.s(11)
                                color: root.text
                            }

                            MouseArea {
                                id: backMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NbaService.clearBoxscore()
                            }
                        }

                        // Status Pill
                        Rectangle {
                            visible: NbaService.boxscoreData !== null
                            readonly property bool isLiveBox: NbaService.boxscoreData && NbaService.boxscoreData.status === "live"
                            height: root.s(22)
                            width: boxStatusTxt.implicitWidth + root.s(12)
                            radius: root.s(5)
                            color: Qt.alpha(isLiveBox ? root.red : root.green, 0.18)
                            border.width: 1
                            border.color: Qt.alpha(isLiveBox ? root.red : root.green, 0.40)

                            Text {
                                id: boxStatusTxt
                                anchors.centerIn: parent
                                text: NbaService.boxscoreData ? (NbaService.boxscoreData.status_text || "FINAL") : ""
                                font.family: "SF Compact Text"
                                font.weight: Font.Bold
                                font.pixelSize: root.s(10)
                                color: parent.isLiveBox ? root.red : root.green
                            }
                        }

                        Text {
                            visible: NbaService.boxscoreData && NbaService.boxscoreData.cached && !NbaService.boxscoreLoading
                            text: "● Cached"
                            font.family: "SF Compact Text"
                            font.weight: Font.Medium
                            font.pixelSize: root.s(10)
                            color: root.green
                        }

                        Item { Layout.fillWidth: true }

                        // Open on ESPN
                        Rectangle {
                            visible: NbaService.boxscoreData && NbaService.boxscoreData.espn_url !== ""
                            height: root.s(26)
                            width: espnLinkTxt.implicitWidth + root.s(14)
                            radius: root.s(7)
                            color: espnLinkMa.containsMouse ? root.cardBgHover : root.cardBg
                            border.width: 1
                            border.color: espnLinkMa.containsMouse ? root.hairlineStrong : root.hairline

                            Text {
                                id: espnLinkTxt
                                anchors.centerIn: parent
                                text: "ESPN Boxscore ↗"
                                font.family: "SF Compact Text"
                                font.weight: Font.Medium
                                font.pixelSize: root.s(10)
                                color: espnLinkMa.containsMouse ? root.blue : root.subtext1
                            }

                            MouseArea {
                                id: espnLinkMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openUrl(NbaService.boxscoreData.espn_url)
                            }
                        }
                    }

                    // Team Selector Tabs (Away vs Home)
                    RowLayout {
                        visible: NbaService.boxscoreData && NbaService.boxscoreData.teams && NbaService.boxscoreData.teams.length >= 2
                        Layout.fillWidth: true
                        spacing: root.s(8)

                        Repeater {
                            model: (NbaService.boxscoreData && NbaService.boxscoreData.teams) ? NbaService.boxscoreData.teams : []

                            delegate: Rectangle {
                                id: teamTab
                                required property var modelData
                                required property int index
                                readonly property bool selected: root.boxTeamIndex === index

                                Layout.fillWidth: true
                                height: root.s(42)
                                radius: root.s(10)
                                color: selected ? Qt.alpha(root.surface1, 0.90) : (teamTabMa.containsMouse ? root.cardBgHover : root.cardBg)
                                border.width: 1
                                border.color: selected ? Qt.alpha(root.blue, 0.55) : root.hairline
                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: root.s(12)
                                    anchors.rightMargin: root.s(12)
                                    spacing: root.s(8)

                                    Image {
                                        visible: teamTab.modelData.logo !== ""
                                        Layout.preferredWidth: root.s(24)
                                        Layout.preferredHeight: root.s(24)
                                        source: teamTab.modelData.logo
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                        asynchronous: true
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            text: teamTab.modelData.name || teamTab.modelData.abbr
                                            font.family: "SF Compact Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(13)
                                            color: root.text
                                            elide: Text.ElideRight
                                            width: parent.width
                                        }

                                        Text {
                                            visible: teamTab.modelData.record !== ""
                                            text: teamTab.modelData.abbr + " · " + teamTab.modelData.record
                                            font.family: "SF Compact Text"
                                            font.pixelSize: root.s(10)
                                            color: root.subtext0
                                        }
                                    }

                                    Text {
                                        text: teamTab.modelData.score
                                        font.family: "SF Compact Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: root.s(18)
                                        color: teamTab.selected ? root.text : root.subtext1
                                    }
                                }

                                MouseArea {
                                    id: teamTabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.boxTeamIndex = teamTab.index
                                }
                            }
                        }
                    }

                    // Boxscore Table Header
                    Rectangle {
                        visible: root.activeBoxTeam !== null
                        Layout.fillWidth: true
                        height: root.s(26)
                        radius: root.s(6)
                        color: Qt.alpha(root.crust, 0.55)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(10)
                            anchors.rightMargin: root.s(10)
                            spacing: root.s(4)

                            Text { Layout.fillWidth: true; text: "PLAYER"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(36); horizontalAlignment: Text.AlignRight; text: "MIN"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(36); horizontalAlignment: Text.AlignRight; text: "PTS"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.text }
                            Text { Layout.preferredWidth: root.s(34); horizontalAlignment: Text.AlignRight; text: "REB"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(34); horizontalAlignment: Text.AlignRight; text: "AST"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(30); horizontalAlignment: Text.AlignRight; text: "STL"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(30); horizontalAlignment: Text.AlignRight; text: "BLK"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(48); horizontalAlignment: Text.AlignRight; text: "FG"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(44); horizontalAlignment: Text.AlignRight; text: "3PT"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                            Text { Layout.preferredWidth: root.s(38); horizontalAlignment: Text.AlignRight; text: "+/-"; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(10); color: root.subtext0 }
                        }
                    }

                    // Boxscore Players List
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Flickable {
                            id: boxFlick
                            anchors.fill: parent
                            visible: root.activeBoxTeam !== null && !NbaService.boxscoreLoading
                            contentWidth: width
                            contentHeight: boxCol.implicitHeight + root.s(6)
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ScrollBar.vertical: ThinScrollBar {}

                            ColumnLayout {
                                id: boxCol
                                width: boxFlick.width - root.s(8)
                                spacing: root.s(2)

                                Repeater {
                                    model: (root.activeBoxTeam && root.activeBoxTeam.players) ? root.activeBoxTeam.players : []

                                    delegate: Rectangle {
                                        id: pRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isDnp: Boolean(modelData.dnp)
                                        readonly property bool isStarter: Boolean(modelData.starter)

                                        Layout.fillWidth: true
                                        height: root.s(28)
                                        radius: root.s(6)
                                        color: (index % 2 === 0) ? Qt.alpha(root.surface0, 0.40) : Qt.alpha(root.surface0, 0.20)
                                        opacity: isDnp ? 0.55 : 1.0

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: root.s(10)
                                            anchors.rightMargin: root.s(10)
                                            spacing: root.s(4)

                                            // Player avatar + name + pos
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(7)

                                                Item {
                                                    Layout.preferredWidth: root.s(24)
                                                    Layout.preferredHeight: root.s(24)

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: width / 2
                                                        color: Qt.alpha(root.surface1, 0.85)
                                                    }

                                                    Rectangle {
                                                        id: boxMask
                                                        anchors.fill: parent
                                                        radius: width / 2
                                                        color: "#ffffff"
                                                        visible: false
                                                        layer.enabled: true
                                                    }

                                                    Image {
                                                        visible: pRow.modelData.headshot !== ""
                                                        anchors.fill: parent
                                                        source: pRow.modelData.headshot
                                                        fillMode: Image.PreserveAspectCrop
                                                        smooth: true
                                                        mipmap: true
                                                        asynchronous: true
                                                        layer.enabled: true
                                                        layer.smooth: true
                                                        layer.effect: MultiEffect {
                                                            maskEnabled: true
                                                            maskSource: boxMask
                                                        }
                                                    }
                                                }

                                                Text {
                                                    text: pRow.modelData.name
                                                    font.family: "SF Compact Text"
                                                    font.weight: pRow.isStarter ? Font.DemiBold : Font.Medium
                                                    font.pixelSize: root.s(12)
                                                    color: root.text
                                                    elide: Text.ElideRight
                                                    Layout.maximumWidth: root.s(155)
                                                }

                                                Text {
                                                    visible: pRow.modelData.pos !== ""
                                                    text: pRow.modelData.pos
                                                    font.family: "SF Compact Text"
                                                    font.weight: Font.Medium
                                                    font.pixelSize: root.s(10)
                                                    color: root.subtext0
                                                }

                                                Rectangle {
                                                    visible: pRow.isStarter
                                                    width: root.s(5)
                                                    height: root.s(5)
                                                    radius: width / 2
                                                    color: root.blue
                                                }

                                                Item { Layout.fillWidth: true }
                                            }

                                            // DNP label or full stat columns
                                            Text {
                                                visible: pRow.isDnp
                                                Layout.preferredWidth: root.s(330)
                                                horizontalAlignment: Text.AlignRight
                                                text: pRow.modelData.reason ? ("DNP · " + pRow.modelData.reason) : "DNP"
                                                font.family: "SF Compact Text"
                                                font.pixelSize: root.s(10)
                                                color: root.subtext0
                                                elide: Text.ElideRight
                                            }

                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(36); horizontalAlignment: Text.AlignRight; text: pRow.modelData.min; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext1 }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(36); horizontalAlignment: Text.AlignRight; text: pRow.modelData.pts; font.family: "SF Compact Text"; font.weight: Font.Bold; font.pixelSize: root.s(12); color: root.text }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(34); horizontalAlignment: Text.AlignRight; text: pRow.modelData.reb; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext1 }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(34); horizontalAlignment: Text.AlignRight; text: pRow.modelData.ast; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext1 }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(30); horizontalAlignment: Text.AlignRight; text: pRow.modelData.stl; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext0 }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(30); horizontalAlignment: Text.AlignRight; text: pRow.modelData.blk; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext0 }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(48); horizontalAlignment: Text.AlignRight; text: pRow.modelData.fg; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext1 }
                                            Text { visible: !pRow.isDnp; Layout.preferredWidth: root.s(44); horizontalAlignment: Text.AlignRight; text: pRow.modelData.tp; font.family: "SF Compact Text"; font.pixelSize: root.s(11); color: root.subtext0 }
                                            Text {
                                                visible: !pRow.isDnp
                                                Layout.preferredWidth: root.s(38)
                                                horizontalAlignment: Text.AlignRight
                                                text: pRow.modelData.pm
                                                font.family: "SF Compact Text"
                                                font.weight: Font.DemiBold
                                                font.pixelSize: root.s(11)
                                                color: (pRow.modelData.pm && pRow.modelData.pm.indexOf("+") === 0)
                                                    ? root.green
                                                    : ((pRow.modelData.pm && pRow.modelData.pm.indexOf("-") === 0 && pRow.modelData.pm !== "-") ? root.red : root.subtext0)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: NbaService.boxscoreLoading
                            anchors.centerIn: parent
                            text: "Loading full game boxscore..."
                            font.family: "SF Compact Text"
                            font.pixelSize: root.s(13)
                            color: root.subtext0
                        }

                        Text {
                            visible: !NbaService.boxscoreLoading && root.activeBoxTeam === null
                            anchors.centerIn: parent
                            text: "Boxscore stats are not available for this game yet."
                            font.family: "SF Compact Text"
                            font.pixelSize: root.s(13)
                            color: root.subtext0
                        }
                    }
                }

                    // -------------------------------------------------------------
                // TAB 1: GAMES (2-Column Grid)
                // -------------------------------------------------------------
                Flickable {
                    id: gamesFlick
                    anchors.fill: parent
                    visible: root.activeMode === "games" && !root.inBoxscore && !NbaService.dateLoading && root.sortedGames.length > 0
                    contentWidth: width
                    contentHeight: gamesGrid.implicitHeight + root.s(4)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ThinScrollBar {}

                    GridLayout {
                        id: gamesGrid
                        width: gamesFlick.width - root.s(8)
                        columns: 2
                        columnSpacing: root.s(8)
                        rowSpacing: root.s(8)

                        Repeater {
                            model: root.sortedGames

                            delegate: Rectangle {
                                id: gameCard
                                required property var modelData
                                readonly property bool isLive: modelData.status === "live"
                                readonly property bool isFinal: modelData.status === "final"
                                readonly property bool isUpcoming: modelData.status === "upcoming"
                                readonly property bool hasLeaders: Boolean(modelData.leaders && modelData.leaders.length > 0)
                                readonly property color statusAccent: isLive ? root.red : (isUpcoming ? root.blue : root.green)

                                Layout.fillWidth: true
                                Layout.preferredWidth: (gamesGrid.width - gamesGrid.columnSpacing) / 2
                                implicitHeight: gameCardCol.implicitHeight + root.s(16)
                                radius: root.s(10)
                                color: gameMa.containsMouse ? root.cardBgHover : root.cardBg
                                border.width: 1
                                border.color: isLive
                                    ? Qt.alpha(root.red, gameMa.containsMouse ? 0.55 : 0.35)
                                    : (gameMa.containsMouse ? root.hairlineStrong : root.hairline)
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                MouseArea {
                                    id: gameMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (gameCard.isUpcoming) {
                                            root.openUrl(gameCard.modelData.espn_url);
                                        } else {
                                            root.openBoxscore(gameCard.modelData.id);
                                        }
                                    }
                                }

                                ColumnLayout {
                                    id: gameCardCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: root.s(8)
                                    spacing: root.s(5)

                                    // Top status row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: root.s(6)

                                        Rectangle {
                                            height: root.s(18)
                                            width: statusBadgeRow.implicitWidth + root.s(8)
                                            radius: root.s(4)
                                            color: Qt.alpha(gameCard.statusAccent, 0.18)
                                            border.width: 1
                                            border.color: Qt.alpha(gameCard.statusAccent, 0.38)

                                            Row {
                                                id: statusBadgeRow
                                                anchors.centerIn: parent
                                                spacing: root.s(4)

                                                Rectangle {
                                                    visible: gameCard.isLive
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: root.s(5)
                                                    height: root.s(5)
                                                    radius: width / 2
                                                    color: root.red
                                                }

                                                Text {
                                                    text: gameCard.isUpcoming
                                                        ? ("TIP " + gameCard.modelData.start_local)
                                                        : (gameCard.modelData.status_text || (gameCard.isLive ? "LIVE" : "FINAL"))
                                                    font.family: "SF Compact Text"
                                                    font.weight: Font.Bold
                                                    font.pixelSize: root.s(10)
                                                    color: gameCard.statusAccent
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            visible: !gameCard.isUpcoming
                                            text: "Boxscore ›"
                                            font.family: "SF Compact Text"
                                            font.weight: Font.Medium
                                            font.pixelSize: root.s(10)
                                            color: gameMa.containsMouse ? root.blue : root.overlay1
                                            opacity: gameMa.containsMouse ? 1.0 : 0.70
                                        }

                                        // Direct ESPN external link
                                        Rectangle {
                                            visible: gameCard.modelData.espn_url !== ""
                                            height: root.s(16)
                                            width: espnMiniTxt.implicitWidth + root.s(6)
                                            radius: root.s(4)
                                            color: espnMiniMa.containsMouse ? Qt.alpha(root.blue, 0.22) : "transparent"

                                            Text {
                                                id: espnMiniTxt
                                                anchors.centerIn: parent
                                                text: "↗"
                                                font.family: "SF Compact Text"
                                                font.weight: Font.Bold
                                                font.pixelSize: root.s(10)
                                                color: espnMiniMa.containsMouse ? root.blue : root.overlay1
                                            }

                                            MouseArea {
                                                id: espnMiniMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.openUrl(gameCard.modelData.espn_url)
                                            }
                                        }
                                    }

                                    // Away Team Row (compact single-line)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: root.s(7)

                                        Image {
                                            visible: gameCard.modelData.away.logo !== ""
                                            Layout.preferredWidth: root.s(20)
                                            Layout.preferredHeight: root.s(20)
                                            source: gameCard.modelData.away.logo
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                            asynchronous: true
                                        }

                                        Text {
                                            text: gameCard.modelData.away.name || gameCard.modelData.away.abbr
                                            font.family: "SF Compact Text"
                                            font.weight: (!gameCard.isUpcoming && gameCard.modelData.away.score >= gameCard.modelData.home.score) ? Font.Bold : Font.Medium
                                            font.pixelSize: root.s(13)
                                            color: (!gameCard.isUpcoming && gameCard.modelData.home.score > gameCard.modelData.away.score) ? root.subtext0 : root.text
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: gameCard.modelData.away.record !== ""
                                            text: gameCard.modelData.away.record
                                            font.family: "SF Compact Text"
                                            font.pixelSize: root.s(11)
                                            color: root.subtext0
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            visible: !gameCard.isUpcoming
                                            text: gameCard.modelData.away.score
                                            font.family: "SF Compact Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(17)
                                            color: (gameCard.modelData.away.score >= gameCard.modelData.home.score) ? root.text : root.subtext0
                                        }
                                    }

                                    // Home Team Row (compact single-line)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: root.s(7)

                                        Image {
                                            visible: gameCard.modelData.home.logo !== ""
                                            Layout.preferredWidth: root.s(20)
                                            Layout.preferredHeight: root.s(20)
                                            source: gameCard.modelData.home.logo
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                            asynchronous: true
                                        }

                                        Text {
                                            text: gameCard.modelData.home.name || gameCard.modelData.home.abbr
                                            font.family: "SF Compact Text"
                                            font.weight: (!gameCard.isUpcoming && gameCard.modelData.home.score >= gameCard.modelData.away.score) ? Font.Bold : Font.Medium
                                            font.pixelSize: root.s(13)
                                            color: (!gameCard.isUpcoming && gameCard.modelData.away.score > gameCard.modelData.home.score) ? root.subtext0 : root.text
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: gameCard.modelData.home.record !== ""
                                            text: gameCard.modelData.home.record
                                            font.family: "SF Compact Text"
                                            font.pixelSize: root.s(11)
                                            color: root.subtext0
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            visible: !gameCard.isUpcoming
                                            text: gameCard.modelData.home.score
                                            font.family: "SF Compact Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(17)
                                            color: (gameCard.modelData.home.score >= gameCard.modelData.away.score) ? root.text : root.subtext0
                                        }
                                    }

                                    // Compact top performers strip
                                    Rectangle {
                                        visible: gameCard.hasLeaders
                                        Layout.fillWidth: true
                                        height: 1
                                        color: root.hairline
                                    }

                                    ColumnLayout {
                                        visible: gameCard.hasLeaders
                                        Layout.fillWidth: true
                                        spacing: root.s(3)

                                        Repeater {
                                            model: gameCard.hasLeaders ? gameCard.modelData.leaders : []

                                            delegate: RowLayout {
                                                id: miniLeaderRow
                                                required property var modelData
                                                Layout.fillWidth: true
                                                spacing: root.s(5)

                                                Item {
                                                    visible: miniLeaderRow.modelData.headshot !== ""
                                                    Layout.preferredWidth: root.s(18)
                                                    Layout.preferredHeight: root.s(18)

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: width / 2
                                                        color: Qt.alpha(root.surface1, 0.85)
                                                    }

                                                    Rectangle {
                                                        id: miniMask
                                                        anchors.fill: parent
                                                        radius: width / 2
                                                        color: "#ffffff"
                                                        visible: false
                                                        layer.enabled: true
                                                    }

                                                    Image {
                                                        anchors.fill: parent
                                                        source: miniLeaderRow.modelData.headshot
                                                        fillMode: Image.PreserveAspectCrop
                                                        smooth: true
                                                        mipmap: true
                                                        asynchronous: true
                                                        layer.enabled: true
                                                        layer.smooth: true
                                                        layer.effect: MultiEffect {
                                                            maskEnabled: true
                                                            maskSource: miniMask
                                                        }
                                                    }
                                                }

                                                Text {
                                                    text: miniLeaderRow.modelData.name
                                                    font.family: "SF Compact Text"
                                                    font.weight: Font.DemiBold
                                                    font.pixelSize: root.s(11)
                                                    color: root.text
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: miniLeaderRow.modelData.stats
                                                    font.family: "SF Compact Text"
                                                    font.weight: Font.Medium
                                                    font.pixelSize: root.s(11)
                                                    color: root.subtext1
                                                    elide: Text.ElideRight
                                                    horizontalAlignment: Text.AlignRight
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Centered Loading / Empty state for Games (outside Flickable so never clipped)
                Column {
                    visible: root.activeMode === "games" && !root.inBoxscore && (NbaService.dateLoading || root.sortedGames.length === 0)
                    anchors.centerIn: parent
                    spacing: root.s(6)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: (NbaService.loading || NbaService.dateLoading) ? "󰑐" : "󰃭"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: root.s(24)
                        color: root.overlay1
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: (NbaService.loading || NbaService.dateLoading)
                            ? "Loading NBA games..."
                            : "No NBA games scheduled on this date."
                        font.family: "SF Compact Text"
                        font.weight: Font.Medium
                        font.pixelSize: root.s(13)
                        color: root.subtext0
                    }
                }

                // -------------------------------------------------------------
                // TAB 2: LEADERS (Top Performers)
                // -------------------------------------------------------------
                Flickable {
                    id: leadersFlick
                    anchors.fill: parent
                    visible: root.activeMode === "leaders" && root.leaderEntries.length > 0
                    contentWidth: width
                    contentHeight: leadersCol.implicitHeight + root.s(4)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ThinScrollBar {}

                    ColumnLayout {
                        id: leadersCol
                        width: leadersFlick.width - root.s(8)
                        spacing: root.s(6)

                        Repeater {
                            model: root.leaderEntries

                            delegate: Rectangle {
                                id: leaderCard
                                required property var modelData
                                required property int index

                                Layout.fillWidth: true
                                implicitHeight: root.s(48)
                                radius: root.s(10)
                                color: leaderMa.containsMouse ? root.cardBgHover : root.cardBg
                                border.width: 1
                                border.color: leaderMa.containsMouse ? root.hairlineStrong : root.hairline
                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: root.s(12)
                                    anchors.rightMargin: root.s(12)
                                    spacing: root.s(10)

                                    Text {
                                        Layout.preferredWidth: root.s(18)
                                        text: (leaderCard.index + 1) + "."
                                        font.family: "SF Compact Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: root.s(12)
                                        color: leaderCard.index < 3 ? root.peach : root.overlay1
                                        horizontalAlignment: Text.AlignRight
                                    }

                                    Item {
                                        Layout.preferredWidth: root.s(30)
                                        Layout.preferredHeight: root.s(30)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: width / 2
                                            color: Qt.alpha(root.surface1, 0.9)
                                            border.width: 1
                                            border.color: root.hairlineStrong
                                        }

                                        Rectangle {
                                            id: leaderMask
                                            anchors.fill: parent
                                            radius: width / 2
                                            color: "#ffffff"
                                            visible: false
                                            layer.enabled: true
                                        }

                                        Image {
                                            visible: leaderCard.modelData.headshot !== ""
                                            anchors.fill: parent
                                            source: leaderCard.modelData.headshot
                                            fillMode: Image.PreserveAspectCrop
                                            smooth: true
                                            mipmap: true
                                            asynchronous: true
                                            layer.enabled: true
                                            layer.smooth: true
                                            layer.effect: MultiEffect {
                                                maskEnabled: true
                                                maskSource: leaderMask
                                            }
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: root.s(2)

                                        Row {
                                            spacing: root.s(6)

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: leaderCard.modelData.name
                                                font.family: "SF Compact Text"
                                                font.weight: Font.Bold
                                                font.pixelSize: root.s(13)
                                                color: root.text
                                            }

                                            Image {
                                                visible: leaderCard.modelData.teamLogo !== ""
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: root.s(15)
                                                height: root.s(15)
                                                source: leaderCard.modelData.teamLogo
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                mipmap: true
                                                asynchronous: true
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: leaderCard.modelData.team
                                                font.family: "SF Compact Text"
                                                font.weight: Font.DemiBold
                                                font.pixelSize: root.s(11)
                                                color: root.subtext0
                                            }
                                        }

                                        Text {
                                            text: leaderCard.modelData.matchup + " · " + leaderCard.modelData.statusText
                                            font.family: "SF Compact Text"
                                            font.pixelSize: root.s(11)
                                            color: leaderCard.modelData.status === "live" ? root.red : root.subtext0
                                        }
                                    }

                                    Rectangle {
                                        height: root.s(26)
                                        width: leaderStatTxt.implicitWidth + root.s(16)
                                        radius: root.s(7)
                                        color: Qt.alpha(root.blue, 0.16)
                                        border.width: 1
                                        border.color: Qt.alpha(root.blue, 0.34)

                                        Text {
                                            id: leaderStatTxt
                                            anchors.centerIn: parent
                                            text: leaderCard.modelData.stats
                                            font.family: "SF Compact Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(11)
                                            color: root.text
                                        }
                                    }
                                }

                                MouseArea {
                                    id: leaderMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (leaderCard.modelData.gameId !== "") {
                                            root.openBoxscore(leaderCard.modelData.gameId);
                                        } else {
                                            root.openUrl(leaderCard.modelData.espnUrl);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Centered Empty state for Leaders (outside Flickable)
                Text {
                    visible: root.activeMode === "leaders" && root.leaderEntries.length === 0
                    anchors.centerIn: parent
                    text: "No player stat lines for this date yet."
                    font.family: "SF Compact Text"
                    font.pixelSize: root.s(13)
                    color: root.subtext0
                }

                // -------------------------------------------------------------
                // TAB 3: NEWS (Clickable Headlines)
                // -------------------------------------------------------------
                Flickable {
                    id: newsFlick
                    anchors.fill: parent
                    visible: root.activeMode === "news" && NbaService.news && NbaService.news.length > 0
                    contentWidth: width
                    contentHeight: newsCol.implicitHeight + root.s(4)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ThinScrollBar {}

                    ColumnLayout {
                        id: newsCol
                        width: newsFlick.width - root.s(8)
                        spacing: root.s(6)

                        Repeater {
                            model: NbaService.news

                            delegate: Rectangle {
                                id: newsCard
                                required property var modelData

                                Layout.fillWidth: true
                                implicitHeight: newsCardCol.implicitHeight + root.s(16)
                                radius: root.s(10)
                                color: newsMa.containsMouse ? root.cardBgHover : root.cardBg
                                border.width: 1
                                border.color: newsMa.containsMouse ? Qt.alpha(root.peach, 0.45) : root.hairline
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                ColumnLayout {
                                    id: newsCardCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: root.s(8)
                                    spacing: root.s(4)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: root.s(6)

                                        Rectangle {
                                            height: root.s(18)
                                            width: newsBadgeTxt.implicitWidth + root.s(10)
                                            radius: root.s(5)
                                            color: Qt.alpha(root.peach, 0.22)
                                            border.width: 1
                                            border.color: Qt.alpha(root.peach, 0.45)

                                            Text {
                                                id: newsBadgeTxt
                                                anchors.centerIn: parent
                                                text: "NEWS"
                                                font.family: "SF Compact Text"
                                                font.weight: Font.Bold
                                                font.pixelSize: root.s(9)
                                                color: root.peach
                                            }
                                        }

                                        Text {
                                            visible: (newsCard.modelData.published || "") !== ""
                                            text: newsCard.modelData.published || ""
                                            font.family: "SF Compact Text"
                                            font.pixelSize: root.s(10)
                                            color: root.subtext0
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            visible: (newsCard.modelData.url || "") !== ""
                                            text: "Read on ESPN ↗"
                                            font.family: "SF Compact Text"
                                            font.weight: Font.Medium
                                            font.pixelSize: root.s(10)
                                            color: newsMa.containsMouse ? root.peach : root.overlay1
                                            opacity: newsMa.containsMouse ? 1.0 : 0.65
                                            Behavior on opacity { NumberAnimation { duration: 120 } }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: newsCard.modelData.headline || ""
                                        font.family: "SF Compact Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: root.s(13)
                                        color: root.text
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        visible: (newsCard.modelData.description || "") !== ""
                                        Layout.fillWidth: true
                                        text: newsCard.modelData.description || ""
                                        font.family: "SF Compact Text"
                                        font.pixelSize: root.s(11)
                                        color: root.subtext1
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: newsMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openUrl(newsCard.modelData.url)
                                }
                            }
                        }
                    }
                }

                // Centered Empty state for News (outside Flickable)
                Text {
                    visible: root.activeMode === "news" && (!NbaService.news || NbaService.news.length === 0)
                    anchors.centerIn: parent
                    text: "No NBA news articles available right now."
                    font.family: "SF Compact Text"
                    font.pixelSize: root.s(13)
                    color: root.subtext0
                }
            }
        }

        // =====================================================================
        // FLOATING COMPACT CALENDAR POPOVER (Zero Layout Shift)
        // =====================================================================
        Item {
            id: calPopoverLayer
            anchors.fill: parent
            z: 30
            opacity: root.calendarOpen ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            // Click-outside dismiss scrim
            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(root.crust, 0.35)
                radius: root.s(18)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.calendarOpen = false
                }
            }

            // Compact square-cell Month Popover Card
            Rectangle {
                id: calCard
                anchors.top: parent.top
                anchors.topMargin: root.s(90)
                anchors.right: parent.right
                anchors.rightMargin: root.s(12)
                width: root.s(268)
                height: calPopoverCol.implicitHeight + root.s(24)
                radius: root.s(14)
                color: root.mantle
                border.width: 1
                border.color: root.hairlineStrong
                scale: root.calendarOpen ? 1.0 : 0.94
                transformOrigin: Item.TopRight
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    id: calPopoverCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(12)
                    spacing: root.s(8)

                    // Month Header
                    RowLayout {
                        Layout.fillWidth: true

                        Rectangle {
                            width: root.s(26)
                            height: root.s(26)
                            radius: root.s(7)
                            color: prevMonMa.containsMouse ? root.cardBgHover : root.cardBg
                            border.width: 1
                            border.color: root.hairline
                            Text { anchors.centerIn: parent; text: "‹"; font.pixelSize: root.s(14); font.weight: Font.Bold; color: root.text }
                            MouseArea { id: prevMonMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepCalMonth(-1) }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.formatMonthTitle(root.calYear, root.calMonth)
                            font.family: "SF Compact Text"
                            font.weight: Font.Bold
                            font.pixelSize: root.s(13)
                            color: root.text
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: root.s(26)
                            height: root.s(26)
                            radius: root.s(7)
                            color: nextMonMa.containsMouse ? root.cardBgHover : root.cardBg
                            border.width: 1
                            border.color: root.hairline
                            Text { anchors.centerIn: parent; text: "›"; font.pixelSize: root.s(14); font.weight: Font.Bold; color: root.text }
                            MouseArea { id: nextMonMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepCalMonth(1) }
                        }
                    }

                    // Weekday Labels
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 7
                        columnSpacing: root.s(3)

                        Repeater {
                            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                            delegate: Text {
                                required property string modelData
                                Layout.fillWidth: true
                                text: modelData
                                horizontalAlignment: Text.AlignHCenter
                                font.family: "SF Compact Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: root.s(10)
                                color: root.subtext0
                            }
                        }
                    }

                    // 42 Square Day Cells
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 7
                        columnSpacing: root.s(3)
                        rowSpacing: root.s(3)

                        Repeater {
                            model: root.calendarCells

                            delegate: Rectangle {
                                id: dayCell
                                required property var modelData
                                Layout.preferredWidth: root.s(32)
                                Layout.preferredHeight: root.s(30)
                                Layout.alignment: Qt.AlignHCenter
                                radius: root.s(8)
                                color: modelData.isSelected
                                    ? root.blue
                                    : (dayMa.containsMouse ? root.cardBgHover : "transparent")
                                border.width: modelData.isToday && !modelData.isSelected ? 1 : 0
                                border.color: root.peach

                                Text {
                                    anchors.centerIn: parent
                                    text: dayCell.modelData.day
                                    font.family: "SF Compact Text"
                                    font.weight: (dayCell.modelData.isSelected || dayCell.modelData.isToday) ? Font.Bold : Font.Medium
                                    font.pixelSize: root.s(11)
                                    color: dayCell.modelData.isSelected
                                        ? root.crust
                                        : (dayCell.modelData.inMonth ? root.text : root.overlay0)
                                }

                                MouseArea {
                                    id: dayMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectDateObj(dayCell.modelData.year, dayCell.modelData.month, dayCell.modelData.day)
                                }
                            }
                        }
                    }

                    // Footer: Jump to Today
                    Rectangle {
                        Layout.fillWidth: true
                        height: root.s(28)
                        radius: root.s(8)
                        color: popTodayMa.containsMouse ? Qt.alpha(root.peach, 0.22) : Qt.alpha(root.surface0, 0.55)
                        border.width: 1
                        border.color: popTodayMa.containsMouse ? Qt.alpha(root.peach, 0.45) : root.hairline

                        Text {
                            anchors.centerIn: parent
                            text: "Jump to Today"
                            font.family: "SF Compact Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: root.s(11)
                            color: popTodayMa.containsMouse ? root.peach : root.text
                        }

                        MouseArea {
                            id: popTodayMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.calendarOpen = false;
                                NbaService.resetToToday();
                            }
                        }
                    }
                }
            }
        }
    }
}
