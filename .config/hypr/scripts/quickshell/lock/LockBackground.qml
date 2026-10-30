import QtQuick
import QtQuick.Effects
import "../"

Item {
    id: bgRoot
    anchors.fill: parent
    clip: true

    property real sc: 1.0
    property string staticWallpaperPath: ""
    property bool inputActive: false
    property real introState: 1.0
    property real bgBlur: 1.0
    property real desktopFade: 0.0
    property bool failed: false

    MatugenColors { id: _theme }
    readonly property color base: _theme ? _theme.base : "#0b0f12"
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"
    readonly property color blue: _theme ? _theme.blue : "#99ccfa"
    readonly property color red: _theme ? _theme.red : "#ffb4ab"

    property real globalOrbitAngle: 0
    NumberAnimation on globalOrbitAngle {
        from: 0; to: Math.PI * 2; duration: 90000; loops: Animation.Infinite; running: true
    }

    // Base background fallback
    Rectangle {
        anchors.fill: parent
        color: bgRoot.base
    }

    // Layer A: Live desktop snapshot (windows & quickshell components at moment of lock)
    // Fades OUT to 0 during intro, completely hidden while locked!
    Image {
        id: bgSnapshot
        anchors.fill: parent
        source: "file:///tmp/quickshell_lock_bg.png"
        fillMode: Image.PreserveAspectCrop
        cache: false
        asynchronous: false
        sourceSize.width: 1920
        sourceSize.height: 1080
        opacity: Math.max(0.0, 1.0 - bgRoot.desktopFade)
        visible: opacity > 0.001 && status === Image.Ready
    }

    // Layer B: Clean wallpaper (with 48px bleed margin to prevent edge-blur fade)
    // Fades IN to 1.0 during intro, stays 100% visible while locked!
    Image {
        id: bgWallpaper
        anchors.fill: parent
        anchors.margins: -48 * bgRoot.sc
        source: bgRoot.staticWallpaperPath
        fillMode: Image.PreserveAspectCrop
        cache: true
        asynchronous: false
        sourceSize.width: 1920 + 96
        sourceSize.height: 1080 + 96
        opacity: bgSnapshot.visible ? Math.min(1.0, bgRoot.desktopFade) : 1.0
        visible: opacity > 0.001
    }

    // Dynamic blur layer (samples from bleed margin, ensuring 100% edge-to-edge blur)
    MultiEffect {
        source: bgWallpaper
        anchors.fill: bgWallpaper
        autoPaddingEnabled: false
        blurEnabled: bgRoot.bgBlur > 0.01
        blurMax: 64 * bgRoot.sc
        blur: Math.min(1.0, Math.max(0.0, bgRoot.bgBlur))
        opacity: Math.min(1.0, Math.max(0.0, bgRoot.bgBlur)) * bgWallpaper.opacity
        visible: opacity > 0.01
    }

    // Subtle dark dimmer over blur
    Rectangle {
        id: dimmer
        anchors.fill: parent
        color: "black"
        opacity: 0.25 * Math.min(1.0, Math.max(0.0, bgRoot.bgBlur)) * bgWallpaper.opacity
    }

    // Ambient floating glow orbs and subtle accent rings
    Item {
        anchors.fill: parent
        opacity: Math.min(1.0, Math.max(0.0, bgRoot.bgBlur)) * bgWallpaper.opacity
        visible: opacity > 0.01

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
