import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "AppFuzzySearch.js" as Fuzzy

Item {
    id: window
    focus: true

    // --- Responsive Scaling Logic ---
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
    readonly property color overlay1: _theme.overlay1
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2

    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color pink: _theme.pink
    readonly property color red: _theme.red
    readonly property color maroon: _theme.maroon
    readonly property color peach: _theme.peach
    readonly property color yellow: _theme.yellow
    readonly property color green: _theme.green
    readonly property color teal: _theme.teal
    readonly property color sapphire: _theme.sapphire
    readonly property color blue: _theme.blue

    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & FUZZY SEARCH LOGIC
    // -------------------------------------------------------------------------
    property var allApps: []
    property string currentQuery: ""

    Process {
        id: appFetcher
        running: true
        command: ["bash", "-c", "python3 " + Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/applauncher/app_fetcher.py"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0) {
                        window.allApps = JSON.parse(this.text);
                        filterApps(searchInput.text);
                    }
                } catch (e) {
                    console.log("Error parsing apps list:", e);
                }
            }
        }
    }

    ListModel {
        id: appModel
    }

    function filterApps(query) {
        window.currentQuery = query || "";
        let trimmed = window.currentQuery.trim();
        let scored = [];

        for (let i = 0; i < allApps.length; i++) {
            let app = allApps[i];
            let res = Fuzzy.scoreApp(trimmed, app);
            if (res.matched) {
                let sub = app.genericName || app.binary || "";
                scored.push({
                    name: app.name,
                    exec: app.exec,
                    icon: app.icon,
                    subtitle: sub,
                    nameIndicesJson: JSON.stringify(res.nameIndices),
                    subIndicesJson: JSON.stringify(res.subIndices),
                    score: res.score
                });
            }
        }

        if (trimmed.length > 0) {
            scored.sort(function(a, b) {
                if (b.score !== a.score) return b.score - a.score;
                return a.name.localeCompare(b.name);
            });
        }

        appModel.clear();
        for (let i = 0; i < scored.length; i++) {
            appModel.append(scored[i]);
        }

        if (appModel.count > 0) {
            appList.currentIndex = 0;
            appList.positionViewAtBeginning();
        } else {
            appList.currentIndex = -1;
        }
    }

    function moveSelection(delta) {
        if (appModel.count === 0) return;
        let next = appList.currentIndex + delta;
        if (next < 0) next = appModel.count - 1;
        else if (next >= appModel.count) next = 0;
        appList.currentIndex = next;
    }

    function launchApp(execStr) {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exec_cmd('" + execStr + "')"]);
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
    }

    function closeLauncher() {
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
    }

    // --- FOCUS MANAGEMENT ---
    Timer {
        id: focusTimer
        interval: 40
        running: true
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    Connections {
        target: window
        function onVisibleChanged() {
            if (window.visible) {
                focusTimer.restart();
                introPhaseAnim.restart();
            } else {
                if (searchInput.text !== "") {
                    searchInput.text = "";
                }
            }
        }
    }

    Keys.onEscapePressed: (event) => {
        window.closeLauncher();
        event.accepted = true;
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
        id: mainBg
        width: parent.width

        readonly property real searchHeight: window.s(54)
        readonly property real footerHeight: window.s(28)
        readonly property real itemHeight: window.s(48)
        readonly property real listSpacing: window.s(4)
        readonly property real maxListHeight: (8 * itemHeight) + (7 * listSpacing)
        readonly property real emptyHeight: window.s(76)

        readonly property real targetListHeight: {
            if (appModel.count === 0) return window.currentQuery.trim().length > 0 ? emptyHeight : 0;
            return Math.min((appModel.count * itemHeight) + ((appModel.count - 1) * listSpacing), maxListHeight);
        }
        readonly property real targetMargins: targetListHeight > 0 ? window.s(16) : 0

        property real animatedListHeight: targetListHeight
        property real animatedMargins: targetMargins

        Behavior on animatedListHeight {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
        Behavior on animatedMargins {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        height: searchHeight + 1 + animatedMargins + animatedListHeight + 1 + footerHeight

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
                GradientStop { position: 0.15; color: window.mauve }
                GradientStop { position: 0.85; color: Qt.alpha(window.blue, 0.45) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // 1. SEARCH BAR
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: mainBg.searchHeight
                Layout.maximumHeight: mainBg.searchHeight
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

                        placeholderText: "Search applications..."
                        placeholderTextColor: window.overlay1

                        verticalAlignment: TextInput.AlignVCenter
                        focus: true

                        onTextChanged: filterApps(text)

                        Keys.onPressed: (event) => {
                            if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_J || event.key === Qt.Key_N)) {
                                window.moveSelection(1);
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_K || event.key === Qt.Key_P)) {
                                window.moveSelection(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab) {
                                window.moveSelection(1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab) {
                                window.moveSelection(-1);
                                event.accepted = true;
                            }
                        }

                        Keys.onDownPressed: (event) => {
                            window.moveSelection(1);
                            event.accepted = true;
                        }
                        Keys.onUpPressed: (event) => {
                            window.moveSelection(-1);
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: (event) => {
                            if (appList.currentIndex >= 0 && appList.currentIndex < appModel.count) {
                                launchApp(appModel.get(appList.currentIndex).exec);
                            }
                            event.accepted = true;
                        }
                        Keys.onEscapePressed: (event) => {
                            window.closeLauncher();
                            event.accepted = true;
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

                    // Match Counter Pill
                    Rectangle {
                        Layout.preferredHeight: window.s(22)
                        Layout.preferredWidth: countTxt.implicitWidth + window.s(12)
                        radius: window.s(6)
                        color: Qt.alpha(window.crust, 0.45)
                        border.width: 1
                        border.color: window.hairline

                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            font.family: "SF Mono"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(10)
                            color: window.subtext0
                            text: window.currentQuery.trim().length > 0
                                ? (appModel.count + "/" + window.allApps.length)
                                : window.allApps.length.toString()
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
            // 2. APPLICATION LIST
            // =================================================================
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: mainBg.animatedListHeight
                Layout.topMargin: mainBg.animatedMargins / 2
                Layout.bottomMargin: mainBg.animatedMargins / 2
                Layout.leftMargin: window.s(10)
                Layout.rightMargin: window.s(6)
                clip: true

                // Empty State
                RowLayout {
                    anchors.centerIn: parent
                    spacing: window.s(8)
                    visible: appModel.count === 0 && window.currentQuery.trim().length > 0

                    Text {
                        text: "󰍉"
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(16)
                        color: window.overlay0
                    }
                    Text {
                        text: "No matching applications"
                        font.family: "SF Pro Text"
                        font.weight: Font.Medium
                        font.pixelSize: window.s(13)
                        color: window.subtext0
                    }
                }

                ListView {
                    id: appList
                    anchors.fill: parent
                    clip: true
                    model: appModel
                    spacing: mainBg.listSpacing
                    currentIndex: 0
                    boundsBehavior: Flickable.StopAtBounds
                    highlightFollowsCurrentItem: false

                    onCurrentIndexChanged: {
                        if (currentIndex >= 0) {
                            positionViewAtIndex(currentIndex, ListView.Contain);
                        }
                    }

                    ScrollBar.vertical: ScrollBar {
                        id: vScrollBar
                        policy: appList.contentHeight > appList.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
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

                    readonly property real rowWidth: appList.width - (vScrollBar.visible ? window.s(10) : window.s(4))

                    // Crisp Sliding Selection Highlight
                    highlight: Item {
                        z: 0

                        Rectangle {
                            x: 0
                            width: appList.rowWidth
                            y: appList.currentItem ? appList.currentItem.y : 0
                            height: appList.currentItem ? appList.currentItem.height : mainBg.itemHeight
                            radius: window.s(10)
                            color: Qt.alpha(window.mauve, 0.14)
                            border.width: 1
                            border.color: Qt.alpha(window.mauve, 0.50)
                            opacity: appList.count > 0 && appList.currentIndex >= 0 ? 1.0 : 0.0

                            Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 140 } }

                            // Crisp left accent bar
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
                        id: appDelegate
                        width: appList.rowWidth
                        height: mainBg.itemHeight
                        z: 1

                        readonly property bool isSelected: index === appList.currentIndex
                        readonly property var nameIndices: {
                            try { return model.nameIndicesJson ? JSON.parse(model.nameIndicesJson) : []; }
                            catch (e) { return []; }
                        }
                        readonly property var subIndices: {
                            try { return model.subIndicesJson ? JSON.parse(model.subIndicesJson) : []; }
                            catch (e) { return []; }
                        }

                        // Subtle hover backdrop for non-selected items
                        Rectangle {
                            anchors.fill: parent
                            radius: window.s(10)
                            color: window.cardBgHover
                            opacity: ma.containsMouse && !appDelegate.isSelected ? 0.55 : 0.0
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
                                color: appDelegate.isSelected ? Qt.alpha(window.crust, 0.55) : Qt.alpha(window.text, 0.05)
                                border.width: 1
                                border.color: appDelegate.isSelected ? Qt.alpha(window.mauve, 0.35) : window.hairline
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

                            // Name + Subtitle with Fuzzy Match Highlighting
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: window.s(1)

                                Text {
                                    Layout.fillWidth: true
                                    textFormat: Text.RichText
                                    text: Fuzzy.highlightText(model.name, appDelegate.nameIndices, window.mauve.toString())
                                    font.family: "SF Pro Text"
                                    font.pixelSize: window.s(13)
                                    font.weight: appDelegate.isSelected ? Font.Bold : Font.Medium
                                    color: window.text
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: model.subtitle !== ""
                                    Layout.fillWidth: true
                                    textFormat: Text.RichText
                                    text: Fuzzy.highlightText(model.subtitle, appDelegate.subIndices, window.mauve.toString())
                                    font.family: "SF Pro Text"
                                    font.pixelSize: window.s(10)
                                    color: appDelegate.isSelected ? window.subtext0 : window.overlay1
                                    elide: Text.ElideRight
                                }
                            }

                            // Enter Keycap Hint on Selected Row
                            Rectangle {
                                visible: appDelegate.isSelected
                                Layout.preferredHeight: window.s(20)
                                Layout.preferredWidth: enterHintTxt.implicitWidth + window.s(12)
                                radius: window.s(5)
                                color: Qt.alpha(window.mauve, 0.22)
                                border.width: 1
                                border.color: Qt.alpha(window.mauve, 0.45)

                                Text {
                                    id: enterHintTxt
                                    anchors.centerIn: parent
                                    text: "↵ OPEN"
                                    font.family: "SF Mono"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(8)
                                    color: window.mauve
                                }
                            }
                        }

                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                appList.currentIndex = index;
                                launchApp(model.exec);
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
                Layout.preferredHeight: mainBg.footerHeight
                Layout.maximumHeight: mainBg.footerHeight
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
                        text: "↵  Launch"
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
