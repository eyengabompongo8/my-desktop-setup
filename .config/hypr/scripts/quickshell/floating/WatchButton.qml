import QtQuick

Rectangle {
    id: btn

    property string iconText: ""
    property string labelText: ""
    property string iconFont: "Font Awesome 6 Free Solid"
    property bool primary: false
    property bool highlighted: false
    property color accentColor: "#cba6f7"
    property color textColor: "#cdd6f4"
    property color mantleColor: "#181825"
    property color crustColor: "#11111b"
    property real scaleFactor: 1.0
    signal clicked()

    implicitWidth: primary ? (112 * scaleFactor) : (42 * scaleFactor)
    implicitHeight: 42 * scaleFactor
    radius: 11 * scaleFactor

    color: primary
        ? (btnMouse.pressed ? Qt.darker(accentColor, 1.15) : (btnMouse.containsMouse ? Qt.lighter(accentColor, 1.07) : accentColor))
        : (highlighted
            ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18)
            : (btnMouse.pressed
                ? Qt.rgba(textColor.r, textColor.g, textColor.b, 0.14)
                : (btnMouse.containsMouse
                    ? Qt.rgba(textColor.r, textColor.g, textColor.b, 0.09)
                    : Qt.rgba(mantleColor.r, mantleColor.g, mantleColor.b, 0.65))))
    border.width: primary ? 0 : 1
    border.color: highlighted
        ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.45)
        : (btnMouse.containsMouse
            ? Qt.rgba(textColor.r, textColor.g, textColor.b, 0.18)
            : Qt.rgba(textColor.r, textColor.g, textColor.b, 0.10))

    scale: btnMouse.pressed ? 0.95 : 1.0
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }

    Row {
        anchors.centerIn: parent
        spacing: 7 * btn.scaleFactor

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: btn.iconText
            font.family: btn.iconFont
            font.pixelSize: (btn.primary ? 14 : 13) * btn.scaleFactor
            color: btn.primary ? btn.crustColor : (btn.highlighted ? btn.accentColor : btn.textColor)
        }

        Text {
            visible: btn.labelText !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: btn.labelText
            font.family: "SF Compact Text"
            font.bold: true
            font.pixelSize: 12 * btn.scaleFactor
            color: btn.primary ? btn.crustColor : (btn.highlighted ? btn.accentColor : btn.textColor)
        }
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
