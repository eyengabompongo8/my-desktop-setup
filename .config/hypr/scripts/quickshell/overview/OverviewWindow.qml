pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"
import "../WindowRegistry.js" as LayoutMath

Scope {
    id: overviewScope

    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color red: _theme.red || "#f38ba8"
    readonly property color green: _theme.green || "#a6e3a1"
    readonly property color blue: _theme.blue || "#89b4fa"
    readonly property color yellow: _theme.yellow || "#f9e2af"
    readonly property color overlay1: _theme.overlay1 || "#7f849c"

    readonly property color cardBg: Qt.alpha(overviewScope.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(overviewScope.surface1, 0.65)
    readonly property color hairline: Qt.alpha(overviewScope.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(overviewScope.text, 0.16)

    property bool isOpen: false
    property bool isHoldMode: false
    property bool showEmptyWorkspaces: false
    property int workspaceCount: 8
    property int activeWorkspaceId: 1
    property int selectedIndex: 0
    property bool isUserSelecting: false
    property real monWidth: 1920
    property real monHeight: 1080
    property string targetMonitor: ""
    property var workspacesData: []
    property int toplevelRevision: 0

    // Monocle window aspect ratio (usable workspace area: monWidth / usable height)
    readonly property real monocleRatio: (overviewScope.monWidth > 0 && overviewScope.monHeight > 60)
        ? ((overviewScope.monWidth - 12) / (overviewScope.monHeight - 68))
        : (16.0 / 9.0)

    // Drag & Drop State Tracking
    property string draggedWindowAddress: ""
    property int draggedFromWs: 0
    property bool isDragging: false
    property bool isOverTrash: false
    property int draggedWorkspaceId: 0
    property bool isDraggingWorkspace: false
    property bool isOverTrashWs: false

    readonly property string activeScreenName: {
        if (overviewScope.targetMonitor !== "") {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === overviewScope.targetMonitor) {
                    return overviewScope.targetMonitor;
                }
            }
        }
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            for (let j = 0; j < Quickshell.screens.length; j++) {
                if (Quickshell.screens[j].name === Hyprland.focusedMonitor.name) {
                    return Hyprland.focusedMonitor.name;
                }
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "";
    }

    readonly property var iconOverrides: ({
        "zen": "zen-browser",
        "code": "com.visualstudio.code",
        "code-oss": "com.visualstudio.code.oss",
        "obs": "com.obsproject.Studio"
    })

    function resolveIcon(cls) {
        if (!cls) return "application-x-executable";
        let raw = cls.toString().trim();
        let key = raw.toLowerCase();
        if (overviewScope.iconOverrides[key]) return overviewScope.iconOverrides[key];

        if (typeof DesktopEntries !== "undefined") {
            let entry = DesktopEntries.heuristicLookup(raw) || DesktopEntries.byId(raw) || DesktopEntries.byId(key);
            if (entry && entry.icon) return entry.icon;

            if (DesktopEntries.applications && DesktopEntries.applications.values) {
                let apps = DesktopEntries.applications.values;
                for (let i = 0; i < apps.length; i++) {
                    let app = apps[i];
                    if (app && app.startupClass && app.startupClass.toLowerCase() === key) {
                        if (app.icon) return app.icon;
                    }
                }
            }
        }

        if (key.indexOf(".") !== -1) {
            let parts = key.split(".");
            let last = parts[parts.length - 1];
            if (overviewScope.iconOverrides[last]) return overviewScope.iconOverrides[last];
            if (typeof DesktopEntries !== "undefined") {
                let entry = DesktopEntries.heuristicLookup(last) || DesktopEntries.byId(last);
                if (entry && entry.icon) return entry.icon;
                if (DesktopEntries.applications && DesktopEntries.applications.values) {
                    let apps = DesktopEntries.applications.values;
                    for (let i = 0; i < apps.length; i++) {
                        let app = apps[i];
                        if (app && (app.id.toLowerCase() === last || (app.name && app.name.toLowerCase() === last))) {
                            if (app.icon) return app.icon;
                        }
                    }
                }
            }
            if (last && last.length > 2) return last;
        }

        return key;
    }

    function computeVirtualTilingBounds(windows, monW, monH) {
        let n = windows.length;
        if (n === 0) return;
        let gap = 12;

        function splitRect(rect, count) {
            if (count === 1) return [rect];
            let x = rect[0], y = rect[1], w = rect[2], h = rect[3];
            if (count === 2) {
                if (w >= h) {
                    let w1 = Math.max(100, Math.floor((w - gap) / 2));
                    let w2 = Math.max(100, w - w1 - gap);
                    return [[x, y, w1, h], [x + w1 + gap, y, w2, h]];
                } else {
                    let h1 = Math.max(80, Math.floor((h - gap) / 2));
                    let h2 = Math.max(80, h - h1 - gap);
                    return [[x, y, w, h1], [x, y + h1 + gap, w, h2]];
                }
            }
            let half = Math.floor(count / 2);
            let rest = count - half;
            if (w >= h) {
                let w1 = Math.max(100, Math.floor((w - gap) / 2));
                let w2 = Math.max(100, w - w1 - gap);
                return splitRect([x, y, w1, h], half).concat(splitRect([x + w1 + gap, y, w2, h], rest));
            } else {
                let h1 = Math.max(80, Math.floor((h - gap) / 2));
                let h2 = Math.max(80, h - h1 - gap);
                return splitRect([x, y, w, h1], half).concat(splitRect([x, y + h1 + gap, w, h2], rest));
            }
        }

        let rects = splitRect([0, 0, monW, monH], n);
        for (let i = 0; i < n && i < rects.length; i++) {
            let r = rects[i];
            windows[i].at = [Math.floor(r[0]), Math.floor(r[1])];
            windows[i].size = [Math.floor(r[2]), Math.floor(r[3])];
        }
    }

    function syncSelectedIndex() {
        if (!overviewScope.isUserSelecting || overviewScope.selectedIndex < 0 || overviewScope.selectedIndex >= overviewScope.workspacesData.length) {
            if (overviewScope.workspacesData && overviewScope.workspacesData.length > 0) {
                let idx = overviewScope.workspacesData.findIndex(function(w) { return !w.isNewCard && w.id === overviewScope.activeWorkspaceId; });
                overviewScope.selectedIndex = (idx !== -1) ? idx : 0;
            } else {
                overviewScope.selectedIndex = 0;
            }
        }
    }

    function fetchOverviewData() {
        if (typeof Hyprland === "undefined") return;

        let activeWsId = 1;
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id >= 1) {
            activeWsId = Hyprland.focusedWorkspace.id;
        } else if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace && Hyprland.focusedMonitor.activeWorkspace.id >= 1) {
            activeWsId = Hyprland.focusedMonitor.activeWorkspace.id;
        }
        overviewScope.activeWorkspaceId = activeWsId;

        let monW = 1920;
        let monH = 1080;
        if (Hyprland.focusedMonitor) {
            monW = Hyprland.focusedMonitor.width || 1920;
            monH = Hyprland.focusedMonitor.height || 1080;
        }
        overviewScope.monWidth = monW;
        overviewScope.monHeight = monH;

        let wsLayouts = {};
        if (Hyprland.workspaces && Hyprland.workspaces.values) {
            let wsList = Hyprland.workspaces.values;
            for (let w = 0; w < wsList.length; w++) {
                let ws = wsList[w];
                if (ws && ws.id !== undefined && ws.lastIpcObject) {
                    wsLayouts[ws.id] = ws.lastIpcObject.tiledLayout || "monocle";
                }
            }
        }

        // Preserve previous window arrays per workspace ID so ScreencopyView doesn't flicker
        let prevById = {};
        if (overviewScope.workspacesData) {
            for (let p = 0; p < overviewScope.workspacesData.length; p++) {
                let prev = overviewScope.workspacesData[p];
                if (prev && !prev.isNewCard) {
                    prevById[prev.id] = prev;
                }
            }
        }

        let wsMap = {};
        let ensureWs = function(id) {
            if (!wsMap[id]) {
                wsMap[id] = {
                    id: id,
                    name: id.toString(),
                    isActive: (id === activeWsId),
                    isOccupied: false,
                    isNewCard: false,
                    layout: wsLayouts[id] || "monocle",
                    windows: []
                };
            }
            return wsMap[id];
        };

        // Always include the currently active normal workspace
        if (activeWsId >= 1) {
            ensureWs(activeWsId);
        }

        // In Super + O interactive mode with "Show Empty" enabled, include all 1..workspaceCount slots
        if (!overviewScope.isHoldMode && overviewScope.showEmptyWorkspaces) {
            let totalWs = Math.max(1, overviewScope.workspaceCount || 8);
            for (let sIdx = 1; sIdx <= totalWs; sIdx++) {
                ensureWs(sIdx);
            }
        }

        let toplevels = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        for (let i = 0; i < toplevels.length; i++) {
            let t = toplevels[i];
            if (!t) continue;
            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false || ipc.hidden === true) continue;

            let wsId = null;
            if (t.workspace && t.workspace.id !== undefined && t.workspace.id !== null) {
                wsId = t.workspace.id;
            }
            if (wsId === null && Hyprland.workspaces && Hyprland.workspaces.values) {
                let wss = Hyprland.workspaces.values;
                for (let w = 0; w < wss.length; w++) {
                    let wObj = wss[w];
                    if (wObj && wObj.toplevels && wObj.toplevels.values && wObj.toplevels.values.indexOf(t) !== -1) {
                        wsId = wObj.id;
                        break;
                    }
                }
            }
            if (wsId === null && ipc.workspace && ipc.workspace.id !== undefined && ipc.workspace.id !== null) {
                wsId = ipc.workspace.id;
            }

            if (wsId === null || wsId < 1) continue;

            let wsEntry = ensureWs(wsId);
            let cls = ipc["class"] || ipc["initialClass"] || "application-x-executable";
            let icon = overviewScope.resolveIcon(cls);
            let rawAddr = (ipc && ipc.address) ? ipc.address : (t.address ? t.address : "");
            let addr = "";
            if (typeof rawAddr === "number") {
                addr = "0x" + rawAddr.toString(16);
            } else if (typeof rawAddr === "string" && rawAddr.length > 0) {
                addr = (rawAddr.startsWith("0x") || rawAddr.startsWith("0X")) ? rawAddr : ("0x" + rawAddr);
            }

            wsEntry.isOccupied = true;
            wsEntry.windows.push({
                address: addr,
                title: t.title || ipc.title || "Window",
                "class": cls,
                icon: icon,
                at: ipc.at ? [ipc.at[0], ipc.at[1]] : [0, 0],
                size: ipc.size ? [ipc.size[0], ipc.size[1]] : [400, 300],
                floating: Boolean(ipc.floating),
                fullscreen: parseInt(ipc.fullscreen || 0),
                focusHistoryID: (ipc.focusHistoryID !== undefined) ? ipc.focusHistoryID : 99
            });
        }

        let ids = Object.keys(wsMap).map(function(k) { return parseInt(k, 10); });
        ids.sort(function(a, b) { return a - b; });

        let idSet = {};
        let resultList = [];
        for (let idx = 0; idx < ids.length; idx++) {
            let id = ids[idx];
            idSet[id] = true;
            let item = wsMap[id];
            item.windows.sort(function(a, b) { return a.focusHistoryID - b.focusHistoryID; });
            overviewScope.computeVirtualTilingBounds(item.windows, monW, monH);

            let prevWs = prevById[id] || null;
            if (prevWs && prevWs.windows && prevWs.windows.length === item.windows.length) {
                let match = true;
                for (let w = 0; w < item.windows.length; w++) {
                    let nw = item.windows[w];
                    let pw = prevWs.windows[w];
                    if (nw.address !== pw.address ||
                        nw.icon !== pw.icon ||
                        nw.title !== pw.title ||
                        nw.at[0] !== pw.at[0] || nw.at[1] !== pw.at[1] ||
                        nw.size[0] !== pw.size[0] || nw.size[1] !== pw.size[1]) {
                        match = false;
                        break;
                    }
                }
                if (match) {
                    item.windows = prevWs.windows;
                }
            }

            resultList.push(item);
        }

        // Append "+ New Workspace" card only in interactive (Super + O) compact mode
        if (!overviewScope.isHoldMode && !overviewScope.showEmptyWorkspaces) {
            let nextEmptyId = 1;
            while (idSet[nextEmptyId]) {
                nextEmptyId++;
            }

            resultList.push({
                id: nextEmptyId,
                name: "+",
                isActive: false,
                isOccupied: false,
                isNewCard: true,
                layout: "monocle",
                windows: []
            });
        }

        overviewScope.workspacesData = resultList;
        overviewScope.toplevelRevision++;
        overviewScope.syncSelectedIndex();
    }

    function toggleEmptyWorkspaces() {
        if (overviewScope.isHoldMode) return;
        overviewScope.showEmptyWorkspaces = !overviewScope.showEmptyWorkspaces;
        overviewScope.fetchOverviewData();
        if (overviewScope.selectedIndex >= overviewScope.workspacesData.length) {
            overviewScope.selectedIndex = Math.max(0, overviewScope.workspacesData.length - 1);
        }
    }

    function getToplevelForAddress(addr, _rev) {
        if (!addr || typeof Hyprland === "undefined" || !Hyprland.toplevels) return null;
        let target = addr.toString().replace(/^0x/i, "").toLowerCase();
        let list = Hyprland.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            let htl = list[i];
            if (!htl) continue;
            let raw = (htl.lastIpcObject && htl.lastIpcObject.address) ? htl.lastIpcObject.address : htl.address;
            if (raw) {
                let htlAddr = (typeof raw === "number") ? raw.toString(16).toLowerCase() : raw.toString().replace(/^0x/i, "").toLowerCase();
                if (htlAddr === target) {
                    return htl.wayland || null;
                }
            }
        }
        return null;
    }

    function resetDragState() {
        overviewScope.draggedWorkspaceId = 0;
        overviewScope.isDraggingWorkspace = false;
        overviewScope.isDragging = false;
        overviewScope.draggedWindowAddress = "";
        overviewScope.draggedFromWs = 0;
        overviewScope.isOverTrash = false;
        overviewScope.isOverTrashWs = false;
    }

    function captureTargetMonitor() {
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            overviewScope.targetMonitor = Hyprland.focusedMonitor.name || "";
        } else {
            overviewScope.targetMonitor = "";
        }
    }

    function handleHoldStep(delta) {
        if (!overviewScope.isOpen) {
            overviewScope.resetDragState();
            overviewScope.isHoldMode = true;
            overviewScope.showEmptyWorkspaces = false;
            overviewScope.captureTargetMonitor();
            overviewScope.fetchOverviewData();
            let len = overviewScope.workspacesData.length;
            if (len > 0) {
                let activeIdx = overviewScope.workspacesData.findIndex(function(w) { return !w.isNewCard && w.id === overviewScope.activeWorkspaceId; });
                if (activeIdx < 0) activeIdx = 0;
                overviewScope.selectedIndex = (activeIdx + delta + len) % len;
            } else {
                overviewScope.selectedIndex = 0;
            }
            overviewScope.isUserSelecting = true;
            overviewScope.isOpen = true;
        } else {
            let len = overviewScope.workspacesData.length;
            if (len > 0) {
                let cur = (overviewScope.selectedIndex >= 0 && overviewScope.selectedIndex < len) ? overviewScope.selectedIndex : 0;
                overviewScope.selectedIndex = (cur + delta + len) % len;
                overviewScope.isUserSelecting = true;
            }
        }
    }

    function openInteractive() {
        overviewScope.resetDragState();
        overviewScope.isHoldMode = false;
        overviewScope.showEmptyWorkspaces = false;
        overviewScope.captureTargetMonitor();
        overviewScope.isUserSelecting = false;
        overviewScope.fetchOverviewData();
        overviewScope.isOpen = true;
    }

    function toggleInteractive() {
        if (overviewScope.isOpen && !overviewScope.isHoldMode) {
            overviewScope.closeOverview();
        } else {
            overviewScope.openInteractive();
        }
    }

    function commitSelection() {
        if (!overviewScope.isOpen) return;
        let len = overviewScope.workspacesData.length;
        if (overviewScope.selectedIndex >= 0 && overviewScope.selectedIndex < len) {
            let item = overviewScope.workspacesData[overviewScope.selectedIndex];
            if (item && item.id >= 1) {
                overviewScope.focusWorkspace(item.id);
                return;
            }
        }
        overviewScope.closeOverview();
    }

    function closeOverview() {
        overviewScope.resetDragState();
        overviewScope.isOpen = false;
        overviewScope.isHoldMode = false;
        overviewScope.showEmptyWorkspaces = false;
    }

    // -------------------------------------------------------------------------
    // HYPRLAND LUA DISPATCH ACTIONS
    // -------------------------------------------------------------------------
    function focusWorkspace(wsId) {
        if (!wsId || wsId < 1) return;
        if (typeof Hyprland !== "undefined" && typeof Hyprland.dispatch === "function") {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId.toString() + " })");
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + wsId.toString() + " })"]);
        }
        overviewScope.closeOverview();
    }

    function focusWindow(address) {
        if (!address) return;
        let formattedAddr = address.toString();
        if (!formattedAddr.startsWith("0x") && !formattedAddr.startsWith("0X")) {
            formattedAddr = "0x" + formattedAddr;
        }
        if (typeof Hyprland !== "undefined" && typeof Hyprland.dispatch === "function") {
            Hyprland.dispatch("hl.dsp.focus({ window = 'address:" + formattedAddr + "' })");
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ window = 'address:" + formattedAddr + "' })"]);
        }
        overviewScope.closeOverview();
    }

    function closeWindow(address) {
        overviewScope.isDragging = false;
        overviewScope.draggedWindowAddress = "";
        overviewScope.draggedFromWs = 0;
        if (!address) return;
        let formattedAddr = address.toString();
        if (!formattedAddr.startsWith("0x") && !formattedAddr.startsWith("0X")) {
            formattedAddr = "0x" + formattedAddr;
        }

        if (overviewScope.workspacesData && overviewScope.workspacesData.length > 0) {
            let data = overviewScope.workspacesData.slice();
            for (let i = 0; i < data.length; i++) {
                let ws = Object.assign({}, data[i]);
                if (ws.windows && ws.windows.length > 0) {
                    let winIdx = ws.windows.findIndex(function(w) {
                        return w.address === address || w.address === formattedAddr;
                    });
                    if (winIdx !== -1) {
                        let wins = ws.windows.slice();
                        wins.splice(winIdx, 1);
                        ws.windows = wins;
                        ws.isOccupied = wins.length > 0;
                        data[i] = ws;
                        break;
                    }
                }
            }
            overviewScope.workspacesData = data;
        }

        Quickshell.execDetached(["bash", "-c", "hyprctl dispatch \"hl.dsp.focus({ window = 'address:" + formattedAddr + "' })\" && hyprctl dispatch \"hl.dsp.window.close()\""]);
        reSyncTimer.restart();
    }

    function moveWindowToWorkspace(address, targetWsId) {
        overviewScope.isDragging = false;
        overviewScope.draggedWindowAddress = "";
        overviewScope.draggedFromWs = 0;
        if (!address || !targetWsId) return;

        let formattedAddr = address.toString();
        if (!formattedAddr.startsWith("0x") && !formattedAddr.startsWith("0X")) {
            formattedAddr = "0x" + formattedAddr;
        }

        if (overviewScope.workspacesData && overviewScope.workspacesData.length > 0) {
            let data = overviewScope.workspacesData.slice();
            let movedWin = null;
            for (let i = 0; i < data.length; i++) {
                let ws = Object.assign({}, data[i]);
                if (ws.windows && ws.windows.length > 0) {
                    let winIdx = ws.windows.findIndex(function(w) {
                        return w.address === address || w.address === formattedAddr;
                    });
                    if (winIdx !== -1) {
                        let wins = ws.windows.slice();
                        movedWin = wins.splice(winIdx, 1)[0];
                        overviewScope.computeVirtualTilingBounds(wins, overviewScope.monWidth, overviewScope.monHeight);
                        ws.windows = wins;
                        ws.isOccupied = wins.length > 0;
                        data[i] = ws;
                        break;
                    }
                }
            }
            if (movedWin) {
                let targetIdx = data.findIndex(function(w) { return w.id === targetWsId; });
                if (targetIdx !== -1 && !data[targetIdx].isNewCard) {
                    let targetWs = Object.assign({}, data[targetIdx]);
                    let wins = targetWs.windows ? targetWs.windows.slice() : [];
                    wins.push(movedWin);
                    overviewScope.computeVirtualTilingBounds(wins, overviewScope.monWidth, overviewScope.monHeight);
                    targetWs.windows = wins;
                    targetWs.isOccupied = true;
                    data[targetIdx] = targetWs;
                }
                overviewScope.workspacesData = data;
            }
        }

        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.window.move({ workspace = " + targetWsId.toString() + ", follow = false, window = 'address:" + formattedAddr + "' })"]);
        reSyncTimer.restart();
    }

    function swapWorkspaces(wsA, wsB) {
        overviewScope.isDraggingWorkspace = false;
        overviewScope.draggedWorkspaceId = 0;
        if (!wsA || !wsB || wsA === wsB) return;

        let winsA = [];
        let winsB = [];
        let layoutA = "";
        let layoutB = "";

        if (overviewScope.workspacesData && overviewScope.workspacesData.length > 0) {
            let idxA = overviewScope.workspacesData.findIndex(function(w) { return !w.isNewCard && w.id === wsA; });
            let idxB = overviewScope.workspacesData.findIndex(function(w) { return !w.isNewCard && w.id === wsB; });
            if (idxA !== -1 && idxB !== -1) {
                let data = overviewScope.workspacesData.slice();
                let itemA = Object.assign({}, data[idxA]);
                let itemB = Object.assign({}, data[idxB]);
                winsA = itemA.windows ? itemA.windows.slice() : [];
                winsB = itemB.windows ? itemB.windows.slice() : [];
                layoutA = itemA.layout || "";
                layoutB = itemB.layout || "";
                let tempWins = itemA.windows;
                let tempOcc = itemA.isOccupied;
                let tempLayout = itemA.layout;
                itemA.windows = itemB.windows;
                itemA.isOccupied = itemB.isOccupied;
                itemA.layout = itemB.layout;
                itemB.windows = tempWins;
                itemB.isOccupied = tempOcc;
                itemB.layout = tempLayout;
                data[idxA] = itemA;
                data[idxB] = itemB;
                overviewScope.workspacesData = data;
            }
        }

        function sortedForMove(wins) {
            let tiled = wins.filter(function(w) { return !w.floating; });
            let floating = wins.filter(function(w) { return w.floating; });
            tiled.sort(function(a, b) {
                let ax = a.at ? a.at[0] : 0, ay = a.at ? a.at[1] : 0;
                let bx = b.at ? b.at[0] : 0, by = b.at ? b.at[1] : 0;
                return ax !== bx ? ax - bx : ay - by;
            });
            floating.sort(function(a, b) {
                return (b.focusHistoryID || 99) - (a.focusHistoryID || 99);
            });
            return tiled.concat(floating);
        }

        let batch = [];
        const TEMP_WS = 9999;
        let orderedA = sortedForMove(winsA);
        let orderedB = sortedForMove(winsB);

        for (let i = 0; i < orderedA.length; i++) {
            if (orderedA[i].address) {
                batch.push("dispatch hl.dsp.window.move({ workspace = " + TEMP_WS + ", follow = false, window = 'address:" + orderedA[i].address + "' })");
            }
        }
        if (layoutA && layoutB && layoutA !== layoutB) {
            batch.push("eval hl.workspace_rule({ workspace = '" + wsA + "', layout = '" + layoutB + "' })");
            batch.push("eval hl.workspace_rule({ workspace = '" + wsB + "', layout = '" + layoutA + "' })");
        }
        for (let i = 0; i < orderedB.length; i++) {
            if (orderedB[i].address) {
                batch.push("dispatch hl.dsp.window.move({ workspace = " + wsA + ", follow = false, window = 'address:" + orderedB[i].address + "' })");
            }
        }
        for (let i = 0; i < orderedA.length; i++) {
            if (orderedA[i].address) {
                batch.push("dispatch hl.dsp.window.move({ workspace = " + wsB + ", follow = false, window = 'address:" + orderedA[i].address + "' })");
            }
        }

        if (batch.length > 0) {
            Quickshell.execDetached(["hyprctl", "--batch", batch.join(" ; ")]);
        }
        reSyncTimer.restart();
    }

    function closeWorkspace(wsId) {
        overviewScope.isDraggingWorkspace = false;
        overviewScope.draggedWorkspaceId = 0;
        if (!wsId) return;

        let wins = [];
        if (overviewScope.workspacesData && overviewScope.workspacesData.length > 0) {
            let idx = overviewScope.workspacesData.findIndex(function(w) { return !w.isNewCard && w.id === wsId; });
            if (idx !== -1) {
                let data = overviewScope.workspacesData.slice();
                let item = Object.assign({}, data[idx]);
                wins = item.windows ? item.windows.slice() : [];
                item.windows = [];
                item.isOccupied = false;
                data[idx] = item;
                overviewScope.workspacesData = data;
            }
        }

        let batch = [];
        for (let i = 0; i < wins.length; i++) {
            if (wins[i].address) {
                batch.push("dispatch hl.dsp.focus({ window = 'address:" + wins[i].address + "' }) ; dispatch hl.dsp.window.close()");
            }
        }
        if (batch.length > 0) {
            Quickshell.execDetached(["hyprctl", "--batch", batch.join(" ; ")]);
        }
        reSyncTimer.restart();
    }

    Timer {
        id: reSyncTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (typeof Hyprland !== "undefined") {
                if (typeof Hyprland.refreshMonitors === "function") Hyprland.refreshMonitors();
                if (typeof Hyprland.refreshWorkspaces === "function") Hyprland.refreshWorkspaces();
                if (typeof Hyprland.refreshToplevels === "function") Hyprland.refreshToplevels();
            }
            overviewScope.fetchOverviewData();
        }
    }

    Connections {
        target: (typeof Hyprland !== "undefined") ? Hyprland : null
        function onRawEvent(event) {
            if (!event) return;
            let evName = event.name;
            if (evName === "custom") {
                let d = event.data ? event.data.toString() : "";
                if (d === "overview:next") {
                    overviewScope.handleHoldStep(1);
                } else if (d === "overview:prev") {
                    overviewScope.handleHoldStep(-1);
                } else if (d === "overview:commit") {
                    overviewScope.commitSelection();
                } else if (d === "overview:cancel") {
                    overviewScope.closeOverview();
                } else if (d === "overview:toggle") {
                    overviewScope.toggleInteractive();
                }
                return;
            }

            if (!overviewScope.isOpen) return;
            if (evName === "workspace" || evName === "workspacev2" ||
                evName === "openwindow" || evName === "closewindow" ||
                evName === "movewindow" || evName === "movewindowv2" ||
                evName === "changefloatingmode" || evName === "fullscreen") {
                if (!overviewScope.isDragging && !overviewScope.isDraggingWorkspace) {
                    reSyncTimer.restart();
                }
            }
        }
        function onFocusedWorkspaceChanged() {
            if (overviewScope.isOpen && !overviewScope.isDragging && !overviewScope.isDraggingWorkspace) {
                reSyncTimer.restart();
            }
        }
    }

    Connections {
        target: (typeof Hyprland !== "undefined" && Hyprland.toplevels) ? Hyprland.toplevels : null
        function onValuesChanged() {
            if (overviewScope.isOpen) {
                overviewScope.toplevelRevision++;
            }
        }
    }

    IpcHandler {
        target: "overview"
        function toggle() { overviewScope.toggleInteractive(); }
        function open() { overviewScope.openInteractive(); }
        function close() { overviewScope.closeOverview(); }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: overviewWin
            required property var modelData
            screen: modelData

            readonly property bool isTargetScreen: overviewWin.modelData.name === overviewScope.activeScreenName
            readonly property bool isActiveOnScreen: overviewScope.isOpen && overviewWin.isTargetScreen

            property real revealOpacity: overviewWin.isActiveOnScreen ? 1.0 : 0.0
            Behavior on revealOpacity {
                NumberAnimation {
                    duration: overviewWin.isActiveOnScreen ? 135 : 95
                    easing.type: overviewWin.isActiveOnScreen ? Easing.OutCubic : Easing.InCubic
                }
            }

            property real revealScale: overviewWin.isActiveOnScreen ? 1.0 : 0.94
            Behavior on revealScale {
                NumberAnimation {
                    duration: overviewWin.isActiveOnScreen ? 200 : 100
                    easing.type: overviewWin.isActiveOnScreen ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 1.12
                }
            }

            WlrLayershell.namespace: "qs-overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: (overviewWin.isActiveOnScreen && !overviewScope.isHoldMode)
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            focusable: overviewWin.isActiveOnScreen && !overviewScope.isHoldMode
            color: "transparent"
            visible: overviewWin.isActiveOnScreen || overviewWin.revealOpacity > 0.01

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            mask: Region {
                x: 0
                y: 0
                width: (overviewWin.isActiveOnScreen && !overviewScope.isHoldMode) ? overviewWin.width : 0
                height: (overviewWin.isActiveOnScreen && !overviewScope.isHoldMode) ? overviewWin.height : 0
            }

            readonly property real screenW: overviewWin.modelData.width > 0 ? overviewWin.modelData.width : 1920
            readonly property real screenH: overviewWin.modelData.height > 0 ? overviewWin.modelData.height : 1080
            readonly property real baseScale: LayoutMath.getScale(overviewWin.screenW, overviewWin.screenH, Config.uiScale)

            function s(val) {
                return LayoutMath.s(val, overviewWin.baseScale);
            }

            readonly property int cardCount: Math.max(1, overviewScope.workspacesData.length)
            readonly property int gridCols: Math.min(4, Math.max(2, overviewWin.cardCount))
            readonly property int gridRows: Math.ceil(overviewWin.cardCount / overviewWin.gridCols)
            readonly property int gridSpacing: overviewWin.s(8)
            readonly property int outerPad: overviewWin.s(12)
            readonly property int headerH: overviewWin.s(24)
            readonly property int trashH: overviewScope.isHoldMode ? 0 : overviewWin.s(30)
            readonly property int sectionGap: overviewWin.s(9)

            readonly property real maxPanelW: Math.max(overviewWin.s(420), overviewWin.screenW * 0.88)
            readonly property int cardW: Math.max(
                overviewWin.s(160),
                Math.min(
                    overviewWin.s(320),
                    Math.floor((overviewWin.maxPanelW - (overviewWin.outerPad * 2) - ((overviewWin.gridCols - 1) * overviewWin.gridSpacing)) / overviewWin.gridCols)
                )
            )
            readonly property int cardH: Math.round(overviewWin.cardW / overviewScope.monocleRatio) + overviewWin.s(22)

            readonly property int targetPanelW: (overviewWin.gridCols * overviewWin.cardW) + ((overviewWin.gridCols - 1) * overviewWin.gridSpacing) + (overviewWin.outerPad * 2)
            readonly property int targetPanelH: (overviewWin.outerPad * 2)
                + overviewWin.headerH
                + overviewWin.sectionGap
                + (overviewWin.gridRows * overviewWin.cardH) + ((overviewWin.gridRows - 1) * overviewWin.gridSpacing)
                + (overviewScope.isHoldMode ? 0 : (overviewWin.sectionGap + overviewWin.trashH))

            onIsActiveOnScreenChanged: {
                if (overviewWin.isActiveOnScreen && !overviewScope.isHoldMode) {
                    focusItem.forceActiveFocus();
                }
            }

            // Click outside card to close (interactive mode)
            MouseArea {
                anchors.fill: parent
                enabled: overviewWin.isActiveOnScreen && !overviewScope.isHoldMode
                onClicked: overviewScope.closeOverview()
            }

            FocusScope {
                id: focusItem
                anchors.fill: parent
                focus: overviewWin.isActiveOnScreen && !overviewScope.isHoldMode

                Keys.onEscapePressed: (event) => {
                    overviewScope.closeOverview();
                    event.accepted = true;
                }

                Keys.onLeftPressed: (event) => {
                    overviewScope.isUserSelecting = true;
                    let len = overviewScope.workspacesData.length;
                    if (len > 0) {
                        let cur = (overviewScope.selectedIndex >= 0) ? overviewScope.selectedIndex : 0;
                        overviewScope.selectedIndex = (cur > 0) ? cur - 1 : len - 1;
                    }
                    event.accepted = true;
                }

                Keys.onRightPressed: (event) => {
                    overviewScope.isUserSelecting = true;
                    let len = overviewScope.workspacesData.length;
                    if (len > 0) {
                        let cur = (overviewScope.selectedIndex >= 0) ? overviewScope.selectedIndex : 0;
                        overviewScope.selectedIndex = (cur < len - 1) ? cur + 1 : 0;
                    }
                    event.accepted = true;
                }

                Keys.onUpPressed: (event) => {
                    overviewScope.isUserSelecting = true;
                    let cols = overviewWin.gridCols;
                    if (overviewScope.workspacesData.length > 0) {
                        let cur = (overviewScope.selectedIndex >= 0) ? overviewScope.selectedIndex : 0;
                        if (cur - cols >= 0) {
                            overviewScope.selectedIndex = cur - cols;
                        }
                    }
                    event.accepted = true;
                }

                Keys.onDownPressed: (event) => {
                    overviewScope.isUserSelecting = true;
                    let cols = overviewWin.gridCols;
                    if (overviewScope.workspacesData.length > 0) {
                        let cur = (overviewScope.selectedIndex >= 0) ? overviewScope.selectedIndex : 0;
                        if (cur + cols < overviewScope.workspacesData.length) {
                            overviewScope.selectedIndex = cur + cols;
                        }
                    }
                    event.accepted = true;
                }

                Keys.onReturnPressed: (event) => {
                    overviewScope.commitSelection();
                    event.accepted = true;
                }

                Keys.onEnterPressed: (event) => {
                    overviewScope.commitSelection();
                    event.accepted = true;
                }

                Keys.onPressed: (event) => {
                    if (event.modifiers & Qt.ControlModifier) {
                        let len = overviewScope.workspacesData.length;
                        let cols = overviewWin.gridCols;
                        let cur = (overviewScope.selectedIndex >= 0) ? overviewScope.selectedIndex : 0;
                        if (event.key === Qt.Key_H) {
                            overviewScope.isUserSelecting = true;
                            if (len > 0) overviewScope.selectedIndex = (cur > 0) ? cur - 1 : len - 1;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_L) {
                            overviewScope.isUserSelecting = true;
                            if (len > 0) overviewScope.selectedIndex = (cur < len - 1) ? cur + 1 : 0;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_K) {
                            overviewScope.isUserSelecting = true;
                            if (len > 0 && cur - cols >= 0) overviewScope.selectedIndex = cur - cols;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_J) {
                            overviewScope.isUserSelecting = true;
                            if (len > 0 && cur + cols < len) overviewScope.selectedIndex = cur + cols;
                            event.accepted = true;
                        }
                    } else if (event.modifiers === Qt.NoModifier && event.key === Qt.Key_E) {
                        overviewScope.toggleEmptyWorkspaces();
                        event.accepted = true;
                    }
                }

                Rectangle {
                    id: panelBackground
                    anchors.centerIn: parent
                    width: overviewWin.targetPanelW
                    height: overviewWin.targetPanelH
                    radius: overviewWin.s(14)
                    color: Qt.rgba(overviewScope.base.r, overviewScope.base.g, overviewScope.base.b, 0.88)
                    border.color: overviewScope.hairlineStrong
                    border.width: 1
                    clip: true
                    opacity: overviewWin.revealOpacity
                    scale: overviewWin.revealScale
                    transformOrigin: Item.Center

                    Behavior on width {
                        enabled: overviewWin.revealOpacity > 0.95
                        NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        enabled: overviewWin.revealOpacity > 0.95
                        NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                    }

                    // Absorb clicks inside the panel so they don't hit the backdrop close area
                    MouseArea {
                        anchors.fill: parent
                    }

                    // Inset Top Accent Hairline
                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 1
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: parent.radius
                        anchors.rightMargin: parent.radius
                        height: overviewWin.s(2)
                        radius: height / 2
                        opacity: 0.85
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.15; color: overviewScope.blue }
                            GradientStop { position: 0.85; color: Qt.alpha(overviewScope.mauve, 0.50) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: overviewWin.outerPad
                        spacing: overviewWin.sectionGap

                        // COMPACT HEADER BAR
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: overviewWin.headerH
                            Layout.maximumHeight: overviewWin.headerH
                            Layout.leftMargin: overviewWin.s(2)
                            Layout.rightMargin: overviewWin.s(2)
                            spacing: overviewWin.s(8)

                            Text {
                                text: "WORKSPACES"
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: overviewWin.s(10)
                                font.letterSpacing: overviewWin.s(1.0)
                                color: overviewScope.subtext0
                            }

                            Rectangle {
                                Layout.preferredHeight: overviewWin.s(18)
                                Layout.preferredWidth: activeWsHdrTxt.implicitWidth + overviewWin.s(12)
                                radius: overviewWin.s(5)
                                color: Qt.alpha(overviewScope.blue, 0.18)
                                border.width: 1
                                border.color: Qt.alpha(overviewScope.blue, 0.45)

                                Text {
                                    id: activeWsHdrTxt
                                    anchors.centerIn: parent
                                    text: "WS " + overviewScope.activeWorkspaceId
                                    font.family: "SF Mono"
                                    font.weight: Font.Bold
                                    font.pixelSize: overviewWin.s(9)
                                    color: overviewScope.blue
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Show/Hide Empty Workspaces toggle button (Super + O interactive mode)
                            Rectangle {
                                visible: !overviewScope.isHoldMode
                                Layout.preferredHeight: overviewWin.s(20)
                                Layout.preferredWidth: emptyToggleRow.implicitWidth + overviewWin.s(14)
                                radius: overviewWin.s(6)
                                color: overviewScope.showEmptyWorkspaces
                                    ? Qt.alpha(overviewScope.mauve, 0.22)
                                    : (emptyToggleMa.containsMouse ? overviewScope.cardBgHover : Qt.alpha(overviewScope.surface0, 0.55))
                                border.width: 1
                                border.color: overviewScope.showEmptyWorkspaces
                                    ? Qt.alpha(overviewScope.mauve, 0.65)
                                    : overviewScope.hairlineStrong
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on border.color { ColorAnimation { duration: 110 } }

                                RowLayout {
                                    id: emptyToggleRow
                                    anchors.centerIn: parent
                                    spacing: overviewWin.s(5)

                                    Text {
                                        text: overviewScope.showEmptyWorkspaces ? "󰕰" : "󰐕"
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: overviewWin.s(10)
                                        color: overviewScope.showEmptyWorkspaces ? overviewScope.mauve : overviewScope.subtext0
                                    }

                                    Text {
                                        text: overviewScope.showEmptyWorkspaces ? "All WS [E]" : "Show Empty [E]"
                                        font.family: "SF Mono"
                                        font.pixelSize: overviewWin.s(9)
                                        font.weight: Font.DemiBold
                                        color: overviewScope.showEmptyWorkspaces ? overviewScope.mauve : overviewScope.subtext0
                                    }
                                }

                                MouseArea {
                                    id: emptyToggleMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: overviewScope.toggleEmptyWorkspaces()
                                }
                            }

                            Text {
                                text: overviewScope.isHoldMode
                                    ? "Release Super to switch  ·  Esc Cancel"
                                    : "Ctrl+HJKL Select  ·  ↵ Focus  ·  Esc Close"
                                font.family: "SF Mono"
                                font.pixelSize: overviewWin.s(9)
                                color: overviewScope.overlay1
                            }
                        }

                        // DYNAMIC WORKSPACE GRID
                        GridLayout {
                            id: grid
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: overviewWin.gridCols
                            rowSpacing: overviewWin.gridSpacing
                            columnSpacing: overviewWin.gridSpacing

                            Repeater {
                                model: overviewScope.workspacesData

                                delegate: Rectangle {
                                    id: wsCard
                                    required property var modelData
                                    required property int index

                                    Layout.preferredWidth: overviewWin.cardW
                                    Layout.preferredHeight: overviewWin.cardH

                                    readonly property var wsData: modelData
                                    readonly property int wsId: wsData.id
                                    readonly property bool isNewCard: Boolean(wsData.isNewCard)
                                    readonly property bool isActive: Boolean(wsData.isActive)
                                    readonly property bool isOccupied: Boolean(wsData.isOccupied)
                                    readonly property bool isSelected: index === overviewScope.selectedIndex
                                    readonly property var windowsList: wsData.windows ? wsData.windows : []
                                    property bool isHoveredDrop: false
                                    property bool isHoveredWsDrop: false

                                    z: (overviewScope.draggedFromWs === wsId || overviewScope.draggedWorkspaceId === wsId) ? 9999 : (isSelected ? 5 : 1)
                                    scale: isSelected ? 1.02 : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                    }

                                    radius: overviewWin.s(11)
                                    color: isHoveredWsDrop
                                        ? Qt.alpha(overviewScope.mauve, 0.20)
                                        : (isHoveredDrop
                                            ? Qt.alpha(overviewScope.green, 0.16)
                                            : (isSelected
                                                ? Qt.alpha(overviewScope.mauve, 0.14)
                                                : (wsCardMa.containsMouse
                                                    ? overviewScope.cardBgHover
                                                    : (isNewCard
                                                        ? Qt.alpha(overviewScope.crust, 0.30)
                                                        : (isOccupied ? overviewScope.cardBg : Qt.alpha(overviewScope.crust, 0.38))))))
                                    border.color: isHoveredWsDrop
                                        ? overviewScope.mauve
                                        : (isHoveredDrop
                                            ? overviewScope.green
                                            : (isSelected
                                                ? overviewScope.mauve
                                                : (isActive
                                                    ? Qt.alpha(overviewScope.blue, 0.65)
                                                    : (wsCardMa.containsMouse ? overviewScope.hairlineStrong : overviewScope.hairline))))
                                    border.width: (isHoveredDrop || isHoveredWsDrop || isSelected) ? 2 : 1

                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    Behavior on border.color { ColorAnimation { duration: 110 } }

                                    MouseArea {
                                        id: wsCardMa
                                        anchors.fill: parent
                                        hoverEnabled: !overviewScope.isHoldMode
                                        cursorShape: Qt.PointingHandCursor
                                        onPositionChanged: {
                                            if (!overviewScope.isHoldMode) {
                                                overviewScope.isUserSelecting = true;
                                                overviewScope.selectedIndex = wsCard.index;
                                            }
                                        }
                                        onClicked: overviewScope.focusWorkspace(wsCard.wsId)
                                    }

                                    // DropArea for moving windows (including onto "+ New Workspace") or swapping workspaces
                                    DropArea {
                                        id: wsDropArea
                                        anchors.fill: parent
                                        z: 50
                                        keys: wsCard.isNewCard ? ["window-card"] : ["window-card", "workspace-card"]

                                        onEntered: (drag) => {
                                            if (!wsCard.isNewCard && drag.keys.indexOf("workspace-card") !== -1) {
                                                let srcWs = (drag.source && drag.source.sourceWsId) ? drag.source.sourceWsId : overviewScope.draggedWorkspaceId;
                                                if (srcWs > 0 && srcWs !== wsCard.wsId) {
                                                    wsCard.isHoveredWsDrop = true;
                                                }
                                            } else if (drag.keys.indexOf("window-card") !== -1) {
                                                let fromWs = (drag.source && drag.source.winSourceWs) ? drag.source.winSourceWs : overviewScope.draggedFromWs;
                                                if (fromWs !== wsCard.wsId) {
                                                    wsCard.isHoveredDrop = true;
                                                }
                                            }
                                        }

                                        onExited: {
                                            wsCard.isHoveredWsDrop = false;
                                            wsCard.isHoveredDrop = false;
                                        }

                                        onDropped: (drop) => {
                                            let wasWsDrop = wsCard.isHoveredWsDrop;
                                            let wasWinDrop = wsCard.isHoveredDrop;
                                            wsCard.isHoveredWsDrop = false;
                                            wsCard.isHoveredDrop = false;

                                            if (!wsCard.isNewCard && (drop.keys.indexOf("workspace-card") !== -1 || wasWsDrop)) {
                                                let srcWs = (drop.source && drop.source.sourceWsId) ? drop.source.sourceWsId : overviewScope.draggedWorkspaceId;
                                                overviewScope.isDraggingWorkspace = false;
                                                overviewScope.draggedWorkspaceId = 0;
                                                if (srcWs > 0 && srcWs !== wsCard.wsId) {
                                                    overviewScope.swapWorkspaces(srcWs, wsCard.wsId);
                                                    drop.accept();
                                                }
                                            } else if (drop.keys.indexOf("window-card") !== -1 || wasWinDrop) {
                                                let addr = (drop.source && drop.source.winAddress) ? drop.source.winAddress : overviewScope.draggedWindowAddress;
                                                let fromWs = (drop.source && drop.source.winSourceWs) ? drop.source.winSourceWs : overviewScope.draggedFromWs;
                                                overviewScope.isDragging = false;
                                                overviewScope.draggedWindowAddress = "";
                                                overviewScope.draggedFromWs = 0;
                                                if (addr !== "" && wsCard.wsId !== fromWs) {
                                                    overviewScope.moveWindowToWorkspace(addr, wsCard.wsId);
                                                    drop.accept();
                                                }
                                            }
                                        }
                                    }

                                    // "+ NEW WORKSPACE" CARD CONTENT
                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        visible: wsCard.isNewCard
                                        spacing: overviewWin.s(6)

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: overviewWin.s(38)
                                            Layout.preferredHeight: overviewWin.s(38)
                                            radius: overviewWin.s(19)
                                            color: wsCard.isSelected || wsCard.isHoveredDrop
                                                ? Qt.alpha(wsCard.isHoveredDrop ? overviewScope.green : overviewScope.mauve, 0.22)
                                                : Qt.alpha(overviewScope.text, 0.06)
                                            border.width: 1
                                            border.color: wsCard.isSelected || wsCard.isHoveredDrop
                                                ? (wsCard.isHoveredDrop ? overviewScope.green : overviewScope.mauve)
                                                : overviewScope.hairlineStrong

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰐕"
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: overviewWin.s(18)
                                                color: wsCard.isHoveredDrop
                                                    ? overviewScope.green
                                                    : (wsCard.isSelected ? overviewScope.mauve : overviewScope.subtext0)
                                            }
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: wsCard.isHoveredDrop ? ("Move to WS " + wsCard.wsId) : "New Workspace"
                                            font.family: "SF Pro Text"
                                            font.pixelSize: overviewWin.s(11)
                                            font.weight: Font.DemiBold
                                            color: wsCard.isHoveredDrop
                                                ? overviewScope.green
                                                : (wsCard.isSelected ? overviewScope.text : overviewScope.subtext0)
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "WS " + wsCard.wsId.toString().padStart(2, "0")
                                            font.family: "SF Mono"
                                            font.pixelSize: overviewWin.s(9)
                                            color: overviewScope.overlay1
                                        }
                                    }

                                    // NORMAL WORKSPACE HEADER & DRAG HANDLE
                                    Rectangle {
                                        id: wsHeader
                                        visible: !wsCard.isNewCard
                                        anchors.top: parent.top
                                        anchors.topMargin: overviewWin.s(3)
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: overviewWin.s(20)
                                        color: "transparent"
                                        z: 10

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: overviewWin.s(8)
                                            anchors.rightMargin: overviewWin.s(8)
                                            spacing: overviewWin.s(5)

                                            Text {
                                                text: wsCard.wsId.toString().padStart(2, "0")
                                                font.family: "SF Mono"
                                                font.pixelSize: overviewWin.s(10)
                                                font.weight: Font.Bold
                                                color: wsCard.isSelected ? overviewScope.mauve : (wsCard.isActive ? overviewScope.blue : overviewScope.subtext0)
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                            }

                                            Text {
                                                visible: !overviewScope.isHoldMode && (wsHeaderMa.containsMouse || overviewScope.draggedWorkspaceId === wsCard.wsId)
                                                text: "󰇙"
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: overviewWin.s(10)
                                                color: overviewScope.overlay1
                                            }

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                visible: wsCard.isActive || wsCard.windowsList.length > 0
                                                Layout.preferredHeight: overviewWin.s(14)
                                                Layout.preferredWidth: wsMetaTxt.implicitWidth + overviewWin.s(8)
                                                radius: overviewWin.s(4)
                                                color: wsCard.isActive ? Qt.alpha(overviewScope.blue, 0.22) : Qt.alpha(overviewScope.text, 0.08)

                                                Text {
                                                    id: wsMetaTxt
                                                    anchors.centerIn: parent
                                                    text: wsCard.isActive ? "ACTIVE" : wsCard.windowsList.length.toString()
                                                    font.family: "SF Mono"
                                                    font.pixelSize: overviewWin.s(7)
                                                    font.weight: Font.Bold
                                                    color: wsCard.isActive ? overviewScope.blue : overviewScope.subtext0
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: wsHeaderMa
                                            anchors.fill: parent
                                            enabled: !overviewScope.isHoldMode
                                            hoverEnabled: !overviewScope.isHoldMode
                                            cursorShape: overviewScope.isDraggingWorkspace ? Qt.ClosedHandCursor : (containsMouse ? Qt.OpenHandCursor : Qt.PointingHandCursor)

                                            drag.target: wsDragProxy
                                            drag.axis: Drag.XAndYAxis

                                            onPressed: (mouse) => {
                                                let pt = wsHeaderMa.mapToItem(panelBackground, mouse.x, mouse.y);
                                                wsDragProxy.x = pt.x - wsDragProxy.width / 2;
                                                wsDragProxy.y = pt.y - wsDragProxy.height / 2;
                                                wsDragProxy.sourceWsId = wsCard.wsId;
                                                overviewScope.draggedWorkspaceId = wsCard.wsId;
                                                overviewScope.isDraggingWorkspace = true;
                                            }

                                            onReleased: {
                                                if (wsDragProxy.Drag.active) {
                                                    wsDragProxy.Drag.drop();
                                                }
                                                overviewScope.draggedWorkspaceId = 0;
                                                overviewScope.isDraggingWorkspace = false;
                                            }

                                            onCanceled: {
                                                overviewScope.draggedWorkspaceId = 0;
                                                overviewScope.isDraggingWorkspace = false;
                                            }

                                            onClicked: overviewScope.focusWorkspace(wsCard.wsId)
                                        }
                                    }

                                    // Empty active workspace watermark
                                    Text {
                                        anchors.centerIn: viewport
                                        visible: !wsCard.isNewCard && wsCard.windowsList.length === 0
                                        text: wsCard.wsId.toString()
                                        font.family: "SF Mono"
                                        font.pixelSize: overviewWin.s(34)
                                        font.weight: Font.Bold
                                        color: wsCard.isActive ? overviewScope.blue : overviewScope.text
                                        opacity: wsCard.isActive ? 0.16 : 0.07
                                        z: 0
                                    }

                                    // Hovered Swap Overlay Indicator
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: swapRow.implicitWidth + overviewWin.s(18)
                                        height: overviewWin.s(26)
                                        radius: overviewWin.s(8)
                                        color: overviewScope.mauve
                                        visible: wsCard.isHoveredWsDrop
                                        z: 200

                                        RowLayout {
                                            id: swapRow
                                            anchors.centerIn: parent
                                            spacing: overviewWin.s(6)
                                            Text {
                                                text: "󰓡"
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: overviewWin.s(13)
                                                color: overviewScope.crust
                                            }
                                            Text {
                                                text: "Swap WS " + overviewScope.draggedWorkspaceId
                                                font.family: "SF Pro Text"
                                                font.pixelSize: overviewWin.s(10)
                                                font.weight: Font.Bold
                                                color: overviewScope.crust
                                            }
                                        }
                                    }

                                    // MONITOR VIEWPORT (Live ScreencopyView Previews)
                                    Rectangle {
                                        id: viewport
                                        visible: !wsCard.isNewCard
                                        anchors.top: wsHeader.bottom
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: overviewWin.s(3)
                                        radius: overviewWin.s(8)
                                        color: "transparent"
                                        clip: !(overviewScope.isDragging && overviewScope.draggedFromWs === wsCard.wsId)
                                        z: 1

                                        Repeater {
                                            model: wsCard.windowsList

                                            delegate: Item {
                                                id: winContainer
                                                required property var modelData

                                                readonly property var winData: modelData
                                                property string winAddress: winData.address || ""
                                                property int winSourceWs: wsCard.wsId
                                                readonly property real scaleX: viewport.width / Math.max(1, overviewScope.monWidth)
                                                readonly property real scaleY: viewport.height / Math.max(1, overviewScope.monHeight)

                                                readonly property real origX: winData.at ? (winData.at[0] * scaleX) : 0
                                                readonly property real origY: winData.at ? (winData.at[1] * scaleY) : 0
                                                readonly property real origW: winData.size ? Math.max(overviewWin.s(60), winData.size[0] * scaleX) : overviewWin.s(60)
                                                readonly property real origH: winData.size ? Math.max(overviewWin.s(44), winData.size[1] * scaleY) : overviewWin.s(44)

                                                x: origX
                                                y: origY
                                                width: Math.min(origW, Math.max(0, viewport.width - origX))
                                                height: Math.min(origH, Math.max(0, viewport.height - origY))
                                                z: winData.floating ? 100 : 1

                                                Drag.active: overviewScope.isDragging && overviewScope.draggedWindowAddress === winAddress
                                                Drag.keys: ["window-card"]
                                                Drag.source: winContainer
                                                Drag.onDragFinished: {
                                                    overviewScope.draggedWindowAddress = "";
                                                    overviewScope.draggedFromWs = 0;
                                                    overviewScope.isDragging = false;
                                                }

                                                Rectangle {
                                                    id: winMiniCard
                                                    anchors.fill: parent
                                                    radius: overviewWin.s(7)
                                                    color: winDragArea.containsMouse
                                                        ? Qt.alpha(overviewScope.surface1, 0.85)
                                                        : (winData.floating ? Qt.alpha(overviewScope.surface1, 0.72) : Qt.alpha(overviewScope.surface0, 0.70))

                                                    Behavior on color { ColorAnimation { duration: 120 } }

                                                    Item {
                                                        id: scCropWrapper
                                                        anchors.fill: parent
                                                        anchors.margins: overviewWin.s(2)
                                                        clip: true
                                                        opacity: scView.hasContent ? 1 : 0

                                                        readonly property real srcRatio: (scView.sourceSize.width > 0 && scView.sourceSize.height > 0)
                                                            ? (scView.sourceSize.width / scView.sourceSize.height)
                                                            : overviewScope.monocleRatio
                                                        readonly property real containerRatio: (scCropWrapper.width / Math.max(1, scCropWrapper.height))

                                                        Behavior on opacity { NumberAnimation { duration: 120 } }

                                                        ScreencopyView {
                                                            id: scView
                                                            width: (scCropWrapper.srcRatio > scCropWrapper.containerRatio) ? (scCropWrapper.height * scCropWrapper.srcRatio) : scCropWrapper.width
                                                            height: (scCropWrapper.srcRatio > scCropWrapper.containerRatio) ? scCropWrapper.height : (scCropWrapper.width / scCropWrapper.srcRatio)
                                                            anchors.centerIn: parent

                                                            captureSource: overviewScope.getToplevelForAddress(winContainer.winData.address, overviewScope.toplevelRevision)
                                                            live: false
                                                            paintCursor: false

                                                            property int retryCount: 0
                                                            onHasContentChanged: {
                                                                if (hasContent) retryCount = 0;
                                                            }
                                                            onCaptureSourceChanged: {
                                                                if (overviewWin.isActiveOnScreen && captureSource) {
                                                                    scView.captureFrame();
                                                                }
                                                            }
                                                            Component.onCompleted: {
                                                                if (overviewWin.isActiveOnScreen && captureSource) {
                                                                    scView.captureFrame();
                                                                }
                                                            }
                                                        }

                                                        Timer {
                                                            interval: 220
                                                            repeat: true
                                                            running: overviewWin.isActiveOnScreen && winDragArea.containsMouse && scView.captureSource !== null
                                                            onTriggered: scView.captureFrame()
                                                        }

                                                        Connections {
                                                            target: overviewWin
                                                            function onIsActiveOnScreenChanged() {
                                                                if (overviewWin.isActiveOnScreen && scView.captureSource) {
                                                                    scView.captureFrame();
                                                                }
                                                            }
                                                        }

                                                        Timer {
                                                            id: captureRetryTimer
                                                            interval: 180
                                                            repeat: true
                                                            running: overviewWin.isActiveOnScreen && !scView.hasContent && scView.retryCount < 8
                                                            onTriggered: {
                                                                scView.retryCount++;
                                                                if (!scView.captureSource) {
                                                                    overviewScope.toplevelRevision++;
                                                                } else {
                                                                    scView.captureFrame();
                                                                }
                                                            }
                                                        }

                                                        Rectangle {
                                                            anchors.fill: parent
                                                            gradient: Gradient {
                                                                orientation: Gradient.Vertical
                                                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.15) }
                                                                GradientStop { position: 0.6; color: Qt.rgba(0, 0, 0, 0.30) }
                                                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.62) }
                                                            }
                                                        }
                                                    }

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        z: 10
                                                        radius: winMiniCard.radius
                                                        color: "transparent"
                                                        border.color: winDragArea.containsMouse
                                                            ? overviewScope.mauve
                                                            : (winContainer.winData.floating ? Qt.alpha(overviewScope.yellow, 0.75) : overviewScope.hairlineStrong)
                                                        border.width: winDragArea.containsMouse ? overviewWin.s(2) : 1
                                                        Behavior on border.color { ColorAnimation { duration: 120 } }
                                                    }

                                                    ColumnLayout {
                                                        anchors.centerIn: parent
                                                        width: parent.width - overviewWin.s(8)
                                                        spacing: overviewWin.s(3)

                                                        Rectangle {
                                                            Layout.alignment: Qt.AlignHCenter
                                                            Layout.preferredWidth: Math.min(winMiniCard.width * 0.42, overviewWin.s(32))
                                                            Layout.preferredHeight: Layout.preferredWidth
                                                            radius: overviewWin.s(8)
                                                            color: Qt.alpha(overviewScope.crust, 0.72)
                                                            border.width: 1
                                                            border.color: overviewScope.hairlineStrong

                                                            Image {
                                                                anchors.centerIn: parent
                                                                width: parent.width * 0.68
                                                                height: parent.height * 0.68
                                                                source: winContainer.winData.icon.startsWith("/")
                                                                    ? "file://" + winContainer.winData.icon
                                                                    : "image://icon/" + winContainer.winData.icon
                                                                sourceSize: Qt.size(48, 48)
                                                                fillMode: Image.PreserveAspectFit
                                                                asynchronous: true
                                                                smooth: true
                                                                mipmap: true
                                                                onStatusChanged: {
                                                                    if (status === Image.Error && source.toString() !== "image://icon/application-x-executable") {
                                                                        source = "image://icon/application-x-executable";
                                                                    }
                                                                }
                                                            }
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            Layout.alignment: Qt.AlignHCenter
                                                            text: winContainer.winData.title
                                                            horizontalAlignment: Text.AlignHCenter
                                                            font.family: "SF Pro Text"
                                                            font.pixelSize: overviewWin.s(9)
                                                            font.weight: Font.DemiBold
                                                            color: overviewScope.text
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: winDragArea
                                                        anchors.fill: parent
                                                        enabled: !overviewScope.isHoldMode
                                                        hoverEnabled: !overviewScope.isHoldMode
                                                        cursorShape: Qt.PointingHandCursor

                                                        drag.target: winContainer
                                                        drag.axis: Drag.XAndYAxis

                                                        onPressed: {
                                                            winContainer.x = winContainer.x;
                                                            winContainer.y = winContainer.y;
                                                            winContainer.z = 9999;
                                                            winContainer.winAddress = winContainer.winData.address || "";
                                                            winContainer.winSourceWs = wsCard.wsId;
                                                            overviewScope.draggedWindowAddress = winContainer.winData.address || "";
                                                            overviewScope.draggedFromWs = wsCard.wsId;
                                                            overviewScope.isDragging = true;
                                                            winContainer.Drag.hotSpot.x = winContainer.width / 2;
                                                            winContainer.Drag.hotSpot.y = winContainer.height / 2;
                                                        }

                                                        onReleased: {
                                                            if (winContainer.Drag.active) {
                                                                winContainer.Drag.drop();
                                                            }
                                                            overviewScope.draggedWindowAddress = "";
                                                            overviewScope.draggedFromWs = 0;
                                                            overviewScope.isDragging = false;
                                                            winContainer.x = Qt.binding(function() { return winContainer.origX; });
                                                            winContainer.y = Qt.binding(function() { return winContainer.origY; });
                                                            winContainer.z = Qt.binding(function() { return winContainer.winData.floating ? 100 : 1; });
                                                        }

                                                        onCanceled: {
                                                            overviewScope.draggedWindowAddress = "";
                                                            overviewScope.draggedFromWs = 0;
                                                            overviewScope.isDragging = false;
                                                            winContainer.x = Qt.binding(function() { return winContainer.origX; });
                                                            winContainer.y = Qt.binding(function() { return winContainer.origY; });
                                                            winContainer.z = Qt.binding(function() { return winContainer.winData.floating ? 100 : 1; });
                                                        }

                                                        onClicked: overviewScope.focusWindow(winContainer.winData.address)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // TRASHCAN DROP ZONE (interactive Super + O mode only)
                        Rectangle {
                            id: trashZone
                            visible: !overviewScope.isHoldMode
                            readonly property bool isArmed: overviewScope.isDragging || overviewScope.isDraggingWorkspace
                            readonly property bool isHot: overviewScope.isOverTrash || overviewScope.isOverTrashWs

                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: overviewWin.trashH
                            Layout.maximumHeight: overviewWin.trashH
                            radius: overviewWin.s(9)
                            color: isHot
                                ? overviewScope.red
                                : (isArmed ? Qt.alpha(overviewScope.red, 0.12) : Qt.alpha(overviewScope.crust, 0.35))
                            border.color: isHot
                                ? overviewScope.red
                                : (isArmed ? Qt.alpha(overviewScope.red, 0.50) : overviewScope.hairline)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            DropArea {
                                anchors.fill: parent
                                keys: ["window-card", "workspace-card"]

                                onEntered: (drag) => {
                                    if (drag.keys.indexOf("workspace-card") !== -1) {
                                        overviewScope.isOverTrashWs = true;
                                    } else {
                                        overviewScope.isOverTrash = true;
                                    }
                                }

                                onExited: {
                                    overviewScope.isOverTrashWs = false;
                                    overviewScope.isOverTrash = false;
                                }

                                onDropped: (drop) => {
                                    let wasWs = overviewScope.isOverTrashWs;
                                    let wasWin = overviewScope.isOverTrash;
                                    overviewScope.isOverTrashWs = false;
                                    overviewScope.isOverTrash = false;

                                    if (drop.keys.indexOf("workspace-card") !== -1 || wasWs) {
                                        let wsId = (drop.source && drop.source.sourceWsId) ? drop.source.sourceWsId : overviewScope.draggedWorkspaceId;
                                        overviewScope.isDraggingWorkspace = false;
                                        overviewScope.draggedWorkspaceId = 0;
                                        if (wsId > 0) {
                                            overviewScope.closeWorkspace(wsId);
                                            drop.accept();
                                        }
                                    } else if (drop.keys.indexOf("window-card") !== -1 || wasWin) {
                                        let addr = (drop.source && drop.source.winAddress) ? drop.source.winAddress : overviewScope.draggedWindowAddress;
                                        overviewScope.isDragging = false;
                                        overviewScope.draggedWindowAddress = "";
                                        overviewScope.draggedFromWs = 0;
                                        if (addr !== "") {
                                            overviewScope.closeWindow(addr);
                                            drop.accept();
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: overviewWin.s(7)

                                Text {
                                    text: "󰆴"
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: overviewWin.s(13)
                                    color: trashZone.isHot ? overviewScope.crust : (trashZone.isArmed ? overviewScope.red : overviewScope.overlay1)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                Text {
                                    text: overviewScope.isOverTrashWs
                                        ? ("Release to close Workspace " + overviewScope.draggedWorkspaceId)
                                        : (overviewScope.isOverTrash ? "Release to close window" : "Drop window or workspace here to close")
                                    font.family: "SF Pro Text"
                                    font.pixelSize: overviewWin.s(10)
                                    font.weight: trashZone.isHot ? Font.Bold : Font.Medium
                                    color: trashZone.isHot ? overviewScope.crust : (trashZone.isArmed ? overviewScope.red : overviewScope.overlay1)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }
                    }

                    // Safety release catcher
                    MouseArea {
                        anchors.fill: parent
                        z: (overviewScope.isDraggingWorkspace || overviewScope.isDragging) ? 99990 : -1
                        enabled: overviewScope.isDraggingWorkspace || overviewScope.isDragging
                        onClicked: overviewScope.resetDragState()
                        onReleased: overviewScope.resetDragState()
                    }

                    // Floating ghost preview for workspace dragging
                    Item {
                        id: wsDragProxy
                        width: overviewWin.s(180)
                        height: Math.round(width / overviewScope.monocleRatio)
                        visible: overviewScope.isDraggingWorkspace && overviewScope.draggedWorkspaceId > 0
                        z: 99999

                        property int sourceWsId: 0

                        Drag.active: overviewScope.isDraggingWorkspace
                        Drag.keys: ["workspace-card"]
                        Drag.source: wsDragProxy
                        Drag.hotSpot.x: width / 2
                        Drag.hotSpot.y: height / 2
                        Drag.onDragFinished: {
                            overviewScope.draggedWorkspaceId = 0;
                            overviewScope.isDraggingWorkspace = false;
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: overviewWin.s(10)
                            color: Qt.alpha(overviewScope.base, 0.94)
                            border.color: overviewScope.mauve
                            border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: overviewWin.s(4)

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "WS " + overviewScope.draggedWorkspaceId.toString().padStart(2, "0")
                                    font.family: "SF Mono"
                                    font.pixelSize: overviewWin.s(14)
                                    font.weight: Font.Bold
                                    color: overviewScope.mauve
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "󰓡 Swap  ·  󰆴 Close"
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: overviewWin.s(10)
                                    color: overviewScope.subtext0
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
