import QtQuick
import QtQuick.Effects
import "../"

Item {
    id: bgRoot
    anchors.fill: parent

    property real sc: 1.0
    property string staticWallpaperPath: ""
    property bool inputActive: false
    property real introState: 1.0
    property bool failed: false

    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color text: _theme.text
    readonly property color mauve: _theme.mauve
    readonly property color blue: _theme.blue
    readonly property color red: _theme.red

    property real globalOrbitAngle: 0
    NumberAnimation on globalOrbitAngle {
        from: 0; to: Math.PI * 2; duration: 90000; loops: Animation.Infinite; running: true
    }

    Rectangle {
        anchors.fill: parent
        color: bgRoot.base
    }

    Image {
        id: bgWallpaper
        anchors.fill: parent
        source: bgRoot.staticWallpaperPath
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        cache: false
    }

    MultiEffect {
        source: bgWallpaper
        anchors.fill: bgWallpaper
        blurEnabled: true
        blurMax: 64 * bgRoot.sc
        blur: 1.0
    }

    Rectangle {
        id: dimmer
        anchors.fill: parent
        color: "black"
        opacity: 0.25
    }

    Item {
        anchors.fill: parent

        Rectangle {
            width: parent.width * 0.8; height: width; radius: width / 2
            x: (parent.width / 2 - width / 2) + Math.cos(bgRoot.globalOrbitAngle * 2) * (200 * bgRoot.sc)
            y: (parent.height / 2 - height / 2) + Math.sin(bgRoot.globalOrbitAngle * 2) * (150 * bgRoot.sc)
            scale: 1.0 + Math.sin(bgRoot.globalOrbitAngle * 6) * 0.05
            opacity: bgRoot.inputActive ? 0.04 : 0.08
            color: bgRoot.mauve
            Behavior on color { ColorAnimation { duration: 1000 } }
            Behavior on opacity { NumberAnimation { duration: 600 } }
        }

        Rectangle {
            width: parent.width * 0.9; height: width; radius: width / 2
            x: (parent.width / 2 - width / 2) + Math.sin(bgRoot.globalOrbitAngle * 1.5) * (-200 * bgRoot.sc)
            y: (parent.height / 2 - height / 2) + Math.cos(bgRoot.globalOrbitAngle * 1.5) * (-150 * bgRoot.sc)
            scale: 1.0 + Math.cos(bgRoot.globalOrbitAngle * 5) * 0.05
            opacity: bgRoot.inputActive ? 0.03 : 0.06
            color: bgRoot.blue
            Behavior on color { ColorAnimation { duration: 1000 } }
            Behavior on opacity { NumberAnimation { duration: 600 } }
        }

        Item {
            anchors.fill: parent
            opacity: bgRoot.introState
            scale: 1.1 - (0.1 * bgRoot.introState)

            Repeater {
                model: 4
                Rectangle {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -40 * bgRoot.sc
                    width: (400 * bgRoot.sc) + (index * (220 * bgRoot.sc))
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.color: bgRoot.failed ? bgRoot.red : bgRoot.text
                    border.width: Math.max(1, 1 * bgRoot.sc)
                    opacity: bgRoot.failed ? (0.1 - (index * 0.02)) : (bgRoot.inputActive ? (0.02 - (index * 0.005)) : (0.04 - (index * 0.01)))
                    Behavior on border.color { ColorAnimation { duration: 600; easing.type: Easing.OutExpo } }
                    Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutExpo } }
                }
            }
        }
    }
}
