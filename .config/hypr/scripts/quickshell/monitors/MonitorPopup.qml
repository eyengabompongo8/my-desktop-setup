import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: window
    focus: true

    property bool standaloneWindow: false
    property var dragContainer: null
    signal requestClose()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragEnded()

    Caching { id: paths }

    // --- Responsive Scaling Logic ---
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    // Custom File Logger
    function debugLog(msg) {
        let safeMsg = msg.replace(/'/g, "'\\''");
        Quickshell.execDetached(["sh", "-c", "echo '" + safeMsg + "' >> " + paths.logDir + "/monitor_popup.log"]);
    }

    // -------------------------------------------------------------------------
    // COLORS (Dynamic Matugen Palette - Precision Design System)
    // -------------------------------------------------------------------------
    MatugenColors { id: _theme }
    readonly property color base: _theme.base
    readonly property color mantle: _theme.mantle
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color overlay0: _theme.overlay0 || "#6c7086"
    readonly property color overlay1: _theme.overlay1 || "#7f849c"
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2

    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color blue: _theme.blue || "#89b4fa"
    readonly property color pink: _theme.pink || "#f5c2e7"
    readonly property color teal: _theme.teal || "#94e2d5"
    readonly property color yellow: _theme.yellow || "#f9e2af"
    readonly property color peach: _theme.peach || "#fab387"
    readonly property color green: _theme.green || "#a6e3a1"
    readonly property color red: _theme.red || "#f38ba8"
    readonly property color sapphire: _theme.sapphire || "#74c7ec"

    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & MATH
    // -------------------------------------------------------------------------
    property int activeEditIndex: 0
    property int modelRevision: 0
    property real uiScale: 0.10
    property var monitorModes: ({})

    property int originalLayoutOriginX: 0
    property int originalLayoutOriginY: 0

    ListModel {
        id: monitorsModel
    }

    readonly property var activeMonitor: {
        let _rev = window.modelRevision;
        if (monitorsModel.count === 0) return null;
        let idx = Math.max(0, Math.min(window.activeEditIndex, monitorsModel.count - 1));
        return monitorsModel.get(idx);
    }

    readonly property bool activeIsOff: activeMonitor ? activeMonitor.disabled === true : false
    readonly property bool activeIsMirror: activeMonitor ? (!activeMonitor.disabled && activeMonitor.mirrorOf !== "") : false
    readonly property bool activeIsExtend: activeMonitor ? (!activeMonitor.disabled && activeMonitor.mirrorOf === "") : true
    readonly property bool activeIsMain: activeMonitor ? (activeMonitor.isMain === true) : false
    readonly property bool activeIsHdmi: activeMonitor ? (activeMonitor.name || "").indexOf("HDMI-") === 0 : false
    readonly property bool activeFullRgb: activeMonitor ? activeMonitor.fullRgb === true : false
    readonly property var curatedScales: [0.75, 1.0, 1.2, 1.25, 1.333333, 1.5, 1.6, 1.75, 2.0, 2.5, 3.0]

    readonly property color activeAccent: {
        if (window.activeIsOff) return window.red;
        if (window.activeIsMirror) return window.mauve;
        return window.blue;
    }

    readonly property int currentTransform: activeMonitor ? activeMonitor.transform : 0
    readonly property bool currentIsPortrait: currentTransform === 1 || currentTransform === 3

    readonly property real currentSimW: {
        if (!activeMonitor) return 1920;
        return currentIsPortrait ? activeMonitor.resH : activeMonitor.resW;
    }

    readonly property real currentSimH: {
        if (!activeMonitor) return 1080;
        return currentIsPortrait ? activeMonitor.resW : activeMonitor.resH;
    }

    readonly property var currentAvailableModes: {
        if (!activeMonitor) return [];
        return window.monitorModes[activeMonitor.name] || [];
    }

    readonly property var availableResolutions: {
        let resSet = new Set();
        for (let i = 0; i < currentAvailableModes.length; i++) {
            let res = currentAvailableModes[i].split("@")[0];
            if (res) resSet.add(res);
        }
        if (activeMonitor && activeMonitor.resW > 0 && activeMonitor.resH > 0) {
            resSet.add(activeMonitor.resW + "x" + activeMonitor.resH);
        }
        return Array.from(resSet);
    }

    readonly property var availableRates: {
        if (!activeMonitor) return [];
        let currentRes = activeMonitor.resW + "x" + activeMonitor.resH;
        let rateSet = new Set();
        for (let i = 0; i < currentAvailableModes.length; i++) {
            let parts = currentAvailableModes[i].split("@");
            if (parts[0] === currentRes && parts.length > 1) {
                let r = Math.round(parseFloat(parts[1].replace("Hz", "")));
                if (!isNaN(r) && r > 0) rateSet.add(r);
            }
        }
        let curR = Math.round(parseFloat(activeMonitor.rate));
        if (!isNaN(curR) && curR > 0) rateSet.add(curR);
        return Array.from(rateSet).sort(function(a, b) { return b - a; });
    }

    // -------------------------------------------------------------------------
    // CRISP ENTRANCE ANIMATION
    // -------------------------------------------------------------------------
    property real introProgress: 0.0
    NumberAnimation on introProgress {
        id: introAnim
        from: 0.0
        to: 1.0
        duration: 220
        easing.type: Easing.OutCubic
        running: true
    }

    onVisibleChanged: {
        if (visible) {
            introAnim.restart();
            if (!displayPoller.running) displayPoller.running = true;
            window.forceActiveFocus();
        }
    }

    // -------------------------------------------------------------------------
    // KEYBOARD NAVIGATION
    // -------------------------------------------------------------------------
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
            if (monitorsModel.count > 1) {
                window.activeEditIndex = (window.activeEditIndex + 1) % monitorsModel.count;
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab && (event.modifiers & Qt.ControlModifier)) {
            if (monitorsModel.count > 1) {
                window.activeEditIndex = (window.activeEditIndex - 1 + monitorsModel.count) % monitorsModel.count;
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_R && (event.modifiers & Qt.ControlModifier)) {
            if (!displayPoller.running) displayPoller.running = true;
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            window.requestClose();
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!scaleInput.activeFocus && !posInput.activeFocus) {
                let persist = (event.modifiers & Qt.ControlModifier) !== 0;
                window.triggerApply(persist);
                event.accepted = true;
            }
        }
    }

    // -------------------------------------------------------------------------
    // MATHEMATICAL PERIMETER GLUE (Virtual Coordinates - Do not scale)
    // -------------------------------------------------------------------------
    function isOverlapping(ax, ay, aw, ah, bx, by, bw, bh) {
        return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
    }

    function isOverlappingAny(x, y, w, h, skipIdx) {
        for (let i = 0; i < monitorsModel.count; i++) {
            if (i === skipIdx) continue;
            let m = monitorsModel.get(i);
            let isP = m.transform === 1 || m.transform === 3;
            let mW = ((isP ? m.resH : m.resW) / m.sysScale) * window.uiScale;
            let mH = ((isP ? m.resW : m.resH) / m.sysScale) * window.uiScale;
            if (isOverlapping(x, y, w, h, m.uiX, m.uiY, mW, mH)) return true;
        }
        return false;
    }

    function getPerimeterSnap(pX, pY, sX, sY, sW, sH, mW, mH, snapT) {
        let edges = [
            { x1: sX - mW, x2: sX + sW, y1: sY - mH, y2: sY - mH },
            { x1: sX - mW, x2: sX + sW, y1: sY + sH, y2: sY + sH },
            { x1: sX - mW, x2: sX - mW, y1: sY - mH, y2: sY + sH },
            { x1: sX + sW, x2: sX + sW, y1: sY - mH, y2: sY + sH }
        ];

        let bestX = pX;
        let bestY = pY;
        let minDist = 999999;

        for (let i = 0; i < 4; i++) {
            let e = edges[i];

            let cx = Math.max(e.x1, Math.min(pX, e.x2));
            let cy = Math.max(e.y1, Math.min(pY, e.y2));

            if (Math.abs(cx - sX) < snapT) cx = sX;
            if (Math.abs(cx - (sX + sW - mW)) < snapT) cx = sX + sW - mW;
            if (Math.abs(cx - (sX + sW / 2 - mW / 2)) < snapT) cx = sX + sW / 2 - mW / 2;

            if (Math.abs(cy - sY) < snapT) cy = sY;
            if (Math.abs(cy - (sY + sH - mH)) < snapT) cy = sY + sH - mH;
            if (Math.abs(cy - (sY + sH / 2 - mH / 2)) < snapT) cy = sY + sH / 2 - mH / 2;

            let dist = Math.hypot(pX - cx, pY - cy);
            if (dist < minDist) {
                minDist = dist;
                bestX = cx;
                bestY = cy;
            }
        }
        return { x: bestX, y: bestY };
    }

    function forceLayoutUpdate() {
        if (monitorsModel.count < 2) return;

        let mIdx = window.activeEditIndex;
        let mModel = monitorsModel.get(mIdx);
        let isP = mModel.transform === 1 || mModel.transform === 3;
        let mW = ((isP ? mModel.resH : mModel.resW) / mModel.sysScale) * window.uiScale;
        let mH = ((isP ? mModel.resW : mModel.resH) / mModel.sysScale) * window.uiScale;

        let bestX = mModel.uiX;
        let bestY = mModel.uiY;
        let bestDist = 999999;

        for (let i = 0; i < monitorsModel.count; i++) {
            if (i === mIdx) continue;
            let sModel = monitorsModel.get(i);
            let sIsP = sModel.transform === 1 || sModel.transform === 3;
            let sW = ((sIsP ? sModel.resH : sModel.resW) / sModel.sysScale) * window.uiScale;
            let sH = ((sIsP ? sModel.resW : sModel.resH) / sModel.sysScale) * window.uiScale;

            let snapped = window.getPerimeterSnap(
                mModel.uiX, mModel.uiY,
                sModel.uiX, sModel.uiY,
                sW, sH, mW, mH, window.s(20)
            );

            let dist = Math.hypot(snapped.x - mModel.uiX, snapped.y - mModel.uiY);
            if (dist < bestDist) {
                bestDist = dist;
                bestX = snapped.x;
                bestY = snapped.y;
            }
        }

        monitorsModel.setProperty(mIdx, "uiX", bestX);
        monitorsModel.setProperty(mIdx, "uiY", bestY);
        window.modelRevision++;
    }

    function activeExtendedCount(excludeIdx) {
        let count = 0;
        for (let i = 0; i < monitorsModel.count; i++) {
            if (i === excludeIdx) continue;
            let m = monitorsModel.get(i);
            if (!m.disabled && m.mirrorOf === "") count++;
        }
        return count;
    }

    function findMirrorTarget(excludeIdx) {
        // Prefer the Main monitor if it is active and not the excluded monitor
        for (let i = 0; i < monitorsModel.count; i++) {
            if (i === excludeIdx) continue;
            let m = monitorsModel.get(i);
            if (!m.disabled && m.mirrorOf === "" && m.isMain === true) return m.name;
        }
        for (let i = 0; i < monitorsModel.count; i++) {
            if (i === excludeIdx) continue;
            let m = monitorsModel.get(i);
            if (!m.disabled && m.mirrorOf === "") return m.name;
        }
        return "";
    }

    function setAsMain(idx) {
        if (idx < 0 || idx >= monitorsModel.count) return;
        let m = monitorsModel.get(idx);
        if (m.disabled) return;
        if (m.mirrorOf !== "") {
            monitorsModel.setProperty(idx, "mirrorOf", "");
        }
        for (let i = 0; i < monitorsModel.count; i++) {
            monitorsModel.setProperty(i, "isMain", i === idx);
        }
        window.modelRevision++;
        delayedLayoutUpdate.restart();
    }

    function formatScaleLabel(val) {
        if (Math.abs(val - 1.333333) < 0.005) return "1.33";
        return (Math.round(val * 100) / 100).toString();
    }

    function requestModeline(idx) {
        if (idx < 0 || idx >= monitorsModel.count) return;
        let m = monitorsModel.get(idx);
        if (!m.fullRgb || m.resW <= 0 || m.resH <= 0) {
            monitorsModel.setProperty(idx, "modeline", "");
            window.modelRevision++;
            return;
        }
        let rateNum = Math.round(parseFloat(m.rate)) || 60;
        cvtRunner.targetIdx = idx;
        cvtRunner.command = ["cvt", "-r", m.resW.toString(), m.resH.toString(), rateNum.toString()];
        if (cvtRunner.running) cvtRunner.running = false;
        cvtRunner.running = true;
    }

    function toggleFullRgb() {
        if (monitorsModel.count === 0) return;
        let idx = window.activeEditIndex;
        let cur = monitorsModel.get(idx).fullRgb === true;
        monitorsModel.setProperty(idx, "fullRgb", !cur);
        if (!cur) {
            window.requestModeline(idx);
        } else {
            monitorsModel.setProperty(idx, "modeline", "");
            window.modelRevision++;
        }
    }

    function setMonitorMode(mode) {
        if (monitorsModel.count === 0) return;
        let idx = window.activeEditIndex;
        let curName = monitorsModel.get(idx).name;

        if (mode === "extend") {
            monitorsModel.setProperty(idx, "disabled", false);
            monitorsModel.setProperty(idx, "mirrorOf", "");

            // Recover resolution if monitor was previously disabled
            let curM = monitorsModel.get(idx);
            if (curM.resW <= 0 || curM.resH <= 0) {
                let modes = window.monitorModes[curName] || [];
                if (modes.length > 0) {
                    let parts = modes[0].split("@");
                    let wh = parts[0].split("x");
                    if (wh.length === 2) {
                        monitorsModel.setProperty(idx, "resW", parseInt(wh[0]) || 1920);
                        monitorsModel.setProperty(idx, "resH", parseInt(wh[1]) || 1080);
                    }
                    if (parts.length > 1) {
                        let r = Math.round(parseFloat(parts[1].replace("Hz", "")));
                        if (!isNaN(r) && r > 0) monitorsModel.setProperty(idx, "rate", r.toString());
                    }
                }
            }

            let firstMonitor = null;
            for (let i = 0; i < monitorsModel.count; i++) {
                if (i !== idx && !monitorsModel.get(i).disabled && monitorsModel.get(i).mirrorOf === "") {
                    firstMonitor = monitorsModel.get(i);
                    break;
                }
            }
            if (firstMonitor) {
                let isP = firstMonitor.transform === 1 || firstMonitor.transform === 3;
                let sW = (isP ? firstMonitor.resH : firstMonitor.resW) / firstMonitor.sysScale * window.uiScale;
                monitorsModel.setProperty(idx, "uiX", firstMonitor.uiX + sW + 10);
                monitorsModel.setProperty(idx, "uiY", firstMonitor.uiY);
            }
        } else if (mode === "mirror") {
            if (monitorsModel.get(idx).isMain === true) {
                Quickshell.execDetached(["notify-send", "Display Update", "Main monitor cannot enter Mirror mode. Set another monitor as Main first."]);
                return;
            }
            let target = window.findMirrorTarget(idx);
            if (target === "") {
                Quickshell.execDetached(["notify-send", "Display Update", "At least one other active display is required to mirror."]);
                return;
            }
            monitorsModel.setProperty(idx, "disabled", false);
            monitorsModel.setProperty(idx, "mirrorOf", target);
            // Prevent mirror chains: any monitor mirroring this one now mirrors the same target
            for (let i = 0; i < monitorsModel.count; i++) {
                if (i !== idx && monitorsModel.get(i).mirrorOf === curName) {
                    monitorsModel.setProperty(i, "mirrorOf", target);
                }
            }
        } else if (mode === "off") {
            if (window.activeExtendedCount(idx) === 0) {
                Quickshell.execDetached(["notify-send", "Display Update", "Cannot turn off the last active display."]);
                return;
            }
            let wasMain = monitorsModel.get(idx).isMain === true;
            monitorsModel.setProperty(idx, "disabled", true);
            monitorsModel.setProperty(idx, "mirrorOf", "");
            monitorsModel.setProperty(idx, "isMain", false);
            if (wasMain) {
                for (let i = 0; i < monitorsModel.count; i++) {
                    if (i !== idx && !monitorsModel.get(i).disabled && monitorsModel.get(i).mirrorOf === "") {
                        monitorsModel.setProperty(i, "isMain", true);
                        break;
                    }
                }
            }
            let fallbackTarget = window.findMirrorTarget(idx);
            for (let i = 0; i < monitorsModel.count; i++) {
                if (i !== idx && monitorsModel.get(i).mirrorOf === curName) {
                    monitorsModel.setProperty(i, "mirrorOf", fallbackTarget);
                }
            }
        }
        window.modelRevision++;
        delayedLayoutUpdate.restart();
    }

    function setTransform(t) {
        if (monitorsModel.count === 0) return;
        monitorsModel.setProperty(window.activeEditIndex, "transform", t);
        window.modelRevision++;
        delayedLayoutUpdate.restart();
    }

    function adjustScale(stepDir) {
        if (monitorsModel.count === 0) return;
        let cur = monitorsModel.get(window.activeEditIndex).sysScale;
        let scales = window.curatedScales;
        let nearestIdx = 0;
        let minDiff = 999;
        for (let i = 0; i < scales.length; i++) {
            let d = Math.abs(scales[i] - cur);
            if (d < minDiff) {
                minDiff = d;
                nearestIdx = i;
            }
        }
        let nextIdx = Math.max(0, Math.min(scales.length - 1, nearestIdx + stepDir));
        monitorsModel.setProperty(window.activeEditIndex, "sysScale", scales[nextIdx]);
        window.modelRevision++;
        delayedLayoutUpdate.restart();
    }

    function setScaleValue(val) {
        if (monitorsModel.count === 0) return;
        monitorsModel.setProperty(window.activeEditIndex, "sysScale", val);
        window.modelRevision++;
        delayedLayoutUpdate.restart();
    }

    Timer {
        id: delayedLayoutUpdate
        interval: 10
        running: false
        repeat: false
        onTriggered: window.forceLayoutUpdate()
    }

    // -------------------------------------------------------------------------
    // NATIVE SYSTEM PROCESSES
    // -------------------------------------------------------------------------
    Process {
        id: cvtRunner
        property int targetIdx: -1
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let idx = cvtRunner.targetIdx;
                if (idx < 0 || idx >= monitorsModel.count) return;
                let lines = this.text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim();
                    if (line.indexOf("Modeline ") === 0) {
                        let match = line.match(/^Modeline\s+"[^"]+"\s+(.+)$/);
                        if (match && match[1]) {
                            let ml = "modeline " + match[1].replace(/\s+/g, " ").trim();
                            monitorsModel.setProperty(idx, "modeline", ml);
                            window.modelRevision++;
                            return;
                        }
                    }
                }
            }
        }
    }

    Process {
        id: displayPoller
        command: ["hyprctl", "monitors", "all", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(this.text.trim());
                    monitorsModel.clear();

                    let savedByName = {};
                    let savedList = (Config.rawSettings && Array.isArray(Config.rawSettings.monitors))
                        ? Config.rawSettings.monitors
                        : [];
                    for (let i = 0; i < savedList.length; i++) {
                        if (savedList[i] && savedList[i].name) {
                            savedByName[savedList[i].name] = savedList[i];
                        }
                    }

                    let idToName = {};
                    let minX = 999999, minY = 999999;

                    for (let i = 0; i < data.length; i++) {
                        idToName[String(data[i].id)] = data[i].name;
                        if (data[i].disabled !== true) {
                            if (data[i].x < minX) minX = data[i].x;
                            if (data[i].y < minY) minY = data[i].y;
                        }
                    }
                    if (minX === 999999) minX = 0;
                    if (minY === 999999) minY = 0;

                    window.originalLayoutOriginX = minX;
                    window.originalLayoutOriginY = minY;

                    let parsedModes = {};
                    for (let i = 0; i < data.length; i++) {
                        parsedModes[data[i].name] = data[i].availableModes || [];
                    }
                    window.monitorModes = parsedModes;

                    let focusedIdx = 0;
                    for (let i = 0; i < data.length; i++) {
                        let scl = data[i].scale !== undefined ? data[i].scale : 1.0;
                        let tf = data[i].transform !== undefined ? data[i].transform : 0;
                        let normalizedX = (data[i].x - minX) * window.uiScale;
                        let normalizedY = (data[i].y - minY) * window.uiScale;
                        let isDisabled = data[i].disabled === true;

                        let rawMirror = data[i].mirrorOf;
                        let resolvedMirror = "";
                        if (rawMirror && rawMirror !== "none" && rawMirror !== "") {
                            resolvedMirror = idToName[String(rawMirror)] || String(rawMirror);
                        }

                        let saved = savedByName[data[i].name];
                        let savedFullRgb = saved ? (saved.fullRgb === true || (saved.modeline || "") !== "") : false;
                        let savedModeline = (saved && saved.modeline) ? saved.modeline : "";

                        monitorsModel.append({
                            name: data[i].name,
                            resW: data[i].width,
                            resH: data[i].height,
                            sysScale: scl,
                            rate: Math.round(data[i].refreshRate).toString(),
                            uiX: normalizedX,
                            uiY: normalizedY,
                            transform: tf,
                            disabled: isDisabled,
                            mirrorOf: resolvedMirror,
                            fullRgb: savedFullRgb,
                            modeline: savedModeline,
                            isMain: saved ? (saved.isMain === true) : false
                        });

                        if (data[i].focused) focusedIdx = i;
                    }

                    // Ensure exactly one active extended monitor is designated as Main
                    let mainIdx = -1;
                    for (let i = 0; i < monitorsModel.count; i++) {
                        let m = monitorsModel.get(i);
                        if (m.isMain === true && !m.disabled && m.mirrorOf === "") {
                            mainIdx = i;
                            break;
                        }
                    }
                    if (mainIdx === -1) {
                        for (let i = 0; i < monitorsModel.count; i++) {
                            let m = monitorsModel.get(i);
                            if (!m.disabled && m.mirrorOf === "" && data[i].x === 0 && data[i].y === 0) {
                                mainIdx = i;
                                break;
                            }
                        }
                    }
                    if (mainIdx === -1) {
                        for (let i = 0; i < monitorsModel.count; i++) {
                            let m = monitorsModel.get(i);
                            if (!m.disabled && m.mirrorOf === "") {
                                mainIdx = i;
                                break;
                            }
                        }
                    }
                    for (let i = 0; i < monitorsModel.count; i++) {
                        monitorsModel.setProperty(i, "isMain", i === mainIdx);
                    }

                    window.activeEditIndex = focusedIdx;
                    window.modelRevision++;
                    window.forceLayoutUpdate();
                } catch (e) {}
            }
        }
    }

    // -------------------------------------------------------------------------
    // SYSTEM APPLY FUNCTION & DEBUG LOGGING
    // -------------------------------------------------------------------------
    function triggerApply(persist) {
        let shouldPersist = persist === true;
        if (shouldPersist) {
            saveFlashRect.opacity = 0.55;
            saveFlashAnim.restart();
        } else {
            applyFlashRect.opacity = 0.45;
            applyFlashAnim.restart();
        }

        if (monitorsModel.count === 0) return;

        window.debugLog("================= NEW APPLY RUN (persist=" + shouldPersist + ") =================");

        if (monitorsModel.count === 1) {
            let m = monitorsModel.get(0);
            let physX = Math.round(m.uiX / window.uiScale);
            let physY = Math.round(m.uiY / window.uiScale);
            let modeStr = (m.fullRgb && m.modeline && m.modeline !== "")
                ? m.modeline
                : ((m.resW === 0 || m.resH === 0 || !m.rate) ? "preferred" : (m.resW + "x" + m.resH + "@" + m.rate));
            let jsonArr = [{
                name: m.name,
                resW: m.resW,
                resH: m.resH,
                rate: parseFloat(m.rate) || 60,
                x: physX,
                y: physY,
                scale: m.sysScale,
                transform: m.transform,
                disabled: false,
                mirrorOf: "",
                fullRgb: m.fullRgb === true,
                modeline: m.fullRgb ? (m.modeline || "") : "",
                isMain: true
            }];

            if (shouldPersist) {
                Config.setSetting("monitors", jsonArr);
                Quickshell.execDetached(["sh", "-c", "sleep 0.8 ; nohup ~/.config/hypr/scripts/monitor_sync.sh >/dev/null 2>&1 &"]);
                Quickshell.execDetached(["notify-send", "Display Update", "Applied & Saved: " + m.resW + "x" + m.resH + " @ " + m.rate + "Hz"]);
                window.debugLog("Saved single monitor layout via settings_watcher.");
                return;
            }

            let luaObj = "output = '" + m.name + "', disabled = false, mode = '" + modeStr + "', position = '" + physX + "x" + physY + "', scale = " + m.sysScale + ", mirror = ''";
            if (m.transform !== 0) {
                luaObj += ", transform = " + m.transform;
            }
            let postReloadCmd = "nohup ~/.config/hypr/scripts/monitor_sync.sh >/dev/null 2>&1 &";

            Quickshell.execDetached(["notify-send", "Display Update", "Applied (temporary): " + m.resW + "x" + m.resH + " @ " + m.rate + "Hz"]);
            Quickshell.execDetached(["sh", "-c", "hyprctl eval \"hl.monitor({ " + luaObj + " })\" && sleep 0.6 && " + postReloadCmd]);

            window.debugLog("Executed single monitor apply.");
        } else {
            let rects = [];
            let activeIndices = [];
            let finalMinX = 999999;
            let finalMinY = 999999;

            for (let i = 0; i < monitorsModel.count; i++) {
                let m = monitorsModel.get(i);
                let isP = m.transform === 1 || m.transform === 3;
                let physW = Math.round((isP ? m.resH : m.resW) / m.sysScale);
                let physH = Math.round((isP ? m.resW : m.resH) / m.sysScale);

                let rawX = m.uiX / window.uiScale;
                let rawY = m.uiY / window.uiScale;

                rects.push({
                    x: rawX, y: rawY, w: physW, h: physH,
                    resW: m.resW, resH: m.resH, name: m.name,
                    rate: m.rate, sysScale: m.sysScale, transform: m.transform,
                    disabled: m.disabled === true, mirrorOf: m.mirrorOf || "",
                    fullRgb: m.fullRgb === true, modeline: m.modeline || "",
                    isMain: m.isMain === true
                });

                if (!m.disabled && (m.mirrorOf || "") === "") {
                    activeIndices.push(i);
                }
            }

            function getTightSnap(pX, pY, sX, sY, sW, sH, mW, mH, t) {
                let cx = pX;
                let cy = pY;
                if (Math.abs(cx - (sX - mW)) < t) cx = sX - mW;
                else if (Math.abs(cx - (sX + sW)) < t) cx = sX + sW;
                else if (Math.abs(cx - sX) < t) cx = sX;
                else if (Math.abs(cx - (sX + sW - mW)) < t) cx = sX + sW - mW;
                else if (Math.abs(cx - (sX + sW / 2 - mW / 2)) < t) cx = sX + sW / 2 - mW / 2;

                if (Math.abs(cy - (sY - mH)) < t) cy = sY - mH;
                else if (Math.abs(cy - (sY + sH)) < t) cy = sY + sH;
                else if (Math.abs(cy - sY) < t) cy = sY;
                else if (Math.abs(cy - (sY + sH - mH)) < t) cy = sY + sH - mH;
                else if (Math.abs(cy - (sY + sH / 2 - mH / 2)) < t) cy = sY + sH / 2 - mH / 2;

                return { x: cx, y: cy };
            }

            // Only snap and normalize coordinates among active extended monitors
            for (let ai = 1; ai < activeIndices.length; ai++) {
                let idx = activeIndices[ai];
                let bestX = rects[idx].x;
                let bestY = rects[idx].y;
                let bestDist = 999999;
                for (let aj = 0; aj < ai; aj++) {
                    let r0 = rects[activeIndices[aj]];
                    let snapped = getTightSnap(
                        rects[idx].x, rects[idx].y,
                        r0.x, r0.y,
                        r0.w, r0.h, rects[idx].w, rects[idx].h, 25
                    );
                    let dist = Math.hypot(rects[idx].x - snapped.x, rects[idx].y - snapped.y);
                    if (dist < bestDist) {
                        bestDist = dist;
                        bestX = Math.round(snapped.x);
                        bestY = Math.round(snapped.y);
                    }
                }
                rects[idx].x = bestX;
                rects[idx].y = bestY;
            }

            // Place Main monitor at origin 0x0 and shift all others relative to it
            let mainOriginFound = false;
            for (let ai = 0; ai < activeIndices.length; ai++) {
                let r = rects[activeIndices[ai]];
                if (r.isMain) {
                    finalMinX = r.x;
                    finalMinY = r.y;
                    mainOriginFound = true;
                    break;
                }
            }
            if (!mainOriginFound) {
                for (let ai = 0; ai < activeIndices.length; ai++) {
                    let r = rects[activeIndices[ai]];
                    if (r.x < finalMinX) finalMinX = r.x;
                    if (r.y < finalMinY) finalMinY = r.y;
                }
            }
            if (finalMinX === 999999) finalMinX = 0;
            if (finalMinY === 999999) finalMinY = 0;

            let enableCmds = [];
            let disableCmds = [];
            let jsonArr = [];
            let summaryString = "";

            for (let i = 0; i < rects.length; i++) {
                let r = rects[i];
                let isActiveExtended = !r.disabled && r.mirrorOf === "";

                r.x = isActiveExtended ? Math.round(r.x - finalMinX) : 0;
                r.y = isActiveExtended ? Math.round(r.y - finalMinY) : 0;

                jsonArr.push({
                    name: r.name,
                    resW: r.resW,
                    resH: r.resH,
                    rate: parseFloat(r.rate) || 60,
                    x: r.x,
                    y: r.y,
                    scale: r.sysScale,
                    transform: r.transform,
                    disabled: r.disabled === true,
                    mirrorOf: r.mirrorOf || "",
                    fullRgb: r.fullRgb === true,
                    modeline: r.fullRgb ? (r.modeline || "") : "",
                    isMain: r.isMain === true
                });

                let luaObj = "output = '" + r.name + "'";
                if (r.disabled) {
                    disableCmds.push("eval hl.monitor({ " + luaObj + ", disabled = true })");
                } else if (r.mirrorOf !== "") {
                    let mirrorModeStr = (r.fullRgb && r.modeline !== "") ? r.modeline : "preferred";
                    luaObj += ", disabled = false, mode = '" + mirrorModeStr + "', position = 'auto', scale = " + r.sysScale + ", mirror = '" + r.mirrorOf + "'";
                    if (!r.isMain) {
                        enableCmds.push("eval hl.monitor({ output = '" + r.name + "', disabled = true })");
                    }
                    enableCmds.push("eval hl.monitor({ " + luaObj + " })");
                } else {
                    let modeStr = (r.fullRgb && r.modeline !== "")
                        ? r.modeline
                        : ((r.resW === 0 || r.resH === 0 || !r.rate) ? "preferred" : (r.resW + "x" + r.resH + "@" + r.rate));
                    luaObj += ", disabled = false, mode = '" + modeStr + "', position = '" + r.x + "x" + r.y + "', scale = " + r.sysScale + ", mirror = ''";
                    if (r.transform !== 0) {
                        luaObj += ", transform = " + r.transform;
                    }
                    if (!r.isMain) {
                        enableCmds.push("eval hl.monitor({ output = '" + r.name + "', disabled = true })");
                    }
                    enableCmds.push("eval hl.monitor({ " + luaObj + " })");
                }
                summaryString += r.name + " ";
            }

            if (shouldPersist) {
                Config.setSetting("monitors", jsonArr);
                Quickshell.execDetached(["sh", "-c", "sleep 0.8 ; nohup ~/.config/hypr/scripts/monitor_sync.sh >/dev/null 2>&1 &"]);
                Quickshell.execDetached(["notify-send", "Display Update", "Applied & Saved layout for: " + summaryString.trim()]);
                window.debugLog("Saved multi monitor layout via settings_watcher.");
                return;
            }

            // Enable/configure active monitors first, then disable off monitors so a valid active output always exists
            let batchCmds = enableCmds.concat(disableCmds);
            let postReloadCmd = "nohup ~/.config/hypr/scripts/monitor_sync.sh >/dev/null 2>&1 &";

            if (batchCmds.length > 0) {
                let batchStr = batchCmds.join(" ; ").replace(/"/g, '\\"');
                Quickshell.execDetached(["sh", "-c", "hyprctl --batch \"" + batchStr + "\" && sleep 0.6 && " + postReloadCmd]);
            } else {
                Quickshell.execDetached(["sh", "-c", postReloadCmd]);
            }
            Quickshell.execDetached(["notify-send", "Display Update", "Applied (temporary) layout for: " + summaryString.trim()]);

            window.debugLog("Executed multi monitor apply.");
        }
    }

    // -------------------------------------------------------------------------
    // UI LAYOUT
    // -------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        opacity: window.standaloneWindow ? 1.0 : window.introProgress
        transform: Translate { y: window.standaloneWindow ? 0 : window.s(10) * (1.0 - window.introProgress) }

        Rectangle {
            anchors.fill: parent
            radius: window.s(14)
            color: Qt.alpha(window.base, 0.90)
            border.color: window.hairlineStrong
            border.width: 1
            clip: true

            // Inset Top Accent Hairline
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
                        color: window.activeAccent
                        Behavior on color { ColorAnimation { duration: 240 } }
                    }
                    GradientStop { position: 0.85; color: Qt.alpha(window.mauve, 0.50) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: window.s(14)
                anchors.rightMargin: window.s(14)
                anchors.bottomMargin: window.s(14)
                anchors.topMargin: window.s(10)
                spacing: window.s(10)

                // =============================================================
                // 0. DRAGGABLE HEADER BAR (Standalone PanelWindow)
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: window.s(32)
                    visible: window.standaloneWindow
                    radius: window.s(8)
                    color: monDragArea.pressed
                        ? Qt.alpha(window.activeAccent, 0.14)
                        : (monDragArea.containsMouse ? Qt.alpha(window.text, 0.05) : "transparent")
                    border.color: monDragArea.pressed
                        ? Qt.alpha(window.activeAccent, 0.30)
                        : (monDragArea.containsMouse ? Qt.alpha(window.text, 0.08) : "transparent")
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    MouseArea {
                        id: monDragArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real lastStageX: 0
                        property real lastStageY: 0

                        onPressed: function(mouse) {
                            if (window.dragContainer) {
                                var pt = monDragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
                                lastStageX = pt.x
                                lastStageY = pt.y
                            }
                            window.dragStarted()
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed || !window.dragContainer) return
                            var pt = monDragArea.mapToItem(window.dragContainer, mouse.x, mouse.y)
                            var dx = pt.x - lastStageX
                            var dy = pt.y - lastStageY
                            lastStageX = pt.x
                            lastStageY = pt.y
                            if (dx !== 0 || dy !== 0) {
                                window.dragMoved(dx, dy)
                            }
                        }

                        onReleased: window.dragEnded()
                        onCanceled: window.dragEnded()
                    }

                    // Left title badge
                    RowLayout {
                        anchors.left: parent.left
                        anchors.leftMargin: window.s(6)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: window.s(7)

                        Rectangle {
                            Layout.preferredWidth: window.s(22)
                            Layout.preferredHeight: window.s(22)
                            radius: window.s(6)
                            color: Qt.alpha(window.activeAccent, 0.16)
                            border.color: Qt.alpha(window.activeAccent, 0.28)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰍹"
                                color: window.activeAccent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(13)
                            }
                        }

                        Text {
                            text: "Display Settings"
                            color: window.text
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(12)
                            font.weight: Font.DemiBold
                        }
                    }

                    // Center tactile 6-dot drag grip
                    Grid {
                        anchors.centerIn: parent
                        columns: 3
                        rowSpacing: window.s(3)
                        columnSpacing: window.s(4)

                        Repeater {
                            model: 6
                            delegate: Rectangle {
                                width: window.s(3)
                                height: window.s(3)
                                radius: width / 2
                                color: monDragArea.pressed
                                    ? window.activeAccent
                                    : (monDragArea.containsMouse ? Qt.alpha(window.text, 0.65) : Qt.alpha(window.text, 0.25))

                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    // Right close button
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: window.s(4)
                        anchors.verticalCenter: parent.verticalCenter
                        width: window.s(24)
                        height: window.s(24)
                        radius: window.s(6)
                        color: monCloseMouse.containsMouse ? Qt.alpha(window.text, 0.12) : Qt.alpha(window.surface0, 0.45)
                        border.color: monCloseMouse.containsMouse ? Qt.alpha(window.text, 0.16) : Qt.alpha(window.text, 0.08)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: monCloseMouse.containsMouse ? window.text : window.subtext0
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(12)
                        }

                        MouseArea {
                            id: monCloseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.requestClose()
                        }
                    }
                }

                // =============================================================
                // 1. COMPACT HEADER BAR
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: window.s(28)
                    Layout.maximumHeight: window.s(28)
                    spacing: window.s(8)

                    Text {
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(14)
                        color: window.activeAccent
                        text: "󰍹"
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Text {
                        text: "DISPLAYS"
                        font.family: "SF Pro Text"
                        font.weight: Font.DemiBold
                        font.pixelSize: window.s(10)
                        font.letterSpacing: window.s(1.0)
                        color: window.subtext0
                    }

                    Rectangle {
                        Layout.preferredHeight: window.s(18)
                        Layout.preferredWidth: countBadgeTxt.implicitWidth + window.s(12)
                        radius: window.s(5)
                        color: Qt.alpha(window.activeAccent, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(window.activeAccent, 0.42)
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Behavior on border.color { ColorAnimation { duration: 200 } }

                        Text {
                            id: countBadgeTxt
                            anchors.centerIn: parent
                            text: monitorsModel.count === 1 ? "1 MONITOR" : (monitorsModel.count + " MONITORS")
                            font.family: "SF Mono"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(9)
                            color: window.activeAccent
                            Behavior on color { ColorAnimation { duration: 200 } }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: monitorsModel.count > 1
                            ? "Drag to snap  ·  Ctrl+Tab Switch  ·  ↵ Apply"
                            : "Ctrl+R Rescan  ·  ↵ Apply"
                        font.family: "SF Mono"
                        font.pixelSize: window.s(9)
                        color: window.overlay1
                    }

                    // Rescan Button
                    Rectangle {
                        Layout.preferredWidth: window.s(26)
                        Layout.preferredHeight: window.s(26)
                        radius: window.s(7)
                        color: rescanMa.containsMouse ? window.cardBgHover : window.cardBg
                        border.width: 1
                        border.color: rescanMa.containsMouse ? window.hairlineStrong : window.hairline
                        scale: rescanMa.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 130 } }
                        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(12)
                            color: rescanMa.containsMouse ? window.text : window.subtext0
                            text: "󰑐"
                        }

                        MouseArea {
                            id: rescanMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!displayPoller.running) displayPoller.running = true;
                            }
                        }
                    }
                }

                // =============================================================
                // 2. MAIN SPLIT BODY (STAGE + INSPECTOR)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: window.s(12)

                    // ---------------------------------------------------------
                    // LEFT PANE: VISUAL DISPLAY STAGE
                    // ---------------------------------------------------------
                    Rectangle {
                        id: stageCard
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: window.s(11)
                        color: Qt.alpha(window.crust, 0.48)
                        border.width: 1
                        border.color: window.hairline
                        clip: true

                        // Precision Engineering Dot Grid
                        Canvas {
                            id: dotGridCanvas
                            anchors.fill: parent
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                let step = Math.max(12, window.s(18));
                                ctx.fillStyle = Qt.alpha(window.text, 0.08).toString();
                                let ox = (width % step) / 2;
                                let oy = (height % step) / 2;
                                for (let y = oy; y < height; y += step) {
                                    for (let x = ox; x < width; x += step) {
                                        ctx.fillRect(x, y, 1.5, 1.5);
                                    }
                                }
                            }
                        }

                        // Stage Corner Micro-Label
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: window.s(10)
                            height: window.s(20)
                            width: stageLabelTxt.implicitWidth + window.s(12)
                            radius: window.s(5)
                            color: Qt.alpha(window.base, 0.72)
                            border.width: 1
                            border.color: window.hairline
                            z: 20

                            Text {
                                id: stageLabelTxt
                                anchors.centerIn: parent
                                text: monitorsModel.count > 1 ? "ARRANGEMENT" : "DISPLAY PREVIEW"
                                font.family: "SF Mono"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(9)
                                font.letterSpacing: window.s(0.6)
                                color: window.overlay1
                            }
                        }

                        // -----------------------------------------------------
                        // MODE 1: SINGLE MONITOR PREVIEW
                        // -----------------------------------------------------
                        Item {
                            anchors.fill: parent
                            visible: monitorsModel.count === 1

                            Item {
                                id: singleMonitorStage
                                anchors.centerIn: parent
                                width: parent.width - window.s(40)
                                height: parent.height - window.s(60)

                                readonly property real aspect: window.currentSimW / Math.max(1, window.currentSimH)
                                readonly property real maxW: width * 0.84
                                readonly property real maxH: height * 0.68
                                readonly property real bezelW: (maxW / aspect <= maxH) ? maxW : (maxH * aspect)
                                readonly property real bezelH: bezelW / aspect

                                // Desk Hairline
                                Rectangle {
                                    id: deskLine
                                    width: Math.min(parent.width * 0.86, singleBezel.width + window.s(80))
                                    height: window.s(3)
                                    radius: height / 2
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: window.s(12)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: window.hairlineStrong
                                }

                                // Stand Base
                                Rectangle {
                                    id: standBase
                                    width: Math.min(window.s(104), singleBezel.width * 0.42)
                                    height: window.s(5)
                                    radius: window.s(2.5)
                                    anchors.bottom: deskLine.top
                                    anchors.bottomMargin: window.s(2)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: window.surface2
                                }

                                // Stand Neck
                                Rectangle {
                                    id: standNeck
                                    width: window.s(22)
                                    height: window.s(34)
                                    anchors.bottom: standBase.top
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: window.surface1
                                    border.width: 1
                                    border.color: window.hairline
                                }

                                // Precision Monitor Bezel
                                Rectangle {
                                    id: singleBezel
                                    width: singleMonitorStage.bezelW
                                    height: singleMonitorStage.bezelH
                                    anchors.bottom: standNeck.top
                                    anchors.bottomMargin: window.s(-4)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    radius: window.s(10)
                                    color: window.mantle
                                    border.width: window.s(2)
                                    border.color: window.activeIsOff ? Qt.alpha(window.red, 0.65) : Qt.alpha(window.activeAccent, 0.72)

                                    Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                    Behavior on border.color { ColorAnimation { duration: 200 } }

                                    // Inner Screen Panel
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: window.s(7)
                                        radius: window.s(5)
                                        color: window.activeIsOff ? window.crust : window.surface0
                                        border.width: 1
                                        border.color: window.hairline
                                        clip: true

                                        // Subtle Accent Wash
                                        Rectangle {
                                            anchors.fill: parent
                                            opacity: window.activeIsOff ? 0.0 : 1.0
                                            Behavior on opacity { NumberAnimation { duration: 200 } }
                                            gradient: Gradient {
                                                orientation: Gradient.Vertical
                                                GradientStop {
                                                    position: 0.0
                                                    color: Qt.alpha(window.activeAccent, 0.14)
                                                }
                                                GradientStop {
                                                    position: 1.0
                                                    color: Qt.alpha(window.mauve, 0.05)
                                                }
                                            }
                                        }

                                        // Screen Readout (Rotates with transform)
                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: window.s(3)
                                            rotation: window.currentTransform * 90
                                            Behavior on rotation { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: window.s(26)
                                                color: window.activeIsOff ? window.red : window.activeAccent
                                                text: window.activeIsOff ? "󰶐" : "󰍹"
                                                Behavior on color { ColorAnimation { duration: 200 } }
                                            }

                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                font.family: "SF Mono"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(14)
                                                color: window.activeIsOff ? window.overlay1 : window.text
                                                text: window.activeMonitor ? window.activeMonitor.name : "Display"
                                            }

                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                font.family: "SF Mono"
                                                font.pixelSize: window.s(11)
                                                color: window.subtext0
                                                text: window.activeIsOff
                                                    ? "DISABLED"
                                                    : (window.currentSimW + "×" + window.currentSimH + "  ·  " + (window.activeMonitor ? window.activeMonitor.rate : "60") + "Hz")
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // MODE 2: MULTI-MONITOR DRAGGABLE ARRANGEMENT
                        // -----------------------------------------------------
                        Item {
                            id: multiMonitorView
                            anchors.fill: parent
                            anchors.topMargin: window.s(36)
                            anchors.bottomMargin: window.s(28)
                            anchors.leftMargin: window.s(14)
                            anchors.rightMargin: window.s(14)
                            visible: monitorsModel.count > 1

                            readonly property real targetScale: {
                                let _rev = window.modelRevision;
                                if (monitorsModel.count < 2) return 1.0;
                                let minX = 999999, minY = 999999, maxX = -999999, maxY = -999999;

                                for (let i = 0; i < monitorsModel.count; i++) {
                                    let m = monitorsModel.get(i);
                                    let isP = m.transform === 1 || m.transform === 3;
                                    let w = ((isP ? m.resH : m.resW) / m.sysScale) * window.uiScale;
                                    let h = ((isP ? m.resW : m.resH) / m.sysScale) * window.uiScale;

                                    minX = Math.min(minX, m.uiX);
                                    minY = Math.min(minY, m.uiY);
                                    maxX = Math.max(maxX, m.uiX + w);
                                    maxY = Math.max(maxY, m.uiY + h);
                                }

                                let requiredW = Math.max(1, (maxX - minX) + window.s(36));
                                let requiredH = Math.max(1, (maxY - minY) + window.s(36));

                                return Math.min(1.65 * scaler.baseScale, Math.min(width / requiredW, height / requiredH));
                            }

                            readonly property real offsetX: {
                                let _rev = window.modelRevision;
                                if (monitorsModel.count < 2) return 0;
                                let minX = 999999, maxX = -999999;

                                for (let i = 0; i < monitorsModel.count; i++) {
                                    let m = monitorsModel.get(i);
                                    let isP = m.transform === 1 || m.transform === 3;
                                    let w = ((isP ? m.resH : m.resW) / m.sysScale) * window.uiScale;

                                    minX = Math.min(minX, m.uiX);
                                    maxX = Math.max(maxX, m.uiX + w);
                                }

                                let centerX = minX + (maxX - minX) / 2;
                                return (width / 2) - (centerX * targetScale);
                            }

                            readonly property real offsetY: {
                                let _rev = window.modelRevision;
                                if (monitorsModel.count < 2) return 0;
                                let minY = 999999, maxY = -999999;

                                for (let i = 0; i < monitorsModel.count; i++) {
                                    let m = monitorsModel.get(i);
                                    let isP = m.transform === 1 || m.transform === 3;
                                    let h = ((isP ? m.resW : m.resH) / m.sysScale) * window.uiScale;

                                    minY = Math.min(minY, m.uiY);
                                    maxY = Math.max(maxY, m.uiY + h);
                                }

                                let centerY = minY + (maxY - minY) / 2;
                                return (height / 2) - (centerY * targetScale);
                            }

                            Item {
                                id: transformNode
                                x: multiMonitorView.offsetX
                                y: multiMonitorView.offsetY
                                scale: multiMonitorView.targetScale
                                transformOrigin: Item.TopLeft

                                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                Repeater {
                                    id: monitorRepeater
                                    model: monitorsModel

                                    Item {
                                        readonly property bool isActive: window.activeEditIndex === index
                                        readonly property bool isPortrait: model.transform === 1 || model.transform === 3
                                        readonly property bool isOff: model.disabled === true
                                        readonly property bool isMirror: !model.disabled && model.mirrorOf !== ""
                                        readonly property color cardAccent: isOff ? window.red : (isMirror ? window.mauve : window.blue)

                                        // Visible Snapped Monitor Card
                                        Rectangle {
                                            id: monitorCard
                                            x: model.uiX
                                            y: model.uiY

                                            width: (isPortrait ? model.resH : model.resW) / model.sysScale * window.uiScale
                                            height: (isPortrait ? model.resW : model.resH) / model.sysScale * window.uiScale

                                            radius: window.s(7)
                                            opacity: isOff ? 0.55 : 1.0
                                            color: isActive
                                                ? Qt.alpha(window.surface1, 0.92)
                                                : (ghostMa.containsMouse ? window.cardBgHover : Qt.alpha(window.mantle, 0.92))
                                            border.color: isActive
                                                ? cardAccent
                                                : (ghostMa.containsMouse ? window.hairlineStrong : window.surface2)
                                            border.width: isActive ? window.s(2) : 1
                                            z: isActive ? 5 : 0
                                            clip: true

                                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on border.color { ColorAnimation { duration: 160 } }
                                            Behavior on color { ColorAnimation { duration: 160 } }
                                            Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                            Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                            Item {
                                                anchors.centerIn: parent
                                                width: window.s(110)
                                                height: window.s(74)

                                                readonly property real idealScale: 1.05 / Math.max(0.2, transformNode.scale)
                                                readonly property real maxPhysicalScale: isPortrait
                                                    ? Math.min((parent.width * 0.88) / height, (parent.height * 0.88) / width)
                                                    : Math.min((parent.width * 0.88) / width, (parent.height * 0.88) / height)

                                                scale: Math.min(idealScale, maxPhysicalScale)

                                                ColumnLayout {
                                                    anchors.centerIn: parent
                                                    spacing: window.s(2)
                                                    rotation: model.transform * 90
                                                    Behavior on rotation { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                                    Text {
                                                        Layout.alignment: Qt.AlignHCenter
                                                        font.family: "Iosevka Nerd Font"
                                                        font.pixelSize: window.s(22)
                                                        color: isActive ? cardAccent : window.subtext0
                                                        text: isOff ? "󰶐" : (isMirror ? "󰌧" : "󰍹")
                                                        Behavior on color { ColorAnimation { duration: 180 } }
                                                    }

                                                    RowLayout {
                                                        Layout.alignment: Qt.AlignHCenter
                                                        spacing: window.s(5)

                                                        Text {
                                                            font.family: "SF Mono"
                                                            font.weight: Font.Bold
                                                            font.pixelSize: window.s(12)
                                                            color: window.text
                                                            text: model.name
                                                        }

                                                        Rectangle {
                                                            visible: model.isMain === true && !isOff && !isMirror
                                                            Layout.preferredHeight: window.s(14)
                                                            Layout.preferredWidth: canvasMainTxt.implicitWidth + window.s(8)
                                                            radius: window.s(4)
                                                            color: Qt.alpha(window.yellow, 0.22)
                                                            border.width: 1
                                                            border.color: Qt.alpha(window.yellow, 0.55)

                                                            Text {
                                                                id: canvasMainTxt
                                                                anchors.centerIn: parent
                                                                font.family: "SF Mono"
                                                                font.weight: Font.Bold
                                                                font.pixelSize: window.s(8)
                                                                color: window.yellow
                                                                text: "MAIN"
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        Layout.alignment: Qt.AlignHCenter
                                                        font.family: "SF Mono"
                                                        font.pixelSize: window.s(9)
                                                        color: isOff ? window.red : (isMirror ? window.mauve : window.subtext0)
                                                        text: isOff
                                                            ? "OFF"
                                                            : (isMirror ? ("MIRROR " + model.mirrorOf) : (model.resW + "×" + model.resH + " · " + model.rate + "Hz"))
                                                    }
                                                }
                                            }
                                        }

                                        // Invisible Ghost Dragger
                                        Item {
                                            id: ghostDrag
                                            x: model.uiX
                                            y: model.uiY
                                            width: monitorCard.width
                                            height: monitorCard.height
                                            z: isActive ? 10 : 1

                                            MouseArea {
                                                id: ghostMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                drag.target: ghostDrag
                                                drag.axis: Drag.XAndYAxis

                                                onPressed: {
                                                    window.activeEditIndex = index;
                                                    ghostDrag.x = model.uiX;
                                                    ghostDrag.y = model.uiY;
                                                }

                                                onPositionChanged: {
                                                    if (drag.active && monitorsModel.count >= 2) {
                                                        let mW = monitorCard.width;
                                                        let mH = monitorCard.height;

                                                        let padding = window.s(40);
                                                        let boundMinX = 999999, boundMinY = 999999;
                                                        let boundMaxX = -999999, boundMaxY = -999999;

                                                        for (let j = 0; j < monitorsModel.count; j++) {
                                                            if (j === index) continue;
                                                            let sModel = monitorsModel.get(j);
                                                            let sIsP = sModel.transform === 1 || sModel.transform === 3;
                                                            let sW = ((sIsP ? sModel.resH : sModel.resW) / sModel.sysScale) * window.uiScale;
                                                            let sH = ((sIsP ? sModel.resW : sModel.resH) / sModel.sysScale) * window.uiScale;

                                                            boundMinX = Math.min(boundMinX, sModel.uiX - mW - padding);
                                                            boundMinY = Math.min(boundMinY, sModel.uiY - mH - padding);
                                                            boundMaxX = Math.max(boundMaxX, sModel.uiX + sW + padding);
                                                            boundMaxY = Math.max(boundMaxY, sModel.uiY + sH + padding);
                                                        }

                                                        ghostDrag.x = Math.max(boundMinX, Math.min(ghostDrag.x, boundMaxX));
                                                        ghostDrag.y = Math.max(boundMinY, Math.min(ghostDrag.y, boundMaxY));

                                                        let bestX = ghostDrag.x;
                                                        let bestY = ghostDrag.y;
                                                        let bestDist = 999999;

                                                        for (let j = 0; j < monitorsModel.count; j++) {
                                                            if (j === index) continue;
                                                            let sModel = monitorsModel.get(j);
                                                            let sIsP = sModel.transform === 1 || sModel.transform === 3;
                                                            let sW = ((sIsP ? sModel.resH : sModel.resW) / sModel.sysScale) * window.uiScale;
                                                            let sH = ((sIsP ? sModel.resW : sModel.resH) / sModel.sysScale) * window.uiScale;

                                                            let snapped = window.getPerimeterSnap(
                                                                ghostDrag.x, ghostDrag.y,
                                                                sModel.uiX, sModel.uiY,
                                                                sW, sH, mW, mH, window.s(20)
                                                            );

                                                            let dist = Math.hypot(ghostDrag.x - snapped.x, ghostDrag.y - snapped.y);
                                                            if (dist < bestDist) {
                                                                bestDist = dist;
                                                                bestX = snapped.x;
                                                                bestY = snapped.y;
                                                            }
                                                        }

                                                        if (!window.isOverlappingAny(bestX, bestY, mW, mH, index)) {
                                                            monitorsModel.setProperty(index, "uiX", bestX);
                                                            monitorsModel.setProperty(index, "uiY", bestY);
                                                            window.modelRevision++;
                                                        }
                                                    }
                                                }

                                                onReleased: {
                                                    ghostDrag.x = model.uiX;
                                                    ghostDrag.y = model.uiY;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Stage Bottom-Left Hint
                        Text {
                            visible: monitorsModel.count > 1
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.margins: window.s(10)
                            text: "Drag display cards to align & snap edges"
                            font.family: "SF Mono"
                            font.pixelSize: window.s(9)
                            color: window.overlay0
                        }
                    }

                    // ---------------------------------------------------------
                    // RIGHT PANE: INSPECTOR & CONTROLS
                    // ---------------------------------------------------------
                    ColumnLayout {
                        id: inspectorColumn
                        Layout.preferredWidth: window.s(374)
                        Layout.minimumWidth: window.s(374)
                        Layout.maximumWidth: window.s(374)
                        Layout.fillHeight: true
                        spacing: window.s(9)

                        // A. MONITOR SELECTOR STRIP (Multi-Monitor)
                        Rectangle {
                            visible: monitorsModel.count > 1
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(36)
                            radius: window.s(10)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(3)
                                spacing: window.s(4)

                                Repeater {
                                    model: monitorsModel
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: window.s(7)

                                        readonly property bool isSel: window.activeEditIndex === index
                                        readonly property color dotColor: model.disabled
                                            ? window.red
                                            : (model.mirrorOf !== "" ? window.mauve : window.green)

                                        color: isSel
                                            ? Qt.alpha(window.activeAccent, 0.20)
                                            : (monTabMa.containsMouse ? window.cardBgHover : "transparent")
                                        border.width: 1
                                        border.color: isSel ? Qt.alpha(window.activeAccent, 0.55) : "transparent"
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Behavior on border.color { ColorAnimation { duration: 140 } }

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: window.s(6)

                                            Rectangle {
                                                Layout.preferredWidth: window.s(6)
                                                Layout.preferredHeight: window.s(6)
                                                radius: window.s(3)
                                                color: dotColor
                                            }

                                            Text {
                                                font.family: "SF Mono"
                                                font.weight: isSel ? Font.Bold : Font.DemiBold
                                                font.pixelSize: window.s(11)
                                                color: isSel ? window.text : (monTabMa.containsMouse ? window.text : window.subtext0)
                                                text: model.name
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: monTabMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: window.activeEditIndex = index
                                        }
                                    }
                                }
                            }
                        }

                        // B. ACTIVE MONITOR HERO CARD
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(64)
                            radius: window.s(11)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairlineStrong
                            clip: true

                            // Hero Card Top Accent Hairline
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: parent.radius
                                anchors.rightMargin: parent.radius
                                height: window.s(2)
                                radius: height / 2
                                opacity: 0.75
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop {
                                        position: 0.25
                                        color: window.activeAccent
                                        Behavior on color { ColorAnimation { duration: 200 } }
                                    }
                                    GradientStop { position: 0.75; color: Qt.alpha(window.activeAccent, 0.35) }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: window.s(12)
                                anchors.rightMargin: window.s(12)
                                spacing: window.s(10)

                                Rectangle {
                                    Layout.preferredWidth: window.s(38)
                                    Layout.preferredHeight: window.s(38)
                                    radius: window.s(9)
                                    color: Qt.alpha(window.activeAccent, 0.16)
                                    border.width: 1
                                    border.color: Qt.alpha(window.activeAccent, 0.38)
                                    Behavior on color { ColorAnimation { duration: 180 } }
                                    Behavior on border.color { ColorAnimation { duration: 180 } }

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(18)
                                        color: window.activeAccent
                                        text: window.activeIsOff ? "󰶐" : (window.activeIsMirror ? "󰌧" : "󰍹")
                                        Behavior on color { ColorAnimation { duration: 180 } }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: window.s(2)

                                    Text {
                                        Layout.fillWidth: true
                                        font.family: "SF Pro Display"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(15)
                                        color: window.text
                                        text: window.activeMonitor ? window.activeMonitor.name : "No Monitor"
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        font.family: "SF Mono"
                                        font.pixelSize: window.s(10)
                                        color: window.subtext0
                                        elide: Text.ElideRight
                                        text: {
                                            if (!window.activeMonitor) return "Scanning displays...";
                                            if (window.activeIsOff) return "Output disabled";
                                            if (window.activeIsMirror) return "Mirroring " + window.activeMonitor.mirrorOf;
                                            return window.activeMonitor.resW + "×" + window.activeMonitor.resH
                                                + " · " + window.activeMonitor.rate + "Hz · "
                                                + window.formatScaleLabel(window.activeMonitor.sysScale) + "×";
                                        }
                                    }
                                }

                                // Main Monitor badge or "Set as Main" action
                                Rectangle {
                                    visible: window.activeIsMain && window.activeIsExtend
                                    Layout.preferredHeight: window.s(20)
                                    Layout.preferredWidth: mainBadgeTxt.implicitWidth + window.s(12)
                                    radius: window.s(5)
                                    color: Qt.alpha(window.yellow, 0.18)
                                    border.width: 1
                                    border.color: Qt.alpha(window.yellow, 0.55)

                                    Text {
                                        id: mainBadgeTxt
                                        anchors.centerIn: parent
                                        font.family: "SF Mono"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(9)
                                        color: window.yellow
                                        text: "MAIN"
                                    }
                                }

                                Rectangle {
                                    visible: !window.activeIsMain && !window.activeIsOff && monitorsModel.count > 1
                                    Layout.preferredHeight: window.s(20)
                                    Layout.preferredWidth: setMainTxt.implicitWidth + window.s(12)
                                    radius: window.s(5)
                                    color: setMainMa.containsMouse ? Qt.alpha(window.yellow, 0.20) : Qt.alpha(window.surface2, 0.35)
                                    border.width: 1
                                    border.color: setMainMa.containsMouse ? Qt.alpha(window.yellow, 0.55) : window.hairlineStrong
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        id: setMainTxt
                                        anchors.centerIn: parent
                                        font.family: "SF Mono"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(9)
                                        color: setMainMa.containsMouse ? window.yellow : window.subtext0
                                        text: "Set as Main"
                                    }

                                    MouseArea {
                                        id: setMainMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.setAsMain(window.activeEditIndex)
                                    }
                                }

                                // Full RGB toggle pill (HDMI outputs only)
                                Rectangle {
                                    visible: window.activeIsHdmi && !window.activeIsOff
                                    Layout.preferredHeight: window.s(20)
                                    Layout.preferredWidth: rgbPillTxt.implicitWidth + window.s(12)
                                    radius: window.s(5)
                                    color: window.activeFullRgb ? Qt.alpha(window.green, 0.20) : Qt.alpha(window.surface2, 0.35)
                                    border.width: 1
                                    border.color: window.activeFullRgb ? Qt.alpha(window.green, 0.55) : window.hairlineStrong
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    Text {
                                        id: rgbPillTxt
                                        anchors.centerIn: parent
                                        font.family: "SF Mono"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(9)
                                        color: window.activeFullRgb ? window.green : window.subtext0
                                        text: window.activeFullRgb ? "FULL RGB" : "AUTO RGB"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.toggleFullRgb()
                                    }
                                }

                                Rectangle {
                                    Layout.preferredHeight: window.s(20)
                                    Layout.preferredWidth: statusPillTxt.implicitWidth + window.s(12)
                                    radius: window.s(5)
                                    color: Qt.alpha(window.activeAccent, 0.16)
                                    border.width: 1
                                    border.color: Qt.alpha(window.activeAccent, 0.42)

                                    Text {
                                        id: statusPillTxt
                                        anchors.centerIn: parent
                                        font.family: "SF Mono"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(9)
                                        color: window.activeAccent
                                        text: {
                                            if (window.activeIsOff) return "OFF";
                                            if (window.activeIsMirror) return "MIRROR";
                                            return monitorsModel.count > 1 ? "EXTEND" : "ACTIVE";
                                        }
                                    }
                                }
                            }
                        }

                        // C. DISPLAY MODE SEGMENTED SWITCHER (Multi-Monitor)
                        Rectangle {
                            visible: monitorsModel.count > 1
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(36)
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
                                    if (window.activeIsExtend) return inset;
                                    if (window.activeIsMirror) return inset + width;
                                    return inset + (width * 2);
                                }
                                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0.0
                                        color: window.activeAccent
                                        Behavior on color { ColorAnimation { duration: 200 } }
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: Qt.lighter(window.activeAccent, 1.16)
                                        Behavior on color { ColorAnimation { duration: 200 } }
                                    }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(3)
                                spacing: 0

                                Repeater {
                                    model: [
                                        { label: "Extend", mode: "extend", icon: "󰍺" },
                                        { label: "Mirror", mode: "mirror", icon: "󰌧" },
                                        { label: "Off", mode: "off", icon: "󰶐" }
                                    ]
                                    delegate: Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        readonly property bool isModeDisabled: modelData.mode === "mirror" && window.activeIsMain
                                        readonly property bool isModeActive: {
                                            if (modelData.mode === "extend") return window.activeIsExtend;
                                            if (modelData.mode === "mirror") return window.activeIsMirror;
                                            return window.activeIsOff;
                                        }
                                        opacity: isModeDisabled ? 0.35 : 1.0

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: window.s(5)

                                            Text {
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: window.s(13)
                                                color: isModeActive ? window.crust : (modeMa.containsMouse && !isModeDisabled ? window.text : window.subtext0)
                                                text: modelData.icon
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                            }

                                            Text {
                                                font.family: "SF Pro Text"
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(11)
                                                color: isModeActive ? window.crust : (modeMa.containsMouse && !isModeDisabled ? window.text : window.subtext0)
                                                text: modelData.label
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                            }
                                        }

                                        MouseArea {
                                            id: modeMa
                                            anchors.fill: parent
                                            enabled: !isModeDisabled
                                            hoverEnabled: true
                                            cursorShape: isModeDisabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                            onClicked: window.setMonitorMode(modelData.mode)
                                        }
                                    }
                                }
                            }
                        }

                        // D. PARAMETERS CARD (Resolution, Rate, Scale, Position, Orientation)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: window.s(11)
                            color: window.cardBg
                            border.width: 1
                            border.color: window.hairline

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: window.s(12)
                                spacing: window.s(10)
                                opacity: window.activeIsOff ? 0.45 : 1.0
                                enabled: !window.activeIsOff
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                // 2x2 Grid for Resolution, Refresh Rate, Scale, Position
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: window.s(10)
                                    rowSpacing: window.s(10)

                                    // 1. Resolution
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: window.s(4)

                                        Text {
                                            text: "RESOLUTION"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }

                                        ComboBox {
                                            id: resCombo
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: window.s(34)
                                            model: window.availableResolutions
                                            editable: false
                                            enabled: !window.activeIsMirror

                                            background: Rectangle {
                                                color: Qt.alpha(window.crust, 0.60)
                                                radius: window.s(7)
                                                border.color: resCombo.activeFocus || resCombo.hovered ? window.activeAccent : window.hairline
                                                border.width: 1
                                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                            }

                                            indicator: Text {
                                                anchors.right: parent.right
                                                anchors.rightMargin: window.s(10)
                                                anchors.verticalCenter: parent.verticalCenter
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: window.s(10)
                                                color: window.overlay1
                                                text: "󰅀"
                                            }

                                            contentItem: Text {
                                                leftPadding: window.s(10)
                                                rightPadding: window.s(24)
                                                text: resCombo.currentText
                                                color: window.text
                                                font.family: "SF Mono"
                                                font.weight: Font.DemiBold
                                                font.pixelSize: window.s(12)
                                                verticalAlignment: Text.AlignVCenter
                                                elide: Text.ElideRight
                                            }

                                            popup: Popup {
                                                y: resCombo.height + window.s(4)
                                                width: resCombo.width
                                                implicitHeight: Math.min(window.s(180), contentItem.implicitHeight + window.s(6))
                                                padding: window.s(3)

                                                background: Rectangle {
                                                    color: window.mantle
                                                    border.color: window.hairlineStrong
                                                    border.width: 1
                                                    radius: window.s(8)
                                                }

                                                contentItem: ListView {
                                                    clip: true
                                                    implicitHeight: contentHeight
                                                    model: resCombo.popup.visible ? resCombo.delegateModel : null
                                                    currentIndex: resCombo.highlightedIndex
                                                    ScrollIndicator.vertical: ScrollIndicator { }
                                                }
                                            }

                                            delegate: ItemDelegate {
                                                width: resCombo.width - window.s(6)
                                                height: window.s(30)
                                                contentItem: Text {
                                                    text: modelData
                                                    color: highlighted ? window.activeAccent : window.text
                                                    font.family: "SF Mono"
                                                    font.weight: highlighted ? Font.Bold : Font.Normal
                                                    font.pixelSize: window.s(12)
                                                    verticalAlignment: Text.AlignVCenter
                                                    leftPadding: window.s(8)
                                                }
                                                background: Rectangle {
                                                    radius: window.s(5)
                                                    color: highlighted ? Qt.alpha(window.activeAccent, 0.14) : "transparent"
                                                }
                                            }

                                            currentIndex: {
                                                if (!window.activeMonitor) return 0;
                                                let currentRes = window.activeMonitor.resW + "x" + window.activeMonitor.resH;
                                                let idx = window.availableResolutions.indexOf(currentRes);
                                                return idx >= 0 ? idx : 0;
                                            }

                                            onActivated: (index) => {
                                                let resText = model[index];
                                                let parts = resText.split("x");
                                                if (parts.length === 2 && monitorsModel.count > 0) {
                                                    monitorsModel.setProperty(window.activeEditIndex, "resW", parseInt(parts[0]));
                                                    monitorsModel.setProperty(window.activeEditIndex, "resH", parseInt(parts[1]));
                                                    if (monitorsModel.get(window.activeEditIndex).fullRgb) {
                                                        window.requestModeline(window.activeEditIndex);
                                                    }
                                                    window.modelRevision++;
                                                    delayedLayoutUpdate.restart();
                                                }
                                            }
                                        }
                                    }

                                    // 2. Refresh Rate
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: window.s(4)

                                        Text {
                                            text: "REFRESH RATE"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }

                                        ComboBox {
                                            id: rateCombo
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: window.s(34)
                                            model: window.availableRates
                                            editable: false
                                            enabled: !window.activeIsMirror

                                            background: Rectangle {
                                                color: Qt.alpha(window.crust, 0.60)
                                                radius: window.s(7)
                                                border.color: rateCombo.activeFocus || rateCombo.hovered ? window.activeAccent : window.hairline
                                                border.width: 1
                                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                            }

                                            indicator: Text {
                                                anchors.right: parent.right
                                                anchors.rightMargin: window.s(10)
                                                anchors.verticalCenter: parent.verticalCenter
                                                font.family: "Iosevka Nerd Font"
                                                font.pixelSize: window.s(10)
                                                color: window.overlay1
                                                text: "󰅀"
                                            }

                                            contentItem: Text {
                                                leftPadding: window.s(10)
                                                rightPadding: window.s(24)
                                                text: rateCombo.currentText !== "" ? (rateCombo.currentText + " Hz") : ""
                                                color: window.text
                                                font.family: "SF Mono"
                                                font.weight: Font.DemiBold
                                                font.pixelSize: window.s(12)
                                                verticalAlignment: Text.AlignVCenter
                                            }

                                            popup: Popup {
                                                y: rateCombo.height + window.s(4)
                                                width: rateCombo.width
                                                implicitHeight: Math.min(window.s(180), contentItem.implicitHeight + window.s(6))
                                                padding: window.s(3)

                                                background: Rectangle {
                                                    color: window.mantle
                                                    border.color: window.hairlineStrong
                                                    border.width: 1
                                                    radius: window.s(8)
                                                }

                                                contentItem: ListView {
                                                    clip: true
                                                    implicitHeight: contentHeight
                                                    model: rateCombo.popup.visible ? rateCombo.delegateModel : null
                                                    currentIndex: rateCombo.highlightedIndex
                                                    ScrollIndicator.vertical: ScrollIndicator { }
                                                }
                                            }

                                            delegate: ItemDelegate {
                                                width: rateCombo.width - window.s(6)
                                                height: window.s(30)
                                                contentItem: Text {
                                                    text: modelData + " Hz"
                                                    color: highlighted ? window.activeAccent : window.text
                                                    font.family: "SF Mono"
                                                    font.weight: highlighted ? Font.Bold : Font.Normal
                                                    font.pixelSize: window.s(12)
                                                    verticalAlignment: Text.AlignVCenter
                                                    leftPadding: window.s(8)
                                                }
                                                background: Rectangle {
                                                    radius: window.s(5)
                                                    color: highlighted ? Qt.alpha(window.activeAccent, 0.14) : "transparent"
                                                }
                                            }

                                            currentIndex: {
                                                if (!window.activeMonitor) return 0;
                                                let currentRate = Math.round(parseFloat(window.activeMonitor.rate));
                                                let idx = window.availableRates.indexOf(currentRate);
                                                return idx >= 0 ? idx : 0;
                                            }

                                            onActivated: (index) => {
                                                let val = model[index];
                                                if (monitorsModel.count > 0) {
                                                    monitorsModel.setProperty(window.activeEditIndex, "rate", val.toString());
                                                    if (monitorsModel.get(window.activeEditIndex).fullRgb) {
                                                        window.requestModeline(window.activeEditIndex);
                                                    }
                                                    window.modelRevision++;
                                                }
                                            }
                                        }
                                    }

                                    // 3. Scale (with - / + steppers)
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: window.s(4)

                                        Text {
                                            text: "SCALE"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: window.s(34)
                                            radius: window.s(7)
                                            color: Qt.alpha(window.crust, 0.60)
                                            border.width: 1
                                            border.color: scaleInput.activeFocus ? window.activeAccent : window.hairline
                                            Behavior on border.color { ColorAnimation { duration: 140 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: window.s(3)
                                                spacing: window.s(2)

                                                Rectangle {
                                                    Layout.preferredWidth: window.s(26)
                                                    Layout.fillHeight: true
                                                    radius: window.s(5)
                                                    color: scaleDecMa.containsMouse ? window.cardBgHover : "transparent"
                                                    Text {
                                                        anchors.centerIn: parent
                                                        font.family: "SF Mono"
                                                        font.weight: Font.Bold
                                                        font.pixelSize: window.s(13)
                                                        color: scaleDecMa.containsMouse ? window.text : window.subtext0
                                                        text: "−"
                                                    }
                                                    MouseArea {
                                                        id: scaleDecMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: window.adjustScale(-1)
                                                    }
                                                }

                                                TextField {
                                                    id: scaleInput
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    font.family: "SF Mono"
                                                    font.weight: Font.DemiBold
                                                    font.pixelSize: window.s(12)
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    color: window.text
                                                    selectByMouse: true
                                                    background: Item {}

                                                    text: window.activeMonitor ? window.formatScaleLabel(window.activeMonitor.sysScale) : "1"

                                                    onEditingFinished: {
                                                        if (monitorsModel.count > 0) {
                                                            let val = parseFloat(text);
                                                            if (!isNaN(val) && val > 0) {
                                                                monitorsModel.setProperty(window.activeEditIndex, "sysScale", val);
                                                                window.modelRevision++;
                                                                delayedLayoutUpdate.restart();
                                                            } else {
                                                                text = window.formatScaleLabel(monitorsModel.get(window.activeEditIndex).sysScale);
                                                            }
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredWidth: window.s(26)
                                                    Layout.fillHeight: true
                                                    radius: window.s(5)
                                                    color: scaleIncMa.containsMouse ? window.cardBgHover : "transparent"
                                                    Text {
                                                        anchors.centerIn: parent
                                                        font.family: "SF Mono"
                                                        font.weight: Font.Bold
                                                        font.pixelSize: window.s(13)
                                                        color: scaleIncMa.containsMouse ? window.text : window.subtext0
                                                        text: "+"
                                                    }
                                                    MouseArea {
                                                        id: scaleIncMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: window.adjustScale(1)
                                                    }
                                                }
                                            }
                                        }

                                    }

                                    // 4. Position
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: window.s(4)

                                        Text {
                                            text: "POSITION"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }

                                        TextField {
                                            id: posInput
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: window.s(34)
                                            enabled: !window.activeIsMirror
                                            font.family: "SF Mono"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(12)
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            color: window.text
                                            selectByMouse: true

                                            background: Rectangle {
                                                color: Qt.alpha(window.crust, 0.60)
                                                radius: window.s(7)
                                                border.color: posInput.activeFocus ? window.activeAccent : window.hairline
                                                border.width: 1
                                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                            }

                                            text: {
                                                if (!window.activeMonitor) return "0x0";
                                                let mx = Math.round(window.activeMonitor.uiX / window.uiScale);
                                                let my = Math.round(window.activeMonitor.uiY / window.uiScale);
                                                return mx + "x" + my;
                                            }

                                            onEditingFinished: {
                                                if (monitorsModel.count > 0) {
                                                    let parts = text.split("x");
                                                    if (parts.length === 2) {
                                                        let nx = parseInt(parts[0].trim());
                                                        let ny = parseInt(parts[1].trim());
                                                        if (!isNaN(nx) && !isNaN(ny)) {
                                                            monitorsModel.setProperty(window.activeEditIndex, "uiX", nx * window.uiScale);
                                                            monitorsModel.setProperty(window.activeEditIndex, "uiY", ny * window.uiScale);
                                                            window.modelRevision++;
                                                            delayedLayoutUpdate.restart();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Subtle Hairline Divider
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: window.hairline
                                }

                                // 5. Orientation / Transform Selector
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: window.s(5)
                                    opacity: window.activeIsMirror ? 0.45 : 1.0
                                    enabled: !window.activeIsMirror

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "ORIENTATION"
                                            font.family: "SF Pro Text"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: window.s(9)
                                            font.letterSpacing: window.s(0.8)
                                            color: window.subtext0
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: window.currentIsPortrait ? "Portrait" : "Landscape"
                                            font.family: "SF Mono"
                                            font.pixelSize: window.s(9)
                                            color: window.overlay1
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: window.s(32)
                                        radius: window.s(8)
                                        color: Qt.alpha(window.crust, 0.55)
                                        border.width: 1
                                        border.color: window.hairline

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: window.s(3)
                                            spacing: window.s(3)

                                            Repeater {
                                                model: [
                                                    { label: "0°", val: 0 },
                                                    { label: "90°", val: 1 },
                                                    { label: "180°", val: 2 },
                                                    { label: "270°", val: 3 }
                                                ]

                                                delegate: Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: window.s(5)

                                                    readonly property bool isTfActive: window.currentTransform === modelData.val

                                                    color: isTfActive
                                                        ? Qt.alpha(window.activeAccent, 0.22)
                                                        : (tfMa.containsMouse ? window.cardBgHover : "transparent")
                                                    border.width: 1
                                                    border.color: isTfActive ? Qt.alpha(window.activeAccent, 0.55) : "transparent"
                                                    Behavior on color { ColorAnimation { duration: 130 } }
                                                    Behavior on border.color { ColorAnimation { duration: 130 } }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        font.family: "SF Mono"
                                                        font.weight: isTfActive ? Font.Bold : Font.DemiBold
                                                        font.pixelSize: window.s(11)
                                                        color: isTfActive ? window.activeAccent : (tfMa.containsMouse ? window.text : window.subtext0)
                                                        text: modelData.label
                                                    }

                                                    MouseArea {
                                                        id: tfMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: window.setTransform(modelData.val)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }
                            }
                        }

                        // E. ACTION BUTTONS FOOTER (Apply / Apply & Save)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: window.s(38)
                            Layout.maximumHeight: window.s(38)
                            spacing: window.s(8)

                            // Temporary Apply Button
                            Rectangle {
                                id: applyBtn
                                Layout.fillWidth: true
                                Layout.preferredWidth: window.s(140)
                                Layout.minimumWidth: window.s(100)
                                Layout.preferredHeight: window.s(38)
                                radius: window.s(9)
                                clip: true
                                color: applyMa.containsMouse ? window.cardBgHover : window.cardBg
                                border.width: 1
                                border.color: applyMa.containsMouse ? window.hairlineStrong : window.hairline
                                scale: applyMa.pressed ? 0.97 : 1.0
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    id: applyFlashRect
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: window.text
                                    opacity: 0.0
                                    NumberAnimation {
                                        id: applyFlashAnim
                                        target: applyFlashRect
                                        property: "opacity"
                                        to: 0.0
                                        duration: 320
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(6)

                                    Text {
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(14)
                                        color: window.text
                                        text: "󰸵"
                                    }

                                    Text {
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(12)
                                        color: window.text
                                        text: "Apply"
                                    }
                                }

                                MouseArea {
                                    id: applyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.triggerApply(false)
                                }
                            }

                            // Primary Apply & Save Button
                            Rectangle {
                                id: saveBtn
                                Layout.fillWidth: true
                                Layout.preferredWidth: window.s(226)
                                Layout.minimumWidth: window.s(140)
                                Layout.preferredHeight: window.s(38)
                                radius: window.s(9)
                                clip: true
                                scale: saveMa.pressed ? 0.97 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0.0
                                        color: saveMa.containsMouse ? Qt.lighter(window.blue, 1.08) : window.blue
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: saveMa.containsMouse ? Qt.lighter(window.mauve, 1.06) : window.mauve
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }
                                }

                                Rectangle {
                                    id: saveFlashRect
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: window.text
                                    opacity: 0.0
                                    NumberAnimation {
                                        id: saveFlashAnim
                                        target: saveFlashRect
                                        property: "opacity"
                                        to: 0.0
                                        duration: 360
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(6)

                                    Text {
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(14)
                                        color: window.crust
                                        text: "󰆓"
                                    }

                                    Text {
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(12)
                                        color: window.crust
                                        text: "Apply & Save"
                                    }
                                }

                                MouseArea {
                                    id: saveMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.triggerApply(true)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
