import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: osdBox

    required property var controller
    required property var scaler
    required property var mocha

    function s(val) {
        return scaler.s(val);
    }

    readonly property color currentProfileColor: {
        if (controller.osdType === "power") {
            let p = controller.osdSubText.toLowerCase();
            if (p === "perform" || p === "performance") return mocha.red;
            if (p === "saver" || p === "power-saver") return mocha.green;
            return mocha.blue; // balance
        }
        return mocha.blue;
    }

    property real pillHeight: s(44)
    property real pillWidth: {
        if (controller.osdType === "power") return s(230);
        if (controller.isToggleType) return s(220);
        return s(300);
    }

    readonly property real targetWidth: controller.isRevealed ? pillWidth : 0
    property real animWidth: targetWidth
    Behavior on animWidth {
        SpringAnimation {
            spring: 3.4
            damping: 0.30
            epsilon: 0.25
        }
    }

    readonly property real targetHeight: controller.isRevealed ? pillHeight : 0
    property real animHeight: targetHeight
    Behavior on animHeight {
        SpringAnimation {
            spring: 3.6
            damping: 0.32
            epsilon: 0.25
        }
    }

    width: Math.max(0, animWidth)
    height: Math.max(0, animHeight)

    // Inverted Island Background (matching TopBar ears)
    BottomIslandBackground {
        overshootExtension: osdBox.s(40)
        pillWidth: osdBox.width
        pillHeight: osdBox.height
        earRadius: osdBox.s(14)
        topRadius: osdBox.s(14)
        fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
        strokeWidth: 1.2

        Behavior on fillColor { ColorAnimation { duration: 200 } }
        Behavior on strokeColor { ColorAnimation { duration: 200 } }
    }

    // TopBar-style 2D bezel-bloom opacity & subtle edge-anchored scale
    readonly property real progress: Math.min(animHeight / osdBox.s(30), animWidth / osdBox.s(60))
    opacity: Math.max(0, Math.min(1.0, progress))
    scale: 0.94 + 0.06 * opacity
    transformOrigin: Item.Bottom
    visible: animHeight > 1 && animWidth > 1

    // Content Layout (clipped during spring bloom/collapse)
    Item {
        id: osdContentContainer
        anchors.fill: parent
        clip: true

        RowLayout {
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, osdBox.pillWidth - osdBox.s(28))
            height: osdBox.pillHeight
            spacing: osdBox.s(10)

        // Leading Icon inside subtle rounded badge
        Rectangle {
            id: iconBadge
            Layout.preferredWidth: osdBox.s(28)
            Layout.preferredHeight: osdBox.s(28)
            Layout.alignment: Qt.AlignVCenter
            radius: osdBox.s(14)
            color: {
                if (controller.osdMuted) return Qt.rgba(mocha.red.r, mocha.red.g, mocha.red.b, 0.20);
                if (controller.osdType === "power") return Qt.rgba(osdBox.currentProfileColor.r, osdBox.currentProfileColor.g, osdBox.currentProfileColor.b, 0.20);
                if (controller.isToggleType && !controller.osdState) return Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.30);
                return Qt.rgba(mocha.blue.r, mocha.blue.g, mocha.blue.b, 0.20);
            }

            Behavior on color {
                ColorAnimation { duration: 180 }
            }

            // Pop animation on icon / state update
            property real iconScale: 1.0
            scale: iconScale
            Behavior on iconScale {
                SpringAnimation {
                    spring: 4.0
                    damping: 0.28
                    epsilon: 0.01
                }
            }

            SequentialAnimation {
                id: iconPopAnim
                PropertyAnimation {
                    target: iconBadge
                    property: "iconScale"
                    to: 1.2
                    duration: 80
                    easing.type: Easing.OutQuad
                }
                PropertyAnimation {
                    target: iconBadge
                    property: "iconScale"
                    to: 1.0
                    duration: 160
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.2
                }
            }

            Text {
                id: iconGlyph
                anchors.centerIn: parent
                text: controller.osdIcon
                font.family: "SF Pro , Liga SFMono Nerd Font, Iosevka Nerd Font"
                font.pixelSize: osdBox.s(16)
                color: {
                    if (controller.osdMuted) return mocha.red;
                    if (controller.osdType === "power") return osdBox.currentProfileColor;
                    if (controller.isToggleType && !controller.osdState) return mocha.subtext0;
                    return mocha.blue;
                }

                Behavior on color {
                    ColorAnimation { duration: 180 }
                }

                onTextChanged: {
                    if (controller.isRevealed) {
                        iconPopAnim.restart();
                    }
                }
            }
        }

        // Center section (Label + Slider for Range types)
        ColumnLayout {
            visible: !controller.isBadgeOnlyType
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: osdBox.s(4)

            // Top line: Label & Percentage
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: controller.osdText
                    font.family: "SF Pro Text, SF Pro Display, sans-serif"
                    font.pixelSize: osdBox.s(12)
                    font.weight: Font.DemiBold
                    color: mocha.text
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: controller.osdSubText
                    font.family: "SF Pro Text, SF Pro Display, sans-serif"
                    font.pixelSize: osdBox.s(12)
                    font.weight: Font.Black
                    color: controller.osdMuted ? mocha.red : mocha.subtext0

                    Behavior on color {
                        ColorAnimation { duration: 180 }
                    }
                }
            }

            // Bottom line: Slider bar (unified color)
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: osdBox.s(6)

                // Track
                Rectangle {
                    anchors.fill: parent
                    radius: 99
                    color: Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.40)

                    // Fill (consistent mocha.blue across volume, brightness, kbd, mic; mocha.red when muted)
                    Rectangle {
                        id: progressFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width, Math.max(0, parent.width * (controller.osdValue / 100.0)))
                        radius: 99
                        color: controller.osdMuted ? mocha.red : mocha.blue

                        Behavior on width {
                            SpringAnimation {
                                spring: 4.2
                                damping: 0.36
                                epsilon: 0.25
                            }
                        }

                        Behavior on color {
                            ColorAnimation { duration: 180 }
                        }
                    }
                }
            }
        }

        // Badge-Only Row Layout (For Caps Lock, Num Lock, Camera, Power Profile)
        RowLayout {
            visible: controller.isBadgeOnlyType
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            Text {
                text: controller.osdText
                font.family: "SF Pro Text, SF Pro Display, sans-serif"
                font.pixelSize: osdBox.s(13)
                font.weight: Font.DemiBold
                color: mocha.text
                Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            // State pill badge (matching BatteryPopup power profile colors)
            Rectangle {
                id: badgeBox
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: badgeText.implicitWidth + osdBox.s(18)
                implicitHeight: osdBox.s(22)
                radius: 99
                color: {
                    if (controller.osdType === "power") return osdBox.currentProfileColor;
                    if (controller.osdState) return mocha.blue;
                    return Qt.rgba(mocha.surface1.r, mocha.surface1.g, mocha.surface1.b, 0.40);
                }

                Behavior on implicitWidth {
                    SpringAnimation {
                        spring: 3.5
                        damping: 0.32
                        epsilon: 0.25
                    }
                }

                property real badgeScale: 1.0
                scale: badgeScale
                Behavior on badgeScale {
                    SpringAnimation {
                        spring: 4.0
                        damping: 0.28
                        epsilon: 0.01
                    }
                }

                SequentialAnimation {
                    id: badgePopAnim
                    PropertyAnimation {
                        target: badgeBox
                        property: "badgeScale"
                        to: 1.15
                        duration: 80
                        easing.type: Easing.OutQuad
                    }
                    PropertyAnimation {
                        target: badgeBox
                        property: "badgeScale"
                        to: 1.0
                        duration: 160
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.2
                    }
                }

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: controller.osdSubText
                    font.family: "SF Pro Text, SF Pro Display, sans-serif"
                    font.pixelSize: osdBox.s(11)
                    font.weight: Font.Black
                    color: (controller.osdType === "power" || controller.osdState) ? mocha.crust : mocha.subtext0

                    onTextChanged: {
                        if (controller.isRevealed && controller.isBadgeOnlyType) {
                            badgePopAnim.restart();
                        }
                    }
                }

                Behavior on color {
                    ColorAnimation { duration: 180 }
                }
            }
        }
    }
    }
}