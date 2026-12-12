import QtQuick
import Quickshell
import "../"

Item {
    id: leftBox
    y: 0

    property var barWindow
    property var state
    property var leftHideTimer
    property bool unifiedMode: false
    property bool hideBackground: unifiedMode
    property alias appTracker: appTracker

    readonly property bool isContentHovered: leftHoverTracker.hovered || leftBoxDragArea.pressed

    MatugenColors { id: mocha }

    readonly property real pillRadius: leftBox.barWindow.s(8)
    readonly property color pillHover: Qt.alpha(mocha.surface1, 0.58)
    readonly property color hairlineHover: Qt.alpha(mocha.text, 0.14)

    readonly property bool isOpen: !leftBox.barWindow.isLeftHidden && showLayout && !leftBox.barWindow.isSettingsOpen
    readonly property real settledWidth: leftRow.implicitWidth + leftBox.barWindow.s(22)
    property real openWidthFactor: (leftBox.unifiedMode && showLayout && !leftBox.barWindow.isSettingsOpen) ? 1.0 : (isOpen ? 1.0 : 0.0)
    Behavior on openWidthFactor {
        SpringAnimation {
            spring: 3.4
            damping: 0.30
            epsilon: 0.002
        }
    }
    readonly property real animWidth: Math.max(0, settledWidth * openWidthFactor)

    readonly property real targetHeight: (leftBox.barWindow.isLeftHidden || !showLayout || leftBox.barWindow.isSettingsOpen) ? 0 : leftBox.barWindow.barHeight
    property real animHeight: targetHeight
    Behavior on animHeight {
        SpringAnimation {
            spring: 3.6
            damping: 0.32
            epsilon: 0.25
        }
    }

    height: animHeight
    width: animWidth

    HoverHandler {
        id: leftHoverTracker
        onHoveredChanged: {
            if (hovered) {
                leftBox.barWindow.useLeftGraceTimer = false;
                if (leftBox.leftHideTimer) leftBox.leftHideTimer.stop();
            } else {
                leftBox.barWindow.kickLeftTimer();
            }
        }
    }

    MouseArea {
        id: leftBoxDragArea
        anchors.fill: parent
        anchors.margins: -leftBox.barWindow.s(6)
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        z: -1
        onEntered: {
            leftBox.barWindow.useLeftGraceTimer = false;
            if (leftBox.leftHideTimer) leftBox.leftHideTimer.stop();
        }
        onExited: leftBox.barWindow.kickLeftTimer()
    }

    IslandBackground {
        overshootExtension: leftBox.barWindow.s(40)
        hasTopLeftEar: false
        hasTopRightEar: true
        hasBottomLeftEar: true
        hasBottomLeftRadius: false
        hasBottomRightRadius: true
        earRadius: leftBox.barWindow.s(14)
        bottomRadius: leftBox.barWindow.s(14)
        fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
        visible: !leftBox.hideBackground
        Behavior on fillColor { ColorAnimation { duration: 200 } }
        Behavior on strokeColor { ColorAnimation { duration: 200 } }
    }

    property bool showLayout: false

    readonly property real progress: leftBox.unifiedMode
        ? (animHeight / leftBox.barWindow.s(30))
        : Math.min(animHeight / leftBox.barWindow.s(30), animWidth / leftBox.barWindow.s(60))
    opacity: (showLayout && !leftBox.barWindow.isSettingsOpen) ? Math.max(0, Math.min(1.0, progress)) : 0.0
    scale: leftBox.unifiedMode ? 1.0 : (0.94 + 0.06 * opacity)
    transformOrigin: Item.TopLeft
    enabled: !leftBox.barWindow.isSettingsOpen && animHeight > 2 && animWidth > 2
    visible: animHeight > 1 && animWidth > 1

    Timer {
        running: leftBox.state && leftBox.state.isStartupReady
        interval: 10
        onTriggered: leftBox.showLayout = true
    }

    Item {
        id: leftContentContainer
        anchors.fill: parent
        clip: leftBox.barWindow.isLeftHidden || !leftBox.showLayout || leftBox.barWindow.isSettingsOpen || (!appTracker.hasActivePreview && (leftBox.animHeight < leftBox.barWindow.barHeight - 1 || leftBox.animWidth < leftBox.settledWidth - 1))

        Row {
            id: leftRow
            property int pillHeight: leftBox.barWindow.s(30)
            y: (leftBox.unifiedMode ? (leftBox.animHeight - leftBox.barWindow.barHeight) : 0) + (leftBox.barWindow.barHeight - pillHeight) / 2
            anchors.left: parent.left
            anchors.leftMargin: leftBox.barWindow.s(10)
            spacing: leftBox.barWindow.s(8)

            // Tools Sub-Row (Guide / Help Button)
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: leftBox.barWindow.s(4)

                Rectangle {
                    id: helpBtn
                    property bool isHovered: helpMouse.containsMouse
                    readonly property bool isActive: Boolean(leftBox.state && (leftBox.state.activeWidget === "guide" || leftBox.state.activeWidget === "help"))

                    color: isActive
                        ? Qt.alpha(mocha.mauve, 0.16)
                        : (isHovered ? leftBox.pillHover : "transparent")
                    border.width: 1
                    border.color: isActive
                        ? Qt.alpha(mocha.mauve, 0.45)
                        : (isHovered ? leftBox.hairlineHover : "transparent")
                    radius: leftBox.pillRadius

                    property real targetWidth: (leftBox.state && leftBox.state.showHelpIcon) ? leftBox.barWindow.s(28) : 0
                    width: targetWidth
                    height: leftBox.barWindow.s(28)
                    visible: targetWidth > 0 || opacity > 0
                    opacity: (leftBox.state && leftBox.state.showHelpIcon) ? 1.0 : 0.0
                    clip: true

                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰋗"
                        font.family: "SF Pro "
                        font.pixelSize: leftBox.barWindow.s(19)
                        color: helpBtn.isActive ? mocha.mauve : (helpBtn.isHovered ? mocha.text : mocha.subtext1)
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: helpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle guide"])
                    }
                }
            }

            // Divider between tools and workspaces
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: leftBox.barWindow.s(14)
                color: Qt.alpha(mocha.text, 0.10)
                visible: (leftBox.state && leftBox.state.showHelpIcon) && (leftBox.state && leftBox.state.workspacesModel.count > 0)
            }

            // Workspaces Sub-Container
            Item {
                id: wsContainer
                anchors.verticalCenter: parent.verticalCenter
                readonly property int wsCount: leftBox.state ? leftBox.state.workspacesModel.count : 0
                readonly property real targetWidth: wsCount > 0
                    ? (wsCount * leftBox.barWindow.s(28) + (wsCount - 1) * leftBox.barWindow.s(4))
                    : 0
                width: targetWidth
                height: leftRow.pillHeight
                visible: wsCount > 0 || width > 0.5
                clip: true

                Behavior on width {
                    enabled: leftBox.showLayout
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    id: activeHighlight
                    y: (parent.height - leftBox.barWindow.s(28)) / 2
                    height: leftBox.barWindow.s(28)
                    radius: leftBox.pillRadius
                    color: mocha.mauve
                    z: 0

                    property int prevIdx: 0
                    property int curIdx: leftBox.state ? leftBox.state.workspacesModel.activeIndex : 0

                    onCurIdxChanged: {
                        if (curIdx > prevIdx) {
                            rightAnim.duration = 160; leftAnim.duration = 260;
                        } else if (curIdx < prevIdx) {
                            leftAnim.duration = 160; rightAnim.duration = 260;
                        }
                        prevIdx = curIdx;
                    }

                    property real stepSize: leftBox.barWindow.s(28) + leftBox.barWindow.s(4)
                    property real targetLeft: curIdx * stepSize
                    property real targetRight: targetLeft + leftBox.barWindow.s(28)

                    property real actualLeft: targetLeft
                    property real actualRight: targetRight

                    Behavior on actualLeft { NumberAnimation { id: leftAnim; duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on actualRight { NumberAnimation { id: rightAnim; duration: 200; easing.type: Easing.OutCubic } }

                    x: actualLeft
                    width: actualRight - actualLeft
                    opacity: (leftBox.state && leftBox.state.workspacesModel.count > 0) ? 1 : 0
                }

                Row {
                    id: wsLayout
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: leftBox.barWindow.s(4)

                    move: Transition {
                        NumberAnimation {
                            properties: "x"
                            duration: 240
                            easing.type: Easing.OutCubic
                        }
                    }

                    Repeater {
                        model: leftBox.state ? leftBox.state.workspacesModel : null
                        delegate: Rectangle {
                            id: wsPill
                            property bool isHovered: wsPillMouse.containsMouse
                            property string stateLabel: model.wsState
                            property string wsName: model.wsId
                            readonly property bool isActive: Boolean(leftBox.state && index === leftBox.state.workspacesModel.activeIndex)

                            width: leftBox.barWindow.s(28)
                            height: leftBox.barWindow.s(28)
                            radius: leftBox.pillRadius

                            color: isActive
                                ? "transparent"
                                : (isHovered ? leftBox.pillHover : "transparent")
                            border.width: 1
                            border.color: isActive
                                ? "transparent"
                                : (isHovered ? leftBox.hairlineHover : "transparent")

                            property bool initAnimTrigger: false
                            opacity: initAnimTrigger ? 1 : 0
                            transform: Translate {
                                y: wsPill.initAnimTrigger ? 0 : leftBox.barWindow.s(10)
                                Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                            }

                            Component.onCompleted: {
                                if (leftBox.state && !leftBox.state.startupCascadeFinished) {
                                    animTimer.interval = index * 45;
                                    animTimer.start();
                                } else {
                                    initAnimTrigger = true;
                                }
                            }

                            Timer {
                                id: animTimer
                                running: false
                                repeat: false
                                onTriggered: wsPill.initAnimTrigger = true
                            }

                            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: wsName
                                font.family: "SF Compact Display"
                                font.pixelSize: leftBox.barWindow.s(14)
                                font.weight: wsPill.isActive ? Font.Bold : (stateLabel === "occupied" ? Font.DemiBold : Font.Medium)
                                color: wsPill.isActive
                                    ? mocha.crust
                                    : (isHovered ? mocha.text : (stateLabel === "occupied" ? mocha.text : mocha.overlay0))
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            // Subtle occupied indicator dot
                            Rectangle {
                                visible: !wsPill.isActive && stateLabel === "occupied"
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: leftBox.barWindow.s(2)
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: leftBox.barWindow.s(3)
                                height: leftBox.barWindow.s(3)
                                radius: width / 2
                                color: Qt.alpha(mocha.mauve, 0.85)
                            }

                            MouseArea {
                                id: wsPillMouse
                                hoverEnabled: true
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh " + wsPill.wsName])
                            }
                        }
                    }
                }
            }

            // Divider between workspaces and app tracker
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: leftBox.barWindow.s(14)
                color: Qt.alpha(mocha.text, 0.10)
                visible: appTracker.count > 0
            }

            // Running Application Tracker Pill
            AppTrackerPill {
                id: appTracker
                barWindow: leftBox.barWindow
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
