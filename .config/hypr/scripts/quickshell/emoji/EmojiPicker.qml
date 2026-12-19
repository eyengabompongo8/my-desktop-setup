import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "./EmojiData.js" as EmojiData

Item {
    id: window
    focus: true

    property bool standaloneWindow: false
    property bool searchFocused: false
    property var dragContainer: null
    signal requestClose()
    signal requestSearchFocus(bool wantFocus)
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragEnded()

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
    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color blue: _theme.blue || "#89b4fa"
    readonly property color primary: _theme.primary || mauve
    readonly property color secondary: _theme.secondary
    readonly property color surfaceVariant: _theme.surfaceVariant || _theme.surface0

    readonly property var categories: [
        { id: "Recent",            label: "Recently Used",     icon: "󰥔" },
        { id: "Smileys & Emotion", label: "Smileys & Emotion", icon: "󰞅" },
        { id: "People & Body",     label: "People & Body",     icon: "󰀄" },
        { id: "Animals & Nature",  label: "Animals & Nature",  icon: "󰌪" },
        { id: "Food & Drink",      label: "Food & Drink",      icon: "󰅶" },
        { id: "Travel & Places",   label: "Travel & Places",   icon: "󰀝" },
        { id: "Activities",        label: "Activities",        icon: "󰔸" },
        { id: "Objects",           label: "Objects",           icon: "󰌵" },
        { id: "Symbols",           label: "Symbols",           icon: "󰋑" },
        { id: "Flags",             label: "Flags",             icon: "󰈻" }
    ]

    property var allEmojis: []
    property var emojiByChar: ({})
    property var categoryMap: ({})
    property var recentEmojis: []
    property string activeCategory: "Smileys & Emotion"
    property var filteredEmojis: []
    property int selectedIndex: 0
    property var hoveredEmojiItem: null
    property string lastInsertedEmoji: ""
    property string lastActionLabel: "Inserted"
    property bool insertedFlash: false
    property bool copyMode: false

    // Intro slide/fade animation
    property real introPhase: 0
    NumberAnimation on introPhase {
        id: introPhaseAnim
        from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic; running: true
    }

    Timer {
        id: insertedFlashTimer
        interval: 1200
        onTriggered: window.insertedFlash = false
    }

    Timer {
        id: focusSearchTimer
        interval: 25
        onTriggered: searchField.forceActiveFocus()
    }

    Process {
        id: recentLoader
        command: ["bash", "-c", "cat ~/.cache/quickshell/emoji_recent.json 2>/dev/null || echo '[]'"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text || "[]")
                    if (Array.isArray(parsed) && parsed.length > 0) {
                        var items = []
                        for (var i = 0; i < parsed.length; i++) {
                            var entry = window.emojiByChar[parsed[i]]
                            if (entry) items.push(entry)
                        }
                        window.recentEmojis = items
                        if (items.length > 0 && (!searchField.text || searchField.text.trim() === "")) {
                            window.activeCategory = "Recent"
                            window.refreshGrid()
                        }
                    }
                } catch (e) {
                    // Ignore malformed recent cache
                }
            }
        }
    }

    onSearchFocusedChanged: {
        if (searchFocused) {
            focusSearchTimer.restart()
        } else if (searchField.activeFocus) {
            searchField.focus = false
        }
    }

    Connections {
        target: window
        function onVisibleChanged() {
            if (window.visible) {
                introPhaseAnim.restart()
            }
        }
    }

    Component.onCompleted: {
        allEmojis = EmojiData.emojis || []
        var byChar = {}
        var byCat = {}
        for (var i = 0; i < allEmojis.length; i++) {
            var item = allEmojis[i]
            byChar[item.emoji] = item
            var cat = item.category || "Symbols"
            if (!byCat[cat]) byCat[cat] = []
            byCat[cat].push(item)
        }
        emojiByChar = byChar
        categoryMap = byCat
        refreshGrid()
        recentLoader.running = true
        if (window.searchFocused) {
            focusSearchTimer.restart()
        }
    }

    function activeCategoryLabel() {
        if (searchField.text && searchField.text.trim() !== "") {
            return "Search results"
        }
        for (var i = 0; i < categories.length; i++) {
            if (categories[i].id === activeCategory) return categories[i].label
        }
        return activeCategory
    }

    function selectCategory(catId) {
        activeCategory = catId
        if (searchField.text.length > 0) {
            searchField.text = ""
        } else {
            refreshGrid()
        }
    }

    function refreshGrid() {
        var query = searchField.text ? searchField.text.trim() : ""
        if (query !== "") {
            filteredEmojis = EmojiData.search(query, 160)
        } else if (activeCategory === "Recent") {
            filteredEmojis = recentEmojis.slice()
        } else {
            filteredEmojis = categoryMap[activeCategory] || []
        }
        selectedIndex = 0
        if (filteredEmojis.length > 0) {
            hoveredEmojiItem = filteredEmojis[0]
        } else {
            hoveredEmojiItem = null
        }
        emojiGrid.contentY = 0
    }

    function recordRecent(emojiStr) {
        var entry = emojiByChar[emojiStr]
        if (!entry) return
        var next = [entry]
        for (var i = 0; i < recentEmojis.length && next.length < 32; i++) {
            if (recentEmojis[i].emoji !== emojiStr) {
                next.push(recentEmojis[i])
            }
        }
        recentEmojis = next
        if (activeCategory === "Recent" && (!searchField.text || searchField.text.trim() === "")) {
            filteredEmojis = recentEmojis.slice()
        }
        var chars = []
        for (var j = 0; j < next.length; j++) {
            chars.push(next[j].emoji)
        }
        var payload = JSON.stringify(chars)
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p ~/.cache/quickshell && printf '%s' \"$1\" > ~/.cache/quickshell/emoji_recent.json",
            "_", payload
        ])
    }

    function closeWindow() {
        if (window.standaloneWindow) {
            window.requestClose()
        } else {
            Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"])
        }
    }

    function copyEmoji(emojiStr) {
        if (!emojiStr) return
        recordRecent(emojiStr)
        lastInsertedEmoji = emojiStr
        lastActionLabel = "Copied"
        insertedFlash = true
        insertedFlashTimer.restart()

        Quickshell.execDetached(["wl-copy", "--", emojiStr])
    }

    function insertEmoji(emojiStr) {
        if (!emojiStr) return
        var hadFocus = window.searchFocused
        if (hadFocus) {
            window.requestSearchFocus(false)
        }
        recordRecent(emojiStr)
        lastInsertedEmoji = emojiStr
        lastActionLabel = "Inserted"
        insertedFlash = true
        insertedFlashTimer.restart()

        Quickshell.execDetached([
            "bash",
            Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/emoji/insert_emoji.sh",
            emojiStr,
            hadFocus ? "1" : "0"
        ])
    }

    function activateEmoji(emojiStr) {
        if (window.copyMode) {
            copyEmoji(emojiStr)
        } else {
            insertEmoji(emojiStr)
        }
    }

    function moveSelection(delta) {
        if (filteredEmojis.length === 0) return
        var next = selectedIndex + delta
        if (next >= 0 && next < filteredEmojis.length) {
            selectedIndex = next
            hoveredEmojiItem = filteredEmojis[selectedIndex]
            emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
        }
    }

    Keys.onDownPressed: window.moveSelection(8)
    Keys.onUpPressed: window.moveSelection(-8)
    Keys.onRightPressed: window.moveSelection(1)
    Keys.onLeftPressed: window.moveSelection(-1)

    Keys.onReturnPressed: {
        if (filteredEmojis.length > 0 && selectedIndex >= 0 && selectedIndex < filteredEmojis.length) {
            activateEmoji(filteredEmojis[selectedIndex].emoji)
        }
    }

    Keys.onEnterPressed: {
        if (filteredEmojis.length > 0 && selectedIndex >= 0 && selectedIndex < filteredEmojis.length) {
            activateEmoji(filteredEmojis[selectedIndex].emoji)
        }
    }

    Rectangle {
        id: mainCard
        anchors.fill: parent
        color: Qt.alpha(window.base, 0.86)
        radius: window.s(12)
        border.color: Qt.alpha(window.text, 0.10)
        border.width: 1
        clip: true

        transform: Translate { y: (window.introPhase - 1) * window.s(14) }
        opacity: window.introPhase

        // Inset top accent hairline
        Rectangle {
            height: 1
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: parent.radius
            anchors.rightMargin: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(window.primary, 0.65) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: window.s(14)
            anchors.rightMargin: window.s(14)
            anchors.bottomMargin: window.s(14)
            anchors.topMargin: window.s(10)
            spacing: window.s(8)

            // Sleek draggable header bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(32)
                visible: window.standaloneWindow
                radius: window.s(8)
                color: dragArea.pressed
                    ? Qt.alpha(window.primary, 0.14)
                    : (dragArea.containsMouse ? Qt.alpha(window.text, 0.05) : "transparent")
                border.color: dragArea.pressed
                    ? Qt.alpha(window.primary, 0.30)
                    : (dragArea.containsMouse ? Qt.alpha(window.text, 0.08) : "transparent")
                border.width: 1

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                    property real lastStageX: 0
                    property real lastStageY: 0

                    onPressed: function(mouse) {
                        if (window.dragContainer) {
                            var pt = dragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
                            lastStageX = pt.x
                            lastStageY = pt.y
                        }
                        window.dragStarted()
                    }

                    onPositionChanged: function(mouse) {
                        if (!pressed || !window.dragContainer) return
                        var pt = dragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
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
                        color: Qt.alpha(window.primary, 0.16)
                        border.color: Qt.alpha(window.primary, 0.28)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰞅"
                            color: window.primary
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(13)
                        }
                    }

                    Text {
                        text: "Emoji Picker"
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
                            color: dragArea.pressed
                                ? window.primary
                                : (dragArea.containsMouse ? Qt.alpha(window.text, 0.65) : Qt.alpha(window.text, 0.25))

                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }
                    }
                }

                // Right controls: Copy/Type mode toggle + Close button
                RowLayout {
                    anchors.right: parent.right
                    anchors.rightMargin: window.s(4)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: window.s(6)

                    Rectangle {
                        Layout.preferredWidth: modeRow.implicitWidth + window.s(12)
                        Layout.preferredHeight: window.s(24)
                        radius: window.s(6)
                        color: window.copyMode
                            ? Qt.alpha(window.primary, modeMouse.containsMouse ? 0.28 : 0.20)
                            : (modeMouse.containsMouse ? Qt.alpha(window.text, 0.12) : Qt.alpha(window.surface0, 0.45))
                        border.color: window.copyMode
                            ? Qt.alpha(window.primary, 0.42)
                            : (modeMouse.containsMouse ? Qt.alpha(window.text, 0.16) : Qt.alpha(window.text, 0.08))
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        RowLayout {
                            id: modeRow
                            anchors.centerIn: parent
                            spacing: window.s(4)

                            Text {
                                text: window.copyMode ? "󰆏" : "󰌌"
                                color: window.copyMode ? window.primary : (modeMouse.containsMouse ? window.text : window.subtext0)
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(11)
                            }

                            Text {
                                text: window.copyMode ? "Copy" : "Type"
                                color: window.copyMode ? window.primary : (modeMouse.containsMouse ? window.text : window.subtext0)
                                font.family: "SF Compact Display"
                                font.pixelSize: window.s(10)
                                font.weight: Font.DemiBold
                            }
                        }

                        MouseArea {
                            id: modeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.copyMode = !window.copyMode
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: window.s(24)
                        Layout.preferredHeight: window.s(24)
                        radius: window.s(6)
                        color: closeMouse.containsMouse ? Qt.alpha(window.text, 0.12) : Qt.alpha(window.surface0, 0.45)
                        border.color: closeMouse.containsMouse ? Qt.alpha(window.text, 0.16) : Qt.alpha(window.text, 0.08)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: closeMouse.containsMouse ? window.text : window.subtext0
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(12)
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.closeWindow()
                        }
                    }
                }
            }

            // Search bar well
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(38)
                color: Qt.alpha(window.crust, 0.55)
                radius: window.s(8)
                border.color: (window.searchFocused || searchField.activeFocus) ? Qt.alpha(window.primary, 0.40) : Qt.alpha(window.text, 0.08)
                border.width: 1

                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(10)
                    spacing: window.s(8)

                    Text {
                        text: "󰞅"
                        color: (window.searchFocused || searchField.activeFocus) ? window.primary : window.subtext0
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(16)

                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: searchField
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: window.text
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(13)
                            clip: true
                            selectByMouse: true

                            Text {
                                anchors.fill: parent
                                text: "Search emojis..."
                                color: window.subtext0
                                font: parent.font
                                visible: !parent.text && !parent.activeFocus
                                verticalAlignment: Text.AlignVCenter
                            }

                            onTextChanged: window.refreshGrid()
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    if (window.filteredEmojis.length > 0 && window.selectedIndex >= 0 && window.selectedIndex < window.filteredEmojis.length) {
                                        window.activateEmoji(window.filteredEmojis[window.selectedIndex].emoji)
                                    }
                                    event.accepted = true
                                } else if (event.modifiers & Qt.ControlModifier) {
                                    if (event.key === Qt.Key_H) {
                                        window.moveSelection(-1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_J) {
                                        window.moveSelection(8)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_K) {
                                        window.moveSelection(-8)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_L) {
                                        window.moveSelection(1)
                                        event.accepted = true
                                    }
                                }
                            }
                            Keys.onDownPressed: window.moveSelection(8)
                            Keys.onUpPressed: window.moveSelection(-8)
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !window.searchFocused
                            cursorShape: Qt.IBeamCursor
                            onClicked: {
                                window.requestSearchFocus(true)
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: window.s(24)
                        Layout.preferredHeight: window.s(24)
                        radius: window.s(6)
                        visible: searchField.text.length > 0
                        color: clearMouse.containsMouse ? Qt.alpha(window.text, 0.08) : "transparent"
                        border.color: clearMouse.containsMouse ? Qt.alpha(window.text, 0.10) : "transparent"
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: clearMouse.containsMouse ? window.text : window.subtext0
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(13)
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchField.text = ""
                                window.requestSearchFocus(true)
                            }
                        }
                    }
                }
            }

            // WhatsApp-style category tab bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(34)
                color: Qt.alpha(window.crust, 0.55)
                radius: window.s(8)
                border.color: Qt.alpha(window.text, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(4)
                    anchors.rightMargin: window.s(4)
                    spacing: window.s(2)

                    Repeater {
                        model: window.categories

                        delegate: Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool isActive:
                                (!searchField.text || searchField.text.trim() === "") &&
                                window.activeCategory === modelData.id

                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: window.s(3)
                                anchors.bottomMargin: window.s(3)
                                radius: window.s(6)
                                color: isActive
                                    ? Qt.alpha(window.primary, 0.20)
                                    : (tabMouse.containsMouse ? Qt.alpha(window.text, 0.07) : "transparent")
                                border.color: isActive ? Qt.alpha(window.primary, 0.35) : "transparent"
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(15)
                                    color: isActive
                                        ? window.primary
                                        : (tabMouse.containsMouse ? window.text : window.subtext0)

                                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                }
                            }

                            // Active bottom accent bar
                            Rectangle {
                                visible: isActive
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: window.s(18)
                                height: window.s(2)
                                radius: 1
                                color: window.primary
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.selectCategory(modelData.id)
                            }
                        }
                    }
                }
            }

            // Emoji grid well
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Qt.alpha(window.crust, 0.42)
                radius: window.s(8)
                border.color: Qt.alpha(window.text, 0.08)
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: window.s(6)
                    spacing: window.s(4)

                    // Category section header
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: window.s(6)
                        Layout.rightMargin: window.s(6)
                        Layout.topMargin: window.s(2)

                        Text {
                            text: window.activeCategoryLabel().toUpperCase()
                            color: window.subtext0
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(10)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                            Layout.fillWidth: true
                        }

                        Text {
                            text: window.filteredEmojis.length + ""
                            color: Qt.alpha(window.subtext0, 0.7)
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(10)
                        }
                    }

                    GridView {
                        id: emojiGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        cellWidth: width / 8
                        cellHeight: window.s(42)
                        model: window.filteredEmojis
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true

                        delegate: Rectangle {
                            width: emojiGrid.cellWidth
                            height: emojiGrid.cellHeight
                            radius: window.s(7)
                            color: {
                                if (index === window.selectedIndex) return Qt.alpha(window.primary, 0.22)
                                if (mouseArea.containsMouse) return Qt.alpha(window.text, 0.06)
                                return "transparent"
                            }
                            border.color: {
                                if (index === window.selectedIndex) return Qt.alpha(window.primary, 0.35)
                                if (mouseArea.containsMouse) return Qt.alpha(window.text, 0.10)
                                return "transparent"
                            }
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.emoji
                                font.pixelSize: window.s(21)
                            }

                            MouseArea {
                                id: mouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    window.selectedIndex = index
                                    window.hoveredEmojiItem = modelData
                                }
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        window.copyEmoji(modelData.emoji)
                                    } else {
                                        window.activateEmoji(modelData.emoji)
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: (window.activeCategory === "Recent" && (!searchField.text || searchField.text.trim() === ""))
                                ? "No recent emojis yet"
                                : "No emojis found"
                            color: window.subtext0
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(13)
                            visible: window.filteredEmojis.length === 0
                        }
                    }
                }
            }

            // Bottom preview & status bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(42)
                color: Qt.alpha(window.crust, 0.55)
                radius: window.s(8)
                border.color: window.insertedFlash ? Qt.alpha(window.primary, 0.45) : Qt.alpha(window.text, 0.08)
                border.width: 1

                Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(10)
                    spacing: window.s(10)

                    Text {
                        text: window.hoveredEmojiItem ? window.hoveredEmojiItem.emoji : "✨"
                        font.pixelSize: window.s(18)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(1)

                        Text {
                            text: window.hoveredEmojiItem ? (window.hoveredEmojiItem.name.charAt(0).toUpperCase() + window.hoveredEmojiItem.name.slice(1)) : "Click any emoji to type it"
                            color: window.text
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: (window.hoveredEmojiItem && window.hoveredEmojiItem.keywords) ? (window.hoveredEmojiItem.keywords.slice(0, 5).join(", ")) : "Inserts directly into focused window"
                            color: window.subtext0
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(10)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: statusLabel.implicitWidth + window.s(10)
                        Layout.preferredHeight: window.s(20)
                        radius: window.s(5)
                        color: window.insertedFlash ? Qt.alpha(window.primary, 0.22) : Qt.alpha(window.surface0, 0.65)
                        border.color: window.insertedFlash ? Qt.alpha(window.primary, 0.45) : Qt.alpha(window.text, 0.10)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                        Text {
                            id: statusLabel
                            anchors.centerIn: parent
                            text: window.insertedFlash
                                ? (window.lastActionLabel + " " + window.lastInsertedEmoji)
                                : (window.copyMode ? "Click to copy" : "Click to type · R-click copy")
                            color: window.insertedFlash ? window.primary : window.subtext0
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(10)
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }
}
