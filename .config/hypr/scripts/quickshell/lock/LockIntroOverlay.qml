import QtQuick
import "../"

Item {
    id: introOverlay
    anchors.fill: parent
    z: 999
    visible: (screenRoot && screenRoot.isPlayingIntro) || opacity > 0

    property real sc: 1.0
    property var screenRoot
    property var authView

    signal introFinished()

    function start() {
        if (screenRoot) {
            screenRoot.desktopFade = 0.0;
            screenRoot.bgBlur = 0.0;
        }
        introSequence.restart();
    }

    MatugenColors { id: _theme }
    readonly property color base: _theme ? _theme.base : "#0b0f12"
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"

    Rectangle {
        id: introLockBadge
        width: 84 * introOverlay.sc
        height: 84 * introOverlay.sc
        radius: 13 * introOverlay.sc
        anchors.centerIn: parent
        scale: 0.92
        opacity: 0.0
        color: Qt.alpha(introOverlay.base, 0.84)
        border.color: Qt.alpha(introOverlay.text, 0.12)
        border.width: Math.max(1, 1 * introOverlay.sc)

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
                GradientStop { position: 0.5; color: Qt.alpha(introOverlay.mauve, 0.65) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Text {
            id: introIconUnlocked
            anchors.centerIn: parent
            text: "󰌿"
            font.family: "SF Pro "
            font.pixelSize: 34 * introOverlay.sc
            color: introOverlay.text
            opacity: 1.0
            scale: 1.0
            transformOrigin: Item.Center
        }

        Text {
            id: introIconLocked
            anchors.centerIn: parent
            text: "󰌾"
            font.family: "SF Pro "
            font.pixelSize: 34 * introOverlay.sc
            color: introOverlay.mauve
            opacity: 0.0
            scale: 1.15
            transformOrigin: Item.Center
        }
    }

    SequentialAnimation {
        id: introSequence

        ParallelAnimation {
            NumberAnimation { target: introOverlay.screenRoot; property: "desktopFade"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
            NumberAnimation { target: introOverlay.screenRoot; property: "bgBlur"; from: 0.0; to: 1.0; duration: 240; easing.type: Easing.OutCubic }

            NumberAnimation { target: introLockBadge; property: "scale"; from: 0.92; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: introLockBadge; property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }

            SequentialAnimation {
                PauseAnimation { duration: 140 }
                ParallelAnimation {
                    NumberAnimation { target: introIconUnlocked; property: "scale"; from: 1.0; to: 0.8; duration: 100; easing.type: Easing.OutCubic }
                    NumberAnimation { target: introIconUnlocked; property: "opacity"; from: 1.0; to: 0.0; duration: 80 }

                    NumberAnimation { target: introIconLocked; property: "scale"; from: 1.15; to: 1.0; duration: 140; easing.type: Easing.OutCubic }
                    NumberAnimation { target: introIconLocked; property: "opacity"; from: 0.0; to: 1.0; duration: 100 }
                }
            }
        }

        PauseAnimation { duration: 40 }

        ParallelAnimation {
            NumberAnimation { target: introLockBadge; property: "scale"; to: 0.96; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: introOverlay; property: "opacity"; to: 0.0; duration: 140; easing.type: Easing.OutCubic }
        }

        ScriptAction {
            script: {
                introOverlay.visible = false;
                introOverlay.introFinished();
            }
        }
    }
}
