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

    signal dockedOpened()

    property bool isOpen: false
    property bool hasOpened: false
    property bool instantHide: false
    property bool isDetached: false
    property bool isDragging: false
    property bool animateSnap: false
    property bool pillHovered: false
    property bool cardHovered: false
    property real dragDistance: 0
    property real pulseGlow: 0
    property real pulseScale: 1.0

    property real revealProgress: isOpen ? 1.0 : 0.0
    Behavior on revealProgress {
        enabled: !nbaWin.instantHide
        NumberAnimation {
            duration: nbaWin.isOpen ? 160 : 120
            easing.type: nbaWin.isOpen ? Easing.OutCubic : Easing.InCubic
        }
    }

    readonly property real cardW: scaler.s(740)
    readonly property real cardH: scaler.s(500)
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
    visible: isOpen || revealProgress > 0.01

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        x: !nbaWin.isOpen ? 0 : (nbaWin.isDragging ? 0 : Math.round(nbaWin.cardX))
        y: !nbaWin.isOpen ? 0 : (nbaWin.isDragging ? 0 : Math.round(nbaWin.cardY))
        width: !nbaWin.isOpen ? 0 : (nbaWin.isDragging ? nbaWin.width : Math.round(nbaWin.cardW))
        height: !nbaWin.isOpen ? 0 : (nbaWin.isDragging ? nbaWin.height : Math.round(nbaWin.cardH))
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
        instantHide = false
        hasOpened = true
        if (nbaWin.width > 0 && nbaWin.height > 0) {
            cardX = dockedX
            cardY = dockedY
        }
        isOpen = true
        dockedOpened()
    }

    function redock() {
        autoHideTimer.stop()
        isDetached = false
        animateSnap = true
        cardX = dockedX
        cardY = dockedY
        snapResetTimer.restart()
        dockedOpened()
    }

    function closeNba() {
        autoHideTimer.stop()
        snapResetTimer.stop()
        animateSnap = false
        isDragging = false
        pillHovered = false
        cardHovered = false
        isOpen = false
    }

    function closeImmediate() {
        autoHideTimer.stop()
        snapResetTimer.stop()
        animateSnap = false
        isDragging = false
        isDetached = false
        pillHovered = false
        cardHovered = false
        instantHide = true
        isOpen = false
        instantHide = false
    }

    function closeIfDocked() {
        if ((isOpen || visible) && !isDetached) {
            closeImmediate()
        }
    }

    function pulseIfDetached() {
        if (isOpen && isDetached) {
            triggerPulse()
        }
    }

    function hoverEnter() {
        pillHovered = true
        autoHideTimer.stop()
        if (isOpen && isDetached) {
            triggerPulse()
        } else if (!isOpen) {
            openDocked()
        }
    }

    function hoverExit() {
        pillHovered = false
        maybeScheduleAutoHide()
    }

    function toggle() {
        if (isOpen && isDetached) {
            redock()
        } else if (isOpen) {
            closeNba()
        } else {
            openDocked()
        }
    }

    function open() {
        if (isOpen && isDetached) {
            triggerPulse()
        } else {
            openDocked()
        }
    }

    function triggerPulse() {
        pulseAnim.restart()
    }

    function maybeScheduleAutoHide() {
        if (isOpen && !isDetached && !isDragging && !pillHovered && !cardHovered) {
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

        function pulseIfDetached() { nbaWin.pulseIfDetached() }
        function hoverEnter() { nbaWin.hoverEnter() }
        function hoverExit() { nbaWin.hoverExit() }
        function toggle() { nbaWin.toggle() }
        function open() { nbaWin.open() }
        function close() { nbaWin.closeNba() }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: nbaWin.cardX
            y: nbaWin.cardY - (nbaWin.isDetached ? 0 : (1.0 - nbaWin.revealProgress) * scaler.s(8))
            width: nbaWin.cardW
            height: nbaWin.cardH
            opacity: nbaWin.revealProgress
            scale: (0.96 + 0.04 * nbaWin.revealProgress) * nbaWin.pulseScale
            transformOrigin: nbaWin.isDetached ? Item.Center : Item.Top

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
                active: nbaWin.hasOpened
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
