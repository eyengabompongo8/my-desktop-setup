import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"
import "FuzzySearch.js" as Fuzzy

Item {
    id: window
    focus: true

    Scaler { id: scaler; currentWidth: Screen.width }
    function s(val) { return scaler.s(val); }

    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color subtext1: _theme.subtext1 || "#a6adc8"
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2
    readonly property color overlay0: _theme.overlay0 || "#6c7086"
    readonly property color overlay1: _theme.overlay1 || "#7f849c"
    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color blue: _theme.blue || "#89b4fa"

    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & DATA (UNCHANGED)
    // -------------------------------------------------------------------------
    property var allWindows: []
    property int currentActiveWsId: 1

    ListModel {
        id: filteredModel
    }

    readonly property var iconOverrides: ({
        "zen": "zen-browser",
        "code": "com.visualstudio.code",
        "code-oss": "com.visualstudio.code.oss",
        "obs": "com.obsproject.Studio",
        "kitty": "kitty",
        "alacritty": "Alacritty",
        "discord": "discord",
        "spotify": "spotify",
        "nautilus": "org.gnome.Nautilus"
    })

    function resolveIcon(cls) {
        if (!cls) return "application-x-executable";
        let raw = cls.toString().trim();
        let key = raw.toLowerCase();
        if (iconOverrides[key]) return iconOverrides[key];

        if (typeof DesktopEntries !== "undefined") {
            let entry = DesktopEntries.heuristicLookup(raw) || DesktopEntries.byId(raw) || DesktopEntries.byId(key);
            if (entry && entry.icon) return entry.icon;

            if (DesktopEntries.applications && DesktopEntries.applications.values) {
                let apps = DesktopEntries.applications.values;
                for (let i = 0; i < apps.length; i++) {
                    let app = apps[i];
                    if (app && app.startupClass && app.startupClass.toLowerCase() === key) {
                        if (app.icon) return app.icon;
                    }
                }
            }
        }

        if (key.indexOf(".") !== -1) {
            let parts = key.split(".");
            let last = parts[parts.length - 1];
            if (iconOverrides[last]) return iconOverrides[last];
            if (typeof DesktopEntries !== "undefined") {
                let entry = DesktopEntries.heuristicLookup(last) || DesktopEntries.byId(last);
                if (entry && entry.icon) return entry.icon;
            }
            if (last && last.length > 2) return last;
        }

        return key;
    }

    function refreshWindows() {
        if (typeof Hyprland === "undefined") return;

        let activeWs = 1;
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) {
            activeWs = Hyprland.focusedWorkspace.id;
        } else if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace && Hyprland.focusedMonitor.activeWorkspace.id) {
            activeWs = Hyprland.focusedMonitor.activeWorkspace.id;
        }
        window.currentActiveWsId = activeWs;

        let toplevels = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        let list = [];

        for (let i = 0; i < toplevels.length; i++) {
            let t = toplevels[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false || ipc.hidden === true) continue;

            let wsId = (t.workspace && t.workspace.id !== undefined) ? t.workspace.id : (ipc.workspace ? ipc.workspace.id : 1);
            let wsName = (t.workspace && t.workspace.name) ? t.workspace.name : (ipc.workspace ? ipc.workspace.name : wsId.toString());

            let rawAddr = (ipc && ipc.address) ? ipc.address : (t && t.address ? t.address : "");
            let addr = "";
            if (typeof rawAddr === "number") {
                addr = "0x" + rawAddr.toString(16);
            } else if (typeof rawAddr === "string" && rawAddr.length > 0) {
                addr = (rawAddr.startsWith("0x") || rawAddr.startsWith("0X")) ? rawAddr : ("0x" + rawAddr);
            }

            let cls = ipc["class"] || ipc["initialClass"] || t.appId || "Window";
            let title = t.title || ipc.title || cls;
            let icon = resolveIcon(cls);
            let focusHistory = (ipc.focusHistoryID !== undefined) ? ipc.focusHistoryID : 99;

            list.push({
                address: addr,
                className: cls,
                title: title,
                icon: icon,
                workspaceId: wsId,
                workspaceName: wsName,
                isCurrentWs: (wsId === activeWs),
                focusHistory: focusHistory
            });
        }

        list.sort(function(a, b) {
            return a.focusHistory - b.focusHistory;
        });

        window.allWindows = list;
        filterWindows(searchInput.text);
    }

    function filterWindows(query) {
        let q = (query || "").trim();
        let scored = [];
        let highlightColor = window.mauve.toString();

        for (let i = 0; i < window.allWindows.length; i++) {
            let win = window.allWindows[i];
            let res = Fuzzy.scoreWindow(q, win, i);
            if (res.matched) {
                let dispClass = Fuzzy.highlightText(win.className, res.classIndices, highlightColor);
                let dispTitle = Fuzzy.highlightText(win.title, res.titleIndices, highlightColor);

                scored.push({
                    item: win,
                    score: res.score,
                    displayClass: dispClass,
                    displayTitle: dispTitle
                });
            }
        }

        scored.sort(function(a, b) {
            return b.score - a.score;
        });

        filteredModel.clear();
        for (let i = 0; i < scored.length; i++) {
            let s = scored[i];
            filteredModel.append({
                address: s.item.address,
                className: s.item.className,
                title: s.item.title,
                displayClass: s.displayClass,
                displayTitle: s.displayTitle,
                icon: s.item.icon,
                workspaceId: s.item.workspaceId,
                workspaceName: s.item.workspaceName,
                isCurrentWs: s.item.isCurrentWs
            });
        }

        if (filteredModel.count > 0) {
            windowList.currentIndex = 0;
            windowList.positionViewAtBeginning();
        } else {
            windowList.currentIndex = -1;
        }
    }

    function focusSelectedWindow() {
        if (windowList.currentIndex < 0 || windowList.currentIndex >= filteredModel.count) return;
        let item = filteredModel.get(windowList.currentIndex);
        if (!item || !item.address) return;

        Quickshell.execDetached(["bash", "-c", "hyprctl dispatch \"hl.dsp.focus({ window = 'address:" + item.address + "' })\""]);
        closePicker();
    }

    function closePicker() {
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
    }

    Connections {
        target: Hyprland || null
        function onRawEvent(event) {
            if (!event || !window.visible) return;
            let ev = event.name;
            if (ev === "openwindow" || ev === "closewindow" || ev === "movewindow" || ev === "changefloatingmode") {
                window.refreshWindows();
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 40
        running: true
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    Component.onCompleted: {
        window.refreshWindows();
        focusTimer.restart();
    }

    Connections {
        target: window
        function onVisibleChanged() {
            if (window.visible) {
                searchInput.text = "";
                window.refreshWindows();
                focusTimer.restart();
                introPhaseAnim.restart();
            }
        }
    }

    // --- CRISP ENTRANCE ---
    property real introPhase: 0
    NumberAnimation on introPhase {
        id: introPhaseAnim
        from: 0
        to: 1
        duration: 220
        easing.type: Easing.OutCubic
        running: true
    }

    // -------------------------------------------------------------------------
    // UI LAYOUT
    // -------------------------------------------------------------------------
    Rectangle {
        id: mainCard
        width: parent.width

        readonly property real searchHeight: window.s(54)
        readonly property real footerHeight: window.s(28)
        readonly property real itemHeight: window.s(50)
        readonly property real listSpacing: window.s(4)
        readonly property real maxListHeight: (7 * itemHeight) + (6 * listSpacing)
        readonly property real emptyHeight: window.s(76)

        readonly property real targetListHeight: filteredModel.count === 0
            ? emptyHeight
            : Math.min((filteredModel.count * itemHeight) + ((filteredModel.count - 1) * listSpacing), maxListHeight)
        readonly property real targetMargins: window.s(16)

        property real animatedListHeight: targetListHeight
        Behavior on animatedListHeight {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }

        height: Math.min(parent.height, searchHeight + 1 + targetMargins + animatedListHeight + 1 + footerHeight)
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        radius: window.s(14)
        color: window.base
        border.color: window.hairlineStrong
        border.width: 1
        clip: true

        transform: Translate { y: (window.introPhase - 1) * window.s(12) }
        opacity: window.introPhase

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
                GradientStop { position: 0.15; color: window.blue }
                GradientStop { position: 0.85; color: Qt.alpha(window.mauve, 0.50) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // 1. SEARCH HEADER
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: mainCard.searchHeight
                Layout.maximumHeight: mainCard.searchHeight
                color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(16)
                    anchors.rightMargin: window.s(14)
                    spacing: window.s(11)

                    Text {
                        text: "󰍉"
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(17)
                        color: searchInput.activeFocus ? window.mauve : window.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    TextField {
                        id: searchInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        background: Item {}
                        color: window.text
                        selectionColor: Qt.alpha(window.mauve, 0.35)
                        selectedTextColor: window.text
                        font.family: "SF Pro Display"
                        font.weight: Font.Medium
                        font.pixelSize: window.s(15)
                        placeholderText: "Search windows..."
                        placeholderTextColor: window.overlay1
                        verticalAlignment: TextInput.AlignVCenter
                        focus: true

                        onTextChanged: window.filterWindows(text)

                        Keys.onDownPressed: (event) => {
                            if (windowList.currentIndex < filteredModel.count - 1) {
                                windowList.currentIndex++;
                            }
                            event.accepted = true;
                        }
                        Keys.onUpPressed: (event) => {
                            if (windowList.currentIndex > 0) {
                                windowList.currentIndex--;
                            }
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: (event) => {
                            window.focusSelectedWindow();
                            event.accepted = true;
                        }
                        Keys.onEnterPressed: (event) => {
                            window.focusSelectedWindow();
                            event.accepted = true;
                        }
                        Keys.onEscapePressed: (event) => {
                            window.closePicker();
                            event.accepted = true;
                        }
                        Keys.onPressed: (event) => {
                            if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_J || event.key === Qt.Key_N)) {
                                if (windowList.currentIndex < filteredModel.count - 1) windowList.currentIndex++;
                                event.accepted = true;
                            } else if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_K || event.key === Qt.Key_P)) {
                                if (windowList.currentIndex > 0) windowList.currentIndex--;
                                event.accepted = true;
                            }
                        }
                    }

                    // Clear query button
                    Rectangle {
                        visible: searchInput.text.length > 0
                        Layout.preferredWidth: window.s(22)
                        Layout.preferredHeight: window.s(22)
                        radius: window.s(6)
                        color: clearMa.containsMouse ? window.cardBgHover : Qt.alpha(window.text, 0.06)

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(12)
                            color: clearMa.containsMouse ? window.text : window.subtext0
                        }

                        MouseArea {
                            id: clearMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }

                    // Matches Count Pill
                    Rectangle {
                        Layout.preferredHeight: window.s(22)
                        Layout.preferredWidth: countText.implicitWidth + window.s(12)
                        radius: window.s(6)
                        color: Qt.alpha(window.crust, 0.45)
                        border.color: window.hairline
                        border.width: 1

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: (windowList.currentIndex >= 0 ? (windowList.currentIndex + 1) : 0) + "/" + filteredModel.count
                            font.family: "SF Mono"
                            font.pixelSize: window.s(10)
                            font.weight: Font.DemiBold
                            color: filteredModel.count > 0 ? window.subtext0 : window.overlay0
                        }
                    }
                }
            }

            // Hairline Separator
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: window.hairline
            }

            // =================================================================
            // 2. RESULTS LIST
            // =================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: mainCard.targetMargins / 2
                Layout.bottomMargin: mainCard.targetMargins / 2
                Layout.leftMargin: window.s(10)
                Layout.rightMargin: window.s(6)
                clip: true

                // Empty State
                RowLayout {
                    anchors.centerIn: parent
                    spacing: window.s(8)
                    visible: filteredModel.count === 0

                    Text {
                        text: "󰍉"
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(16)
                        color: window.overlay0
                    }
                    Text {
                        text: "No matching windows"
                        font.family: "SF Pro Text"
                        font.pixelSize: window.s(13)
                        font.weight: Font.Medium
                        color: window.subtext0
                    }
                }

                ListView {
                    id: windowList
                    anchors.fill: parent
                    model: filteredModel
                    spacing: mainCard.listSpacing
                    currentIndex: 0
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    highlightFollowsCurrentItem: false

                    onCurrentIndexChanged: {
                        if (currentIndex >= 0) {
                            positionViewAtIndex(currentIndex, ListView.Contain);
                        }
                    }

                    ScrollBar.vertical: ScrollBar {
                        id: vScrollBar
                        policy: windowList.contentHeight > windowList.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                        width: window.s(6)
                        topPadding: window.s(2)
                        bottomPadding: window.s(2)
                        background: Item {}
                        contentItem: Rectangle {
                            implicitWidth: window.s(4)
                            radius: window.s(2)
                            color: vScrollBar.pressed || vScrollBar.hovered ? window.mauve : window.overlay1
                            opacity: vScrollBar.pressed ? 0.95 : (vScrollBar.hovered ? 0.75 : 0.40)
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }
                    }

                    readonly property real rowWidth: windowList.width - (vScrollBar.visible ? window.s(10) : window.s(4))

                    // Crisp Sliding Selection Highlight
                    highlight: Item {
                        z: 0

                        Rectangle {
                            x: 0
                            width: windowList.rowWidth
                            y: windowList.currentItem ? windowList.currentItem.y : 0
                            height: windowList.currentItem ? windowList.currentItem.height : mainCard.itemHeight
                            radius: window.s(10)
                            color: Qt.alpha(window.mauve, 0.14)
                            border.width: 1
                            border.color: Qt.alpha(window.mauve, 0.50)
                            opacity: windowList.count > 0 && windowList.currentIndex >= 0 ? 1.0 : 0.0

                            Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 140 } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: window.s(9)
                                anchors.bottomMargin: window.s(9)
                                width: window.s(3)
                                radius: window.s(2)
                                color: window.mauve
                            }
                        }
                    }

                    delegate: Item {
                        id: rowDelegate
                        width: windowList.rowWidth
                        height: mainCard.itemHeight
                        z: 1

                        readonly property bool isCurrent: index === windowList.currentIndex

                        Rectangle {
                            anchors.fill: parent
                            radius: window.s(10)
                            color: window.cardBgHover
                            opacity: rowMa.containsMouse && !rowDelegate.isCurrent ? 0.55 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: window.s(12)
                            anchors.rightMargin: window.s(12)
                            spacing: window.s(12)

                            // Clean Icon Container
                            Rectangle {
                                Layout.preferredWidth: window.s(32)
                                Layout.preferredHeight: window.s(32)
                                radius: window.s(8)
                                color: rowDelegate.isCurrent ? Qt.alpha(window.crust, 0.55) : Qt.alpha(window.text, 0.05)
                                border.width: 1
                                border.color: rowDelegate.isCurrent ? Qt.alpha(window.mauve, 0.35) : window.hairline
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                Image {
                                    anchors.centerIn: parent
                                    width: window.s(22)
                                    height: window.s(22)
                                    source: model.icon.startsWith("/") ? "file://" + model.icon : "image://icon/" + model.icon
                                    sourceSize: Qt.size(48, 48)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                    mipmap: true
                                }
                            }

                            // Class Name & Title
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: window.s(1)

                                Text {
                                    Layout.fillWidth: true
                                    text: model.displayClass
                                    textFormat: Text.RichText
                                    font.family: "SF Pro Text"
                                    font.pixelSize: window.s(13)
                                    font.weight: rowDelegate.isCurrent ? Font.Bold : Font.Medium
                                    color: window.text
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: model.displayTitle
                                    textFormat: Text.RichText
                                    font.family: "SF Pro Text"
                                    font.pixelSize: window.s(10)
                                    color: rowDelegate.isCurrent ? window.subtext0 : window.overlay1
                                    elide: Text.ElideRight
                                }
                            }

                            // Workspace Badge
                            Rectangle {
                                Layout.preferredHeight: window.s(20)
                                Layout.preferredWidth: wsBadgeText.implicitWidth + window.s(12)
                                radius: window.s(5)
                                color: model.isCurrentWs
                                    ? Qt.alpha(window.blue, 0.20)
                                    : Qt.alpha(window.crust, 0.45)
                                border.color: model.isCurrentWs
                                    ? Qt.alpha(window.blue, 0.50)
                                    : window.hairline
                                border.width: 1

                                Text {
                                    id: wsBadgeText
                                    anchors.centerIn: parent
                                    text: "WS " + model.workspaceId
                                    font.family: "SF Mono"
                                    font.pixelSize: window.s(9)
                                    font.weight: Font.Bold
                                    color: model.isCurrentWs ? window.blue : window.subtext0
                                }
                            }
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                windowList.currentIndex = index;
                                window.focusSelectedWindow();
                            }
                        }
                    }
                }
            }

            // Footer Hairline Separator
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: window.hairline
            }

            // =================================================================
            // 3. COMPACT KEYBIND FOOTER
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: mainCard.footerHeight
                Layout.maximumHeight: mainCard.footerHeight
                color: Qt.alpha(window.crust, 0.30)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(14)
                    anchors.rightMargin: window.s(14)
                    spacing: window.s(14)

                    Text {
                        font.family: "SF Mono"
                        font.pixelSize: window.s(9)
                        color: window.overlay1
                        text: "↑↓ / C-j k  Navigate"
                    }

                    Text {
                        font.family: "SF Mono"
                        font.pixelSize: window.s(9)
                        color: window.overlay1
                        text: "↵  Focus"
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        font.family: "SF Mono"
                        font.pixelSize: window.s(9)
                        color: window.overlay1
                        text: "Esc  Close"
                    }
                }
            }
        }
    }
}
