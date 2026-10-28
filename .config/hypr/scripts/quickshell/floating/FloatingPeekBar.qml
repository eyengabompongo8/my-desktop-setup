import QtQuick
import "../"

Item {
    id: peekBar

    required property var floatingWidget
    required property var mocha
    required property var mainHitArea
    required property var peekHideTimer

    property alias peekMouse: peekMouse

    width: floatingWidget.s(16)
    height: Math.max(floatingWidget.s(24), floatingWidget.baseSidebarH - floatingWidget.s(20))

    transformOrigin: Item.Center
    rotation: floatingWidget.targetRotation
    Behavior on rotation { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

    opacity: (floatingWidget.isPeekVisible && !floatingWidget.isSidebarVisible) ? (peekMouse.containsMouse || peekMouse.pressed ? 1.0 : 0.75) : 0.0
    scale: floatingWidget.isPeekVisible ? 1.0 : 0.6

    Behavior on opacity { NumberAnimation { duration: 250 } }
    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }

    property real visualDragOffset: {
        if (!peekMouse.pressed) return 0;
        return Math.max(-floatingWidget.s(15), Math.min(peekMouse.currentDragDelta, floatingWidget.s(15)));
    }

    x: {
        let offscreen = 0, visibleX = 0;
        if (floatingWidget.activeEdge === "left") {
            offscreen = -width - floatingWidget.s(15);
            visibleX = 0;
            return (floatingWidget.isPeekVisible ? visibleX : offscreen) + visualDragOffset;
        }
        if (floatingWidget.activeEdge === "right") {
            offscreen = floatingWidget.width + floatingWidget.s(15);
            visibleX = floatingWidget.width - width;
            return (floatingWidget.isPeekVisible ? visibleX : offscreen) - visualDragOffset;
        }
        if (floatingWidget.activeEdge === "bottom") return floatingWidget.clampedCenterX - width / 2;
        return 0;
    }

    y: {
        let offscreen = 0, visibleY = 0;
        if (floatingWidget.activeEdge === "bottom") {
            offscreen = floatingWidget.height + floatingWidget.s(15);
            visibleY = floatingWidget.height - height / 2 - width / 2;
            return (floatingWidget.isPeekVisible ? visibleY : offscreen) - visualDragOffset;
        }
        if (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") return floatingWidget.clampedCenterY - height / 2;
        return 0;
    }

    Behavior on x { enabled: !floatingWidget.disableAnim && !peekMouse.pressed; NumberAnimation { duration: 350; easing.type: Easing.OutExpo } }
    Behavior on y { enabled: !floatingWidget.disableAnim && !peekMouse.pressed; NumberAnimation { duration: 350; easing.type: Easing.OutExpo } }

    SideIslandBackground {
        id: peekBg
        overshootExtension: floatingWidget.s(40)
        pillWidth: parent.width
        pillHeight: parent.height
        earRadius: floatingWidget.s(10)
        cornerRadius: floatingWidget.s(8)
        fillColor: (peekMouse.containsMouse || peekMouse.pressed) ? Qt.tint(mocha.base, Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.4)) : mocha.base
        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, (peekMouse.containsMouse || peekMouse.pressed) ? 0.22 : 0.12)
        strokeWidth: floatingWidget.s(1.2)
        Behavior on fillColor { ColorAnimation { duration: 200 } }
        Behavior on strokeColor { ColorAnimation { duration: 200 } }
    }

    // Inner accent drag indicator pill
    Rectangle {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: floatingWidget.s(1)
        width: floatingWidget.s(3.5)
        height: Math.min(parent.height * 0.45, floatingWidget.s(28))
        radius: width / 2
        color: (peekMouse.containsMouse || peekMouse.pressed) ? mocha.mauve : Qt.darker(mocha.mauve, 1.8)
        Behavior on color { ColorAnimation { duration: 200 } }
    }

    MouseArea {
        id: peekMouse
        anchors.fill: parent
        anchors.margins: -floatingWidget.s(15)
        hoverEnabled: true
        enabled: floatingWidget.isPeekVisible || pressed

        property real startGlobalX: 0
        property real startGlobalY: 0
        property real currentDragDelta: 0

        onEntered: { floatingWidget.isPeekVisible = true; peekHideTimer.stop(); }
        onExited: { if (!pressed) peekHideTimer.restart(); }

        onPressed: mouse => {
            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
            startGlobalX = gp.x;
            startGlobalY = gp.y;
            currentDragDelta = 0;
            floatingWidget.useGraceTimer = true;
        }

        onPositionChanged: mouse => {
            if (!pressed) return;

            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
            let delta = 0;

            if (floatingWidget.activeEdge === "left") delta = gp.x - startGlobalX;
            else if (floatingWidget.activeEdge === "right") delta = startGlobalX - gp.x;
            else if (floatingWidget.activeEdge === "bottom") delta = startGlobalY - gp.y;

            currentDragDelta = delta;

            if (delta > floatingWidget.s(15) && !floatingWidget.isExpanded) {
                floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos);
                floatingWidget.isExpanded = true;
            } else if (delta < -floatingWidget.s(10) && floatingWidget.isPeekVisible) {
                floatingWidget.isPeekVisible = false;
            }
        }

        onReleased: {
            currentDragDelta = 0;
            peekHideTimer.restart();
        }

        onClicked: floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos)
    }
}