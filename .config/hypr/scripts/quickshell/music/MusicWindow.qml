import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: musicWin

    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    WlrLayershell.namespace: "qs-music"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    property bool isDetached: false
    property bool isDragging: false
    property bool animateSnap: false
    property bool heightAnimReady: false
    property bool pillHovered: false
    property bool cardHovered: false
    property real dragDistance: 0
    property real pulseGlow: 0
    property real pulseScale: 1.0

    readonly property real cardW: scaler.s(580)
    readonly property real targetCardH: (musicLoader.item ? musicLoader.item.targetMasterHeight : scaler.s(490)) + scaler.s(14)
    property real cardH: targetCardH
    readonly property real dockedX: Math.round(Math.max(0, (musicWin.width - musicWin.cardW) / 2))
    readonly property real dockedY: scaler.s(60)

    property real cardX: -1
    property real cardY: -1

    Behavior on cardH {
        enabled: musicWin.visible && musicWin.heightAnimReady
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    Behavior on cardX {
        enabled: musicWin.animateSnap && !musicWin.isDragging
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Behavior on cardY {
        enabled: musicWin.animateSnap && !musicWin.isDragging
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
        x: musicWin.isDragging ? 0 : Math.round(musicWin.cardX)
        y: musicWin.isDragging ? 0 : Math.round(musicWin.cardY)
        width: musicWin.isDragging ? musicWin.width : Math.round(musicWin.cardW)
        height: musicWin.isDragging ? musicWin.height : Math.round(musicWin.cardH)
    }

    function syncPosition() {
        if (musicWin.width <= 0 || musicWin.height <= 0) return
        if (!isDetached || cardX < 0 || cardY < 0) {
            cardX = dockedX
            cardY = dockedY
        } else {
            var maxX = Math.max(0, musicWin.width - musicWin.cardW)
            var maxY = Math.max(0, musicWin.height - musicWin.cardH)
            cardX = Math.max(0, Math.min(cardX, maxX))
            cardY = Math.max(0, Math.min(cardY, maxY))
        }
    }

    onWidthChanged: syncPosition()
    onHeightChanged: syncPosition()
    onCardHChanged: syncPosition()

    function openDocked() {
        autoHideTimer.stop()
        snapResetTimer.stop()
        animateSnap = false
        isDetached = false
        if (musicWin.width > 0 && musicWin.height > 0) {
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

    function closeMusic() {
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
            if (!musicWin.isDetached && !musicWin.isDragging && !musicWin.pillHovered && !musicWin.cardHovered) {
                musicWin.closeMusic()
            }
        }
    }

    Timer {
        id: snapResetTimer
        interval: 240
        repeat: false
        onTriggered: musicWin.animateSnap = false
    }

    Timer {
        id: heightAnimReadyTimer
        interval: 80
        repeat: false
        onTriggered: musicWin.heightAnimReady = true
    }

    ParallelAnimation {
        id: pulseAnim

        SequentialAnimation {
            NumberAnimation { target: musicWin; property: "pulseGlow"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: musicWin; property: "pulseGlow"; from: 1.0; to: 0.0; duration: 360; easing.type: Easing.OutQuad }
        }

        SequentialAnimation {
            NumberAnimation { target: musicWin; property: "pulseScale"; from: 1.0; to: 1.022; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: musicWin; property: "pulseScale"; from: 1.022; to: 1.0; duration: 280; easing.type: Easing.OutBack }
        }
    }

    onVisibleChanged: {
        if (visible) {
            heightAnimReady = false
            syncPosition()
        } else {
            heightAnimReady = false
            heightAnimReadyTimer.stop()
            isDragging = false
            isDetached = false
            animateSnap = false
            autoHideTimer.stop()
        }
    }

    IpcHandler {
        target: "music"

        function hoverEnter() {
            musicWin.pillHovered = true
            autoHideTimer.stop()
            if (musicWin.visible && musicWin.isDetached) {
                musicWin.triggerPulse()
            } else if (!musicWin.visible) {
                musicWin.openDocked()
            }
        }

        function hoverExit() {
            musicWin.pillHovered = false
            musicWin.maybeScheduleAutoHide()
        }

        function toggle() {
            if (musicWin.visible && musicWin.isDetached) {
                musicWin.redock()
            } else if (musicWin.visible) {
                musicWin.closeMusic()
            } else {
                musicWin.openDocked()
            }
        }

        function open() {
            if (musicWin.visible && musicWin.isDetached) {
                musicWin.triggerPulse()
            } else {
                musicWin.openDocked()
            }
        }

        function close() {
            musicWin.closeMusic()
        }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: musicWin.cardX
            y: musicWin.cardY
            width: musicWin.cardW
            height: musicWin.cardH
            scale: musicWin.pulseScale
            transformOrigin: Item.Center

            HoverHandler {
                id: cardHoverHandler
                onHoveredChanged: {
                    musicWin.cardHovered = hovered
                    musicWin.maybeScheduleAutoHide()
                }
            }

            Loader {
                id: musicLoader
                anchors.fill: parent
                active: musicWin.visible
                source: "MusicPopup.qml"

                onLoaded: {
                    if (item) {
                        item.standaloneWindow = true
                        item.dragContainer = dragStage
                        item.isDetached = Qt.binding(function() { return musicWin.isDetached })
                        item.pulseGlow = Qt.binding(function() { return musicWin.pulseGlow })
                        item.requestClose.connect(function() {
                            musicWin.closeMusic()
                        })
                        item.requestRedock.connect(function() {
                            musicWin.redock()
                        })
                        item.dragStarted.connect(function() {
                            autoHideTimer.stop()
                            snapResetTimer.stop()
                            musicWin.animateSnap = false
                            musicWin.dragDistance = 0
                            musicWin.isDragging = true
                        })
                        item.dragMoved.connect(function(dx, dy) {
                            musicWin.dragDistance += Math.abs(dx) + Math.abs(dy)
                            if (musicWin.dragDistance > 6 && !musicWin.isDetached) {
                                musicWin.isDetached = true
                            }
                            var maxX = Math.max(0, musicWin.width - musicWin.cardW)
                            var maxY = Math.max(0, musicWin.height - musicWin.cardH)
                            musicWin.cardX = Math.max(0, Math.min(musicWin.cardX + dx, maxX))
                            musicWin.cardY = Math.max(0, Math.min(musicWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            musicWin.isDragging = false
                            if (!musicWin.isDetached) {
                                musicWin.maybeScheduleAutoHide()
                            }
                        })
                        heightAnimReadyTimer.restart()
                    }
                }
            }
        }
    }
}
