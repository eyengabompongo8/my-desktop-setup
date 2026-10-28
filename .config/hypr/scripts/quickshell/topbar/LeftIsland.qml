import QtQuick
import Quickshell
import "../"

Item {
    id: leftBox
    y: 0

    property var barWindow
    property var state
    property var leftHideTimer

    readonly property bool isContentHovered: leftHoverTracker.hovered || leftBoxDragArea.containsMouse || leftBoxDragArea.pressed

    MatugenColors { id: mocha }

    height: leftBox.barWindow.barHeight
    width: leftRow.implicitWidth + leftBox.barWindow.s(22)
    Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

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
        Behavior on fillColor { ColorAnimation { duration: 200 } }
        Behavior on strokeColor { ColorAnimation { duration: 200 } }
    }

    property bool showLayout: false

    opacity: leftBox.barWindow.isLeftHidden ? 0.0 : ((showLayout && !leftBox.barWindow.isSettingsOpen) ? 1 : 0)
    Behavior on opacity { NumberAnimation { duration: leftBox.barWindow.isLeftHidden ? 500 : 300; easing.type: Easing.OutCubic } }
    scale: leftBox.barWindow.isLeftHidden ? 0.94 : 1.0
    transformOrigin: Item.TopLeft
    Behavior on scale { NumberAnimation { duration: 350; easing.type: Easing.OutQuart } }
    enabled: !leftBox.barWindow.isSettingsOpen

    property real targetX: (showLayout && !leftBox.barWindow.isSettingsOpen) ? 0 : leftBox.barWindow.s(-400)
    x: targetX
    Behavior on x { NumberAnimation { duration: 600; easing.type: Easing.OutExpo } }

    transform: Translate {
        x: leftBox.barWindow.isLeftHidden ? -(leftBox.width + leftBox.barWindow.s(20)) : 0
        y: leftBox.barWindow.isLeftHidden ? -(leftBox.barWindow.barHeight + leftBox.barWindow.s(20)) : (leftBox.showLayout ? 0 : leftBox.barWindow.s(-30))
        Behavior on x {
            NumberAnimation { duration: 320; easing.type: Easing.OutExpo }
        }
        Behavior on y {
            SpringAnimation {
                spring: 3.8
                damping: 0.32
                epsilon: 0.25
            }
        }
    }

    Timer {
        running: leftBox.state && leftBox.state.isStartupReady
        interval: 10
        onTriggered: leftBox.showLayout = true
    }

    Row {
        id: leftRow
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: leftBox.barWindow.s(10)
        spacing: leftBox.barWindow.s(8)

        property int pillHeight: leftBox.barWindow.s(32)

        // Tools Sub-Row
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: leftBox.barWindow.s(4)

            Rectangle {
                property bool isHovered: helpMouse.containsMouse
                color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : "transparent"
                radius: leftBox.barWindow.s(10)

                property real targetWidth: (leftBox.state && leftBox.state.showHelpIcon) ? leftBox.barWindow.s(32) : 0
                width: targetWidth
                height: leftRow.pillHeight
                visible: targetWidth > 0 || opacity > 0
                opacity: (leftBox.state && leftBox.state.showHelpIcon) ? 1.0 : 0.0
                clip: true

                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Behavior on color { ColorAnimation { duration: 200 } }

                Text {
                    anchors.centerIn: parent
                    text: "󰋗"
                    font.family: "SF Pro "; font.pixelSize: leftBox.barWindow.s(20)
                    color: mocha.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                    scale: parent.isHovered ? 1.15 : 1.0
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                }
                MouseArea {
                    id: helpMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle guide"])
                }
            }

            Rectangle {
                property bool isHovered: searchMouse.containsMouse
                color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : "transparent"
                radius: leftBox.barWindow.s(10)
                height: leftRow.pillHeight; width: leftBox.barWindow.s(32)

                Behavior on color { ColorAnimation { duration: 200 } }

                Text {
                    anchors.centerIn: parent
                    text: "󰍉"
                    font.family: "SF Pro "; font.pixelSize: leftBox.barWindow.s(20)
                    color: mocha.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                    scale: parent.isHovered ? 1.15 : 1.0
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                }
                MouseArea {
                    id: searchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle applauncher"])
                }
            }

            Rectangle {
                property bool isHovered: settingsMouse.containsMouse
                color: isHovered ? Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.6) : "transparent"
                radius: leftBox.barWindow.s(10)
                height: leftRow.pillHeight; width: leftBox.barWindow.s(32)

                Behavior on color { ColorAnimation { duration: 200 } }

                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: "SF Pro "; font.pixelSize: leftBox.barWindow.s(20)
                    color: mocha.text
                    Behavior on color { ColorAnimation { duration: 200 } }
                    scale: parent.isHovered ? 1.15 : 1.0
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                }
                MouseArea {
                    id: settingsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle settings"])
                }
            }

            Rectangle {
                id: updateButton
                property bool isHovered: updateMouse.containsMouse
                color: isHovered ? Qt.rgba(mocha.blue.r, mocha.blue.g, mocha.blue.b, 0.15) : "transparent"
                radius: leftBox.barWindow.s(10)

                width: (leftBox.state && leftBox.state.isUpdateVisible) ? leftBox.barWindow.s(32) : 0
                height: leftRow.pillHeight

                visible: width > 0 || opacity > 0
                opacity: (leftBox.state && leftBox.state.isUpdateVisible) ? 1.0 : 0.0
                clip: false

                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Behavior on color { ColorAnimation { duration: 200 } }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    radius: parent.radius
                    color: mocha.mauve
                    z: -1

                    SequentialAnimation on scale {
                        running: leftBox.state && leftBox.state.isUpdateVisible && !updateButton.isHovered
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 1.3; duration: 2000; easing.type: Easing.OutCubic }
                    }
                    SequentialAnimation on opacity {
                        running: leftBox.state && leftBox.state.isUpdateVisible && !updateButton.isHovered
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.15; to: 0.0; duration: 2000; easing.type: Easing.OutCubic }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰚰"
                    font.family: "SF Pro "; font.pixelSize: leftBox.barWindow.s(20)
                    color: parent.isHovered ? mocha.text : mocha.mauve
                    Behavior on color { ColorAnimation { duration: 200 } }

                    rotation: parent.isHovered ? 360 : 0
                    Behavior on rotation {
                        NumberAnimation {
                            duration: 600
                            easing.type: Easing.OutBack
                        }
                    }

                    scale: parent.isHovered ? 1.15 : 1.0
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                }

                MouseArea {
                    id: updateMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (leftBox.state) {
                            leftBox.state.updateAvailable = false;
                            leftBox.state.forceUpdateShow = false;
                        }
                        Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle updater"]);
                    }
                }
            }
        }

        // Divider between tools and workspaces
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: leftBox.barWindow.s(18)
            color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.15)
            visible: leftBox.state && leftBox.state.workspacesModel.count > 0
        }

        // Workspaces Sub-Container
        Item {
            id: wsContainer
            anchors.verticalCenter: parent.verticalCenter
            width: wsLayout.implicitWidth
            height: leftRow.pillHeight
            visible: leftBox.state && leftBox.state.workspacesModel.count > 0

            Rectangle {
                id: activeHighlight
                y: (parent.height - leftBox.barWindow.s(30)) / 2
                height: leftBox.barWindow.s(30)
                radius: leftBox.barWindow.s(10)
                color: mocha.mauve
                z: 0

                property int prevIdx: 0
                property int curIdx: leftBox.state ? leftBox.state.workspacesModel.activeIndex : 0

                onCurIdxChanged: {
                    if (curIdx > prevIdx) {
                        rightAnim.duration = 200; leftAnim.duration = 350;
                    } else if (curIdx < prevIdx) {
                        leftAnim.duration = 200; rightAnim.duration = 350;
                    }
                    prevIdx = curIdx;
                }

                property real stepSize: leftBox.barWindow.s(30) + leftBox.barWindow.s(6)
                property real targetLeft: curIdx * stepSize
                property real targetRight: targetLeft + leftBox.barWindow.s(30)

                property real actualLeft: targetLeft
                property real actualRight: targetRight

                Behavior on actualLeft { NumberAnimation { id: leftAnim; duration: 250; easing.type: Easing.OutExpo } }
                Behavior on actualRight { NumberAnimation { id: rightAnim; duration: 250; easing.type: Easing.OutExpo } }

                x: actualLeft
                width: actualRight - actualLeft
                opacity: (leftBox.state && leftBox.state.workspacesModel.count > 0) ? 1 : 0
            }

            Row {
                id: wsLayout
                anchors.centerIn: parent
                spacing: leftBox.barWindow.s(6)

                Repeater {
                    model: leftBox.state ? leftBox.state.workspacesModel : null
                    delegate: Rectangle {
                        id: wsPill
                        property bool isHovered: wsPillMouse.containsMouse
                        property string stateLabel: model.wsState
                        property string wsName: model.wsId

                        width: leftBox.barWindow.s(30)
                        height: leftBox.barWindow.s(30)
                        radius: leftBox.barWindow.s(10)

                        color: isHovered ? Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.1) : (stateLabel === "occupied" ? Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.15) : "transparent")

                        scale: isHovered && stateLabel !== "active" ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                        property bool initAnimTrigger: false
                        opacity: initAnimTrigger ? 1 : 0
                        transform: Translate {
                            y: wsPill.initAnimTrigger ? 0 : leftBox.barWindow.s(15)
                            Behavior on y { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }
                        }

                        Component.onCompleted: {
                            if (leftBox.state && !leftBox.state.startupCascadeFinished) {
                                animTimer.interval = index * 60;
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

                        Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 250 } }

                        Text {
                            anchors.centerIn: parent
                            text: wsName
                            font.family: "SF Pro Display"
                            font.pixelSize: leftBox.barWindow.s(13)
                            font.weight: stateLabel === "active" ? Font.Black : (stateLabel === "occupied" ? Font.Bold : Font.Medium)

                            color: (leftBox.state && index === leftBox.state.workspacesModel.activeIndex) ? mocha.crust : (isHovered ? mocha.text : (stateLabel === "occupied" ? mocha.text : mocha.overlay0))

                            Behavior on color { ColorAnimation { duration: 250 } }
                        }
                        MouseArea {
                            id: wsPillMouse
                            hoverEnabled: true
                            anchors.fill: parent
                            onClicked: Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh " + wsName])
                        }
                    }
                }
            }
        }
    }
}
