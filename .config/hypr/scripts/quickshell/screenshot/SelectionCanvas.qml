import QtQuick
import "../"

Item {
    id: canvas
    anchors.fill: parent

    required property var rootWindow
    required property var theme

    function s(val) { return rootWindow.s(val); }

    Item {
        anchors.fill: parent
        z: 1
        Rectangle {
            anchors.fill: parent
            color: rootWindow.dimColor
            opacity: (!rootWindow.isSelecting && !rootWindow.hasSelection) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Text {
                anchors.centerIn: parent
                text: rootWindow.isVideoMode ? "Select region to record (or maximize for full screen)" : "Select region to capture"
                font.family: "SF Pro Display"; font.weight: Font.DemiBold; font.pixelSize: s(24); color: theme.text
            }
        }
        Item {
            anchors.fill: parent
            opacity: (rootWindow.isSelecting || rootWindow.hasSelection) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Rectangle { x: 0; y: 0; width: parent.width; height: rootWindow.selY; color: rootWindow.dimColor }
            Rectangle { x: 0; y: rootWindow.selY + rootWindow.selH; width: parent.width; height: parent.height - (rootWindow.selY + rootWindow.selH); color: rootWindow.dimColor }
            Rectangle { x: 0; y: rootWindow.selY; width: rootWindow.selX; height: rootWindow.selH; color: rootWindow.dimColor }
            Rectangle { x: rootWindow.selX + rootWindow.selW; y: rootWindow.selY; width: parent.width - (rootWindow.selX + rootWindow.selW); height: rootWindow.selH; color: rootWindow.dimColor }
        }
    }

    Rectangle {
        visible: rootWindow.isSelecting || rootWindow.hasSelection
        x: rootWindow.selX; y: rootWindow.selY; width: rootWindow.selW; height: rootWindow.selH
        color: (rootWindow.showQrPopup && rootWindow.isQrSuccess) ? Qt.alpha(theme.green, 0.15) : (rootWindow.isVideoMode ? Qt.alpha(theme.red, 0.05) : rootWindow.selectionTint)
        border.color: (rootWindow.showQrPopup && rootWindow.isQrSuccess) ? theme.green : (rootWindow.isVideoMode ? theme.red : rootWindow.accentColor)
        border.width: s(4)
        z: 5
    }

    component Handle: Rectangle {
        width: s(20); height: s(20); radius: s(10)
        color: rootWindow.handleColor; border.color: rootWindow.isVideoMode ? theme.red : rootWindow.accentColor; border.width: s(4)
        visible: (rootWindow.hasSelection || rootWindow.isSelecting) && !rootWindow.isScanningQr && !rootWindow.showQrPopup; z: 10
    }
    Handle { x: rootWindow.selX - width / 2; y: rootWindow.selY - height / 2 }
    Handle { x: rootWindow.selX + rootWindow.selW - width / 2; y: rootWindow.selY - height / 2 }
    Handle { x: rootWindow.selX - width / 2; y: rootWindow.selY + rootWindow.selH - height / 2 }
    Handle { x: rootWindow.selX + rootWindow.selW - width / 2; y: rootWindow.selY + rootWindow.selH - height / 2 }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        z: 20

        function getInteractionMode(mx, my, mods) {
            if (!rootWindow.hasSelection) return 1;
            if (mods & Qt.ShiftModifier) return 2;
            let margin = s(20);
            let onLeftLine = Math.abs(mx - rootWindow.selX) <= margin;
            let onRightLine = Math.abs(mx - (rootWindow.selX + rootWindow.selW)) <= margin;
            let onTopLine = Math.abs(my - rootWindow.selY) <= margin;
            let onBottomLine = Math.abs(my - (rootWindow.selY + rootWindow.selH)) <= margin;
            let withinX = mx >= (rootWindow.selX - margin) && mx <= (rootWindow.selX + rootWindow.selW + margin);
            let withinY = my >= (rootWindow.selY - margin) && my <= (rootWindow.selY + rootWindow.selH + margin);

            if (onTopLine && onLeftLine) return 3;
            if (onTopLine && onRightLine) return 5;
            if (onBottomLine && onLeftLine) return 8;
            if (onBottomLine && onRightLine) return 10;
            if (onTopLine && withinX) return 4;
            if (onBottomLine && withinX) return 9;
            if (onLeftLine && withinY) return 6;
            if (onRightLine && withinY) return 7;
            return 1;
        }

        onPositionChanged: (mouse) => {
            let mode = rootWindow.isSelecting ? rootWindow.interactionMode : getInteractionMode(mouse.x, mouse.y, mouse.modifiers);
            switch(mode) {
                case 2: cursorShape = Qt.ClosedHandCursor; break;
                case 3: case 10: cursorShape = Qt.SizeFDiagCursor; break;
                case 5: case 8: cursorShape = Qt.SizeBDiagCursor; break;
                case 4: case 9: cursorShape = Qt.SizeVerCursor; break;
                case 6: case 7: cursorShape = Qt.SizeHorCursor; break;
                default: cursorShape = Qt.CrossCursor; break;
            }

            if (!rootWindow.isSelecting) return;
            let dx = mouse.x - rootWindow.anchorX; let dy = mouse.y - rootWindow.anchorY;
            let clamp = (val, min, max) => Math.max(min, Math.min(max, val));

            if (rootWindow.interactionMode === 1) {
                rootWindow.endX = clamp(mouse.x, 0, rootWindow.width); rootWindow.endY = clamp(mouse.y, 0, rootWindow.height);
            } else if (rootWindow.interactionMode === 2) {
                let targetX = clamp(rootWindow.initX + dx, 0, rootWindow.width - rootWindow.initW); let targetY = clamp(rootWindow.initY + dy, 0, rootWindow.height - rootWindow.initH);
                rootWindow.startX = targetX; rootWindow.startY = targetY; rootWindow.endX = targetX + rootWindow.initW; rootWindow.endY = targetY + rootWindow.initH;
            } else {
                let nx = rootWindow.initX, ny = rootWindow.initY, nw = rootWindow.initW, nh = rootWindow.initH;
                if ([3, 6, 8].includes(rootWindow.interactionMode)) { nx = clamp(rootWindow.initX + dx, 0, rootWindow.initX + rootWindow.initW - 10); nw = rootWindow.initW + (rootWindow.initX - nx); }
                if ([5, 7, 10].includes(rootWindow.interactionMode)) { nw = clamp(rootWindow.initW + dx, 10, rootWindow.width - rootWindow.initX); }
                if ([3, 4, 5].includes(rootWindow.interactionMode)) { ny = clamp(rootWindow.initY + dy, 0, rootWindow.initY + rootWindow.initH - 10); nh = rootWindow.initH + (rootWindow.initY - ny); }
                if ([8, 9, 10].includes(rootWindow.interactionMode)) { nh = clamp(rootWindow.initH + dy, 10, rootWindow.height - rootWindow.initY); }
                rootWindow.startX = nx; rootWindow.startY = ny; rootWindow.endX = nx + nw; rootWindow.endY = ny + nh;
            }
        }

        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) { Qt.quit(); return; }

            rootWindow.cancelQrAndMaximize();

            rootWindow.interactionMode = getInteractionMode(mouse.x, mouse.y, mouse.modifiers);
            rootWindow.isSelecting = true;
            if (rootWindow.interactionMode !== 1) rootWindow.isMaximized = false;
            rootWindow.anchorX = mouse.x; rootWindow.anchorY = mouse.y;
            rootWindow.initX = rootWindow.selX; rootWindow.initY = rootWindow.selY; rootWindow.initW = rootWindow.selW; rootWindow.initH = rootWindow.selH;

            if (rootWindow.interactionMode === 1) {
                let clamp = (val, min, max) => Math.max(min, Math.min(max, val));
                let clampedX = clamp(mouse.x, 0, rootWindow.width); let clampedY = clamp(mouse.y, 0, rootWindow.height);
                rootWindow.startX = clampedX; rootWindow.startY = clampedY; rootWindow.endX = clampedX; rootWindow.endY = clampedY;
                rootWindow.hasSelection = false; rootWindow.isMaximized = false;
            }
        }

        onReleased: {
            if (rootWindow.isSelecting) {
                rootWindow.isSelecting = false;
                if (rootWindow.selW > 10 && rootWindow.selH > 10) {
                    rootWindow.hasSelection = true; rootWindow.saveCache();
                } else { rootWindow.hasSelection = false; }
            }
        }
    }
}