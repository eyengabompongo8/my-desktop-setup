import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: canvas
    anchors.fill: parent

    required property var rootWindow
    required property var theme

    function s(val) { return rootWindow.s(val); }

    readonly property color activeAccent: (rootWindow.showQrPopup && rootWindow.isQrSuccess)
        ? theme.green
        : (rootWindow.isVideoMode ? theme.red : rootWindow.accentColor)

    // Dimmed backdrop (empty state vs cutout around selection)
    Item {
        anchors.fill: parent
        z: 1

        Rectangle {
            anchors.fill: parent
            color: rootWindow.dimColor
            opacity: (!rootWindow.isSelecting && !rootWindow.hasSelection) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            // Centered Precision HUD Prompt
            Rectangle {
                anchors.centerIn: parent
                width: promptCol.implicitWidth + s(40)
                height: promptCol.implicitHeight + s(28)
                radius: s(13)
                color: Qt.alpha(theme.base, 0.82)
                border.color: Qt.alpha(theme.text, 0.12)
                border.width: s(1)

                // Inset top accent hairline
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.left: parent.left
                    anchors.leftMargin: parent.radius
                    anchors.right: parent.right
                    anchors.rightMargin: parent.radius
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.alpha(canvas.activeAccent, 0.75) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                ColumnLayout {
                    id: promptCol
                    anchors.centerIn: parent
                    spacing: s(8)

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: s(10)

                        Rectangle {
                            Layout.preferredWidth: s(28)
                            Layout.preferredHeight: s(28)
                            radius: s(8)
                            color: Qt.alpha(canvas.activeAccent, 0.16)
                            border.color: Qt.alpha(canvas.activeAccent, 0.45)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                font.family: "SF Pro "
                                text: rootWindow.isVideoMode ? "" : "󰄄"
                                color: canvas.activeAccent
                                font.pixelSize: s(15)
                            }
                        }

                        Text {
                            text: rootWindow.isVideoMode ? "Select region to record" : "Select region to capture"
                            font.family: "SF Compact Display"
                            font.weight: Font.DemiBold
                            font.pixelSize: s(17)
                            color: theme.text
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: s(10)

                        component HintChip: RowLayout {
                            property string keyText: ""
                            property string descText: ""
                            spacing: s(5)

                            Rectangle {
                                Layout.preferredWidth: keyLbl.implicitWidth + s(10)
                                Layout.preferredHeight: s(19)
                                radius: s(5)
                                color: Qt.alpha(theme.surface0, 0.75)
                                border.color: Qt.alpha(theme.text, 0.10)
                                border.width: 1

                                Text {
                                    id: keyLbl
                                    anchors.centerIn: parent
                                    text: keyText
                                    font.family: "SF Compact Text"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: s(11)
                                    color: theme.text
                                }
                            }

                            Text {
                                text: descText
                                font.family: "SF Compact Text"
                                font.pixelSize: s(11)
                                color: theme.subtext0
                            }
                        }

                        HintChip { keyText: "Drag"; descText: "Region" }
                        HintChip { keyText: "F11"; descText: "Full Screen" }
                        HintChip { keyText: "Tab"; descText: rootWindow.isVideoMode ? "Photo" : "Video" }
                        HintChip { keyText: "Esc"; descText: "Cancel" }
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            opacity: (rootWindow.isSelecting || rootWindow.hasSelection) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Rectangle { x: 0; y: 0; width: parent.width; height: rootWindow.selY; color: rootWindow.dimColor }
            Rectangle { x: 0; y: rootWindow.selY + rootWindow.selH; width: parent.width; height: parent.height - (rootWindow.selY + rootWindow.selH); color: rootWindow.dimColor }
            Rectangle { x: 0; y: rootWindow.selY; width: rootWindow.selX; height: rootWindow.selH; color: rootWindow.dimColor }
            Rectangle { x: rootWindow.selX + rootWindow.selW; y: rootWindow.selY; width: parent.width - (rootWindow.selX + rootWindow.selW); height: rootWindow.selH; color: rootWindow.dimColor }
        }
    }

    // Outer subtle contrast frame so border pops on light or dark wallpapers
    Rectangle {
        visible: rootWindow.isSelecting || rootWindow.hasSelection
        x: rootWindow.selX - 1
        y: rootWindow.selY - 1
        width: rootWindow.selW + 2
        height: rootWindow.selH + 2
        color: "transparent"
        border.color: Qt.alpha(theme.crust, 0.55)
        border.width: 1
        z: 4
    }

    // Crisp Selection Frame
    Rectangle {
        id: selectionFrame
        visible: rootWindow.isSelecting || rootWindow.hasSelection
        x: rootWindow.selX
        y: rootWindow.selY
        width: rootWindow.selW
        height: rootWindow.selH
        color: (rootWindow.showQrPopup && rootWindow.isQrSuccess)
            ? Qt.alpha(theme.green, 0.14)
            : (rootWindow.isVideoMode ? Qt.alpha(theme.red, 0.04) : rootWindow.selectionTint)
        border.color: canvas.activeAccent
        border.width: s(2)
        clip: true
        z: 5

        Behavior on border.color { ColorAnimation { duration: 160 } }

        // Subtle QR scan sweep line while scanning
        Rectangle {
            id: qrScanBeam
            visible: rootWindow.isScanningQr
            anchors.left: parent.left
            anchors.right: parent.right
            height: s(28)
            y: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.85; color: Qt.alpha(theme.green, 0.28) }
                GradientStop { position: 1.0; color: Qt.alpha(theme.green, 0.85) }
            }

            SequentialAnimation on y {
                running: rootWindow.isScanningQr && selectionFrame.visible
                loops: Animation.Infinite
                NumberAnimation { from: -s(28); to: rootWindow.selH; duration: 950; easing.type: Easing.InOutSine }
            }
        }
    }

    // Precision Viewfinder Corner Brackets
    Item {
        id: cornerHandles
        visible: (rootWindow.hasSelection || rootWindow.isSelecting) && !rootWindow.isScanningQr && !rootWindow.showQrPopup && rootWindow.selW >= s(24) && rootWindow.selH >= s(24)
        z: 10

        readonly property real armLen: Math.min(s(14), Math.max(s(8), Math.min(rootWindow.selW, rootWindow.selH) * 0.25))
        readonly property real armThick: s(3)

        // Top-Left
        Rectangle { x: rootWindow.selX - 1; y: rootWindow.selY - 1; width: cornerHandles.armLen; height: cornerHandles.armThick; radius: s(1.5); color: canvas.activeAccent }
        Rectangle { x: rootWindow.selX - 1; y: rootWindow.selY - 1; width: cornerHandles.armThick; height: cornerHandles.armLen; radius: s(1.5); color: canvas.activeAccent }

        // Top-Right
        Rectangle { x: rootWindow.selX + rootWindow.selW - cornerHandles.armLen + 1; y: rootWindow.selY - 1; width: cornerHandles.armLen; height: cornerHandles.armThick; radius: s(1.5); color: canvas.activeAccent }
        Rectangle { x: rootWindow.selX + rootWindow.selW - cornerHandles.armThick + 1; y: rootWindow.selY - 1; width: cornerHandles.armThick; height: cornerHandles.armLen; radius: s(1.5); color: canvas.activeAccent }

        // Bottom-Left
        Rectangle { x: rootWindow.selX - 1; y: rootWindow.selY + rootWindow.selH - cornerHandles.armThick + 1; width: cornerHandles.armLen; height: cornerHandles.armThick; radius: s(1.5); color: canvas.activeAccent }
        Rectangle { x: rootWindow.selX - 1; y: rootWindow.selY + rootWindow.selH - cornerHandles.armLen + 1; width: cornerHandles.armThick; height: cornerHandles.armLen; radius: s(1.5); color: canvas.activeAccent }

        // Bottom-Right
        Rectangle { x: rootWindow.selX + rootWindow.selW - cornerHandles.armLen + 1; y: rootWindow.selY + rootWindow.selH - cornerHandles.armThick + 1; width: cornerHandles.armLen; height: cornerHandles.armThick; radius: s(1.5); color: canvas.activeAccent }
        Rectangle { x: rootWindow.selX + rootWindow.selW - cornerHandles.armThick + 1; y: rootWindow.selY + rootWindow.selH - cornerHandles.armLen + 1; width: cornerHandles.armThick; height: cornerHandles.armLen; radius: s(1.5); color: canvas.activeAccent }

        // Subtle Edge Midpoint Ticks (visible when selection is wide/tall enough)
        Rectangle {
            visible: rootWindow.selW > s(90)
            x: rootWindow.selX + (rootWindow.selW - s(14)) / 2
            y: rootWindow.selY - 1
            width: s(14); height: cornerHandles.armThick; radius: s(1.5)
            color: theme.text; opacity: 0.85
        }
        Rectangle {
            visible: rootWindow.selW > s(90)
            x: rootWindow.selX + (rootWindow.selW - s(14)) / 2
            y: rootWindow.selY + rootWindow.selH - cornerHandles.armThick + 1
            width: s(14); height: cornerHandles.armThick; radius: s(1.5)
            color: theme.text; opacity: 0.85
        }
        Rectangle {
            visible: rootWindow.selH > s(90)
            x: rootWindow.selX - 1
            y: rootWindow.selY + (rootWindow.selH - s(14)) / 2
            width: cornerHandles.armThick; height: s(14); radius: s(1.5)
            color: theme.text; opacity: 0.85
        }
        Rectangle {
            visible: rootWindow.selH > s(90)
            x: rootWindow.selX + rootWindow.selW - cornerHandles.armThick + 1
            y: rootWindow.selY + (rootWindow.selH - s(14)) / 2
            width: cornerHandles.armThick; height: s(14); radius: s(1.5)
            color: theme.text; opacity: 0.85
        }
    }

    // Live Dimension & Status HUD Chip
    Rectangle {
        id: dimBadge
        visible: (rootWindow.isSelecting || rootWindow.hasSelection) && rootWindow.selW > 10 && rootWindow.selH > 10 && !rootWindow.showQrPopup
        z: 12
        width: dimRow.implicitWidth + s(16)
        height: s(24)
        radius: s(7)
        color: Qt.alpha(theme.base, 0.84)
        border.color: Qt.alpha(theme.text, 0.12)
        border.width: 1

        property bool fitsAbove: rootWindow.selY >= (height + s(10))
        x: Math.max(s(8), Math.min(rootWindow.width - width - s(8), rootWindow.selX + (fitsAbove ? 0 : s(8))))
        y: fitsAbove ? (rootWindow.selY - height - s(8)) : (rootWindow.selY + s(8))

        RowLayout {
            id: dimRow
            anchors.centerIn: parent
            spacing: s(6)

            Rectangle {
                Layout.preferredWidth: s(6)
                Layout.preferredHeight: s(6)
                radius: s(3)
                color: rootWindow.isScanningQr ? theme.green : canvas.activeAccent
            }

            Text {
                text: rootWindow.isScanningQr
                    ? "Scanning QR..."
                    : (Math.round(rootWindow.selW) + " × " + Math.round(rootWindow.selH))
                font.family: "SF Compact Display"
                font.weight: Font.DemiBold
                font.pixelSize: s(12)
                color: theme.text
            }
        }
    }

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
