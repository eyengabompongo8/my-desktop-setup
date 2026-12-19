import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: emojiWin

    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    WlrLayershell.namespace: "qs-emoji"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    property bool searchFocused: false
    property bool isDragging: false
    property bool hasCustomPos: false

    readonly property real cardW: scaler.s(500)
    readonly property real cardH: scaler.s(454)
    readonly property real stageW: (emojiWin.visible && emojiWin.width >= cardW)
        ? emojiWin.width
        : (emojiWin.screen && emojiWin.screen.width > 0 ? emojiWin.screen.width : Screen.width)
    readonly property real stageH: (emojiWin.visible && emojiWin.height >= cardH)
        ? emojiWin.height
        : (emojiWin.screen && emojiWin.screen.height > 0 ? emojiWin.screen.height : Screen.height)
    property real cardX: Math.max(0, stageW - cardW - scaler.s(18))
    property real cardY: Math.max(0, stageH - cardH - scaler.s(18))

    focusable: searchFocused
    color: "transparent"
    visible: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        x: emojiWin.isDragging ? 0 : Math.round(emojiWin.cardX)
        y: emojiWin.isDragging ? 0 : Math.round(emojiWin.cardY)
        width: emojiWin.isDragging ? emojiWin.width : Math.round(emojiWin.cardW)
        height: emojiWin.isDragging ? emojiWin.height : Math.round(emojiWin.cardH)
    }

    function clampPosition() {
        if (stageW <= 0 || stageH <= 0) return
        let maxX = Math.max(0, stageW - cardW)
        let maxY = Math.max(0, stageH - cardH)
        if (!hasCustomPos || cardX < 0 || cardY < 0) {
            cardX = Math.max(0, maxX - scaler.s(18))
            cardY = Math.max(0, maxY - scaler.s(18))
        } else {
            cardX = Math.max(0, Math.min(cardX, maxX))
            cardY = Math.max(0, Math.min(cardY, maxY))
        }
    }

    onStageWChanged: clampPosition()
    onStageHChanged: clampPosition()

    function savePosition() {
        var payload = JSON.stringify({ x: Math.round(cardX), y: Math.round(cardY) })
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p ~/.cache/quickshell && printf '%s' \"$1\" > ~/.cache/quickshell/emoji_pos.json",
            "_", payload
        ])
    }

    Process {
        id: posLoader
        command: ["bash", "-c", "cat ~/.cache/quickshell/emoji_pos.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(this.text || "{}")
                    if (typeof parsed.x === "number" && typeof parsed.y === "number") {
                        emojiWin.cardX = parsed.x
                        emojiWin.cardY = parsed.y
                        emojiWin.hasCustomPos = true
                        if (emojiWin.visible) {
                            emojiWin.clampPosition()
                        }
                    }
                } catch (e) {
                    // Ignore malformed position cache
                }
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            clampPosition()
            searchFocused = true
        } else {
            searchFocused = false
            isDragging = false
        }
    }

    IpcHandler {
        target: "emoji"

        function toggle() {
            emojiWin.visible = !emojiWin.visible
        }

        function open() {
            emojiWin.visible = true
        }

        function close() {
            emojiWin.visible = false
        }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: emojiWin.cardX
            y: emojiWin.cardY
            width: emojiWin.cardW
            height: emojiWin.cardH

            Loader {
                id: emojiLoader
                anchors.fill: parent
                active: emojiWin.visible
                source: "EmojiPicker.qml"

                onLoaded: {
                    if (item) {
                        item.standaloneWindow = true
                        item.dragContainer = dragStage
                        item.searchFocused = Qt.binding(function() { return emojiWin.searchFocused })
                        item.requestClose.connect(function() {
                            emojiWin.visible = false
                        })
                        item.requestSearchFocus.connect(function(wantFocus) {
                            emojiWin.searchFocused = wantFocus
                        })
                        item.dragStarted.connect(function() {
                            emojiWin.isDragging = true
                        })
                        item.dragMoved.connect(function(dx, dy) {
                            emojiWin.hasCustomPos = true
                            var maxX = Math.max(0, emojiWin.width - emojiWin.cardW)
                            var maxY = Math.max(0, emojiWin.height - emojiWin.cardH)
                            emojiWin.cardX = Math.max(0, Math.min(emojiWin.cardX + dx, maxX))
                            emojiWin.cardY = Math.max(0, Math.min(emojiWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            emojiWin.isDragging = false
                            if (emojiWin.hasCustomPos) {
                                emojiWin.savePosition()
                            }
                        })
                    }
                }
            }
        }
    }
}
