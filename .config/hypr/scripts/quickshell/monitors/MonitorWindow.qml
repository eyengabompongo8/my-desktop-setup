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
    readonly property real cardH: scaler.s(490)
    readonly property real stageW: (monitorWin.visible && monitorWin.width >= cardW)
        ? monitorWin.width
        : (monitorWin.screen && monitorWin.screen.width > 0 ? monitorWin.screen.width : Screen.width)
    readonly property real stageH: (monitorWin.visible && monitorWin.height >= cardH)
        ? monitorWin.height
        : (monitorWin.screen && monitorWin.screen.height > 0 ? monitorWin.screen.height : Screen.height)
    property real cardX: Math.round(Math.max(0, stageW - cardW) / 2)
    property real cardY: Math.round(Math.max(0, stageH - cardH) / 2)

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
        if (stageW <= 0 || stageH <= 0) return
        let maxX = Math.max(0, stageW - cardW)
        let maxY = Math.max(0, stageH - cardH)
        if (!hasCustomPos || cardX < 0 || cardY < 0) {
            cardX = Math.round(maxX / 2)
            cardY = Math.round(maxY / 2)
        } else {
            cardX = Math.max(0, Math.min(cardX, maxX))
            cardY = Math.max(0, Math.min(cardY, maxY))
        }
    }

    onStageWChanged: clampPosition()
    onStageHChanged: clampPosition()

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
                            let maxX = Math.max(0, monitorWin.stageW - monitorWin.cardW)
                            let maxY = Math.max(0, monitorWin.stageH - monitorWin.cardH)
                            monitorWin.cardX = Math.max(0, Math.min(monitorWin.cardX + dx, maxX))
                            monitorWin.cardY = Math.max(0, Math.min(monitorWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            monitorWin.isDragging = false
                        })
                        item.forceActiveFocus()
                    }
                }
            }
        }
    }
}
