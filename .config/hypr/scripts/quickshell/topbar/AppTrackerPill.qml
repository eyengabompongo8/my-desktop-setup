import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"

Item {
    id: appTrackerPill

    property var barWindow
    property int pillHeight: barWindow ? barWindow.s(32) : 32

    MatugenColors { id: mocha }

    property real globalOrbitAngle: 0
    NumberAnimation on globalOrbitAngle {
        from: 0; to: Math.PI * 2; duration: 90000; loops: Animation.Infinite; running: true
    }

    WindowTracker {
        id: tracker
    }

    readonly property int count: tracker.count
    readonly property int groupCount: tracker.groupCount

    property string activeHoverKey: ""
    readonly property var activeGroup: (activeHoverKey !== "" && tracker.groups && tracker.groups[activeHoverKey]) ? tracker.groups[activeHoverKey] : null
    readonly property bool hasActivePreview: activeHoverKey !== "" && activeGroup !== null && activeGroup.windows && activeGroup.windows.length > 0 && previewCard.opacity > 0.01

    property real activeBtnX: 0
    property real activeBtnWidth: appTrackerPill.s(30)

    readonly property real previewCardX: previewCard.x
    readonly property real previewCardY: previewCard.y
    readonly property real previewCardWidth: previewCard.width
    readonly property real previewCardHeight: previewCard.height

    function s(val) {
        return barWindow ? barWindow.s(val) : val;
    }

    Timer {
        id: previewCloseTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!cardHoverHandler.hovered) {
                appTrackerPill.activeHoverKey = "";
            }
        }
    }

    function showPreview(grpKey, btnItem) {
        previewCloseTimer.stop();
        activeHoverKey = grpKey;
        if (btnItem) {
            activeBtnX = btnItem.x;
            activeBtnWidth = btnItem.width;
        }
    }

    function scheduleHidePreview() {
        previewCloseTimer.restart();
    }

    function hidePreview() {
        previewCloseTimer.stop();
        activeHoverKey = "";
    }

    function updateBarWindowPreview() {
        if (!barWindow) return;
        barWindow.appTrackerPreviewActive = hasActivePreview;
        if (hasActivePreview) {
            let pt = previewCard.mapToItem(null, 0, 0);
            barWindow.appTrackerPreviewX = pt ? pt.x : 0;
            barWindow.appTrackerPreviewY = pt ? pt.y : 0;
            barWindow.appTrackerPreviewW = previewCard.width;
            barWindow.appTrackerPreviewH = previewCard.height;
        } else {
            if (barWindow.kickLeftTimer) {
                barWindow.kickLeftTimer();
            }
        }
    }

    onHasActivePreviewChanged: updateBarWindowPreview()

    implicitHeight: pillHeight
    implicitWidth: trackerRow.implicitWidth
    visible: tracker.count > 0

    Behavior on implicitWidth { NumberAnimation { duration: 300; easing.type: Easing.OutExpo } }

    Row {
        id: trackerRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: appTrackerPill.s(5)

        Repeater {
            model: tracker.groupOrder

            delegate: Item {
                id: appBtn
                readonly property var grp: (tracker.groups && tracker.groups[modelData]) ? tracker.groups[modelData] : null
                readonly property bool isFocused: grp ? grp.focused : false
                readonly property bool isCurrentWs: grp ? grp.hasCurrentWorkspace : false
                readonly property int winCount: grp ? grp.count : 0
                readonly property bool isHovered: btnMouse.containsMouse
                readonly property bool isButtonActive: isHovered || (appTrackerPill.activeHoverKey === modelData && appTrackerPill.hasActivePreview)

                width: appTrackerPill.s(30)
                height: appTrackerPill.s(30)

                Rectangle {
                    anchors.fill: parent
                    radius: appTrackerPill.s(10)
                    color: appBtn.isButtonActive
                        ? Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                        : (appBtn.isFocused ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.18) : "transparent")
                    border.width: 1
                    border.color: appBtn.isFocused ? Qt.rgba(mocha.mauve.r, mocha.mauve.g, mocha.mauve.b, 0.35) : "transparent"

                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    scale: appBtn.isButtonActive ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                    Image {
                        id: appIconImg
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: (appBtn.winCount > 0) ? -appTrackerPill.s(2) : 0
                        width: appTrackerPill.s(18)
                        height: appTrackerPill.s(18)
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        fillMode: Image.PreserveAspectFit

                        source: {
                            if (!appBtn.grp || !appBtn.grp.icon) return "image://icon/application-x-executable";
                            let ic = appBtn.grp.icon;
                            if (ic.indexOf("/") !== -1) return "file://" + ic;
                            return "image://icon/" + ic;
                        }

                        onStatusChanged: {
                            if (status === Image.Error && source.toString() !== "image://icon/application-x-executable") {
                                source = "image://icon/application-x-executable";
                            }
                        }
                    }

                    // Fallback Text Initial if icon fails
                    Text {
                        anchors.centerIn: parent
                        visible: appIconImg.status === Image.Error
                        text: (appBtn.grp && appBtn.grp.appName) ? appBtn.grp.appName.charAt(0).toUpperCase() : "?"
                        font.family: "SF Pro Text"
                        font.pixelSize: appTrackerPill.s(13)
                        font.weight: Font.Bold
                        color: mocha.text
                    }

                    // Bottom Running Indicators (Dots or Pill)
                    Item {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: appTrackerPill.s(3)
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: appTrackerPill.s(3)

                        Row {
                            anchors.centerIn: parent
                            spacing: appTrackerPill.s(2)

                            Repeater {
                                model: Math.min(3, Math.max(1, appBtn.winCount))
                                delegate: Rectangle {
                                    width: (appBtn.isFocused && appBtn.winCount === 1) ? appTrackerPill.s(12) : appTrackerPill.s(3)
                                    height: appTrackerPill.s(3)
                                    radius: appTrackerPill.s(1.5)
                                    color: appBtn.isFocused
                                        ? mocha.mauve
                                        : (appBtn.isCurrentWs ? mocha.text : Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.35))
                                    Behavior on width { NumberAnimation { duration: 150 } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: btnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor

                    onEntered: {
                        appTrackerPill.showPreview(modelData, appBtn);
                    }
                    onExited: {
                        appTrackerPill.scheduleHidePreview();
                    }

                    onClicked: function(mouse) {
                        if (mouse.button === Qt.LeftButton) {
                            appTrackerPill.showPreview(modelData, appBtn);
                        }
                    }
                }
            }
        }
    }

    // Option B: Taskbar Window Preview Card Hover
    Rectangle {
        id: previewCard
        z: 999
        visible: opacity > 0.001
        opacity: (appTrackerPill.activeGroup !== null && appTrackerPill.activeGroup.windows && appTrackerPill.activeGroup.windows.length > 0) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        radius: appTrackerPill.s(16)
        color: mocha.base
        border.color: Qt.alpha(mocha.surface1, 0.25)
        border.width: 1
        clip: true

        width: appTrackerPill.s(300)
        height: cardContentCol.implicitHeight

        y: appTrackerPill.height + appTrackerPill.s(6)

        property real idealX: appTrackerPill.activeBtnX + (appTrackerPill.activeBtnWidth / 2) - (width / 2)
        x: {
            let pillGlobalOffset = 0;
            if (appTrackerPill.parent && appTrackerPill.parent.parent) {
                pillGlobalOffset = appTrackerPill.x + appTrackerPill.parent.x + appTrackerPill.parent.parent.x;
            }
            let minX = -pillGlobalOffset + appTrackerPill.s(8);
            let screenW = appTrackerPill.barWindow ? appTrackerPill.barWindow.width : 1920;
            let maxX = screenW - width - appTrackerPill.s(8) - pillGlobalOffset;
            return Math.min(maxX, Math.max(minX, idealX));
        }
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        onXChanged: if (appTrackerPill.hasActivePreview) appTrackerPill.updateBarWindowPreview()
        onHeightChanged: if (appTrackerPill.hasActivePreview) appTrackerPill.updateBarWindowPreview()
        onWidthChanged: if (appTrackerPill.hasActivePreview) appTrackerPill.updateBarWindowPreview()

        HoverHandler {
            id: cardHoverHandler
            onHoveredChanged: {
                if (hovered) {
                    previewCloseTimer.stop();
                } else {
                    previewCloseTimer.restart();
                }
            }
        }

        Rectangle {
            width: parent.width * 1.2; height: width; radius: width / 2
            x: (parent.width / 2 - width / 2) + Math.cos(appTrackerPill.globalOrbitAngle * 2) * appTrackerPill.s(80)
            y: (parent.height / 2 - height / 2) + Math.sin(appTrackerPill.globalOrbitAngle * 2) * appTrackerPill.s(50)
            opacity: 0.015
            color: mocha.mauve
        }
        Rectangle {
            width: parent.width * 1.1; height: width; radius: width / 2
            x: (parent.width / 2 - width / 2) + Math.sin(appTrackerPill.globalOrbitAngle * 1.5) * appTrackerPill.s(-80)
            y: (parent.height / 2 - height / 2) + Math.cos(appTrackerPill.globalOrbitAngle * 1.5) * appTrackerPill.s(-50)
            opacity: 0.010
            color: mocha.blue
        }

        Column {
            id: cardContentCol
            width: parent.width
            spacing: 0

            // Header Card: App Name and Instance Count
            Item {
                width: parent.width
                height: appTrackerPill.s(38)

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: appTrackerPill.s(12)
                    anchors.rightMargin: appTrackerPill.s(12)
                    spacing: appTrackerPill.s(8)

                    Image {
                        id: headerIcon
                        anchors.verticalCenter: parent.verticalCenter
                        width: appTrackerPill.s(18)
                        height: appTrackerPill.s(18)
                        fillMode: Image.PreserveAspectFit
                        source: {
                            if (!appTrackerPill.activeGroup || !appTrackerPill.activeGroup.icon) return "image://icon/application-x-executable";
                            let ic = appTrackerPill.activeGroup.icon;
                            if (ic.indexOf("/") !== -1) return "file://" + ic;
                            return "image://icon/" + ic;
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: appTrackerPill.activeGroup ? appTrackerPill.activeGroup.appName : ""
                        font.family: "SF Pro Display"
                        font.pixelSize: appTrackerPill.s(13)
                        font.weight: Font.Bold
                        color: mocha.text
                        elide: Text.ElideRight
                        width: parent.width - headerIcon.width - countBadge.width - parent.spacing * 2
                    }

                    Rectangle {
                        id: countBadge
                        anchors.verticalCenter: parent.verticalCenter
                        width: countText.implicitWidth + appTrackerPill.s(12)
                        height: appTrackerPill.s(20)
                        radius: appTrackerPill.s(10)
                        color: Qt.alpha(mocha.surface1, 0.45)
                        border.width: 1
                        border.color: Qt.alpha(mocha.surface2, 0.3)

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: {
                                let c = appTrackerPill.activeGroup ? appTrackerPill.activeGroup.count : 0;
                                return c + (c === 1 ? " window" : " windows");
                            }
                            font.family: "SF Pro Text"
                            font.pixelSize: appTrackerPill.s(10)
                            font.weight: Font.Medium
                            color: mocha.subtext0
                        }
                    }
                }
            }

            // Divider Line
            Rectangle {
                width: parent.width
                height: 1
                color: Qt.alpha(mocha.surface1, 0.25)
            }

            // Window Rows List
            Flickable {
                id: rowsFlickable
                width: parent.width
                height: Math.min(appTrackerPill.s(260), rowsCol.implicitHeight)
                contentHeight: rowsCol.implicitHeight
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: rowsCol
                    width: parent.width
                    spacing: appTrackerPill.s(2)
                    topPadding: appTrackerPill.s(4)
                    bottomPadding: appTrackerPill.s(6)

                    Repeater {
                        model: appTrackerPill.activeGroup ? appTrackerPill.activeGroup.windows : []

                        delegate: Item {
                            id: windowRowItem
                            width: rowsCol.width
                            height: appTrackerPill.s(36)

                            readonly property bool isRowHovered: rowMouse.containsMouse

                            Rectangle {
                                anchors.fill: parent
                                anchors.leftMargin: appTrackerPill.s(6)
                                anchors.rightMargin: appTrackerPill.s(6)
                                radius: appTrackerPill.s(10)
                                color: windowRowItem.isRowHovered ? Qt.alpha(mocha.surface1, 0.35) : (modelData.focused ? Qt.alpha(mocha.surface1, 0.22) : "transparent")
                                border.width: 1
                                border.color: modelData.focused ? Qt.alpha(mocha.mauve, 0.4) : "transparent"

                                Behavior on color { ColorAnimation { duration: 150 } }
                                Behavior on border.color { ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor

                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) {
                                        tracker.focusWindow(modelData.address);
                                        appTrackerPill.hidePreview();
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        tracker.closeWindow(modelData.address);
                                    }
                                }
                            }

                            // Close Button
                            Rectangle {
                                id: closeBtn
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: appTrackerPill.s(8)
                                width: appTrackerPill.s(22)
                                height: appTrackerPill.s(22)
                                radius: appTrackerPill.s(7)
                                color: closeMouse.containsMouse ? Qt.alpha(mocha.red, 0.22) : (windowRowItem.isRowHovered ? Qt.alpha(mocha.surface1, 0.4) : "transparent")
                                border.color: closeMouse.containsMouse ? Qt.alpha(mocha.red, 0.35) : "transparent"
                                border.width: 1

                                scale: closeMouse.pressed ? 0.88 : (closeMouse.containsMouse ? 1.05 : 1.0)
                                opacity: windowRowItem.isRowHovered ? 1.0 : 0.35

                                Behavior on color { ColorAnimation { duration: 150 } }
                                Behavior on border.color { ColorAnimation { duration: 150 } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                                Behavior on opacity { NumberAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: appTrackerPill.s(12)
                                    color: closeMouse.containsMouse ? mocha.red : (windowRowItem.isRowHovered ? mocha.subtext0 : mocha.overlay0)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: closeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        tracker.closeWindow(modelData.address);
                                    }
                                }
                            }

                            // Workspace Badge
                            Rectangle {
                                id: wsBadge
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: closeBtn.left
                                anchors.rightMargin: appTrackerPill.s(6)
                                width: wsText.implicitWidth + appTrackerPill.s(8)
                                height: appTrackerPill.s(18)
                                radius: appTrackerPill.s(6)
                                color: Qt.alpha(mocha.surface1, 0.4)
                                border.width: 1
                                border.color: modelData.isCurrentWorkspace ? Qt.alpha(mocha.mauve, 0.4) : Qt.alpha(mocha.surface2, 0.25)

                                Text {
                                    id: wsText
                                    anchors.centerIn: parent
                                    text: (modelData.workspaceId < 0) ? "Special" : ("WS " + modelData.workspaceId)
                                    font.family: "SF Pro Text"
                                    font.pixelSize: appTrackerPill.s(9)
                                    font.weight: Font.Bold
                                    color: modelData.isCurrentWorkspace ? mocha.mauve : mocha.subtext0
                                }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: appTrackerPill.s(12)
                                anchors.right: wsBadge.left
                                anchors.rightMargin: appTrackerPill.s(8)
                                spacing: appTrackerPill.s(8)

                                // Focused Indicator Dot
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: appTrackerPill.s(6)
                                    height: appTrackerPill.s(6)
                                    radius: appTrackerPill.s(3)
                                    color: mocha.mauve
                                    visible: modelData.focused
                                }

                                // Window App Icon
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: appTrackerPill.s(16)
                                    height: appTrackerPill.s(16)
                                    fillMode: Image.PreserveAspectFit
                                    source: {
                                        if (!modelData.icon) return "image://icon/application-x-executable";
                                        let ic = modelData.icon;
                                        if (ic.indexOf("/") !== -1) return "file://" + ic;
                                        return "image://icon/" + ic;
                                    }
                                }

                                // Window Title
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.title || modelData.className || "Window"
                                    font.family: "SF Pro Text"
                                    font.pixelSize: appTrackerPill.s(11)
                                    font.weight: modelData.focused ? Font.SemiBold : Font.Normal
                                    color: modelData.focused ? mocha.text : mocha.subtext1
                                    elide: Text.ElideRight
                                    width: Math.max(0, parent.width - (modelData.focused ? appTrackerPill.s(14) : 0) - appTrackerPill.s(24))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
