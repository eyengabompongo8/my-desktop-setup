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
        opacity: 0.32 * Math.min(1.0, Math.max(0.0, bgRoot.bgBlur)) * bgWallpaper.opacity
    }

    // Subtle semantic failure tint
    Rectangle {
        anchors.fill: parent
        color: bgRoot.red
        opacity: bgRoot.failed ? (0.06 * Math.min(1.0, Math.max(0.0, bgRoot.bgBlur)) * bgWallpaper.opacity) : 0.0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
}
