import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: nbaWin

    Scaler {
        id: scaler
        currentWidth: Screen.width
        currentHeight: Screen.height
    }

    WlrLayershell.namespace: "qs-nba"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    property bool isDetached: false
    property bool isDragging: false
    property bool animateSnap: false
    property bool pillHovered: false
    property bool cardHovered: false
    property real dragDistance: 0
    property real pulseGlow: 0
    property real pulseScale: 1.0

    readonly property real cardW: scaler.s(740)
    readonly property real cardH: scaler.s(526)
    readonly property real dockedX: Math.round(Math.max(0, (nbaWin.width - nbaWin.cardW) / 2))
    readonly property real dockedY: scaler.s(60)

    property real cardX: -1
    property real cardY: -1

    Behavior on cardX {
        enabled: nbaWin.animateSnap && !nbaWin.isDragging
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Behavior on cardY {
        enabled: nbaWin.animateSnap && !nbaWin.isDragging
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    focusable: false
    color: "transparent"
    visible: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        x: nbaWin.isDragging ? 0 : Math.round(nbaWin.cardX)
        y: nbaWin.isDragging ? 0 : Math.round(nbaWin.cardY)
        width: nbaWin.isDragging ? nbaWin.width : Math.round(nbaWin.cardW)
        height: nbaWin.isDragging ? nbaWin.height : Math.round(nbaWin.cardH)
    }

    function syncPosition() {
        if (nbaWin.width <= 0 || nbaWin.height <= 0) return
        if (!isDetached || cardX < 0 || cardY < 0) {
            cardX = dockedX
            cardY = dockedY
        } else {
            var maxX = Math.max(0, nbaWin.width - nbaWin.cardW)
            var maxY = Math.max(0, nbaWin.height - nbaWin.cardH)
            cardX = Math.max(0, Math.min(cardX, maxX))
            cardY = Math.max(0, Math.min(cardY, maxY))
        }
    }

    onWidthChanged: syncPosition()
    onHeightChanged: syncPosition()

    function openDocked() {
        autoHideTimer.stop()
        snapResetTimer.stop()
        animateSnap = false
        isDetached = false
        if (nbaWin.width > 0 && nbaWin.height > 0) {
            cardX = dockedX
            cardY = dockedY
        }
        visible = true
    }

    function redock() {
        autoHideTimer.stop()
        isDetached = false
        animateSnap = true
        cardX = dockedX
        cardY = dockedY
        snapResetTimer.restart()
    }

    function closeNba() {
        autoHideTimer.stop()
        snapResetTimer.stop()
        animateSnap = false
        isDragging = false
        isDetached = false
        pillHovered = false
        cardHovered = false
        visible = false
    }

    function triggerPulse() {
        pulseAnim.restart()
    }

    function maybeScheduleAutoHide() {
        if (visible && !isDetached && !isDragging && !pillHovered && !cardHovered) {
            autoHideTimer.restart()
        } else {
            autoHideTimer.stop()
        }
    }

    Timer {
        id: autoHideTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (!nbaWin.isDetached && !nbaWin.isDragging && !nbaWin.pillHovered && !nbaWin.cardHovered) {
                nbaWin.closeNba()
            }
        }
    }

    Timer {
        id: snapResetTimer
        interval: 240
        repeat: false
        onTriggered: nbaWin.animateSnap = false
    }

    ParallelAnimation {
        id: pulseAnim

        SequentialAnimation {
            NumberAnimation { target: nbaWin; property: "pulseGlow"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: nbaWin; property: "pulseGlow"; from: 1.0; to: 0.0; duration: 360; easing.type: Easing.OutQuad }
        }

        SequentialAnimation {
            NumberAnimation { target: nbaWin; property: "pulseScale"; from: 1.0; to: 1.022; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: nbaWin; property: "pulseScale"; from: 1.022; to: 1.0; duration: 280; easing.type: Easing.OutBack }
        }
    }

    onVisibleChanged: {
        if (visible) {
            syncPosition()
        } else {
            isDragging = false
            isDetached = false
            animateSnap = false
            autoHideTimer.stop()
        }
    }

    IpcHandler {
        target: "nba"

        function pulseIfDetached() {
            if (nbaWin.visible && nbaWin.isDetached) {
                nbaWin.triggerPulse()
            }
        }

        function hoverEnter() {
            nbaWin.pillHovered = true
            autoHideTimer.stop()
            if (nbaWin.visible && nbaWin.isDetached) {
                nbaWin.triggerPulse()
            } else if (!nbaWin.visible) {
                nbaWin.openDocked()
            }
        }

        function hoverExit() {
            nbaWin.pillHovered = false
            nbaWin.maybeScheduleAutoHide()
        }

        function toggle() {
            if (nbaWin.visible && nbaWin.isDetached) {
                nbaWin.redock()
            } else if (nbaWin.visible) {
                nbaWin.closeNba()
            } else {
                nbaWin.openDocked()
            }
        }

        function open() {
            if (nbaWin.visible && nbaWin.isDetached) {
                nbaWin.triggerPulse()
            } else {
                nbaWin.openDocked()
            }
        }

        function close() {
            nbaWin.closeNba()
        }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: nbaWin.cardX
            y: nbaWin.cardY
            width: nbaWin.cardW
            height: nbaWin.cardH
            scale: nbaWin.pulseScale
            transformOrigin: Item.Center

            HoverHandler {
                id: cardHoverHandler
                onHoveredChanged: {
                    nbaWin.cardHovered = hovered
                    nbaWin.maybeScheduleAutoHide()
                }
            }

            Loader {
                id: nbaLoader
                anchors.fill: parent
                active: nbaWin.visible
                source: "NbaPopup.qml"

                onLoaded: {
                    if (item) {
                        item.standaloneWindow = true
                        item.dragContainer = dragStage
                        item.isDetached = Qt.binding(function() { return nbaWin.isDetached })
                        item.pulseGlow = Qt.binding(function() { return nbaWin.pulseGlow })
                        item.requestClose.connect(function() {
                            nbaWin.closeNba()
                        })
                        item.requestRedock.connect(function() {
                            nbaWin.redock()
                        })
                        item.dragStarted.connect(function() {
                            autoHideTimer.stop()
                            snapResetTimer.stop()
                            nbaWin.animateSnap = false
                            nbaWin.dragDistance = 0
                            nbaWin.isDragging = true
                        })
                        item.dragMoved.connect(function(dx, dy) {
                            nbaWin.dragDistance += Math.abs(dx) + Math.abs(dy)
                            if (nbaWin.dragDistance > 6 && !nbaWin.isDetached) {
                                nbaWin.isDetached = true
                            }
                            var maxX = Math.max(0, nbaWin.width - nbaWin.cardW)
                            var maxY = Math.max(0, nbaWin.height - nbaWin.cardH)
                            nbaWin.cardX = Math.max(0, Math.min(nbaWin.cardX + dx, maxX))
                            nbaWin.cardY = Math.max(0, Math.min(nbaWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            nbaWin.isDragging = false
                            if (!nbaWin.isDetached) {
                                nbaWin.maybeScheduleAutoHide()
                            }
                        })
                    }
                }
            }
        }
    }
}
