import QtQuick
import "../"

Item {
    id: mainHitArea
    anchors.fill: parent

    required property var floatingWidget

    property alias peekHideTimer: peekHideTimer
    property alias peekShowTimer: peekShowTimer
    readonly property bool anyEdgeHovered: leftEdge.containsMouse || rightEdge.containsMouse || bottomEdge.containsMouse

    Timer {
        id: peekHideTimer
        interval: 50
        onTriggered: {
            if (floatingWidget.peekMouse && floatingWidget.peekMouse.pressed) {
                peekHideTimer.restart();
                return;
            }
            if ((!floatingWidget.peekMouse || !floatingWidget.peekMouse.containsMouse) &&
                !leftEdge.containsMouse && !rightEdge.containsMouse && !bottomEdge.containsMouse) {
                floatingWidget.isPeekVisible = false;
            }
        }
    }

    Timer {
        id: peekShowTimer
        interval: 300
        property string pendingShowEdge: ""
        property real pendingShowPos: 0
        onTriggered: {
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar(pendingShowEdge, pendingShowPos);
            } else {
                floatingWidget.showPeek(pendingShowEdge, pendingShowPos);
            }
        }
    }

    MouseArea {
        id: leftEdge
        x: 0; y: 0; width: 1; height: floatingWidget.height
        hoverEnabled: true
        onEntered: {
            peekHideTimer.stop();
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar("left", mouseY + y);
            } else if (floatingWidget.isPeekVisible) {
                floatingWidget.showPeek("left", mouseY + y);
            } else {
                peekShowTimer.pendingShowEdge = "left";
                peekShowTimer.pendingShowPos = mouseY + y;
                peekShowTimer.restart();
            }
        }
        onPositionChanged: mouse => {
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar("left", mouse.y + y);
            } else if (floatingWidget.isPeekVisible) {
                floatingWidget.showPeek("left", mouse.y + y);
            } else {
                peekShowTimer.pendingShowPos = mouse.y + y;
            }
        }
        onExited: {
            peekShowTimer.stop();
            peekHideTimer.restart();
        }
    }

    MouseArea {
        id: rightEdge
        x: floatingWidget.width - 1; y: 0; width: 1; height: floatingWidget.height
        hoverEnabled: true
        onEntered: {
            peekHideTimer.stop();
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar("right", mouseY + y);
            } else if (floatingWidget.isPeekVisible) {
                floatingWidget.showPeek("right", mouseY + y);
            } else {
                peekShowTimer.pendingShowEdge = "right";
                peekShowTimer.pendingShowPos = mouseY + y;
                peekShowTimer.restart();
            }
        }
        onPositionChanged: mouse => {
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar("right", mouse.y + y);
            } else if (floatingWidget.isPeekVisible) {
                floatingWidget.showPeek("right", mouse.y + y);
            } else {
                peekShowTimer.pendingShowPos = mouse.y + y;
            }
        }
        onExited: {
            peekShowTimer.stop();
            peekHideTimer.restart();
        }
    }

    MouseArea {
        id: bottomEdge
        x: 0; y: floatingWidget.height - 1; width: floatingWidget.width; height: 1
        hoverEnabled: true
        onEntered: {
            peekHideTimer.stop();
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar("bottom", mouseX + x);
            } else if (floatingWidget.isPeekVisible) {
                floatingWidget.showPeek("bottom", mouseX + x);
            } else {
                peekShowTimer.pendingShowEdge = "bottom";
                peekShowTimer.pendingShowPos = mouseX + x;
                peekShowTimer.restart();
            }
        }
        onPositionChanged: mouse => {
            if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                floatingWidget.showSidebar("bottom", mouse.x + x);
            } else if (floatingWidget.isPeekVisible) {
                floatingWidget.showPeek("bottom", mouse.x + x);
            } else {
                peekShowTimer.pendingShowPos = mouse.x + x;
            }
        }
        onExited: {
            peekShowTimer.stop();
            peekHideTimer.restart();
        }
    }
}