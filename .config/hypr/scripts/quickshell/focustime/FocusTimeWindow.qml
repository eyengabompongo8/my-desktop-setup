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
    readonly property real cardH: scaler.s(540)
    readonly property real stageW: (focusWin.visible && focusWin.width >= cardW)
        ? focusWin.width
        : (focusWin.screen && focusWin.screen.width > 0 ? focusWin.screen.width : Screen.width)
    readonly property real stageH: (focusWin.visible && focusWin.height >= cardH)
        ? focusWin.height
        : (focusWin.screen && focusWin.screen.height > 0 ? focusWin.screen.height : Screen.height)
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
        x: focusWin.isDragging ? 0 : Math.round(focusWin.cardX)
        y: focusWin.isDragging ? 0 : Math.round(focusWin.cardY)
        width: focusWin.isDragging ? focusWin.width : Math.round(focusWin.cardW)
        height: focusWin.isDragging ? focusWin.height : Math.round(focusWin.cardH)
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
                            let maxX = Math.max(0, focusWin.stageW - focusWin.cardW)
                            let maxY = Math.max(0, focusWin.stageH - focusWin.cardH)
                            focusWin.cardX = Math.max(0, Math.min(focusWin.cardX + dx, maxX))
                            focusWin.cardY = Math.max(0, Math.min(focusWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            focusWin.isDragging = false
                        })
                        item.forceActiveFocus()
                    }
                }
            }
        }
    }
}
