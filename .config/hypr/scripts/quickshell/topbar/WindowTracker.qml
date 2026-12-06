import QtQuick
import Quickshell
import Quickshell.Hyprland

Item {
    id: root

    property var windows: []
    property var groups: ({})
    property var groupOrder: []
    readonly property int count: windows.length
    readonly property int groupCount: groupOrder.length
    property int updateSeq: 0

    signal updated()

    property var _mruTimestamps: ({})
    property var _cycleState: ({ groupKey: "", order: [], index: -1 })

    // Known app class to icon overrides
    readonly property var iconOverrides: ({
        "zen": "zen-browser",
        "zen-beta": "zen-browser",
        "zen-alpha": "zen-browser",
        "code": "com.visualstudio.code",
        "code-oss": "com.visualstudio.code.oss",
        "codium": "vscodium",
        "vscodium": "vscodium",
        "obs": "com.obsproject.Studio",
        "obs-studio": "com.obsproject.Studio",
        "kitty": "kitty",
        "alacritty": "Alacritty",
        "foot": "foot",
        "wezterm": "org.wezfurlong.wezterm",
        "discord": "discord",
        "vesktop": "vesktop",
        "spotify": "spotify",
        "spotify-launcher": "spotify",
        "nautilus": "org.gnome.Nautilus",
        "thunar": "thunar",
        "dolphin": "dolphin",
        "firefox": "firefox",
        "chromium": "chromium",
        "google-chrome": "google-chrome",
        "brave-browser": "brave-browser",
        "steam": "steam",
        "telegram-desktop": "telegram",
        "org.telegram.desktop": "telegram",
        "mpv": "mpv",
        "vlc": "vlc",
        "pavucontrol": "pavucontrol",
        "gimp": "gimp",
        "inkscape": "inkscape",
        "blender": "blender"
    })

    function resolveIcon(cls) {
        if (!cls) return "application-x-executable";
        let raw = cls.toString().trim();
        let key = raw.toLowerCase();
        if (iconOverrides[key]) return iconOverrides[key];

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
            if (iconOverrides[last]) return iconOverrides[last];
            if (typeof DesktopEntries !== "undefined") {
                let entry = DesktopEntries.heuristicLookup(last) || DesktopEntries.byId(last);
                if (entry && entry.icon) return entry.icon;
            }
            if (last && last.length > 2) return last;
        }

        return key;
    }

    Timer {
        id: debounceTimer
        interval: 35
        repeat: false
        onTriggered: root._rebuild()
    }

    function _requestRebuild() {
        if (!debounceTimer.running) {
            debounceTimer.restart();
        }
    }

    Timer {
        id: periodicSyncTimer
        interval: 2000
        repeat: true
        running: true
        onTriggered: root._requestRebuild()
    }

    Component.onCompleted: {
        root._requestRebuild();
    }

    Connections {
        target: (typeof Hyprland !== "undefined") ? Hyprland : null
        function onActiveToplevelChanged() {
            if (Hyprland.activeToplevel && Hyprland.activeToplevel.address) {
                let raw = Hyprland.activeToplevel.address;
                let addr = typeof raw === "number" ? ("0x" + raw.toString(16)) : (raw.toString().startsWith("0x") ? raw.toString() : ("0x" + raw.toString()));
                addr = addr.toLowerCase();
                root._mruTimestamps[addr] = Date.now();
            }
            root._requestRebuild();
        }
        function onFocusedMonitorChanged() { root._requestRebuild(); }
        function onFocusedWorkspaceChanged() { root._requestRebuild(); }
        function onRawEvent(event) {
            if (!event || !event.name) return;
            let n = event.name;
            if (n === "activewindow" || n === "activewindowv2" || n === "openwindow" || n === "closewindow" || n === "movewindow" || n === "workspace" || n === "focusedmon") {
                root._requestRebuild();
            }
        }
    }

    Connections {
        target: (typeof Hyprland !== "undefined" && Hyprland.toplevels) ? Hyprland.toplevels : null
        function onValuesChanged() { root._requestRebuild(); }
    }

    function _rebuild() {
        if (typeof Hyprland === "undefined" || !Hyprland.toplevels) {
            root.windows = [];
            root.groups = {};
            root.groupOrder = [];
            root.updateSeq++;
            root.updated();
            return;
        }

        let rawList = Hyprland.toplevels.values || [];
        let list = [];

        let curActiveAddr = "";
        if (Hyprland.activeToplevel && Hyprland.activeToplevel.address) {
            let a = Hyprland.activeToplevel.address;
            curActiveAddr = (typeof a === "number" ? ("0x" + a.toString(16)) : (a.toString().startsWith("0x") ? a.toString() : ("0x" + a.toString()))).toLowerCase();
        }

        let activeWsId = 1;
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) {
            activeWsId = Hyprland.focusedWorkspace.id;
        } else if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace && Hyprland.focusedMonitor.activeWorkspace.id) {
            activeWsId = Hyprland.focusedMonitor.activeWorkspace.id;
        }

        for (let i = 0; i < rawList.length; i++) {
            let t = rawList[i];
            if (!t) continue;

            let ipc = t.lastIpcObject || {};
            if (ipc.mapped === false || ipc.hidden === true) continue;

            let rawAddr = t.address || ipc.address || "";
            if (!rawAddr) continue;
            let addr = typeof rawAddr === "number" ? ("0x" + rawAddr.toString(16)) : (rawAddr.toString().startsWith("0x") ? rawAddr.toString() : ("0x" + rawAddr.toString()));
            addr = addr.toLowerCase();

            let cls = ipc["class"] || ipc["initialClass"] || t.appId || "Window";
            let rawAppLower = cls.toLowerCase();
            if (rawAppLower.indexOf("quickshell") !== -1 || rawAppLower === "satty") continue;

            let title = t.title || ipc.title || cls;
            let icon = root.resolveIcon(cls);
            let wsId = (t.workspace && t.workspace.id !== undefined) ? t.workspace.id : ((ipc.workspace && ipc.workspace.id !== undefined) ? ipc.workspace.id : 1);
            let isFocused = (curActiveAddr !== "" && addr === curActiveAddr);

            let lastFocus = root._mruTimestamps[addr] || 0;
            if (isFocused) {
                lastFocus = Date.now();
                root._mruTimestamps[addr] = lastFocus;
            }

            list.push({
                address: addr,
                className: cls,
                title: title,
                icon: icon,
                workspaceId: wsId,
                isCurrentWorkspace: (wsId === activeWsId),
                focused: isFocused,
                lastFocus: lastFocus
            });
        }

        let newGroups = {};
        let newGroupOrder = [];

        for (let j = 0; j < list.length; j++) {
            let win = list[j];
            let gKey = win.className.toLowerCase();

            if (!newGroups[gKey]) {
                newGroups[gKey] = {
                    groupKey: gKey,
                    appName: win.className,
                    icon: win.icon,
                    windows: [],
                    count: 0,
                    focused: false,
                    hasCurrentWorkspace: false,
                    lastFocus: 0
                };
                newGroupOrder.push(gKey);
            }

            let grp = newGroups[gKey];
            grp.windows.push(win);
            grp.count = grp.windows.length;
            if (win.focused) grp.focused = true;
            if (win.isCurrentWorkspace) grp.hasCurrentWorkspace = true;
            if (win.lastFocus > grp.lastFocus) grp.lastFocus = win.lastFocus;
        }

        // Maintain fixed/stable dock icon order (first-seen / insertion order)
        let stableOrder = [];
        // 1. Keep existing groups in their established order
        for (let k = 0; k < root.groupOrder.length; k++) {
            let key = root.groupOrder[k];
            if (newGroups[key]) {
                stableOrder.push(key);
            }
        }
        // 2. Append newly launched apps to the end
        for (let k = 0; k < newGroupOrder.length; k++) {
            let key = newGroupOrder[k];
            if (stableOrder.indexOf(key) === -1) {
                stableOrder.push(key);
            }
        }
        newGroupOrder = stableOrder;

        root.windows = list;
        root.groups = newGroups;
        root.groupOrder = newGroupOrder;
        root.updateSeq++;
        root.updated();
    }

    function cycleGroup(grpKey) {
        if (!grpKey || !root.groups || !root.groups[grpKey]) return;
        let grp = root.groups[grpKey];
        let wins = grp.windows || [];
        if (wins.length === 0) return;

        if (wins.length === 1) {
            root._cycleState = { groupKey: grpKey, order: [wins[0].address], index: 0 };
            root.focusWindow(wins[0].address);
            return;
        }

        // Find currently focused window in this group (if any)
        let focusedAddr = "";
        let liveAddrs = {};
        for (let i = 0; i < wins.length; i++) {
            liveAddrs[wins[i].address] = true;
            if (wins[i].focused) focusedAddr = wins[i].address;
        }

        let cs = root._cycleState;
        let validOrder = [];
        if (cs && cs.groupKey === grpKey && cs.order && cs.order.length > 0) {
            for (let j = 0; j < cs.order.length; j++) {
                if (liveAddrs[cs.order[j]]) validOrder.push(cs.order[j]);
            }
            // Append any newly opened windows for this group
            for (let i = 0; i < wins.length; i++) {
                if (validOrder.indexOf(wins[i].address) === -1) {
                    validOrder.push(wins[i].address);
                }
            }
        }

        // Continue existing cycle if the currently focused window matches our last cycled target
        let expectedAddr = (cs && cs.order && cs.index >= 0 && cs.index < cs.order.length) ? cs.order[cs.index] : "";
        if (validOrder.length > 1 && focusedAddr !== "" && focusedAddr === expectedAddr) {
            let curPos = validOrder.indexOf(focusedAddr);
            let nextIdx = (curPos + 1) % validOrder.length;
            root._cycleState = { groupKey: grpKey, order: validOrder, index: nextIdx };
            root.focusWindow(validOrder[nextIdx]);
            return;
        }

        // Otherwise start a fresh cycle ordered by most-recently-used (descending)
        let sorted = wins.slice().sort(function(a, b) {
            return (b.lastFocus || 0) - (a.lastFocus || 0);
        });
        let order = sorted.map(function(w) { return w.address; });

        // If the most recent window is already focused, step to the next one; otherwise focus the most recent one
        let startIdx = (focusedAddr !== "" && order[0] === focusedAddr && order.length > 1) ? 1 : 0;
        root._cycleState = { groupKey: grpKey, order: order, index: startIdx };
        root.focusWindow(order[startIdx]);
    }

    function focusWindow(winOrGroup) {
        if (!winOrGroup) return;
        let addr = "";
        if (typeof winOrGroup === "string") {
            addr = winOrGroup;
        } else if (winOrGroup.address) {
            addr = winOrGroup.address;
        }

        if (addr) {
            let formattedAddr = addr.toString();
            if (!formattedAddr.startsWith("0x") && !formattedAddr.startsWith("0X")) {
                formattedAddr = "0x" + formattedAddr;
            }
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ window = 'address:" + formattedAddr + "' })"]);
        }
    }

    function closeWindow(winOrGroup) {
        if (!winOrGroup) return;
        let addr = "";
        if (typeof winOrGroup === "string") {
            addr = winOrGroup;
        } else if (winOrGroup.address) {
            addr = winOrGroup.address;
        } else if (winOrGroup.windows && winOrGroup.windows.length > 0) {
            let wins = winOrGroup.windows;
            let target = wins[0];
            for (let i = 0; i < wins.length; i++) {
                if (wins[i].focused) { target = wins[i]; break; }
            }
            addr = target.address;
        }

        if (addr) {
            let formattedAddr = addr.toString();
            if (!formattedAddr.startsWith("0x") && !formattedAddr.startsWith("0X")) {
                formattedAddr = "0x" + formattedAddr;
            }
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.window.close({ window = 'address:" + formattedAddr + "' })"]);
        }
    }
}
