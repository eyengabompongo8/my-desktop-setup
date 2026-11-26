import QtQuick
import "../"

Item {
    id: staticContentWrapper

    required property var floatingWidget
    required property var mocha
    required property var mainHitArea
    required property var hideTimer

    property alias expandMouse: expandMouse
    property alias pinMouse: pinMouse

    readonly property real iconCounterRot: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : 0)

    x: 0
    anchors.verticalCenter: parent.verticalCenter
    width: floatingWidget.sidebarW
    height: floatingWidget.baseSidebarH

    Item {
        id: innerRail
        anchors.fill: parent
        anchors.leftMargin: floatingWidget.s(7)
        anchors.rightMargin: floatingWidget.s(7)
        anchors.topMargin: floatingWidget.s(9)
        anchors.bottomMargin: floatingWidget.s(9)

        // ---------------------------------------------------------
        // CONTROL AREA (Expand/Collapse + Pin icon buttons)
        // ---------------------------------------------------------
        Item {
            id: controlArea
            width: parent.width
            height: floatingWidget.controlAreaHeight
            x: 0
            y: floatingWidget.activeEdge === "left"
                ? 0
                : floatingWidget.getTargetY(floatingWidget.tabCount, floatingWidget.activeIndex) + floatingWidget.s(6)

            Behavior on y {
                enabled: !floatingWidget.disableAnim
                SpringAnimation { spring: 3.6; damping: 0.34; epsilon: 0.25 }
            }

            // EXPAND / COLLAPSE BUTTON
            Rectangle {
                id: expandButton
                width: floatingWidget.buttonSize
                height: floatingWidget.buttonSize
                radius: floatingWidget.s(8)
                x: (parent.width - width) / 2
                y: floatingWidget.activeEdge === "left"
                    ? 0
                    : parent.height - height

                color: floatingWidget.isExpanded
                    ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.20)
                    : (expandMouse.containsMouse
                        ? Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                        : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.05))
                border.width: 1
                border.color: floatingWidget.isExpanded
                    ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.45)
                    : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.08)

                scale: expandMouse.pressed ? 0.90 : (expandMouse.containsMouse ? 1.08 : 1.0)
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on border.color { ColorAnimation { duration: 180 } }

                Text {
                    anchors.centerIn: parent
                    text: "\uF054"
                    font.family: "Font Awesome 6 Free Solid"
                    font.pixelSize: floatingWidget.s(11)
                    color: floatingWidget.isExpanded ? mocha.mauve : (expandMouse.containsMouse ? mocha.text : mocha.subtext0)
                    rotation: floatingWidget.isExpanded ? 180 : 0
                    Behavior on rotation { SpringAnimation { spring: 4.0; damping: 0.32; epsilon: 0.5 } }
                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                MouseArea {
                    id: expandMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    property real startGlobalX: 0
                    property real startGlobalY: 0
                    property bool isDragging: false

                    onEntered: hideTimer.stop()
                    onExited: floatingWidget.kickTimer()

                    onPressed: mouse => {
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        startGlobalX = gp.x;
                        startGlobalY = gp.y;
                        isDragging = false;
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        let deltaX = Math.abs(gp.x - startGlobalX);
                        let deltaY = Math.abs(gp.y - startGlobalY);
                        if (deltaX > 5 || deltaY > 5) isDragging = true;
                        floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                    }
                    onClicked: {
                        if (!isDragging) {
                            floatingWidget.isExpanded = !floatingWidget.isExpanded;
                            floatingWidget.kickTimer();
                        }
                    }
                }
            }

            // PIN BUTTON
            Rectangle {
                id: pinButton
                width: floatingWidget.buttonSize
                height: floatingWidget.buttonSize
                radius: floatingWidget.s(8)
                x: (parent.width - width) / 2
                y: floatingWidget.activeEdge === "left"
                    ? expandButton.y + expandButton.height + floatingWidget.s(8)
                    : expandButton.y - height - floatingWidget.s(8)

                color: floatingWidget.isPinned
                    ? mocha.mauve
                    : (pinMouse.pressed
                        ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.35)
                        : (pinMouse.containsMouse
                            ? Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                            : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.05)))
                border.width: 1
                border.color: floatingWidget.isPinned
                    ? mocha.mauve
                    : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.08)

                scale: pinMouse.pressed ? 0.90 : (pinMouse.containsMouse ? 1.08 : 1.0)
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on border.color { ColorAnimation { duration: 180 } }

                Text {
                    anchors.centerIn: parent
                    text: "\uF08D"
                    font.family: "Font Awesome 6 Free Solid"
                    font.pixelSize: floatingWidget.s(11)
                    rotation: staticContentWrapper.iconCounterRot + (floatingWidget.isPinned ? 0 : 35)
                    color: floatingWidget.isPinned ? mocha.crust : (pinMouse.containsMouse ? mocha.text : mocha.subtext0)
                    Behavior on rotation { SpringAnimation { spring: 4.0; damping: 0.32; epsilon: 0.5 } }
                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    property real startGlobalX: 0
                    property real startGlobalY: 0
                    property bool isDragging: false

                    onEntered: hideTimer.stop()
                    onExited: floatingWidget.kickTimer()

                    onPressed: mouse => {
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        startGlobalX = gp.x;
                        startGlobalY = gp.y;
                        isDragging = false;
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        let deltaX = Math.abs(gp.x - startGlobalX);
                        let deltaY = Math.abs(gp.y - startGlobalY);
                        if (deltaX > 5 || deltaY > 5) isDragging = true;
                        floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                    }
                    onClicked: {
                        if (!isDragging) {
                            floatingWidget.isPinned = !floatingWidget.isPinned;
                        }
                    }
                }
            }
        }

        // Subtle separator between controls and tool icons
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: floatingWidget.s(18)
            height: 1
            color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.14)
            y: floatingWidget.activeEdge === "left"
                ? (floatingWidget.controlAreaHeight + floatingWidget.s(6))
                : (floatingWidget.getTargetY(floatingWidget.tabCount, floatingWidget.activeIndex) - floatingWidget.s(1))
        }

        // Liquid sliding active indicator pill (matching TopBar workspace highlight)
        Rectangle {
            id: activeHighlight
            anchors.horizontalCenter: parent.horizontalCenter
            width: floatingWidget.h_in
            z: 0
            radius: floatingWidget.s(10)
            color: floatingWidget.isExpanded
                ? mocha.mauve
                : Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.24)
            border.width: floatingWidget.isExpanded ? 0 : 1
            border.color: Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.55)

            Behavior on color { ColorAnimation { duration: 220 } }
            Behavior on border.color { ColorAnimation { duration: 220 } }

            property int prevIdx: 0
            property int curIdx: floatingWidget.activeIndex

            onCurIdxChanged: {
                if (curIdx > prevIdx) { bottomAnim.duration = 180; topAnim.duration = 320; }
                else if (curIdx < prevIdx) { topAnim.duration = 180; bottomAnim.duration = 320; }
                prevIdx = curIdx;
            }

            property real targetTop: floatingWidget.barOffsetY + floatingWidget.getTargetY(curIdx, curIdx)
            property real targetBottom: targetTop + floatingWidget.h_ac

            property real actualTop: targetTop
            property real actualBottom: targetBottom

            Behavior on actualTop { NumberAnimation { id: topAnim; duration: 250; easing.type: Easing.OutExpo } }
            Behavior on actualBottom { NumberAnimation { id: bottomAnim; duration: 250; easing.type: Easing.OutExpo } }

            y: actualTop
            height: actualBottom - actualTop
        }

        // Tool Icon Buttons
        Repeater {
            model: floatingWidget.tabCount
            delegate: Rectangle {
                id: barPill
                property bool isActive: floatingWidget.activeIndex === index
                property bool isHovered: barMouse.containsMouse
                property bool isPressed: barMouse.pressed
                property var meta: (floatingWidget.tabMeta && index < floatingWidget.tabMeta.length)
                    ? floatingWidget.tabMeta[index]
                    : ({ icon: "\uF128", label: "" })

                anchors.horizontalCenter: parent.horizontalCenter
                width: floatingWidget.h_in
                height: floatingWidget.h_in
                radius: floatingWidget.s(10)
                z: 1

                y: floatingWidget.barOffsetY + floatingWidget.getTargetY(index, floatingWidget.activeIndex)
                Behavior on y { enabled: !floatingWidget.disableAnim; SpringAnimation { spring: 3.8; damping: 0.34; epsilon: 0.25 } }

                color: isActive
                    ? "transparent"
                    : (isPressed
                        ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.25)
                        : (isHovered
                            ? Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                            : "transparent"))
                Behavior on color { ColorAnimation { duration: 180 } }

                scale: isPressed ? 0.90 : (isHovered ? 1.10 : 1.0)
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

                Text {
                    anchors.centerIn: parent
                    text: barPill.meta.icon
                    font.family: "Font Awesome 6 Free Solid"
                    font.pixelSize: floatingWidget.s(14)
                    rotation: staticContentWrapper.iconCounterRot
                    color: barPill.isActive
                        ? (floatingWidget.isExpanded ? mocha.crust : mocha.mauve)
                        : (barPill.isHovered ? mocha.text : mocha.subtext0)
                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                MouseArea {
                    id: barMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    property real startGlobalX: 0
                    property real startGlobalY: 0
                    property bool isDragging: false

                    onEntered: { floatingWidget.hoveredBars++; hideTimer.stop(); }
                    onExited: { floatingWidget.hoveredBars = Math.max(0, floatingWidget.hoveredBars - 1); floatingWidget.kickTimer(); }

                    onPressed: mouse => {
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        startGlobalX = gp.x;
                        startGlobalY = gp.y;
                        isDragging = false;
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        let deltaX = Math.abs(gp.x - startGlobalX);
                        let deltaY = Math.abs(gp.y - startGlobalY);
                        if (deltaX > 5 || deltaY > 5) isDragging = true;
                        floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                    }
                    onClicked: {
                        if (!isDragging) {
                            if (!barPill.isActive) {
                                floatingWidget.activeIndex = index;
                                floatingWidget.isExpanded = true;
                            } else {
                                floatingWidget.isExpanded = !floatingWidget.isExpanded;
                            }
                            floatingWidget.kickTimer();
                        }
                    }
                }
            }
        }
    }
}
