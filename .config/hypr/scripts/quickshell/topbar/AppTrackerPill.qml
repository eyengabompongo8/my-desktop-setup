import QtQuick
import "../"

Item {
    id: appTrackerPill

    property var barWindow
    property int pillHeight: barWindow ? barWindow.s(30) : 30

    MatugenColors { id: mocha }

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

                width: appTrackerPill.s(28)
                height: appTrackerPill.s(28)

                Rectangle {
                    anchors.fill: parent
                    radius: appTrackerPill.s(8)
                    color: appBtn.isButtonActive
                        ? Qt.alpha(mocha.surface1, 0.58)
                        : (appBtn.isFocused ? Qt.alpha(mocha.mauve, 0.15) : "transparent")
                    border.width: 1
                    border.color: appBtn.isFocused
                        ? Qt.alpha(mocha.mauve, 0.40)
                        : (appBtn.isButtonActive ? Qt.alpha(mocha.text, 0.14) : "transparent")

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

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
                            tracker.cycleGroup(modelData);
                            appTrackerPill.showPreview(modelData, appBtn);
                        }
                    }
                }
            }
        }
    }

    // Invisible hover-bridge spanning the vertical gap between appTrackerPill and previewCard
    Item {
        id: previewHoverBridge
        z: 998
        visible: previewCard.visible
        x: previewCard.x
        y: appTrackerPill.height
        width: previewCard.width
        height: appTrackerPill.s(9)

        HoverHandler {
            onHoveredChanged: {
                if (hovered) {
                    previewCloseTimer.stop();
                } else {
                    previewCloseTimer.restart();
                }
            }
        }
    }

    // Taskbar Window Preview Card Hover
    Rectangle {
        id: previewCard
        z: 999
        visible: opacity > 0.001
        opacity: (appTrackerPill.activeGroup !== null && appTrackerPill.activeGroup.windows && appTrackerPill.activeGroup.windows.length > 0) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        radius: appTrackerPill.s(10)
        color: Qt.alpha(mocha.base, 0.78)
        border.color: Qt.alpha(mocha.text, 0.12)
        border.width: 1
        clip: true

        width: appTrackerPill.s(260)
        height: cardContentCol.implicitHeight

        y: appTrackerPill.height + appTrackerPill.s(9)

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
        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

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

        // Inset top accent hairline
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: parent.radius
            anchors.rightMargin: parent.radius
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(mocha.mauve, 0.55) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Column {
            id: cardContentCol
            width: parent.width
            spacing: 0

            // Header: Framed App Icon, Name & Window Count Badge
            Item {
                width: parent.width
                height: appTrackerPill.s(34)

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: appTrackerPill.s(9)
                    anchors.rightMargin: appTrackerPill.s(9)
                    spacing: appTrackerPill.s(7)

                    Rectangle {
                        id: headerIconBox
                        anchors.verticalCenter: parent.verticalCenter
                        width: appTrackerPill.s(20)
                        height: appTrackerPill.s(20)
                        radius: appTrackerPill.s(5)
                        color: Qt.alpha(mocha.surface0, 0.55)
                        border.width: 1
                        border.color: Qt.alpha(mocha.text, 0.09)

                        Image {
                            anchors.centerIn: parent
                            width: appTrackerPill.s(13)
                            height: appTrackerPill.s(13)
                            smooth: true
                            mipmap: true
                            fillMode: Image.PreserveAspectFit
                            source: {
                                if (!appTrackerPill.activeGroup || !appTrackerPill.activeGroup.icon) return "image://icon/application-x-executable";
                                let ic = appTrackerPill.activeGroup.icon;
                                if (ic.indexOf("/") !== -1) return "file://" + ic;
                                return "image://icon/" + ic;
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: appTrackerPill.activeGroup ? appTrackerPill.activeGroup.appName : ""
                        font.family: "SF Compact Display"
                        font.pixelSize: appTrackerPill.s(12.5)
                        font.weight: Font.Bold
                        color: mocha.text
                        elide: Text.ElideRight
                        width: parent.width - headerIconBox.width - countBadge.width - parent.spacing * 2
                    }

                    Rectangle {
                        id: countBadge
                        anchors.verticalCenter: parent.verticalCenter
                        width: countText.implicitWidth + appTrackerPill.s(10)
                        height: appTrackerPill.s(17)
                        radius: appTrackerPill.s(5)
                        color: Qt.alpha(mocha.mauve, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(mocha.mauve, 0.28)

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: {
                                let c = appTrackerPill.activeGroup ? appTrackerPill.activeGroup.count : 0;
                                return c + (c === 1 ? " window" : " windows");
                            }
                            font.family: "SF Compact Text"
                            font.pixelSize: appTrackerPill.s(10)
                            font.weight: Font.DemiBold
                            color: mocha.mauve
                        }
                    }
                }
            }

            // Hairline Divider
            Rectangle {
                width: parent.width
                height: 1
                color: Qt.alpha(mocha.text, 0.08)
            }

            // Window Rows List
            Flickable {
                id: rowsFlickable
                width: parent.width
                height: Math.min(appTrackerPill.s(210), rowsCol.implicitHeight)
                contentHeight: rowsCol.implicitHeight
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: rowsCol
                    width: parent.width
                    spacing: appTrackerPill.s(2)
                    topPadding: appTrackerPill.s(4)
                    bottomPadding: appTrackerPill.s(4)

                    Repeater {
                        model: appTrackerPill.activeGroup ? appTrackerPill.activeGroup.windows : []

                        delegate: Item {
                            id: windowRowItem
                            width: rowsCol.width
                            height: appTrackerPill.s(30)

                            readonly property bool isRowHovered: rowMouse.containsMouse || closeMouse.containsMouse

                            Rectangle {
                                id: rowBg
                                anchors.fill: parent
                                anchors.leftMargin: appTrackerPill.s(5)
                                anchors.rightMargin: appTrackerPill.s(5)
                                radius: appTrackerPill.s(7)
                                color: windowRowItem.isRowHovered
                                    ? Qt.alpha(mocha.surface1, 0.55)
                                    : (modelData.focused ? Qt.alpha(mocha.surface0, 0.45) : "transparent")
                                border.width: 1
                                border.color: modelData.focused
                                    ? Qt.alpha(mocha.mauve, 0.38)
                                    : (windowRowItem.isRowHovered ? Qt.alpha(mocha.text, 0.10) : "transparent")

                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                // Left active accent bar for focused window
                                Rectangle {
                                    visible: modelData.focused
                                    anchors.left: parent.left
                                    anchors.leftMargin: appTrackerPill.s(4)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: appTrackerPill.s(2.5)
                                    height: appTrackerPill.s(12)
                                    radius: width / 2
                                    color: mocha.mauve
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: rowBg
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
                                anchors.right: rowBg.right
                                anchors.rightMargin: appTrackerPill.s(5)
                                width: appTrackerPill.s(19)
                                height: appTrackerPill.s(19)
                                radius: appTrackerPill.s(5)
                                color: closeMouse.containsMouse
                                    ? Qt.alpha(mocha.red, 0.22)
                                    : (windowRowItem.isRowHovered ? Qt.alpha(mocha.surface0, 0.60) : "transparent")
                                border.color: closeMouse.containsMouse
                                    ? Qt.alpha(mocha.red, 0.45)
                                    : (windowRowItem.isRowHovered ? Qt.alpha(mocha.text, 0.08) : "transparent")
                                border.width: 1

                                opacity: windowRowItem.isRowHovered ? 1.0 : 0.40
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                Behavior on opacity { NumberAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: appTrackerPill.s(11)
                                    color: closeMouse.containsMouse ? mocha.red : (windowRowItem.isRowHovered ? mocha.text : mocha.overlay0)
                                    Behavior on color { ColorAnimation { duration: 140 } }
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
                                anchors.rightMargin: appTrackerPill.s(5)
                                width: wsText.implicitWidth + appTrackerPill.s(8)
                                height: appTrackerPill.s(16)
                                radius: appTrackerPill.s(4)
                                color: modelData.isCurrentWorkspace
                                    ? Qt.alpha(mocha.mauve, 0.14)
                                    : Qt.alpha(mocha.surface0, 0.45)
                                border.width: 1
                                border.color: modelData.isCurrentWorkspace
                                    ? Qt.alpha(mocha.mauve, 0.32)
                                    : Qt.alpha(mocha.text, 0.08)

                                Text {
                                    id: wsText
                                    anchors.centerIn: parent
                                    text: (modelData.workspaceId < 0) ? "Special" : ("WS " + modelData.workspaceId)
                                    font.family: "SF Compact Text"
                                    font.pixelSize: appTrackerPill.s(9.5)
                                    font.weight: Font.Bold
                                    color: modelData.isCurrentWorkspace ? mocha.mauve : mocha.subtext0
                                }
                            }

                            // Window Title
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: rowBg.left
                                anchors.leftMargin: modelData.focused ? appTrackerPill.s(12) : appTrackerPill.s(8)
                                anchors.right: wsBadge.left
                                anchors.rightMargin: appTrackerPill.s(6)
                                text: modelData.title || modelData.className || "Window"
                                font.family: "SF Compact Text"
                                font.pixelSize: appTrackerPill.s(11.5)
                                font.weight: modelData.focused ? Font.DemiBold : Font.Medium
                                color: modelData.focused ? mocha.text : (windowRowItem.isRowHovered ? mocha.text : mocha.subtext1)
                                elide: Text.ElideRight
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }
                        }
                    }
                }
            }
        }
    }
}
