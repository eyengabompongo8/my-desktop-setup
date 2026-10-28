import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../"

RowLayout {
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

    spacing: s(4)

    Rectangle {
        width: s(30); height: s(30); radius: s(15)
        color: maIcon.containsMouse ? theme.surface2 : theme.surface0
        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
            anchors.centerIn: parent
            font.family: "SF Pro "
            text: audioCtrl.mutedValue ? audioCtrl.iconOff : audioCtrl.iconOn
            color: audioCtrl.mutedValue ? theme.red : theme.text
            font.pixelSize: s(16)
        }
        MouseArea {
            id: maIcon; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: audioCtrl.muteUpdate(!audioCtrl.mutedValue)
        }
    }

    Slider {
        id: volSlider
        Layout.preferredWidth: s(60)
        from: 0.0; to: 1.0; value: audioCtrl.volumeValue
        onValueChanged: audioCtrl.volumeUpdate(value)

        background: Rectangle {
            x: volSlider.leftPadding; y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
            implicitWidth: s(60); implicitHeight: s(4)
            width: volSlider.availableWidth; height: implicitHeight
            radius: s(2)
            color: theme.surface2
            Rectangle {
                width: volSlider.visualPosition * parent.width
                height: parent.height
                color: audioCtrl.mutedValue ? theme.subtext0 : theme.mauve
                radius: s(2)
            }
        }
        handle: Rectangle {
            x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
            y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
            implicitWidth: s(12); implicitHeight: s(12); radius: s(6)
            color: audioCtrl.mutedValue ? theme.subtext0 : theme.mauve
        }
    }

    Rectangle {
        visible: audioCtrl.hasDropdown
        width: s(20); height: s(30); color: "transparent"
        Text {
            anchors.centerIn: parent
            font.family: "SF Pro "
            text: audioCtrl.fitsOutsideBottom ? "󰅃" : "󰅀"
            color: theme.text
            font.pixelSize: s(16)
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: audioCtrl.dropdownClicked() }
    }
}