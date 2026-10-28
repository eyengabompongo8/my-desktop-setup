import QtQuick
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: state
    visible: false

    Caching { id: paths }
    MatugenColors { id: mocha }

    property string activeWidget: ""
    property bool showHelpIcon: true
    property bool isRecording: false

    property bool updateAvailable: false
    property bool forceUpdateShow: false
    readonly property bool isUpdateVisible: updateAvailable || forceUpdateShow

    property int workspaceCount: 8

    property bool hasHwFeatures: false
    property bool hasHwBatteryThreshold: false
    property bool hasHwTurbo: false
    property bool isHwTurboOn: false

    property bool isDesktop: false
    property string ethStatus: "Ethernet"

    property bool isStartupReady: false
    Timer { interval: 10; running: true; onTriggered: state.isStartupReady = true }

    property bool startupCascadeFinished: false
    Timer { interval: 1000; running: true; onTriggered: state.startupCascadeFinished = true }

    property bool fastPollerLoaded: false
    property bool isDataReady: fastPollerLoaded
    Timer { interval: 600; running: true; onTriggered: state.isDataReady = true }

    property string timeStr: ""
    property string fullDateStr: ""
    property int typeInIndex: 0
    readonly property string dateStr: fullDateStr.substring(0, typeInIndex)

    property string weatherIcon: ""
    property string weatherTemp: "--°"
    property string weatherHex: mocha.yellow

    property string wifiStatus: "Off"
    property string wifiIcon: "󰤮"
    property string wifiSsid: ""

    property string btStatus: "Off"
    property string btIcon: "󰂲"
    property string btDevice: ""

    property string volPercent: "0%"
    property string volIcon: "󰕾"
    property bool isMuted: false

    property string batPercent: "100%"
    property string batIcon: "󰁹"
    property string batStatus: "Unknown"

    property alias workspacesModel: workspacesModel
    ListModel {
        id: workspacesModel
        property int activeIndex: 0
    }

    property var musicData: ({ "status": "Stopped", "title": "", "artUrl": "", "timeStr": "" })

    property string displayTitle: ""
    property string displayTime: ""
    property string displayArtUrl: ""

    onMusicDataChanged: {
        if (musicData && musicData.status !== "Stopped" && musicData.title !== "") {
            displayTitle = musicData.title;
            displayTime = musicData.timeStr;
            displayArtUrl = musicData.artUrl;
        }
    }

    readonly property bool isMediaActive: state.musicData.status !== "Stopped" && state.musicData.title !== ""
    readonly property bool isWifiOn: state.wifiStatus.toLowerCase() === "enabled" || state.wifiStatus.toLowerCase() === "on"
    readonly property bool isBtOn: state.btStatus.toLowerCase() === "enabled" || state.btStatus.toLowerCase() === "on"
    readonly property bool showEthernet: state.ethStatus === "Connected" || (state.isDesktop && !state.isWifiOn)

    readonly property bool isSoundActive: !state.isMuted && parseInt(state.volPercent) > 0
    readonly property int batCap: parseInt(state.batPercent) || 0
    readonly property bool isCharging: state.batStatus === "Charging" || state.batStatus === "Full"

    readonly property color batDynamicColor: {
        if (isCharging) return mocha.green;
        if (batCap <= 20) return mocha.red;
        return mocha.mauve;
    }

    function refreshMusic() {
        musicForceRefresh.running = false;
        musicForceRefresh.running = true;
    }

    Component.onCompleted: {
        console.log("runDir:", paths.runDir);
        console.log("manual path:", paths.runDir + "/workspaces");
        console.log("env test:", Quickshell.env("QS_RUN_WORKSPACES"));
        console.log("wsPath:", paths.getRunDir("workspaces"));
        SysData.subscribe();
    }

    Component.onDestruction: {
        SysData.unsubscribe();
    }

    Process {
        id: widgetPoller
        command: ["bash", "-c", "cat " + paths.runDir + "/current_widget 2>/dev/null || echo ''"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (state.activeWidget !== txt) state.activeWidget = txt;
            }
        }
    }

    Process {
        id: widgetWatcher
        command: ["bash", "-c", "while [ ! -f " + paths.runDir + "/current_widget ]; do sleep 1; done; inotifywait -qq -e modify,close_write " + paths.runDir + "/current_widget"]
        running: true
        onExited: {
            widgetPoller.running = false;
            widgetPoller.running = true;
            running = false;
            running = true;
        }
    }

    Process {
        id: recPoller
        command: ["bash", "-c", "if [ -s " + paths.getCacheDir("recording") + "/rec_pid ] && kill -0 $(cat " + paths.getCacheDir("recording") + "/rec_pid) 2>/dev/null; then echo '1'; else echo '0'; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                state.isRecording = (this.text.trim() === "1");
            }
        }
    }

    Process {
        id: recWatcher
        running: true
        command: ["bash", "-c", "inotifywait -qq -e create,delete,modify,close_write " + paths.getCacheDir("recording") + "/ 2>/dev/null || sleep 2"]
        onExited: {
            recPoller.running = false;
            recPoller.running = true;
            running = false;
            running = true;
        }
    }

    Process {
        id: updatePoller
        command: ["bash", "-c", "if [ -f " + paths.getCacheDir("updater") + "/update_pending ]; then echo '1'; else echo '0'; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                state.updateAvailable = (this.text.trim() === "1");
            }
        }
    }

    Process {
        id: updateWatcher
        running: true
        command: ["bash", "-c", "inotifywait -qq -e create,delete,close_write " + paths.getCacheDir("updater") + "/ 2>/dev/null || sleep 5"]
        onExited: {
            updatePoller.running = false;
            updatePoller.running = true;
            running = false;
            running = true;
        }
    }

    Process {
        id: settingsReader
        command: ["bash", "-c", "cat ~/.config/hypr/settings.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0 && this.text.trim() !== "{}") {
                        let parsed = JSON.parse(this.text);

                        if (parsed.topbarHelpIcon !== undefined && state.showHelpIcon !== parsed.topbarHelpIcon) {
                            state.showHelpIcon = parsed.topbarHelpIcon;
                        }

                        if (parsed.workspaceCount !== undefined && state.workspaceCount !== parsed.workspaceCount) {
                            state.workspaceCount = parsed.workspaceCount;
                            wsDaemon.running = false;
                            wsDaemon.running = true;
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: settingsWatcher
        command: ["bash", "-c", "while [ ! -f ~/.config/hypr/settings.json ]; do sleep 1; done; inotifywait -qq -e modify,close_write ~/.config/hypr/settings.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                settingsReader.running = false;
                settingsReader.running = true;

                settingsWatcher.running = false;
                settingsWatcher.running = true;
            }
        }
    }

    Process {
        id: chassisDetector
        running: true
        command: ["bash", "-c", "if ls /sys/class/power_supply/BAT* 1> /dev/null 2>&1; then echo 'laptop'; else echo 'desktop'; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                state.isDesktop = (this.text.trim() === "desktop");
            }
        }
    }

    Process {
        id: wsDaemon
        command: ["bash", "-c", "~/.config/hypr/scripts/workspaces.sh"]
        running: true
    }

    Process {
        id: wsReader
        running: true
        command: ["cat", paths.getRunDir("workspaces") + "/workspaces.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let newData = JSON.parse(txt);
                        let newIds = newData.map(function(d) { return d.id.toString(); });

                        // 1. Remove workspaces no longer present
                        for (let i = workspacesModel.count - 1; i >= 0; i--) {
                            let currentId = workspacesModel.get(i).wsId;
                            if (newIds.indexOf(currentId) === -1) {
                                workspacesModel.remove(i);
                            }
                        }

                        // 2. Insert missing workspaces at correct sorted positions and update states
                        let newActive = -1;
                        for (let i = 0; i < newData.length; i++) {
                            let item = newData[i];
                            let idStr = item.id.toString();
                            if (item.state === "active") newActive = i;

                            if (i >= workspacesModel.count || workspacesModel.get(i).wsId !== idStr) {
                                workspacesModel.insert(i, { "wsId": idStr, "wsState": item.state });
                            } else {
                                if (workspacesModel.get(i).wsState !== item.state) {
                                    workspacesModel.setProperty(i, "wsState", item.state);
                                }
                            }
                        }

                        if (newActive !== -1 && workspacesModel.activeIndex !== newActive) {
                            workspacesModel.activeIndex = newActive;
                        }

                    } catch(e) {}
                }
            }
        }
    }

    Process {
        id: wsWatcher
        running: true
        command: ["bash", "-c", "inotifywait -qq -e close_write,modify " + paths.getRunDir("workspaces") + "/workspaces.json"]
        onExited: {
            wsReader.running = false;
            wsReader.running = true;
            running = false;
            running = true;
        }
    }

    Process {
        id: musicForceRefresh
        running: true
        command: ["bash", "-c", "bash ~/.config/hypr/scripts/quickshell/music/music_info.sh | tee " + paths.getRunDir("music") + "/music_info.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try { state.musicData = JSON.parse(txt); } catch(e) {}
                }
            }
        }
    }

    Timer {
        interval: 1000
        running: state.musicData !== null && state.musicData.status === "Playing"
        repeat: true
        onTriggered: {
            if (!state.musicData || state.musicData.status !== "Playing") return;
            if (!state.musicData.timeStr || state.musicData.timeStr === "") return;

            let parts = state.musicData.timeStr.split(" / ");
            if (parts.length !== 2) return;

            let posParts = parts[0].split(":").map(Number);
            let lenParts = parts[1].split(":").map(Number);

            let posSecs = (posParts.length === 3)
                ? (posParts[0] * 3600 + posParts[1] * 60 + posParts[2])
                : (posParts[0] * 60 + posParts[1]);

            let lenSecs = (lenParts.length === 3)
                ? (lenParts[0] * 3600 + lenParts[1] * 60 + lenParts[2])
                : (lenParts[0] * 60 + lenParts[1]);

            if (isNaN(posSecs) || isNaN(lenSecs)) return;

            posSecs++;
            if (posSecs > lenSecs) posSecs = lenSecs;

            let newPosStr = "";
            if (posParts.length === 3) {
                let h = Math.floor(posSecs / 3600);
                let m = Math.floor((posSecs % 3600) / 60);
                let s = posSecs % 60;
                newPosStr = h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
            } else {
                let m = Math.floor(posSecs / 60);
                let s = posSecs % 60;
                newPosStr = (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
            }

            let newData = Object.assign({}, state.musicData);
            newData.timeStr = newPosStr + " / " + parts[1];
            newData.positionStr = newPosStr;
            if (lenSecs > 0) newData.percent = (posSecs / lenSecs) * 100;

            state.musicData = newData;
        }
    }

    Process {
        id: mprisWatcher
        running: true
        command: ["bash", "-c", "dbus-monitor --session \"type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',arg0='org.mpris.MediaPlayer2.Player'\" \"type='signal',interface='org.mpris.MediaPlayer2.Player',member='Seeked'\" 2>/dev/null | grep -m 1 'member=' > /dev/null || sleep 2"]
        onExited: {
            musicForceRefresh.running = false;
            musicForceRefresh.running = true;
            running = false;
            running = true;
        }
    }

    Timer {
        id: artRetryTimer
        interval: 500
        repeat: true
        running: state.displayArtUrl && state.displayArtUrl.indexOf("placeholder_blank.png") !== -1
        onTriggered: {
            musicForceRefresh.running = false;
            musicForceRefresh.running = true;
        }
    }

    Process {
        id: audioPoller; running: true
        command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/audio_fetch.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let data = JSON.parse(txt);
                        let newVol = data.volume.toString() + "%";
                        if (state.volPercent !== newVol) state.volPercent = newVol;
                        if (state.volIcon !== data.icon) state.volIcon = data.icon;
                        let newMuted = (data.is_muted === "true");
                        if (state.isMuted !== newMuted) state.isMuted = newMuted;
                    } catch(e) {}
                }
                audioWaiter.running = false;
                audioWaiter.running = true;
            }
        }
    }
    Process { id: audioWaiter; command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/audio_wait.sh"]; onExited: { audioPoller.running = false; audioPoller.running = true; } }

    Process {
        id: networkPoller; running: true
        command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/network_fetch.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let data = JSON.parse(txt);
                        if (state.wifiStatus !== data.status) state.wifiStatus = data.status;
                        if (state.wifiIcon !== data.icon) state.wifiIcon = data.icon;
                        if (state.wifiSsid !== data.ssid) state.wifiSsid = data.ssid;
                        if (state.ethStatus !== data.eth_status) state.ethStatus = data.eth_status;
                    } catch(e) {}
                }
                networkWaiter.running = false;
                networkWaiter.running = true;
            }
        }
    }
    Process { id: networkWaiter; command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/network_wait.sh"]; onExited: { networkPoller.running = false; networkPoller.running = true; } }

    Process {
        id: btPoller; running: true
        command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/bt_fetch.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let data = JSON.parse(txt);
                        if (state.btStatus !== data.status) state.btStatus = data.status;
                        if (state.btIcon !== data.icon) state.btIcon = data.icon;
                        if (state.btDevice !== data.connected) state.btDevice = data.connected;
                    } catch(e) {}
                }
                btWaiter.running = false;
                btWaiter.running = true;
            }
        }
    }
    Process { id: btWaiter; command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/bt_wait.sh"]; onExited: { btPoller.running = false; btPoller.running = true; } }

    Process {
        id: batteryPoller; running: true
        command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/battery_fetch.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let data = JSON.parse(txt);
                        let newBat = data.percent.toString() + "%";
                        if (state.batPercent !== newBat) state.batPercent = newBat;
                        if (state.batIcon !== data.icon) state.batIcon = data.icon;
                        if (state.batStatus !== data.status) state.batStatus = data.status;
                    } catch(e) {}
                }
                batteryWaiter.running = false;
                batteryWaiter.running = true;
            }
        }
    }
    Process { id: batteryWaiter; command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/battery_wait.sh"]; onExited: { batteryPoller.running = false; batteryPoller.running = true; } }

    Process {
        id: weatherPoller
        command: ["bash", "-c", `
            echo "$(~/.config/hypr/scripts/quickshell/calendar/weather.sh --current-icon)"
            echo "$(~/.config/hypr/scripts/quickshell/calendar/weather.sh --current-temp)"
            echo "$(~/.config/hypr/scripts/quickshell/calendar/weather.sh --current-hex)"
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = this.text.trim().split("\n");
                if (lines.length >= 3) {
                    state.weatherIcon = lines[0];
                    state.weatherTemp = lines[1];
                    state.weatherHex = lines[2] || mocha.yellow;
                }
            }
        }
    }
    Timer { interval: 150000; running: true; repeat: true; triggeredOnStart: true; onTriggered: { weatherPoller.running = false; weatherPoller.running = true; } }

    Process {
        id: hwPoller
        command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/hardware/hw_ctl.sh get 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0) {
                        let d = JSON.parse(this.text);
                        state.hasHwBatteryThreshold = !!d.hasBatteryThreshold;
                        state.hasHwTurbo = !!d.hasTurbo;
                        state.hasHwFeatures = (d.hasBatteryThreshold || d.hasTurbo);
                        state.isHwTurboOn = (d.turbo === "on");
                    }
                } catch(e) {}
            }
        }
    }
    Timer { interval: 5000; running: true; repeat: true; onTriggered: { hwPoller.running = false; hwPoller.running = true; } }

    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            let d = new Date();
            state.timeStr = Qt.formatDateTime(d, "HH:mm:ss");
            state.fullDateStr = Qt.formatDateTime(d, "dddd, MMMM dd");
            if (state.typeInIndex >= state.fullDateStr.length) {
                state.typeInIndex = state.fullDateStr.length;
            }
        }
    }

    Timer {
        id: typewriterTimer
        interval: 40
        running: state.isStartupReady && state.typeInIndex < state.fullDateStr.length
        repeat: true
        onTriggered: state.typeInIndex += 1
    }
}
