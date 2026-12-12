import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: actionToastRoot

    property real uiScale: 1.0
    readonly property string instanceId: NotificationService.nextInstanceId()

    function s(val) {
        return val * actionToastRoot.uiScale;
    }

    Caching { id: paths }
    MatugenColors { id: _theme }

    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color hairline: Qt.alpha(_theme.text, 0.10)
    readonly property real targetMasterWidth: s(380)
    readonly property real targetMasterHeight: NotificationService.actionToasts.count > 0
        ? Math.max(s(48), Math.min(s(650), actionToastList.contentHeight))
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

    function removeActionToast(uid) {
        NotificationService.removeActionToast(uid);
    }

    ListView {
        id: actionToastList
        anchors.fill: parent
        model: NotificationService.actionToasts
        spacing: s(7)
        interactive: contentHeight > height
        clip: true

        add: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                NumberAnimation { property: "x"; from: ListView.view.width * 0.3; to: 0; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { property: "scale"; from: 0.95; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            }
        }

        remove: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 0.0; duration: 150; easing.type: Easing.InCubic }
                NumberAnimation { property: "x"; to: ListView.view.width * 0.3; duration: 150; easing.type: Easing.InCubic }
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

            HoverHandler {
                id: cardHoverHandler
            }

            // Precision Mauve-Tinted Action Toast Card
            Rectangle {
                id: cardBackdrop
                anchors.fill: parent
                radius: s(10)
                color: (cardHoverHandler.hovered || cardMouse.containsMouse)
                    ? Qt.alpha(actionToastRoot.mauve, 0.20)
                    : Qt.alpha(actionToastRoot.mauve, 0.12)
                border.color: (cardHoverHandler.hovered || cardMouse.containsMouse)
                    ? Qt.alpha(actionToastRoot.mauve, 0.72)
                    : Qt.alpha(actionToastRoot.mauve, 0.45)
                border.width: 1
                clip: true

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                // Bottom Countdown Progress Bar
                Rectangle {
                    id: actionTimeoutTrack
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: parent.radius
                    anchors.rightMargin: parent.radius
                    anchors.bottomMargin: 2
                    height: s(2)
                    radius: height / 2
                    color: Qt.alpha(actionToastRoot.mauve, 0.14)

                    Rectangle {
                        id: actionTimeoutFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        radius: height / 2
                        color: actionToastRoot.mauve
                        readonly property real progress: model.timerProgress !== undefined ? model.timerProgress : 1.0
                        readonly property bool hovered: cardHoverHandler.hovered || cardMouse.containsMouse
                        width: Math.max(0, actionTimeoutTrack.width * progress)

                        onHoveredChanged: NotificationService.setActionToastHovered(cardDelegate.popupUid, actionToastRoot.instanceId, hovered)
                        Component.onCompleted: {
                            if (hovered) {
                                NotificationService.setActionToastHovered(cardDelegate.popupUid, actionToastRoot.instanceId, true);
                            }
                        }
                        Component.onDestruction: NotificationService.setActionToastHovered(cardDelegate.popupUid, actionToastRoot.instanceId, false)
                    }
                }
            }

            // Auto-dismiss & progress are driven centrally by NotificationService so all monitors stay in sync

            // Click Area to dismiss
            MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor

                onClicked: {
                    actionToastRoot.removeActionToast(cardDelegate.popupUid);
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

                // Left Action Icon Badge
                Rectangle {
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: s(32)
                    Layout.preferredHeight: s(32)
                    radius: s(8)
                    color: Qt.alpha(actionToastRoot.mauve, 0.2)
                    border.width: 1
                    border.color: Qt.alpha(actionToastRoot.mauve, 0.45)

                    Image {
                        id: actionAppIcon
                        anchors.centerIn: parent
                        width: s(20)
                        height: s(20)
                        visible: model.iconPath !== undefined && model.iconPath !== "" && status === Image.Ready
                        source: model.iconPath ? (model.iconPath.startsWith("/") ? "file://" + model.iconPath : "image://icon/" + model.iconPath) : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !actionAppIcon.visible
                        font.family: "SF Pro "
                        font.pixelSize: s(14)
                        color: actionToastRoot.mauve
                        text: "󰄬"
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
                            color: actionToastRoot.mauve
                            elide: Text.ElideRight
                            Layout.maximumWidth: cardDelegate.width * 0.42
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: actionToastRoot.formatTime(model.timestamp)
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
                            Behavior on color { ColorAnimation { duration: 140 } }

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
                                onClicked: actionToastRoot.removeActionToast(cardDelegate.popupUid)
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
                        linkColor: actionToastRoot.mauve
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
                        Layout.preferredHeight: visible ? s(110) : 0
                        Layout.topMargin: visible ? s(3) : 0
                        radius: s(7)
                        color: Qt.alpha(_theme.crust, 0.5)
                        border.width: 1
                        border.color: actionToastRoot.hairline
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
                            fillMode: Image.PreserveAspectCrop
                        }
                    }
                }
            }
        }
    }
}
