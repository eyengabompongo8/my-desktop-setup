import QtQuick
import "../"

Item {
    id: peekBar

    required property var floatingWidget
    required property var mocha
    required property var mainHitArea
    required property var peekHideTimer

    property alias peekMouse: peekMouse

    width: floatingWidget.s(14)
    height: floatingWidget.s(88)

    property real targetPeekWidth: (floatingWidget.isPeekVisible && !floatingWidget.isSidebarVisible) ? floatingWidget.s(14) : 0
    property real animPeekWidth: targetPeekWidth
    Behavior on animPeekWidth {
        enabled: !floatingWidget.disableAnim
        SpringAnimation {
            spring: 3.8
            damping: 0.32
            epsilon: 0.25
        }
    }

    property real targetPeekHeight: (floatingWidget.isPeekVisible && !floatingWidget.isSidebarVisible) ? height : 0
    property real animPeekHeight: targetPeekHeight
    Behavior on animPeekHeight {
        enabled: !floatingWidget.disableAnim
        SpringAnimation {
            spring: 3.4
            damping: 0.30
            epsilon: 0.25
        }
    }

    transformOrigin: Item.Center
    rotation: floatingWidget.targetRotation
    Behavior on rotation { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }

    property real visualDragOffset: {
        if (!peekMouse.pressed) return 0;
        return Math.max(-floatingWidget.s(15), Math.min(peekMouse.currentDragDelta, floatingWidget.s(15)));
    }

    x: {
        if (floatingWidget.activeEdge === "left") return visualDragOffset;
        if (floatingWidget.activeEdge === "right") return floatingWidget.width - width - visualDragOffset;
        if (floatingWidget.activeEdge === "bottom") return floatingWidget.clampedCenterX - width / 2;
        return 0;
    }

    y: {
        if (floatingWidget.activeEdge === "bottom") return floatingWidget.height - height / 2 - width / 2 - visualDragOffset;
        if (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") return floatingWidget.clampedCenterY - height / 2;
        return 0;
    }

    // Snap directly to cursor when hidden; only glide smoothly while already visible on the same edge
    Behavior on x { enabled: !floatingWidget.disableAnim && floatingWidget.isPeekVisible && !peekMouse.pressed; SpringAnimation { spring: 3.6; damping: 0.34; epsilon: 0.25 } }
    Behavior on y { enabled: !floatingWidget.disableAnim && floatingWidget.isPeekVisible && !peekMouse.pressed; SpringAnimation { spring: 3.6; damping: 0.34; epsilon: 0.25 } }

    Item {
        id: peekVisual
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, peekBar.animPeekWidth)
        height: Math.max(0, peekBar.animPeekHeight)

        readonly property real peekProgress: Math.max(0, Math.min(1.0, Math.min(peekBar.animPeekWidth / floatingWidget.s(10), peekBar.animPeekHeight / floatingWidget.s(30))))
        opacity: peekProgress * (0.85 + 0.15 * floatingWidget.edgeCharge)
        scale: 0.94 + 0.06 * peekProgress
        transformOrigin: Item.Left
        visible: peekBar.animPeekWidth > 1 && peekBar.animPeekHeight > 1

        SideIslandBackground {
            id: peekBg
            overshootExtension: floatingWidget.s(40)
            pillWidth: parent.width
            pillHeight: parent.height
            earRadius: floatingWidget.s(10)
            cornerRadius: floatingWidget.s(8)
            fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.78)
            strokeColor: Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.18 + 0.45 * floatingWidget.edgeCharge)
            strokeWidth: floatingWidget.s(1.2)
            Behavior on fillColor { ColorAnimation { duration: 180 } }
        }

        // Visual Dwell Charge Indicator (fills symmetrically from center as you hold the edge)
        Item {
            anchors.fill: parent
            clip: true

            // Subtle track
            Rectangle {
                id: chargeTrack
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: floatingWidget.s(1)
                width: floatingWidget.s(3.5)
                height: floatingWidget.s(54)
                radius: width / 2
                color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.16)

                // Soft glowing aura around the fill as it charges
                Rectangle {
                    anchors.centerIn: chargeFill
                    width: chargeFill.width + floatingWidget.s(4)
                    height: chargeFill.height + floatingWidget.s(4)
                    radius: width / 2
                    color: Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.25 * floatingWidget.edgeCharge)
                    visible: floatingWidget.edgeCharge > 0.05
                }

                // Active mauve charge bar
                Rectangle {
                    id: chargeFill
                    anchors.centerIn: parent
                    width: parent.width
                    height: floatingWidget.s(8) + (parent.height - floatingWidget.s(8)) * Math.max(0, Math.min(1.0, floatingWidget.edgeCharge))
                    radius: width / 2
                    color: mocha.mauve
                }
            }
        }
    }

    MouseArea {
        id: peekMouse
        anchors.fill: parent
        anchors.margins: -floatingWidget.s(10)
        hoverEnabled: true
        enabled: floatingWidget.isPeekVisible || pressed

        property real startGlobalX: 0
        property real startGlobalY: 0
        property real currentDragDelta: 0

        onEntered: {
            floatingWidget.isPeekVisible = true;
            peekHideTimer.stop();
            if (mainHitArea && mainHitArea.chargeAnim && !mainHitArea.chargeAnim.running && floatingWidget.edgeCharge < 1.0 && !floatingWidget.isSidebarVisible) {
                mainHitArea.chargeAnim.from = floatingWidget.edgeCharge;
                mainHitArea.chargeAnim.restart();
            }
        }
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
                if (mainHitArea && mainHitArea.chargeAnim) mainHitArea.chargeAnim.stop();
                floatingWidget.edgeCharge = 0.0;
                floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos);
                floatingWidget.isExpanded = true;
            } else if (delta < -floatingWidget.s(10) && floatingWidget.isPeekVisible) {
                if (mainHitArea && mainHitArea.chargeAnim) mainHitArea.chargeAnim.stop();
                floatingWidget.edgeCharge = 0.0;
                floatingWidget.isPeekVisible = false;
            }
        }

        onReleased: {
            currentDragDelta = 0;
            peekHideTimer.restart();
        }

        onClicked: {
            if (mainHitArea && mainHitArea.chargeAnim) mainHitArea.chargeAnim.stop();
            floatingWidget.edgeCharge = 0.0;
            floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos);
        }
    }
}
