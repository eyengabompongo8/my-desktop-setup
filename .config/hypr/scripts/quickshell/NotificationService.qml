pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "notifications/NotificationParser.js" as NotifParser

Item {
    id: root

    Caching { id: paths }

    ListModel { id: historyModel }
    ListModel { id: toastModel }
    ListModel { id: actionToastModel }

    property var liveNotifs: ({})
    property int _popupCounter: 0
    property var _counters: ({ instance: 0 })
    property var _toastTimers: ({})
    property var _toastHoverSources: ({})
    property var _actionToastTimers: ({})
    property var _actionToastHoverSources: ({})
    property double _lastTickMs: 0
    property bool isStartup: true

    property bool isRightWidgetOpen: false
    property bool isNotifWidgetOpen: false
    property real rightIslandBottomY: 54

    readonly property alias history: historyModel
    readonly property alias toasts: toastModel
    readonly property alias actionToasts: actionToastModel
    property int unseenCount: 0
    readonly property int unreadCount: unseenCount

    signal newToastReceived(int uid)
    signal inPlaceNotificationReceived(int uid, string appName)

    function nextInstanceId() {
        root._counters.instance++;
        return "toast_inst_" + root._counters.instance;
    }

    function _initTimerState(timerMap, uid, timeoutMs) {
        timerMap[uid] = {
            timeoutMs: timeoutMs,
            progress: 1.0,
            hovered: false,
            busy: false,
            resetting: false,
            resetStart: 1.0,
            resetElapsed: 0
        };
    }

    function _cleanupTimerState(timerMap, hoverMap, uid) {
        if (timerMap[uid]) delete timerMap[uid];
        if (hoverMap[uid]) delete hoverMap[uid];
    }

    function _ensureToastTicker() {
        if (!toastTicker.running) {
            root._lastTickMs = Date.now();
            toastTicker.running = true;
        }
    }

    function _setHoveredInMap(timerMap, hoverMap, uid, sourceId, hovered) {
        let state = timerMap[uid];
        if (!state) return;

        if (!hoverMap[uid]) hoverMap[uid] = {};
        if (hovered) {
            hoverMap[uid][sourceId] = true;
        } else {
            delete hoverMap[uid][sourceId];
        }

        let nowHovered = Object.keys(hoverMap[uid]).length > 0;
        if (state.hovered === nowHovered) return;
        state.hovered = nowHovered;

        if (state.timeoutMs <= 0 || state.busy) return;

        if (nowHovered) {
            if (state.progress < 1.0) {
                state.resetting = true;
                state.resetStart = state.progress;
                state.resetElapsed = 0;
                root._ensureToastTicker();
            }
        } else {
            root._ensureToastTicker();
        }
    }

    function setToastHovered(uid, sourceId, hovered) {
        _setHoveredInMap(root._toastTimers, root._toastHoverSources, uid, sourceId, hovered);
    }

    function setToastBusy(uid, busy) {
        let state = root._toastTimers[uid];
        if (!state) return;
        state.busy = busy;
        if (!busy && state.timeoutMs > 0) {
            root._ensureToastTicker();
        }
    }

    function setActionToastHovered(uid, sourceId, hovered) {
        _setHoveredInMap(root._actionToastTimers, root._actionToastHoverSources, uid, sourceId, hovered);
    }

    function _stepModelTimers(listModel, timerMap, hoverMap, dt) {
        let anyActive = false;
        const resetDurationMs = 320.0;

        for (let i = listModel.count - 1; i >= 0; i--) {
            let item = listModel.get(i);
            if (!item) continue;
            let uid = item.uid;
            let state = timerMap[uid];
            if (!state || state.timeoutMs <= 0 || state.busy) continue;

            if (state.hovered) {
                if (state.progress < 1.0) {
                    state.resetElapsed += dt;
                    let t = Math.min(1.0, state.resetElapsed / resetDurationMs);
                    let eased = 1.0 - Math.pow(1.0 - t, 3);
                    state.progress = state.resetStart + (1.0 - state.resetStart) * eased;
                    if (t >= 1.0) {
                        state.progress = 1.0;
                        state.resetting = false;
                    } else {
                        anyActive = true;
                    }
                    listModel.setProperty(i, "timerProgress", state.progress);
                }
            } else if (state.resetting) {
                state.resetElapsed += dt;
                let t = Math.min(1.0, state.resetElapsed / resetDurationMs);
                let eased = 1.0 - Math.pow(1.0 - t, 3);
                state.progress = state.resetStart + (1.0 - state.resetStart) * eased;
                if (t >= 1.0) {
                    state.progress = 1.0;
                    state.resetting = false;
                }
                listModel.setProperty(i, "timerProgress", state.progress);
                anyActive = true;
            } else {
                state.progress = Math.max(0.0, state.progress - (dt / state.timeoutMs));
                listModel.setProperty(i, "timerProgress", state.progress);
                if (state.progress <= 0.0) {
                    _cleanupTimerState(timerMap, hoverMap, uid);
                    listModel.remove(i);
                } else {
                    anyActive = true;
                }
            }
        }

        return anyActive;
    }

    Timer {
        id: toastTicker
        interval: 16
        repeat: true
        running: false
        onTriggered: {
            let now = Date.now();
            let dt = Math.min(100, Math.max(0, now - root._lastTickMs));
            root._lastTickMs = now;

            let toastActive = root._stepModelTimers(toastModel, root._toastTimers, root._toastHoverSources, dt);
            let actionActive = root._stepModelTimers(actionToastModel, root._actionToastTimers, root._actionToastHoverSources, dt);
            if (!toastActive && !actionActive) {
                toastTicker.running = false;
            }
        }
    }

    function dismissAllToasts() {
        root._toastTimers = ({});
        root._toastHoverSources = ({});
        toastModel.clear();
    }

    function recountUnseen() {
        let count = 0;
        for (let i = 0; i < historyModel.count; i++) {
            let item = historyModel.get(i);
            if (item && !item.seen) count++;
        }
        unseenCount = count;
    }

    Timer {
        interval: 600
        running: true
        onTriggered: root.isStartup = false
    }

    function removeToast(uid) {
        _cleanupTimerState(root._toastTimers, root._toastHoverSources, uid);
        for (let i = 0; i < toastModel.count; i++) {
            if (toastModel.get(i).uid === uid) {
                toastModel.remove(i);
                break;
            }
        }
    }

    function markAsSeen(uid) {
        for (let i = 0; i < historyModel.count; i++) {
            if (historyModel.get(i).uid === uid) {
                if (!historyModel.get(i).seen) {
                    historyModel.setProperty(i, "seen", true);
                    recountUnseen();
                }
                break;
            }
        }
    }

    function markGroupAsSeen(appName) {
        let changed = false;
        for (let i = 0; i < historyModel.count; i++) {
            let item = historyModel.get(i);
            if (item.appName === appName && !item.seen) {
                historyModel.setProperty(i, "seen", true);
                changed = true;
            }
        }
        if (changed) recountUnseen();
    }

    function markAllAsSeen() {
        for (let i = 0; i < historyModel.count; i++) {
            historyModel.setProperty(i, "seen", true);
        }
        recountUnseen();
    }

    function getGroupUnseenCount(appName) {
        let count = 0;
        for (let i = 0; i < historyModel.count; i++) {
            let item = historyModel.get(i);
            if (item.appName === appName && !item.seen) count++;
        }
        return count;
    }

    property bool groupByApp: true

    Process {
        id: groupByAppPoller
        command: ["bash", "-c", "cat '" + paths.getCacheDir("notifications") + "/group_by_app' 2>/dev/null || echo '1'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let val = this.text.trim();
                let enabled = (val !== "0");
                if (root.groupByApp !== enabled) {
                    root.groupByApp = enabled;
                    root.reorderHistory(enabled);
                }
            }
        }
    }

    function toggleGroupByApp() {
        setGroupByApp(!root.groupByApp);
    }

    function setGroupByApp(enabled) {
        if (root.groupByApp === enabled) return;
        root.groupByApp = enabled;
        reorderHistory(enabled);
        Quickshell.execDetached(["bash", "-c", "mkdir -p '" + paths.getCacheDir("notifications") + "' && echo '" + (enabled ? "1" : "0") + "' > '" + paths.getCacheDir("notifications") + "/group_by_app'"]);
    }

    function reorderHistory(isGrouped) {
        if (historyModel.count <= 1) return;

        let items = [];
        for (let i = 0; i < historyModel.count; i++) {
            items.push(historyModel.get(i));
        }

        let targetUids = NotifParser.computeTargetOrderUids(items, isGrouped);

        for (let targetIdx = 0; targetIdx < targetUids.length; targetIdx++) {
            let desiredUid = targetUids[targetIdx];
            if (historyModel.get(targetIdx).uid !== desiredUid) {
                for (let curIdx = targetIdx + 1; curIdx < historyModel.count; curIdx++) {
                    if (historyModel.get(curIdx).uid === desiredUid) {
                        historyModel.move(curIdx, targetIdx, 1);
                        break;
                    }
                }
            }
        }
    }

    function addHistory(notifData) {
        if (!root.groupByApp) {
            historyModel.insert(0, notifData);
        } else {
            let app = notifData.appName;
            let indices = [];

            for (let i = 0; i < historyModel.count; i++) {
                let item = historyModel.get(i);
                if (item && item.appName === app) {
                    indices.push(i);
                }
            }

            if (indices.length > 0) {
                let alreadyAtTop = true;
                for (let k = 0; k < indices.length; k++) {
                    if (indices[k] !== k) {
                        alreadyAtTop = false;
                        break;
                    }
                }

                if (!alreadyAtTop) {
                    for (let k = 0; k < indices.length; k++) {
                        historyModel.move(indices[k], k, 1);
                    }
                }
            }

            historyModel.insert(0, notifData);
        }
        recountUnseen();
        updateNotifCountFile();
    }

    function removeHistory(uid) {
        let notifObj = liveNotifs[uid];
        if (notifObj && notifObj.tracked) {
            notifObj.tracked = false;
        }
        for (let i = 0; i < historyModel.count; i++) {
            if (historyModel.get(i).uid === uid) {
                if (liveNotifs[uid]) delete liveNotifs[uid];
                historyModel.remove(i);
                break;
            }
        }
        removeToast(uid);
        recountUnseen();
        updateNotifCountFile();
    }

    function clearAllHistory() {
        for (let key in liveNotifs) {
            if (liveNotifs[key] && liveNotifs[key].tracked) {
                liveNotifs[key].tracked = false;
            }
            delete liveNotifs[key];
        }
        historyModel.clear();
        root._toastTimers = ({});
        root._toastHoverSources = ({});
        toastModel.clear();
        unseenCount = 0;
        updateNotifCountFile();
    }

    function clearGroup(appName) {
        for (let i = historyModel.count - 1; i >= 0; i--) {
            if (historyModel.get(i).appName === appName) {
                let uid = historyModel.get(i).uid;
                if (liveNotifs[uid]) {
                    if (liveNotifs[uid].tracked) liveNotifs[uid].tracked = false;
                    delete liveNotifs[uid];
                }
                historyModel.remove(i);
            }
        }
        for (let i = toastModel.count - 1; i >= 0; i--) {
            if (toastModel.get(i).appName === appName) {
                _cleanupTimerState(root._toastTimers, root._toastHoverSources, toastModel.get(i).uid);
                toastModel.remove(i);
            }
        }
        recountUnseen();
        updateNotifCountFile();
    }

    function getGroupCount(appName) {
        let count = 0;
        for (let i = 0; i < historyModel.count; i++) {
            if (historyModel.get(i).appName === appName) count++;
        }
        return count;
    }

    function focusApp(appName, desktopEntry, senderPid, summary) {
        let app = (appName || "").trim();
        let entry = (desktopEntry || "").trim();
        let pid = senderPid ? String(senderPid) : "0";
        let sum = (summary || "").trim();
        if (!app && !entry && pid === "0") return;
        Quickshell.execDetached(["bash", paths.home + "/.config/hypr/scripts/focus_app.sh", app, entry, pid, sum]);
    }

    function invokeAction(uid, actionId) {
        markAsSeen(uid);
        let n = liveNotifs[uid];
        if (n && n.actions) {
            let targetId = String(actionId);
            for (let i = 0; i < n.actions.length; i++) {
                let act = n.actions[i];
                if (!act) continue;
                let actKey = (typeof act === "string") ? act : (act.identifier !== undefined ? act.identifier : (act.key !== undefined ? act.key : (act.id !== undefined ? act.id : "")));
                if (String(actKey) === targetId) {
                    if (typeof act.invoke === "function") act.invoke();
                    break;
                }
            }
        }
        removeHistory(uid);
    }

    function activateCard(appName, desktopEntry, uid, senderPid, summary) {
        markAsSeen(uid);
        let n = liveNotifs[uid];
        if (n && n.actions) {
            for (let i = 0; i < n.actions.length; i++) {
                let act = n.actions[i];
                if (!act) continue;
                let actKey = (typeof act === "string") ? act : (act.identifier !== undefined ? act.identifier : (act.key !== undefined ? act.key : (act.id !== undefined ? act.id : "")));
                if (String(actKey) === "default" && typeof act.invoke === "function") {
                    act.invoke();
                    break;
                }
            }
        }
        focusApp(appName, desktopEntry, senderPid, summary);
        removeHistory(uid);
    }

    function removeActionToast(uid) {
        _cleanupTimerState(root._actionToastTimers, root._actionToastHoverSources, uid);
        for (let i = 0; i < actionToastModel.count; i++) {
            if (actionToastModel.get(i).uid === uid) {
                actionToastModel.remove(i);
                break;
            }
        }
    }

    function dismissAllActionToasts() {
        root._actionToastTimers = ({});
        root._actionToastHoverSources = ({});
        actionToastModel.clear();
    }

    function activateLatestNotification() {
        let target = null;
        if (toastModel.count > 0) {
            target = toastModel.get(0);
        } else if (historyModel.count > 0) {
            target = historyModel.get(0);
        }
        if (!target) return;

        let uid = target.uid;
        let appName = target.appName || "System";
        let desktopEntry = target.desktopEntry || "";
        let senderPid = target.senderPid || 0;
        let summary = target.summary || "";
        let body = target.body || "";
        let iconPath = target.iconPath || "";
        let imagePath = target.imagePath || "";

        // Trigger action & focus
        activateCard(appName, desktopEntry, uid, senderPid, summary);

        // Spawn separate mauve action pop-out
        root._popupCounter++;
        let actionUid = root._popupCounter;
        root._initTimerState(root._actionToastTimers, actionUid, 4000);
        actionToastModel.insert(0, {
            "uid": actionUid,
            "sourceUid": uid,
            "appName": appName,
            "summary": summary,
            "body": body,
            "iconPath": iconPath,
            "imagePath": imagePath,
            "desktopEntry": desktopEntry,
            "senderPid": senderPid,
            "timestamp": Date.now(),
            "actionPerformed": true,
            "timerProgress": 1.0
        });
        root._ensureToastTicker();
    }

    function updateNotifCountFile() {
        let cnt = historyModel.count;
        Quickshell.execDetached(["bash", "-c", "mkdir -p " + paths.runDir + " && echo '" + cnt + "' > " + paths.runDir + "/notif_count"]);
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: (n) => {
            n.tracked = true;

            root._popupCounter++;
            let currentUid = root._popupCounter;

            root.liveNotifs[currentUid] = n;

            let notifData = NotifParser.extractNotificationData(n, currentUid);

            // Always add to history (grouped by application)
            root.addHistory(notifData);

            // Ignore notifications replayed from the previous generation on reload (or during initial startup)
            if (!n.lastGeneration && !root.isStartup) {
                SoundService.playNotification();
                if (!root.isNotifWidgetOpen) {
                    let timeoutMs = notifData.urgency === 2 ? 0 : 5000;
                    root._initTimerState(root._toastTimers, currentUid, timeoutMs);
                    let toastData = Object.assign({}, notifData, { "timerProgress": 1.0 });
                    toastModel.insert(0, toastData);
                    if (timeoutMs > 0) root._ensureToastTicker();
                    root.newToastReceived(currentUid);
                } else {
                    root.inPlaceNotificationReceived(currentUid, notifData.appName);
                }
            }
        }
    }
}
