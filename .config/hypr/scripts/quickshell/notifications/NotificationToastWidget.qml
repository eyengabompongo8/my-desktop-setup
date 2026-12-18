import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: toastRoot

    property real uiScale: 1.0
    readonly property string instanceId: NotificationService.nextInstanceId()

    function s(val) {
        return val * toastRoot.uiScale;
    }

    Caching { id: paths }
    MatugenColors { id: _theme }

    readonly property color cardBg: Qt.alpha(_theme.surface0, 0.65)
    readonly property color cardBgHover: Qt.alpha(_theme.surface1, 0.78)
    readonly property color hairline: Qt.alpha(_theme.text, 0.10)
    readonly property color hairlineStrong: Qt.alpha(_theme.text, 0.20)

    readonly property real targetMasterWidth: s(380)
    readonly property real targetMasterHeight: NotificationService.toasts.count > 0
        ? Math.max(s(48), Math.min(s(650), toastList.contentHeight))
        : 0

    function formatTime(timestamp) {
        if (!timestamp) return "now";
        let date = new Date(timestamp);
        let h = date.getHours().toString().padStart(2, '0');
        let m = date.getMinutes().toString().padStart(2, '0');
        let timeStr = h + ":" + m;

        let diffMs = Date.now() - timestamp;
        let sec = Math.floor(diffMs / 1000);
        let relStr = "now";
        if (sec >= 60) {
            let min = Math.floor(sec / 60);
            if (min < 60) relStr = min + "m";
            else {
                let hrs = Math.floor(min / 60);
                if (hrs < 24) relStr = hrs + "h";
                else relStr = Math.floor(hrs / 24) + "d";
            }
        }
        return relStr + " · " + timeStr;
    }

    function removeToast(uid) {
        NotificationService.removeToast(uid);
    }

    function invokeAction(uid, actionId) {
        NotificationService.invokeAction(uid, actionId);
    }

    function activateCard(appName, desktopEntry, uid, senderPid, summary) {
        NotificationService.activateCard(appName, desktopEntry, uid, senderPid, summary);
    }

    ListView {
        id: toastList
        anchors.fill: parent
        model: NotificationService.toasts
        spacing: s(7)
        interactive: contentHeight > height
        clip: true

        add: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                NumberAnimation { property: "x"; from: toastList.width * 0.3; to: 0; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { property: "scale"; from: 0.95; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            }
        }

        remove: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 0.0; duration: 150; easing.type: Easing.InCubic }
                NumberAnimation { property: "x"; to: toastList.width * 0.3; duration: 150; easing.type: Easing.InCubic }
                NumberAnimation { property: "scale"; to: 0.92; duration: 150; easing.type: Easing.InCubic }
            }
        }

        displaced: Transition {
            NumberAnimation { properties: "x,y"; duration: 200; easing.type: Easing.OutCubic }
        }

        delegate: Item {
            id: cardDelegate
            width: ListView.view.width
            height: cardOuterRow.implicitHeight + s(20)

            property string fullSummary: model.summary || ""
            property string fullBody: model.body || ""
            property int popupUid: model.uid
            property int urgencyVal: model.urgency !== undefined ? model.urgency : 1
            property bool isActivating: false
            property bool isDismissing: false

            property var actionArray: {
                try {
                    return model.actionsJson ? JSON.parse(model.actionsJson) : [];
                } catch (e) {
                    return [];
                }
            }

            property int effectiveTimeout: {
                if (urgencyVal === 2) return 0; // Critical notifications stay persistent
                return 5000;
            }

            SequentialAnimation {
                id: dismissToastAnim
                ParallelAnimation {
                    NumberAnimation { target: cardContainer; property: "scale"; to: 0.92; duration: 140; easing.type: Easing.InQuad }
                    NumberAnimation { target: cardContainer; property: "opacity"; to: 0.0; duration: 140; easing.type: Easing.InQuad }
                    NumberAnimation { target: cardContainer; property: "x"; to: toastList.width * 0.16; duration: 140; easing.type: Easing.InQuad }
                }
                ScriptAction {
                    script: {
                        toastRoot.removeToast(cardDelegate.popupUid);
                    }
                }
            }

            function startDismissToast() {
                if (cardDelegate.isDismissing || cardDelegate.isActivating) return;
                cardDelegate.isDismissing = true;
                NotificationService.setToastBusy(cardDelegate.popupUid, true);
                dismissToastAnim.start();
            }

            SequentialAnimation {
                id: activateAnim
                ParallelAnimation {
                    NumberAnimation { target: cardContainer; property: "scale"; to: 0.96; duration: 75; easing.type: Easing.OutQuad }
                    NumberAnimation { target: clickFlash; property: "opacity"; from: 0.0; to: 0.22; duration: 75; easing.type: Easing.OutQuad }
                }
                ParallelAnimation {
                    NumberAnimation { target: cardContainer; property: "x"; to: toastList.width * 0.20; duration: 115; easing.type: Easing.InCubic }
                    NumberAnimation { target: cardContainer; property: "opacity"; to: 0.0; duration: 115; easing.type: Easing.InCubic }
                    NumberAnimation { target: cardContainer; property: "scale"; to: 0.92; duration: 115; easing.type: Easing.InCubic }
                    NumberAnimation { target: clickFlash; property: "opacity"; to: 0.0; duration: 115; easing.type: Easing.InCubic }
                }
                ScriptAction {
                    script: {
                        toastRoot.activateCard(model.appName, model.desktopEntry, cardDelegate.popupUid, model.senderPid || 0, cardDelegate.fullSummary || "");
                    }
                }
            }

            Item {
                id: cardContainer
                anchors.fill: parent
                transformOrigin: Item.Center
                scale: (cardDelegate.isActivating || cardDelegate.isDismissing) ? 0.96 : (cardMouse.pressed ? 0.985 : 1.0)

                Behavior on scale {
                    enabled: !activateAnim.running && !dismissToastAnim.running
                    NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                }

                HoverHandler {
                    id: cardHoverHandler
                }

                // Card backdrop with border
                Rectangle {
                    id: cardBackdrop
                    anchors.fill: parent
                    radius: s(10)
                    color: (cardHoverHandler.hovered || cardMouse.containsMouse) ? toastRoot.cardBgHover : toastRoot.cardBg
                    border.color: cardDelegate.urgencyVal === 2
                        ? Qt.alpha(_theme.red, 0.7)
                        : ((cardHoverHandler.hovered || cardMouse.containsMouse) ? Qt.alpha(_theme.mauve, 0.48) : toastRoot.hairlineStrong)
                    border.width: 1
                    clip: true
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    // Subtle Countdown Progress Bar along bottom edge
                    Rectangle {
                        id: timeoutTrack
                        visible: cardDelegate.effectiveTimeout > 0
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: parent.radius
                        anchors.rightMargin: parent.radius
                        anchors.bottomMargin: 2
                        height: s(2)
                        radius: height / 2
                        color: Qt.alpha(_theme.text, 0.06)

                        Rectangle {
                            id: timeoutFill
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            radius: height / 2
                            color: Qt.alpha(_theme.mauve, 0.65)
                            readonly property real progress: model.timerProgress !== undefined ? model.timerProgress : 1.0
                            readonly property bool hovered: cardHoverHandler.hovered || cardMouse.containsMouse
                            width: Math.max(0, timeoutTrack.width * progress)

                            onHoveredChanged: NotificationService.setToastHovered(cardDelegate.popupUid, toastRoot.instanceId, hovered)
                            Component.onCompleted: {
                                if (hovered) {
                                    NotificationService.setToastHovered(cardDelegate.popupUid, toastRoot.instanceId, true);
                                }
                            }
                            Component.onDestruction: NotificationService.setToastHovered(cardDelegate.popupUid, toastRoot.instanceId, false)
                        }
                    }
                }

                // Subtle Accent Flash Overlay on Click
                Rectangle {
                    id: clickFlash
                    anchors.fill: parent
                    radius: s(10)
                    color: _theme.mauve
                    opacity: 0.0
                }

                // Auto-dismiss & progress are driven centrally by NotificationService so all monitors stay in sync

                // Card Click Area
                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: (mouse) => {
                        if (cardDelegate.isActivating || cardDelegate.isDismissing) return;
                        if (mouse.button === Qt.MiddleButton) {
                            cardDelegate.startDismissToast();
                            return;
                        }
                        cardDelegate.isActivating = true;
                        NotificationService.setToastBusy(cardDelegate.popupUid, true);
                        activateAnim.start();
                    }
                }

                RowLayout {
                    id: cardOuterRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: s(10)
                    anchors.rightMargin: s(9)
                    anchors.topMargin: s(9)
                    spacing: s(10)

                    // Left App Icon Badge
                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        Layout.preferredWidth: s(32)
                        Layout.preferredHeight: s(32)
                        radius: s(8)
                        color: cardDelegate.urgencyVal === 2
                            ? Qt.alpha(_theme.red, 0.18)
                            : Qt.alpha(_theme.crust, 0.6)
                        border.width: 1
                        border.color: cardDelegate.urgencyVal === 2
                            ? Qt.alpha(_theme.red, 0.5)
                            : toastRoot.hairline

                        Image {
                            id: widgetAppIcon
                            anchors.centerIn: parent
                            width: s(20)
                            height: s(20)
                            visible: model.iconPath !== undefined && model.iconPath !== "" && status === Image.Ready
                            source: model.iconPath ? (model.iconPath.startsWith("/") ? "file://" + model.iconPath : "image://icon/" + model.iconPath) : ""
                            sourceSize: Qt.size(48, 48)
                            asynchronous: true
                            cache: true
                            mipmap: true
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !widgetAppIcon.visible
                            font.family: "SF Pro "
                            font.pixelSize: s(14)
                            color: cardDelegate.urgencyVal === 2 ? _theme.red : _theme.mauve
                            text: cardDelegate.urgencyVal === 2 ? "󰀦" : "󰂚"
                        }
                    }

                    // Right Content Column
                    ColumnLayout {
                        id: cardContentCol
                        Layout.fillWidth: true
                        spacing: s(3)

                        // Header Row: App Name, Time, Dismiss Button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: s(6)

                            Text {
                                text: (model.appName || "System").toUpperCase()
                                font.family: "SF Pro Text"
                                font.weight: Font.Bold
                                font.pixelSize: s(9.5)
                                font.letterSpacing: 0.6
                                color: cardDelegate.urgencyVal === 2 ? _theme.red : _theme.subtext0
                                elide: Text.ElideRight
                                Layout.maximumWidth: cardDelegate.width * 0.42
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: toastRoot.formatTime(model.timestamp)
                                font.family: "SF Compact Text"
                                font.pixelSize: s(9.5)
                                color: _theme.overlay1
                                visible: model.timestamp !== undefined && model.timestamp > 0
                            }

                            Rectangle {
                                Layout.preferredWidth: s(18)
                                Layout.preferredHeight: s(18)
                                radius: s(5)
                                color: dismissBtnMouse.containsMouse ? Qt.alpha(_theme.red, 0.22) : "transparent"
                                scale: dismissBtnMouse.pressed ? 0.88 : 1.0
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                Text {
                                    anchors.centerIn: parent
                                    font.family: "SF Pro "
                                    font.pixelSize: s(9.5)
                                    color: dismissBtnMouse.containsMouse ? _theme.red : _theme.overlay0
                                    text: "󰅖"
                                }

                                MouseArea {
                                    id: dismissBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: cardDelegate.startDismissToast()
                                }
                            }
                        }

                        // Summary / Title
                        Text {
                            text: cardDelegate.fullSummary || "Notification"
                            font.family: "SF Pro Display"
                            font.weight: Font.Bold
                            font.pixelSize: s(12.5)
                            color: _theme.text
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            textFormat: Text.StyledText
                        }

                        // Body
                        Text {
                            text: cardDelegate.fullBody
                            font.family: "SF Pro Text"
                            font.weight: Font.Normal
                            font.pixelSize: s(11.5)
                            lineHeight: 1.22
                            color: _theme.subtext0
                            linkColor: _theme.blue
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            visible: text !== ""
                            textFormat: Text.StyledText
                            onLinkActivated: (link) => Quickshell.execDetached(["xdg-open", link])
                        }

                        // Preview Image if present
                        Rectangle {
                            visible: previewImg.source !== "" && previewImg.status === Image.Ready
                            Layout.fillWidth: true
                            Layout.preferredHeight: visible ? s(116) : 0
                            Layout.topMargin: visible ? s(3) : 0
                            radius: s(7)
                            color: Qt.alpha(_theme.crust, 0.5)
                            border.width: 1
                            border.color: toastRoot.hairline
                            clip: true

                            Image {
                                id: previewImg
                                anchors.fill: parent
                                anchors.margins: 1
                                source: {
                                    if (!model.imagePath) return "";
                                    var p = model.imagePath;
                                    if (p.startsWith("/") || p.startsWith("file://") || p.startsWith("http://") || p.startsWith("https://")) {
                                        return p.startsWith("/") ? "file://" + p : p;
                                    }
                                    return "";
                                }
                                sourceSize: Qt.size(480, 180)
                                asynchronous: true
                                cache: true
                                fillMode: Image.PreserveAspectCrop
                            }
                        }

                        // Action Buttons Row (Flow)
                        Flow {
                            id: actionsFlow
                            Layout.fillWidth: true
                            Layout.preferredHeight: childrenRect.height
                            Layout.topMargin: cardDelegate.actionArray.length > 0 ? s(4) : 0
                            spacing: s(6)
                            visible: cardDelegate.actionArray.length > 0

                            Repeater {
                                model: cardDelegate.actionArray
                                delegate: Rectangle {
                                    width: Math.min(btnLabel.implicitWidth + s(16), cardContentCol.width)
                                    height: s(24)
                                    radius: s(6)
                                    scale: actionBtnMouse.pressed ? 0.95 : 1.0

                                    property bool isPrimary: index === 0

                                    color: isPrimary
                                        ? (actionBtnMouse.containsMouse ? Qt.alpha(_theme.mauve, 0.30) : Qt.alpha(_theme.mauve, 0.16))
                                        : (actionBtnMouse.containsMouse ? Qt.alpha(_theme.surface2, 0.7) : Qt.alpha(_theme.crust, 0.5))
                                    border.color: isPrimary
                                        ? Qt.alpha(_theme.mauve, actionBtnMouse.containsMouse ? 0.7 : 0.42)
                                        : (actionBtnMouse.containsMouse ? toastRoot.hairlineStrong : toastRoot.hairline)
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                    Text {
                                        id: btnLabel
                                        anchors.centerIn: parent
                                        text: modelData.text || "Action"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: s(10.5)
                                        color: isPrimary ? _theme.mauve : _theme.text
                                        elide: Text.ElideRight
                                        width: parent.width - s(10)
                                        horizontalAlignment: Text.AlignHCenter
                                    }

                                    MouseArea {
                                        id: actionBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            let actId = modelData.id !== undefined ? modelData.id : (modelData.identifier !== undefined ? modelData.identifier : "");
                                            toastRoot.invokeAction(cardDelegate.popupUid, actId);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
