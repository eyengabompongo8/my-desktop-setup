import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import "../"

Item {
    id: idleRoot
    anchors.fill: parent

    property real sc: 1.0
    property bool inputActive: false
    property bool isPlayingIntro: false
    property real introState: 1.0
    property var musicData: ({ "status": "Stopped", "title": "", "artist": "", "artUrl": "", "timeStr": "", "percent": 0, "lengthStr": "", "positionStr": "" })
    property bool isMediaActive: false

    signal requestMusicRefresh()

    MatugenColors { id: _theme }
    readonly property color base: _theme ? _theme.base : "#0b0f12"
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color subtext0: _theme ? _theme.subtext0 : "#c2c7ce"
    readonly property color overlay2: _theme ? _theme.overlay2 : "#e0e2e8"
    readonly property color surface0: _theme ? _theme.surface0 : "#1c2024"
    readonly property color surface1: _theme ? _theme.surface1 : "#272a2e"
    readonly property color surface2: _theme ? _theme.surface2 : "#313539"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"

    // --- CLOCK MODULE (Idle State) ---
    ColumnLayout {
        id: clockModule
        anchors.centerIn: parent
        anchors.verticalCenterOffset: idleRoot.inputActive ? (-120 * idleRoot.sc) : (-40 * idleRoot.sc)
        spacing: -10 * idleRoot.sc

        opacity: idleRoot.inputActive ? 0.0 : 1.0
        scale: idleRoot.inputActive ? 0.9 : 1.0
        visible: opacity > 0.01

        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 600; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 0

            Text {
                id: clockHours
                font.family: "SF Pro Display"
                font.pixelSize: 140 * idleRoot.sc
                font.weight: Font.Bold
                color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
                Behavior on color { ColorAnimation { duration: 300 } }
            }
            Text {
                text: ":"
                font.family: "SF Pro Display"
                font.pixelSize: 140 * idleRoot.sc
                font.weight: Font.Bold
                opacity: 0.5
                color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
                Behavior on color { ColorAnimation { duration: 300 } }
            }
            Text {
                id: clockMinutes
                font.family: "SF Pro Display"
                font.pixelSize: 140 * idleRoot.sc
                font.weight: Font.Bold
                color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
                Behavior on color { ColorAnimation { duration: 300 } }
            }
        }

        Text {
            id: dateText
            Layout.alignment: Qt.AlignHCenter
            font.family: "SF Pro Text"
            font.pixelSize: 22 * idleRoot.sc
            font.weight: Font.Bold
            color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
        }

        Timer {
            interval: 1000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: {
                let d = new Date();
                clockHours.text = Qt.formatDateTime(d, "hh");
                clockMinutes.text = Qt.formatDateTime(d, "mm");
                dateText.text = Qt.formatDateTime(d, "dddd, MMMM dd");
            }
        }
    }

    // --- AUDIO PLAYER CARD (Idle State) ---
    Rectangle {
        id: lockAudioPlayer
        anchors.top: clockModule.bottom
        anchors.topMargin: 56 * idleRoot.sc
        anchors.horizontalCenter: parent.horizontalCenter
        width: 460 * idleRoot.sc
        height: 84 * idleRoot.sc
        radius: 20 * idleRoot.sc
        clip: true

        property bool isHovered: mediaMouseArea.containsMouse
        visible: opacity > 0.01
        opacity: (idleRoot.isMediaActive && !idleRoot.inputActive) ? idleRoot.introState : 0.0
        scale: (idleRoot.isMediaActive && !idleRoot.inputActive) ? (isHovered ? 1.02 : 1.0) : 0.92

        color: isHovered ? Qt.rgba(idleRoot.surface1.r, idleRoot.surface1.g, idleRoot.surface1.b, 0.65) : Qt.rgba(idleRoot.surface0.r, idleRoot.surface0.g, idleRoot.surface0.b, 0.5)
        border.color: isHovered ? Qt.rgba(idleRoot.mauve.r, idleRoot.mauve.g, idleRoot.mauve.b, 0.35) : Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.08)
        border.width: Math.max(1, 1 * idleRoot.sc)

        Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on border.color { ColorAnimation { duration: 200 } }

        MouseArea {
            id: mediaMouseArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: !idleRoot.isPlayingIntro
            preventStealing: true
            onClicked: {}
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10 * idleRoot.sc
            spacing: 12 * idleRoot.sc

            // Cover Art / Music Icon
            Item {
                Layout.preferredWidth: 64 * idleRoot.sc
                Layout.preferredHeight: 64 * idleRoot.sc

                Rectangle {
                    id: lockArtMask
                    anchors.fill: parent
                    radius: 12 * idleRoot.sc
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 12 * idleRoot.sc
                    color: idleRoot.surface1

                    Rectangle {
                        anchors.fill: parent
                        radius: 12 * idleRoot.sc
                        color: Qt.rgba(idleRoot.mauve.r, idleRoot.mauve.g, idleRoot.mauve.b, 0.15)
                        visible: !lockArtImg.visible || lockArtImg.status !== Image.Ready
                        Text {
                            anchors.centerIn: parent
                            text: "󰎆"
                            font.family: "SF Pro "
                            font.pixelSize: 26 * idleRoot.sc
                            color: idleRoot.mauve
                        }
                    }
                }

                Image {
                    id: lockArtImg
                    anchors.fill: parent
                    source: idleRoot.musicData.artUrl ? (idleRoot.musicData.artUrl.startsWith("file://") || idleRoot.musicData.artUrl.startsWith("http") ? idleRoot.musicData.artUrl : "file://" + idleRoot.musicData.artUrl) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }

                MultiEffect {
                    source: lockArtImg
                    anchors.fill: parent
                    maskEnabled: true
                    maskSource: lockArtMask
                    visible: lockArtImg.status === Image.Ready
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 12 * idleRoot.sc
                    color: "transparent"
                    border.width: idleRoot.musicData.status === "Playing" ? Math.max(1, 1 * idleRoot.sc) : 0
                    border.color: idleRoot.mauve
                }
            }

            // Track Info & Progress
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4 * idleRoot.sc

                Text {
                    Layout.fillWidth: true
                    text: idleRoot.musicData.title || "No Media"
                    font.family: "SF Pro Display"
                    font.pixelSize: 14 * idleRoot.sc
                    font.weight: Font.Bold
                    color: idleRoot.text
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    Layout.fillWidth: true
                    text: idleRoot.musicData.artist || idleRoot.musicData.playerName || "Player"
                    font.family: "SF Pro Text"
                    font.pixelSize: 12 * idleRoot.sc
                    font.weight: Font.Medium
                    color: idleRoot.subtext0
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Progress Bar & Position
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8 * idleRoot.sc

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 4 * idleRoot.sc
                        radius: height / 2
                        color: Qt.rgba(idleRoot.surface2.r, idleRoot.surface2.g, idleRoot.surface2.b, 0.6)

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, (parent.width * (parseFloat(idleRoot.musicData.percent) || 0)) / 100))
                            height: parent.height
                            radius: height / 2
                            color: idleRoot.mauve
                            Behavior on width { NumberAnimation { duration: 200 } }
                        }
                    }

                    Text {
                        text: idleRoot.musicData.positionStr || (idleRoot.musicData.timeStr ? idleRoot.musicData.timeStr.split(" / ")[0] : "00:00")
                        font.family: "SF Pro Text"
                        font.pixelSize: 10 * idleRoot.sc
                        font.weight: Font.Medium
                        color: idleRoot.overlay2
                    }
                }
            }

            // Control Buttons
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4 * idleRoot.sc

                // Previous
                Rectangle {
                    Layout.preferredWidth: 32 * idleRoot.sc
                    Layout.preferredHeight: 32 * idleRoot.sc
                    radius: height / 2
                    color: prevMa.containsMouse ? Qt.rgba(idleRoot.surface1.r, idleRoot.surface1.g, idleRoot.surface1.b, 0.8) : "transparent"
                    scale: prevMa.pressed ? 0.9 : (prevMa.containsMouse ? 1.1 : 1.0)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: "SF Pro "
                        font.pixelSize: 18 * idleRoot.sc
                        color: prevMa.containsMouse ? idleRoot.text : idleRoot.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: prevMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !idleRoot.isPlayingIntro
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "previous"]);
                            idleRoot.requestMusicRefresh();
                        }
                    }
                }

                // Play / Pause
                Rectangle {
                    Layout.preferredWidth: 38 * idleRoot.sc
                    Layout.preferredHeight: 38 * idleRoot.sc
                    radius: height / 2
                    color: idleRoot.mauve
                    scale: playMa.pressed ? 0.9 : (playMa.containsMouse ? 1.1 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Text {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: idleRoot.musicData.status === "Playing" ? 0 : Math.max(1, 1.5 * idleRoot.sc)
                        text: idleRoot.musicData.status === "Playing" ? "󰏤" : "󰐊"
                        font.family: "SF Pro "
                        font.pixelSize: 20 * idleRoot.sc
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: idleRoot.base
                    }
                    MouseArea {
                        id: playMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !idleRoot.isPlayingIntro
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "play-pause"]);
                            idleRoot.requestMusicRefresh();
                        }
                    }
                }

                // Next
                Rectangle {
                    Layout.preferredWidth: 32 * idleRoot.sc
                    Layout.preferredHeight: 32 * idleRoot.sc
                    radius: height / 2
                    color: nextMa.containsMouse ? Qt.rgba(idleRoot.surface1.r, idleRoot.surface1.g, idleRoot.surface1.b, 0.8) : "transparent"
                    scale: nextMa.pressed ? 0.9 : (nextMa.containsMouse ? 1.1 : 1.0)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: "SF Pro "
                        font.pixelSize: 18 * idleRoot.sc
                        color: nextMa.containsMouse ? idleRoot.text : idleRoot.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: nextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !idleRoot.isPlayingIntro
                        onClicked: {
                            Quickshell.execDetached(["playerctl", "next"]);
                            idleRoot.requestMusicRefresh();
                        }
                    }
                }
            }
        }
    }
}
