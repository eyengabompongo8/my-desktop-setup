import QtQuick
import "../"

Item {
    id: rightPanelContainer

    property var barWindow
    property var rightBox
    property var hoverCloseTimer
    readonly property bool isPanelHovered: rightPanelHoverTracker.hovered

    anchors.right: parent.right
    anchors.rightMargin: rightPanelContainer.rightBox.padSide
    width: Math.max(rightPanelContainer.barWindow.animPanelWidth, rightPanelContainer.barWindow.animToastWidth)
    y: rightPanelContainer.rightBox.effectiveTopBarHeight + rightPanelContainer.rightBox.padTop
    height: rightPanelContainer.barWindow.isRightPillHidden
        ? rightPanelContainer.barWindow.animToastHeight
        : Math.max(0, rightPanelContainer.rightBox.height - rightPanelContainer.rightBox.effectiveTopBarHeight - rightPanelContainer.rightBox.padTop - rightPanelContainer.rightBox.padBottom)
    clip: true

    visible: rightPanelContainer.barWindow.animPanelHeight > 1 || rightPanelContainer.barWindow.animToastHeight > 1

    HoverHandler {
        id: rightPanelHoverTracker
        onHoveredChanged: {
            if (hovered) {
                if (rightPanelContainer.hoverCloseTimer) {
                    rightPanelContainer.hoverCloseTimer.stop();
                }
            } else {
                if (rightPanelContainer.barWindow.rightPanelOpen) {
                    if (rightPanelContainer.hoverCloseTimer) {
                        rightPanelContainer.hoverCloseTimer.restart();
                    }
                }
            }
        }
    }

    // 1. Panel Widget Section (Volume, Battery, Network, etc.)
    Item {
        id: panelSection
        anchors.top: parent.top
        anchors.right: parent.right
        width: rightPanelContainer.barWindow.animPanelWidth > 0 ? rightPanelContainer.barWindow.animPanelWidth : parent.width
        height: rightPanelContainer.barWindow.animPanelHeight
        visible: rightPanelContainer.barWindow.animPanelHeight > 1
        clip: true
        opacity: Math.max(0, Math.min(1.0, rightPanelContainer.barWindow.animPanelHeight / rightPanelContainer.barWindow.s(50)))
        scale: 0.94 + 0.06 * opacity
        transformOrigin: Item.TopRight

        // Consume background clicks so they do not leak through to the outside-dismiss MouseArea
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Loader {
            id: panelWidgetLoader
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: {
                if (item && item.targetMasterHeight !== undefined && item.targetMasterHeight > 0) {
                    return item.targetMasterHeight;
                }
                let targetH = rightPanelContainer.barWindow.targetPanelHeight;
                if (targetH > 0) return targetH;
                let latchedH = rightPanelContainer.barWindow.getRightPanelTargetHeight(rightPanelContainer.barWindow.latchedWidgetSource);
                return latchedH > 0 ? latchedH : parent.height;
            }
            active: rightPanelContainer.barWindow.rightPanelWidget !== "" || rightPanelContainer.barWindow.animPanelHeight > 2
            source: {
                let w = rightPanelContainer.barWindow.rightPanelWidget !== "" ? rightPanelContainer.barWindow.rightPanelWidget : rightPanelContainer.barWindow.latchedWidgetSource;
                switch (w) {
                    case "volume":        return "../volume/VolumePopup.qml";
                    case "battery":       return "../battery/BatteryPopup.qml";
                    case "hardware":      return "../hardware/HardwarePopup.qml";
                    case "notifications": return "../notifications/NotificationsPopup.qml";
                    case "network":       return "../network/NetworkPopup.qml";
                    default:              return "";
                }
            }

            onLoaded: {
                if (item && item.uiScale !== undefined) {
                    item.uiScale = rightPanelContainer.barWindow.baseScale;
                }
                if (item && item.targetMasterHeight !== undefined && item.targetMasterHeight > 0) {
                    rightPanelContainer.barWindow.panelDynamicHeight = item.targetMasterHeight;
                }
                if (item && item.targetMasterWidth !== undefined && item.targetMasterWidth > 0) {
                    rightPanelContainer.barWindow.panelDynamicWidth = item.targetMasterWidth;
                }
            }
        }

        Connections {
            target: rightPanelContainer.barWindow
            function onRightPanelWidgetChanged() {
                if (rightPanelContainer.barWindow.rightPanelWidget !== "" && panelWidgetLoader.item) {
                    if (panelWidgetLoader.item.targetMasterHeight !== undefined && panelWidgetLoader.item.targetMasterHeight > 0) {
                        rightPanelContainer.barWindow.panelDynamicHeight = panelWidgetLoader.item.targetMasterHeight;
                    }
                    if (panelWidgetLoader.item.targetMasterWidth !== undefined && panelWidgetLoader.item.targetMasterWidth > 0) {
                        rightPanelContainer.barWindow.panelDynamicWidth = panelWidgetLoader.item.targetMasterWidth;
                    }
                }
            }
        }

        Connections {
            target: panelWidgetLoader.item
            ignoreUnknownSignals: true
            function onTargetMasterHeightChanged() {
                if (panelWidgetLoader.item && panelWidgetLoader.item.targetMasterHeight > 0) {
                    rightPanelContainer.barWindow.panelDynamicHeight = panelWidgetLoader.item.targetMasterHeight;
                }
            }
            function onTargetMasterWidthChanged() {
                if (panelWidgetLoader.item && panelWidgetLoader.item.targetMasterWidth > 0) {
                    rightPanelContainer.barWindow.panelDynamicWidth = panelWidgetLoader.item.targetMasterWidth;
                }
            }
        }
    }

    // 2. Subtle Divider between panel widget and toast if both are active
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: rightPanelContainer.barWindow.s(8)
        y: rightPanelContainer.barWindow.animPanelHeight + rightPanelContainer.rightBox.padBottom + rightPanelContainer.rightBox.itemGap / 2 - 1
        width: Math.min(rightPanelContainer.barWindow.animToastWidth, parent.width) - rightPanelContainer.barWindow.s(16)
        height: 1
        color: Qt.rgba(1, 1, 1, 0.1)
        visible: rightPanelContainer.barWindow.animPanelHeight > 10 && rightPanelContainer.barWindow.animToastHeight > 10
        opacity: Math.min(1.0, Math.min(rightPanelContainer.barWindow.animPanelHeight / 50, rightPanelContainer.barWindow.animToastHeight / 50))
    }

    // 3. Toast Notification Section (Glides vertically as animPanelHeight changes)
    Item {
        id: toastSection
        anchors.right: parent.right
        y: rightPanelContainer.barWindow.animPanelHeight > 2
            ? (rightPanelContainer.barWindow.animPanelHeight + rightPanelContainer.rightBox.padBottom + rightPanelContainer.rightBox.itemGap)
            : 0
        width: rightPanelContainer.barWindow.animToastWidth > 0 ? rightPanelContainer.barWindow.animToastWidth : rightPanelContainer.barWindow.s(380)
        height: rightPanelContainer.barWindow.animToastHeight
        visible: rightPanelContainer.barWindow.animToastHeight > 1
        clip: true
        opacity: Math.max(0, Math.min(1.0, rightPanelContainer.barWindow.animToastHeight / rightPanelContainer.barWindow.s(30)))
        scale: 0.94 + 0.06 * opacity
        transformOrigin: Item.TopRight

        Loader {
            id: toastLoader
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: rightPanelContainer.barWindow.hasActiveToast ? (rightPanelContainer.barWindow.toastDynamicHeight > 0 ? rightPanelContainer.barWindow.toastDynamicHeight : parent.height) : 0
            active: rightPanelContainer.barWindow.hasActiveToast || (rightPanelContainer.barWindow.animToastHeight > 2 && NotificationService.toasts.count > 0)
            source: "../notifications/NotificationToastWidget.qml"
            onLoaded: {
                if (item && item.uiScale !== undefined) {
                    item.uiScale = rightPanelContainer.barWindow.baseScale;
                }
                if (item && item.targetMasterHeight !== undefined && item.targetMasterHeight > 0) {
                    rightPanelContainer.barWindow.toastDynamicHeight = item.targetMasterHeight;
                }
                if (item && item.targetMasterWidth !== undefined && item.targetMasterWidth > 0) {
                    rightPanelContainer.barWindow.toastDynamicWidth = item.targetMasterWidth;
                }
            }
        }

        Connections {
            target: toastLoader.item
            ignoreUnknownSignals: true
            function onTargetMasterHeightChanged() {
                if (toastLoader.item && toastLoader.item.targetMasterHeight > 0) {
                    rightPanelContainer.barWindow.toastDynamicHeight = toastLoader.item.targetMasterHeight;
                }
            }
            function onTargetMasterWidthChanged() {
                if (toastLoader.item && toastLoader.item.targetMasterWidth > 0) {
                    rightPanelContainer.barWindow.toastDynamicWidth = toastLoader.item.targetMasterWidth;
                }
            }
        }

        Loader {
            id: actionToastLoader
            anchors.left: parent.left
            anchors.right: parent.right
            y: (rightPanelContainer.barWindow.hasActiveToast && rightPanelContainer.barWindow.toastDynamicHeight > 0) ? (rightPanelContainer.barWindow.toastDynamicHeight + rightPanelContainer.rightBox.itemGap) : 0
            height: rightPanelContainer.barWindow.hasActiveActionToast ? (rightPanelContainer.barWindow.actionToastDynamicHeight > 0 ? rightPanelContainer.barWindow.actionToastDynamicHeight : parent.height) : 0
            active: rightPanelContainer.barWindow.hasActiveActionToast || (rightPanelContainer.barWindow.animToastHeight > 2 && NotificationService.actionToasts.count > 0)
            source: "../notifications/ActionToastWidget.qml"
            onLoaded: {
                if (item && item.uiScale !== undefined) {
                    item.uiScale = rightPanelContainer.barWindow.baseScale;
                }
                if (item && item.targetMasterHeight !== undefined && item.targetMasterHeight > 0) {
                    rightPanelContainer.barWindow.actionToastDynamicHeight = item.targetMasterHeight;
                }
                if (item && item.targetMasterWidth !== undefined && item.targetMasterWidth > 0) {
                    rightPanelContainer.barWindow.actionToastDynamicWidth = item.targetMasterWidth;
                }
            }
        }

        Connections {
            target: actionToastLoader.item
            ignoreUnknownSignals: true
            function onTargetMasterHeightChanged() {
                if (actionToastLoader.item && actionToastLoader.item.targetMasterHeight > 0) {
                    rightPanelContainer.barWindow.actionToastDynamicHeight = actionToastLoader.item.targetMasterHeight;
                }
            }
            function onTargetMasterWidthChanged() {
                if (actionToastLoader.item && actionToastLoader.item.targetMasterWidth > 0) {
                    rightPanelContainer.barWindow.actionToastDynamicWidth = actionToastLoader.item.targetMasterWidth;
                }
            }
        }
    }
}
