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

    x: 0
    anchors.verticalCenter: parent.verticalCenter
    width: floatingWidget.sidebarW
    height: floatingWidget.baseSidebarH

    Item {
        anchors.fill: parent
        anchors.margins: floatingWidget.s(8)

        // ---------------------------------------------------------
        // CONTROL AREA (expand + pin buttons)
        // ---------------------------------------------------------
        Item {
            id: controlArea
            width: parent.width
            height: floatingWidget.controlAreaHeight
            x: 0
            y: floatingWidget.activeEdge === "left"
                ? 0
                : floatingWidget.getTargetY(floatingWidget.tabCount, floatingWidget.activeIndex)

            Behavior on y {
                enabled: !floatingWidget.disableAnim
                NumberAnimation { duration: 350; easing.type: Easing.OutExpo }
            }

            // EXPAND BUTTON
            Item {
                id: expandButton
                width: floatingWidget.buttonSize
                height: floatingWidget.buttonSize
                x: (parent.width - width) / 2
                y: floatingWidget.activeEdge === "left"
                    ? floatingWidget.s(6)
                    : parent.height - height - floatingWidget.s(6)

                rotation: floatingWidget.isExpanded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }

                Item {
                    anchors.fill: parent

                    property color iconColor: floatingWidget.isExpanded ? mocha.mauve :
                                              (expandMouse.pressed ? Qt.darker(mocha.mauve, 1.2) :
                                              (expandMouse.containsMouse ? mocha.mauve :
                                              Qt.tint(mocha.base, Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.3))))

                    property real pivotX: parent.width / 2 - floatingWidget.s(4)

                    Rectangle {
                        width: floatingWidget.s(5)
                        height: floatingWidget.s(5)
                        radius: width / 2
                        color: parent.iconColor
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.pivotX - (width / 2)
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Rectangle {
                        x: parent.pivotX
                        anchors.verticalCenter: parent.verticalCenter
                        width: floatingWidget.s(13)
                        height: floatingWidget.s(4.5)
                        radius: height / 2
                        transformOrigin: Item.Left
                        rotation: 42
                        color: parent.iconColor
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Rectangle {
                        x: parent.pivotX
                        anchors.verticalCenter: parent.verticalCenter
                        width: floatingWidget.s(13)
                        height: floatingWidget.s(4.5)
                        radius: height / 2
                        transformOrigin: Item.Left
                        rotation: -42
                        color: parent.iconColor
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                }

                MouseArea {
                    id: expandMouse
                    anchors.fill: parent
                    hoverEnabled: true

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
                radius: width / 2
                x: (parent.width - width) / 2
                y: floatingWidget.activeEdge === "left"
                    ? expandButton.y + expandButton.height + floatingWidget.s(8)
                    : expandButton.y - height - floatingWidget.s(8)

                color: floatingWidget.isPinned
                    ? mocha.mauve
                    : (pinMouse.pressed
                        ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.4)
                        : (pinMouse.containsMouse
                            ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.25)
                            : "transparent"))
                border.width: floatingWidget.s(2)
                border.color: floatingWidget.isPinned
                    ? mocha.mauve
                    : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.2)

                Behavior on color { ColorAnimation { duration: 200 } }
                Behavior on border.color { ColorAnimation { duration: 200 } }

                MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    hoverEnabled: true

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

        Rectangle {
            id: activeHighlight
            x: 0
            width: parent.width
            z: 0
            radius: floatingWidget.s(7)
            color: mocha.mauve

            property int prevIdx: 0
            property int curIdx: floatingWidget.activeIndex

            onCurIdxChanged: {
                if (curIdx > prevIdx) { bottomAnim.duration = 200; topAnim.duration = 350; }
                else if (curIdx < prevIdx) { topAnim.duration = 200; bottomAnim.duration = 350; }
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

        Repeater {
            model: floatingWidget.tabCount
            delegate: Rectangle {
                id: barPill
                property bool isActive: floatingWidget.activeIndex === index
                property bool isHovered: barMouse.containsMouse
                property bool isPressed: barMouse.pressed

                x: 0
                width: parent.width
                radius: floatingWidget.s(7)
                z: 1

                y: floatingWidget.barOffsetY + floatingWidget.getTargetY(index, floatingWidget.activeIndex)
                Behavior on y { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 350; easing.type: Easing.OutExpo } }

                height: isActive ? floatingWidget.h_ac : floatingWidget.h_in
                Behavior on height { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 350; easing.type: Easing.OutExpo } }

                color: isActive ? "transparent" : (isPressed ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.4) : (isHovered ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.25) : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.15)))
                Behavior on color { ColorAnimation { duration: 250 } }

                scale: isActive ? 1.0 : (isPressed ? 0.95 : (isHovered ? 1.05 : 1.0))
                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                MouseArea {
                    id: barMouse
                    anchors.fill: parent
                    hoverEnabled: true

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
                            if (!barPill.isActive) floatingWidget.activeIndex = index;
                            else floatingWidget.isExpanded = !floatingWidget.isExpanded;
                        }
                    }
                }
            }
        }
    }
}