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
            return mocha.blue;
        }
        return mocha.blue;
    }

    readonly property color accentColor: {
        if (controller.osdMuted) return mocha.red;
        if (controller.osdType === "power") return osdBox.currentProfileColor;
        if (controller.isToggleType && !controller.osdState) return mocha.subtext0;
        return mocha.blue;
    }

    property real pillHeight: s(44)
    property real pillWidth: {
        if (controller.osdType === "power") return s(236);
        if (controller.isToggleType) return s(224);
        return s(304);
    }

    width: pillWidth
    height: pillHeight

    Behavior on width {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    opacity: controller.isRevealed ? 1.0 : 0.0
    scale: controller.isRevealed ? 1.0 : 0.96
    transformOrigin: Item.Bottom
    visible: opacity > 0.01

    Behavior on opacity {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    // Translucent dark precision card
    Rectangle {
        id: cardBackground
        anchors.fill: parent
        radius: osdBox.s(12)
        color: Qt.alpha(mocha.base, 0.82)
        border.width: 1
        border.color: controller.osdMuted
            ? Qt.alpha(mocha.red, 0.28)
            : Qt.alpha(mocha.text, 0.10)

        Behavior on border.color {
            ColorAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }

        // Inset top accent hairline
        Rectangle {
            height: 1
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: parent.radius
            anchors.rightMargin: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(osdBox.accentColor, 0.65) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Content Layout
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: osdBox.s(12)
        anchors.rightMargin: osdBox.s(12)
        spacing: osdBox.s(10)

        // Leading Icon inside crisp 8px badge
        Rectangle {
            id: iconBadge
            Layout.preferredWidth: osdBox.s(28)
            Layout.preferredHeight: osdBox.s(28)
            Layout.alignment: Qt.AlignVCenter
            radius: osdBox.s(8)
            color: Qt.alpha(osdBox.accentColor, 0.16)
            border.width: 1
            border.color: Qt.alpha(osdBox.accentColor, 0.26)

            Behavior on color {
                ColorAnimation {
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on border.color {
                ColorAnimation {
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }

            Text {
                id: iconGlyph
                anchors.centerIn: parent
                text: controller.osdIcon
                font.family: "SF Pro "
                font.pixelSize: osdBox.s(15)
                color: osdBox.accentColor

                Behavior on color {
                    ColorAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        // Center section (Label + Slider for Range types)
        ColumnLayout {
            visible: !controller.isBadgeOnlyType
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: osdBox.s(5)

            // Top line: Label & Percentage
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false

                Text {
                    text: controller.osdText
                    font.family: "SF Compact Display"
                    font.pixelSize: osdBox.s(12)
                    font.weight: Font.DemiBold
                    color: mocha.text
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: controller.osdSubText
                    font.family: "SF Compact Display"
                    font.pixelSize: osdBox.s(12)
                    font.weight: Font.Bold
                    color: controller.osdMuted ? mocha.red : mocha.subtext0

                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            // Bottom line: Recessed slider track
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: osdBox.s(6)

                Rectangle {
                    anchors.fill: parent
                    radius: osdBox.s(4)
                    color: Qt.alpha(mocha.crust, 0.55)
                    border.width: 1
                    border.color: Qt.alpha(mocha.text, 0.08)

                    Rectangle {
                        id: progressFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width, Math.max(0, parent.width * (controller.osdValue / 100.0)))
                        radius: osdBox.s(4)
                        color: controller.osdMuted ? mocha.red : mocha.blue

                        Behavior on width {
                            NumberAnimation {
                                duration: 140
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 160
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }

        // Badge-Only Row Layout (For Caps Lock, Num Lock, Camera, Power Profile)
        RowLayout {
            visible: controller.isBadgeOnlyType
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.alignment: Qt.AlignVCenter

            Text {
                text: controller.osdText
                font.family: "SF Compact Display"
                font.pixelSize: osdBox.s(13)
                font.weight: Font.DemiBold
                color: mocha.text
                Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            // State pill badge
            Rectangle {
                id: badgeBox
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: badgeText.implicitWidth + osdBox.s(16)
                Layout.preferredHeight: osdBox.s(22)
                radius: osdBox.s(7)
                color: (controller.osdType === "power" || controller.osdState)
                    ? Qt.alpha(osdBox.accentColor, 0.20)
                    : Qt.alpha(mocha.crust, 0.50)
                border.width: 1
                border.color: (controller.osdType === "power" || controller.osdState)
                    ? Qt.alpha(osdBox.accentColor, 0.35)
                    : Qt.alpha(mocha.text, 0.10)

                Behavior on Layout.preferredWidth {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: controller.osdSubText
                    font.family: "SF Compact Display"
                    font.pixelSize: osdBox.s(11)
                    font.weight: Font.Bold
                    color: (controller.osdType === "power" || controller.osdState)
                        ? osdBox.accentColor
                        : mocha.subtext0

                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
    }
}
