//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../floating"

Item {
    id: root

    // =========================================================
    // --- MODULE CAPABILITIES EXPORT
    // =========================================================
    property int requestedLayoutTemplate: 1
    property bool isActiveTab: typeof isCurrentTarget !== "undefined" ? isCurrentTarget : true
    property string iconFont: "Font Awesome 6 Free Solid"
    property string safeActiveEdge: typeof activeEdge !== "undefined" ? activeEdge : "left"

    function s(val) {
        return typeof scaleFunc === "function" ? scaleFunc(val) : val;
    }

    property real baseW: s(386)
    property real baseL: s(286)

    property real preferredWidth: baseW
    property real preferredExtraLength: baseL

    // =========================================================
    // --- MATUGEN / CATPPUCCIN TOKENS (MATCHES OTHER QS WIDGETS)
    // =========================================================
    property color cBase: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.base : "#1e1e2e"
    property color cMantle: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.mantle : "#181825"
    property color cCrust: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.crust : "#11111b"
    property color cSurface0: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.surface0 : "#313244"
    property color cSurface1: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.surface1 : "#45475a"
    property color cText: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.text : "#cdd6f4"
    property color cSubtext0: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.subtext0 : "#a6adc8"
    property color cOverlay0: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.overlay0 : "#6c7086"
    property color cMauve: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.mauve : "#cba6f7"
    property color cSapphire: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.sapphire : "#74c7ec"
    property color cBlue: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.blue : "#89b4fa"
    property color cGreen: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.green : "#a6e3a1"
    property color cTeal: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.teal : "#94e2d5"
    property color cPeach: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.peach : "#fab387"
    property color cRed: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.red : "#f38ba8"

    readonly property color cardBg: Qt.alpha(root.cSurface0, 0.55)
    readonly property color hairline: Qt.alpha(root.cText, 0.08)
    readonly property color trackBg: Qt.alpha(root.cText, 0.09)

    // =========================================================
    // --- STATE CACHE
    // =========================================================
    QtObject {
        id: stateCache

        property int activeMode: 0 // 0: Timer, 1: Watch, 2: Focus, 3: Alarm
        property bool soundEnabled: true

        // Timer state
        property real timerTargetEpoch: 0
        property int timerRemainingMs: 5 * 60 * 1000
        property int timerPresetMs: 5 * 60 * 1000
        property bool timerRinging: false

        // Stopwatch state
        property real swStartEpoch: 0
        property int swAccumulatedMs: 0
        property real swDisplayMs: 0

        // Pomodoro state
        property int pomoState: 0 // 0: Focus, 1: Short Break, 2: Long Break
        property real pomoTargetEpoch: 0
        property int pomoRemainingMs: 25 * 60 * 1000
        property int pomoWorkLimit: 25
        property int pomoShortBreakLimit: 5
        property int pomoLongBreakLimit: 15
        property int pomoTargetSessions: 4
        property int pomoSessionsCount: 0

        // Alarm ringing state
        property bool alarmRinging: false
        property string ringingAlarmId: ""
        property string ringingAlarmLabel: ""
        property string ringingAlarmTime: ""
    }

    property var swLapData: []
    property bool copiedFlash: false
    property string liveClockText: ""
    property int currentMinuteKey: -1
    property bool anyAlarmArmed: false
    property int activeTimerNotifId: 0
    property int activeAlarmNotifId: 0

    ListModel {
        id: alarmModel
    }

    function updateAnyAlarmArmed() {
        let armed = false;
        for (let i = 0; i < alarmModel.count; i++) {
            if (alarmModel.get(i).isEnabled) {
                armed = true;
                break;
            }
        }
        root.anyAlarmArmed = armed;
    }

    readonly property bool isTimerRunning: stateCache.timerTargetEpoch > 0
    readonly property bool isTimerIdle: !isTimerRunning && !stateCache.timerRinging && stateCache.timerRemainingMs === stateCache.timerPresetMs
    readonly property bool isSwRunning: stateCache.swStartEpoch > 0
    readonly property bool isPomoRunning: stateCache.pomoTargetEpoch > 0
    readonly property bool anyTimedActive: isTimerRunning || isSwRunning || isPomoRunning

    readonly property int pomoCurrentLimitMs: {
        if (stateCache.pomoState === 0) return stateCache.pomoWorkLimit * 60 * 1000;
        if (stateCache.pomoState === 1) return stateCache.pomoShortBreakLimit * 60 * 1000;
        return stateCache.pomoLongBreakLimit * 60 * 1000;
    }

    readonly property color timerAccent: {
        if (stateCache.timerRinging) return root.cRed;
        if (stateCache.timerPresetMs > 0 && !root.isTimerIdle) {
            let ratio = stateCache.timerRemainingMs / stateCache.timerPresetMs;
            if (stateCache.timerRemainingMs <= 10000) return root.cRed;
            if (ratio <= 0.2) return root.cPeach;
        }
        return root.cMauve;
    }

    readonly property color pomoAccent: {
        if (stateCache.pomoState === 0) return root.cMauve;
        if (stateCache.pomoState === 1) return root.cGreen;
        return root.cTeal;
    }

    readonly property string pomoPhaseLabel: {
        if (stateCache.pomoState === 0) return "FOCUS";
        if (stateCache.pomoState === 1) return "SHORT BREAK";
        return "LONG BREAK";
    }

    readonly property var lapExtremes: {
        if (root.swLapData.length < 2) return { best: -1, worst: -1 };
        let bestIdx = 0;
        let worstIdx = 0;
        for (let i = 1; i < root.swLapData.length; i++) {
            if (root.swLapData[i].diff < root.swLapData[bestIdx].diff) bestIdx = i;
            if (root.swLapData[i].diff > root.swLapData[worstIdx].diff) worstIdx = i;
        }
        return { best: bestIdx, worst: worstIdx };
    }

    // =========================================================
    // --- AUDIO & NOTIFICATIONS (VERIFIED WITH NotificationService)
    // =========================================================
    readonly property string playSoundScript: Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/sounds/play_sound.sh"
    readonly property string alarmsCachePath: Quickshell.env("HOME") + "/.cache/quickshell/quickactions/alarms.json"

    Timer {
        id: chimePulseTimer
        interval: 1800
        repeat: true
        running: (stateCache.timerRinging || stateCache.alarmRinging) && stateCache.soundEnabled
        property int count: 0
        function triggerCurrentSound() {
            let snd = stateCache.alarmRinging ? "alarm" : "timer";
            root.playChime(snd, 1.0);
        }
        onRunningChanged: {
            if (running) {
                count = 0;
                triggerCurrentSound();
            }
        }
        onTriggered: {
            count++;
            if (count >= 12) {
                chimePulseTimer.stop();
                return;
            }
            triggerCurrentSound();
        }
    }

    function playChime(eventName, vol) {
        if (!stateCache.soundEnabled) return;
        let v = (typeof vol === "number") ? vol.toFixed(2) : "1.00";
        Quickshell.execDetached(["bash", root.playSoundScript, eventName, v]);
    }

    function closeNotificationById(notifId) {
        if (notifId > 0) {
            Quickshell.execDetached([
                "gdbus", "call", "--session",
                "--dest", "org.freedesktop.Notifications",
                "--object-path", "/org/freedesktop/Notifications",
                "--method", "org.freedesktop.Notifications.CloseNotification",
                String(notifId)
            ]);
        }
    }

    function dismissNotificationsByPrefix(summaryPrefix) {
        if (typeof NotificationService === "undefined" || !NotificationService) return;
        if (NotificationService.toasts) {
            let toastUids = [];
            for (let i = 0; i < NotificationService.toasts.count; i++) {
                let item = NotificationService.toasts.get(i);
                if (item && item.appName === "Quick Watch" && String(item.summary || "").indexOf(summaryPrefix) === 0) {
                    toastUids.push(item.uid);
                }
            }
            for (let j = 0; j < toastUids.length; j++) {
                NotificationService.removeToast(toastUids[j]);
            }
        }
        if (NotificationService.history) {
            let histUids = [];
            for (let k = 0; k < NotificationService.history.count; k++) {
                let h = NotificationService.history.get(k);
                if (h && h.appName === "Quick Watch" && String(h.summary || "").indexOf(summaryPrefix) === 0) {
                    histUids.push(h.uid);
                }
            }
            for (let m = 0; m < histUids.length; m++) {
                NotificationService.removeHistory(histUids[m]);
            }
        }
    }

    function closeTimerNotification() {
        root.dismissNotificationsByPrefix("Timer Finished");
        if (root.activeTimerNotifId > 0) {
            root.closeNotificationById(root.activeTimerNotifId);
            root.activeTimerNotifId = 0;
        }
        if (timerNotifyProc.running) timerNotifyProc.running = false;
    }

    function closeAlarmNotification() {
        root.dismissNotificationsByPrefix("Alarm");
        if (root.activeAlarmNotifId > 0) {
            root.closeNotificationById(root.activeAlarmNotifId);
            root.activeAlarmNotifId = 0;
        }
        if (alarmNotifyProc.running) alarmNotifyProc.running = false;
    }

    function dismissTimerAlarm() {
        stateCache.timerRinging = false;
        stateCache.timerRemainingMs = stateCache.timerPresetMs;
        root.closeTimerNotification();
    }

    function dismissWallAlarm() {
        stateCache.alarmRinging = false;
        stateCache.ringingAlarmId = "";
        stateCache.ringingAlarmLabel = "";
        stateCache.ringingAlarmTime = "";
        root.closeAlarmNotification();
    }

    function snoozeWallAlarm(minutes) {
        let lbl = stateCache.ringingAlarmLabel || "Snoozed Alarm";
        root.dismissWallAlarm();
        let d = new Date(Date.now() + minutes * 60 * 1000);
        root.addAlarm(d.getHours(), d.getMinutes(), lbl + " (Snooze)", true);
    }

    Process {
        id: timerNotifyProc
        stdout: SplitParser {
            onRead: line => {
                let txt = line.trim();
                if (!txt) return;
                if (/^[0-9]+$/.test(txt)) {
                    root.activeTimerNotifId = parseInt(txt);
                } else if (txt === "dismiss" || txt === "default") {
                    root.activeTimerNotifId = 0;
                    root.dismissTimerAlarm();
                } else if (txt === "restart") {
                    root.activeTimerNotifId = 0;
                    stateCache.timerRinging = false;
                    stateCache.timerRemainingMs = stateCache.timerPresetMs;
                    if (stateCache.timerPresetMs > 0) {
                        stateCache.timerTargetEpoch = Date.now() + stateCache.timerPresetMs;
                    }
                }
            }
        }
    }

    Process {
        id: alarmNotifyProc
        stdout: SplitParser {
            onRead: line => {
                let txt = line.trim();
                if (!txt) return;
                if (/^[0-9]+$/.test(txt)) {
                    root.activeAlarmNotifId = parseInt(txt);
                } else if (txt === "snooze") {
                    root.activeAlarmNotifId = 0;
                    root.snoozeWallAlarm(5);
                } else if (txt === "dismiss" || txt === "default") {
                    root.activeAlarmNotifId = 0;
                    root.dismissWallAlarm();
                }
            }
        }
    }

    function notifyTimerFinished(presetMs) {
        root.closeTimerNotification();
        timerNotifyProc.command = [
            "stdbuf", "-oL",
            "notify-send",
            "-p",
            "-u", "critical",
            "-a", "Quick Watch",
            "-i", "preferences-system-time",
            "-A", "default=Dismiss",
            "-A", "restart=Restart",
            "Timer Finished",
            "Your " + root.formatDurationShort(presetMs) + " timer has completed."
        ];
        timerNotifyProc.running = true;
    }

    function notifyAlarmTriggered(label, timeStr) {
        root.closeAlarmNotification();
        alarmNotifyProc.command = [
            "stdbuf", "-oL",
            "notify-send",
            "-p",
            "-u", "critical",
            "-a", "Quick Watch",
            "-i", "alarm-symbolic",
            "-A", "default=Dismiss",
            "-A", "snooze=Snooze 5m",
            "Alarm · " + timeStr,
            label !== "" ? label : "Scheduled alarm is ringing."
        ];
        alarmNotifyProc.running = true;
    }

    function notifySimple(title, message, icon) {
        Quickshell.execDetached(["notify-send", "-a", "Quick Watch", "-i", icon, title, message]);
    }

    // =========================================================
    // --- ALARMS PERSISTENCE
    // =========================================================
    Process {
        id: alarmLoader
        command: ["bash", "-c", "cat \"$1\" 2>/dev/null || echo '[]'", "_", root.alarmsCachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                alarmModel.clear();
                try {
                    let parsed = JSON.parse(this.text || "[]");
                    if (Array.isArray(parsed)) {
                        parsed.sort((a, b) => (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute));
                        for (let i = 0; i < parsed.length; i++) {
                            let a = parsed[i];
                            alarmModel.append({
                                alarmId: String(a.id || ("alm_" + i)),
                                hour: Number(a.hour || 0),
                                minute: Number(a.minute || 0),
                                label: String(a.label || "Alarm"),
                                isEnabled: Boolean(a.enabled),
                                oneShot: Boolean(a.oneShot),
                                lastFiredDayKey: String(a.lastFiredDayKey || "")
                            });
                        }
                    }
                } catch (e) {
                    alarmModel.clear();
                }
                root.updateAnyAlarmArmed();
            }
        }
    }

    function saveAlarms() {
        let arr = [];
        for (let i = 0; i < alarmModel.count; i++) {
            let item = alarmModel.get(i);
            arr.push({
                id: item.alarmId,
                hour: item.hour,
                minute: item.minute,
                label: item.label,
                enabled: item.isEnabled,
                oneShot: item.oneShot,
                lastFiredDayKey: item.lastFiredDayKey
            });
        }
        let payload = JSON.stringify(arr);
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "_", root.alarmsCachePath, payload
        ]);
    }

    function addAlarm(hourVal, minVal, labelStr, isOneShot) {
        let hh = Math.max(0, Math.min(23, hourVal));
        let mm = Math.max(0, Math.min(59, minVal));
        let newKey = hh * 60 + mm;
        let insertIdx = alarmModel.count;
        for (let i = 0; i < alarmModel.count; i++) {
            let existing = alarmModel.get(i);
            if ((existing.hour * 60 + existing.minute) > newKey) {
                insertIdx = i;
                break;
            }
        }
        alarmModel.insert(insertIdx, {
            alarmId: "alm_" + Date.now() + "_" + Math.floor(Math.random() * 1000),
            hour: hh,
            minute: mm,
            label: (labelStr || "Alarm").trim(),
            isEnabled: true,
            oneShot: !!isOneShot,
            lastFiredDayKey: ""
        });
        root.updateAnyAlarmArmed();
        root.saveAlarms();
    }

    function updateAlarm(alarmId, hourVal, minVal, labelStr, isOneShot) {
        let hh = Math.max(0, Math.min(23, hourVal));
        let mm = Math.max(0, Math.min(59, minVal));
        let lbl = (labelStr || "Alarm").trim();
        let oneShotFlag = !!isOneShot;

        for (let i = 0; i < alarmModel.count; i++) {
            if (alarmModel.get(i).alarmId === alarmId) {
                alarmModel.setProperty(i, "hour", hh);
                alarmModel.setProperty(i, "minute", mm);
                alarmModel.setProperty(i, "label", lbl);
                alarmModel.setProperty(i, "oneShot", oneShotFlag);
                alarmModel.setProperty(i, "isEnabled", true);
                alarmModel.setProperty(i, "lastFiredDayKey", "");
                // Keep list sorted by time
                let newKey = hh * 60 + mm;
                let targetIdx = 0;
                for (let j = 0; j < alarmModel.count; j++) {
                    if (j === i) continue;
                    let other = alarmModel.get(j);
                    if ((other.hour * 60 + other.minute) < newKey) targetIdx++;
                }
                if (targetIdx !== i) {
                    alarmModel.move(i, targetIdx, 1);
                }
                break;
            }
        }
        root.updateAnyAlarmArmed();
        root.saveAlarms();
    }

    function toggleAlarm(alarmId) {
        for (let i = 0; i < alarmModel.count; i++) {
            let item = alarmModel.get(i);
            if (item.alarmId === alarmId) {
                let nextState = !item.isEnabled;
                alarmModel.setProperty(i, "isEnabled", nextState);
                if (nextState) alarmModel.setProperty(i, "lastFiredDayKey", "");
                break;
            }
        }
        root.updateAnyAlarmArmed();
        root.saveAlarms();
    }

    function deleteAlarm(alarmId) {
        if (stateCache.ringingAlarmId === alarmId) root.dismissWallAlarm();
        for (let i = 0; i < alarmModel.count; i++) {
            if (alarmModel.get(i).alarmId === alarmId) {
                alarmModel.remove(i);
                break;
            }
        }
        root.updateAnyAlarmArmed();
        root.saveAlarms();
    }

    function formatAlarmCountdown(hourVal, minVal) {
        let now = new Date();
        let target = new Date(now.getFullYear(), now.getMonth(), now.getDate(), hourVal, minVal, 0, 0);
        if (target.getTime() <= now.getTime()) {
            target.setDate(target.getDate() + 1);
        }
        let diffMin = Math.ceil((target.getTime() - now.getTime()) / 60000);
        let h = Math.floor(diffMin / 60);
        let m = diffMin % 60;
        if (h > 0 && m > 0) return "in " + h + "h " + m + "m";
        if (h > 0) return "in " + h + "h";
        return "in " + Math.max(1, m) + "m";
    }

    // =========================================================
    // --- TIME FORMATTING HELPERS
    // =========================================================
    function formatTime(ms, includeMs) {
        if (ms < 0) ms = 0;
        let totalSeconds = Math.floor(ms / 1000);
        let hours = Math.floor(totalSeconds / 3600);
        let minutes = Math.floor((totalSeconds % 3600) / 60);
        let seconds = totalSeconds % 60;

        let out = "";
        if (hours > 0) out += hours.toString().padStart(2, "0") + ":";
        out += minutes.toString().padStart(2, "0") + ":" + seconds.toString().padStart(2, "0");

        if (includeMs) {
            let centis = Math.floor((ms % 1000) / 10);
            out += "." + centis.toString().padStart(2, "0");
        }
        return out;
    }

    function formatDurationShort(ms) {
        let totalSec = Math.round(ms / 1000);
        let h = Math.floor(totalSec / 3600);
        let m = Math.floor((totalSec % 3600) / 60);
        let sec = totalSec % 60;
        let parts = [];
        if (h > 0) parts.push(h + "h");
        if (m > 0) parts.push(m + "m");
        if (sec > 0 || parts.length === 0) parts.push(sec + "s");
        return parts.join(" ");
    }

    function formatEta(remainingMs) {
        if (remainingMs <= 0) return "";
        let d = new Date(Date.now() + remainingMs);
        return d.getHours().toString().padStart(2, "0") + ":" + d.getMinutes().toString().padStart(2, "0");
    }

    // =========================================================
    // --- ACTIONS & SHORTCUTS
    // =========================================================
    function togglePrimaryAction() {
        let now = Date.now();
        if (stateCache.activeMode === 0) {
            if (stateCache.timerRinging) {
                root.dismissTimerAlarm();
                return;
            }
            if (stateCache.timerTargetEpoch > 0) {
                stateCache.timerTargetEpoch = 0;
            } else {
                if (stateCache.timerRemainingMs <= 0) {
                    if (stateCache.timerPresetMs <= 0) return;
                    stateCache.timerRemainingMs = stateCache.timerPresetMs;
                }
                root.closeTimerNotification();
                stateCache.timerTargetEpoch = now + stateCache.timerRemainingMs;
            }
        } else if (stateCache.activeMode === 1) {
            if (stateCache.swStartEpoch > 0) {
                stateCache.swAccumulatedMs += (now - stateCache.swStartEpoch);
                stateCache.swStartEpoch = 0;
                stateCache.swDisplayMs = stateCache.swAccumulatedMs;
            } else {
                stateCache.swStartEpoch = now;
            }
        } else if (stateCache.activeMode === 2) {
            if (pomodoroView.showSettings) pomodoroView.showSettings = false;
            if (stateCache.pomoTargetEpoch > 0) {
                stateCache.pomoTargetEpoch = 0;
            } else {
                if (stateCache.pomoRemainingMs <= 0) stateCache.pomoRemainingMs = root.pomoCurrentLimitMs;
                stateCache.pomoTargetEpoch = now + stateCache.pomoRemainingMs;
            }
        } else if (stateCache.activeMode === 3) {
            if (stateCache.alarmRinging) {
                root.dismissWallAlarm();
            }
        }
    }

    function resetTimer() {
        stateCache.timerRinging = false;
        root.closeTimerNotification();
        if (!root.isTimerIdle) {
            stateCache.timerTargetEpoch = 0;
            stateCache.timerRemainingMs = stateCache.timerPresetMs;
        } else {
            stateCache.timerPresetMs = 0;
            stateCache.timerRemainingMs = 0;
        }
        timerView.syncInputsFromPreset();
    }

    function extendTimer(addMs) {
        stateCache.timerRinging = false;
        root.closeTimerNotification();
        stateCache.timerRemainingMs += addMs;
        stateCache.timerPresetMs = Math.max(stateCache.timerPresetMs, stateCache.timerRemainingMs);
        if (stateCache.timerTargetEpoch > 0) {
            stateCache.timerTargetEpoch += addMs;
        }
    }

    function setTimerPreset(ms) {
        stateCache.timerRinging = false;
        root.closeTimerNotification();
        stateCache.timerTargetEpoch = 0;
        stateCache.timerPresetMs = ms;
        stateCache.timerRemainingMs = ms;
        timerView.syncInputsFromPreset();
    }

    function recordLap() {
        if (!root.isSwRunning) return;
        let nowMs = stateCache.swDisplayMs;
        let lastMs = root.swLapData.length > 0 ? root.swLapData[root.swLapData.length - 1].total : 0;
        let next = root.swLapData.slice();
        next.push({ total: nowMs, diff: Math.max(0, nowMs - lastMs) });
        root.swLapData = next;
    }

    function resetStopwatch() {
        stateCache.swStartEpoch = 0;
        stateCache.swAccumulatedMs = 0;
        stateCache.swDisplayMs = 0;
        root.swLapData = [];
    }

    function copyLapsToClipboard() {
        if (root.swLapData.length === 0) return;
        let lines = [];
        for (let i = 0; i < root.swLapData.length; i++) {
            let item = root.swLapData[i];
            lines.push("Lap " + (i + 1) + "\t+" + root.formatTime(item.diff, true) + "\t" + root.formatTime(item.total, true));
        }
        let payload = lines.join("\n") + "\n";
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "_", payload]);
        root.copiedFlash = true;
        copiedFlashTimer.restart();
    }

    function advancePomodoroPhase(skipped) {
        stateCache.pomoTargetEpoch = 0;
        if (stateCache.pomoState === 0) {
            stateCache.pomoSessionsCount++;
            if (stateCache.pomoSessionsCount >= stateCache.pomoTargetSessions) {
                stateCache.pomoState = 2;
                stateCache.pomoSessionsCount = 0;
                stateCache.pomoRemainingMs = stateCache.pomoLongBreakLimit * 60 * 1000;
            } else {
                stateCache.pomoState = 1;
                stateCache.pomoRemainingMs = stateCache.pomoShortBreakLimit * 60 * 1000;
            }
            if (!skipped) {
                root.playChime("timer", 0.95);
                root.notifySimple("Focus Complete", "Great work! Time for a break.", "face-smile");
            }
        } else {
            stateCache.pomoState = 0;
            stateCache.pomoRemainingMs = stateCache.pomoWorkLimit * 60 * 1000;
            if (!skipped) {
                root.playChime("timer", 0.95);
                root.notifySimple("Break Over", "Ready for the next focus block.", "task-due");
            }
        }
    }

    Timer {
        id: copiedFlashTimer
        interval: 1200
        onTriggered: root.copiedFlash = false
    }

    readonly property bool isTypingAlarm: alarmView.showCreator && (alarmHourInput.activeFocus || alarmMinInput.activeFocus || alarmLabelInput.activeFocus)
    readonly property bool isTypingTimer: stateCache.activeMode === 0 && root.isTimerIdle && (timerHourInput.activeFocus || timerMinInput.activeFocus || timerSecInput.activeFocus)
    readonly property bool isTypingInput: isTypingAlarm || isTypingTimer

    property var interceptedShortcuts: {
        let arr = ["Return", "Enter"];
        if (root.isTypingInput) {
            arr.push("Tab", "Shift+Tab", "Up", "Down", "Left", "Right");
            if (root.isTypingAlarm) arr.push("Escape");
        } else if (stateCache.activeMode === 0 && root.isTimerIdle) {
            arr.push("Left", "Right", "Up", "Down");
        }
        return arr;
    }

    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "Space"; onActivated: root.togglePrimaryAction() }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "Return"; onActivated: root.togglePrimaryAction() }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "Enter"; onActivated: root.togglePrimaryAction() }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "1"; onActivated: stateCache.activeMode = 0 }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "2"; onActivated: stateCache.activeMode = 1 }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "3"; onActivated: stateCache.activeMode = 2 }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput; sequence: "4"; onActivated: stateCache.activeMode = 3 }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput && stateCache.activeMode === 1 && root.isSwRunning; sequence: "L"; onActivated: root.recordLap() }
    Shortcut { enabled: root.isActiveTab && !root.isTypingInput && stateCache.activeMode === 1 && !root.isSwRunning; sequence: "R"; onActivated: root.resetStopwatch() }

    // =========================================================
    // --- LIVE WALL CLOCK & ALARM WATCHER (1s)
    // =========================================================
    function checkAlarmsAndClock() {
        let now = new Date();
        let hh = now.getHours();
        let mm = now.getMinutes();
        let ss = now.getSeconds();
        root.liveClockText = hh.toString().padStart(2, "0") + ":" + mm.toString().padStart(2, "0") + ":" + ss.toString().padStart(2, "0");

        let minKey = hh * 60 + mm;
        let dayKey = now.getFullYear() + "-" + (now.getMonth() + 1) + "-" + now.getDate() + "_" + minKey;
        root.currentMinuteKey = minKey;

        if (alarmModel.count === 0) return;

        let changed = false;
        for (let i = 0; i < alarmModel.count; i++) {
            let alm = alarmModel.get(i);
            if (alm.isEnabled && alm.hour === hh && alm.minute === mm && alm.lastFiredDayKey !== dayKey) {
                alarmModel.setProperty(i, "lastFiredDayKey", dayKey);
                if (alm.oneShot) alarmModel.setProperty(i, "isEnabled", false);
                changed = true;

                let timeStr = hh.toString().padStart(2, "0") + ":" + mm.toString().padStart(2, "0");
                stateCache.alarmRinging = true;
                stateCache.ringingAlarmId = alm.alarmId;
                stateCache.ringingAlarmLabel = alm.label || "Alarm";
                stateCache.ringingAlarmTime = timeStr;
                root.notifyAlarmTriggered(stateCache.ringingAlarmLabel, timeStr);
            }
        }
        if (changed) {
            root.updateAnyAlarmArmed();
            root.saveAlarms();
        }
    }

    Timer {
        id: wallClockTimer
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.checkAlarmsAndClock()
    }

    // =========================================================
    // --- PRECISION TICKER (32ms WHILE ACTIVE)
    // =========================================================
    Timer {
        id: globalTicker
        interval: 32
        repeat: true
        running: root.anyTimedActive
        onTriggered: {
            let now = Date.now();

            if (stateCache.timerTargetEpoch > 0) {
                let rem = stateCache.timerTargetEpoch - now;
                if (rem <= 0) {
                    stateCache.timerRemainingMs = 0;
                    stateCache.timerTargetEpoch = 0;
                    stateCache.timerRinging = true;
                    root.notifyTimerFinished(stateCache.timerPresetMs);
                } else {
                    stateCache.timerRemainingMs = rem;
                }
            }

            if (stateCache.swStartEpoch > 0) {
                stateCache.swDisplayMs = stateCache.swAccumulatedMs + (now - stateCache.swStartEpoch);
            }

            if (stateCache.pomoTargetEpoch > 0) {
                let rem = stateCache.pomoTargetEpoch - now;
                if (rem <= 0) {
                    stateCache.pomoRemainingMs = 0;
                    root.advancePomodoroPhase(false);
                } else {
                    stateCache.pomoRemainingMs = rem;
                }
            }
        }
    }

    // =========================================================
    // --- MAIN LAYOUT (COHESIVE QS WIDGET STYLE)
    // =========================================================
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.s(6)
        spacing: root.s(8)

        // -----------------------------------------------------
        // HEADER BAR
        // -----------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.s(26)
            Layout.maximumHeight: root.s(26)
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(24)
                Layout.preferredHeight: root.s(24)
                radius: root.s(6)
                color: Qt.alpha(root.cMauve, 0.16)
                border.color: Qt.alpha(root.cMauve, 0.36)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "\uF017"
                    font.family: root.iconFont
                    font.pixelSize: root.s(11)
                    color: root.cMauve
                }
            }

            Text {
                text: "WATCH"
                font.family: "SF Pro Display"
                font.pixelSize: root.s(11.5)
                font.weight: Font.Black
                font.letterSpacing: 0.8
                color: root.cText
            }

            Item { Layout.fillWidth: true }

            // Live clock pill
            Rectangle {
                Layout.preferredHeight: root.s(22)
                Layout.preferredWidth: clockLbl.implicitWidth + root.s(14)
                radius: root.s(6)
                color: Qt.alpha(root.cMantle, 0.7)
                border.width: 1
                border.color: root.hairline

                Text {
                    id: clockLbl
                    anchors.centerIn: parent
                    text: root.liveClockText
                    font.family: "JetBrainsMono"
                    font.bold: true
                    font.pixelSize: root.s(10.5)
                    color: root.cSubtext0
                }
            }

            // Mute toggle
            Rectangle {
                Layout.preferredWidth: root.s(24)
                Layout.preferredHeight: root.s(22)
                radius: root.s(6)
                color: muteMouse.containsMouse ? Qt.alpha(root.cText, 0.10) : Qt.alpha(root.cMantle, 0.7)
                border.width: 1
                border.color: stateCache.soundEnabled ? root.hairline : Qt.alpha(root.cRed, 0.4)
                scale: muteMouse.pressed ? 0.90 : 1.0

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: stateCache.soundEnabled ? "\uF0F3" : "\uF1F6"
                    font.family: root.iconFont
                    font.pixelSize: root.s(10)
                    color: stateCache.soundEnabled ? root.cSubtext0 : root.cRed
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                MouseArea {
                    id: muteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        stateCache.soundEnabled = !stateCache.soundEnabled;
                        if (!stateCache.soundEnabled) chimePulseTimer.stop();
                    }
                }
            }
        }

        // Hairline Divider
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 1
            color: root.hairline
        }

        // -----------------------------------------------------
        // 4-MODE SEGMENTED PILL BAR
        // -----------------------------------------------------
        Rectangle {
            id: modeBar
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.s(32)
            radius: root.s(9)
            color: Qt.alpha(root.cMantle, 0.72)
            border.width: 1
            border.color: root.hairline

            Rectangle {
                y: root.s(3)
                height: parent.height - root.s(6)
                radius: root.s(6)
                color: Qt.alpha(root.cMauve, 0.20)
                border.width: 1
                border.color: Qt.alpha(root.cMauve, 0.42)

                readonly property real stepW: (modeBar.width - root.s(6)) / 4
                x: root.s(3) + stateCache.activeMode * stepW
                width: stepW

                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }

            Row {
                anchors.fill: parent
                anchors.margins: root.s(3)

                Repeater {
                    model: [
                        { label: "Timer", active: root.isTimerRunning || stateCache.timerRinging, dotColor: root.timerAccent },
                        { label: "Watch", active: root.isSwRunning, dotColor: root.cTeal },
                        { label: "Focus", active: root.isPomoRunning, dotColor: root.pomoAccent },
                        { label: "Alarm", active: root.anyAlarmArmed || stateCache.alarmRinging, dotColor: stateCache.alarmRinging ? root.cRed : root.cPeach }
                    ]
                    Item {
                        width: (modeBar.width - root.s(6)) / 4
                        height: parent.height
                        scale: modeItemMouse.pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        Row {
                            anchors.centerIn: parent
                            spacing: root.s(4)

                            Rectangle {
                                visible: modelData.active
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.s(5)
                                height: root.s(5)
                                radius: root.s(3)
                                color: modelData.dotColor
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                font.family: "SF Compact Text"
                                font.bold: true
                                font.pixelSize: root.s(11)
                                color: stateCache.activeMode === index ? root.cMauve : (modeItemMouse.containsMouse ? root.cText : root.cSubtext0)
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }

                        MouseArea {
                            id: modeItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stateCache.activeMode = index
                        }
                    }
                }
            }
        }

        // -----------------------------------------------------
        // BODY STAGE
        // -----------------------------------------------------
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // =================================================
            // 1. TIMER VIEW
            // =================================================
            Item {
                id: timerView
                anchors.fill: parent
                visible: stateCache.activeMode === 0

                property int activeSegment: 1

                function syncInputsFromPreset() {
                    let h = Math.floor(stateCache.timerPresetMs / 3600000);
                    let m = Math.floor((stateCache.timerPresetMs % 3600000) / 60000);
                    let sec = Math.floor((stateCache.timerPresetMs % 60000) / 1000);
                    timerHourInput.text = h.toString().padStart(2, "0");
                    timerMinInput.text = m.toString().padStart(2, "0");
                    timerSecInput.text = sec.toString().padStart(2, "0");
                }

                function commitInputsToPreset() {
                    let h = parseInt(timerHourInput.text);
                    let m = parseInt(timerMinInput.text);
                    let sec = parseInt(timerSecInput.text);
                    h = isNaN(h) ? 0 : Math.max(0, Math.min(23, h));
                    m = isNaN(m) ? 0 : Math.max(0, Math.min(59, m));
                    sec = isNaN(sec) ? 0 : Math.max(0, Math.min(59, sec));
                    let total = (h * 3600 + m * 60 + sec) * 1000;
                    stateCache.timerPresetMs = total;
                    stateCache.timerRemainingMs = total;
                }

                function adjustSegment(seg, dir) {
                    let h = Math.floor(stateCache.timerPresetMs / 3600000);
                    let m = Math.floor((stateCache.timerPresetMs % 3600000) / 60000);
                    let sec = Math.floor((stateCache.timerPresetMs % 60000) / 1000);

                    if (seg === 0) {
                        h = Math.max(0, Math.min(23, h + dir));
                    } else if (seg === 1) {
                        m += dir;
                        if (m > 59) { m = 0; h = Math.min(23, h + 1); }
                        else if (m < 0) { if (h > 0) { m = 59; h--; } else { m = 0; } }
                    } else if (seg === 2) {
                        sec += dir;
                        if (sec > 59) { sec = 0; m++; if (m > 59) { m = 0; h = Math.min(23, h + 1); } }
                        else if (sec < 0) {
                            if (m > 0) { sec = 59; m--; }
                            else if (h > 0) { sec = 59; m = 59; h--; }
                            else { sec = 0; }
                        }
                    }

                    let total = (h * 3600 + m * 60 + sec) * 1000;
                    stateCache.timerPresetMs = total;
                    stateCache.timerRemainingMs = total;
                    syncInputsFromPreset();
                }

                Shortcut { enabled: root.isActiveTab && !root.isTypingInput && stateCache.activeMode === 0 && root.isTimerIdle; sequence: "Left"; onActivated: timerView.activeSegment = Math.max(0, timerView.activeSegment - 1) }
                Shortcut { enabled: root.isActiveTab && !root.isTypingInput && stateCache.activeMode === 0 && root.isTimerIdle; sequence: "Right"; onActivated: timerView.activeSegment = Math.min(2, timerView.activeSegment + 1) }
                Shortcut { enabled: root.isActiveTab && !root.isTypingInput && stateCache.activeMode === 0 && root.isTimerIdle; sequence: "Up"; onActivated: timerView.adjustSegment(timerView.activeSegment, 1) }
                Shortcut { enabled: root.isActiveTab && !root.isTypingInput && stateCache.activeMode === 0 && root.isTimerIdle; sequence: "Down"; onActivated: timerView.adjustSegment(timerView.activeSegment, -1) }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: root.s(10)

                    // Hero Glass Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.s(12)
                        color: root.cardBg
                        border.width: 1
                        border.color: stateCache.timerRinging ? Qt.alpha(root.cRed, 0.55) : root.hairline

                        // Top accent shimmer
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
                                GradientStop { position: 0.5; color: Qt.alpha(root.timerAccent, 0.6) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(14)
                            spacing: root.s(8)

                            // Top metadata row
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false

                                Rectangle {
                                    Layout.preferredHeight: root.s(20)
                                    Layout.preferredWidth: timerStateLbl.implicitWidth + root.s(12)
                                    radius: root.s(5)
                                    color: Qt.alpha(root.timerAccent, 0.16)
                                    border.width: 1
                                    border.color: Qt.alpha(root.timerAccent, 0.36)

                                    Text {
                                        id: timerStateLbl
                                        anchors.centerIn: parent
                                        text: stateCache.timerRinging
                                            ? "TIME'S UP"
                                            : (root.isTimerRunning ? "RUNNING" : (root.isTimerIdle ? "READY" : "PAUSED"))
                                        font.family: "SF Compact Text"
                                        font.bold: true
                                        font.letterSpacing: 0.6
                                        font.pixelSize: root.s(9)
                                        color: root.timerAccent
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    visible: stateCache.timerRemainingMs > 0 && !stateCache.timerRinging
                                    text: "Ends " + root.formatEta(stateCache.timerRemainingMs)
                                    font.family: "JetBrainsMono"
                                    font.pixelSize: root.s(10.5)
                                    color: root.cSubtext0
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Running / Paused / Ringing big readout
                            Text {
                                visible: !root.isTimerIdle
                                Layout.alignment: Qt.AlignHCenter
                                text: root.formatTime(stateCache.timerRemainingMs, false)
                                font.family: "JetBrainsMono"
                                font.weight: Font.Bold
                                font.pixelSize: stateCache.timerRemainingMs >= 3600000 ? root.s(40) : root.s(48)
                                color: stateCache.timerRinging ? root.cRed : root.cText
                            }

                            // Idle interactive keyboard + scrollable HH : MM : SS cards
                            Row {
                                visible: root.isTimerIdle
                                Layout.alignment: Qt.AlignHCenter
                                spacing: root.s(6)

                                // HOURS
                                Rectangle {
                                    width: root.s(76)
                                    height: root.s(76)
                                    radius: root.s(10)
                                    color: (timerHourInput.activeFocus || timerView.activeSegment === 0)
                                        ? Qt.alpha(root.cMauve, 0.16)
                                        : Qt.alpha(root.cMantle, 0.65)
                                    border.width: 1
                                    border.color: (timerHourInput.activeFocus || timerView.activeSegment === 0)
                                        ? Qt.alpha(root.cMauve, 0.55)
                                        : root.hairline
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 0

                                        TextInput {
                                            id: timerHourInput
                                            width: root.s(64)
                                            horizontalAlignment: Text.AlignHCenter
                                            text: Math.floor(stateCache.timerPresetMs / 3600000).toString().padStart(2, "0")
                                            font.family: "JetBrainsMono"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(30)
                                            color: (activeFocus || timerView.activeSegment === 0) ? root.cMauve : root.cText
                                            selectionColor: Qt.alpha(root.cMauve, 0.35)
                                            selectedTextColor: root.cText
                                            maximumLength: 2
                                            validator: IntValidator { bottom: 0; top: 23 }
                                            onActiveFocusChanged: {
                                                if (activeFocus) {
                                                    timerView.activeSegment = 0;
                                                    selectAll();
                                                } else {
                                                    timerView.syncInputsFromPreset();
                                                }
                                            }
                                            onTextEdited: {
                                                timerView.commitInputsToPreset();
                                                if (text.length === 2) {
                                                    timerMinInput.forceActiveFocus();
                                                    timerMinInput.selectAll();
                                                }
                                            }
                                            Keys.onUpPressed: { timerView.adjustSegment(0, 1); selectAll(); }
                                            Keys.onDownPressed: { timerView.adjustSegment(0, -1); selectAll(); }
                                            Keys.onRightPressed: { timerMinInput.forceActiveFocus(); timerMinInput.selectAll(); }
                                            Keys.onTabPressed: { timerMinInput.forceActiveFocus(); timerMinInput.selectAll(); }
                                            Keys.onReturnPressed: { timerView.commitInputsToPreset(); root.togglePrimaryAction(); }
                                            Keys.onEnterPressed: { timerView.commitInputsToPreset(); root.togglePrimaryAction(); }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "HRS"
                                            font.family: "SF Compact Text"
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            font.pixelSize: root.s(8.5)
                                            color: root.cSubtext0
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        onWheel: wheel => {
                                            timerView.activeSegment = 0;
                                            timerView.adjustSegment(0, wheel.angleDelta.y > 0 ? 1 : -1);
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ":"
                                    font.family: "JetBrainsMono"
                                    font.weight: Font.Bold
                                    font.pixelSize: root.s(26)
                                    color: Qt.alpha(root.cSubtext0, 0.4)
                                }

                                // MINUTES
                                Rectangle {
                                    width: root.s(76)
                                    height: root.s(76)
                                    radius: root.s(10)
                                    color: (timerMinInput.activeFocus || timerView.activeSegment === 1)
                                        ? Qt.alpha(root.cMauve, 0.16)
                                        : Qt.alpha(root.cMantle, 0.65)
                                    border.width: 1
                                    border.color: (timerMinInput.activeFocus || timerView.activeSegment === 1)
                                        ? Qt.alpha(root.cMauve, 0.55)
                                        : root.hairline
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 0

                                        TextInput {
                                            id: timerMinInput
                                            width: root.s(64)
                                            horizontalAlignment: Text.AlignHCenter
                                            text: Math.floor((stateCache.timerPresetMs % 3600000) / 60000).toString().padStart(2, "0")
                                            font.family: "JetBrainsMono"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(30)
                                            color: (activeFocus || timerView.activeSegment === 1) ? root.cMauve : root.cText
                                            selectionColor: Qt.alpha(root.cMauve, 0.35)
                                            selectedTextColor: root.cText
                                            maximumLength: 2
                                            validator: IntValidator { bottom: 0; top: 59 }
                                            onActiveFocusChanged: {
                                                if (activeFocus) {
                                                    timerView.activeSegment = 1;
                                                    selectAll();
                                                } else {
                                                    timerView.syncInputsFromPreset();
                                                }
                                            }
                                            onTextEdited: {
                                                timerView.commitInputsToPreset();
                                                if (text.length === 2) {
                                                    timerSecInput.forceActiveFocus();
                                                    timerSecInput.selectAll();
                                                }
                                            }
                                            Keys.onUpPressed: { timerView.adjustSegment(1, 1); selectAll(); }
                                            Keys.onDownPressed: { timerView.adjustSegment(1, -1); selectAll(); }
                                            Keys.onLeftPressed: { timerHourInput.forceActiveFocus(); timerHourInput.selectAll(); }
                                            Keys.onRightPressed: { timerSecInput.forceActiveFocus(); timerSecInput.selectAll(); }
                                            Keys.onTabPressed: { timerSecInput.forceActiveFocus(); timerSecInput.selectAll(); }
                                            Keys.onReturnPressed: { timerView.commitInputsToPreset(); root.togglePrimaryAction(); }
                                            Keys.onEnterPressed: { timerView.commitInputsToPreset(); root.togglePrimaryAction(); }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "MIN"
                                            font.family: "SF Compact Text"
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            font.pixelSize: root.s(8.5)
                                            color: root.cSubtext0
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        onWheel: wheel => {
                                            timerView.activeSegment = 1;
                                            timerView.adjustSegment(1, wheel.angleDelta.y > 0 ? 1 : -1);
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ":"
                                    font.family: "JetBrainsMono"
                                    font.weight: Font.Bold
                                    font.pixelSize: root.s(26)
                                    color: Qt.alpha(root.cSubtext0, 0.4)
                                }

                                // SECONDS
                                Rectangle {
                                    width: root.s(76)
                                    height: root.s(76)
                                    radius: root.s(10)
                                    color: (timerSecInput.activeFocus || timerView.activeSegment === 2)
                                        ? Qt.alpha(root.cMauve, 0.16)
                                        : Qt.alpha(root.cMantle, 0.65)
                                    border.width: 1
                                    border.color: (timerSecInput.activeFocus || timerView.activeSegment === 2)
                                        ? Qt.alpha(root.cMauve, 0.55)
                                        : root.hairline
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 0

                                        TextInput {
                                            id: timerSecInput
                                            width: root.s(64)
                                            horizontalAlignment: Text.AlignHCenter
                                            text: Math.floor((stateCache.timerPresetMs % 60000) / 1000).toString().padStart(2, "0")
                                            font.family: "JetBrainsMono"
                                            font.weight: Font.Bold
                                            font.pixelSize: root.s(30)
                                            color: (activeFocus || timerView.activeSegment === 2) ? root.cMauve : root.cText
                                            selectionColor: Qt.alpha(root.cMauve, 0.35)
                                            selectedTextColor: root.cText
                                            maximumLength: 2
                                            validator: IntValidator { bottom: 0; top: 59 }
                                            onActiveFocusChanged: {
                                                if (activeFocus) {
                                                    timerView.activeSegment = 2;
                                                    selectAll();
                                                } else {
                                                    timerView.syncInputsFromPreset();
                                                }
                                            }
                                            onTextEdited: timerView.commitInputsToPreset()
                                            Keys.onUpPressed: { timerView.adjustSegment(2, 1); selectAll(); }
                                            Keys.onDownPressed: { timerView.adjustSegment(2, -1); selectAll(); }
                                            Keys.onLeftPressed: { timerMinInput.forceActiveFocus(); timerMinInput.selectAll(); }
                                            Keys.onTabPressed: { timerHourInput.forceActiveFocus(); timerHourInput.selectAll(); }
                                            Keys.onReturnPressed: { timerView.commitInputsToPreset(); root.togglePrimaryAction(); }
                                            Keys.onEnterPressed: { timerView.commitInputsToPreset(); root.togglePrimaryAction(); }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "SEC"
                                            font.family: "SF Compact Text"
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            font.pixelSize: root.s(8.5)
                                            color: root.cSubtext0
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        onWheel: wheel => {
                                            timerView.activeSegment = 2;
                                            timerView.adjustSegment(2, wheel.angleDelta.y > 0 ? 1 : -1);
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.isTimerIdle
                                Layout.alignment: Qt.AlignHCenter
                                text: "Click to type time, scroll, or press Enter"
                                font.family: "SF Compact Text"
                                font.pixelSize: root.s(10)
                                color: root.cOverlay0
                            }

                            Item { Layout.fillHeight: true }

                            // Linear progress bar
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: root.s(5)
                                radius: root.s(3)
                                color: root.trackBg

                                Rectangle {
                                    readonly property real prog: {
                                        if (stateCache.timerRinging) return 1.0;
                                        if (stateCache.timerPresetMs <= 0) return 0.0;
                                        return Math.max(0, Math.min(1, stateCache.timerRemainingMs / stateCache.timerPresetMs));
                                    }
                                    width: parent.width * prog
                                    height: parent.height
                                    radius: parent.radius
                                    color: root.timerAccent
                                }
                            }
                        }
                    }

                    // Preset chips (idle) OR Extend chips (running/paused)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: root.s(28)
                        spacing: root.s(6)

                        Repeater {
                            model: root.isTimerIdle
                                ? [
                                    { label: "5m", ms: 300000, extend: false },
                                    { label: "10m", ms: 600000, extend: false },
                                    { label: "25m", ms: 1500000, extend: false }
                                ]
                                : [
                                    { label: "+1m", ms: 60000, extend: true },
                                    { label: "+5m", ms: 300000, extend: true }
                                ]
                            Rectangle {
                                readonly property bool selected: !modelData.extend && stateCache.timerPresetMs === modelData.ms
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: root.s(7)
                                color: selected
                                    ? Qt.alpha(root.cMauve, 0.22)
                                    : (chipMouse.containsMouse ? Qt.alpha(root.cText, 0.09) : Qt.alpha(root.cMantle, 0.65))
                                border.width: 1
                                border.color: selected ? Qt.alpha(root.cMauve, 0.48) : root.hairline
                                scale: chipMouse.pressed ? 0.94 : 1.0
                                Behavior on color { ColorAnimation { duration: 150 } }
                                Behavior on border.color { ColorAnimation { duration: 150 } }
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: "JetBrainsMono"
                                    font.bold: selected || modelData.extend
                                    font.pixelSize: root.s(11)
                                    color: selected ? root.cMauve : root.cText
                                }

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.extend) root.extendTimer(modelData.ms);
                                        else root.setTimerPreset(modelData.ms);
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Control Bar
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: false
                        spacing: root.s(10)

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            iconText: "\uF0E2"
                            onClicked: root.resetTimer()
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            primary: true
                            accentColor: root.timerAccent
                            iconText: stateCache.timerRinging ? "\uF00C" : (root.isTimerRunning ? "\uF04C" : "\uF04B")
                            labelText: stateCache.timerRinging ? "Dismiss" : (root.isTimerRunning ? "Pause" : "Start")
                            onClicked: root.togglePrimaryAction()
                        }
                    }
                }
            }

            // =================================================
            // 2. STOPWATCH VIEW
            // =================================================
            Item {
                id: stopwatchView
                anchors.fill: parent
                visible: stateCache.activeMode === 1

                readonly property bool hasLaps: root.swLapData.length > 0
                readonly property real currentLapMs: {
                    let prevTotal = hasLaps ? root.swLapData[root.swLapData.length - 1].total : 0;
                    return Math.max(0, stateCache.swDisplayMs - prevTotal);
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: root.s(8)

                    // Hero Glass Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: !stopwatchView.hasLaps
                        Layout.preferredHeight: stopwatchView.hasLaps ? root.s(104) : root.s(180)
                        radius: root.s(12)
                        color: root.cardBg
                        border.width: 1
                        border.color: root.hairline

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
                                GradientStop { position: 0.5; color: Qt.alpha(root.cTeal, 0.55) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(12)
                            spacing: root.s(4)

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false

                                Rectangle {
                                    Layout.preferredHeight: root.s(18)
                                    Layout.preferredWidth: swStatusLbl.implicitWidth + root.s(10)
                                    radius: root.s(5)
                                    color: Qt.alpha(root.cTeal, 0.16)
                                    border.width: 1
                                    border.color: Qt.alpha(root.cTeal, 0.36)

                                    Text {
                                        id: swStatusLbl
                                        anchors.centerIn: parent
                                        text: root.isSwRunning ? "RUNNING" : (stateCache.swDisplayMs > 0 ? "PAUSED" : "READY")
                                        font.family: "SF Compact Text"
                                        font.bold: true
                                        font.pixelSize: root.s(8.5)
                                        color: root.cTeal
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "Lap #" + (root.swLapData.length + 1) + "  +" + root.formatTime(stopwatchView.currentLapMs, true)
                                    font.family: "JetBrainsMono"
                                    font.pixelSize: root.s(10)
                                    color: root.cSubtext0
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.formatTime(stateCache.swDisplayMs, true)
                                font.family: "JetBrainsMono"
                                font.weight: Font.Bold
                                font.pixelSize: stopwatchView.hasLaps ? root.s(30) : root.s(42)
                                color: root.cText
                            }

                            Item { Layout.fillHeight: true }

                            // 60-second sweep bar
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: root.s(4)
                                radius: root.s(2)
                                color: root.trackBg

                                Rectangle {
                                    width: parent.width * ((stateCache.swDisplayMs % 60000) / 60000)
                                    height: parent.height
                                    radius: parent.radius
                                    color: root.cTeal
                                }
                            }
                        }
                    }

                    // Lap List
                    ListView {
                        id: lapList
                        visible: stopwatchView.hasLaps
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        model: root.swLapData.length
                        spacing: root.s(5)
                        clip: true

                        delegate: Rectangle {
                            readonly property int trueIdx: root.swLapData.length - 1 - index
                            readonly property var lapItem: root.swLapData[trueIdx]
                            readonly property bool isBest: root.lapExtremes.best === trueIdx
                            readonly property bool isWorst: root.lapExtremes.worst === trueIdx

                            width: lapList.width
                            height: root.s(32)
                            radius: root.s(8)
                            color: isBest
                                ? Qt.alpha(root.cGreen, 0.11)
                                : (isWorst ? Qt.alpha(root.cRed, 0.11) : Qt.alpha(root.cMantle, 0.6))
                            border.width: 1
                            border.color: isBest
                                ? Qt.alpha(root.cGreen, 0.35)
                                : (isWorst ? Qt.alpha(root.cRed, 0.35) : root.hairline)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(10)
                                anchors.rightMargin: root.s(10)
                                spacing: root.s(6)

                                Text {
                                    text: "Lap " + (trueIdx + 1)
                                    font.family: "JetBrainsMono"
                                    font.bold: true
                                    font.pixelSize: root.s(11)
                                    color: isBest ? root.cGreen : (isWorst ? root.cRed : root.cSubtext0)
                                }

                                Rectangle {
                                    visible: isBest || isWorst
                                    width: badgeLbl.implicitWidth + root.s(8)
                                    height: root.s(16)
                                    radius: root.s(4)
                                    color: isBest ? Qt.alpha(root.cGreen, 0.2) : Qt.alpha(root.cRed, 0.2)
                                    Text {
                                        id: badgeLbl
                                        anchors.centerIn: parent
                                        text: isBest ? "FAST" : "SLOW"
                                        font.family: "SF Compact Text"
                                        font.bold: true
                                        font.pixelSize: root.s(8)
                                        color: isBest ? root.cGreen : root.cRed
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: lapItem ? "+" + root.formatTime(lapItem.diff, true) : ""
                                    font.family: "JetBrainsMono"
                                    font.pixelSize: root.s(11)
                                    color: isBest ? root.cGreen : (isWorst ? root.cRed : root.cTeal)
                                }

                                Text {
                                    text: lapItem ? root.formatTime(lapItem.total, true) : ""
                                    font.family: "JetBrainsMono"
                                    font.bold: true
                                    font.pixelSize: root.s(11)
                                    color: root.cText
                                }
                            }
                        }
                    }

                    // Bottom Control Bar
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: false
                        spacing: root.s(10)

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            iconText: root.isSwRunning ? "\uF024" : "\uF0E2"
                            onClicked: {
                                if (root.isSwRunning) root.recordLap();
                                else root.resetStopwatch();
                            }
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            primary: true
                            accentColor: root.cTeal
                            iconText: root.isSwRunning ? "\uF04C" : "\uF04B"
                            labelText: root.isSwRunning ? "Pause" : "Start"
                            onClicked: root.togglePrimaryAction()
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            visible: stopwatchView.hasLaps
                            highlighted: root.copiedFlash
                            accentColor: root.cGreen
                            iconText: root.copiedFlash ? "\uF00C" : "\uF0C5"
                            onClicked: root.copyLapsToClipboard()
                        }
                    }
                }
            }

            // =================================================
            // 3. POMODORO FOCUS VIEW
            // =================================================
            Item {
                id: pomodoroView
                anchors.fill: parent
                visible: stateCache.activeMode === 2

                property bool showSettings: false

                function updateSetting(key, delta, minVal, maxVal) {
                    stateCache[key] = Math.max(minVal, Math.min(maxVal, stateCache[key] + delta));
                    if (!root.isPomoRunning) {
                        stateCache.pomoRemainingMs = root.pomoCurrentLimitMs;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: root.s(10)

                    // Hero Glass Card OR Settings Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.s(12)
                        color: root.cardBg
                        border.width: 1
                        border.color: root.hairline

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
                                GradientStop { position: 0.5; color: Qt.alpha(root.pomoAccent, 0.6) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        // Main Focus View
                        ColumnLayout {
                            visible: !pomodoroView.showSettings
                            anchors.fill: parent
                            anchors.margins: root.s(14)
                            spacing: root.s(8)

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false

                                Rectangle {
                                    Layout.preferredHeight: root.s(20)
                                    Layout.preferredWidth: phaseBadgeLbl.implicitWidth + root.s(12)
                                    radius: root.s(5)
                                    color: Qt.alpha(root.pomoAccent, 0.16)
                                    border.width: 1
                                    border.color: Qt.alpha(root.pomoAccent, 0.36)

                                    Text {
                                        id: phaseBadgeLbl
                                        anchors.centerIn: parent
                                        text: root.pomoPhaseLabel
                                        font.family: "SF Compact Text"
                                        font.bold: true
                                        font.letterSpacing: 0.6
                                        font.pixelSize: root.s(9)
                                        color: root.pomoAccent
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "Done " + root.formatEta(stateCache.pomoRemainingMs)
                                    font.family: "JetBrainsMono"
                                    font.pixelSize: root.s(10.5)
                                    color: root.cSubtext0
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.formatTime(stateCache.pomoRemainingMs, false)
                                font.family: "JetBrainsMono"
                                font.weight: Font.Bold
                                font.pixelSize: root.s(48)
                                color: root.cText
                            }

                            // Cycle Progress Pills
                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: root.s(6)

                                Repeater {
                                    model: stateCache.pomoTargetSessions
                                    Rectangle {
                                        readonly property bool done: index < stateCache.pomoSessionsCount
                                        readonly property bool active: index === stateCache.pomoSessionsCount && stateCache.pomoState === 0
                                        width: active ? root.s(20) : root.s(8)
                                        height: root.s(6)
                                        radius: root.s(3)
                                        color: done
                                            ? root.pomoAccent
                                            : (active ? Qt.alpha(root.pomoAccent, 0.55) : Qt.alpha(root.cText, 0.14))
                                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: root.s(5)
                                radius: root.s(3)
                                color: root.trackBg

                                Rectangle {
                                    width: parent.width * (root.pomoCurrentLimitMs > 0 ? Math.max(0, Math.min(1, stateCache.pomoRemainingMs / root.pomoCurrentLimitMs)) : 0)
                                    height: parent.height
                                    radius: parent.radius
                                    color: root.pomoAccent
                                }
                            }
                        }

                        // Settings View
                        ColumnLayout {
                            visible: pomodoroView.showSettings
                            anchors.fill: parent
                            anchors.margins: root.s(14)
                            spacing: root.s(10)

                            Text {
                                text: "FOCUS INTERVALS"
                                font.family: "SF Compact Text"
                                font.bold: true
                                font.letterSpacing: 0.8
                                font.pixelSize: root.s(10)
                                color: root.pomoAccent
                            }

                            Repeater {
                                model: [
                                    { label: "Focus", unit: "m", target: "pomoWorkLimit", step: 5, min: 5, max: 60 },
                                    { label: "Short Break", unit: "m", target: "pomoShortBreakLimit", step: 1, min: 1, max: 20 },
                                    { label: "Long Break", unit: "m", target: "pomoLongBreakLimit", step: 5, min: 5, max: 45 },
                                    { label: "Cycles", unit: "", target: "pomoTargetSessions", step: 1, min: 1, max: 8 }
                                ]
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(8)

                                    Text {
                                        text: modelData.label
                                        font.family: "SF Compact Text"
                                        font.pixelSize: root.s(12)
                                        color: root.cSubtext0
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: root.s(26)
                                        Layout.preferredHeight: root.s(26)
                                        radius: root.s(7)
                                        color: pMinus.containsMouse ? Qt.alpha(root.cText, 0.12) : Qt.alpha(root.cMantle, 0.7)
                                        border.width: 1
                                        border.color: root.hairline
                                        Text { anchors.centerIn: parent; text: "-"; color: root.cText; font.bold: true; font.pixelSize: root.s(14) }
                                        MouseArea {
                                            id: pMinus
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: pomodoroView.updateSetting(modelData.target, -modelData.step, modelData.min, modelData.max)
                                        }
                                    }

                                    Text {
                                        text: stateCache[modelData.target] + modelData.unit
                                        font.family: "JetBrainsMono"
                                        font.bold: true
                                        font.pixelSize: root.s(12)
                                        color: root.cText
                                        Layout.minimumWidth: root.s(36)
                                        horizontalAlignment: Text.AlignHCenter
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: root.s(26)
                                        Layout.preferredHeight: root.s(26)
                                        radius: root.s(7)
                                        color: pPlus.containsMouse ? Qt.alpha(root.cText, 0.12) : Qt.alpha(root.cMantle, 0.7)
                                        border.width: 1
                                        border.color: root.hairline
                                        Text { anchors.centerIn: parent; text: "+"; color: root.cText; font.bold: true; font.pixelSize: root.s(14) }
                                        MouseArea {
                                            id: pPlus
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: pomodoroView.updateSetting(modelData.target, modelData.step, modelData.min, modelData.max)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // Bottom Control Bar
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: false
                        spacing: root.s(10)

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            highlighted: pomodoroView.showSettings
                            accentColor: root.pomoAccent
                            iconText: "\uF013"
                            onClicked: pomodoroView.showSettings = !pomodoroView.showSettings
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            iconText: "\uF0E2"
                            onClicked: {
                                stateCache.pomoTargetEpoch = 0;
                                stateCache.pomoRemainingMs = root.pomoCurrentLimitMs;
                            }
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            primary: true
                            accentColor: root.pomoAccent
                            iconText: root.isPomoRunning ? "\uF04C" : "\uF04B"
                            labelText: root.isPomoRunning ? "Pause" : "Focus"
                            onClicked: root.togglePrimaryAction()
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            iconText: "\uF051"
                            onClicked: root.advancePomodoroPhase(true)
                        }
                    }
                }
            }

            // =================================================
            // 4. ALARMS VIEW (PERSISTENT + SNOOZE + NOTIFICATIONS)
            // =================================================
            Item {
                id: alarmView
                anchors.fill: parent
                visible: stateCache.activeMode === 3

                property int draftHour: 8
                property int draftMinute: 0
                property string draftLabel: "Alarm"
                property bool draftRepeatDaily: false
                property string editingAlarmId: ""
                property bool showCreator: false

                function openCreatorWithSmartDefault() {
                    let d = new Date(Date.now() + 5 * 60 * 1000);
                    let roundedMin = Math.ceil(d.getMinutes() / 5) * 5;
                    let h = d.getHours();
                    if (roundedMin >= 60) { roundedMin = 0; h = (h + 1) % 24; }
                    editingAlarmId = "";
                    draftHour = h;
                    draftMinute = roundedMin;
                    draftLabel = "Alarm";
                    draftRepeatDaily = false;
                    alarmHourInput.text = h.toString().padStart(2, "0");
                    alarmMinInput.text = roundedMin.toString().padStart(2, "0");
                    alarmLabelInput.text = "";
                    showCreator = true;
                    alarmHourInput.forceActiveFocus();
                    alarmHourInput.selectAll();
                }

                function openEditorForAlarm(id, h, m, lbl, isOneShot) {
                    editingAlarmId = id;
                    draftHour = h;
                    draftMinute = m;
                    draftLabel = lbl || "Alarm";
                    draftRepeatDaily = !isOneShot;
                    alarmHourInput.text = h.toString().padStart(2, "0");
                    alarmMinInput.text = m.toString().padStart(2, "0");
                    alarmLabelInput.text = (lbl && lbl !== "Alarm") ? lbl : "";
                    showCreator = true;
                    alarmHourInput.forceActiveFocus();
                    alarmHourInput.selectAll();
                }

                function commitDraftAlarm() {
                    let parsedH = parseInt(alarmHourInput.text);
                    let parsedM = parseInt(alarmMinInput.text);
                    let h = isNaN(parsedH) ? draftHour : Math.max(0, Math.min(23, parsedH));
                    let m = isNaN(parsedM) ? draftMinute : Math.max(0, Math.min(59, parsedM));
                    let lbl = alarmLabelInput.text.trim();
                    let finalLabel = lbl !== "" ? lbl : "Alarm";
                    let isOneShot = !draftRepeatDaily;
                    if (editingAlarmId !== "") {
                        root.updateAlarm(editingAlarmId, h, m, finalLabel, isOneShot);
                    } else {
                        root.addAlarm(h, m, finalLabel, isOneShot);
                    }
                    editingAlarmId = "";
                    showCreator = false;
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: root.s(8)

                    // Ringing Banner (visible when an alarm is actively firing)
                    Rectangle {
                        visible: stateCache.alarmRinging
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: root.s(54)
                        radius: root.s(10)
                        color: Qt.alpha(root.cRed, 0.18)
                        border.width: 1
                        border.color: Qt.alpha(root.cRed, 0.55)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(12)
                            anchors.rightMargin: root.s(10)
                            spacing: root.s(8)

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: stateCache.ringingAlarmTime + " · RINGING"
                                    font.family: "JetBrainsMono"
                                    font.bold: true
                                    font.pixelSize: root.s(12)
                                    color: root.cRed
                                }
                                Text {
                                    text: stateCache.ringingAlarmLabel
                                    font.family: "SF Compact Text"
                                    font.pixelSize: root.s(10.5)
                                    color: root.cText
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: root.s(58)
                                Layout.preferredHeight: root.s(28)
                                radius: root.s(7)
                                color: Qt.alpha(root.cMantle, 0.8)
                                border.width: 1
                                border.color: root.hairline
                                Text { anchors.centerIn: parent; text: "+5m"; font.family: "JetBrainsMono"; font.bold: true; font.pixelSize: root.s(11); color: root.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.snoozeWallAlarm(5) }
                            }

                            Rectangle {
                                Layout.preferredWidth: root.s(64)
                                Layout.preferredHeight: root.s(28)
                                radius: root.s(7)
                                color: root.cRed
                                Text { anchors.centerIn: parent; text: "Stop"; font.family: "SF Compact Text"; font.bold: true; font.pixelSize: root.s(11); color: root.cCrust }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.dismissWallAlarm() }
                            }
                        }
                    }

                    // Inline Alarm Creator Card
                    Rectangle {
                        visible: alarmView.showCreator
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.s(12)
                        color: root.cardBg
                        border.width: 1
                        border.color: root.hairline

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(14)
                            spacing: root.s(10)

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false

                                Text {
                                    text: alarmView.editingAlarmId !== "" ? "EDIT ALARM" : "NEW ALARM"
                                    font.family: "SF Compact Text"
                                    font.bold: true
                                    font.letterSpacing: 0.8
                                    font.pixelSize: root.s(10)
                                    color: root.cPeach
                                }

                                Item { Layout.fillWidth: true }

                                // Once vs Daily animated toggle pill
                                Rectangle {
                                    id: repeatBar
                                    Layout.preferredWidth: root.s(112)
                                    Layout.preferredHeight: root.s(24)
                                    radius: root.s(7)
                                    color: Qt.alpha(root.cMantle, 0.78)
                                    border.width: 1
                                    border.color: root.hairline

                                    Rectangle {
                                        y: root.s(2)
                                        height: parent.height - root.s(4)
                                        width: (parent.width - root.s(4)) / 2
                                        radius: root.s(5)
                                        x: root.s(2) + (alarmView.draftRepeatDaily ? width : 0)
                                        color: Qt.alpha(root.cPeach, 0.24)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cPeach, 0.5)
                                        Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                    }

                                    Row {
                                        anchors.fill: parent
                                        anchors.margins: root.s(2)

                                        Item {
                                            width: parent.width / 2
                                            height: parent.height
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Once"
                                                font.family: "SF Compact Text"
                                                font.bold: !alarmView.draftRepeatDaily
                                                font.pixelSize: root.s(10)
                                                color: !alarmView.draftRepeatDaily ? root.cPeach : root.cSubtext0
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: alarmView.draftRepeatDaily = false
                                            }
                                        }

                                        Item {
                                            width: parent.width / 2
                                            height: parent.height
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Daily"
                                                font.family: "SF Compact Text"
                                                font.bold: alarmView.draftRepeatDaily
                                                font.pixelSize: root.s(10)
                                                color: alarmView.draftRepeatDaily ? root.cPeach : root.cSubtext0
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: alarmView.draftRepeatDaily = true
                                            }
                                        }
                                    }
                                }
                            }

                            // Keyboard + Scrollable HH : MM picker
                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: root.s(10)

                                // Hour input
                                Rectangle {
                                    width: root.s(86)
                                    height: root.s(68)
                                    radius: root.s(10)
                                    color: alarmHourInput.activeFocus ? Qt.alpha(root.cPeach, 0.16) : Qt.alpha(root.cMantle, 0.7)
                                    border.width: 1
                                    border.color: alarmHourInput.activeFocus ? Qt.alpha(root.cPeach, 0.65) : root.hairline

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 0

                                        TextInput {
                                            id: alarmHourInput
                                            width: root.s(64)
                                            horizontalAlignment: Text.AlignHCenter
                                            text: alarmView.draftHour.toString().padStart(2, "0")
                                            font.family: "JetBrainsMono"
                                            font.bold: true
                                            font.pixelSize: root.s(30)
                                            color: root.cText
                                            selectionColor: Qt.alpha(root.cPeach, 0.35)
                                            selectedTextColor: root.cText
                                            maximumLength: 2
                                            validator: IntValidator { bottom: 0; top: 23 }
                                            onTextEdited: {
                                                let v = parseInt(text);
                                                if (!isNaN(v)) alarmView.draftHour = Math.max(0, Math.min(23, v));
                                                if (text.length === 2) {
                                                    alarmMinInput.forceActiveFocus();
                                                    alarmMinInput.selectAll();
                                                }
                                            }
                                            Keys.onUpPressed: {
                                                alarmView.draftHour = (alarmView.draftHour + 1) % 24;
                                                text = alarmView.draftHour.toString().padStart(2, "0");
                                                selectAll();
                                            }
                                            Keys.onDownPressed: {
                                                alarmView.draftHour = (alarmView.draftHour + 23) % 24;
                                                text = alarmView.draftHour.toString().padStart(2, "0");
                                                selectAll();
                                            }
                                            Keys.onRightPressed: { alarmMinInput.forceActiveFocus(); alarmMinInput.selectAll(); }
                                            Keys.onTabPressed: { alarmMinInput.forceActiveFocus(); alarmMinInput.selectAll(); }
                                            Keys.onReturnPressed: alarmView.commitDraftAlarm()
                                            Keys.onEnterPressed: alarmView.commitDraftAlarm()
                                            Keys.onEscapePressed: alarmView.showCreator = false
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "HOUR"
                                            font.family: "SF Compact Text"
                                            font.bold: true
                                            font.pixelSize: root.s(8.5)
                                            color: root.cSubtext0
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        onWheel: wheel => {
                                            let d = wheel.angleDelta.y > 0 ? 1 : -1;
                                            alarmView.draftHour = (alarmView.draftHour + d + 24) % 24;
                                            alarmHourInput.text = alarmView.draftHour.toString().padStart(2, "0");
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ":"
                                    font.family: "JetBrainsMono"
                                    font.bold: true
                                    font.pixelSize: root.s(28)
                                    color: root.cSubtext0
                                }

                                // Minute input
                                Rectangle {
                                    width: root.s(86)
                                    height: root.s(68)
                                    radius: root.s(10)
                                    color: alarmMinInput.activeFocus ? Qt.alpha(root.cPeach, 0.16) : Qt.alpha(root.cMantle, 0.7)
                                    border.width: 1
                                    border.color: alarmMinInput.activeFocus ? Qt.alpha(root.cPeach, 0.65) : root.hairline

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 0

                                        TextInput {
                                            id: alarmMinInput
                                            width: root.s(64)
                                            horizontalAlignment: Text.AlignHCenter
                                            text: alarmView.draftMinute.toString().padStart(2, "0")
                                            font.family: "JetBrainsMono"
                                            font.bold: true
                                            font.pixelSize: root.s(30)
                                            color: root.cText
                                            selectionColor: Qt.alpha(root.cPeach, 0.35)
                                            selectedTextColor: root.cText
                                            maximumLength: 2
                                            validator: IntValidator { bottom: 0; top: 59 }
                                            onTextEdited: {
                                                let v = parseInt(text);
                                                if (!isNaN(v)) alarmView.draftMinute = Math.max(0, Math.min(59, v));
                                            }
                                            Keys.onUpPressed: {
                                                alarmView.draftMinute = (alarmView.draftMinute + 1) % 60;
                                                text = alarmView.draftMinute.toString().padStart(2, "0");
                                                selectAll();
                                            }
                                            Keys.onDownPressed: {
                                                alarmView.draftMinute = (alarmView.draftMinute + 59) % 60;
                                                text = alarmView.draftMinute.toString().padStart(2, "0");
                                                selectAll();
                                            }
                                            Keys.onLeftPressed: { alarmHourInput.forceActiveFocus(); alarmHourInput.selectAll(); }
                                            Keys.onTabPressed: { alarmLabelInput.forceActiveFocus(); alarmLabelInput.selectAll(); }
                                            Keys.onReturnPressed: alarmView.commitDraftAlarm()
                                            Keys.onEnterPressed: alarmView.commitDraftAlarm()
                                            Keys.onEscapePressed: alarmView.showCreator = false
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "MIN"
                                            font.family: "SF Compact Text"
                                            font.bold: true
                                            font.pixelSize: root.s(8.5)
                                            color: root.cSubtext0
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        onWheel: wheel => {
                                            let d = wheel.angleDelta.y > 0 ? 1 : -1;
                                            alarmView.draftMinute = (alarmView.draftMinute + d + 60) % 60;
                                            alarmMinInput.text = alarmView.draftMinute.toString().padStart(2, "0");
                                        }
                                    }
                                }
                            }

                            // Label TextInput
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: root.s(32)
                                radius: root.s(8)
                                color: Qt.alpha(root.cMantle, 0.72)
                                border.width: 1
                                border.color: alarmLabelInput.activeFocus ? Qt.alpha(root.cPeach, 0.55) : root.hairline

                                Text {
                                    visible: alarmLabelInput.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: root.s(10)
                                    text: "Label (optional, e.g. Meeting)"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: root.s(11)
                                    color: root.cOverlay0
                                }

                                TextInput {
                                    id: alarmLabelInput
                                    anchors.fill: parent
                                    anchors.leftMargin: root.s(10)
                                    anchors.rightMargin: root.s(10)
                                    verticalAlignment: Text.AlignVCenter
                                    font.family: "SF Compact Text"
                                    font.pixelSize: root.s(11.5)
                                    color: root.cText
                                    selectionColor: Qt.alpha(root.cPeach, 0.35)
                                    selectedTextColor: root.cText
                                    clip: true
                                    Keys.onReturnPressed: alarmView.commitDraftAlarm()
                                    Keys.onEnterPressed: alarmView.commitDraftAlarm()
                                    Keys.onEscapePressed: alarmView.showCreator = false
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Rings " + root.formatAlarmCountdown(alarmView.draftHour, alarmView.draftMinute) + " · Type time & press Enter"
                                font.family: "SF Compact Text"
                                font.pixelSize: root.s(10)
                                color: root.cOverlay0
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // Saved Alarms List
                    Item {
                        visible: !alarmView.showCreator
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // Empty state
                        Rectangle {
                            visible: alarmModel.count === 0
                            anchors.fill: parent
                            radius: root.s(12)
                            color: root.cardBg
                            border.width: 1
                            border.color: root.hairline

                            Column {
                                anchors.centerIn: parent
                                spacing: root.s(6)

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "\uF0F3"
                                    font.family: root.iconFont
                                    font.pixelSize: root.s(24)
                                    color: Qt.alpha(root.cPeach, 0.65)
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "No alarms set"
                                    font.family: "SF Compact Text"
                                    font.bold: true
                                    font.pixelSize: root.s(13)
                                    color: root.cText
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Add an alarm to get a chime & critical notification"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: root.s(10.5)
                                    color: root.cSubtext0
                                }
                            }
                        }

                        ListView {
                            id: alarmList
                            visible: alarmModel.count > 0
                            anchors.fill: parent
                            model: alarmModel
                            spacing: root.s(6)
                            clip: true

                            delegate: Rectangle {
                                required property string alarmId
                                required property int hour
                                required property int minute
                                required property string label
                                required property bool isEnabled
                                required property bool oneShot
                                width: alarmList.width
                                height: root.s(54)
                                radius: root.s(10)
                                color: rowEditMouse.containsMouse ? Qt.alpha(root.cSurface1, 0.55) : root.cardBg
                                border.width: 1
                                border.color: isEnabled ? Qt.alpha(root.cPeach, 0.30) : root.hairline
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 180 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: root.s(12)
                                    anchors.rightMargin: root.s(10)
                                    spacing: root.s(10)

                                    // Clickable time/label area to edit alarm
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        ColumnLayout {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            spacing: root.s(1)

                                            Text {
                                                text: hour.toString().padStart(2, "0") + ":" + minute.toString().padStart(2, "0")
                                                font.family: "JetBrainsMono"
                                                font.bold: true
                                                font.pixelSize: root.s(19)
                                                color: isEnabled ? root.cText : root.cOverlay0
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }

                                            Text {
                                                text: {
                                                    let _tick = root.currentMinuteKey;
                                                    let base = label || "Alarm";
                                                    let modeStr = oneShot ? "Once" : "Daily";
                                                    return isEnabled
                                                        ? (base + " · " + modeStr + " · " + root.formatAlarmCountdown(hour, minute))
                                                        : (base + " · " + modeStr + " · Off");
                                                }
                                                font.family: "SF Compact Text"
                                                font.pixelSize: root.s(10)
                                                color: isEnabled ? root.cSubtext0 : root.cOverlay0
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        MouseArea {
                                            id: rowEditMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: alarmView.openEditorForAlarm(alarmId, hour, minute, label, oneShot)
                                        }
                                    }

                                    // On/Off animated pill switch (preserves delegate via ListModel!)
                                    Rectangle {
                                        Layout.preferredWidth: root.s(38)
                                        Layout.preferredHeight: root.s(22)
                                        radius: root.s(11)
                                        color: isEnabled ? Qt.alpha(root.cPeach, 0.32) : Qt.alpha(root.cMantle, 0.85)
                                        border.width: 1
                                        border.color: isEnabled ? Qt.alpha(root.cPeach, 0.65) : root.hairline
                                        scale: almSwitchMouse.pressed ? 0.93 : 1.0

                                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                                        Rectangle {
                                            width: almSwitchMouse.pressed ? root.s(17) : root.s(14)
                                            height: root.s(14)
                                            radius: root.s(7)
                                            y: root.s(4)
                                            x: isEnabled ? (parent.width - width - root.s(4)) : root.s(4)
                                            color: isEnabled ? root.cPeach : root.cSubtext0

                                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                                            Behavior on width { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }

                                        MouseArea {
                                            id: almSwitchMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleAlarm(alarmId)
                                        }
                                    }

                                    // Delete button
                                    Rectangle {
                                        Layout.preferredWidth: root.s(24)
                                        Layout.preferredHeight: root.s(24)
                                        radius: root.s(6)
                                        color: delMouse.containsMouse ? Qt.alpha(root.cRed, 0.2) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uF00D"
                                            font.family: root.iconFont
                                            font.pixelSize: root.s(11)
                                            color: delMouse.containsMouse ? root.cRed : root.cOverlay0
                                        }

                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.deleteAlarm(alarmId)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Control Bar
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: false
                        spacing: root.s(10)

                        WatchButton {
                            visible: alarmView.showCreator
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            iconText: "\uF00D"
                            onClicked: {
                                alarmView.editingAlarmId = "";
                                alarmView.showCreator = false;
                            }
                        }

                        WatchButton {
                            scaleFactor: root.s(1)
                            textColor: root.cText
                            mantleColor: root.cMantle
                            crustColor: root.cCrust
                            primary: true
                            accentColor: root.cPeach
                            iconText: alarmView.showCreator ? "\uF00C" : "\uF067"
                            labelText: alarmView.showCreator
                                ? (alarmView.editingAlarmId !== "" ? "Save" : "Save Alarm")
                                : "Add Alarm"
                            onClicked: {
                                if (alarmView.showCreator) {
                                    alarmView.commitDraftAlarm();
                                } else {
                                    alarmView.openCreatorWithSmartDefault();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
