import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"
import "../WindowRegistry.js" as Registry

PanelWindow {
    id: popupWindow

    Caching { id: paths }

    property real uiScale: 1.0

    property var layoutConfig: Registry.getPopupLayout(Screen.width, popupWindow.uiScale)

    WlrLayershell.namespace: "qs-popups"
    WlrLayershell.layer: WlrLayer.Overlay

    anchors {
        top: true
        right: true
    }

    margins {
        top: NotificationService.rightIslandBottomY
        right: popupWindow.layoutConfig.marginRight
    }

    Behavior on margins.top {
        NumberAnimation { duration: 280; easing.type: Easing.OutExpo }
    }

    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"

    width: popupWindow.layoutConfig.w
    height: Math.min(popupList.contentHeight, Screen.height * 0.8)

    Behavior on height {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    property bool dndEnabled: false

    Process {
        id: dndPoller
        command: ["bash", "-c", "cat '" + paths.getCacheDir("dnd") + "/state' 2>/dev/null || echo '0'"]
        stdout: StdioCollector {
            onStreamFinished: popupWindow.dndEnabled = (this.text.trim() === "1")
        }
    }
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: dndPoller.running = true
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

    Item {
        id: contentWrapper
        anchors.fill: parent

        opacity: (popupWindow.dndEnabled || !NotificationService.isRightWidgetOpen || NotificationService.toasts.count === 0) ? 0.0 : 1.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 200 } }

        MatugenColors { id: _theme }
        readonly property color cardBg: Qt.alpha(_theme.base, 0.92)
        readonly property color cardBgHover: Qt.alpha(_theme.surface0, 0.95)
        readonly property color hairline: Qt.alpha(_theme.text, 0.10)
        readonly property color hairlineStrong: Qt.alpha(_theme.text, 0.20)

        ListView {
            id: popupList
            anchors.fill: parent
            model: NotificationService.toasts
            spacing: 8 * popupWindow.uiScale
            interactive: false
            clip: false

            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "x"; from: popupWindow.width * 0.35; to: 0; duration: 220; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                }
            }

            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; to: 0.0; duration: 150; easing.type: Easing.InCubic }
                    NumberAnimation { property: "x"; to: popupWindow.width * 0.35; duration: 150; easing.type: Easing.InCubic }
                    NumberAnimation { property: "scale"; to: 0.92; duration: 150; easing.type: Easing.InCubic }
                }
            }

            displaced: Transition {
                NumberAnimation { properties: "x,y"; duration: 200; easing.type: Easing.OutCubic }
            }

            delegate: Item {
                id: delegateRoot
                width: ListView.view.width
                height: outerRow.implicitHeight + (22 * popupWindow.uiScale)

                property string fullSummary: model.summary || ""
                property string fullBody: model.body || ""
                property int popupUid: model.uid
                property int urgencyVal: model.urgency !== undefined ? model.urgency : 1
                property bool isActivating: false
                property bool isDismissing: false

                property var actionArray: {
                    try {
                        return model.actionsJson ? JSON.parse(model.actionsJson) : []
                    } catch (e) {
                        return []
                    }
                }

                property int effectiveTimeout: {
                    if (urgencyVal === 2) return 0; // Critical notifications stay persistent
                    return 5000;
                }

                SequentialAnimation {
                    id: dismissPopupAnim
                    ParallelAnimation {
                        NumberAnimation { target: popupCard; property: "scale"; to: 0.92; duration: 140; easing.type: Easing.InQuad }
                        NumberAnimation { target: popupCard; property: "opacity"; to: 0.0; duration: 140; easing.type: Easing.InQuad }
                        NumberAnimation { target: popupCard; property: "x"; to: popupWindow.width * 0.16; duration: 140; easing.type: Easing.InQuad }
                    }
                    ScriptAction {
                        script: {
                            popupWindow.removeToast(delegateRoot.popupUid);
                        }
                    }
                }

                function startDismissPopup() {
                    if (delegateRoot.isDismissing || delegateRoot.isActivating) return;
                    delegateRoot.isDismissing = true;
                    dismissPopupAnim.start();
                }

                SequentialAnimation {
                    id: activateAnim
                    ParallelAnimation {
                        NumberAnimation { target: popupCard; property: "scale"; to: 0.96; duration: 75; easing.type: Easing.OutQuad }
                        NumberAnimation { target: clickFlash; property: "opacity"; from: 0.0; to: 0.22; duration: 75; easing.type: Easing.OutQuad }
                    }
                    ParallelAnimation {
                        NumberAnimation { target: popupCard; property: "x"; to: popupWindow.width * 0.20; duration: 115; easing.type: Easing.InCubic }
                        NumberAnimation { target: popupCard; property: "opacity"; to: 0.0; duration: 115; easing.type: Easing.InCubic }
                        NumberAnimation { target: popupCard; property: "scale"; to: 0.92; duration: 115; easing.type: Easing.InCubic }
                        NumberAnimation { target: clickFlash; property: "opacity"; to: 0.0; duration: 115; easing.type: Easing.InCubic }
                    }
                    ScriptAction {
                        script: {
                            popupWindow.activateCard(model.appName, model.desktopEntry, delegateRoot.popupUid, model.senderPid || 0, delegateRoot.fullSummary || "");
                        }
                    }
                }

                Rectangle {
                    id: popupCard
                    anchors.fill: parent
                    radius: 12 * popupWindow.uiScale
                    transformOrigin: Item.Center
                    scale: (delegateRoot.isActivating || delegateRoot.isDismissing) ? 0.96 : (cardMouseArea.pressed ? 0.985 : 1.0)
                    color: cardMouseArea.containsMouse ? contentWrapper.cardBgHover : contentWrapper.cardBg
                    border.color: delegateRoot.urgencyVal === 2
                        ? Qt.alpha(_theme.red, 0.7)
                        : (cardMouseArea.containsMouse ? Qt.alpha(_theme.mauve, 0.48) : contentWrapper.hairlineStrong)
                    border.width: 1
                    clip: true

                    Behavior on scale {
                        enabled: !activateAnim.running && !dismissPopupAnim.running
                        NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                    }
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    // Subtle Accent Flash Overlay on Click
                    Rectangle {
                        id: clickFlash
                        anchors.fill: parent
                        radius: 12 * popupWindow.uiScale
                        color: _theme.mauve
                        opacity: 0.0
                    }

                    // Auto-Dismiss Timer — PAUSES ON MOUSE HOVER OR ACTIVATION
                    Timer {
                        id: popupTimer
                        interval: delegateRoot.effectiveTimeout > 0 ? delegateRoot.effectiveTimeout : 5000
                        running: delegateRoot.effectiveTimeout > 0 && !cardMouseArea.containsMouse && !delegateRoot.isActivating && !delegateRoot.isDismissing
                        onTriggered: popupWindow.removeToast(delegateRoot.popupUid)
                    }

                    // Subtle Countdown Progress Bar along bottom edge
                    Rectangle {
                        id: timeoutTrack
                        visible: delegateRoot.effectiveTimeout > 0
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: parent.radius
                        anchors.rightMargin: parent.radius
                        anchors.bottomMargin: 2
                        height: 2 * popupWindow.uiScale
                        radius: height / 2
                        color: Qt.alpha(_theme.text, 0.06)

                        Rectangle {
                            id: timeoutFill
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            radius: height / 2
                            color: Qt.alpha(_theme.mauve, 0.65)
                            width: parent.width

                            NumberAnimation on width {
                                id: timeoutAnim
                                from: timeoutTrack.width
                                to: 0
                                duration: delegateRoot.effectiveTimeout > 0 ? delegateRoot.effectiveTimeout : 5000
                                running: popupTimer.running && timeoutTrack.width > 0
                                paused: cardMouseArea.containsMouse
                            }
                        }
                    }

                    // Card Mouse Interaction (Left & Middle Click)
                    MouseArea {
                        id: cardMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor

                        onClicked: (mouse) => {
                            if (delegateRoot.isActivating || delegateRoot.isDismissing) return;
                            if (mouse.button === Qt.MiddleButton) {
                                delegateRoot.startDismissPopup();
                                return;
                            }
                            delegateRoot.isActivating = true;
                            activateAnim.start();
                        }
                    }

                    RowLayout {
                        id: outerRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 11 * popupWindow.uiScale
                        anchors.rightMargin: 10 * popupWindow.uiScale
                        anchors.topMargin: 10 * popupWindow.uiScale
                        spacing: 10 * popupWindow.uiScale

                        // Left App Icon Badge
                        Rectangle {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: 32 * popupWindow.uiScale
                            Layout.preferredHeight: 32 * popupWindow.uiScale
                            radius: 8 * popupWindow.uiScale
                            color: delegateRoot.urgencyVal === 2
                                ? Qt.alpha(_theme.red, 0.18)
                                : Qt.alpha(_theme.crust, 0.65)
                            border.width: 1
                            border.color: delegateRoot.urgencyVal === 2
                                ? Qt.alpha(_theme.red, 0.5)
                                : contentWrapper.hairline

                            Image {
                                id: toastAppIcon
                                anchors.centerIn: parent
                                width: 20 * popupWindow.uiScale
                                height: 20 * popupWindow.uiScale
                                visible: model.iconPath !== undefined && model.iconPath !== "" && status === Image.Ready
                                source: model.iconPath ? (model.iconPath.startsWith("/") ? "file://" + model.iconPath : "image://icon/" + model.iconPath) : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !toastAppIcon.visible
                                font.family: "SF Pro "
                                font.pixelSize: 14 * popupWindow.uiScale
                                color: delegateRoot.urgencyVal === 2 ? _theme.red : _theme.mauve
                                text: delegateRoot.urgencyVal === 2 ? "󰀦" : "󰂚"
                            }
                        }

                        // Right Content Column
                        ColumnLayout {
                            id: contentCol
                            Layout.fillWidth: true
                            spacing: 3 * popupWindow.uiScale

                            // Header Row: AppName, Timestamp, Dismiss
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6 * popupWindow.uiScale

                                Text {
                                    text: (model.appName || "System").toUpperCase()
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: 9.5 * popupWindow.uiScale
                                    font.letterSpacing: 0.6
                                    color: delegateRoot.urgencyVal === 2 ? _theme.red : _theme.subtext0
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: popupCard.width * 0.42
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: popupWindow.formatTime(model.timestamp)
                                    font.family: "SF Compact Text"
                                    font.pixelSize: 9.5 * popupWindow.uiScale
                                    color: _theme.overlay1
                                    visible: model.timestamp !== undefined && model.timestamp > 0
                                }

                                Rectangle {
                                    Layout.preferredWidth: 18 * popupWindow.uiScale
                                    Layout.preferredHeight: 18 * popupWindow.uiScale
                                    radius: 5 * popupWindow.uiScale
                                    color: itemDismissMa.containsMouse ? Qt.alpha(_theme.red, 0.22) : "transparent"
                                    scale: itemDismissMa.pressed ? 0.88 : 1.0
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "SF Pro "
                                        font.pixelSize: 9.5 * popupWindow.uiScale
                                        color: itemDismissMa.containsMouse ? _theme.red : _theme.overlay0
                                        text: "󰅖"
                                    }

                                    MouseArea {
                                        id: itemDismissMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: delegateRoot.startDismissPopup()
                                    }
                                }
                            }

                            // Summary Title
                            Text {
                                text: delegateRoot.fullSummary || "Notification"
                                font.family: "SF Pro Display"
                                font.weight: Font.Bold
                                font.pixelSize: 12.5 * popupWindow.uiScale
                                color: _theme.text
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                textFormat: Text.StyledText
                            }

                            // Body Text
                            Text {
                                text: delegateRoot.fullBody
                                font.family: "SF Pro Text"
                                font.weight: Font.Normal
                                font.pixelSize: 11.5 * popupWindow.uiScale
                                lineHeight: 1.22
                                color: _theme.subtext0
                                linkColor: _theme.blue
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                visible: text !== ""
                                textFormat: Text.StyledText
                                onLinkActivated: (link) => Quickshell.execDetached(["xdg-open", link])
                            }

                            // Preview Image
                            Rectangle {
                                visible: previewImgToast.source !== "" && previewImgToast.status === Image.Ready
                                Layout.fillWidth: true
                                Layout.preferredHeight: visible ? (116 * popupWindow.uiScale) : 0
                                Layout.topMargin: visible ? (3 * popupWindow.uiScale) : 0
                                radius: 7 * popupWindow.uiScale
                                color: Qt.alpha(_theme.crust, 0.5)
                                border.width: 1
                                border.color: contentWrapper.hairline
                                clip: true

                                Image {
                                    id: previewImgToast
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

                            // Action Buttons Row
                            Flow {
                                id: actionsFlow
                                Layout.fillWidth: true
                                Layout.preferredHeight: childrenRect.height
                                Layout.topMargin: delegateRoot.actionArray.length > 0 ? (4 * popupWindow.uiScale) : 0
                                spacing: 6 * popupWindow.uiScale
                                visible: delegateRoot.actionArray.length > 0

                                Repeater {
                                    model: delegateRoot.actionArray
                                    delegate: Rectangle {
                                        width: Math.min(btnTextToast.implicitWidth + (16 * popupWindow.uiScale), contentCol.width)
                                        height: 24 * popupWindow.uiScale
                                        radius: 6 * popupWindow.uiScale
                                        scale: actionMouseArea.pressed ? 0.95 : 1.0

                                        property bool isPrimary: index === 0

                                        color: isPrimary
                                            ? (actionMouseArea.containsMouse ? Qt.alpha(_theme.mauve, 0.30) : Qt.alpha(_theme.mauve, 0.16))
                                            : (actionMouseArea.containsMouse ? Qt.alpha(_theme.surface2, 0.7) : Qt.alpha(_theme.crust, 0.5))
                                        border.color: isPrimary
                                            ? Qt.alpha(_theme.mauve, actionMouseArea.containsMouse ? 0.7 : 0.42)
                                            : (actionMouseArea.containsMouse ? contentWrapper.hairlineStrong : contentWrapper.hairline)
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Behavior on border.color { ColorAnimation { duration: 140 } }
                                        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }

                                        Text {
                                            id: btnTextToast
                                            anchors.centerIn: parent
                                            text: modelData.text || "Action"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.Bold
                                            font.pixelSize: 10.5 * popupWindow.uiScale
                                            color: isPrimary ? _theme.mauve : _theme.text
                                            elide: Text.ElideRight
                                            width: parent.width - (10 * popupWindow.uiScale)
                                            horizontalAlignment: Text.AlignHCenter
                                        }

                                        MouseArea {
                                            id: actionMouseArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                let actId = modelData.id !== undefined ? modelData.id : (modelData.identifier !== undefined ? modelData.identifier : "");
                                                popupWindow.invokeAction(delegateRoot.popupUid, actId);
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
}
