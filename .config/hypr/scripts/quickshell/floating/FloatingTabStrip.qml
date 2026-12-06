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
        anchors.leftMargin: floatingWidget.s(9)
        anchors.rightMargin: floatingWidget.s(9)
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
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            // EXPAND / COLLAPSE BUTTON
            Rectangle {
                id: expandButton
                width: floatingWidget.buttonSize
                height: floatingWidget.buttonSize
                radius: floatingWidget.s(7)
                x: (parent.width - width) / 2
                y: floatingWidget.activeEdge === "left"
                    ? 0
                    : parent.height - height

                color: floatingWidget.isExpanded
                    ? Qt.alpha(mocha.mauve, 0.18)
                    : (expandMouse.containsMouse
                        ? Qt.alpha(mocha.text, 0.08)
                        : "transparent")
                border.width: 1
                border.color: floatingWidget.isExpanded
                    ? Qt.alpha(mocha.mauve, 0.35)
                    : (expandMouse.containsMouse ? Qt.alpha(mocha.text, 0.10) : "transparent")

                scale: expandMouse.pressed ? 0.96 : 1.0
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: "\uF054"
                    font.family: "Font Awesome 6 Free Solid"
                    font.pixelSize: floatingWidget.s(12)
                    color: floatingWidget.isExpanded ? mocha.mauve : (expandMouse.containsMouse ? mocha.text : mocha.subtext0)
                    rotation: floatingWidget.isExpanded ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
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
                radius: floatingWidget.s(7)
                x: (parent.width - width) / 2
                y: floatingWidget.activeEdge === "left"
                    ? expandButton.y + expandButton.height + floatingWidget.s(8)
                    : expandButton.y - height - floatingWidget.s(8)

                color: floatingWidget.isPinned
                    ? Qt.alpha(mocha.mauve, 0.22)
                    : (pinMouse.pressed
                        ? Qt.alpha(mocha.mauve, 0.16)
                        : (pinMouse.containsMouse
                            ? Qt.alpha(mocha.text, 0.08)
                            : "transparent"))
                border.width: 1
                border.color: floatingWidget.isPinned
                    ? Qt.alpha(mocha.mauve, 0.45)
                    : (pinMouse.containsMouse ? Qt.alpha(mocha.text, 0.10) : "transparent")

                scale: pinMouse.pressed ? 0.96 : 1.0
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: "\uF08D"
                    font.family: "Font Awesome 6 Free Solid"
                    font.pixelSize: floatingWidget.s(12)
                    rotation: staticContentWrapper.iconCounterRot + (floatingWidget.isPinned ? 0 : 35)
                    color: floatingWidget.isPinned ? mocha.mauve : (pinMouse.containsMouse ? mocha.text : mocha.subtext0)
                    Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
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
            color: Qt.alpha(mocha.text, 0.10)
            y: floatingWidget.activeEdge === "left"
                ? (floatingWidget.controlAreaHeight + floatingWidget.s(6))
                : (floatingWidget.getTargetY(floatingWidget.tabCount, floatingWidget.activeIndex) - floatingWidget.s(1))
        }

        // Sliding active indicator pill
        Rectangle {
            id: activeHighlight
            anchors.horizontalCenter: parent.horizontalCenter
            width: floatingWidget.h_in
            z: 0
            radius: floatingWidget.s(8)
            color: floatingWidget.isExpanded
                ? Qt.alpha(mocha.mauve, 0.22)
                : Qt.alpha(mocha.mauve, 0.14)
            border.width: 1
            border.color: Qt.alpha(mocha.mauve, floatingWidget.isExpanded ? 0.45 : 0.30)

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            property int prevIdx: 0
            property int curIdx: floatingWidget.activeIndex

            onCurIdxChanged: {
                if (curIdx > prevIdx) { bottomAnim.duration = 140; topAnim.duration = 220; }
                else if (curIdx < prevIdx) { topAnim.duration = 140; bottomAnim.duration = 220; }
                prevIdx = curIdx;
            }

            property real targetTop: floatingWidget.barOffsetY + floatingWidget.getTargetY(curIdx, curIdx)
            property real targetBottom: targetTop + floatingWidget.h_ac

            property real actualTop: targetTop
            property real actualBottom: targetBottom

            Behavior on actualTop { NumberAnimation { id: topAnim; duration: 180; easing.type: Easing.OutCubic } }
            Behavior on actualBottom { NumberAnimation { id: bottomAnim; duration: 180; easing.type: Easing.OutCubic } }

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
                radius: floatingWidget.s(8)
                z: 1

                y: floatingWidget.barOffsetY + floatingWidget.getTargetY(index, floatingWidget.activeIndex)
                Behavior on y { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                color: isActive
                    ? "transparent"
                    : (isPressed
                        ? Qt.alpha(mocha.mauve, 0.18)
                        : (isHovered
                            ? Qt.alpha(mocha.text, 0.08)
                            : "transparent"))
                Behavior on color { ColorAnimation { duration: 150 } }

                scale: isPressed ? 0.96 : 1.0
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: barPill.meta.icon
                    font.family: "Font Awesome 6 Free Solid"
                    font.pixelSize: floatingWidget.s(14)
                    rotation: staticContentWrapper.iconCounterRot
                    color: barPill.isActive
                        ? mocha.mauve
                        : (barPill.isHovered ? mocha.text : mocha.subtext0)
                    Behavior on color { ColorAnimation { duration: 150 } }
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
