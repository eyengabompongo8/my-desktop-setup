import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../"

Rectangle {
    id: audioCtrl

    required property var rootWindow
    required property var theme
    property bool fitsOutsideBottom: true

    property string iconOn: ""
    property string iconOff: ""
    property real volumeValue: 1.0
    property bool mutedValue: false
    property bool hasDropdown: false

    signal volumeUpdate(real newVol)
    signal muteUpdate(bool newMute)
    signal dropdownClicked()

    function s(val) { return rootWindow.s(val); }

    height: s(32)
    radius: s(8)
    color: Qt.alpha(theme.crust, 0.40)
    border.color: audioCtrl.mutedValue ? Qt.alpha(theme.red, 0.30) : Qt.alpha(theme.text, 0.08)
    border.width: 1
    Behavior on border.color { ColorAnimation { duration: 150 } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: s(3)
        anchors.rightMargin: s(4)
        spacing: s(4)

        // Mute Toggle Button
        Rectangle {
            Layout.preferredWidth: s(26)
            Layout.preferredHeight: s(26)
            radius: s(6)
            color: audioCtrl.mutedValue
                ? (maIcon.containsMouse ? Qt.alpha(theme.red, 0.24) : Qt.alpha(theme.red, 0.14))
                : (maIcon.containsMouse ? Qt.alpha(theme.surface1, 0.70) : "transparent")
            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                anchors.centerIn: parent
                font.family: "SF Pro "
                text: audioCtrl.mutedValue ? audioCtrl.iconOff : audioCtrl.iconOn
                color: audioCtrl.mutedValue ? theme.red : theme.text
                font.pixelSize: s(15)
            }

            MouseArea {
                id: maIcon
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: audioCtrl.muteUpdate(!audioCtrl.mutedValue)
            }
        }

        // Recessed Precision Slider
        Slider {
            id: volSlider
            Layout.fillWidth: true
            Layout.preferredHeight: s(24)
            from: 0.0
            to: 1.0
            value: audioCtrl.volumeValue
            onValueChanged: audioCtrl.volumeUpdate(value)

            background: Rectangle {
                x: volSlider.leftPadding
                y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                implicitWidth: s(56)
                implicitHeight: s(5)
                width: volSlider.availableWidth
                height: implicitHeight
                radius: s(2.5)
                color: Qt.alpha(theme.crust, 0.65)
                border.color: Qt.alpha(theme.text, 0.08)
                border.width: 1

                Rectangle {
                    width: volSlider.visualPosition * parent.width
                    height: parent.height
                    color: audioCtrl.mutedValue ? Qt.alpha(theme.subtext0, 0.55) : theme.red
                    radius: s(2.5)
                }
            }

            handle: Rectangle {
                x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
                y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                implicitWidth: s(8)
                implicitHeight: s(13)
                radius: s(3)
                color: audioCtrl.mutedValue ? theme.subtext0 : theme.text
                border.color: audioCtrl.mutedValue ? Qt.alpha(theme.crust, 0.6) : Qt.alpha(theme.red, 0.85)
                border.width: 1
            }
        }

        // Optional Mic Device Dropdown Chevron
        Rectangle {
            visible: audioCtrl.hasDropdown
            Layout.preferredWidth: s(22)
            Layout.preferredHeight: s(26)
            radius: s(6)
            color: maDrop.containsMouse ? Qt.alpha(theme.surface1, 0.70) : "transparent"
            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                anchors.centerIn: parent
                font.family: "SF Pro "
                text: audioCtrl.fitsOutsideBottom ? "󰅃" : "󰅀"
                color: maDrop.containsMouse ? theme.text : theme.subtext0
                font.pixelSize: s(14)
            }

            MouseArea {
                id: maDrop
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: audioCtrl.dropdownClicked()
            }
        }
    }
}
