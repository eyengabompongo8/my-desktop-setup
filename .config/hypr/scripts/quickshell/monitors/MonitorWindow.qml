import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: monitorWin

    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    WlrLayershell.namespace: "qs-monitors"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    property bool isDragging: false
    property bool hasCustomPos: false

    readonly property real cardW: scaler.s(900)
    readonly property real cardH: scaler.s(532)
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
        x: monitorWin.isDragging ? 0 : Math.round(monitorWin.cardX)
        y: monitorWin.isDragging ? 0 : Math.round(monitorWin.cardY)
        width: monitorWin.isDragging ? monitorWin.width : Math.round(monitorWin.cardW)
        height: monitorWin.isDragging ? monitorWin.height : Math.round(monitorWin.cardH)
    }

    function clampPosition() {
        if (monitorWin.width <= 0 || monitorWin.height <= 0) return
        var maxX = Math.max(0, monitorWin.width - monitorWin.cardW)
        var maxY = Math.max(0, monitorWin.height - monitorWin.cardH)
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
            "mkdir -p ~/.cache/quickshell && printf '%s' \"$1\" > ~/.cache/quickshell/monitors_pos.json",
            "_", payload
        ])
    }

    Process {
        id: posLoader
        command: ["bash", "-c", "cat ~/.cache/quickshell/monitors_pos.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text || "{}")
                    if (typeof parsed.x === "number" && typeof parsed.y === "number") {
                        monitorWin.cardX = parsed.x
                        monitorWin.cardY = parsed.y
                        monitorWin.hasCustomPos = true
                        monitorWin.clampPosition()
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
        target: "monitors"

        function toggle() {
            monitorWin.visible = !monitorWin.visible
        }

        function open() {
            monitorWin.visible = true
        }

        function close() {
            monitorWin.visible = false
        }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: monitorWin.cardX
            y: monitorWin.cardY
            width: monitorWin.cardW
            height: monitorWin.cardH

            Loader {
                id: monitorLoader
                anchors.fill: parent
                active: monitorWin.visible
                source: "MonitorPopup.qml"

                onLoaded: {
                    if (item) {
                        item.standaloneWindow = true
                        item.dragContainer = dragStage
                        item.requestClose.connect(function() {
                            monitorWin.visible = false
                        })
                        item.dragStarted.connect(function() {
                            monitorWin.isDragging = true
                        })
                        item.dragMoved.connect(function(dx, dy) {
                            monitorWin.hasCustomPos = true
                            var maxX = Math.max(0, monitorWin.width - monitorWin.cardW)
                            var maxY = Math.max(0, monitorWin.height - monitorWin.cardH)
                            monitorWin.cardX = Math.max(0, Math.min(monitorWin.cardX + dx, maxX))
                            monitorWin.cardY = Math.max(0, Math.min(monitorWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            monitorWin.isDragging = false
                            if (monitorWin.hasCustomPos) {
                                monitorWin.savePosition()
                            }
                        })
                        item.forceActiveFocus()
                    }
                }
            }
        }
    }
}
