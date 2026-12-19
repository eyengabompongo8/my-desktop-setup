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

    property bool standaloneWindow: false
    property bool isDetached: false
    property real pulseGlow: 0
    property var dragContainer: null
    signal requestClose()
    signal requestRedock()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragEnded()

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
    property var playerOrder: []
    property var seekingPlayers: ({})
    property var seekHoldUntil: ({})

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

        // Assign stable IDs (handles duplicate playerNames cleanly) and keep order fixed while open
        let nameCounts = {};
        let keyed = [];
        let presentIds = {};
        for (let i = 0; i < arr.length; i++) {
            let base = arr[i].playerName || arr[i].source || "player";
            nameCounts[base] = (nameCounts[base] || 0) + 1;
            let stableId = nameCounts[base] > 1 ? (base + "#" + nameCounts[base]) : base;
            presentIds[stableId] = true;
            keyed.push({ id: stableId, data: arr[i] });
        }

        // Preserve existing order while popup is open; prune gone players and append new ones
        let nextOrder = [];
        let inOrder = {};
        for (let i = 0; i < root.playerOrder.length; i++) {
            let oid = root.playerOrder[i];
            if (presentIds[oid]) {
                nextOrder.push(oid);
                inOrder[oid] = true;
            }
        }
        for (let i = 0; i < keyed.length; i++) {
            let kid = keyed[i].id;
            if (!inOrder[kid]) {
                nextOrder.push(kid);
                inOrder[kid] = true;
            }
        }
        root.playerOrder = nextOrder;

        let byId = {};
        for (let i = 0; i < keyed.length; i++) {
            byId[keyed[i].id] = keyed[i].data;
        }
        let orderedArr = [];
        for (let i = 0; i < nextOrder.length; i++) {
            orderedArr.push(byId[nextOrder[i]]);
        }

        // Trim excess rows if player count shrank
        while (playersModel.count > orderedArr.length) {
            playersModel.remove(playersModel.count - 1);
        }

        // Insert or update each player slot in fixed widget order
        for (let i = 0; i < orderedArr.length; i++) {
            let d = orderedArr[i];
            let pKey = nextOrder[i];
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

            // Preserve optimistic seek values across polls and MRU reordering
            let held = root.seekHoldUntil[d.playerName];
            if (held) {
                if (Date.now() >= held.until || (held.title && d.title && held.title !== d.title)) {
                    let sh = Object.assign({}, root.seekHoldUntil);
                    delete sh[d.playerName];
                    root.seekHoldUntil = sh;
                    held = null;
                } else {
                    obj.percent = held.percent;
                    if (held.positionStr) obj.positionStr = held.positionStr;
                    if (held.timeStr) obj.timeStr = held.timeStr;
                    if (obj.lengthSec <= 0 && held.lengthSec > 0) {
                        obj.lengthSec = held.lengthSec;
                        obj.lengthStr = held.lengthStr;
                    }
                }
            }

            if (i >= playersModel.count) {
                playersModel.append(obj);
            } else {
                let prev = playersModel.get(i);
                let isActivelyDragging = Boolean(root.seekingPlayers[d.playerName]);
                let sameTrack = (prev.playerName === obj.playerName && prev.title === obj.title);
                let transientEmptyDuration = (sameTrack && prev.lengthSec > 0 && obj.lengthSec <= 0);

                for (let key in obj) {
                    if (isActivelyDragging && (key === "percent" || key === "positionStr" || key === "timeStr")) continue;
                    if (transientEmptyDuration && (key === "lengthSec" || key === "lengthStr" || key === "positionStr" || key === "timeStr" || key === "percent")) continue;
                    if (prev[key] !== obj[key]) {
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

    function formatSeconds(sec) {
        let s = Math.max(0, Math.round(sec));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    function movePlayer(fromIdx, toIdx) {
        if (fromIdx === toIdx) return;
        if (fromIdx < 0 || toIdx < 0 || fromIdx >= playersModel.count || toIdx >= playersModel.count) return;
        let nextOrder = root.playerOrder.slice();
        if (fromIdx < nextOrder.length && toIdx < nextOrder.length) {
            let moved = nextOrder.splice(fromIdx, 1)[0];
            nextOrder.splice(toIdx, 0, moved);
            root.playerOrder = nextOrder;
        }
        playersModel.move(fromIdx, toIdx, 1);
    }

    function beginSeek(playerName) {
        let sp = Object.assign({}, root.seekingPlayers);
        sp[playerName] = true;
        root.seekingPlayers = sp;
    }

    function commitSeek(playerName, trackTitle, targetPercent, lengthSec) {
        let clamped = Math.max(0, Math.min(100, Number(targetPercent) || 0));

        // Resolve best known length & strings from model in case of transient zero
        let effLen = Number(lengthSec) || 0;
        let effLenStr = "";
        let matchIdx = -1;
        for (let i = 0; i < playersModel.count; i++) {
            let item = playersModel.get(i);
            if (item.playerName === playerName && (!trackTitle || item.title === trackTitle)) {
                matchIdx = i;
                if (effLen <= 0 && item.lengthSec > 0) effLen = item.lengthSec;
                effLenStr = item.lengthStr || "";
                break;
            }
        }

        let posStr = effLen > 0 ? root.formatSeconds((effLen * clamped) / 100) : "";
        let timeStr = (posStr && effLenStr) ? (posStr + " / " + effLenStr) : "";

        // Hold polling overwrites (survives MRU reordering because keyed by playerName)
        let sh = Object.assign({}, root.seekHoldUntil);
        sh[playerName] = {
            until: Date.now() + 1500,
            title: trackTitle || "",
            percent: clamped,
            positionStr: posStr,
            timeStr: timeStr,
            lengthSec: effLen,
            lengthStr: effLenStr
        };
        root.seekHoldUntil = sh;

        let sp = Object.assign({}, root.seekingPlayers);
        delete sp[playerName];
        root.seekingPlayers = sp;

        // Optimistically update the model so the slider and timestamp stay put
        if (matchIdx >= 0) {
            playersModel.setProperty(matchIdx, "percent", clamped);
            if (posStr) playersModel.setProperty(matchIdx, "positionStr", posStr);
            if (timeStr) playersModel.setProperty(matchIdx, "timeStr", timeStr);
        }

        if (effLen > 0) {
            root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/player_control.sh seek " + clamped.toFixed(2) + " " + effLen + " \"" + playerName + "\"");
        }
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
    // REUSABLE SEEK SLIDER (Animated on click & playback, 1:1 on drag)
    // -------------------------------------------------------------------------
    component SeekSlider: Item {
        id: seekBar
        property real modelPercent: 0
        property real lengthSec: 0
        property string playerName: ""
        property string trackTitle: ""
        property bool compact: false
        property bool isPlaying: false

        property bool isDragging: false
        property real pressStartX: 0
        property real targetPercent: modelPercent

        onModelPercentChanged: {
            if (!seekMouse.pressed) {
                targetPercent = modelPercent;
            }
        }

        property real displayPercent: targetPercent
        Behavior on displayPercent {
            enabled: !seekBar.isDragging
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        readonly property real visualRatio: Math.max(0, Math.min(1, displayPercent / 100))
        readonly property real handleSize: compact
            ? ((seekMouse.containsMouse || seekMouse.pressed) ? root.s(12) : root.s(10))
            : ((seekMouse.containsMouse || seekMouse.pressed) ? root.s(14) : root.s(11))
        readonly property real trackHeight: compact
            ? root.s(5)
            : ((seekMouse.containsMouse || seekMouse.pressed) ? root.s(8) : root.s(6))

        function percentForX(mx) {
            let usable = Math.max(1, width - handleSize);
            let clampedX = Math.max(0, Math.min(usable, mx - handleSize / 2));
            return (clampedX / usable) * 100;
        }

        // Recessed Track
        Rectangle {
            id: trackBg
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            height: seekBar.trackHeight
            radius: height / 2
            color: Qt.alpha(root.crust, 0.55)
            border.width: 1
            border.color: Qt.alpha(root.text, seekBar.compact ? 0.08 : 0.10)
            Behavior on height { NumberAnimation { duration: 140 } }

            // Single-player gradient fill
            Rectangle {
                visible: !seekBar.compact
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                width: seekBar.visualRatio > 0.005 ? Math.max(height, parent.width * seekBar.visualRatio) : 0
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.blue }
                    GradientStop { position: 1.0; color: root.mauve }
                }
            }

            // Compact solid fill
            Rectangle {
                visible: seekBar.compact
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                width: seekBar.visualRatio > 0.005 ? Math.max(height, parent.width * seekBar.visualRatio) : 0
                radius: parent.radius
                color: seekBar.isPlaying ? root.mauve : root.overlay1
            }
        }

        // Circular Handle
        Rectangle {
            id: thumb
            width: seekBar.handleSize
            height: width
            radius: width / 2
            x: seekBar.visualRatio * Math.max(0, seekBar.width - width)
            anchors.verticalCenter: parent.verticalCenter
            color: root.text
            border.width: seekBar.compact ? root.s(1.5) : root.s(2)
            border.color: root.crust
            Behavior on width { NumberAnimation { duration: 140 } }
        }

        MouseArea {
            id: seekMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            preventStealing: true

            onPressed: (mouse) => {
                seekBar.isDragging = false;
                seekBar.pressStartX = mouse.x;
                root.beginSeek(seekBar.playerName);
                seekBar.targetPercent = seekBar.percentForX(mouse.x);
            }

            onPositionChanged: (mouse) => {
                if (!pressed) return;
                if (!seekBar.isDragging && Math.abs(mouse.x - seekBar.pressStartX) > 4) {
                    seekBar.isDragging = true;
                }
                seekBar.targetPercent = seekBar.percentForX(mouse.x);
            }

            onReleased: {
                seekBar.isDragging = false;
                root.commitSeek(seekBar.playerName, seekBar.trackTitle, seekBar.targetPercent, seekBar.lengthSec);
            }

            onCanceled: {
                seekBar.isDragging = false;
                let sp = Object.assign({}, root.seekingPlayers);
                delete sp[seekBar.playerName];
                root.seekingPlayers = sp;
                seekBar.targetPercent = seekBar.modelPercent;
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
            color: Qt.alpha(root.base, 0.90)
            border.color: root.pulseGlow > 0.01
                ? Qt.rgba(
                    root.mauve.r,
                    root.mauve.g,
                    root.mauve.b,
                    0.25 + 0.75 * root.pulseGlow
                  )
                : (root.isDetached ? Qt.alpha(root.mauve, 0.28) : root.hairline)
            border.width: root.pulseGlow > 0.01 ? 2 : 1
            clip: true

            // Pulse highlight sheen overlay
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Qt.alpha(root.mauve, 0.14 * root.pulseGlow)
                visible: root.pulseGlow > 0.005
                z: 50
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: root.s(14)
                anchors.rightMargin: root.s(14)
                anchors.bottomMargin: root.s(14)
                anchors.topMargin: root.s(6)
                spacing: root.s(6)

                // =============================================================
                // 0. DRAGGABLE HEADER BAR (Tear-off Detach Handle)
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(20)
                    visible: root.standaloneWindow
                    radius: root.s(6)
                    color: musicDragArea.pressed
                        ? Qt.alpha(root.mauve, 0.16)
                        : (musicDragArea.containsMouse ? Qt.alpha(root.text, 0.05) : "transparent")
                    border.color: musicDragArea.pressed
                        ? Qt.alpha(root.mauve, 0.34)
                        : (musicDragArea.containsMouse ? Qt.alpha(root.text, 0.08) : "transparent")
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    MouseArea {
                        id: musicDragArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real lastStageX: 0
                        property real lastStageY: 0

                        onPressed: function(mouse) {
                            if (root.dragContainer) {
                                var pt = musicDragArea.mapToItem(root.dragContainer, mouse.x, mouse.y)
                                lastStageX = pt.x
                                lastStageY = pt.y
                            }
                            root.dragStarted()
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed || !root.dragContainer) return
                            var pt = musicDragArea.mapToItem(root.dragContainer, mouse.x, mouse.y)
                            var dx = pt.x - lastStageX
                            var dy = pt.y - lastStageY
                            lastStageX = pt.x
                            lastStageY = pt.y
                            if (dx !== 0 || dy !== 0) {
                                root.dragMoved(dx, dy)
                            }
                        }

                        onReleased: root.dragEnded()
                        onCanceled: root.dragEnded()
                    }

                    // Left title badge + detached indicator
                    RowLayout {
                        anchors.left: parent.left
                        anchors.leftMargin: root.s(4)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.s(5)

                        Text {
                            text: "󰎆"
                            color: root.mauve
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: root.s(11)
                        }

                        Text {
                            text: "Audio"
                            color: root.subtext0
                            font.family: "SF Compact Display"
                            font.pixelSize: root.s(10)
                            font.weight: Font.DemiBold
                        }
                    }

                    // Center tactile 6-dot drag grip
                    Grid {
                        anchors.centerIn: parent
                        columns: 3
                        rowSpacing: root.s(2)
                        columnSpacing: root.s(4)

                        Repeater {
                            model: 6
                            delegate: Rectangle {
                                width: root.s(2.5)
                                height: root.s(2.5)
                                radius: width / 2
                                color: musicDragArea.pressed
                                    ? root.mauve
                                    : (musicDragArea.containsMouse ? Qt.alpha(root.text, 0.65) : Qt.alpha(root.text, 0.25))

                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    // Right controls: Re-dock (when detached) + Close
                    RowLayout {
                        anchors.right: parent.right
                        anchors.rightMargin: root.s(3)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.s(4)

                        Rectangle {
                            visible: root.isDetached
                            Layout.preferredWidth: musicRedockRow.implicitWidth + root.s(8)
                            Layout.preferredHeight: root.s(16)
                            radius: root.s(4)
                            color: musicRedockMouse.containsMouse ? Qt.alpha(root.mauve, 0.22) : Qt.alpha(root.surface0, 0.45)
                            border.color: musicRedockMouse.containsMouse ? Qt.alpha(root.mauve, 0.40) : Qt.alpha(root.text, 0.08)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            RowLayout {
                                id: musicRedockRow
                                anchors.centerIn: parent
                                spacing: root.s(3)

                                Text {
                                    text: "󰁝"
                                    color: musicRedockMouse.containsMouse ? root.mauve : root.subtext0
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: root.s(9)
                                }

                                Text {
                                    text: "Dock"
                                    color: musicRedockMouse.containsMouse ? root.mauve : root.subtext0
                                    font.family: "SF Compact Display"
                                    font.pixelSize: root.s(9)
                                    font.weight: Font.DemiBold
                                }
                            }

                            MouseArea {
                                id: musicRedockMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.requestRedock()
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: root.s(16)
                            Layout.preferredHeight: root.s(16)
                            radius: root.s(4)
                            color: musicCloseMouse.containsMouse ? Qt.alpha(root.text, 0.12) : Qt.alpha(root.surface0, 0.45)
                            border.color: musicCloseMouse.containsMouse ? Qt.alpha(root.text, 0.16) : Qt.alpha(root.text, 0.08)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: musicCloseMouse.containsMouse ? root.text : root.subtext0
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: root.s(9)
                            }

                            MouseArea {
                                id: musicCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.requestClose()
                            }
                        }
                    }
                }

                // =============================================================
                // 1. MEDIA PLAYER SECTION (SINGLE HERO OR MULTI-PLAYER LIST)
                // =============================================================
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: root.s(6)
                    z: 5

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
                        readonly property bool needsScroll: mediaListView.contentHeight > mediaListView.height
                        clip: needsScroll

                        ListView {
                            id: mediaListView
                            anchors.fill: parent
                            clip: parent.needsScroll
                            boundsBehavior: Flickable.StopAtBounds
                            spacing: root.s(8)
                            model: playersModel

                            moveDisplaced: Transition {
                                NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                            }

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
                                property bool isBeingDragged: false
                                property real desiredListY: 0
                                z: isBeingDragged ? 10 : 0

                                onYChanged: {
                                    if (isBeingDragged) {
                                        compactCard.y = desiredListY - y;
                                    }
                                }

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

                                                SeekSlider {
                                                    id: singleProgBar
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: root.s(18)
                                                    modelPercent: model.percent
                                                    lengthSec: model.lengthSec
                                                    playerName: model.playerName
                                                    trackTitle: model.title
                                                    compact: false
                                                    isPlaying: cardRoot.isPlaying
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
                                    id: compactCard
                                    width: parent.width
                                    height: parent.height
                                    x: 0
                                    y: 0
                                    visible: cardRoot.isCompact
                                    radius: root.s(11)
                                    scale: (cardRoot.isBeingDragged && mediaListView.contentHeight <= mediaListView.height) ? 1.015 : 1.0
                                    color: cardRoot.isBeingDragged
                                        ? Qt.alpha(root.mauve, 0.16)
                                        : (cardRoot.isPlaying ? Qt.alpha(root.mauve, 0.10) : root.cardBg)
                                    border.width: 1
                                    border.color: (cardRoot.isBeingDragged || cardRoot.isPlaying) ? Qt.alpha(root.mauve, 0.55) : root.hairline
                                    Behavior on y { enabled: !cardRoot.isBeingDragged; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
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
                                        anchors.leftMargin: root.s(8)
                                        anchors.rightMargin: root.s(12)
                                        anchors.topMargin: root.s(10)
                                        anchors.bottomMargin: root.s(10)
                                        spacing: root.s(9)

                                        // Drag Handle (6-dot grip)
                                        Item {
                                            id: dragHandle
                                            Layout.preferredWidth: root.s(14)
                                            Layout.fillHeight: true

                                            Grid {
                                                anchors.centerIn: parent
                                                columns: 2
                                                rowSpacing: root.s(3)
                                                columnSpacing: root.s(3)
                                                Repeater {
                                                    model: 6
                                                    Rectangle {
                                                        width: root.s(2.5)
                                                        height: root.s(2.5)
                                                        radius: width / 2
                                                        color: cardRoot.isBeingDragged
                                                            ? root.mauve
                                                            : (dragMa.containsMouse ? root.text : root.overlay0)
                                                        Behavior on color { ColorAnimation { duration: 140 } }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: dragMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                preventStealing: true
                                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                                property real pressOffsetInCard: 0

                                                onPressed: (mouse) => {
                                                    let ptInCard = dragMa.mapToItem(cardRoot, mouse.x, mouse.y);
                                                    pressOffsetInCard = ptInCard.y;
                                                    cardRoot.desiredListY = cardRoot.y;
                                                    cardRoot.isBeingDragged = true;
                                                }

                                                onPositionChanged: (mouse) => {
                                                    if (!pressed) return;
                                                    let ptInList = dragMa.mapToItem(mediaListView.contentItem, mouse.x, mouse.y);
                                                    let maxListY = Math.max(0, mediaListView.contentHeight - cardRoot.height);
                                                    let clampedListY = Math.max(0, Math.min(maxListY, ptInList.y - pressOffsetInCard));
                                                    cardRoot.desiredListY = clampedListY;
                                                    compactCard.y = clampedListY - cardRoot.y;

                                                    let step = cardRoot.height + mediaListView.spacing;
                                                    let centerInList = clampedListY + cardRoot.height / 2;
                                                    let targetIdx = Math.max(0, Math.min(playersModel.count - 1, Math.floor(centerInList / step)));
                                                    if (targetIdx !== index) {
                                                        root.movePlayer(index, targetIdx);
                                                    }
                                                }

                                                onReleased: {
                                                    cardRoot.isBeingDragged = false;
                                                    compactCard.y = 0;
                                                }

                                                onCanceled: {
                                                    cardRoot.isBeingDragged = false;
                                                    compactCard.y = 0;
                                                }
                                            }
                                        }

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

                                                SeekSlider {
                                                    id: compactProgBar
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: root.s(14)
                                                    modelPercent: model.percent
                                                    lengthSec: model.lengthSec
                                                    playerName: model.playerName
                                                    trackTitle: model.title
                                                    compact: true
                                                    isPlaying: cardRoot.isPlaying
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
