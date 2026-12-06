import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtCore
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: root

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    readonly property int playerCount: playersModel.count
    readonly property bool isMultiPlayer: playerCount > 1

    readonly property real mediaSectionHeight: {
        if (!isMultiPlayer) return root.s(158);
        let visibleCards = Math.min(3, playerCount);
        return root.s(24) + visibleCards * root.s(88) + Math.max(0, visibleCards - 1) * root.s(8);
    }

    Settings {
        id: musicSettings
        category: "MusicPopup"
        property bool eqExpanded: false
    }

    readonly property real eqSectionHeight: musicSettings.eqExpanded ? root.s(286) : root.s(44)
    readonly property real targetMasterHeight: root.s(28) + mediaSectionHeight + root.s(10) + eqSectionHeight
    readonly property real targetMasterWidth: root.s(580)

    onTargetMasterHeightChanged: {
        if (typeof masterWindow !== "undefined") {
            masterWindow.animH = root.targetMasterHeight;
            masterWindow.targetH = root.targetMasterHeight;
        }
    }

    onTargetMasterWidthChanged: {
        if (typeof masterWindow !== "undefined") {
            masterWindow.animW = root.targetMasterWidth;
            masterWindow.targetW = root.targetMasterWidth;
            let newX = Math.floor((Screen.width / 2) - (root.targetMasterWidth / 2));
            masterWindow.targetX = newX;
            masterWindow.animX = newX;
        }
    }

    // Helper to resolve player/source icons
    function getPlayerIcon(source, playerName) {
        var str = (source || playerName || "").toLowerCase();
        if (str.indexOf("spotify") !== -1) return "󰓇";
        if (str.indexOf("firefox") !== -1 || str.indexOf("librewolf") !== -1 || str.indexOf("waterfox") !== -1) return "󰈹";
        if (str.indexOf("chrome") !== -1 || str.indexOf("chromium") !== -1 || str.indexOf("brave") !== -1 || str.indexOf("edge") !== -1) return "󰊯";
        if (str.indexOf("mpv") !== -1 || str.indexOf("celluloid") !== -1 || str.indexOf("vlc") !== -1) return "󰕼";
        if (str.indexOf("amberol") !== -1 || str.indexOf("rhythmbox") !== -1 || str.indexOf("audacious") !== -1 || str.indexOf("music") !== -1) return "󰎆";
        if (str.indexOf("discord") !== -1 || str.indexOf("vesktop") !== -1) return "󰙯";
        return "󰎈";
    }

    // -------------------------------------------------------------------------
    // COLORS (Dynamic Matugen Palette)
    // -------------------------------------------------------------------------
    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2
    readonly property color overlay0: _theme.overlay0
    readonly property color overlay1: _theme.overlay1
    readonly property color overlay2: _theme.overlay2
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color subtext1: _theme.subtext1
    readonly property color blue: _theme.blue
    readonly property color sapphire: _theme.sapphire
    readonly property color mauve: _theme.mauve
    readonly property color pink: _theme.pink
    readonly property color red: _theme.red
    readonly property color yellow: _theme.yellow
    readonly property color green: _theme.green

    readonly property color cardBg: Qt.alpha(root.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(root.surface1, 0.65)
    readonly property color hairline: Qt.alpha(root.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(root.text, 0.16)

    // Main.qml layout properties
    property var notifModel: null
    property var liveNotifs: null
    property real layoutWidth: 0
    property real layoutHeight: 0

    // -------------------------------------------------------------------------
    // DATA STATE & STABLE LIST MODEL
    // -------------------------------------------------------------------------
    ListModel { id: playersModel }
    property var seekingPlayers: ({})

    property var eqData: ({
        "b1": 0, "b2": 0, "b3": 0, "b4": 0, "b5": 0,
        "b6": 0, "b7": 0, "b8": 0, "b9": 0, "b10": 0,
        "preset": "Flat", "pending": false
    })

    property real lastEqUpdate: 0

    function syncPlayersModel(arr) {
        if (!arr || arr.length === 0) {
            arr = [{
                "title": "Not Playing", "artist": "", "status": "Stopped", "percent": 0,
                "length": 0, "lengthStr": "00:00", "positionStr": "00:00", "timeStr": "--:-- / --:--",
                "source": "Offline", "playerName": "__offline__", "deviceIcon": "󰓃", "deviceName": "Speaker",
                "artUrl": ""
            }];
        }

        // Trim excess rows if player count shrank
        while (playersModel.count > arr.length) {
            playersModel.remove(playersModel.count - 1);
        }

        // Insert or update each player slot by unique index key so duplicate playerNames (e.g. multiple browser instances) never collide
        for (let i = 0; i < arr.length; i++) {
            let d = arr[i];
            let pKey = (d.playerName || d.source || "player") + "#" + i;
            let obj = {
                playerKey: pKey,
                playerName: d.playerName || "",
                title: d.title || "Not Playing",
                artist: d.artist || "",
                status: d.status || "Stopped",
                percent: Number(d.percent) || 0,
                lengthSec: Number(d.length) || 0,
                lengthStr: d.lengthStr || "00:00",
                positionStr: d.positionStr || "00:00",
                timeStr: d.timeStr || "--:-- / --:--",
                source: d.source || "Offline",
                deviceIcon: d.deviceIcon || "󰓃",
                deviceName: d.deviceName || "Speaker",
                artUrl: d.artUrl || ""
            };

            if (i >= playersModel.count) {
                playersModel.append(obj);
            } else {
                for (let key in obj) {
                    if (key === "percent" && root.seekingPlayers[pKey]) continue;
                    if (playersModel.get(i)[key] !== obj[key]) {
                        playersModel.setProperty(i, key, obj[key]);
                    }
                }
            }
        }
    }

    // Crisp Entrance
    property real introProgress: 0
    NumberAnimation {
        running: true
        target: root
        property: "introProgress"
        from: 0
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
    }

    // --- UTILITIES & OPTIMISTIC UPDATES ---
    function execCmd(cmdStr) {
        Quickshell.execDetached(["bash", "-c", cmdStr]);
    }

    function setBandOptimistically(bandIdx, rawVal) {
        let clamped = Math.max(-12, Math.min(12, Math.round(rawVal)));
        let temp = Object.assign({}, root.eqData);
        if (temp["b" + bandIdx] === clamped) return;
        temp["b" + bandIdx] = clamped;
        temp.preset = "Custom";
        temp.pending = true;
        root.eqData = temp;
        root.lastEqUpdate = Date.now();
    }

    function commitBandValue(bandIdx, rawVal) {
        let clamped = Math.max(-12, Math.min(12, Math.round(rawVal)));
        let temp = Object.assign({}, root.eqData);
        temp["b" + bandIdx] = clamped;
        temp.preset = "Custom";
        temp.pending = true;
        root.eqData = temp;
        root.lastEqUpdate = Date.now();
        root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh set_band " + bandIdx + " " + clamped);
    }

    function applyPresetOptimistically(presetName) {
        var presets = {
            "Flat": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            "Bass": [5, 7, 5, 2, 1, 0, 0, 0, 1, 2],
            "Treble": [-2, -1, 0, 1, 2, 3, 4, 5, 6, 6],
            "Vocal": [-2, -1, 1, 3, 5, 5, 4, 2, 1, 0],
            "Pop": [2, 4, 2, 0, 1, 2, 4, 2, 1, 2],
            "Rock": [5, 4, 2, -1, -2, -1, 2, 4, 5, 6],
            "Jazz": [3, 3, 1, 1, 1, 1, 2, 1, 2, 3],
            "Classic": [0, 1, 2, 2, 2, 2, 1, 2, 3, 4]
        };
        if (presets[presetName]) {
            var temp = Object.assign({}, root.eqData);
            for (var i = 0; i < 10; i++) {
                temp["b" + (i + 1)] = presets[presetName][i];
            }
            temp.preset = presetName;
            temp.pending = false;
            root.eqData = temp;
            root.lastEqUpdate = Date.now();
            execCmd("$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh preset " + presetName);
        }
    }

    // -------------------------------------------------------------------------
    // DATA POLLING
    // -------------------------------------------------------------------------
    Timer {
        interval: 500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!musicProc.running) musicProc.running = true;
            if (!eqProc.running) eqProc.running = true;
        }
    }

    Process {
        id: musicProc
        running: true
        command: ["bash", "-c", "$HOME/.config/hypr/scripts/quickshell/music/music_info.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text) {
                    var outStr = this.text.trim();
                    if (outStr.length > 0) {
                        try {
                            var newData = JSON.parse(outStr);
                            var newPlayers = (newData.players && newData.players.length > 0) ? newData.players : [newData];
                            root.syncPlayersModel(newPlayers);
                        } catch (e) {}
                    }
                }
            }
        }
    }

    Process {
        id: eqProc
        running: true
        command: ["bash", "-c", "$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh get"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text) {
                    if (Date.now() - root.lastEqUpdate < 2000) return;
                    var outStr = this.text.trim();
                    if (outStr.length > 0) {
                        try { root.eqData = JSON.parse(outStr); } catch (e) {}
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // REUSABLE PRESET BUTTON
    // -------------------------------------------------------------------------
    component PresetButton: Rectangle {
        id: presetBtn
        property string name: ""
        readonly property bool isActivePreset: root.eqData && root.eqData.preset === name

        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: root.s(28)
        Layout.maximumHeight: root.s(28)
        radius: root.s(7)
        color: isActivePreset
            ? root.mauve
            : (presetMa.containsMouse ? root.cardBgHover : Qt.alpha(root.crust, 0.35))
        border.width: 1
        border.color: isActivePreset
            ? Qt.lighter(root.mauve, 1.15)
            : (presetMa.containsMouse ? root.hairlineStrong : root.hairline)
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }

        Text {
            anchors.centerIn: parent
            text: presetBtn.name
            color: presetBtn.isActivePreset ? root.crust : (presetMa.containsMouse ? root.text : root.subtext0)
            font.family: "SF Pro Text"
            font.pixelSize: root.s(11)
            font.weight: presetBtn.isActivePreset ? Font.Bold : Font.DemiBold
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        MouseArea {
            id: presetMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.applyPresetOptimistically(presetBtn.name)
        }
    }

    // -------------------------------------------------------------------------
    // MAIN UI LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: root.introProgress
        transform: Translate { y: root.s(8) * (1.0 - root.introProgress) }

        Rectangle {
            anchors.fill: parent
            radius: root.s(18)
            color: root.base
            border.color: root.hairline
            border.width: 1
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(14)
                spacing: root.s(10)

                // =============================================================
                // 1. MEDIA PLAYER SECTION (SINGLE HERO OR MULTI-PLAYER LIST)
                // =============================================================
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: root.s(6)

                    // Multi-Player Header Bar
                    RowLayout {
                        visible: root.isMultiPlayer
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: root.s(18)
                        Layout.leftMargin: root.s(2)
                        Layout.rightMargin: root.s(2)
                        spacing: root.s(6)

                        Text {
                            text: "ACTIVE PLAYERS"
                            color: root.subtext0
                            font.family: "SF Pro Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: root.s(9)
                            font.letterSpacing: root.s(1.0)
                        }

                        Rectangle {
                            Layout.preferredHeight: root.s(16)
                            Layout.preferredWidth: countTxt.implicitWidth + root.s(10)
                            radius: root.s(4)
                            color: Qt.alpha(root.mauve, 0.18)

                            Text {
                                id: countTxt
                                anchors.centerIn: parent
                                text: root.playerCount.toString()
                                color: root.mauve
                                font.family: "SF Mono"
                                font.weight: Font.Bold
                                font.pixelSize: root.s(9)
                            }
                        }

                        Item { Layout.fillWidth: true }

                        RowLayout {
                            spacing: root.s(4)
                            visible: mediaListView.contentHeight > mediaListView.height

                            Rectangle {
                                Layout.preferredWidth: root.s(22)
                                Layout.preferredHeight: root.s(18)
                                radius: root.s(5)
                                color: upScrollMa.containsMouse ? root.cardBgHover : "transparent"
                                Text { anchors.centerIn: parent; text: "󰅃"; color: upScrollMa.containsMouse ? root.text : root.subtext0; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(13) }
                                MouseArea {
                                    id: upScrollMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        let maxContentY = Math.max(0, mediaListView.contentHeight - mediaListView.height);
                                        if (maxContentY > 0) {
                                            let currentY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                                            mediaScrollAnim.stop();
                                            mediaScrollAnim.to = Math.max(0, currentY - root.s(96));
                                            mediaScrollAnim.start();
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: root.s(22)
                                Layout.preferredHeight: root.s(18)
                                radius: root.s(5)
                                color: downScrollMa.containsMouse ? root.cardBgHover : "transparent"
                                Text { anchors.centerIn: parent; text: "󰅀"; color: downScrollMa.containsMouse ? root.text : root.subtext0; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(13) }
                                MouseArea {
                                    id: downScrollMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        let maxContentY = Math.max(0, mediaListView.contentHeight - mediaListView.height);
                                        if (maxContentY > 0) {
                                            let currentY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                                            mediaScrollAnim.stop();
                                            mediaScrollAnim.to = Math.min(maxContentY, currentY + root.s(96));
                                            mediaScrollAnim.start();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Player ListView Container
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: root.isMultiPlayer ? (root.mediaSectionHeight - root.s(24)) : root.s(158)
                        Layout.maximumHeight: Layout.preferredHeight
                        clip: true

                        ListView {
                            id: mediaListView
                            anchors.fill: parent
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            spacing: root.s(8)
                            model: playersModel

                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: (event) => {
                                    let delta = Math.abs(event.angleDelta.y) > 0 ? event.angleDelta.y : event.angleDelta.x;
                                    if (delta === 0) return;
                                    let maxContentY = Math.max(0, mediaListView.contentHeight - mediaListView.height);
                                    if (maxContentY <= 0) return;
                                    let scrollStep = (Math.abs(delta) >= 120) ? (delta < 0 ? 1 : -1) * root.s(96) : -delta * 1.5;
                                    let currentY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                                    mediaScrollAnim.stop();
                                    mediaScrollAnim.to = Math.max(0, Math.min(maxContentY, currentY + scrollStep));
                                    mediaScrollAnim.start();
                                    event.accepted = true;
                                }
                            }

                            NumberAnimation {
                                id: mediaScrollAnim
                                target: mediaListView
                                property: "contentY"
                                duration: 150
                                easing.type: Easing.OutCubic
                            }

                            ScrollBar.vertical: ScrollBar {
                                id: mediaScrollBar
                                anchors.right: parent.right
                                anchors.rightMargin: root.s(1)
                                width: root.s(4)
                                policy: mediaListView.contentHeight > mediaListView.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                                contentItem: Rectangle {
                                    implicitWidth: root.s(4)
                                    radius: root.s(2)
                                    color: root.mauve
                                    opacity: mediaScrollBar.hovered || mediaScrollBar.pressed ? 0.85 : 0.35
                                }
                            }

                            delegate: Item {
                                id: cardRoot
                                width: root.isMultiPlayer && mediaListView.contentHeight > mediaListView.height
                                    ? (mediaListView.width - root.s(10))
                                    : mediaListView.width
                                readonly property bool isCompact: root.isMultiPlayer
                                height: isCompact ? root.s(88) : root.s(158)
                                readonly property bool isPlaying: model.status === "Playing"
                                readonly property bool hasRealArt: model.artUrl && !String(model.artUrl).endsWith("placeholder_blank.png")

                                // ---------------------------------------------
                                // MODE 1: SINGLE PLAYER HERO CARD
                                // ---------------------------------------------
                                Rectangle {
                                    anchors.fill: parent
                                    visible: !cardRoot.isCompact
                                    radius: root.s(13)
                                    color: root.cardBg
                                    border.width: 1
                                    border.color: cardRoot.isPlaying ? Qt.alpha(root.mauve, 0.45) : root.hairline
                                    Behavior on border.color { ColorAnimation { duration: 220 } }

                                    // Inset Top Accent Hairline
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.topMargin: 1
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: parent.radius
                                        anchors.rightMargin: parent.radius
                                        height: root.s(2)
                                        radius: height / 2
                                        opacity: cardRoot.isPlaying ? 0.85 : 0.35
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 0.15; color: root.mauve }
                                            GradientStop { position: 0.85; color: Qt.alpha(root.blue, 0.5) }
                                            GradientStop { position: 1.0; color: "transparent" }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: root.s(14)
                                        spacing: root.s(16)

                                        // Cover Art Container
                                        Rectangle {
                                            Layout.preferredWidth: root.s(130)
                                            Layout.preferredHeight: root.s(130)
                                            radius: root.s(10)
                                            color: cardRoot.hasRealArt ? Qt.alpha(root.crust, 0.5) : Qt.alpha(root.mauve, 0.12)
                                            border.width: 1
                                            border.color: cardRoot.isPlaying ? Qt.alpha(root.mauve, 0.5) : root.hairlineStrong

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.getPlayerIcon(model.source, model.playerName)
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: root.s(42)
                                                color: cardRoot.isPlaying ? root.mauve : root.overlay0
                                                opacity: (singleArtImg.status === Image.Ready && cardRoot.hasRealArt) ? 0.0 : 0.85
                                            }

                                            Item {
                                                anchors.fill: parent
                                                anchors.margins: 1

                                                Image {
                                                    id: singleArtImg
                                                    anchors.fill: parent
                                                    source: cardRoot.hasRealArt ? ("file://" + model.artUrl) : ""
                                                    fillMode: Image.PreserveAspectCrop
                                                    visible: false
                                                }

                                                Rectangle {
                                                    id: singleMaskRect
                                                    anchors.fill: parent
                                                    radius: root.s(9)
                                                    visible: false
                                                    layer.enabled: true
                                                }

                                                MultiEffect {
                                                    anchors.fill: parent
                                                    source: singleArtImg
                                                    maskEnabled: true
                                                    maskSource: singleMaskRect
                                                    opacity: (singleArtImg.status === Image.Ready && cardRoot.hasRealArt) ? 1.0 : 0.0
                                                    Behavior on opacity { NumberAnimation { duration: 300 } }
                                                }
                                            }
                                        }

                                        // Info + Scrubber + Transport
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: root.s(8)

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(2)

                                                Item {
                                                    id: singleTitleClip
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: root.s(22)
                                                    clip: true
                                                    property int marqueeGap: root.s(48)

                                                    Item {
                                                        id: singleMarquee
                                                        height: parent.height

                                                        Row {
                                                            spacing: singleTitleClip.marqueeGap
                                                            Text {
                                                                id: singleTitleMain
                                                                text: model.title
                                                                color: root.text
                                                                font.family: "SF Pro Display"
                                                                font.pixelSize: root.s(16)
                                                                font.weight: Font.Bold
                                                                onTextChanged: {
                                                                    singleMarquee.x = 0;
                                                                    if (implicitWidth > singleTitleClip.width) singleTitleAnim.restart();
                                                                    else singleTitleAnim.stop();
                                                                }
                                                            }
                                                            Text {
                                                                text: singleTitleMain.text
                                                                color: root.text
                                                                font.family: "SF Pro Display"
                                                                font.pixelSize: root.s(16)
                                                                font.weight: Font.Bold
                                                                visible: singleTitleMain.implicitWidth > singleTitleClip.width
                                                            }
                                                        }

                                                        SequentialAnimation on x {
                                                            id: singleTitleAnim
                                                            loops: Animation.Infinite
                                                            running: singleTitleMain.implicitWidth > singleTitleClip.width
                                                            PauseAnimation { duration: 2500 }
                                                            NumberAnimation {
                                                                from: 0
                                                                to: -(singleTitleMain.implicitWidth + singleTitleClip.marqueeGap)
                                                                duration: (singleTitleMain.implicitWidth + singleTitleClip.marqueeGap) * 24
                                                            }
                                                            PropertyAction { target: singleMarquee; property: "x"; value: 0 }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: model.artist !== "" ? model.artist : "No artist"
                                                    color: root.subtext0
                                                    font.family: "SF Pro Text"
                                                    font.pixelSize: root.s(12)
                                                    font.weight: Font.Medium
                                                }
                                            }

                                            // Badges: Output Device + Source
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(6)

                                                Rectangle {
                                                    Layout.preferredHeight: root.s(20)
                                                    Layout.preferredWidth: devBadgeRow.implicitWidth + root.s(12)
                                                    radius: root.s(5)
                                                    color: Qt.alpha(root.crust, 0.45)
                                                    border.width: 1
                                                    border.color: root.hairline

                                                    RowLayout {
                                                        id: devBadgeRow
                                                        anchors.centerIn: parent
                                                        spacing: root.s(5)
                                                        Text { text: model.deviceIcon; color: root.mauve; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(11) }
                                                        Text { text: model.deviceName; color: root.subtext0; font.family: "SF Pro Text"; font.pixelSize: root.s(10); font.weight: Font.DemiBold }
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredHeight: root.s(20)
                                                    Layout.preferredWidth: srcBadgeRow.implicitWidth + root.s(12)
                                                    radius: root.s(5)
                                                    color: Qt.alpha(root.crust, 0.45)
                                                    border.width: 1
                                                    border.color: root.hairline

                                                    RowLayout {
                                                        id: srcBadgeRow
                                                        anchors.centerIn: parent
                                                        spacing: root.s(5)
                                                        Text { text: root.getPlayerIcon(model.source, model.playerName); color: root.blue; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(11) }
                                                        Text { text: model.source; color: root.subtext0; font.family: "SF Pro Text"; font.pixelSize: root.s(10); font.weight: Font.DemiBold }
                                                    }
                                                }
                                            }

                                            Item { Layout.fillHeight: true }

                                            // Precision Recessed Seek Slider + Timestamps & Transport
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(4)

                                                Slider {
                                                    id: singleProgBar
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: root.s(18)
                                                    from: 0; to: 100
                                                    value: pressed ? value : model.percent

                                                    Behavior on value {
                                                        enabled: !singleProgBar.pressed
                                                        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                                                    }

                                                    onPressedChanged: {
                                                        let sp = Object.assign({}, root.seekingPlayers);
                                                        if (pressed) {
                                                            sp[model.playerKey] = true;
                                                            root.seekingPlayers = sp;
                                                        } else {
                                                            delete sp[model.playerKey];
                                                            root.seekingPlayers = sp;
                                                            root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh seek " + value.toFixed(2) + " " + model.lengthSec + " \"" + model.playerName + "\"");
                                                        }
                                                    }

                                                    background: Rectangle {
                                                        x: singleProgBar.leftPadding
                                                        y: singleProgBar.topPadding + (singleProgBar.availableHeight - height) / 2
                                                        width: singleProgBar.availableWidth
                                                        height: singleProgBar.hovered || singleProgBar.pressed ? root.s(8) : root.s(6)
                                                        radius: height / 2
                                                        color: Qt.alpha(root.crust, 0.55)
                                                        border.width: 1
                                                        border.color: Qt.alpha(root.text, 0.10)
                                                        Behavior on height { NumberAnimation { duration: 140 } }

                                                        Rectangle {
                                                            anchors.left: parent.left
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            height: parent.height
                                                            width: singleProgBar.visualPosition > 0.005 ? Math.max(height, parent.width * singleProgBar.visualPosition) : 0
                                                            radius: parent.radius
                                                            gradient: Gradient {
                                                                orientation: Gradient.Horizontal
                                                                GradientStop { position: 0.0; color: root.blue }
                                                                GradientStop { position: 1.0; color: root.mauve }
                                                            }
                                                        }
                                                    }

                                                    handle: Rectangle {
                                                        x: singleProgBar.leftPadding + singleProgBar.visualPosition * (singleProgBar.availableWidth - width)
                                                        y: singleProgBar.topPadding + (singleProgBar.availableHeight - height) / 2
                                                        implicitWidth: singleProgBar.hovered || singleProgBar.pressed ? root.s(14) : root.s(11)
                                                        implicitHeight: implicitWidth
                                                        width: implicitWidth
                                                        height: implicitHeight
                                                        radius: width / 2
                                                        color: root.text
                                                        border.width: root.s(2)
                                                        border.color: root.crust
                                                        Behavior on implicitWidth { NumberAnimation { duration: 140 } }
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: root.s(8)

                                                    Text { text: model.positionStr; color: root.subtext0; font.family: "SF Mono"; font.weight: Font.DemiBold; font.pixelSize: root.s(10) }
                                                    Item { Layout.fillWidth: true }

                                                    Rectangle {
                                                        Layout.preferredWidth: root.s(28)
                                                        Layout.preferredHeight: root.s(28)
                                                        radius: root.s(8)
                                                        color: prevBtnMa.containsMouse ? root.cardBgHover : "transparent"
                                                        Text { anchors.centerIn: parent; text: ""; color: prevBtnMa.containsMouse ? root.text : root.subtext0; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(14) }
                                                        MouseArea {
                                                            id: prevBtnMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh prev \"\" \"\" \"" + model.playerName + "\"")
                                                        }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredWidth: root.s(34)
                                                        Layout.preferredHeight: root.s(30)
                                                        radius: root.s(9)
                                                        color: playBtnMa.containsMouse ? Qt.lighter(root.mauve, 1.12) : root.mauve
                                                        scale: playBtnMa.pressed ? 0.94 : 1.0
                                                        Behavior on scale { NumberAnimation { duration: 120 } }
                                                        Behavior on color { ColorAnimation { duration: 140 } }
                                                        Text { anchors.centerIn: parent; text: cardRoot.isPlaying ? "" : ""; color: root.crust; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(15) }
                                                        MouseArea {
                                                            id: playBtnMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh play-pause \"\" \"\" \"" + model.playerName + "\"")
                                                        }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredWidth: root.s(28)
                                                        Layout.preferredHeight: root.s(28)
                                                        radius: root.s(8)
                                                        color: nextBtnMa.containsMouse ? root.cardBgHover : "transparent"
                                                        Text { anchors.centerIn: parent; text: ""; color: nextBtnMa.containsMouse ? root.text : root.subtext0; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(14) }
                                                        MouseArea {
                                                            id: nextBtnMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh next \"\" \"\" \"" + model.playerName + "\"")
                                                        }
                                                    }

                                                    Item { Layout.fillWidth: true }
                                                    Text { text: model.lengthStr; color: root.subtext0; font.family: "SF Mono"; font.weight: Font.DemiBold; font.pixelSize: root.s(10) }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // MODE 2: MULTI-PLAYER STACKED CARD
                                // ---------------------------------------------
                                Rectangle {
                                    anchors.fill: parent
                                    visible: cardRoot.isCompact
                                    radius: root.s(11)
                                    color: cardRoot.isPlaying ? Qt.alpha(root.mauve, 0.10) : root.cardBg
                                    border.width: 1
                                    border.color: cardRoot.isPlaying ? Qt.alpha(root.mauve, 0.5) : root.hairline
                                    Behavior on color { ColorAnimation { duration: 180 } }
                                    Behavior on border.color { ColorAnimation { duration: 180 } }

                                    // Left playing indicator bar
                                    Rectangle {
                                        visible: cardRoot.isPlaying
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: root.s(12)
                                        anchors.bottomMargin: root.s(12)
                                        width: root.s(3)
                                        radius: root.s(1.5)
                                        color: root.mauve
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: root.s(12)
                                        anchors.rightMargin: root.s(12)
                                        anchors.topMargin: root.s(10)
                                        anchors.bottomMargin: root.s(10)
                                        spacing: root.s(11)

                                        // Cover Art
                                        Rectangle {
                                            Layout.preferredWidth: root.s(66)
                                            Layout.preferredHeight: root.s(66)
                                            radius: root.s(8)
                                            color: cardRoot.hasRealArt ? Qt.alpha(root.crust, 0.5) : Qt.alpha(root.mauve, 0.14)
                                            border.width: 1
                                            border.color: cardRoot.isPlaying ? Qt.alpha(root.mauve, 0.5) : root.hairline
                                            clip: true

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.getPlayerIcon(model.source, model.playerName)
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: root.s(26)
                                                color: cardRoot.isPlaying ? root.mauve : root.subtext0
                                                opacity: (compactArtImg.status === Image.Ready && cardRoot.hasRealArt) ? 0.0 : 0.9
                                            }

                                            Image {
                                                id: compactArtImg
                                                anchors.fill: parent
                                                source: cardRoot.hasRealArt ? ("file://" + model.artUrl) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                opacity: (status === Image.Ready && cardRoot.hasRealArt) ? 1.0 : 0.0
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: root.s(4)

                                            // Line 1: Title + Playing Badge + Source Badge
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(6)

                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: model.title
                                                    color: root.text
                                                    font.family: "SF Pro Display"
                                                    font.pixelSize: root.s(13)
                                                    font.weight: Font.Bold
                                                }

                                                Rectangle {
                                                    Layout.preferredHeight: root.s(18)
                                                    Layout.preferredWidth: cStatusTxt.implicitWidth + root.s(10)
                                                    radius: root.s(4)
                                                    color: cardRoot.isPlaying ? Qt.alpha(root.green, 0.18) : Qt.alpha(root.text, 0.06)

                                                    Text {
                                                        id: cStatusTxt
                                                        anchors.centerIn: parent
                                                        text: cardRoot.isPlaying ? "PLAYING" : "PAUSED"
                                                        color: cardRoot.isPlaying ? root.green : root.overlay1
                                                        font.family: "SF Pro Text"
                                                        font.weight: Font.Bold
                                                        font.pixelSize: root.s(8)
                                                        font.letterSpacing: root.s(0.5)
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredHeight: root.s(18)
                                                    Layout.preferredWidth: cSrcRow.implicitWidth + root.s(10)
                                                    radius: root.s(4)
                                                    color: Qt.alpha(root.crust, 0.45)
                                                    border.width: 1
                                                    border.color: root.hairline
                                                    RowLayout {
                                                        id: cSrcRow
                                                        anchors.centerIn: parent
                                                        spacing: root.s(4)
                                                        Text { text: root.getPlayerIcon(model.source, model.playerName); color: root.mauve; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(10) }
                                                        Text { text: model.source; color: root.subtext0; font.family: "SF Pro Text"; font.pixelSize: root.s(9); font.weight: Font.Bold }
                                                    }
                                                }
                                            }

                                            // Line 2: Artist + Transport Buttons
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(8)

                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: model.artist !== "" ? model.artist : model.deviceName
                                                    color: root.subtext0
                                                    font.family: "SF Pro Text"
                                                    font.pixelSize: root.s(11)
                                                }

                                                RowLayout {
                                                    spacing: root.s(6)

                                                    Rectangle {
                                                        Layout.preferredWidth: root.s(22)
                                                        Layout.preferredHeight: root.s(22)
                                                        radius: root.s(6)
                                                        color: cPrevMa.containsMouse ? root.cardBgHover : "transparent"
                                                        Text { anchors.centerIn: parent; text: ""; color: cPrevMa.containsMouse ? root.text : root.subtext0; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(12) }
                                                        MouseArea {
                                                            id: cPrevMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh prev \"\" \"\" \"" + model.playerName + "\"")
                                                        }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredWidth: root.s(26)
                                                        Layout.preferredHeight: root.s(22)
                                                        radius: root.s(6)
                                                        color: cardRoot.isPlaying
                                                            ? (cPlayMa.containsMouse ? Qt.lighter(root.mauve, 1.12) : root.mauve)
                                                            : (cPlayMa.containsMouse ? root.cardBgHover : Qt.alpha(root.text, 0.12))
                                                        Text { anchors.centerIn: parent; text: cardRoot.isPlaying ? "" : ""; color: cardRoot.isPlaying ? root.crust : root.text; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(12) }
                                                        MouseArea {
                                                            id: cPlayMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh play-pause \"\" \"\" \"" + model.playerName + "\"")
                                                        }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredWidth: root.s(22)
                                                        Layout.preferredHeight: root.s(22)
                                                        radius: root.s(6)
                                                        color: cNextMa.containsMouse ? root.cardBgHover : "transparent"
                                                        Text { anchors.centerIn: parent; text: ""; color: cNextMa.containsMouse ? root.text : root.subtext0; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(12) }
                                                        MouseArea {
                                                            id: cNextMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh next \"\" \"\" \"" + model.playerName + "\"")
                                                        }
                                                    }
                                                }
                                            }

                                            // Line 3: Scrubber + Time
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(8)

                                                Slider {
                                                    id: compactProgBar
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: root.s(14)
                                                    from: 0; to: 100
                                                    value: pressed ? value : model.percent

                                                    Behavior on value {
                                                        enabled: !compactProgBar.pressed
                                                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                                    }

                                                    onPressedChanged: {
                                                        let sp = Object.assign({}, root.seekingPlayers);
                                                        if (pressed) {
                                                            sp[model.playerKey] = true;
                                                            root.seekingPlayers = sp;
                                                        } else {
                                                            delete sp[model.playerKey];
                                                            root.seekingPlayers = sp;
                                                            root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh seek " + value.toFixed(2) + " " + model.lengthSec + " \"" + model.playerName + "\"");
                                                        }
                                                    }

                                                    background: Rectangle {
                                                        x: compactProgBar.leftPadding
                                                        y: compactProgBar.topPadding + (compactProgBar.availableHeight - height) / 2
                                                        width: compactProgBar.availableWidth
                                                        height: root.s(5)
                                                        radius: height / 2
                                                        color: Qt.alpha(root.crust, 0.55)
                                                        border.width: 1
                                                        border.color: Qt.alpha(root.text, 0.08)

                                                        Rectangle {
                                                            anchors.left: parent.left
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            height: parent.height
                                                            width: compactProgBar.visualPosition > 0.005 ? Math.max(height, parent.width * compactProgBar.visualPosition) : 0
                                                            radius: parent.radius
                                                            color: cardRoot.isPlaying ? root.mauve : root.overlay1
                                                        }
                                                    }

                                                    handle: Rectangle {
                                                        x: compactProgBar.leftPadding + compactProgBar.visualPosition * (compactProgBar.availableWidth - width)
                                                        y: compactProgBar.topPadding + (compactProgBar.availableHeight - height) / 2
                                                        implicitWidth: root.s(10)
                                                        implicitHeight: root.s(10)
                                                        width: root.s(10)
                                                        height: root.s(10)
                                                        radius: root.s(5)
                                                        color: root.text
                                                        border.width: root.s(1.5)
                                                        border.color: root.crust
                                                    }
                                                }

                                                Text {
                                                    text: model.timeStr
                                                    color: root.subtext0
                                                    font.family: "SF Mono"
                                                    font.pixelSize: root.s(9)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 2. 10-BAND GRAPHIC EQUALIZER CARD (COLLAPSIBLE)
                // =============================================================
                Rectangle {
                    id: eqCard
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.s(44)
                    radius: root.s(13)
                    color: (!musicSettings.eqExpanded && eqHeaderMa.containsMouse) ? root.cardBgHover : root.cardBg
                    border.width: 1
                    border.color: eqHeaderMa.containsMouse ? root.hairlineStrong : root.hairline
                    clip: true
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    // Clickable EQ Header Bar
                    Item {
                        id: eqHeader
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: root.s(44)

                        MouseArea {
                            id: eqHeaderMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: musicSettings.eqExpanded = !musicSettings.eqExpanded
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(14)
                            anchors.rightMargin: root.s(14)
                            spacing: root.s(8)

                            Text {
                                text: "EQUALIZER"
                                color: eqHeaderMa.containsMouse ? root.text : root.subtext0
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: root.s(10)
                                font.letterSpacing: root.s(0.9)
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }

                            Rectangle {
                                Layout.preferredHeight: root.s(20)
                                Layout.preferredWidth: presetPillTxt.implicitWidth + root.s(12)
                                radius: root.s(5)
                                color: Qt.alpha(root.mauve, 0.16)
                                border.width: 1
                                border.color: Qt.alpha(root.mauve, 0.35)

                                Text {
                                    id: presetPillTxt
                                    anchors.centerIn: parent
                                    text: (root.eqData && root.eqData.preset) ? root.eqData.preset.toUpperCase() : "FLAT"
                                    color: root.mauve
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: root.s(8)
                                    font.letterSpacing: root.s(0.6)
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Apply / Saved Button
                            Rectangle {
                                visible: musicSettings.eqExpanded || Boolean(root.eqData && root.eqData.pending)
                                Layout.preferredHeight: root.s(24)
                                Layout.preferredWidth: applyTxt.implicitWidth + root.s(18)
                                radius: root.s(6)
                                color: root.eqData.pending
                                    ? (applyMa.containsMouse ? Qt.lighter(root.mauve, 1.12) : root.mauve)
                                    : Qt.alpha(root.crust, 0.4)
                                border.width: 1
                                border.color: root.eqData.pending ? root.mauve : root.hairline
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Text {
                                    id: applyTxt
                                    anchors.centerIn: parent
                                    text: root.eqData.pending ? "Apply" : "Saved"
                                    color: root.eqData.pending ? root.crust : root.subtext0
                                    font.family: "SF Pro Text"
                                    font.pixelSize: root.s(10)
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: applyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: root.eqData.pending ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (root.eqData.pending) {
                                            var temp = Object.assign({}, root.eqData);
                                            temp.pending = false;
                                            root.eqData = temp;
                                            root.lastEqUpdate = Date.now();
                                            root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh apply");
                                        }
                                    }
                                }
                            }

                            // Expand / Collapse Chevron Indicator
                            Rectangle {
                                Layout.preferredWidth: root.s(24)
                                Layout.preferredHeight: root.s(24)
                                radius: root.s(6)
                                color: eqHeaderMa.containsMouse ? Qt.alpha(root.text, 0.08) : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅀"
                                    color: eqHeaderMa.containsMouse ? root.text : root.subtext0
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: root.s(14)
                                    rotation: musicSettings.eqExpanded ? 180 : 0
                                    Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }
                            }
                        }
                    }

                    // Collapsible EQ Body (Fader Bank + Presets)
                    ColumnLayout {
                        id: eqBody
                        anchors.top: eqHeader.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: root.s(14)
                        anchors.rightMargin: root.s(14)
                        height: root.s(228)
                        spacing: root.s(10)
                        opacity: musicSettings.eqExpanded ? 1.0 : 0.0
                        visible: opacity > 0.01
                        enabled: musicSettings.eqExpanded
                        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        // 10-Band Precision Fader Bank (Clean Hardware Graphic EQ)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.s(10)
                            color: Qt.alpha(root.crust, 0.35)
                            border.width: 1
                            border.color: root.hairline

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(10)
                                anchors.rightMargin: root.s(10)
                                anchors.topMargin: root.s(10)
                                anchors.bottomMargin: root.s(8)
                                spacing: root.s(4)

                                Repeater {
                                    model: [
                                        { "idx": 1, "lbl": "31" }, { "idx": 2, "lbl": "63" }, { "idx": 3, "lbl": "125" },
                                        { "idx": 4, "lbl": "250" }, { "idx": 5, "lbl": "500" }, { "idx": 6, "lbl": "1k" },
                                        { "idx": 7, "lbl": "2k" }, { "idx": 8, "lbl": "4k" }, { "idx": 9, "lbl": "8k" },
                                        { "idx": 10, "lbl": "16k" }
                                    ]

                                    delegate: Item {
                                        id: bandCol
                                        required property var modelData
                                        readonly property int rawDb: (root.eqData && root.eqData["b" + modelData.idx] !== undefined)
                                            ? Math.round(Number(root.eqData["b" + modelData.idx])) : 0
                                        property real animDb: rawDb
                                        Behavior on animDb {
                                            enabled: !bandMa.pressed
                                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                        }
                                        readonly property real normPos: Math.max(0.0, Math.min(1.0, (animDb + 12.0) / 24.0))

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        ColumnLayout {
                                            anchors.fill: parent
                                            spacing: root.s(6)

                                            // Top live dB readout
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: (bandCol.rawDb > 0 ? "+" : "") + bandCol.rawDb
                                                font.family: "SF Mono"
                                                font.weight: (bandCol.rawDb !== 0 || bandMa.containsMouse) ? Font.Bold : Font.Medium
                                                font.pixelSize: root.s(9)
                                                color: bandMa.containsMouse || bandMa.pressed
                                                    ? root.text
                                                    : (bandCol.rawDb > 0 ? root.mauve : (bandCol.rawDb < 0 ? root.blue : root.overlay0))
                                            }

                                            // Interactive Vertical Fader Track
                                            Item {
                                                id: faderArea
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true

                                                // Subtle 0 dB center notch tick behind track
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: root.s(18)
                                                    height: 1
                                                    color: Qt.alpha(root.text, 0.14)
                                                }

                                                // Recessed vertical pill track
                                                Rectangle {
                                                    id: faderTrack
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    width: bandMa.containsMouse || bandMa.pressed ? root.s(8) : root.s(7)
                                                    radius: width / 2
                                                    color: Qt.alpha(root.crust, 0.85)
                                                    border.width: 1
                                                    border.color: bandMa.containsMouse || bandMa.pressed ? root.hairlineStrong : Qt.alpha(root.text, 0.08)
                                                    Behavior on width { NumberAnimation { duration: 120 } }

                                                    // Clean bottom-up gradient fill
                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        height: bandCol.normPos > 0.01 ? Math.max(width, parent.height * bandCol.normPos) : 0
                                                        radius: width / 2
                                                        gradient: Gradient {
                                                            orientation: Gradient.Vertical
                                                            GradientStop { position: 0.0; color: root.mauve }
                                                            GradientStop { position: 1.0; color: root.blue }
                                                        }
                                                    }
                                                }

                                                // Machined horizontal studio fader cap
                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: bandMa.containsMouse || bandMa.pressed ? root.s(20) : root.s(16)
                                                    height: root.s(7)
                                                    radius: root.s(3)
                                                    y: Math.max(0, Math.min(parent.height - height, (1.0 - bandCol.normPos) * (parent.height - height)))
                                                    color: root.text
                                                    border.width: 1
                                                    border.color: root.crust
                                                    Behavior on width { NumberAnimation { duration: 120 } }
                                                }

                                                MouseArea {
                                                    id: bandMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor

                                                    function dbFromY(my) {
                                                        let ratio = 1.0 - Math.max(0.0, Math.min(1.0, my / Math.max(1, height)));
                                                        return Math.round((ratio * 24.0) - 12.0);
                                                    }

                                                    onPressed: (mouse) => {
                                                        let v = dbFromY(mouse.y);
                                                        bandCol.animDb = v;
                                                        root.setBandOptimistically(bandCol.modelData.idx, v);
                                                    }
                                                    onPositionChanged: (mouse) => {
                                                        if (pressed) {
                                                            let v = dbFromY(mouse.y);
                                                            bandCol.animDb = v;
                                                            root.setBandOptimistically(bandCol.modelData.idx, v);
                                                        }
                                                    }
                                                    onReleased: (mouse) => {
                                                        let v = dbFromY(mouse.y);
                                                        root.commitBandValue(bandCol.modelData.idx, v);
                                                    }
                                                    onWheel: (wheel) => {
                                                        let step = wheel.angleDelta.y > 0 ? 1 : -1;
                                                        let nextVal = Math.max(-12, Math.min(12, bandCol.rawDb + step));
                                                        root.commitBandValue(bandCol.modelData.idx, nextVal);
                                                        wheel.accepted = true;
                                                    }
                                                }
                                            }

                                            // Bottom frequency label
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: bandCol.modelData.lbl
                                                font.family: "SF Mono"
                                                font.weight: bandMa.containsMouse ? Font.Bold : Font.Medium
                                                font.pixelSize: root.s(9)
                                                color: bandMa.containsMouse ? root.text : root.overlay1
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Presets Grid (2 x 4)
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            columns: 4
                            rowSpacing: root.s(6)
                            columnSpacing: root.s(6)

                            Repeater {
                                model: ["Flat", "Bass", "Treble", "Vocal", "Pop", "Rock", "Jazz", "Classic"]
                                delegate: PresetButton {
                                    required property string modelData
                                    name: modelData
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
