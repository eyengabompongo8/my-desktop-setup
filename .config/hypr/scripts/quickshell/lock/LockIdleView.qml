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
    readonly property color crust: _theme ? _theme.crust : "#101418"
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
        scale: idleRoot.inputActive ? 0.96 : 1.0
        visible: opacity > 0.01

        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 0

            Text {
                id: clockHours
                font.family: "SF Pro Display"
                font.pixelSize: 140 * idleRoot.sc
                font.weight: Font.Bold
                color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
                Behavior on color { ColorAnimation { duration: 180 } }
            }
            Text {
                text: ":"
                font.family: "SF Pro Display"
                font.pixelSize: 140 * idleRoot.sc
                font.weight: Font.Bold
                opacity: 0.5
                color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
                Behavior on color { ColorAnimation { duration: 180 } }
            }
            Text {
                id: clockMinutes
                font.family: "SF Pro Display"
                font.pixelSize: 140 * idleRoot.sc
                font.weight: Font.Bold
                color: Qt.rgba(idleRoot.text.r, idleRoot.text.g, idleRoot.text.b, 0.8)
                Behavior on color { ColorAnimation { duration: 180 } }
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
        anchors.topMargin: 44 * idleRoot.sc
        anchors.horizontalCenter: parent.horizontalCenter
        width: 440 * idleRoot.sc
        height: 76 * idleRoot.sc
        radius: 12 * idleRoot.sc
        clip: true

        property bool isHovered: mediaMouseArea.containsMouse
        visible: opacity > 0.01
        opacity: (idleRoot.isMediaActive && !idleRoot.inputActive) ? idleRoot.introState : 0.0
        scale: (idleRoot.isMediaActive && !idleRoot.inputActive) ? 1.0 : 0.96

        color: isHovered ? Qt.alpha(idleRoot.base, 0.86) : Qt.alpha(idleRoot.base, 0.80)
        border.color: isHovered ? Qt.alpha(idleRoot.mauve, 0.30) : Qt.alpha(idleRoot.text, 0.10)
        border.width: Math.max(1, 1 * idleRoot.sc)

        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        // Inset top accent hairline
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
                GradientStop { position: 0.5; color: Qt.alpha(idleRoot.mauve, 0.65) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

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
                Layout.preferredWidth: 56 * idleRoot.sc
                Layout.preferredHeight: 56 * idleRoot.sc

                Rectangle {
                    id: lockArtMask
                    anchors.fill: parent
                    radius: 8 * idleRoot.sc
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 8 * idleRoot.sc
                    color: Qt.alpha(idleRoot.crust, 0.55)

                    Rectangle {
                        anchors.fill: parent
                        radius: 8 * idleRoot.sc
                        color: Qt.alpha(idleRoot.mauve, 0.14)
                        visible: !lockArtImg.visible || lockArtImg.status !== Image.Ready
                        Text {
                            anchors.centerIn: parent
                            text: "󰎆"
                            font.family: "SF Pro "
                            font.pixelSize: 24 * idleRoot.sc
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
                    radius: 8 * idleRoot.sc
                    color: "transparent"
                    border.width: Math.max(1, 1 * idleRoot.sc)
                    border.color: idleRoot.musicData.status === "Playing" ? Qt.alpha(idleRoot.mauve, 0.45) : Qt.alpha(idleRoot.text, 0.08)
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
                    font.family: "SF Compact Display"
                    font.pixelSize: 14 * idleRoot.sc
                    font.weight: Font.Bold
                    color: idleRoot.text
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    Layout.fillWidth: true
                    text: idleRoot.musicData.artist || idleRoot.musicData.playerName || "Player"
                    font.family: "SF Compact Text"
                    font.pixelSize: 12 * idleRoot.sc
                    font.weight: Font.Medium
                    color: idleRoot.subtext0
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Progress Bar & Position
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: 8 * idleRoot.sc

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 4 * idleRoot.sc
                        radius: height / 2
                        color: Qt.alpha(idleRoot.crust, 0.60)

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, (parent.width * (parseFloat(idleRoot.musicData.percent) || 0)) / 100))
                            height: parent.height
                            radius: height / 2
                            color: idleRoot.mauve
                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: idleRoot.musicData.positionStr || (idleRoot.musicData.timeStr ? idleRoot.musicData.timeStr.split(" / ")[0] : "00:00")
                        font.family: "JetBrainsMono"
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
                    Layout.preferredWidth: 30 * idleRoot.sc
                    Layout.preferredHeight: 30 * idleRoot.sc
                    radius: 7 * idleRoot.sc
                    color: prevMa.containsMouse ? Qt.alpha(idleRoot.text, 0.08) : "transparent"
                    border.width: Math.max(1, 1 * idleRoot.sc)
                    border.color: prevMa.containsMouse ? Qt.alpha(idleRoot.text, 0.12) : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: "SF Pro "
                        font.pixelSize: 17 * idleRoot.sc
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
                    Layout.preferredWidth: 34 * idleRoot.sc
                    Layout.preferredHeight: 34 * idleRoot.sc
                    radius: 7 * idleRoot.sc
                    color: playMa.containsMouse ? Qt.alpha(idleRoot.mauve, 0.28) : Qt.alpha(idleRoot.mauve, 0.16)
                    border.width: Math.max(1, 1 * idleRoot.sc)
                    border.color: Qt.alpha(idleRoot.mauve, playMa.containsMouse ? 0.45 : 0.25)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: idleRoot.musicData.status === "Playing" ? 0 : Math.max(1, 1.5 * idleRoot.sc)
                        text: idleRoot.musicData.status === "Playing" ? "󰏤" : "󰐊"
                        font.family: "SF Pro "
                        font.pixelSize: 18 * idleRoot.sc
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: idleRoot.mauve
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
                    Layout.preferredWidth: 30 * idleRoot.sc
                    Layout.preferredHeight: 30 * idleRoot.sc
                    radius: 7 * idleRoot.sc
                    color: nextMa.containsMouse ? Qt.alpha(idleRoot.text, 0.08) : "transparent"
                    border.width: Math.max(1, 1 * idleRoot.sc)
                    border.color: nextMa.containsMouse ? Qt.alpha(idleRoot.text, 0.12) : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: "SF Pro "
                        font.pixelSize: 17 * idleRoot.sc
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
