import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window
import QtCore
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: window
    focus: true

    property var notifModel: NotificationService.history
    property var liveNotifs: NotificationService.liveNotifs
    property real layoutWidth
    property real layoutHeight

    // --- Responsive Scaling ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    // --- Dynamic Sizing for Living Island / Right Panel ---
    readonly property real targetMasterWidth: window.s(400)
    readonly property real maxPanelHeight: window.s(760)

    readonly property real calculatedContentHeight: {
        let pad = window.s(28);
        let headerH = window.s(34);
        let dividerH = 1;
        let spacings = window.s(18);
        if (!notifModel || notifModel.count === 0) {
            return pad + headerH + dividerH + spacings + window.s(56);
        }
        let listH = notifListView ? notifListView.contentHeight : 0;
        if (listH <= 0) {
            return window.s(760);
        }
        return pad + headerH + dividerH + spacings + listH;
    }

    readonly property real targetMasterHeight: Math.max(window.s(128), Math.min(maxPanelHeight, calculatedContentHeight))

    // --- Dynamic Matugen Palette ---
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
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.68)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // --- DND State Tracking ---
    property bool dndEnabled: false
    Caching { id: paths }

    Process {
        id: dndPoller
        command: ["bash", "-c", "cat '" + paths.getCacheDir("dnd") + "/state' 2>/dev/null || echo '0'"]
        stdout: StdioCollector {
            onStreamFinished: window.dndEnabled = (this.text.trim() === "1")
        }
    }
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: dndPoller.running = true
    }

    function toggleDnd() {
        let newState = window.dndEnabled ? "0" : "1";
        window.dndEnabled = !window.dndEnabled;
        Quickshell.execDetached(["bash", "-c", "mkdir -p '" + paths.getCacheDir("dnd") + "' && echo '" + newState + "' > '" + paths.getCacheDir("dnd") + "/state'"]);
    }

    // --- Group Collapse & Grouping State ---
    readonly property bool groupByApp: NotificationService.groupByApp
    property var collapsedGroups: ({})
    property var viewedUids: ({})

    function isCollapsed(groupName) {
        return !!collapsedGroups[groupName];
    }

    function recordExpandedGroupsAsViewed() {
        if (!window.notifModel) return;
        let copy = Object.assign({}, viewedUids);
        for (let i = 0; i < window.notifModel.count; i++) {
            let item = window.notifModel.get(i);
            if (item && (!window.groupByApp || !window.isCollapsed(item.appName))) {
                copy[item.uid] = true;
            }
        }
        viewedUids = copy;
    }

    Connections {
        target: NotificationService
        function onInPlaceNotificationReceived(uid, appName) {
            if (window.isCollapsed(appName)) {
                let copy = Object.assign({}, window.collapsedGroups);
                copy[appName] = false;
                window.collapsedGroups = copy;
            }
            window.recordExpandedGroupsAsViewed();
            if (notifListView) {
                notifListView.smoothScrollToTop();
            }
        }
    }

    property bool isInitialLoadComplete: false
    Timer {
        id: initLoadTimer
        interval: 120
        running: true
        repeat: false
        onTriggered: window.isInitialLoadComplete = true
    }

    Component.onCompleted: {
        recordExpandedGroupsAsViewed();
    }

    Component.onDestruction: {
        for (let uid in viewedUids) {
            NotificationService.markAsSeen(parseInt(uid));
        }
    }

    function toggleGroup(groupName) {
        let copy = Object.assign({}, collapsedGroups);
        let willBeExpanded = !!copy[groupName];
        copy[groupName] = !copy[groupName];
        collapsedGroups = copy;
        if (willBeExpanded) {
            recordExpandedGroupsAsViewed();
        }
    }

    function syncNotifCount() {
        NotificationService.updateNotifCountFile();
    }

    function clearGroup(appName) {
        NotificationService.clearGroup(appName);
    }

    function clearAllNotifs() {
        NotificationService.clearAllHistory();
    }

    function getGroupCount(appName) {
        return NotificationService.getGroupCount(appName);
    }

    // --- Window Focus Dispatcher ---
    function focusApp(appName, desktopEntry, senderPid, summary) {
        NotificationService.focusApp(appName, desktopEntry, senderPid, summary);
    }

    // --- Time Format Helper ---
    property double currentTime: Date.now()
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: window.currentTime = Date.now()
    }

    function formatTime(timestamp) {
        if (!timestamp) return "";
        let date = new Date(timestamp);
        let h = date.getHours().toString().padStart(2, '0');
        let m = date.getMinutes().toString().padStart(2, '0');
        let timeStr = h + ":" + m;

        let diffMs = window.currentTime - timestamp;
        let sec = Math.floor(diffMs / 1000);
        let relStr = "now";
        if (sec >= 60) {
            let min = Math.floor(sec / 60);
            if (min < 60) relStr = min + "m";
            else {
                let hrs = Math.floor(min / 60);
                if (hrs < 24) relStr = hrs + "h";
                else relStr = Math.floor(hrs / 24) + "d";
            }
        }
        return relStr + " · " + timeStr;
    }

    // --- Crisp Entrance ---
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

    // Root Panel Container
    Item {
        anchors.fill: parent
        opacity: window.introProgress
        transform: Translate { y: window.s(6) * (1.0 - window.introProgress) }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: window.s(14)
            spacing: window.s(9)

            // --- HEADER ROW ---
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(34)
                Layout.maximumHeight: window.s(34)
                spacing: window.s(8)

                // Bell Icon Badge
                Rectangle {
                    Layout.preferredWidth: window.s(28)
                    Layout.preferredHeight: window.s(28)
                    radius: window.s(8)
                    color: window.dndEnabled ? Qt.alpha(window.peach, 0.16) : Qt.alpha(window.mauve, 0.16)
                    border.width: 1
                    border.color: window.dndEnabled ? Qt.alpha(window.peach, 0.38) : Qt.alpha(window.mauve, 0.36)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        font.family: "SF Pro "
                        font.pixelSize: window.s(14)
                        color: window.dndEnabled ? window.peach : window.mauve
                        text: window.dndEnabled ? "󰂛" : "󰂚"
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }

                Text {
                    text: "NOTIFICATIONS"
                    font.family: "SF Pro Display"
                    font.weight: Font.Black
                    font.pixelSize: window.s(12)
                    font.letterSpacing: 0.8
                    color: window.text
                }

                // Total Notifications Count Pill
                Rectangle {
                    property bool hasUnread: NotificationService.unseenCount > 0
                    visible: notifModel && notifModel.count > 0
                    Layout.preferredHeight: window.s(18)
                    Layout.preferredWidth: Math.max(window.s(20), countText.implicitWidth + window.s(10))
                    radius: window.s(5)
                    color: hasUnread ? window.mauve : Qt.alpha(window.surface1, 0.7)
                    border.width: hasUnread ? 0 : 1
                    border.color: window.hairline
                    Behavior on color { ColorAnimation { duration: 180 } }

                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: notifModel ? notifModel.count : "0"
                        font.family: "SF Compact Text"
                        font.weight: Font.Bold
                        font.pixelSize: window.s(10)
                        color: parent.hasUnread ? window.crust : window.subtext0
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }

                Item { Layout.fillWidth: true }

                // Group by App Toggle Button
                Rectangle {
                    Layout.preferredWidth: window.s(28)
                    Layout.preferredHeight: window.s(28)
                    radius: window.s(7)
                    color: window.groupByApp
                        ? (groupMa.containsMouse ? Qt.alpha(window.mauve, 0.24) : Qt.alpha(window.mauve, 0.14))
                        : (groupMa.containsMouse ? window.cardBgHover : window.cardBg)
                    border.width: 1
                    border.color: window.groupByApp ? Qt.alpha(window.mauve, 0.4) : (groupMa.containsMouse ? window.hairlineStrong : window.hairline)
                    scale: groupMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }
                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                    Text {
                        id: groupIconText
                        anchors.centerIn: parent
                        font.family: "SF Pro "
                        font.pixelSize: window.s(14)
                        color: window.groupByApp ? window.mauve : (groupMa.containsMouse ? window.text : window.subtext0)
                        text: window.groupByApp ? "󰕰" : "󰋚"
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: groupMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (notifListView) {
                                notifListView.scrollToTopAndToggle();
                            } else {
                                NotificationService.toggleGroupByApp();
                                window.recordExpandedGroupsAsViewed();
                            }
                        }
                    }
                }

                // DND Toggle Button
                Rectangle {
                    Layout.preferredWidth: window.s(28)
                    Layout.preferredHeight: window.s(28)
                    radius: window.s(7)
                    color: window.dndEnabled
                        ? (dndMa.containsMouse ? Qt.alpha(window.peach, 0.26) : Qt.alpha(window.peach, 0.16))
                        : (dndMa.containsMouse ? window.cardBgHover : window.cardBg)
                    border.width: 1
                    border.color: window.dndEnabled ? Qt.alpha(window.peach, 0.45) : (dndMa.containsMouse ? window.hairlineStrong : window.hairline)
                    scale: dndMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }
                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                    Text {
                        anchors.centerIn: parent
                        font.family: "SF Pro "
                        font.pixelSize: window.s(14)
                        color: window.dndEnabled ? window.peach : (dndMa.containsMouse ? window.text : window.subtext0)
                        text: window.dndEnabled ? "󰂛" : "󰂚"
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: dndMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.toggleDnd()
                    }
                }

                // Clear All Button
                Rectangle {
                    visible: notifModel && notifModel.count > 0
                    Layout.preferredWidth: window.s(28)
                    Layout.preferredHeight: window.s(28)
                    radius: window.s(7)
                    color: clearAllMa.containsMouse ? Qt.alpha(window.red, 0.18) : window.cardBg
                    border.width: 1
                    border.color: clearAllMa.containsMouse ? Qt.alpha(window.red, 0.45) : window.hairline
                    scale: clearAllMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }
                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                    Text {
                        anchors.centerIn: parent
                        font.family: "SF Pro "
                        font.pixelSize: window.s(13)
                        color: clearAllMa.containsMouse ? window.red : window.subtext0
                        text: "󰅖"
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: clearAllMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.clearAllNotifs()
                    }
                }
            }

            // Crisp Hairline Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: window.hairline
            }

            // --- COMPACT EMPTY STATE ---
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(56)
                visible: !notifModel || notifModel.count === 0
                radius: window.s(10)
                color: window.cardBg
                border.width: 1
                border.color: window.dndEnabled ? Qt.alpha(window.peach, 0.35) : window.hairline

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(12)
                    spacing: window.s(10)

                    Rectangle {
                        Layout.preferredWidth: window.s(32)
                        Layout.preferredHeight: window.s(32)
                        radius: window.s(8)
                        color: window.dndEnabled ? Qt.alpha(window.peach, 0.15) : Qt.alpha(window.crust, 0.5)
                        border.width: 1
                        border.color: window.dndEnabled ? Qt.alpha(window.peach, 0.35) : window.hairline

                        Text {
                            anchors.centerIn: parent
                            font.family: "SF Pro "
                            font.pixelSize: window.s(15)
                            color: window.dndEnabled ? window.peach : window.overlay1
                            text: window.dndEnabled ? "󰂛" : "󰂜"
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(1)

                        Text {
                            font.family: "SF Pro Display"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(12.5)
                            color: window.text
                            text: window.dndEnabled ? "Do Not Disturb" : "All caught up"
                        }

                        Text {
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(11)
                            color: window.subtext0
                            text: window.dndEnabled ? "Incoming alerts are silenced" : "No notifications in your inbox"
                        }
                    }

                    Rectangle {
                        visible: window.dndEnabled
                        Layout.preferredHeight: window.s(20)
                        Layout.preferredWidth: dndPillText.implicitWidth + window.s(10)
                        radius: window.s(5)
                        color: Qt.alpha(window.peach, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(window.peach, 0.4)

                        Text {
                            id: dndPillText
                            anchors.centerIn: parent
                            text: "SILENCED"
                            font.family: "SF Compact Text"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(9)
                            color: window.peach
                        }
                    }
                }
            }

            // --- NOTIFICATION LIST VIEW ---
            ListView {
                id: notifListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: notifModel && notifModel.count > 0
                model: window.notifModel
                spacing: 0
                interactive: contentHeight > height
                clip: true

                readonly property real rowWidth: width - (notifScrollBar.visible ? window.s(10) : 0)
                property bool isToggleScroll: false

                NumberAnimation {
                    id: scrollUpAnim
                    target: notifListView
                    property: "contentY"
                    duration: 130
                    easing.type: Easing.OutCubic
                    onFinished: {
                        notifListView.positionViewAtBeginning();
                        if (notifListView.isToggleScroll) {
                            notifListView.isToggleScroll = false;
                            NotificationService.toggleGroupByApp();
                            window.recordExpandedGroupsAsViewed();
                        }
                    }
                }

                function scrollToTopAndToggle() {
                    if (notifListView.contentY > 15) {
                        notifListView.isToggleScroll = true;
                        scrollUpAnim.stop();
                        scrollUpAnim.from = notifListView.contentY;
                        scrollUpAnim.to = 0;
                        scrollUpAnim.restart();
                    } else {
                        NotificationService.toggleGroupByApp();
                        window.recordExpandedGroupsAsViewed();
                    }
                }

                function smoothScrollToTop() {
                    if (notifListView.contentY > 15) {
                        notifListView.isToggleScroll = false;
                        scrollUpAnim.stop();
                        scrollUpAnim.from = notifListView.contentY;
                        scrollUpAnim.to = 0;
                        scrollUpAnim.restart();
                    } else {
                        notifListView.positionViewAtBeginning();
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    id: notifScrollBar
                    policy: notifListView.contentHeight > notifListView.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                    width: window.s(4)
                    background: Item {}
                    contentItem: Rectangle {
                        implicitWidth: window.s(4)
                        radius: window.s(2)
                        color: notifScrollBar.pressed ? window.mauve : Qt.alpha(window.overlay1, 0.5)
                    }
                }

                // Fluid Add / Remove / Displaced Transitions
                Transition {
                    id: addCardTransition
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "x"; from: notifListView.width * 0.25; to: 0; duration: 180; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
                    }
                }

                add: window.isInitialLoadComplete ? addCardTransition : null

                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0.0; duration: 1 }
                }

                move: Transition {
                    NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                }

                moveDisplaced: Transition {
                    NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
                }

                displaced: Transition {
                    NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
                }

                // --- App Grouping Header ---
                section.property: window.groupByApp ? "appName" : ""
                section.criteria: ViewSection.FullString
                section.delegate: Item {
                    id: secDelegate
                    width: notifListView.rowWidth
                    height: window.s(30)
                    visible: window.groupByApp
                    clip: true

                    Item {
                        id: secInner
                        width: parent.width
                        height: parent.height
                        transformOrigin: Item.Center

                        property bool groupHasUnseen: NotificationService.getGroupUnseenCount(section) > 0

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: window.s(2)
                            anchors.bottomMargin: window.s(4)
                            color: groupHeaderMa.containsMouse ? window.cardBgHover : "transparent"
                            radius: window.s(6)
                            border.width: groupHeaderMa.containsMouse ? 1 : 0
                            border.color: window.hairline
                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: window.s(6)
                                anchors.rightMargin: window.s(4)
                                spacing: window.s(6)

                                MouseArea {
                                    id: groupHeaderMa
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.toggleGroup(section)

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: window.s(6)

                                        Text {
                                            font.family: "SF Pro "
                                            font.pixelSize: window.s(11)
                                            color: secInner.groupHasUnseen ? window.mauve : window.overlay1
                                            text: window.isCollapsed(section) ? "󰅂" : "󰅀"
                                            Behavior on color { ColorAnimation { duration: 160 } }
                                        }

                                        Text {
                                            text: section.toUpperCase()
                                            font.family: "SF Pro Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: window.s(10)
                                            font.letterSpacing: 0.8
                                            color: secInner.groupHasUnseen ? window.mauve : window.subtext0
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: parent.width - window.s(56)
                                            Behavior on color { ColorAnimation { duration: 160 } }
                                        }

                                        Rectangle {
                                            property int grpCount: {
                                                let _d = window.notifModel ? window.notifModel.count : 0;
                                                return window.getGroupCount(section);
                                            }
                                            visible: grpCount > 0
                                            Layout.preferredHeight: window.s(16)
                                            Layout.preferredWidth: Math.max(window.s(18), grpCountText.implicitWidth + window.s(8))
                                            radius: window.s(4)
                                            color: secInner.groupHasUnseen ? Qt.alpha(window.mauve, 0.2) : Qt.alpha(window.surface1, 0.65)
                                            border.width: 1
                                            border.color: secInner.groupHasUnseen ? Qt.alpha(window.mauve, 0.4) : window.hairline
                                            Behavior on color { ColorAnimation { duration: 160 } }

                                            Text {
                                                id: grpCountText
                                                anchors.centerIn: parent
                                                text: parent.grpCount
                                                font.family: "SF Compact Text"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(9)
                                                color: secInner.groupHasUnseen ? window.mauve : window.subtext0
                                                Behavior on color { ColorAnimation { duration: 160 } }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }
                                    }
                                }

                                // Group Clear Button
                                Rectangle {
                                    Layout.preferredWidth: window.s(20)
                                    Layout.preferredHeight: window.s(20)
                                    radius: window.s(5)
                                    color: grpClearMa.containsMouse ? Qt.alpha(window.red, 0.18) : "transparent"
                                    scale: grpClearMa.pressed ? 0.88 : 1.0
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "SF Pro "
                                        font.pixelSize: window.s(10)
                                        color: grpClearMa.containsMouse ? window.red : window.overlay0
                                        text: "󰅖"
                                    }

                                    MouseArea {
                                        id: grpClearMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: secDismissAnim.start()
                                    }
                                }
                            }
                        }

                        SequentialAnimation {
                            id: secDismissAnim
                            ParallelAnimation {
                                NumberAnimation { target: secInner; property: "opacity"; to: 0.0; duration: 150; easing.type: Easing.InQuad }
                                NumberAnimation { target: secInner; property: "scale"; to: 0.94; duration: 150; easing.type: Easing.InQuad }
                                NumberAnimation { target: secInner; property: "x"; to: notifListView.width * 0.15; duration: 150; easing.type: Easing.InQuad }
                            }
                            ScriptAction {
                                script: window.clearGroup(section)
                            }
                        }
                    }
                }

                // --- Individual Notification Card Delegate ---
                delegate: Item {
                    id: delegateWrapper
                    width: notifListView.rowWidth
                    z: ListView.view ? (ListView.view.count - index) : 0
                    property bool isHidden: window.groupByApp && window.isCollapsed(model.appName)
                    property bool isDismissing: false
                    property bool isActivating: false

                    height: isHidden ? 0 : cardRect.height + window.s(7)
                    opacity: isHidden ? 0.0 : 1.0
                    visible: height > 0
                    clip: true

                    Behavior on height {
                        enabled: window.isInitialLoadComplete && !delegateWrapper.isDismissing
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        enabled: window.isInitialLoadComplete && !delegateWrapper.isDismissing
                        NumberAnimation { duration: 160; easing.type: Easing.OutQuad }
                    }

                    property int notifUid: model.uid
                    property string notifAppName: model.appName || "System"
                    property string notifDesktopEntry: model.desktopEntry || ""
                    property int notifSenderPid: model.senderPid || 0
                    property string notifSummary: model.summary || ""

                    property var realNotif: window.liveNotifs ? window.liveNotifs[model.uid] : null

                    function removeThisNotif() {
                        NotificationService.removeHistory(delegateWrapper.notifUid);
                    }

                    property var actionArray: {
                        try {
                            return model.actionsJson ? JSON.parse(model.actionsJson) : [];
                        } catch (e) {
                            return [];
                        }
                    }

                    SequentialAnimation {
                        id: dismissItemAnim
                        ParallelAnimation {
                            NumberAnimation { target: cardRect; property: "opacity"; to: 0.0; duration: 140; easing.type: Easing.InQuad }
                            NumberAnimation { target: cardRect; property: "scale"; to: 0.92; duration: 140; easing.type: Easing.InQuad }
                            NumberAnimation { target: cardRect; property: "x"; to: notifListView.width * 0.18; duration: 140; easing.type: Easing.InQuad }
                        }
                        ScriptAction {
                            script: delegateWrapper.removeThisNotif()
                        }
                    }

                    function startDismissItem() {
                        if (delegateWrapper.isDismissing || delegateWrapper.isActivating) return;
                        delegateWrapper.isDismissing = true;
                        dismissItemAnim.start();
                    }

                    SequentialAnimation {
                        id: activateAnim
                        ParallelAnimation {
                            NumberAnimation { target: cardRect; property: "scale"; to: 0.96; duration: 75; easing.type: Easing.OutQuad }
                            NumberAnimation { target: clickFlash; property: "opacity"; from: 0.0; to: 0.22; duration: 75; easing.type: Easing.OutQuad }
                        }
                        ParallelAnimation {
                            NumberAnimation { target: cardRect; property: "x"; to: notifListView.width * 0.20; duration: 115; easing.type: Easing.InCubic }
                            NumberAnimation { target: cardRect; property: "opacity"; to: 0.0; duration: 115; easing.type: Easing.InCubic }
                            NumberAnimation { target: cardRect; property: "scale"; to: 0.92; duration: 115; easing.type: Easing.InCubic }
                            NumberAnimation { target: clickFlash; property: "opacity"; to: 0.0; duration: 115; easing.type: Easing.InCubic }
                        }
                        ScriptAction {
                            script: {
                                if (delegateWrapper.realNotif && delegateWrapper.realNotif.actions) {
                                    for (var i = 0; i < delegateWrapper.realNotif.actions.length; i++) {
                                        if (delegateWrapper.realNotif.actions[i].identifier === "default") {
                                            delegateWrapper.realNotif.actions[i].invoke();
                                            break;
                                        }
                                    }
                                }

                                window.focusApp(model.appName, model.desktopEntry, model.senderPid || 0, model.summary || "");
                                delegateWrapper.removeThisNotif();
                            }
                        }
                    }

                    Rectangle {
                        id: cardRect
                        anchors.top: parent.top
                        width: parent.width
                        height: cardOuterRow.implicitHeight + window.s(20)
                        radius: window.s(10)
                        transformOrigin: Item.Center
                        scale: (delegateWrapper.isActivating || delegateWrapper.isDismissing) ? 0.96 : (cardMa.pressed ? 0.985 : 1.0)
                        color: cardMa.containsMouse ? window.cardBgHover : window.cardBg
                        border.color: model.urgency === 2
                            ? Qt.alpha(window.red, 0.65)
                            : (!model.seen
                                ? Qt.alpha(window.mauve, cardMa.containsMouse ? 0.55 : 0.32)
                                : (cardMa.containsMouse ? window.hairlineStrong : window.hairline))
                        border.width: 1
                        clip: true

                        Behavior on scale {
                            enabled: !activateAnim.running && !dismissItemAnim.running
                            NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                        }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 180 } }

                        // Left Status Accent Strip (Critical or Unread)
                        Rectangle {
                            visible: model.urgency === 2 || !model.seen
                            anchors.left: parent.left
                            anchors.leftMargin: window.s(3)
                            anchors.top: parent.top
                            anchors.topMargin: window.s(9)
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: window.s(9)
                            width: window.s(2.5)
                            radius: width / 2
                            color: model.urgency === 2 ? window.red : window.mauve
                        }

                        // Subtle Accent Flash Overlay on Click
                        Rectangle {
                            id: clickFlash
                            anchors.fill: parent
                            radius: window.s(10)
                            color: window.mauve
                            opacity: 0.0
                        }

                        // Main Card Interaction (Click & Middle Click)
                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor

                            onClicked: (mouse) => {
                                if (delegateWrapper.isActivating || delegateWrapper.isDismissing) return;
                                if (mouse.button === Qt.MiddleButton) {
                                    delegateWrapper.startDismissItem();
                                    return;
                                }

                                delegateWrapper.isActivating = true;
                                activateAnim.start();
                            }
                        }

                        RowLayout {
                            id: cardOuterRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: window.s(10)
                            anchors.leftMargin: (model.urgency === 2 || !model.seen) ? window.s(12) : window.s(10)
                            anchors.rightMargin: window.s(10)
                            spacing: window.s(10)

                            // Left App Icon Badge (Always provides a crisp visual anchor)
                            Rectangle {
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: window.s(32)
                                Layout.preferredHeight: window.s(32)
                                radius: window.s(8)
                                color: model.urgency === 2
                                    ? Qt.alpha(window.red, 0.16)
                                    : Qt.alpha(window.crust, 0.55)
                                border.width: 1
                                border.color: model.urgency === 2
                                    ? Qt.alpha(window.red, 0.45)
                                    : window.hairline

                                Image {
                                    id: appIconImg
                                    anchors.centerIn: parent
                                    width: window.s(20)
                                    height: window.s(20)
                                    visible: model.iconPath !== undefined && model.iconPath !== "" && status === Image.Ready
                                    source: model.iconPath ? (model.iconPath.startsWith("/") ? "file://" + model.iconPath : "image://icon/" + model.iconPath) : ""
                                    sourceSize: Qt.size(48, 48)
                                    asynchronous: true
                                    cache: true
                                    mipmap: true
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !appIconImg.visible
                                    font.family: "SF Pro "
                                    font.pixelSize: window.s(14)
                                    color: model.urgency === 2 ? window.red : (!model.seen ? window.mauve : window.overlay1)
                                    text: model.urgency === 2 ? "󰀦" : "󰂚"
                                }
                            }

                            // Right Content Column
                            ColumnLayout {
                                id: colLayout
                                Layout.fillWidth: true
                                spacing: window.s(3)

                                // Meta Header Row: AppName, Timestamp, Dismiss
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: window.s(6)

                                    Text {
                                        text: (model.appName || "System").toUpperCase()
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(9.5)
                                        font.letterSpacing: 0.6
                                        color: model.urgency === 2 ? window.red : window.subtext0
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: cardRect.width * 0.42
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: window.formatTime(model.timestamp)
                                        font.family: "SF Compact Text"
                                        font.pixelSize: window.s(9.5)
                                        color: window.overlay1
                                        visible: model.timestamp !== undefined && model.timestamp > 0
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: window.s(18)
                                        Layout.preferredHeight: window.s(18)
                                        radius: window.s(5)
                                        color: itemDismissMa.containsMouse ? Qt.alpha(window.red, 0.2) : "transparent"
                                        scale: itemDismissMa.pressed ? 0.88 : 1.0
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: "SF Pro "
                                            font.pixelSize: window.s(9.5)
                                            color: itemDismissMa.containsMouse ? window.red : window.overlay0
                                            text: "󰅖"
                                        }

                                        MouseArea {
                                            id: itemDismissMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: delegateWrapper.startDismissItem()
                                        }
                                    }
                                }

                                // Summary Title
                                Text {
                                    text: model.summary || "Notification"
                                    font.family: "SF Pro Display"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(12.5)
                                    color: window.text
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    textFormat: Text.StyledText
                                }

                                // Body Text with Hyperlink support
                                Text {
                                    text: model.body || ""
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Normal
                                    font.pixelSize: window.s(11.5)
                                    lineHeight: 1.22
                                    color: window.subtext0
                                    linkColor: window.blue
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    visible: text !== ""
                                    textFormat: Text.StyledText
                                    onLinkActivated: (link) => Quickshell.execDetached(["xdg-open", link])
                                }

                                // Optional Image Preview Thumbnail
                                Rectangle {
                                    visible: previewImg.source.toString() !== "" && previewImg.status !== Image.Null && previewImg.status !== Image.Error
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: visible ? window.s(120) : 0
                                    Layout.topMargin: visible ? window.s(3) : 0
                                    radius: window.s(7)
                                    color: Qt.alpha(window.crust, 0.45)
                                    border.width: 1
                                    border.color: window.hairline
                                    clip: true

                                    Image {
                                        id: previewImg
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        source: {
                                            if (!model.imagePath) return "";
                                            var p = model.imagePath;
                                            if (p.startsWith("/") || p.startsWith("file://") || p.startsWith("http://") || p.startsWith("https://")) {
                                                return p.startsWith("/") ? "file://" + p : p;
                                            }
                                            return "";
                                        }
                                        sourceSize: Qt.size(480, 180)
                                        asynchronous: true
                                        cache: true
                                        fillMode: Image.PreserveAspectCrop
                                        opacity: status === Image.Ready ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 120 } }
                                    }
                                }

                                // Action Buttons Dock
                                Flow {
                                    id: actionsFlow
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: childrenRect.height
                                    Layout.topMargin: delegateWrapper.actionArray.length > 0 ? window.s(4) : 0
                                    spacing: window.s(6)
                                    visible: delegateWrapper.actionArray.length > 0

                                    Repeater {
                                        model: delegateWrapper.actionArray
                                        delegate: Rectangle {
                                            width: Math.min(implicitBtnWidth, colLayout.width)
                                            height: window.s(24)
                                            radius: window.s(6)
                                            scale: btnMa.pressed ? 0.95 : 1.0

                                            property real implicitBtnWidth: btnText.implicitWidth + window.s(16)
                                            property bool isPrimary: index === 0

                                            color: isPrimary
                                                ? (btnMa.containsMouse ? Qt.alpha(window.mauve, 0.30) : Qt.alpha(window.mauve, 0.16))
                                                : (btnMa.containsMouse ? Qt.alpha(window.surface2, 0.7) : Qt.alpha(window.crust, 0.48))
                                            border.color: isPrimary
                                                ? Qt.alpha(window.mauve, btnMa.containsMouse ? 0.7 : 0.42)
                                                : (btnMa.containsMouse ? window.hairlineStrong : window.hairline)
                                            border.width: 1
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Behavior on border.color { ColorAnimation { duration: 140 } }
                                            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                            Text {
                                                id: btnText
                                                anchors.centerIn: parent
                                                text: modelData.text || "Action"
                                                font.family: "SF Pro Text"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(10.5)
                                                color: isPrimary ? window.mauve : window.text
                                                elide: Text.ElideRight
                                                width: parent.width - window.s(10)
                                                horizontalAlignment: Text.AlignHCenter
                                            }

                                            MouseArea {
                                                id: btnMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor

                                                onClicked: {
                                                    let actId = modelData.id !== undefined ? modelData.id : (modelData.identifier !== undefined ? modelData.identifier : "");
                                                    NotificationService.invokeAction(delegateWrapper.notifUid, actId);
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
