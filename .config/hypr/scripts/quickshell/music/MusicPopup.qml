import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: root

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        // Uses the physical screen width so the popup scales synchronously
        currentWidth: Screen.width
    }
    
    // Helper function scoped to the root Item for easy access
    function s(val) { 
        return scaler.s(val); 
    }

    // Helper to resolve player/source icons
    function getPlayerIcon(source, playerName) {
        var s = (source || playerName || "").toLowerCase();
        if (s.indexOf("spotify") !== -1) return "󰓇";
        if (s.indexOf("firefox") !== -1 || s.indexOf("librewolf") !== -1 || s.indexOf("waterfox") !== -1) return "󰈹";
        if (s.indexOf("chrome") !== -1 || s.indexOf("chromium") !== -1 || s.indexOf("brave") !== -1 || s.indexOf("edge") !== -1) return "󰊯";
        if (s.indexOf("mpv") !== -1 || s.indexOf("celluloid") !== -1 || s.indexOf("vlc") !== -1) return "󰕼";
        if (s.indexOf("amberol") !== -1 || s.indexOf("rhythmbox") !== -1 || s.indexOf("audacious") !== -1 || s.indexOf("music") !== -1) return "󰎆";
        if (s.indexOf("discord") !== -1 || s.indexOf("vesktop") !== -1) return "󰙯";
        return "󰎈";
    }

    // Theme Colors
    MatugenColors { id: _theme }

    // Theme Colors
    readonly property color base: _theme.base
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
    readonly property color lavender: _theme.blue // Mapped to blue as Matugen template lacks lavender
    readonly property color mauve: _theme.mauve
    readonly property color pink: _theme.pink
    readonly property color red: _theme.red
    readonly property color yellow: _theme.yellow

    // Main.qml layout properties
    property var notifModel: null
    property var liveNotifs: null
    property real layoutWidth: 0
    property real layoutHeight: 0

    // Data State Properties
    property var musicData: {
        "title": "Loading...", "artist": "", "status": "Stopped", "percent": 0,
        "lengthStr": "00:00", "positionStr": "00:00", "timeStr": "--:-- / --:--",
        "source": "Offline", "playerName": "", "blur": "", "grad": "",
        "textColor": "#cdd6f4", "deviceIcon": "󰓃", "deviceName": "Speaker",
        "artUrl": "", "players": []
    }

    property var playersList: [musicData]
    readonly property bool isMultiPlayer: playersList && playersList.length > 1

    property var eqData: {
        "b1": 0, "b2": 0, "b3": 0, "b4": 0, "b5": 0,
        "b6": 0, "b7": 0, "b8": 0, "b9": 0, "b10": 0,
        "preset": "Flat", "pending": false
    }

    // Accumulators for Process standard output
    property string accumulatedMusicOut: ""
    property string accumulatedEqOut: ""

    // UI State for debouncing the slider and play button
    property bool userIsSeeking: false
    property bool userToggledPlay: false
    
    // ANTI-JITTER LOCK: Prevents background polling from reverting UI during processing
    property real lastEqUpdate: 0

    // Decoupled Global Animation States
    property real catppuccinFlowOffset: 0
    NumberAnimation on catppuccinFlowOffset {
        from: 0; to: 1.0
        duration: 8000 // Slowed down significantly for a graceful, constant flow
        loops: Animation.Infinite
        running: true
    }

    property real globalOrbitAngle: 0
    NumberAnimation on globalOrbitAngle {
        from: 0; to: Math.PI * 2
        duration: 90000
        loops: Animation.Infinite
        running: true
    }

    // --- CANVAS LIGHTNING ANIMATION STATE ---
    property real eqLightningProgress: 0.0
    property real eqLightningFade: 1.0 // 1.0 = fully faded out

    SequentialAnimation {
        id: eqLightningAnim
        running: false
        ScriptAction { script: { root.eqLightningFade = 0.0; root.eqLightningProgress = 0.0; } }
        NumberAnimation { 
            target: root; property: "eqLightningProgress"; 
            from: 0.0; to: 10.0; // 10 points = 9 segments
            duration: 650; // Fast, snappy, energetic strike
            easing.type: Easing.OutSine 
        }
        PauseAnimation { duration: 150 } // Hold the core flash at the end
        NumberAnimation { 
            target: root; property: "eqLightningFade"; 
            from: 0.0; to: 1.0; 
            duration: 800; // Smooth dissipation
            easing.type: Easing.OutQuad 
        }
        ScriptAction { script: { root.eqLightningProgress = 0.0; } }
    }

    function triggerEqLightning() {
        eqLightningAnim.restart();
    }

    // --- GLOBAL PLAY/PAUSE EVENT LISTENER ---
    property string lastMusicStatus: "Stopped"
    onMusicDataChanged: {
        if (musicData && musicData.status && musicData.status !== lastMusicStatus) {
            lastMusicStatus = musicData.status;
        }
    }

    // --- ENHANCED STARTUP ANIMATION STATES ---
    property real introMain: 0
    property real introCover: 0
    property real introText: 0
    property real introControls: 0
    property real introSeparator: 0
    property real introEqHeader: 0
    property real introEqSliders: 0
    property real introPresets: 0

    ParallelAnimation {
        running: true

        // 1. Base window fades, scales, and lifts smoothly (sped up by ~40ms)
        NumberAnimation { target: root; property: "introMain"; from: 0; to: 1.0; duration: 760; easing.type: Easing.OutQuart }

        // 2. Cover art snaps in with a premium elastic feel
        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: root; property: "introCover"; from: 0; to: 1.0; duration: 810; easing.type: Easing.OutBack; easing.overshoot: 1.0 }
        }

        // 3. Text block glides in smoothly
        SequentialAnimation {
            PauseAnimation { duration: 150 }
            NumberAnimation { target: root; property: "introText"; from: 0; to: 1.0; duration: 760; easing.type: Easing.OutQuart }
        }

        // 4. Progress bar and Media Controls bounce in
        SequentialAnimation {
            PauseAnimation { duration: 230 }
            NumberAnimation { target: root; property: "introControls"; from: 0; to: 1.0; duration: 760; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        }

        // 5. Separator line drops and fades
        SequentialAnimation {
            PauseAnimation { duration: 310 }
            NumberAnimation { target: root; property: "introSeparator"; from: 0; to: 1.0; duration: 660; easing.type: Easing.OutQuart }
        }

        // 6. EQ header follows down seamlessly
        SequentialAnimation {
            PauseAnimation { duration: 370 }
            NumberAnimation { target: root; property: "introEqHeader"; from: 0; to: 1.0; duration: 710; easing.type: Easing.OutQuart }
        }

        // 7. EQ Sliders sweep up in a sequential waterfall wave
        SequentialAnimation {
            PauseAnimation { duration: 430 }
            NumberAnimation { target: root; property: "introEqSliders"; from: 0; to: 1.0; duration: 860; easing.type: Easing.OutExpo }
        }

        // 8. Presets finish the orchestration with a final pop
        SequentialAnimation {
            PauseAnimation { duration: 550 }
            NumberAnimation { target: root; property: "introPresets"; from: 0; to: 1.0; duration: 810; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        }
    }

    // --- FIXED COLOR PARSING LOGIC ---
    property var borderColors: {
        var defaultColors = [root.mauve, root.blue, root.red, root.mauve];
        if (!root.musicData || !root.musicData.grad) return defaultColors;
        
        var hexRegex = /#[0-9a-fA-F]{6}/g;
        var matches = root.musicData.grad.match(hexRegex);
        
        if (matches && matches.length >= 3) {
            return [matches[0], matches[1], matches[2], matches[0]]; // Wrap around for looping
        }
        return defaultColors;
    }

    // PROPER EXCEPTION-FREE FIX: Explicit bindings so GradientStop actually repaints
    property color bc1: borderColors[0] || root.mauve
    property color bc2: borderColors[1] || root.blue
    property color bc3: borderColors[2] || root.red
    property color bc4: borderColors[3] || root.mauve

    property color dynamicTextColor: {
        if (_theme.themeMode !== "wallpaper") {
            return root.text;
        }
        if (root.musicData && root.musicData.textColor) {
            var c = String(root.musicData.textColor).trim();
            // Securely extract exactly #RRGGBB, ignoring any alpha leak from the shell
            var match = c.match(/^(#[0-9a-fA-F]{6})/);
            if (match) return match[1];
        }
        return root.text;
    }

    // --- UTILITIES & OPTIMISTIC UPDATES ---
    function execCmd(cmdStr) {
        var safeCmd = cmdStr.replace(/`/g, "\\`");
        var p = Qt.createQmlObject(`
            import Quickshell.Io
            Process {
                command: ["bash", "-c", \`${safeCmd}\`]
                running: true
                onExited: (exitCode) => destroy()
            }
        `, root);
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
            
            // Blind the polling process to stop it from fetching old data
            root.lastEqUpdate = Date.now(); 
            
            root.triggerEqLightning();
            execCmd(`$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh preset ${presetName}`);
        }
    }

    // --- DATA POLLING ---
    Timer {
        id: seekDebounceTimer
        interval: 2500 
        onTriggered: root.userIsSeeking = false
    }

    Timer {
        id: playDebounceTimer
        interval: 1500
        onTriggered: root.userToggledPlay = false
    }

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
                            if (root.userToggledPlay) {
                                newData.status = root.musicData.status; 
                            }
                            root.musicData = newData; 
                            var newPlayers = (newData.players && newData.players.length > 0) ? newData.players : [newData];
                            
                            // Preserve scroll position so polling updates don't jerk the list to top
                            var savedY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                            root.playersList = newPlayers;
                            if (savedY > 0) {
                                mediaListView.contentY = savedY;
                            }
                        } catch(e) {}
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
                    // Ignore background data entirely if we recently pushed an optimistic update
                    if (Date.now() - root.lastEqUpdate < 2000) return;

                    var outStr = this.text.trim();
                    if (outStr.length > 0) {
                        try { root.eqData = JSON.parse(outStr); } catch(e) {}
                    }
                }
            }
        }
    }

    // --- UI LAYOUT ---
    Item {
        id: mainWrapper
        anchors.fill: parent
        
        scale: 0.95 + (0.05 * root.introMain)
        opacity: root.introMain
        transform: Translate { y: root.s(15) * (1 - root.introMain) }

        Rectangle {
            id: mainBg
            anchors.fill: parent
            radius: root.s(20)
            color: root.base
            border.color: root.surface0
            border.width: 1
            clip: true

            // Ambient background rotating blobs
            Rectangle {
                width: parent.width * 0.8; height: width; radius: width / 2
                x: (parent.width / 2 - width / 2) + Math.cos(root.globalOrbitAngle * 2) * root.s(150)
                y: (parent.height / 2 - height / 2) + Math.sin(root.globalOrbitAngle * 2) * root.s(100)
                opacity: root.musicData.status === "Playing" ? 0.08 : (root.musicData.status === "Paused" ? 0.04 : 0.03)
                color: root.mauve
                Behavior on color { ColorAnimation { duration: 1000 } }
                Behavior on opacity { NumberAnimation { duration: 1000 } }
            }
            
            Rectangle {
                width: parent.width * 0.9; height: width; radius: width / 2
                x: (parent.width / 2 - width / 2) + Math.sin(root.globalOrbitAngle * 1.5) * root.s(-150)
                y: (parent.height / 2 - height / 2) + Math.cos(root.globalOrbitAngle * 1.5) * root.s(-100)
                opacity: root.musicData.status === "Playing" ? 0.08 : (root.musicData.status === "Paused" ? 0.02 : 0.02)
                color: root.blue
                Behavior on color { ColorAnimation { duration: 1000 } }
                Behavior on opacity { NumberAnimation { duration: 1000 } }
            }

            // UI Content
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(20)
                spacing: 0

                // ==========================================
                // TOP INFO SECTION: STACKED MULTI-PLAYER LIST
                // ==========================================
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)

                    // Optional Header when multiple media sources are detected
                    RowLayout {
                        visible: root.isMultiPlayer
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(18)
                        spacing: root.s(8)

                        Text {
                            text: "ACTIVE MEDIA SOURCES (" + (root.playersList ? root.playersList.length : 0) + ")"
                            color: root.mauve
                            font.family: "SF Pro Text"
                            font.pixelSize: root.s(11)
                            font.bold: true
                            font.letterSpacing: 1
                        }
                        Item { Layout.fillWidth: true }

                        // Scroll up/down controls
                        RowLayout {
                            spacing: root.s(6)
                            visible: mediaListView.contentHeight > mediaListView.height

                            MouseArea {
                                width: root.s(22); height: root.s(18); cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    let maxContentY = Math.max(0, mediaListView.contentHeight - mediaListView.height);
                                    if (maxContentY > 0) {
                                        let currentY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                                        let targetY = Math.max(0, currentY - root.s(122));
                                        mediaScrollAnim.stop();
                                        mediaScrollAnim.to = targetY;
                                        mediaScrollAnim.start();
                                    }
                                }
                                Text { anchors.centerIn: parent; text: "󰅃"; color: parent.pressed ? root.mauve : root.overlay2; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(14) }
                            }
                            MouseArea {
                                width: root.s(22); height: root.s(18); cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    let maxContentY = Math.max(0, mediaListView.contentHeight - mediaListView.height);
                                    if (maxContentY > 0) {
                                        let currentY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                                        let targetY = Math.min(maxContentY, currentY + root.s(122));
                                        mediaScrollAnim.stop();
                                        mediaScrollAnim.to = targetY;
                                        mediaScrollAnim.start();
                                    }
                                }
                                Text { anchors.centerIn: parent; text: "󰅀"; color: parent.pressed ? root.mauve : root.overlay2; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(14) }
                            }
                        }

                        Text {
                            text: "Scroll to view all"
                            color: root.overlay1
                            font.family: "SF Pro Text"
                            font.pixelSize: root.s(10)
                            font.italic: true
                        }
                    }

                    Item {
                        id: listContainer
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.isMultiPlayer ? root.s(208) : root.s(220)
                        clip: true

                        ListView {
                            id: mediaListView
                            anchors.fill: parent
                            clip: true
                            boundsBehavior: Flickable.DragAndOvershootBounds
                            interactive: true
                            flickableDirection: Flickable.VerticalFlick
                            spacing: root.s(8)
                            model: root.playersList

                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: (event) => {
                                    let delta = Math.abs(event.angleDelta.y) > 0 ? event.angleDelta.y : event.angleDelta.x;
                                    if (delta === 0) return;

                                    let maxContentY = Math.max(0, mediaListView.contentHeight - mediaListView.height);
                                    if (maxContentY <= 0) return;

                                    let scrollStep = (Math.abs(delta) >= 120) ? (delta < 0 ? 1 : -1) * root.s(122) : -delta * 1.5;
                                    let currentY = mediaScrollAnim.running ? mediaScrollAnim.to : mediaListView.contentY;
                                    let targetY = Math.max(0, Math.min(maxContentY, currentY + scrollStep));

                                    mediaScrollAnim.stop();
                                    mediaScrollAnim.to = targetY;
                                    mediaScrollAnim.start();
                                    event.accepted = true;
                                }
                            }

                            NumberAnimation {
                                id: mediaScrollAnim
                                target: mediaListView
                                property: "contentY"
                                duration: 150
                                easing.type: Easing.OutSine
                            }

                            ScrollBar.vertical: ScrollBar {
                                id: mediaScrollBar
                                anchors.right: parent.right
                                anchors.rightMargin: root.s(2)
                                width: root.s(5)
                                policy: mediaListView.contentHeight > mediaListView.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                                interactive: true
                                active: mediaListView.moving || mediaListView.movingVertically || mediaScrollBar.hovered || mediaScrollBar.pressed
                                contentItem: Rectangle {
                                    implicitWidth: root.s(5)
                                    radius: root.s(2.5)
                                    color: root.mauve
                                    opacity: mediaScrollBar.active || mediaScrollBar.hovered ? 0.9 : 0.35
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                }
                            }

                            delegate: Item {
                                id: cardRoot
                                width: root.isMultiPlayer ? (mediaListView.width - root.s(14)) : mediaListView.width
                                readonly property bool isCompact: root.isMultiPlayer
                                height: root.isMultiPlayer ? root.s(114) : root.s(220)
                                readonly property bool hasRealArt: modelData && modelData.artUrl && !String(modelData.artUrl).endsWith("placeholder_blank.png")

                            // -------------------------------------------------------------
                            // MODE 1: SINGLE PLAYER FULL VIEW (!isCompact)
                            // -------------------------------------------------------------
                            RowLayout {
                                anchors.fill: parent
                                spacing: root.s(25)
                                visible: !cardRoot.isCompact
                                opacity: visible ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 250 } }

                                // Cover Art Wrapper
                                Item {
                                    Layout.preferredWidth: root.s(220)
                                    Layout.preferredHeight: root.s(220)
                                    Layout.alignment: Qt.AlignVCenter

                                    opacity: root.introCover
                                    transform: Translate { x: root.s(-40) * (1 - root.introCover); y: root.s(10) * (1 - root.introCover) }

                                    scale: (modelData && modelData.status === "Playing") ? 1.0 : 0.95
                                    Behavior on scale { NumberAnimation { duration: 800; easing.type: Easing.OutElastic; easing.overshoot: 1.2 } }

                                    // Glow Effect surrounding thumbnail
                                    Rectangle {
                                        z: -1
                                        anchors.centerIn: parent
                                        width: parent.width + root.s(16)
                                        height: parent.height + root.s(16)
                                        radius: root.s(20)
                                        color: root.mauve
                                        opacity: (modelData && modelData.status === "Playing") ? 0.4 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 500 } }
                                        layer.enabled: true
                                        layer.effect: MultiEffect {
                                            blurEnabled: true; blurMax: 32; blur: 1.0
                                        }
                                    }

                                    // Container Box
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: root.s(16)
                                        color: cardRoot.hasRealArt ? root.surface1 : Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.12)
                                        border.width: (modelData && modelData.status === "Playing") ? root.s(2) : 1
                                        border.color: (modelData && modelData.status === "Playing") ? root.mauve : root.overlay0
                                        Behavior on border.color { ColorAnimation { duration: 500 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.getPlayerIcon(modelData ? modelData.source : "", modelData ? modelData.playerName : "")
                                            font.family: "Iosevka Nerd Font"
                                            font.pixelSize: root.s(64)
                                            color: (modelData && modelData.status === "Playing") ? root.mauve : root.overlay0
                                            opacity: (singleArtImg.status === Image.Ready && cardRoot.hasRealArt) ? 0.0 : 0.85
                                            Behavior on opacity { NumberAnimation { duration: 400 } }
                                        }

                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: root.s(3)

                                            Image {
                                                id: singleArtImg
                                                anchors.fill: parent
                                                source: cardRoot.hasRealArt ? ("file://" + modelData.artUrl) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                visible: false
                                            }

                                            Rectangle {
                                                id: singleMaskRect
                                                anchors.fill: parent
                                                radius: root.s(13)
                                                visible: false
                                                layer.enabled: true
                                            }

                                            MultiEffect {
                                                anchors.fill: parent
                                                source: singleArtImg
                                                maskEnabled: true
                                                maskSource: singleMaskRect
                                                opacity: (singleArtImg.status === Image.Ready && cardRoot.hasRealArt) ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 800 } }
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.s(13)
                                                color: Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.15)
                                                opacity: (singleArtImg.status === Image.Ready && modelData && modelData.artUrl) ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 800 } }
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: root.s(15)

                                    // TEXT INFO CHUNK
                                    ColumnLayout {
                                        spacing: root.s(6)
                                        opacity: root.introText
                                        transform: Translate { x: root.s(30) * (1 - root.introText) }

                                        Item {
                                            id: singleTitleClipRect
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: root.s(28)
                                            clip: true
                                            property int marqueeSpacing: root.s(60)

                                            Item {
                                                id: singleMarqueeContainer
                                                height: parent.height

                                                Row {
                                                    spacing: singleTitleClipRect.marqueeSpacing
                                                    Text {
                                                        id: singleTitleTextMain
                                                        text: (modelData && modelData.title) ? modelData.title : "Not Playing"
                                                        color: root.dynamicTextColor
                                                        font.family: "New York Medium"
                                                        font.pixelSize: root.s(20)
                                                        font.bold: true
                                                        Behavior on color { ColorAnimation { duration: 600 } }

                                                        onTextChanged: {
                                                            singleMarqueeContainer.x = 0;
                                                            if (implicitWidth > singleTitleClipRect.width) {
                                                                singleTitleAnim.restart();
                                                            } else {
                                                                singleTitleAnim.stop();
                                                            }
                                                        }
                                                    }
                                                    Text {
                                                        id: singleTitleTextClone
                                                        text: singleTitleTextMain.text
                                                        color: root.dynamicTextColor
                                                        font.family: "New York Medium"
                                                        font.pixelSize: root.s(20)
                                                        font.bold: true
                                                        visible: singleTitleTextMain.implicitWidth > singleTitleClipRect.width
                                                    }
                                                }

                                                SequentialAnimation on x {
                                                    id: singleTitleAnim
                                                    loops: Animation.Infinite
                                                    running: singleTitleTextMain.implicitWidth > singleTitleClipRect.width
                                                    PauseAnimation { duration: 3000 }
                                                    NumberAnimation {
                                                        from: 0
                                                        to: -(singleTitleTextMain.implicitWidth + singleTitleClipRect.marqueeSpacing)
                                                        duration: (singleTitleTextMain.implicitWidth + singleTitleClipRect.marqueeSpacing) * 25
                                                    }
                                                    PropertyAction { target: singleMarqueeContainer; property: "x"; value: 0 }
                                                }
                                            }
                                        }

                                        Text {
                                            text: (modelData && modelData.artist) ? "BY " + modelData.artist : ""
                                            color: root.subtext0
                                            font.family: "SF Pro Text"
                                            font.pixelSize: root.s(14)
                                            font.bold: true
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: root.s(20)
                                        }

                                        RowLayout {
                                            spacing: root.s(10)
                                            Rectangle {
                                                color: "#1AFFFFFF"
                                                radius: root.s(4)
                                                Layout.preferredHeight: root.s(24)
                                                Layout.preferredWidth: singlePillContent.width + root.s(20)
                                                RowLayout {
                                                    id: singlePillContent
                                                    anchors.centerIn: parent
                                                    spacing: root.s(6)
                                                    Text { text: (modelData && modelData.deviceIcon) || "󰓃"; color: root.mauve; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(14) }
                                                    Text { text: (modelData && modelData.deviceName) || "Speaker"; color: root.overlay2; font.family: "SF Pro Text"; font.pixelSize: root.s(12); font.bold: true }
                                                }
                                            }
                                            Text {
                                                text: "VIA " + ((modelData && modelData.source) ? modelData.source : "Offline")
                                                color: root.overlay2
                                                font.family: "SF Pro Text"
                                                font.pixelSize: root.s(12)
                                                font.bold: true
                                                font.italic: true
                                            }
                                        }
                                    }

                                    // PROGRESS AREA
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: root.s(5)
                                        opacity: root.introControls
                                        transform: Translate { x: root.s(20) * (1 - root.introControls); y: root.s(10) * (1 - root.introControls) }

                                        Slider {
                                            id: singleProgBar
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: root.s(20)
                                            from: 0; to: 100
                                            property bool isSeekingThis: false

                                            value: isSeekingThis ? value : (Number(modelData && modelData.percent) || 0)

                                            Behavior on value {
                                                enabled: !singleProgBar.pressed && !singleProgBar.isSeekingThis
                                                NumberAnimation { duration: 400; easing.type: Easing.OutSine }
                                            }

                                            onPressedChanged: {
                                                if (pressed) {
                                                    isSeekingThis = true;
                                                } else {
                                                    isSeekingThis = false;
                                                    var safePlayer = (modelData && modelData.playerName) || "";
                                                    var safeLen = (modelData && modelData.length) || 0;
                                                    root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh seek ${value.toFixed(2)} ${safeLen} "${safePlayer}"`);
                                                }
                                            }

                                            background: Item {
                                                x: singleProgBar.leftPadding
                                                y: singleProgBar.topPadding + (singleProgBar.availableHeight - root.s(12)) / 2
                                                width: singleProgBar.availableWidth
                                                height: root.s(12)

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: root.s(6)
                                                    color: Qt.rgba(root.surface0.r, root.surface0.g, root.surface0.b, 0.7)
                                                    layer.enabled: true
                                                    layer.effect: MultiEffect {
                                                        shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.9; shadowBlur: 0.5; shadowVerticalOffset: 1
                                                    }
                                                }

                                                Item {
                                                    width: singleProgBar.handle.x - singleProgBar.leftPadding + (singleProgBar.handle.width / 2)
                                                    height: parent.height
                                                    layer.enabled: true
                                                    layer.effect: MultiEffect {
                                                        maskEnabled: true
                                                        maskSource: singleSliderFillMask
                                                    }

                                                    Rectangle {
                                                        id: singleSliderFillMask
                                                        width: parent.width; height: parent.height; radius: root.s(6); visible: false; layer.enabled: true
                                                    }

                                                    Rectangle {
                                                        width: root.s(2000)
                                                        height: parent.height
                                                        x: -(root.catppuccinFlowOffset * root.s(1000))
                                                        gradient: Gradient {
                                                            orientation: Gradient.Horizontal
                                                            GradientStop { position: 0.0000; color: Qt.lighter(root.blue, 1.2) }
                                                            GradientStop { position: 0.1666; color: Qt.lighter(root.sapphire, 1.15) }
                                                            GradientStop { position: 0.3333; color: Qt.lighter(root.mauve, 1.15) }
                                                            GradientStop { position: 0.5000; color: Qt.lighter(root.blue, 1.2) }
                                                            GradientStop { position: 0.6666; color: Qt.lighter(root.sapphire, 1.15) }
                                                            GradientStop { position: 0.8333; color: Qt.lighter(root.mauve, 1.15) }
                                                            GradientStop { position: 1.0000; color: Qt.lighter(root.blue, 1.2) }
                                                        }
                                                    }
                                                }
                                            }

                                            handle: Rectangle {
                                                x: singleProgBar.leftPadding + singleProgBar.visualPosition * (singleProgBar.availableWidth - width)
                                                y: singleProgBar.topPadding + (singleProgBar.availableHeight - height) / 2
                                                implicitWidth: root.s(18); implicitHeight: root.s(18)
                                                width: root.s(18); height: root.s(18); radius: root.s(9); color: root.text
                                                scale: singleProgBar.pressed ? 1.3 : 1.0
                                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text { text: (modelData && modelData.positionStr) || "00:00"; color: root.overlay2; font.family: "SF Mono"; font.bold: true; font.pixelSize: root.s(13) }
                                            Item { Layout.fillWidth: true }
                                            Text { text: (modelData && modelData.lengthStr) || "00:00"; color: root.overlay2; font.family: "SF Mono"; font.bold: true; font.pixelSize: root.s(13) }
                                        }
                                    }

                                    // MEDIA CONTROLS
                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: root.s(30)
                                        opacity: root.introControls
                                        transform: Translate { y: root.s(20) * (1 - root.introControls) }

                                        MouseArea {
                                            width: root.s(30); height: root.s(30); cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var safePlayer = (modelData && modelData.playerName) || "";
                                                root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh prev "" "" "${safePlayer}"`);
                                            }
                                            Text { anchors.centerIn: parent; text: ""; color: parent.pressed ? root.text : root.overlay2; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(24) }
                                        }
                                        MouseArea {
                                            id: singlePlayPauseBtn
                                            width: root.s(50); height: root.s(50); cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var safePlayer = (modelData && modelData.playerName) || "";
                                                root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh play-pause "" "" "${safePlayer}"`);
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: (modelData && modelData.status === "Playing") ? "" : ""
                                                color: parent.pressed ? root.pink : root.mauve
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: root.s(42)
                                                scale: parent.pressed ? 0.8 : 1.0
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                            }
                                        }
                                        MouseArea {
                                            width: root.s(30); height: root.s(30); cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var safePlayer = (modelData && modelData.playerName) || "";
                                                root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh next "" "" "${safePlayer}"`);
                                            }
                                            Text { anchors.centerIn: parent; text: ""; color: parent.pressed ? root.text : root.overlay2; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(24) }
                                        }
                                    }
                                }
                            }

                            // -------------------------------------------------------------
                            // MODE 2: STACKED COMPACT CARD (isCompact = true)
                            // -------------------------------------------------------------
                            Rectangle {
                                anchors.fill: parent
                                visible: cardRoot.isCompact
                                opacity: visible ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 250 } }
                                radius: root.s(14)
                                color: root.surface0
                                border.width: 1
                                border.color: (modelData && modelData.status === "Playing") ? Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.5) : root.surface1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: root.s(10)
                                    spacing: root.s(12)

                                    // Compact Cover Art
                                    Item {
                                        Layout.preferredWidth: root.s(88)
                                        Layout.preferredHeight: root.s(88)
                                        Layout.alignment: Qt.AlignVCenter

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: root.s(10)
                                            color: cardRoot.hasRealArt ? root.surface1 : Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.12)
                                            clip: true
                                            border.width: (modelData && modelData.status === "Playing") ? 1.5 : 1
                                            border.color: (modelData && modelData.status === "Playing") ? root.mauve : root.overlay0

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.getPlayerIcon(modelData ? modelData.source : "", modelData ? modelData.playerName : "")
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: root.s(36)
                                                color: (modelData && modelData.status === "Playing") ? root.mauve : root.subtext0
                                                opacity: (compactArtImg.status === Image.Ready && cardRoot.hasRealArt) ? 0.0 : 0.9
                                                Behavior on opacity { NumberAnimation { duration: 300 } }
                                            }

                                            Image {
                                                id: compactArtImg
                                                anchors.fill: parent
                                                source: cardRoot.hasRealArt ? ("file://" + modelData.artUrl) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                opacity: (status === Image.Ready && cardRoot.hasRealArt) ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 400 } }
                                            }
                                        }
                                    }

                                    // Compact Content Column
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: root.s(4)

                                        // Line 1: Title, Source badge, Device badge
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: root.s(8)

                                            Text {
                                                text: (modelData && modelData.title) ? modelData.title : "Not Playing"
                                                color: root.text
                                                font.family: "SF Pro Display"
                                                font.pixelSize: root.s(14)
                                                font.bold: true
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }

                                            // Source badge
                                            Rectangle {
                                                color: "#1AFFFFFF"
                                                radius: root.s(4)
                                                Layout.preferredHeight: root.s(20)
                                                Layout.preferredWidth: compactSourceRow.width + root.s(12)
                                                RowLayout {
                                                    id: compactSourceRow
                                                    anchors.centerIn: parent
                                                    spacing: root.s(4)
                                                    Text { text: root.getPlayerIcon(modelData ? modelData.source : "", modelData ? modelData.playerName : ""); color: root.mauve; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(12) }
                                                    Text { text: (modelData && modelData.source) ? modelData.source : "Player"; color: root.overlay2; font.family: "SF Pro Text"; font.pixelSize: root.s(11); font.bold: true }
                                                }
                                            }

                                            // Device sink badge
                                            Rectangle {
                                                color: "#1AFFFFFF"
                                                radius: root.s(4)
                                                Layout.preferredHeight: root.s(20)
                                                Layout.preferredWidth: compactDevRow.width + root.s(12)
                                                RowLayout {
                                                    id: compactDevRow
                                                    anchors.centerIn: parent
                                                    spacing: root.s(4)
                                                    Text { text: (modelData && modelData.deviceIcon) || "󰓃"; color: root.mauve; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(12) }
                                                    Text { text: (modelData && modelData.deviceName) || "Speaker"; color: root.overlay2; font.family: "SF Pro Text"; font.pixelSize: root.s(11); font.bold: true }
                                                }
                                            }
                                        }

                                        // Line 2: Artist & Controls
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: root.s(8)

                                            Text {
                                                text: (modelData && modelData.artist) ? modelData.artist : (modelData ? modelData.source : "")
                                                color: root.subtext0
                                                font.family: "SF Pro Text"
                                                font.pixelSize: root.s(12)
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }

                                            // Compact Controls
                                            RowLayout {
                                                spacing: root.s(12)

                                                MouseArea {
                                                    width: root.s(22); height: root.s(22); cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        var safePlayer = (modelData && modelData.playerName) || "";
                                                        root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh prev "" "" "${safePlayer}"`);
                                                    }
                                                    Text { anchors.centerIn: parent; text: ""; color: parent.pressed ? root.text : root.overlay2; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(16) }
                                                }

                                                MouseArea {
                                                    width: root.s(26); height: root.s(26); cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        var safePlayer = (modelData && modelData.playerName) || "";
                                                        root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh play-pause "" "" "${safePlayer}"`);
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: (modelData && modelData.status === "Playing") ? "" : ""
                                                        color: parent.pressed ? root.pink : root.mauve
                                                        font.family: "Iosevka Nerd Font"
                                                        font.pixelSize: root.s(24)
                                                        scale: parent.pressed ? 0.85 : 1.0
                                                        Behavior on scale { NumberAnimation { duration: 120 } }
                                                    }
                                                }

                                                MouseArea {
                                                    width: root.s(22); height: root.s(22); cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        var safePlayer = (modelData && modelData.playerName) || "";
                                                        root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh next "" "" "${safePlayer}"`);
                                                    }
                                                    Text { anchors.centerIn: parent; text: ""; color: parent.pressed ? root.text : root.overlay2; font.family: "Iosevka Nerd Font"; font.pixelSize: root.s(16) }
                                                }
                                            }
                                        }

                                        // Line 3: Scrubber slider and time string
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: root.s(12)

                                            Slider {
                                                id: compactProgBar
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: root.s(14)
                                                from: 0; to: 100
                                                property bool isSeekingThis: false

                                                value: isSeekingThis ? value : (Number(modelData && modelData.percent) || 0)

                                                Behavior on value {
                                                    enabled: !compactProgBar.pressed && !compactProgBar.isSeekingThis
                                                    NumberAnimation { duration: 300; easing.type: Easing.OutSine }
                                                }

                                                onPressedChanged: {
                                                    if (pressed) {
                                                        isSeekingThis = true;
                                                    } else {
                                                        isSeekingThis = false;
                                                        var safePlayer = (modelData && modelData.playerName) || "";
                                                        var safeLen = (modelData && modelData.length) || 0;
                                                        root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/player_control.sh seek ${value.toFixed(2)} ${safeLen} "${safePlayer}"`);
                                                    }
                                                }

                                                background: Item {
                                                    x: compactProgBar.leftPadding
                                                    y: compactProgBar.topPadding + (compactProgBar.availableHeight - root.s(6)) / 2
                                                    width: compactProgBar.availableWidth
                                                    height: root.s(6)

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: root.s(3)
                                                        color: Qt.rgba(root.surface0.r, root.surface0.g, root.surface0.b, 0.7)
                                                    }

                                                    Rectangle {
                                                        width: Math.max(0, Math.min(parent.width, parent.width * (compactProgBar.visualPosition)))
                                                        height: parent.height
                                                        radius: root.s(3)
                                                        color: root.mauve
                                                    }
                                                }

                                                handle: Rectangle {
                                                    x: compactProgBar.leftPadding + compactProgBar.visualPosition * (compactProgBar.availableWidth - width)
                                                    y: compactProgBar.topPadding + (compactProgBar.availableHeight - height) / 2
                                                    implicitWidth: root.s(10); implicitHeight: root.s(10)
                                                    width: root.s(10); height: root.s(10)
                                                    radius: root.s(5); color: root.text
                                                    scale: compactProgBar.pressed ? 1.3 : 1.0
                                                    Behavior on scale { NumberAnimation { duration: 120 } }
                                                }
                                            }

                                            Text {
                                                text: (modelData && modelData.timeStr) || "--:-- / --:--"
                                                color: root.overlay2
                                                font.family: "SF Mono"
                                                font.bold: true
                                                font.pixelSize: root.s(11)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

                // ==========================================
                // SEPARATOR
                // ==========================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(2)
                    Layout.topMargin: root.isMultiPlayer ? root.s(10) : root.s(16)
                    Layout.bottomMargin: root.isMultiPlayer ? root.s(12) : root.s(16)
                    color: "#1AFFFFFF"
                    radius: root.s(1)

                    opacity: root.introSeparator
                    transform: Translate { y: root.s(15) * (1 - root.introSeparator) }
                }

                // ==========================================
                // EQUALIZER
                // ==========================================
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(15)

                    // Header Row
                    RowLayout {
                        Layout.fillWidth: true
                        opacity: root.introEqHeader
                        transform: Translate { y: root.s(15) * (1 - root.introEqHeader) }

                        Text { text: "Equalizer"; color: root.mauve; font.family: "SF Pro Display"; font.pixelSize: root.s(16); font.bold: true; Layout.fillWidth: true }
                        
                        // Redesigned Apply Button
                        Rectangle {
                            Layout.preferredHeight: root.s(28)
                            Layout.preferredWidth: applyTxt.width + root.s(30)
                            radius: root.s(10)
                            color: root.eqData.pending ? root.mauve : root.surface1
                            border.color: root.eqData.pending ? root.mauve : root.surface2
                            border.width: 1
                            
                            Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }

                            layer.enabled: root.eqData.pending
                            layer.effect: MultiEffect {
                                shadowEnabled: true; shadowColor: root.mauve; shadowOpacity: 0.4; shadowBlur: 0.6
                            }

                            Text {
                                id: applyTxt
                                anchors.centerIn: parent
                                text: root.eqData.pending ? "Apply" : "Saved"
                                color: root.eqData.pending ? root.base : root.subtext0
                                font.family: "SF Pro Text"
                                font.pixelSize: root.s(12)
                                font.bold: true
                                Behavior on color { ColorAnimation { duration: 300 } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: root.eqData.pending ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (root.eqData.pending) {
                                        var temp = Object.assign({}, root.eqData);
                                        temp.pending = false;
                                        root.eqData = temp;
                                        
                                        // Blind the polling process to stop it from fetching old data
                                        root.lastEqUpdate = Date.now(); 
                                        
                                        root.triggerEqLightning();
                                        root.execCmd("$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh apply");
                                    }
                                }
                            }
                        }
                        Text { text: root.eqData.preset || "Flat"; color: root.subtext0; font.family: "SF Pro Text"; font.pixelSize: root.s(14); font.bold: true; Layout.leftMargin: root.s(15) }
                    }

                    // Eq Sliders Container with Canvas Lightning Overlay
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(180)

                        Row {
                            id: eqSliderRow
                            anchors.fill: parent
                            z: 1 // Ensures sliders (and their handles) render over the lightning

                            Repeater {
                                model: [
                                    {"idx": 1, "lbl": "31"}, {"idx": 2, "lbl": "63"}, {"idx": 3, "lbl": "125"},
                                    {"idx": 4, "lbl": "250"}, {"idx": 5, "lbl": "500"}, {"idx": 6, "lbl": "1k"},
                                    {"idx": 7, "lbl": "2k"}, {"idx": 8, "lbl": "4k"}, {"idx": 9, "lbl": "8k"},
                                    {"idx": 10, "lbl": "16k"}
                                ]
                                delegate: Item {
                                    id: sliderDelegate
                                    width: eqSliderRow.width / 10 
                                    height: eqSliderRow.height

                                    // --- ENHANCED SLIDER CASCADING ANIMATION ---
                                    opacity: root.introEqSliders
                                    transform: Translate {
                                        y: root.s(30) * (1 - root.introEqSliders) + (index * root.s(8) * (1 - root.introEqSliders))
                                    }

                                    // Mathematical evaluation mapping to the exact timeline of the strike
                                    property real dist: root.eqLightningProgress - (modelData.idx - 1)
                                    property real hitPulse: dist >= 0 && dist < 1.0 ? Math.sin((dist) * Math.PI) : 0.0
                                    
                                    // Massive Energy Pulses
                                    property real trackPulse: 0.0
                                    property real ringPulse: 0.0
                                    property real flashFade: 0.0
                                    property bool hasFired: false

                                    onDistChanged: {
                                        // Reset the fire lock when the animation sweeps past or starts over
                                        if (dist <= 0.05) {
                                            hasFired = false;
                                        } else if (dist > 0.4 && !hasFired) {
                                            // Trigger strictly once per bolt passing over
                                            hasFired = true;
                                            trackPulseAnim.restart();
                                            ringPulseAnim.restart();
                                            flashFadeAnim.restart();
                                        }
                                    }

                                    SequentialAnimation {
                                        id: trackPulseAnim
                                        // Animates the bolt perfectly down the track
                                        NumberAnimation { target: sliderDelegate; property: "trackPulse"; from: 0.0; to: 1.0; duration: 1000; easing.type: Easing.OutQuart }
                                    }
                                    SequentialAnimation {
                                        id: ringPulseAnim
                                        // Explodes outward creating a physical shockwave
                                        NumberAnimation { target: sliderDelegate; property: "ringPulse"; from: 1.0; to: 0.0; duration: 1500; easing.type: Easing.OutExpo }
                                    }
                                    SequentialAnimation {
                                        id: flashFadeAnim
                                        // Slowly cools the inner track gradient back to normal
                                        NumberAnimation { target: sliderDelegate; property: "flashFade"; from: 1.0; to: 0.0; duration: 1500; easing.type: Easing.OutSine }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: root.s(5)
                                        Slider {
                                            id: eqSlider
                                            Layout.fillHeight: true
                                            Layout.alignment: Qt.AlignHCenter
                                            orientation: Qt.Vertical
                                            from: -12; to: 12
                                            stepSize: 1

                                            Connections {
                                                target: root
                                                function onEqDataChanged() {
                                                    if (!eqSlider.pressed) {
                                                        if (root.eqData && root.eqData["b" + modelData.idx] !== undefined) {
                                                            var p = Number(root.eqData["b" + modelData.idx]);
                                                            if (!isNaN(p)) eqSlider.value = p;
                                                        }
                                                    }
                                                }
                                            }

                                            Behavior on value {
                                                enabled: !eqSlider.pressed
                                                NumberAnimation {
                                                    duration: 350
                                                    easing.type: Easing.OutQuart
                                                }
                                            }

                                            onPressedChanged: {
                                                if (!pressed) {
                                                    var temp = Object.assign({}, root.eqData);
                                                    temp["b" + modelData.idx] = Math.round(value);
                                                    temp.preset = "Custom";
                                                    temp.pending = true;
                                                    root.eqData = temp;
                                                    
                                                    // Set lock here too to protect individual slider tweaks
                                                    root.lastEqUpdate = Date.now();
                                                    
                                                    root.execCmd(`$HOME/.config/hypr/scripts/quickshell/music/equalizer.sh set_band ${modelData.idx} ${Math.round(value)}`);
                                                }
                                            }

                                            background: Rectangle {
                                                id: trackBg
                                                x: eqSlider.leftPadding + (eqSlider.availableWidth - width) / 2
                                                y: eqSlider.topPadding
                                                implicitWidth: root.s(10) 
                                                implicitHeight: root.s(150)
                                                width: root.s(10); height: eqSlider.availableHeight
                                                radius: root.s(4); 
                                                
                                                // Dynamic tint: surface0 with 70% opacity for a softer dark look
                                                color: Qt.rgba(root.surface0.r, root.surface0.g, root.surface0.b, 0.7)

                                                layer.enabled: true
                                                layer.effect: MultiEffect {
                                                    id: trackEffect
                                                    shadowEnabled: true
                                                    shadowColor: "#000000"
                                                    shadowOpacity: 0.9
                                                    shadowBlur: 0.5
                                                    shadowVerticalOffset: 1
                                                }

                                                // MASSIVE Outer Energy Shockwave Ring 
                                                Rectangle {
                                                    z: -1
                                                    anchors.centerIn: parent
                                                    width: parent.width + root.s(20) + sliderDelegate.ringPulse * root.s(40)
                                                    height: parent.height + root.s(20) + sliderDelegate.ringPulse * root.s(60)
                                                    radius: parent.radius + root.s(10) + sliderDelegate.ringPulse * root.s(20)
                                                    color: "transparent"
                                                    border.color: root.mauve
                                                    border.width: root.s(2) + sliderDelegate.ringPulse * root.s(4)
                                                    opacity: sliderDelegate.ringPulse * 0.8 * (1.0 - root.eqLightningFade)
                                                    
                                                    layer.enabled: true
                                                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 1.0 }
                                                }

                                                // The Track Fill Base (FIXED THE SQUARE CORNERS ISSUE)
                                                Item {
                                                    width: parent.width
                                                    height: (1 - eqSlider.visualPosition) * parent.height
                                                    y: eqSlider.visualPosition * parent.height
                                                    
                                                    layer.enabled: true
                                                    layer.effect: MultiEffect {
                                                        maskEnabled: true
                                                        maskSource: eqFillMask
                                                    }

                                                    Rectangle {
                                                        id: eqFillMask
                                                        anchors.fill: parent
                                                        radius: root.s(4)
                                                        visible: false
                                                        layer.enabled: true 
                                                    }

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        color: root.blue

                                                        // Track Override: Changes entire gradient of track
                                                        Rectangle {
                                                            anchors.fill: parent
                                                            opacity: sliderDelegate.flashFade
                                                            gradient: Gradient {
                                                                orientation: Gradient.Vertical
                                                                GradientStop { position: 0.0; color: root.mauve }
                                                                GradientStop { position: 0.5; color: root.blue }
                                                                GradientStop { position: 1.0; color: "transparent" }
                                                            }
                                                        }

                                                        // The Internal Charging Surge Bolt 
                                                        Rectangle {
                                                            width: parent.width
                                                            height: root.s(80) // Massive physical bolt
                                                            y: (sliderDelegate.trackPulse * (parent.height + height)) - height
                                                            opacity: Math.sin(sliderDelegate.trackPulse * Math.PI) * 2.0 * (1.0 - root.eqLightningFade)
                                                            
                                                            gradient: Gradient {
                                                                orientation: Gradient.Vertical
                                                                GradientStop { position: 0.0; color: "transparent" }
                                                                GradientStop { position: 0.2; color: root.blue }
                                                                GradientStop { position: 0.5; color: root.text } // Theme integrated bright center
                                                                GradientStop { position: 0.8; color: root.mauve }
                                                                GradientStop { position: 1.0; color: "transparent" }
                                                            }
                                                            
                                                            layer.enabled: true
                                                            layer.effect: MultiEffect {
                                                                shadowEnabled: true; shadowColor: root.blue; shadowBlur: 1.0; shadowOpacity: 1.0
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            handle: Rectangle {
                                                x: eqSlider.leftPadding + (eqSlider.availableWidth - width) / 2
                                                y: eqSlider.topPadding + eqSlider.visualPosition * (eqSlider.availableHeight - height)
                                                implicitWidth: root.s(18)
                                                implicitHeight: root.s(18)
                                                width: root.s(18); height: root.s(18)
                                                radius: root.s(9); color: root.text

                                                property var catColors: [root.mauve, root.pink, root.lavender, root.mauve, root.blue]

                                                // Core glow flare that cleanly fades out matching the canvas
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: parent.width + root.s(36) * sliderDelegate.hitPulse // Bigger bloom
                                                    height: width
                                                    radius: width / 2
                                                    color: parent.catColors[index % parent.catColors.length]
                                                    opacity: sliderDelegate.hitPulse * (1.0 - root.eqLightningFade)
                                                    layer.enabled: true
                                                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 1.0 }
                                                }

                                                // Pop the handle itself slightly as the beam passes
                                                scale: 1.0 + (sliderDelegate.hitPulse * 0.4 * (1.0 - root.eqLightningFade))
                                            }
                                        }
                                        Text {
                                            text: modelData.lbl
                                            color: root.overlay1
                                            font.family: "SF Pro Text"
                                            font.pixelSize: root.s(10)
                                            font.bold: true
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                    }
                                }
                            }
                        }

                        // --- THE FLUID CANVAS LIGHTNING (Optimized for Realism and multiple waves) ---
                        Canvas {
                            id: lightningCanvas
                            anchors.fill: parent
                            opacity: 1.0 - root.eqLightningFade
                            z: 0 // Draw securely behind the sliders

                            // Force hardware FBO backend instead of slow software rendering
                            renderTarget: Canvas.FramebufferObject 

                            // GPU Layer effect to provide bloom WITHOUT locking up the CPU via ctx.shadowBlur
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true
                                shadowColor: root.mauve
                                shadowBlur: 1.0 // 1.0 is max blur in MultiEffect
                                shadowOpacity: 0.6
                                shadowVerticalOffset: 0
                                shadowHorizontalOffset: 0
                            }

                            Timer {
                                interval: 16 // ~60fps for silky smooth arcs
                                running: root.eqLightningFade < 1.0 && root.eqLightningProgress > 0.0
                                repeat: true
                                onTriggered: lightningCanvas.requestPaint()
                            }

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);

                                if (root.eqLightningProgress <= 0.0 || root.eqLightningFade >= 1.0) return;

                                var time = Date.now() / 1000;
                                var maxIdx = root.eqLightningProgress; // 0 to 9

                                ctx.lineJoin = "round";
                                ctx.lineCap = "round";

                                // Step 1: Map the spatial coordinates of the 10 handles
                                var pts = [];
                                for (var i = 1; i <= 10; i++) {
                                    var val = root.eqData["b" + i] !== undefined ? Number(root.eqData["b" + i]) : 0;
                                    var norm = 1.0 - ((val + 12) / 24);
                                    
                                    // Py uses margins rough mapping to the handles visible track
                                    var py = root.s(10) + norm * (height - root.s(35)); 
                                    var px = (i - 0.5) * (width / 10);
                                    pts.push({ x: px, y: py });
                                }

                                // Step 2: Draw the multi-wave arcing structure
                                // Strand 0: Slow erratic mauve glow/wave
                                // Strand 1: Complex pink glow
                                // Strand 2: Crackling secondary core
                                // Strand 3: Hot white center core
                                for (var s = 0; s < 4; s++) { 
                                    ctx.beginPath();
                                    ctx.moveTo(pts[0].x, pts[0].y);

                                    for (var i = 0; i < pts.length - 1; i++) {
                                        if (i > maxIdx) break; // Stop drawing ahead of current progress

                                        var p1 = pts[i];
                                        var p2 = pts[i+1];

                                        var fraction = 1.0;
                                        if (maxIdx < i + 1) {
                                            fraction = maxIdx - i;
                                        }

                                        // Subdivision steps create the crackle noise
                                        var steps = s === 3 ? 6 : 8; // Ultra smooth subdivision, s=3 core has less subdiv for straighter look
                                        for (var j = 1; j <= steps; j++) {
                                            var t = j / steps;
                                            if (t > fraction) t = fraction;

                                            var cx = p1.x + (p2.x - p1.x) * t;
                                            var cy = p1.y + (p2.y - p1.y) * t;

                                            // Wave calculations: create distinct arcs and noise branching
                                            var envelope = Math.sin(t * Math.PI);

                                            // s=3 core noise (straightest) to s=0 outer glow noise (most waves)
                                            var noiseAmpX = s === 3 ? 1.0 : (4 - s) * 4; 
                                            var noiseAmpY = s === 3 ? 1.0 : (4 - s) * 5; 
                                            
                                            // Combine multiple frequencies for complex branching/crackle appearance
                                            // Glow strands (0, 1) also get a sweeping sine wave applied to create distinct separating waves
                                            var sepWaveX = (s < 2) ? Math.sin(time * 3 + i + j + s) * root.s(10) * envelope : 0;
                                            var sepWaveY = (s < 2) ? Math.cos(time * 2.5 + i - j - s) * root.s(15) * envelope : 0;

                                            // Primary erratic crackle noise using high frequency combined sine/cos
                                            var noiseX = Math.sin(time * (10+s) + i + j) * Math.cos(time * 8 - i + j) * noiseAmpX * envelope * (1 - root.eqLightningFade);
                                            var noiseY = Math.cos(time * (9-s) + i - j) * Math.sin(time * 7 + i - j) * noiseAmpY * envelope * (1 - root.eqLightningFade);

                                            ctx.lineTo(cx + sepWaveX + noiseX, cy + sepWaveY + noiseY);

                                            if (t === fraction) break;
                                        }
                                    }

                                    // Step 3: Theme and render each distinct strand
                                    if (s === 0) { // Massive Sweeping Outer Glow (Mauve)
                                        ctx.lineWidth = root.s(20);
                                        ctx.strokeStyle = root.mauve;
                                        ctx.globalAlpha = 0.2;
                                    } else if (s === 1) { // Medium Sweeping Wave (Pink)
                                        ctx.lineWidth = root.s(8);
                                        ctx.strokeStyle = root.pink;
                                        ctx.globalAlpha = 0.45;
                                    } else if (s === 2) { // Tight erratic core (Lavender)
                                        ctx.lineWidth = root.s(3.5);
                                        ctx.strokeStyle = root.lavender;
                                        ctx.globalAlpha = 0.85;
                                    } else if (s === 3) { // Pure white straight hot core - heavily transparent
                                        ctx.lineWidth = root.s(1.0);
                                        ctx.strokeStyle = "#ffffff";
                                        ctx.globalAlpha = 0.1;
                                    }

                                    ctx.stroke();
                                }
                            }
                        }
                    }

                    // Presets Grid
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(8)
                        
                        opacity: root.introPresets
                        transform: Translate { y: root.s(20) * (1 - root.introPresets) }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.s(10)
                            Repeater {
                                model: ["Flat", "Bass", "Treble", "Vocal"]
                                delegate: PresetButton { name: modelData }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.s(10)
                            Repeater {
                                model: ["Pop", "Rock", "Jazz", "Classic"]
                                delegate: PresetButton { name: modelData }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- HELPER COMPONENT FOR PRESETS ---
    component PresetButton : Rectangle {
        property string name: ""
        Layout.fillWidth: true
        Layout.preferredHeight: root.s(32)
        radius: root.s(8)
        
        property bool isActivePreset: root.eqData && root.eqData.preset === name
        property bool isHovered: hoverMa.containsMouse

        color: isActivePreset ? root.mauve : (isHovered ? root.surface1 : root.surface0)
        scale: isHovered && !isActivePreset ? 1.05 : 1.0

        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

        Text {
            anchors.centerIn: parent
            text: parent.name
            color: parent.isActivePreset ? root.base : (parent.isHovered ? root.text : root.subtext0)
            font.family: "SF Pro Text"
            font.pixelSize: root.s(12)
            font.bold: true
            Behavior on color { ColorAnimation { duration: 200 } }
        }

        MouseArea {
            id: hoverMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.applyPresetOptimistically(parent.name)
        }
    }
}
