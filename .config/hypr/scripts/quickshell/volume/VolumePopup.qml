import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtCore
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: window
    focus: true

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    readonly property int activeListCount: {
        if (window.activeTab === "outputs") return outputsModel.count;
        if (window.activeTab === "inputs") return inputsModel.count;
        return appsModel.count;
    }

    readonly property real estimatedListHeight: {
        if (activeListCount === 0) return window.s(86);
        let gaps = Math.max(0, activeListCount - 1) * window.s(8);
        if (window.activeTab === "apps") {
            return activeListCount * window.s(88) + gaps;
        }
        return window.s(54) + Math.max(0, activeListCount - 1) * window.s(88) + gaps;
    }

    readonly property real targetMasterHeight: Math.min(window.s(680), window.s(276) + estimatedListHeight)

    // -------------------------------------------------------------------------
    // SHORTCUTS & AUDIO
    // -------------------------------------------------------------------------
    Shortcut {
        sequence: "Tab"
        onActivated: {
            if (window.activeTab === "outputs") window.activeTab = "inputs";
            else if (window.activeTab === "inputs") window.activeTab = "apps";
            else window.activeTab = "outputs";
        }
    }

    // -------------------------------------------------------------------------
    // COLORS (Dynamic Matugen Palette)
    // -------------------------------------------------------------------------
    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color overlay0: _theme.overlay0
    readonly property color overlay1: _theme.overlay1
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2

    readonly property color mauve: _theme.mauve
    readonly property color pink: _theme.pink
    readonly property color red: _theme.red
    readonly property color maroon: _theme.maroon
    readonly property color peach: _theme.peach
    readonly property color yellow: _theme.yellow
    readonly property color green: _theme.green
    readonly property color teal: _theme.teal
    readonly property color sapphire: _theme.sapphire
    readonly property color blue: _theme.blue

    // Crisp hairline borders & subtle card surfaces (matching BatteryPopup)
    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & CONFIG
    // -------------------------------------------------------------------------
    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/volume"

    property string activeTab: "outputs" // outputs, inputs, apps
    onActiveTabChanged: updateHeroData()

    readonly property color tabColor: {
        if (activeTab === "outputs") return window.blue;
        if (activeTab === "inputs") return window.mauve;
        return window.green;
    }
    readonly property color tabColorEnd: Qt.lighter(tabColor, 1.18)

    // Master Active State
    property string activeId: ""
    property string activeName: "No Device"
    property string activeDesc: ""
    property int activeVol: 0
    property bool activeMute: false
    property string activeIcon: "󰓃"

    // Models
    ListModel { id: outputsModel }
    ListModel { id: inputsModel }
    ListModel { id: appsModel }

    property var draggingNodes: ({})
    property bool draggingMaster: false
    Timer {
        id: syncDelay
        interval: 600
        onTriggered: {
            window.draggingNodes = ({});
            window.draggingMaster = false;
        }
    }

    // -------------------------------------------------------------------------
    // CACHING & DATA LOGIC
    // -------------------------------------------------------------------------
    Settings {
        id: cache
        property string lastAudioJson: ""
    }

    Component.onCompleted: {
        if (cache.lastAudioJson !== "") processAudioJson(cache.lastAudioJson);
    }

    function processAudioJson(textData) {
        if (!textData) return;
        try {
            let data = JSON.parse(textData);
            syncModel(outputsModel, data.outputs || []);
            syncModel(inputsModel, data.inputs || []);
            syncModel(appsModel, data.apps || []);
            updateHeroData();
        } catch (e) {}
    }

    function updateHeroData() {
        let targetModel = (window.activeTab === "inputs") ? inputsModel : outputsModel;

        let foundDefault = false;
        for (let i = 0; i < targetModel.count; i++) {
            let d = targetModel.get(i);
            if (d.is_default) {
                window.activeId = d.id;
                window.activeName = d.description;
                window.activeDesc = d.name;
                window.activeIcon = d.icon;
                if (!window.draggingMaster) {
                    window.activeVol = d.volume;
                    window.activeMute = d.mute;
                }
                foundDefault = true;
                break;
            }
        }

        if (!foundDefault && targetModel.count > 0) {
            let d = targetModel.get(0);
            window.activeId = d.id;
            window.activeName = d.description;
            window.activeDesc = d.name;
            window.activeIcon = d.icon;
            if (!window.draggingMaster) {
                window.activeVol = d.volume;
                window.activeMute = d.mute;
            }
        }
    }

    function syncModel(listModel, dataArray) {
        for (let i = listModel.count - 1; i >= 0; i--) {
            let id = listModel.get(i).id;
            let found = false;
            for (let j = 0; j < dataArray.length; j++) {
                if (id === dataArray[j].id) { found = true; break; }
            }
            if (!found) listModel.remove(i);
        }

        for (let i = 0; i < dataArray.length; i++) {
            let d = dataArray[i];
            let foundIdx = -1;
            for (let j = i; j < listModel.count; j++) {
                if (listModel.get(j).id === d.id) { foundIdx = j; break; }
            }

            let obj = {
                id: d.id, name: d.name, description: d.description,
                volume: d.volume, mute: d.mute, is_default: d.is_default, icon: d.icon
            };

            if (foundIdx === -1) {
                listModel.insert(i, obj);
            } else {
                if (foundIdx !== i) listModel.move(foundIdx, i, 1);
                for (let key in obj) {
                    if (key === "volume" && window.draggingNodes[obj.id]) continue;
                    if (listModel.get(i)[key] !== obj[key]) {
                        listModel.setProperty(i, key, obj[key]);
                    }
                }
            }
        }
    }

    Process {
        id: audioPoller
        command: ["python3", window.scriptsDir + "/get_audio_state.py"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                cache.lastAudioJson = this.text.trim();
                processAudioJson(cache.lastAudioJson);
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: audioPoller.running = true
    }

    // --- CRISP ENTRANCE ---
    property real introProgress: 0
    NumberAnimation {
        running: true
        target: window
        property: "introProgress"
        from: 0
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
    }

    // -------------------------------------------------------------------------
    // UI LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: window.introProgress
        transform: Translate { y: window.s(8) * (1.0 - window.introProgress) }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: window.s(14)
            spacing: window.s(10)

            // =================================================================
            // 1. MASTER AUDIO HERO CARD
            // =================================================================
            Rectangle {
                id: masterCard
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(110)
                Layout.maximumHeight: window.s(110)
                radius: window.s(12)
                color: window.cardBg
                border.width: 1
                border.color: window.activeMute ? Qt.alpha(window.red, 0.5) : window.hairline
                clip: true
                Behavior on border.color { ColorAnimation { duration: 220 } }

                // Top Accent Hairline (inset inside rounded corners)
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: parent.radius
                    anchors.rightMargin: parent.radius
                    height: window.s(2)
                    radius: height / 2
                    opacity: 0.85
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop {
                            position: 0.15
                            color: window.activeMute ? window.red : window.tabColor
                            Behavior on color { ColorAnimation { duration: 260 } }
                        }
                        GradientStop {
                            position: 0.85
                            color: Qt.alpha(window.activeMute ? window.maroon : window.tabColorEnd, 0.45)
                            Behavior on color { ColorAnimation { duration: 260 } }
                        }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(14)
                    anchors.rightMargin: window.s(14)
                    anchors.topMargin: window.s(13)
                    anchors.bottomMargin: window.s(12)
                    spacing: window.s(12)

                    // Top Row: Mute Icon Button + Active Device Info + Volume Readout
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: window.s(12)

                        // Interactive Mute Toggle Tile
                        Rectangle {
                            Layout.preferredWidth: window.s(40)
                            Layout.preferredHeight: window.s(40)
                            radius: window.s(10)
                            color: window.activeMute
                                ? Qt.alpha(window.red, masterMuteMa.containsMouse ? 0.28 : 0.18)
                                : Qt.alpha(window.tabColor, masterMuteMa.containsMouse ? 0.24 : 0.14)
                            border.width: 1
                            border.color: window.activeMute
                                ? Qt.alpha(window.red, 0.55)
                                : Qt.alpha(window.tabColor, masterMuteMa.containsMouse ? 0.55 : 0.30)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            scale: masterMuteMa.pressed ? 0.94 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(18)
                                color: window.activeMute ? window.red : window.tabColor
                                Behavior on color { ColorAnimation { duration: 180 } }
                                text: {
                                    if (window.activeTab === "inputs") {
                                        return window.activeMute ? "󰍭" : "󰍬";
                                    }
                                    if (window.activeMute || window.activeVol === 0) return "󰖁";
                                    if (window.activeVol > 50) return "󰕾";
                                    return "󰖀";
                                }
                            }

                            MouseArea {
                                id: masterMuteMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    let type = window.activeTab === "inputs" ? "source" : "sink";
                                    Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "toggle-mute", type, "@DEFAULT@"]);
                                    audioPoller.running = true;
                                }
                            }
                        }

                        // Active Device Title + Subtitle
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: window.s(2)

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: "SF Pro Display"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(15)
                                color: window.text
                                text: window.activeName
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: "SF Pro Text"
                                font.pixelSize: window.s(11)
                                color: window.subtext0
                                text: window.activeTab === "apps" ? "Master Output Volume" : window.activeDesc
                            }
                        }

                        // Large Crisp Readout
                        ColumnLayout {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            spacing: window.s(1)

                            Text {
                                Layout.alignment: Qt.AlignRight
                                font.family: "SF Pro Display"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(24)
                                color: window.activeMute ? window.red : window.text
                                Behavior on color { ColorAnimation { duration: 180 } }
                                text: window.activeMute ? "MUTE" : (window.activeVol + "%")
                            }

                            Text {
                                Layout.alignment: Qt.AlignRight
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(9)
                                font.letterSpacing: window.s(0.8)
                                color: window.subtext0
                                text: window.activeTab === "inputs" ? "MASTER IN" : "MASTER OUT"
                            }
                        }
                    }

                    // Bottom Row: Precision Master Slider
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(22)

                        Timer {
                            id: masterCmdThrottle
                            interval: 50
                            property int targetPct: -1
                            onTriggered: {
                                if (targetPct >= 0) {
                                    let type = window.activeTab === "inputs" ? "source" : "sink";
                                    if (targetPct > 0 && window.activeMute) {
                                        Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "toggle-mute", type, "@DEFAULT@"]);
                                    }
                                    Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "set-volume", type, "@DEFAULT@", targetPct]);
                                    targetPct = -1;
                                }
                            }
                        }

                        // Recessed Pill Track
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: masterSliderMa.containsMouse || window.draggingMaster ? window.s(9) : window.s(8)
                            radius: height / 2
                            color: Qt.alpha(window.crust, 0.55)
                            border.width: 1
                            border.color: Qt.alpha(window.text, 0.10)
                            Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Rectangle {
                                property real pct: Math.min(100, Math.max(0, window.activeVol))
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                height: parent.height
                                width: pct > 0 ? Math.max(height, parent.width * (pct / 100)) : 0
                                radius: parent.radius
                                opacity: window.activeMute ? 0.40 : 1.0
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Behavior on width { enabled: !window.draggingMaster; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0.0
                                        color: window.activeMute ? window.overlay0 : window.tabColor
                                        Behavior on color { ColorAnimation { duration: 240 } }
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: window.activeMute ? window.overlay1 : Qt.lighter(window.tabColorEnd, 1.12)
                                        Behavior on color { ColorAnimation { duration: 240 } }
                                    }
                                }
                            }
                        }

                        // Precision Thumb
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, (parent.width * (Math.min(100, window.activeVol) / 100)) - (width / 2)))
                            width: masterSliderMa.containsMouse || window.draggingMaster ? window.s(15) : window.s(13)
                            height: width
                            radius: width / 2
                            color: window.activeMute ? window.overlay0 : window.text
                            border.width: window.s(2)
                            border.color: window.crust
                            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on x { enabled: !window.draggingMaster; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: masterSliderMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: (mouse) => { syncDelay.stop(); window.draggingMaster = true; updateVol(mouse.x); }
                            onPositionChanged: (mouse) => { if (pressed) updateVol(mouse.x); }
                            onReleased: { syncDelay.restart(); audioPoller.running = true; }

                            function updateVol(mx) {
                                let pct = Math.max(0, Math.min(100, Math.round((mx / width) * 100)));
                                window.activeVol = pct;
                                masterCmdThrottle.targetPct = pct;
                                if (!masterCmdThrottle.running) masterCmdThrottle.start();
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 2. SEGMENTED TAB SWITCHER
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(38)
                Layout.maximumHeight: window.s(38)
                radius: window.s(10)
                color: window.cardBg
                border.width: 1
                border.color: window.hairline

                // Sliding Active Pill
                Rectangle {
                    property real inset: window.s(3)
                    width: (parent.width - (inset * 2)) / 3
                    height: parent.height - (inset * 2)
                    y: inset
                    radius: window.s(7)
                    x: {
                        if (window.activeTab === "outputs") return inset;
                        if (window.activeTab === "inputs") return inset + width;
                        return inset + (width * 2);
                    }
                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: window.tabColor; Behavior on color { ColorAnimation { duration: 240 } } }
                        GradientStop { position: 1.0; color: window.tabColorEnd; Behavior on color { ColorAnimation { duration: 240 } } }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: window.s(3)
                    spacing: 0

                    Repeater {
                        model: ListModel {
                            ListElement { tabId: "outputs"; icon: "󰓃"; label: "Outputs" }
                            ListElement { tabId: "inputs"; icon: "󰍬"; label: "Inputs" }
                            ListElement { tabId: "apps"; icon: "󰎆"; label: "Streams" }
                        }

                        delegate: Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool isActive: window.activeTab === tabId

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: window.s(6)

                                Text {
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(14)
                                    color: isActive ? window.crust : (tabMa.containsMouse ? window.text : window.subtext0)
                                    text: icon
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }

                                Text {
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(12)
                                    color: isActive ? window.crust : (tabMa.containsMouse ? window.text : window.subtext0)
                                    text: label
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }
                            }

                            MouseArea {
                                id: tabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    if (window.activeTab !== tabId) {
                                        window.activeTab = tabId;
                                    }
                                }
                                onClicked: window.activeTab = tabId
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3. SOUND EFFECTS (SFX) CONTROL BAR
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(44)
                Layout.maximumHeight: window.s(44)
                radius: window.s(10)
                color: window.cardBg
                border.width: 1
                border.color: window.hairline

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(10)
                    anchors.rightMargin: window.s(12)
                    spacing: window.s(10)

                    // Mute/Unmute Toggle Button
                    Rectangle {
                        Layout.preferredWidth: window.s(28)
                        Layout.preferredHeight: window.s(28)
                        radius: window.s(7)
                        color: SoundService.enabled
                            ? Qt.alpha(window.tabColor, sfxBtnMa.containsMouse ? 0.26 : 0.16)
                            : (sfxBtnMa.containsMouse ? window.cardBgHover : Qt.alpha(window.text, 0.06))
                        border.width: 1
                        border.color: SoundService.enabled ? Qt.alpha(window.tabColor, 0.35) : window.hairline
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(14)
                            color: SoundService.enabled ? window.tabColor : window.overlay0
                            text: SoundService.enabled ? "󰓎" : "󰖁"
                        }

                        MouseArea {
                            id: sfxBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SoundService.setEnabled(!SoundService.enabled);
                                if (SoundService.enabled) SoundService.playToggle();
                            }
                        }
                    }

                    // Label
                    ColumnLayout {
                        spacing: 0
                        Text {
                            font.family: "SF Pro Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(12)
                            color: window.text
                            text: "UI Sounds"
                        }
                        Text {
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(9)
                            color: window.subtext0
                            text: SoundService.enabled ? "Feedback active" : "Muted"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // SFX Precision Slider
                    Item {
                        Layout.preferredWidth: window.s(96)
                        Layout.preferredHeight: window.s(22)
                        opacity: SoundService.enabled ? 1.0 : 0.45

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: sfxSliderMa.containsMouse ? window.s(8) : window.s(7)
                            radius: height / 2
                            color: Qt.alpha(window.crust, 0.55)
                            border.width: 1
                            border.color: Qt.alpha(window.text, 0.10)
                            Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                height: parent.height
                                width: SoundService.volume > 0 ? Math.max(height, parent.width * SoundService.volume) : 0
                                radius: parent.radius

                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: SoundService.enabled ? window.tabColor : window.overlay0 }
                                    GradientStop { position: 1.0; color: SoundService.enabled ? Qt.lighter(window.tabColorEnd, 1.12) : window.overlay1 }
                                }
                            }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, (parent.width * SoundService.volume) - (width / 2)))
                            width: sfxSliderMa.containsMouse ? window.s(14) : window.s(12)
                            height: width
                            radius: width / 2
                            color: SoundService.enabled ? window.text : window.overlay0
                            border.width: window.s(2)
                            border.color: window.crust
                            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: sfxSliderMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: SoundService.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPressed: (mouse) => updateSfxVol(mouse.x)
                            onPositionChanged: (mouse) => { if (pressed) updateSfxVol(mouse.x); }
                            onReleased: {
                                if (SoundService.enabled) SoundService.playVolume();
                            }

                            function updateSfxVol(mx) {
                                if (!SoundService.enabled) return;
                                let pct = Math.max(0.0, Math.min(1.0, mx / width));
                                SoundService.setVolume(pct);
                            }
                        }
                    }

                    // Percentage Text
                    Text {
                        Layout.preferredWidth: window.s(34)
                        font.family: "SF Mono"
                        font.weight: Font.DemiBold
                        font.pixelSize: window.s(11)
                        color: SoundService.enabled ? window.subtext0 : window.overlay0
                        text: SoundService.enabled ? (Math.round(SoundService.volume * 100) + "%") : "OFF"
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            // =================================================================
            // 4. SECTION HEADER
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.leftMargin: window.s(2)
                Layout.rightMargin: window.s(2)
                spacing: window.s(6)

                Text {
                    font.family: "SF Pro Text"
                    font.weight: Font.DemiBold
                    font.pixelSize: window.s(9)
                    font.letterSpacing: window.s(1.0)
                    color: window.subtext0
                    text: {
                        if (window.activeTab === "outputs") return "OUTPUT DEVICES";
                        if (window.activeTab === "inputs") return "INPUT DEVICES";
                        return "ACTIVE STREAMS";
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    font.family: "SF Mono"
                    font.weight: Font.DemiBold
                    font.pixelSize: window.s(10)
                    color: window.overlay1
                    text: contentList.count.toString()
                }
            }

            // =================================================================
            // 5. DEVICE / STREAM LIST VIEW
            // =================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: contentList
                    anchors.fill: parent
                    spacing: window.s(8)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    add: Transition {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                    }
                    displaced: Transition {
                        NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
                    }

                    model: {
                        if (window.activeTab === "outputs") return outputsModel;
                        if (window.activeTab === "inputs") return inputsModel;
                        return appsModel;
                    }

                    // Empty State
                    Item {
                        width: contentList.width
                        height: contentList.height
                        visible: contentList.count === 0

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: window.s(8)
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(26)
                                color: window.overlay0
                                text: "󰖁"
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                font.family: "SF Pro Text"
                                font.weight: Font.Medium
                                font.pixelSize: window.s(12)
                                color: window.subtext0
                                text: window.activeTab === "apps" ? "No active audio streams" : "No devices found"
                            }
                        }
                    }

                    delegate: Rectangle {
                        id: delegateRoot
                        width: contentList.width

                        property bool isActiveNode: model.is_default && window.activeTab !== "apps"
                        height: isActiveNode ? window.s(54) : window.s(88)
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        radius: window.s(11)
                        clip: true

                        property bool isHovered: cardMa.containsMouse && !isActiveNode

                        color: isActiveNode
                            ? Qt.alpha(window.tabColor, 0.14)
                            : (isHovered ? window.cardBgHover : window.cardBg)
                        border.width: 1
                        border.color: isActiveNode
                            ? Qt.alpha(window.tabColor, 0.55)
                            : (isHovered ? window.hairlineStrong : window.hairline)
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        // Crisp left indicator bar on active default device
                        Rectangle {
                            visible: delegateRoot.isActiveNode
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: window.s(10)
                            anchors.bottomMargin: window.s(10)
                            width: window.s(3)
                            radius: window.s(2)
                            color: window.tabColor
                        }

                        // Full card click to set default device
                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: window.activeTab !== "apps"
                            cursorShape: window.activeTab !== "apps" && !delegateRoot.isActiveNode ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (window.activeTab !== "apps" && !model.is_default) {
                                    let type = window.activeTab === "outputs" ? "sink" : "source";
                                    Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "set-default", type, model.name]);
                                    audioPoller.running = true;
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: window.s(13)
                            anchors.rightMargin: window.s(13)
                            anchors.topMargin: window.s(9)
                            anchors.bottomMargin: window.s(9)
                            spacing: window.s(8)

                            // Top Row: Icon + Device/App Name + Active Badge
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: window.s(10)

                                Rectangle {
                                    Layout.preferredWidth: window.s(30)
                                    Layout.preferredHeight: window.s(30)
                                    radius: window.s(8)
                                    color: delegateRoot.isActiveNode
                                        ? Qt.alpha(window.tabColor, 0.22)
                                        : Qt.alpha(window.text, 0.06)

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(15)
                                        color: delegateRoot.isActiveNode ? window.tabColor : window.subtext0
                                        text: {
                                            if (window.activeTab === "inputs") return "󰍬";
                                            if (window.activeTab === "apps") return "󰎆";
                                            let desc = (model.description || "").toLowerCase();
                                            if (desc.indexOf("headset") !== -1 || desc.indexOf("headphones") !== -1) return "󰋎";
                                            return "󰓃";
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: window.s(1)

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        font.family: "SF Pro Text"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: window.s(13)
                                        color: window.text
                                        text: model.description
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        font.family: "SF Pro Text"
                                        font.pixelSize: window.s(10)
                                        color: window.subtext0
                                        text: delegateRoot.isActiveNode ? "Active Default" : model.name
                                    }
                                }

                                // Active micro-badge
                                Rectangle {
                                    visible: delegateRoot.isActiveNode
                                    Layout.preferredHeight: window.s(20)
                                    Layout.preferredWidth: activeBadgeTxt.implicitWidth + window.s(12)
                                    radius: window.s(5)
                                    color: window.tabColor

                                    Text {
                                        id: activeBadgeTxt
                                        anchors.centerIn: parent
                                        text: "ACTIVE"
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(8)
                                        font.letterSpacing: window.s(0.6)
                                        color: window.crust
                                    }
                                }
                            }

                            // Bottom Row: Mute + Recessed Slider + Readout (hidden on active default node)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: window.s(26)
                                spacing: window.s(10)
                                visible: !delegateRoot.isActiveNode

                                Rectangle {
                                    Layout.preferredWidth: window.s(26)
                                    Layout.preferredHeight: window.s(26)
                                    radius: window.s(7)
                                    color: muteMa.containsMouse ? Qt.alpha(window.tabColor, 0.16) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(15)
                                        color: model.mute ? window.overlay0 : window.subtext0
                                        text: model.mute || model.volume === 0 ? "󰖁" : (model.volume > 50 ? "󰕾" : "󰖀")
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }

                                    MouseArea {
                                        id: muteMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            let type = "sink";
                                            if (window.activeTab === "inputs") type = "source";
                                            if (window.activeTab === "apps") type = "sink-input";
                                            Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "toggle-mute", type, model.id]);
                                            audioPoller.running = true;
                                        }
                                    }
                                }

                                // Local Recessed Slider
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: window.s(22)

                                    Timer {
                                        id: volCmdThrottle
                                        interval: 50
                                        property int targetPct: -1
                                        onTriggered: {
                                            if (targetPct >= 0) {
                                                let type = "sink";
                                                if (window.activeTab === "inputs") type = "source";
                                                if (window.activeTab === "apps") type = "sink-input";

                                                if (targetPct > 0 && model.mute) {
                                                    Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "toggle-mute", type, model.id]);
                                                }
                                                Quickshell.execDetached(["bash", window.scriptsDir + "/audio_control.sh", "set-volume", type, model.id, targetPct]);
                                                targetPct = -1;
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: volSliderMa.containsMouse ? window.s(8) : window.s(7)
                                        radius: height / 2
                                        color: Qt.alpha(window.crust, 0.55)
                                        border.width: 1
                                        border.color: Qt.alpha(window.text, 0.10)
                                        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                        Rectangle {
                                            property real pct: Math.min(100, Math.max(0, model.volume))
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: parent.height
                                            width: pct > 0 ? Math.max(height, parent.width * (pct / 100)) : 0
                                            radius: parent.radius
                                            opacity: model.mute ? 0.35 : 0.90
                                            Behavior on opacity { NumberAnimation { duration: 160 } }
                                            Behavior on width { enabled: !window.draggingNodes[model.id]; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0; color: model.mute ? window.overlay0 : window.tabColor }
                                                GradientStop { position: 1.0; color: model.mute ? window.overlay1 : Qt.lighter(window.tabColorEnd, 1.12) }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - width, (parent.width * (Math.min(100, model.volume) / 100)) - (width / 2)))
                                        width: volSliderMa.containsMouse ? window.s(13) : window.s(11)
                                        height: width
                                        radius: width / 2
                                        color: model.mute ? window.overlay0 : window.text
                                        border.width: window.s(2)
                                        border.color: window.crust
                                        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                        Behavior on x { enabled: !window.draggingNodes[model.id]; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        id: volSliderMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: (mouse) => { syncDelay.stop(); window.draggingNodes[model.id] = true; updateVol(mouse.x); }
                                        onPositionChanged: (mouse) => { if (pressed) updateVol(mouse.x); }
                                        onReleased: { syncDelay.restart(); audioPoller.running = true; }

                                        function updateVol(mx) {
                                            let pct = Math.max(0, Math.min(100, Math.round((mx / width) * 100)));
                                            let targetList = window.activeTab === "outputs" ? outputsModel : (window.activeTab === "inputs" ? inputsModel : appsModel);
                                            for (let i = 0; i < targetList.count; i++) {
                                                if (targetList.get(i).id === model.id) {
                                                    targetList.setProperty(i, "volume", pct);
                                                    break;
                                                }
                                            }
                                            volCmdThrottle.targetPct = pct;
                                            if (!volCmdThrottle.running) volCmdThrottle.start();
                                        }
                                    }
                                }

                                Text {
                                    Layout.preferredWidth: window.s(36)
                                    font.family: "SF Mono"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: window.s(11)
                                    color: model.mute ? window.overlay0 : window.subtext0
                                    text: model.mute ? "MUTE" : (model.volume + "%")
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
