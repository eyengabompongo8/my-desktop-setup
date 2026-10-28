import QtQuick
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: ctrl
    visible: false

    property bool isRevealed: false
    property string osdType: "volume" // "volume" | "mic" | "brightness" | "kbd" | "caps" | "num" | "camera" | "power"
    property real osdValue: 50.0
    property bool osdMuted: false
    property bool osdState: false
    property string osdText: "Volume"
    property string osdSubText: "50%"
    property string osdIcon: "󰕾"

    readonly property bool isToggleType: osdType === "caps" || osdType === "num" || osdType === "camera"
    readonly property bool isBadgeOnlyType: isToggleType || osdType === "power"

    Timer {
        id: autoHideTimer
        interval: 1800
        repeat: false
        onTriggered: ctrl.isRevealed = false
    }

    function triggerShow() {
        ctrl.isRevealed = true;
        autoHideTimer.restart();
    }

    function parseBool(val) {
        if (typeof val === "boolean") return val;
        if (typeof val === "number") return val > 0;
        if (typeof val === "string") {
            let s = val.trim().toLowerCase();
            return (s === "1" || s === "true" || s === "on" || s === "enabled");
        }
        return false;
    }

    function parseNum(val, def) {
        let n = parseFloat(val);
        return isNaN(n) ? (def || 0) : n;
    }

    function showVolumeInternal(val, muted) {
        let numVal = ctrl.parseNum(val, 50);
        let isMuted = ctrl.parseBool(muted);

        ctrl.osdType = "volume";
        ctrl.osdValue = Math.max(0, Math.min(150, numVal));
        ctrl.osdMuted = isMuted;
        ctrl.osdText = "Volume";
        ctrl.osdSubText = isMuted ? "Muted" : Math.round(numVal) + "%";

        if (isMuted || numVal === 0) {
            ctrl.osdIcon = "󰝟";
        } else if (numVal < 33) {
            ctrl.osdIcon = "󰕿";
        } else if (numVal < 66) {
            ctrl.osdIcon = "󰖀";
        } else {
            ctrl.osdIcon = "󰕾";
        }

        ctrl.triggerShow();
    }

    function showMicInternal(val, muted) {
        let numVal = ctrl.parseNum(val, 100);
        let isMuted = ctrl.parseBool(muted);

        ctrl.osdType = "mic";
        ctrl.osdValue = Math.max(0, Math.min(100, numVal));
        ctrl.osdMuted = isMuted;
        ctrl.osdText = "Microphone";
        ctrl.osdSubText = isMuted ? "Muted" : Math.round(numVal) + "%";
        ctrl.osdIcon = isMuted ? "󰍭" : "󰍬";

        ctrl.triggerShow();
    }

    function showBrightnessInternal(val) {
        let numVal = ctrl.parseNum(val, 50);

        ctrl.osdType = "brightness";
        ctrl.osdValue = Math.max(0, Math.min(100, numVal));
        ctrl.osdMuted = false;
        ctrl.osdText = "Brightness";
        ctrl.osdSubText = Math.round(numVal) + "%";

        if (numVal < 33) {
            ctrl.osdIcon = "󰃞";
        } else if (numVal < 66) {
            ctrl.osdIcon = "󰃟";
        } else {
            ctrl.osdIcon = "󰃠";
        }

        ctrl.triggerShow();
    }

    function showKbdInternal(val) {
        let numVal = ctrl.parseNum(val, 0);

        ctrl.osdType = "kbd";
        ctrl.osdValue = Math.max(0, Math.min(100, numVal));
        ctrl.osdMuted = false;
        ctrl.osdText = "Keyboard";
        ctrl.osdSubText = Math.round(numVal) + "%";
        ctrl.osdIcon = "󰌌";

        ctrl.triggerShow();
    }

    function showCapsInternal(state) {
        let isOn = ctrl.parseBool(state);

        ctrl.osdType = "caps";
        ctrl.osdState = isOn;
        ctrl.osdMuted = false;
        ctrl.osdText = "Caps Lock";
        ctrl.osdSubText = isOn ? "ON" : "OFF";
        ctrl.osdIcon = "󰘲";

        ctrl.triggerShow();
    }

    function showNumInternal(state) {
        let isOn = ctrl.parseBool(state);

        ctrl.osdType = "num";
        ctrl.osdState = isOn;
        ctrl.osdMuted = false;
        ctrl.osdText = "Num Lock";
        ctrl.osdSubText = isOn ? "ON" : "OFF";
        ctrl.osdIcon = "󰎠";

        ctrl.triggerShow();
    }

    function showCameraInternal(state) {
        let isOn = ctrl.parseBool(state);

        ctrl.osdType = "camera";
        ctrl.osdState = isOn;
        ctrl.osdMuted = !isOn;
        ctrl.osdText = "Camera";
        ctrl.osdSubText = isOn ? "ON" : "OFF";
        ctrl.osdIcon = isOn ? "󰄀" : "󰄁";

        ctrl.triggerShow();
    }

    function showProfileInternal(profile) {
        let p = (profile || "").trim().toLowerCase();
        ctrl.osdType = "power";
        ctrl.osdMuted = false;
        ctrl.osdState = true;
        ctrl.osdText = "Power Profile";

        if (p === "performance" || p === "perform") {
            ctrl.osdSubText = "Perform";
            ctrl.osdIcon = "󰓅";
        } else if (p === "balanced" || p === "balance") {
            ctrl.osdSubText = "Balance";
            ctrl.osdIcon = "󰗑";
        } else {
            ctrl.osdSubText = "Saver";
            ctrl.osdIcon = "󰌪";
        }

        ctrl.triggerShow();
    }

    // Embedded persistent hardware watcher
    Process {
        id: hardwareWatcher
        running: true
        command: ["python3", Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/watchers/osd_hardware_watcher.py"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                let line = data.trim();
                if (!line) return;
                let parts = line.split("|");
                if (parts.length < 2) return;
                let type = parts[0];
                let val = parts[1];
                let extra = parts.length > 2 ? parts[2] : "";

                if (type === "volume") ctrl.showVolumeInternal(val, extra);
                else if (type === "mic") ctrl.showMicInternal(val, extra);
                else if (type === "brightness") ctrl.showBrightnessInternal(val);
                else if (type === "kbd") ctrl.showKbdInternal(val);
                else if (type === "caps") ctrl.showCapsInternal(val);
                else if (type === "num") ctrl.showNumInternal(val);
                else if (type === "camera") ctrl.showCameraInternal(val);
                else if (type === "power") ctrl.showProfileInternal(val);
            }
        }
        onExited: {
            hardwareRestartTimer.restart();
        }
    }

    Timer {
        id: hardwareRestartTimer
        interval: 500
        repeat: false
        onTriggered: hardwareWatcher.running = true
    }
}