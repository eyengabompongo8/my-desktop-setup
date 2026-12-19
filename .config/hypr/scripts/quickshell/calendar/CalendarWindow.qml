import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: calWin

    Scaler {
        id: scaler
        currentWidth: Screen.width
        currentHeight: Screen.height
    }

    WlrLayershell.namespace: "qs-calendar"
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
        enabled: !calWin.instantHide
        NumberAnimation {
            duration: calWin.isOpen ? 160 : 120
            easing.type: calWin.isOpen ? Easing.OutCubic : Easing.InCubic
        }
    }

    readonly property real cardW: calendarLoader.item ? calendarLoader.item.targetMasterWidth : scaler.s(720)
    readonly property real cardH: calendarLoader.item ? calendarLoader.item.targetMasterHeight : scaler.s(308)
    readonly property real dockedX: Math.round(Math.max(0, (calWin.width - calWin.cardW) / 2))
    readonly property real dockedY: scaler.s(60)

    property real cardX: -1
    property real cardY: -1

    Behavior on cardX {
        enabled: calWin.animateSnap && !calWin.isDragging
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Behavior on cardY {
        enabled: calWin.animateSnap && !calWin.isDragging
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
        x: !calWin.isOpen ? 0 : (calWin.isDragging ? 0 : Math.round(calWin.cardX))
        y: !calWin.isOpen ? 0 : (calWin.isDragging ? 0 : Math.round(calWin.cardY))
        width: !calWin.isOpen ? 0 : (calWin.isDragging ? calWin.width : Math.round(calWin.cardW))
        height: !calWin.isOpen ? 0 : (calWin.isDragging ? calWin.height : Math.round(calWin.cardH))
    }

    function syncPosition() {
        if (calWin.width <= 0 || calWin.height <= 0) return
        if (!isDetached || cardX < 0 || cardY < 0) {
            cardX = dockedX
            cardY = dockedY
        } else {
            var maxX = Math.max(0, calWin.width - calWin.cardW)
            var maxY = Math.max(0, calWin.height - calWin.cardH)
            cardX = Math.max(0, Math.min(cardX, maxX))
            cardY = Math.max(0, Math.min(cardY, maxY))
        }
    }

    onWidthChanged: syncPosition()
    onHeightChanged: syncPosition()
    onCardWChanged: syncPosition()
    onCardHChanged: syncPosition()

    function openDocked() {
        autoHideTimer.stop()
        snapResetTimer.stop()
        animateSnap = false
        isDetached = false
        instantHide = false
        hasOpened = true
        if (calWin.width > 0 && calWin.height > 0) {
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

    function closeCalendar() {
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
            closeCalendar()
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
            if (!calWin.isDetached && !calWin.isDragging && !calWin.pillHovered && !calWin.cardHovered) {
                calWin.closeCalendar()
            }
        }
    }

    Timer {
        id: snapResetTimer
        interval: 240
        repeat: false
        onTriggered: calWin.animateSnap = false
    }

    ParallelAnimation {
        id: pulseAnim

        SequentialAnimation {
            NumberAnimation { target: calWin; property: "pulseGlow"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: calWin; property: "pulseGlow"; from: 1.0; to: 0.0; duration: 360; easing.type: Easing.OutQuad }
        }

        SequentialAnimation {
            NumberAnimation { target: calWin; property: "pulseScale"; from: 1.0; to: 1.022; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: calWin; property: "pulseScale"; from: 1.022; to: 1.0; duration: 280; easing.type: Easing.OutBack }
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
        target: "calendar"

        function hoverEnter() { calWin.hoverEnter() }
        function hoverExit() { calWin.hoverExit() }
        function toggle() { calWin.toggle() }
        function open() { calWin.open() }
        function close() { calWin.closeCalendar() }
    }

    Item {
        id: dragStage
        anchors.fill: parent

        Item {
            id: cardContainer
            x: calWin.cardX
            y: calWin.cardY - (calWin.isDetached ? 0 : (1.0 - calWin.revealProgress) * scaler.s(8))
            width: calWin.cardW
            height: calWin.cardH
            opacity: calWin.revealProgress
            scale: (0.96 + 0.04 * calWin.revealProgress) * calWin.pulseScale
            transformOrigin: calWin.isDetached ? Item.Center : Item.Top

            HoverHandler {
                id: cardHoverHandler
                onHoveredChanged: {
                    calWin.cardHovered = hovered
                    calWin.maybeScheduleAutoHide()
                }
            }

            Loader {
                id: calendarLoader
                anchors.fill: parent
                active: calWin.hasOpened
                source: "CalendarPopup.qml"

                onLoaded: {
                    if (item) {
                        item.standaloneWindow = true
                        item.dragContainer = dragStage
                        item.isDetached = Qt.binding(function() { return calWin.isDetached })
                        item.hostActive = Qt.binding(function() { return calWin.isOpen })
                        item.pulseGlow = Qt.binding(function() { return calWin.pulseGlow })
                        item.requestClose.connect(function() {
                            calWin.closeCalendar()
                        })
                        item.requestRedock.connect(function() {
                            calWin.redock()
                        })
                        item.dragStarted.connect(function() {
                            autoHideTimer.stop()
                            snapResetTimer.stop()
                            calWin.animateSnap = false
                            calWin.dragDistance = 0
                            calWin.isDragging = true
                        })
                        item.dragMoved.connect(function(dx, dy) {
                            calWin.dragDistance += Math.abs(dx) + Math.abs(dy)
                            if (calWin.dragDistance > 6 && !calWin.isDetached) {
                                calWin.isDetached = true
                            }
                            var maxX = Math.max(0, calWin.width - calWin.cardW)
                            var maxY = Math.max(0, calWin.height - calWin.cardH)
                            calWin.cardX = Math.max(0, Math.min(calWin.cardX + dx, maxX))
                            calWin.cardY = Math.max(0, Math.min(calWin.cardY + dy, maxY))
                        })
                        item.dragEnded.connect(function() {
                            calWin.isDragging = false
                            if (!calWin.isDetached) {
                                calWin.maybeScheduleAutoHide()
                            }
                        })
                    }
                }
            }
        }
    }
}
