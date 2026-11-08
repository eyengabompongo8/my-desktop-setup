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

    // Ambient orbit animation
    property real globalOrbitAngle: 0
    NumberAnimation on globalOrbitAngle {
        from: 0; to: Math.PI * 2; duration: 90000; loops: Animation.Infinite; running: true
    }

    // Intro slide/fade animation
    property real introPhase: 0
    NumberAnimation on introPhase {
        id: introPhaseAnim
        from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic; running: true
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
        Quickshell.execDetached(["bash", Qt.resolvedUrl("../qs_manager.sh").toString().replace("file://", ""), "toggle", "emoji"])
    }

    Keys.onEscapePressed: {
        Quickshell.execDetached(["bash", Qt.resolvedUrl("../qs_manager.sh").toString().replace("file://", ""), "toggle", "emoji"])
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
        color: window.base
        radius: window.s(20)
        border.color: Qt.alpha(window.surface1, 0.2)
        border.width: 1
        clip: true

        transform: Translate { y: (window.introPhase - 1) * window.s(25) }
        opacity: window.introPhase

        // Ambient glow orbs in the background (matching FocusTimePopup)
        Rectangle {
            width: parent.width * 1.2
            height: width
            radius: width / 2
            x: (parent.width / 2 - width / 2) + Math.cos(window.globalOrbitAngle * 2) * window.s(150)
            y: (parent.height / 2 - height / 2) + Math.sin(window.globalOrbitAngle * 2) * window.s(100)
            opacity: 0.015
            color: window.mauve
        }

        Rectangle {
            width: parent.width * 1.1
            height: width
            radius: width / 2
            x: (parent.width / 2 - width / 2) + Math.sin(window.globalOrbitAngle * 1.5) * window.s(-150)
            y: (parent.height / 2 - height / 2) + Math.cos(window.globalOrbitAngle * 1.5) * window.s(-100)
            opacity: 0.010
            color: window.blue
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: window.s(16)
            spacing: window.s(12)

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(44)
                color: window.surface0
                radius: window.s(14)
                border.color: searchField.activeFocus ? (window.mauve || window.primary) : Qt.alpha(window.surface1, 0.25)
                border.width: 1

                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(12)
                    spacing: window.s(8)

                    Text {
                        text: "󰞅"
                        color: searchField.activeFocus ? (window.mauve || window.primary) : window.subtext0
                        font.family: "Material Design Icons, Symbols Nerd Font"
                        font.pixelSize: window.s(18)

                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
                        color: window.text
                        font.family: "SF Pro Display"
                        font.pixelSize: window.s(14)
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

                    Text {
                        text: "󰅖"
                        color: window.subtext0
                        font.family: "Material Design Icons, Symbols Nerd Font"
                        font.pixelSize: window.s(16)
                        visible: searchField.text.length > 0
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchField.text = ""
                                searchField.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                GridView {
                    id: emojiGrid
                    anchors.fill: parent
                    anchors.margins: window.s(4)
                    cellWidth: width / 8
                    cellHeight: window.s(44)
                    model: window.filteredEmojis
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight
                        radius: window.s(10)
                        color: {
                            if (index === window.selectedIndex) return Qt.alpha(window.mauve, 0.25)
                            if (mouseArea.containsMouse) return Qt.alpha(window.surface1, 0.35)
                            return "transparent"
                        }
                        border.color: (index === window.selectedIndex) ? (window.mauve || window.primary) : "transparent"
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.emoji
                            font.pixelSize: window.s(22)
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
                        font.family: "SF Pro Display"
                        font.pixelSize: window.s(14)
                        visible: window.filteredEmojis.length === 0
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: window.s(40)
                color: window.surface0
                radius: window.s(14)
                border.color: Qt.alpha(window.surface1, 0.25)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(12)
                    spacing: window.s(10)

                    Text {
                        text: window.hoveredEmojiItem ? window.hoveredEmojiItem.emoji : "✨"
                        font.pixelSize: window.s(18)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: window.hoveredEmojiItem ? (window.hoveredEmojiItem.name.charAt(0).toUpperCase() + window.hoveredEmojiItem.name.slice(1)) : "Select an emoji"
                            color: window.text
                            font.family: "SF Pro Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: (window.hoveredEmojiItem && window.hoveredEmojiItem.keywords) ? (window.hoveredEmojiItem.keywords.slice(0, 5).join(", ")) : "Click or Enter to copy"
                            color: window.subtext0
                            font.family: "SF Pro Display"
                            font.pixelSize: window.s(10)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
