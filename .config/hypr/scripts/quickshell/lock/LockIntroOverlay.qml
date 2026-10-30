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
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color surface0: _theme ? _theme.surface0 : "#1c2024"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"

    Rectangle {
        id: ring3
        width: 360 * introOverlay.sc
        height: width
        radius: height / 2
        anchors.centerIn: parent
        color: "transparent"
        border.color: introOverlay.mauve
        border.width: Math.max(1, 1 * introOverlay.sc)
        scale: 0.5
        opacity: 0.0
    }
    Rectangle {
        id: ring2
        width: 300 * introOverlay.sc
        height: width
        radius: height / 2
        anchors.centerIn: parent
        color: "transparent"
        border.color: introOverlay.text
        border.width: Math.max(1, 1 * introOverlay.sc)
        scale: 0.8
        opacity: 0.0
    }
    Rectangle {
        id: ring1
        width: 240 * introOverlay.sc
        height: width
        radius: height / 2
        anchors.centerIn: parent
        color: "transparent"
        border.color: introOverlay.text
        border.width: Math.max(1, 2 * introOverlay.sc)
        scale: 0.8
        opacity: 0.0
    }

    Item {
        id: introLockOrb
        width: 170 * introOverlay.sc
        height: width
        anchors.centerIn: parent
        scale: 0.0
        opacity: 0.0
        transform: Translate { id: orbTranslate; y: 0 }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Qt.rgba(introOverlay.surface0.r, introOverlay.surface0.g, introOverlay.surface0.b, 0.9)
            border.color: introOverlay.text
            border.width: Math.max(1, 2 * introOverlay.sc)
        }

        Text {
            id: introIconUnlocked
            anchors.centerIn: parent
            text: "󰌿"
            font.family: "SF Pro "
            font.pixelSize: 64 * introOverlay.sc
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
            font.pixelSize: 64 * introOverlay.sc
            color: introOverlay.text
            opacity: 0.0
            scale: 1.6
            transformOrigin: Item.Center
        }
    }

    SequentialAnimation {
        id: introSequence

        ParallelAnimation {
            NumberAnimation { target: introOverlay.screenRoot; property: "desktopFade"; from: 0.0; to: 1.0; duration: 400; easing.type: Easing.InOutCubic }
            NumberAnimation { target: introOverlay.screenRoot; property: "bgBlur"; from: 0.0; to: 1.0; duration: 500; easing.type: Easing.OutCubic }

            NumberAnimation { target: introLockOrb; property: "scale"; from: 0.0; to: 1.0; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: introLockOrb; property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }

            NumberAnimation { target: ring1; property: "scale"; from: 0.8; to: 1.25; duration: 250; easing.type: Easing.OutCubic }
            NumberAnimation { target: ring1; property: "opacity"; from: 0.6; to: 0.0; duration: 250; easing.type: Easing.OutCubic }

            NumberAnimation { target: ring2; property: "scale"; from: 0.8; to: 1.4; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: ring2; property: "opacity"; from: 0.4; to: 0.0; duration: 300; easing.type: Easing.OutCubic }

            NumberAnimation { target: ring3; property: "scale"; from: 0.5; to: 1.5; duration: 350; easing.type: Easing.OutCubic }
            NumberAnimation { target: ring3; property: "opacity"; from: 0.3; to: 0.0; duration: 350; easing.type: Easing.OutCubic }

            SequentialAnimation {
                PauseAnimation { duration: 300 }
                ParallelAnimation {
                    NumberAnimation { target: introIconUnlocked; property: "scale"; from: 1.0; to: 0.5; duration: 100; easing.type: Easing.InCubic }
                    NumberAnimation { target: introIconUnlocked; property: "opacity"; from: 1.0; to: 0.0; duration: 50 }

                    NumberAnimation { target: introIconLocked; property: "scale"; from: 1.6; to: 1.0; duration: 200; easing.type: Easing.OutBack }
                    NumberAnimation { target: introIconLocked; property: "opacity"; from: 0.0; to: 1.0; duration: 100 }

                    SequentialAnimation {
                        NumberAnimation { target: orbTranslate; property: "y"; from: 0; to: 3 * introOverlay.sc; duration: 40; easing.type: Easing.OutQuad }
                        NumberAnimation { target: orbTranslate; property: "y"; from: 3 * introOverlay.sc; to: 0; duration: 120; easing.type: Easing.OutBack }
                    }
                }
            }
        }

        PauseAnimation { duration: 50 }

        ParallelAnimation {
            NumberAnimation { target: introLockOrb; property: "scale"; to: 1.8; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { target: introOverlay; property: "opacity"; to: 0.0; duration: 120; easing.type: Easing.InCubic }
        }

        ScriptAction {
            script: {
                introOverlay.visible = false;
                introOverlay.introFinished();
            }
        }
    }
}
