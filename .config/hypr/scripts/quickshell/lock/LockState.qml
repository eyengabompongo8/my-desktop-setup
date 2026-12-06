import QtQuick
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: state
    visible: false

    Caching { id: paths }

    property string staticWallpaperPath: "file://" + paths.getCacheDir("wallpaper_picker") + "/current_wallpaper.png"
    property string videoWallpaperPath: ""

    property string batPct: "100"
    property string batStatus: "AC"
    property string batTime: ""
    property string currentUser: "User"
    property string faceIconPath: ""
    property string kbLayout: "US"
    property string weatherIcon: ""
    property string weatherTemp: "--°C"

    property string wifiStatus: "disabled"
    property string wifiIcon: "󰤮"
    property string wifiSsid: ""
    property string ethStatus: "Disconnected"

    property string btStatus: "off"
    property string btIcon: "󰂲"
    property string btDevice: "Off"

    property var musicData: ({ "status": "Stopped", "title": "", "artist": "", "artUrl": "", "timeStr": "", "percent": 0, "lengthStr": "", "positionStr": "" })
    property bool isMediaActive: state.musicData !== null && state.musicData.status !== "Stopped" && state.musicData.title !== ""
    property bool isDesktop: false

    function refreshMusic() {
        musicForceRefresh.running = false;
        musicForceRefresh.running = true;
    }

    Component.onCompleted: {
        SysData.subscribe();
    }

    Component.onDestruction: {
        SysData.unsubscribe();
    }

    Process {
        id: videoDetector
        running: true
        command: [
            "bash",
            "-c",
            "VID=$(ps -eo args= | awk '/^mpvpaper[[:space:]]/ {print $NF; exit}'); " +
            "if [ -n \"$VID\" ] && [ -f \"$VID\" ]; then echo -n \"$VID\"; " +
            "elif [ -f \"" + paths.getCacheDir("wallpaper_picker") + "/current_wallpaper_video\" ]; then " +
            "  VID=$(cat \"" + paths.getCacheDir("wallpaper_picker") + "/current_wallpaper_video\"); " +
            "  [ -f \"$VID\" ] && echo -n \"$VID\"; " +
            "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = this.text.trim();
                if (p !== "") {
                    state.videoWallpaperPath = p.startsWith("file://") ? p : "file://" + p;
                } else {
                    state.videoWallpaperPath = "";
                }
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
        id: userPoller
        command: [
            "bash",
            "-c",
            "USER_VAR=$(whoami); ICON_PATH=\"\"; if [ -f ~/.face.icon ]; then ICON_PATH=$(readlink -f ~/.face.icon); elif [ -f ~/.face ]; then ICON_PATH=$(readlink -f ~/.face); fi; echo -n \"$USER_VAR|$ICON_PATH\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let parts = this.text.trim().split("|");
                if (parts.length > 0 && parts[0] !== "") state.currentUser = parts[0];
                if (parts.length > 1 && parts[1].trim() !== "") {
                    let path = parts[1].trim();
                    state.faceIconPath = path.startsWith("file://") ? path : "file://" + path;
                }
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: kbPoller
        command: ["bash", "-c", "hyprctl devices -j | jq -r '.keyboards[] | select(.main == true) | .active_keymap' | head -n1 | cut -c1-2 | tr '[:lower:]' '[:upper:]'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let layout = this.text.trim();
                if (layout !== "" && layout !== "null") {
                    state.kbLayout = layout;
                }
            }
        }
    }
    Timer { interval: 150; running: true; repeat: true; triggeredOnStart: true; onTriggered: kbPoller.running = true }

    Process {
        id: batPoller
        running: !state.isDesktop
        command: [
            "bash", "-c",
            "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 || echo '100'; " +
            "cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n1 || echo 'AC'; " +
            "python3 -c \"import glob; f=lambda p: int(open(glob.glob(p)[0]).read().strip()) if glob.glob(p) else 0; s=lambda p: open(glob.glob(p)[0]).read().strip() if glob.glob(p) else ''; cn=f('/sys/class/power_supply/BAT*/charge_now') or f('/sys/class/power_supply/BAT*/energy_now'); cf=f('/sys/class/power_supply/BAT*/charge_full') or f('/sys/class/power_supply/BAT*/energy_full'); cr=f('/sys/class/power_supply/BAT*/current_now') or f('/sys/class/power_supply/BAT*/power_now'); st=s('/sys/class/power_supply/BAT*/status'); m=((cf-cn)*60//cr) if (cr>0 and st=='Charging') else ((cn*60//cr) if (cr>0 and st=='Discharging') else -1); print(f'{m//60}h {m%60:02d}m' if m>=0 else ('Full' if st=='Full' else ''))\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = this.text.trim().split("\n");
                if (lines.length >= 2) {
                    state.batPct = lines[0] || "100";
                    state.batStatus = lines[1] || "Unknown";
                }
                if (lines.length >= 3) {
                    state.batTime = lines[2].trim() || "";
                }
            }
        }
    }
    Timer { interval: 5000; running: !state.isDesktop; repeat: true; triggeredOnStart: true; onTriggered: batPoller.running = true }

    Process {
        id: weatherPoller
        property string scriptPath: Qt.resolvedUrl("../calendar/weather.sh").toString().replace(/^file:\/\//, "")
        command: ["bash", "-c", '"' + scriptPath + '" --current-icon; "' + scriptPath + '" --current-temp']
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = this.text.trim().split("\n");
                if (lines.length >= 2) {
                    state.weatherIcon = lines[0] || "";
                    state.weatherTemp = lines[1] || "--°C";
                }
            }
        }
    }
    Timer { interval: 900000; running: true; repeat: true; triggeredOnStart: true; onTriggered: weatherPoller.running = true }

    Process {
        id: networkPoller; running: true
        command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/network_fetch.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let data = JSON.parse(txt);
                        if (data.status !== undefined) state.wifiStatus = data.status;
                        if (data.icon !== undefined) state.wifiIcon = data.icon;
                        if (data.ssid !== undefined) state.wifiSsid = data.ssid;
                        if (data.eth_status !== undefined) state.ethStatus = data.eth_status;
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
                        if (data.status !== undefined) state.btStatus = data.status;
                        if (data.icon !== undefined) state.btIcon = data.icon;
                        if (data.connected !== undefined) state.btDevice = data.connected;
                    } catch(e) {}
                }
                btWaiter.running = false;
                btWaiter.running = true;
            }
        }
    }
    Process { id: btWaiter; command: ["bash", "-c", "~/.config/hypr/scripts/quickshell/watchers/bt_wait.sh"]; onExited: { btPoller.running = false; btPoller.running = true; } }

    Process {
        id: musicForceRefresh
        running: true
        command: ["bash", "-c", "bash ~/.config/hypr/scripts/quickshell/music/music_info.sh | tee " + paths.getRunDir("music") + "/music_info.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        state.musicData = JSON.parse(txt);
                    } catch(e) {}
                }
            }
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
            if (lenSecs > 0) newData.percent = Math.min(100, Math.round((posSecs / lenSecs) * 100));

            state.musicData = newData;
        }
    }
}
