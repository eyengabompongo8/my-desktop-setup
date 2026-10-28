import QtQuick
import Quickshell
import Quickshell.Hyprland

Item {
    id: tracker
    visible: false

    property var screen
    property var hyprMon: Hyprland.monitorFor(tracker.screen)
    property int trackedSpecialWorkspaceId: 0
    property string trackedSpecialWorkspaceName: ""
    property int fsTrigger: 0

    Component.onCompleted: {
        if (tracker.hyprMon && tracker.hyprMon.lastIpcObject && tracker.hyprMon.lastIpcObject.specialWorkspace) {
            tracker.trackedSpecialWorkspaceId = tracker.hyprMon.lastIpcObject.specialWorkspace.id || 0;
            tracker.trackedSpecialWorkspaceName = tracker.hyprMon.lastIpcObject.specialWorkspace.name || "";
        }
    }

    Connections {
        target: tracker.hyprMon
        function onLastIpcObjectChanged() {
            if (tracker.hyprMon && tracker.hyprMon.lastIpcObject && tracker.hyprMon.lastIpcObject.specialWorkspace) {
                tracker.trackedSpecialWorkspaceId = tracker.hyprMon.lastIpcObject.specialWorkspace.id || 0;
                tracker.trackedSpecialWorkspaceName = tracker.hyprMon.lastIpcObject.specialWorkspace.name || "";
            }
            tracker.fsTrigger++;
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event) return;
            let evName = event.name;
            if (evName === "activespecial" || evName === "activespecialv2") {
                let parts = event.data ? event.data.split(",") : [];
                let monName = "";
                let specialName = "";
                let specialId = 0;
                if (evName === "activespecialv2" && parts.length >= 3) {
                    specialId = parseInt(parts[0]) || 0;
                    specialName = parts[1] || "";
                    monName = parts[2] || "";
                } else if (parts.length >= 2) {
                    specialName = parts[0] || "";
                    monName = parts[1] || "";
                }
                if (!monName || (tracker.hyprMon && monName === tracker.hyprMon.name)) {
                    tracker.trackedSpecialWorkspaceId = specialId;
                    tracker.trackedSpecialWorkspaceName = specialName;
                }
                tracker.fsTrigger++;
                Hyprland.refreshMonitors();
                Hyprland.refreshWorkspaces();
            } else if (evName === "fullscreen" || evName === "changefloatingmode" || evName === "openwindow" || evName === "closewindow" || evName === "movewindow" || evName === "movewindowv2") {
                tracker.fsTrigger++;
                Hyprland.refreshMonitors();
                Hyprland.refreshWorkspaces();
                Hyprland.refreshToplevels();
            }
        }
    }

    readonly property bool isWindowFullscreen: {
        let _dep = fsTrigger;
        if (!hyprMon) return false;

        let isSpecialActive = (trackedSpecialWorkspaceId !== 0 || trackedSpecialWorkspaceName !== "") ||
            (hyprMon.lastIpcObject && hyprMon.lastIpcObject.specialWorkspace &&
             (hyprMon.lastIpcObject.specialWorkspace.id !== 0 || (hyprMon.lastIpcObject.specialWorkspace.name && hyprMon.lastIpcObject.specialWorkspace.name !== "")));

        let targetWsId = 0;
        let targetWsName = "";

        if (isSpecialActive) {
            targetWsId = trackedSpecialWorkspaceId !== 0 ? trackedSpecialWorkspaceId :
                (hyprMon.lastIpcObject && hyprMon.lastIpcObject.specialWorkspace ? (hyprMon.lastIpcObject.specialWorkspace.id || 0) : 0);
            targetWsName = trackedSpecialWorkspaceName !== "" ? trackedSpecialWorkspaceName :
                (hyprMon.lastIpcObject && hyprMon.lastIpcObject.specialWorkspace ? (hyprMon.lastIpcObject.specialWorkspace.name || "") : "");
        } else {
            if (!hyprMon.activeWorkspace) return false;
            targetWsId = hyprMon.activeWorkspace.id;
            targetWsName = hyprMon.activeWorkspace.name;
        }

        let targetWs = (!isSpecialActive && hyprMon.activeWorkspace) ? hyprMon.activeWorkspace : null;
        if (!targetWs && typeof Hyprland !== "undefined" && Hyprland.workspaces) {
            let wsList = Hyprland.workspaces.values || [];
            for (let i = 0; i < wsList.length; i++) {
                let ws = wsList[i];
                if (ws && ((targetWsId !== 0 && ws.id === targetWsId) || (targetWsName !== "" && ws.name === targetWsName))) {
                    targetWs = ws;
                    break;
                }
            }
        }

        function isToplevelFullscreen(t) {
            if (!t) return false;
            let obj = t.lastIpcObject;
            if ((obj && (obj.fullscreen === 2 || obj.fullscreen === true || obj.fullscreenMode === 2)) || (t.wayland && t.wayland.fullscreen)) {
                return true;
            }
            return false;
        }

        let tls = (targetWs && targetWs.toplevels) ? targetWs.toplevels.values : [];
        if (tls && tls.length > 0) {
            for (let i = 0; i < tls.length; i++) {
                if (isToplevelFullscreen(tls[i])) return true;
            }
        }

        if (typeof Hyprland !== "undefined" && Hyprland.toplevels) {
            let all = Hyprland.toplevels.values || [];
            for (let i = 0; i < all.length; i++) {
                let t = all[i];
                if (t && t.workspace && ((targetWsId !== 0 && t.workspace.id === targetWsId) || (targetWsName !== "" && t.workspace.name === targetWsName))) {
                    if (isToplevelFullscreen(t)) return true;
                }
            }
        }

        return false;
    }
}
