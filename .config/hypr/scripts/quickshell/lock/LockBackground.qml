import QtQuick
import QtQuick.Effects
import QtMultimedia
import "../"

Item {
    id: bgRoot
    anchors.fill: parent
    clip: true

    property real sc: 1.0
    property string staticWallpaperPath: ""
    property string videoWallpaperPath: ""
    property bool inputActive: false
    property real introState: 1.0
    property real bgBlur: 0.0
    property real desktopFade: 0.0
    property bool failed: false

    readonly property real clampedBlur: Math.min(1.0, Math.max(0.0, bgRoot.bgBlur))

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

    // Layer B: Wallpaper + optional Live Video (with 48px bleed margin to prevent edge-blur fade)
    Item {
        id: wallpaperLayer
        anchors.fill: parent
        anchors.margins: -48 * bgRoot.sc
        opacity: bgSnapshot.visible ? Math.min(1.0, bgRoot.desktopFade) : 1.0
        visible: opacity > 0.001

        Image {
            id: bgWallpaper
            anchors.fill: parent
            source: bgRoot.staticWallpaperPath
            fillMode: Image.PreserveAspectCrop
            cache: true
            asynchronous: false
            sourceSize.width: 1920 + 96
            sourceSize.height: 1080 + 96
        }

        MediaPlayer {
            id: bgVideoPlayer
            source: bgRoot.videoWallpaperPath
            loops: MediaPlayer.Infinite
            videoOutput: bgVideoOutput
            audioOutput: AudioOutput {
                muted: true
            }
            onSourceChanged: {
                if (source.toString() !== "") {
                    play();
                } else {
                    stop();
                }
            }
            Component.onCompleted: {
                if (source.toString() !== "") {
                    play();
                }
            }
            Component.onDestruction: stop()
        }

        VideoOutput {
            id: bgVideoOutput
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            visible: bgRoot.videoWallpaperPath !== "" && bgVideoPlayer.hasVideo
        }
    }

    // Soft feathered radial mask centered behind the idle clock & date
    Item {
        id: clockBlurMaskContainer
        anchors.fill: wallpaperLayer
        visible: false
        layer.enabled: true

        Canvas {
            id: clockBlurMaskCanvas
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40 * bgRoot.sc
            width: 960 * bgRoot.sc
            height: 520 * bgRoot.sc
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.save();
                ctx.translate(width / 2, height / 2);
                ctx.scale(1.0, height / Math.max(1, width));
                let r = width / 2;
                let grad = ctx.createRadialGradient(0, 0, 0, 0, 0, r);
                grad.addColorStop(0.0, "rgba(0, 0, 0, 1.0)");
                grad.addColorStop(0.25, "rgba(0, 0, 0, 0.88)");
                grad.addColorStop(0.48, "rgba(0, 0, 0, 0.55)");
                grad.addColorStop(0.70, "rgba(0, 0, 0, 0.22)");
                grad.addColorStop(0.86, "rgba(0, 0, 0, 0.06)");
                grad.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                ctx.fillStyle = grad;
                ctx.fillRect(-r, -r, r * 2, r * 2);
                ctx.restore();
            }
        }
    }

    // Idle clock-only halo blur (fades out as full-screen auth blur takes over)
    MultiEffect {
        id: clockHaloBlur
        source: wallpaperLayer
        anchors.fill: wallpaperLayer
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 48 * bgRoot.sc
        blur: 0.65
        maskEnabled: true
        maskSource: clockBlurMaskContainer
        maskThresholdMin: 0.5
        maskSpreadAtMin: 0.5
        opacity: (1.0 - bgRoot.clampedBlur) * wallpaperLayer.opacity
        visible: opacity > 0.01
    }

    // Matching subtle radial scrim behind the idle clock & date for contrast
    Canvas {
        id: clockHaloScrim
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -40 * bgRoot.sc
        width: 960 * bgRoot.sc
        height: 520 * bgRoot.sc
        opacity: (1.0 - bgRoot.clampedBlur) * wallpaperLayer.opacity
        visible: opacity > 0.01
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.save();
            ctx.translate(width / 2, height / 2);
            ctx.scale(1.0, height / Math.max(1, width));
            let r = width / 2;
            let grad = ctx.createRadialGradient(0, 0, 0, 0, 0, r);
            grad.addColorStop(0.0, "rgba(0, 0, 0, 0.24)");
            grad.addColorStop(0.35, "rgba(0, 0, 0, 0.14)");
            grad.addColorStop(0.65, "rgba(0, 0, 0, 0.05)");
            grad.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
            ctx.fillStyle = grad;
            ctx.fillRect(-r, -r, r * 2, r * 2);
            ctx.restore();
        }
    }

    // Full-screen blur layer (active when typing / auth card is open)
    MultiEffect {
        source: wallpaperLayer
        anchors.fill: wallpaperLayer
        autoPaddingEnabled: false
        blurEnabled: bgRoot.clampedBlur > 0.01
        blurMax: 64 * bgRoot.sc
        blur: bgRoot.clampedBlur
        opacity: bgRoot.clampedBlur * wallpaperLayer.opacity
        visible: opacity > 0.01
    }

    // Full-screen dark dimmer when blurred for auth
    Rectangle {
        id: dimmer
        anchors.fill: parent
        color: "black"
        opacity: 0.34 * bgRoot.clampedBlur * wallpaperLayer.opacity
    }

    // Subtle semantic failure tint
    Rectangle {
        anchors.fill: parent
        color: bgRoot.red
        opacity: bgRoot.failed ? (0.06 * wallpaperLayer.opacity) : 0.0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
}
