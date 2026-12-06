import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "./EmojiData.js" as EmojiData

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
    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color blue: _theme.blue || "#89b4fa"
    readonly property color primary: _theme.primary || mauve
    readonly property color secondary: _theme.secondary
    readonly property color surfaceVariant: _theme.surfaceVariant || _theme.surface0

    property var allEmojis: []
    property var filteredEmojis: []
    property int selectedIndex: 0
    property var hoveredEmojiItem: null

    // Intro slide/fade animation
    property real introPhase: 0
    NumberAnimation on introPhase {
        id: introPhaseAnim
        from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic; running: true
    }

    Connections {
        target: window
        function onVisibleChanged() {
            if (window.visible) {
                introPhaseAnim.restart();
                searchField.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        allEmojis = EmojiData.emojis || []
        filteredEmojis = allEmojis.slice(0, 100)
        searchField.forceActiveFocus()
    }

    function search(query) {
        if (!query || query.trim() === "") {
            filteredEmojis = allEmojis.slice(0, 100)
        } else {
            filteredEmojis = EmojiData.search(query, 100)
        }
        selectedIndex = 0
        if (filteredEmojis.length > 0) {
            hoveredEmojiItem = filteredEmojis[0]
        } else {
            hoveredEmojiItem = null
        }
    }

    function copyEmoji(emojiStr) {
        if (!emojiStr) return
        Quickshell.execDetached(["wl-copy", emojiStr])
        Quickshell.execDetached(["bash", "-c", "notify-send -a 'Emoji Picker' -i 'preferences-desktop-emoticons' 'Copied to Clipboard' '" + emojiStr + "' -t 1500"])
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"])
    }

    Shortcut {
        sequence: "Escape"
        enabled: window.visible
        onActivated: Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"])
    }

    Keys.onEscapePressed: {
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"])
    }

    Keys.onDownPressed: {
        if (selectedIndex + 8 < filteredEmojis.length) {
            selectedIndex += 8
            hoveredEmojiItem = filteredEmojis[selectedIndex]
            emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
        }
    }

    Keys.onUpPressed: {
        if (selectedIndex - 8 >= 0) {
            selectedIndex -= 8
            hoveredEmojiItem = filteredEmojis[selectedIndex]
            emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
        }
    }

    Keys.onRightPressed: {
        if (selectedIndex + 1 < filteredEmojis.length) {
            selectedIndex += 1
            hoveredEmojiItem = filteredEmojis[selectedIndex]
            emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
        }
    }

    Keys.onLeftPressed: {
        if (selectedIndex - 1 >= 0) {
            selectedIndex -= 1
            hoveredEmojiItem = filteredEmojis[selectedIndex]
            emojiGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
        }
    }

    Keys.onReturnPressed: {
        if (filteredEmojis.length > 0 && selectedIndex >= 0 && selectedIndex < filteredEmojis.length) {
            copyEmoji(filteredEmojis[selectedIndex].emoji)
        }
    }

    Rectangle {
        id: mainCard
        anchors.fill: parent
        color: Qt.alpha(window.base, 0.84)
        radius: window.s(12)
        border.color: Qt.alpha(window.text, 0.10)
        border.width: 1
        clip: true

        transform: Translate { y: (window.introPhase - 1) * window.s(16) }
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
            anchors.margins: window.s(14)
            spacing: window.s(10)

            // Search bar well
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(40)
                color: Qt.alpha(window.crust, 0.55)
                radius: window.s(8)
                border.color: searchField.activeFocus ? Qt.alpha(window.primary, 0.35) : Qt.alpha(window.text, 0.08)
                border.width: 1

                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(10)
                    spacing: window.s(8)

                    Text {
                        text: "󰞅"
                        color: searchField.activeFocus ? window.primary : window.subtext0
                        font.family: "SF Pro "
                        font.pixelSize: window.s(16)

                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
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

                        onTextChanged: window.search(text)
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
                            font.family: "SF Pro "
                            font.pixelSize: window.s(13)
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchField.text = ""
                                searchField.forceActiveFocus()
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: escLabel.implicitWidth + window.s(10)
                        Layout.preferredHeight: window.s(20)
                        radius: window.s(5)
                        color: Qt.alpha(window.surface0, 0.65)
                        border.color: Qt.alpha(window.text, 0.10)
                        border.width: 1

                        Text {
                            id: escLabel
                            anchors.centerIn: parent
                            text: "ESC"
                            color: window.subtext0
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(10)
                            font.weight: Font.Medium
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

                GridView {
                    id: emojiGrid
                    anchors.fill: parent
                    anchors.margins: window.s(6)
                    cellWidth: width / 8
                    cellHeight: window.s(42)
                    model: window.filteredEmojis
                    boundsBehavior: Flickable.StopAtBounds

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
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                window.selectedIndex = index
                                window.hoveredEmojiItem = modelData
                            }
                            onClicked: {
                                window.copyEmoji(modelData.emoji)
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "No emojis found"
                        color: window.subtext0
                        font.family: "SF Compact Display"
                        font.pixelSize: window.s(13)
                        visible: window.filteredEmojis.length === 0
                    }
                }
            }

            // Bottom preview & keycap hint bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(42)
                color: Qt.alpha(window.crust, 0.55)
                radius: window.s(8)
                border.color: Qt.alpha(window.text, 0.08)
                border.width: 1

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
                            text: window.hoveredEmojiItem ? (window.hoveredEmojiItem.name.charAt(0).toUpperCase() + window.hoveredEmojiItem.name.slice(1)) : "Select an emoji"
                            color: window.text
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: (window.hoveredEmojiItem && window.hoveredEmojiItem.keywords) ? (window.hoveredEmojiItem.keywords.slice(0, 5).join(", ")) : "Click or Enter to copy"
                            color: window.subtext0
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(10)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: enterLabel.implicitWidth + window.s(10)
                        Layout.preferredHeight: window.s(20)
                        radius: window.s(5)
                        color: Qt.alpha(window.surface0, 0.65)
                        border.color: Qt.alpha(window.text, 0.10)
                        border.width: 1

                        Text {
                            id: enterLabel
                            anchors.centerIn: parent
                            text: "↵ Copy"
                            color: window.subtext0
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
