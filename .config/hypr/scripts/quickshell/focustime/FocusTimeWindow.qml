import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: focusWin

    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    WlrLayershell.namespace: "qs-focustime"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    property bool isDragging: false
    property bool hasCustomPos: false

    readonly property real cardW: scaler.s(640)
    readonly property real cardH: scaler.s(582)
    property real cardX: -1
    property real cardY: -1

    focusable: true
    color: "transparent"
    visible: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        x: focusWin.isDragging ? 0 : Math.round(focusWin.cardX)
        y: focusWin.isDragging ? 0 : Math.round(focusWin.cardY)
        width: focusWin.isDragging ? focusWin.width : Math.round(focusWin.cardW)
        height: focusWin.isDragging ? focusWin.height : Math.round(focusWin.cardH)
    }

    function clampPosition() {
        if (focusWin.width <= 0 || focusWin.height <= 0) return
        var maxX = Math.max(0, focusWin.width - focusWin.cardW)
        var maxY = Math.max(0, focusWin.height - focusWin.cardH)
        if (!hasCustomPos || cardX < 0 || cardY < 0) {
            cardX = Math.round(maxX / 2)
            cardY = Math.round(maxY / 2)
        } else {
            cardX = Math.max(0, Math.min(cardX, maxX))
            cardY = Math.max(0, Math.min(cardY, maxY))
        }
    }

    onWidthChanged: clampPosition()
    onHeightChanged: clampPosition()

    function savePosition() {
        var payload = JSON.stringify({ x: Math.round(cardX), y: Math.round(cardY) })
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p ~/.cache/quickshell && printf '%s' \"$1\" > ~/.cache/quickshell/focustime_pos.json",
            "_", payload
        ])
    }

    Process {
        id: posLoader
        command: ["bash", "-c", "cat ~/.cache/quickshell/focustime_pos.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text || "{}")
                    if (typeof parsed.x === "number" && typeof parsed.y === "number") {
                        focusWin.cardX = parsed.x
                        focusWin.cardY = parsed.y
                        focusWin.hasCustomPos = true
                        focusWin.clampPosition()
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
        } else {
            isDragging = false
        }
    }

    IpcHandler {
        target: "focustime"

        function toggle() {
            focusWin.visible = !focusWin.visible
        }

        function open() {
            focusWin.visible = true
        }

        function close() {
            focusWin.visible = false
        }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: focusWin.cardX
            y: focusWin.cardY
            width: focusWin.cardW
            height: focusWin.cardH

            Loader {
                id: focusLoader
                anchors.fill: parent
                active: focusWin.visible
                source: "FocusTimePopup.qml"

                onLoaded: {
                    if (item) {
                        item.standaloneWindow = true
                        item.dragContainer = dragStage
                        item.requestClose.connect(function() {
                            focusWin.visible = false
                        })
                        item.dragStarted.connect(function() {
                            focusWin.isDragging = true
                        })
                        item.dragMoved.connect(function(dx, dy) {
                            focusWin.hasCustomPos = true
                            var maxX = Math.max(0, focusWin.width - focusWin.cardW)
                            var maxY = Math.max(0, focusWin.height - focusWin.cardH)
                            focusWin.cardX = Math.max(0, Math.min(focusWin.cardX + dx, maxX))
                            focusWin.cardY = Math.max(0, Math.min(focusWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            focusWin.isDragging = false
                            if (focusWin.hasCustomPos) {
                                focusWin.savePosition()
                            }
                        })
                        item.forceActiveFocus()
                    }
                }
            }
        }
    }
}
