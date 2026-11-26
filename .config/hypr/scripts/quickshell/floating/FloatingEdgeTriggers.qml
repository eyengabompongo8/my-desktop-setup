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
        floatingWidget.showPeek(edge, pos);
        if (!chargeAnim.running && floatingWidget.edgeCharge < 1.0) {
            chargeAnim.from = floatingWidget.edgeCharge;
            chargeAnim.restart();
        }
    }

    function cancelOrRetract() {
        peekHideTimer.restart();
    }

    NumberAnimation {
        id: chargeAnim
        target: floatingWidget
        property: "edgeCharge"
        from: 0.0
        to: 1.0
        duration: 580
        easing.type: Easing.InOutQuad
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
        x: 0; y: 0; width: 4; height: floatingWidget.height
        hoverEnabled: true
        onEntered: mainHitArea.startCharge("left", mouseY + y)
        onExited: mainHitArea.cancelOrRetract()
    }

    MouseArea {
        id: rightEdge
        x: floatingWidget.width - 4; y: 0; width: 4; height: floatingWidget.height
        hoverEnabled: true
        onEntered: mainHitArea.startCharge("right", mouseY + y)
        onExited: mainHitArea.cancelOrRetract()
    }

    MouseArea {
        id: bottomEdge
        x: 0; y: floatingWidget.height - 4; width: floatingWidget.width; height: 4
        hoverEnabled: true
        onEntered: mainHitArea.startCharge("bottom", mouseX + x)
        onExited: mainHitArea.cancelOrRetract()
    }
}
