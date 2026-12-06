import QtQuick
import "../"

Item {
    id: mainHitArea
    anchors.fill: parent

    required property var floatingWidget

    property alias peekHideTimer: peekHideTimer
    property alias chargeAnim: chargeAnim
    readonly property bool anyEdgeHovered: leftEdge.containsMouse || rightEdge.containsMouse || bottomEdge.containsMouse
    readonly property bool isHoldingTrigger: anyEdgeHovered || (floatingWidget.peekMouse && (floatingWidget.peekMouse.containsMouse || floatingWidget.peekMouse.pressed))

    property string pendingEdge: ""
    property real pendingPos: 0

    function startCharge(edge, pos) {
        peekHideTimer.stop();
        if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
            // Stay anchored in place on the current edge; only relocate if switching edges while unpinned & collapsed
            if (floatingWidget.activeEdge !== edge && !floatingWidget.isExpanded && !floatingWidget.isPinned) {
                floatingWidget.showSidebar(edge, pos);
            }
            return;
        }
        // Keep the charging clue anchored where it first appeared on this edge
        if (floatingWidget.isPeekVisible && floatingWidget.activeEdge === edge) {
            if (!chargeAnim.running && floatingWidget.edgeCharge < 1.0) {
                chargeAnim.from = floatingWidget.edgeCharge;
                chargeAnim.restart();
            }
            return;
        }
        pendingEdge = edge;
        pendingPos = pos;
        peekDelayTimer.restart();
    }

    function cancelOrRetract() {
        peekDelayTimer.stop();
        peekHideTimer.restart();
    }

    Timer {
        id: peekDelayTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!mainHitArea.anyEdgeHovered || floatingWidget.isSidebarVisible) return;
            floatingWidget.showPeek(mainHitArea.pendingEdge, mainHitArea.pendingPos);
            if (!chargeAnim.running && floatingWidget.edgeCharge < 1.0) {
                chargeAnim.from = floatingWidget.edgeCharge;
                chargeAnim.restart();
            }
        }
    }

    NumberAnimation {
        id: chargeAnim
        target: floatingWidget
        property: "edgeCharge"
        from: 0.0
        to: 1.0
        duration: 900
        easing.type: Easing.OutCubic
        onFinished: {
            if (floatingWidget.edgeCharge >= 0.99 && mainHitArea.isHoldingTrigger && !floatingWidget.isSidebarVisible) {
                floatingWidget.edgeCharge = 0.0;
                floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos);
            }
        }
    }

    Timer {
        id: peekHideTimer
        interval: 90
        onTriggered: {
            if (floatingWidget.peekMouse && floatingWidget.peekMouse.pressed) {
                peekHideTimer.restart();
                return;
            }
            if (!mainHitArea.isHoldingTrigger) {
                chargeAnim.stop();
                floatingWidget.edgeCharge = 0.0;
                floatingWidget.isPeekVisible = false;
            }
        }
    }

    MouseArea {
        id: leftEdge
        x: 0; y: 0; width: 1; height: floatingWidget.height
        hoverEnabled: true
        onEntered: mainHitArea.startCharge("left", mouseY + y)
        onExited: mainHitArea.cancelOrRetract()
    }

    MouseArea {
        id: rightEdge
        x: floatingWidget.width - 1; y: 0; width: 1; height: floatingWidget.height
        hoverEnabled: true
        onEntered: mainHitArea.startCharge("right", mouseY + y)
        onExited: mainHitArea.cancelOrRetract()
    }

    MouseArea {
        id: bottomEdge
        x: 0; y: floatingWidget.height - 1; width: floatingWidget.width; height: 1
        hoverEnabled: true
        onEntered: mainHitArea.startCharge("bottom", mouseX + x)
        onExited: mainHitArea.cancelOrRetract()
    }
}
