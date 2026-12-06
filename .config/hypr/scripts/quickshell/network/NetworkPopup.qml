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

    Caching { id: paths }

    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }

    // -------------------------------------------------------------------------
    // DYNAMIC CONTENT-FIT HEIGHT
    // -------------------------------------------------------------------------
    readonly property int activeListCount: {
        if (!window.currentPower) return 0;
        if (window.activeMode === "wifi") return wifiListModel.count;
        if (window.activeMode === "bt") return btListModel.count;
        return 0;
    }

    readonly property real heroCardHeight: {
        if (!window.currentPower) return window.s(64);
        if (window.activeMode === "eth") {
            return window.isEthConn ? window.s(134) : window.s(64);
        }
        if (window.activeMode === "wifi") {
            return window.isWifiConn ? window.s(134) : window.s(56);
        }
        // Bluetooth
        if (window.isBtConn) {
            let count = Math.min(3, window.btConnected.length);
            return window.s(26) + count * window.s(58) + Math.max(0, count - 1) * window.s(6);
        }
        return window.s(56);
    }

    readonly property real passwordCardHeight: (window.activeMode === "wifi" && window.pendingWifiId !== "") ? window.s(86) : 0

    readonly property real estimatedListSectionHeight: {
        if (!window.currentPower || window.activeMode === "eth") return 0;
        let headerH = window.s(24);
        if (activeListCount === 0) return headerH + window.s(64);
        let itemsH = activeListCount * window.s(48) + Math.max(0, activeListCount - 1) * window.s(6);
        return headerH + itemsH;
    }

    readonly property real targetMasterHeight: {
        // outer margins (28) + top bar (38) + gap (10) + heroCard
        let h = window.s(28) + window.s(38) + window.s(10) + heroCardHeight;
        if (passwordCardHeight > 0) h += window.s(10) + passwordCardHeight;
        if (estimatedListSectionHeight > 0) h += window.s(10) + estimatedListSectionHeight;
        return Math.min(window.s(560), Math.max(window.s(146), h));
    }

    // -------------------------------------------------------------------------
    // KEYBOARD SHORTCUTS
    // -------------------------------------------------------------------------
    Shortcut {
        sequence: "Tab"
        onActivated: {
            if (window.pendingWifiId !== "") {
                window.pendingWifiId = "";
                window.pendingWifiSsid = "";
                return;
            }
            window.playSfx("switch.wav");
            let modes = [];
            if (window.ethPresent) modes.push("eth");
            if (window.wifiPresent) modes.push("wifi");
            if (window.btPresent) modes.push("bt");
            if (modes.length > 1) {
                let idx = modes.indexOf(window.activeMode);
                let nextMode = modes[(idx + 1) % modes.length];
                if (window.activeMode !== nextMode) {
                    window.activeMode = nextMode;
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // CACHE & PERSISTENCE
    // -------------------------------------------------------------------------
    Settings {
        id: cache
        category: "QS_NetworkWidgetUnified"
        property string lastWifiSsid: ""
        property string lastWifiJson: ""
        property string lastBtJson: ""
        property string lastEthJson: ""
    }

    readonly property string cacheDir: paths.getCacheDir("network")
    readonly property string modeFilePath: cacheDir + "/mode"

    property bool ethPresent: false
    property bool wifiPresent: false
    property bool btPresent: false

    property bool ethFirstLoad: true
    property bool wifiFirstLoad: true
    property bool btFirstLoad: true

    Timer {
        id: firstLoadFailsafe
        interval: 1500
        running: true
        onTriggered: {
            let blocked = false;
            if (window.ethFirstLoad) { window.ethFirstLoad = false; blocked = true; }
            if (window.wifiFirstLoad) { window.wifiFirstLoad = false; blocked = true; }
            if (window.btFirstLoad) { window.btFirstLoad = false; blocked = true; }
            if (blocked) window.validateActiveMode();
        }
    }

    property bool isValidatingMode: false
    function validateActiveMode() {
        if (window.ethFirstLoad || window.wifiFirstLoad || window.btFirstLoad) return;
        if (isValidatingMode) return;
        isValidatingMode = true;

        let validModes = [];
        if (window.ethPresent) validModes.push("eth");
        if (window.wifiPresent) validModes.push("wifi");
        if (window.btPresent) validModes.push("bt");

        if (validModes.length > 0 && validModes.indexOf(window.activeMode) === -1) {
            window.activeMode = validModes[0];
        }

        isValidatingMode = false;
    }

    property bool ignoreNextModeFileUpdate: false
    Process {
        id: modeReader
        command: ["bash", "-c", "cat '" + window.modeFilePath + "' 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                let mode = this.text.trim();
                if ((mode === "wifi" || mode === "bt" || mode === "eth") && window.activeMode !== mode) {
                    if ((mode === "eth" && window.ethPresent) ||
                        (mode === "wifi" && window.wifiPresent) ||
                        (mode === "bt" && window.btPresent)) {
                        window.ignoreNextModeFileUpdate = true;
                        window.activeMode = mode;
                    }
                }
            }
        }
    }

    Timer { interval: 100; running: true; repeat: true; onTriggered: modeReader.running = true }

    Component.onCompleted: {
        Quickshell.execDetached(["bash", "-c", "mkdir -p '" + window.cacheDir + "'; if [ ! -f '" + window.modeFilePath + "' ]; then echo '" + activeMode + "' > '" + window.modeFilePath + "'; fi"]);

        let hasCache = false;
        if (cache.lastEthJson !== "") { processEthJson(cache.lastEthJson, true); hasCache = true; }
        if (cache.lastWifiJson !== "") { processWifiJson(cache.lastWifiJson, true); hasCache = true; }
        if (cache.lastBtJson !== "") { processBtJson(cache.lastBtJson, true); hasCache = true; }

        if (hasCache) {
            let validModes = [];
            if (window.ethPresent) validModes.push("eth");
            if (window.wifiPresent) validModes.push("wifi");
            if (window.btPresent) validModes.push("bt");
            if (validModes.length > 0 && validModes.indexOf(window.activeMode) === -1) {
                window.activeMode = validModes[0];
            }
        }

        if (window.activeMode === "wifi") savedNetworksFetcher.running = true;
    }

    function playSfx(filename) {
        try {
            let rawUrl = Qt.resolvedUrl("sounds/" + filename).toString();
            let cleanPath = rawUrl;
            if (cleanPath.indexOf("file://") === 0) cleanPath = cleanPath.substring(7);
            let cmd = "pw-play '" + cleanPath + "' 2>/dev/null || paplay '" + cleanPath + "' 2>/dev/null";
            Quickshell.execDetached(["sh", "-c", cmd]);
        } catch (e) {}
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
    readonly property color sapphire: _theme.sapphire
    readonly property color blue: _theme.blue
    readonly property color green: _theme.green
    readonly property color red: _theme.red
    readonly property color maroon: _theme.maroon
    readonly property color peach: _theme.peach

    readonly property color cardBg: Qt.alpha(window.surface0, 0.55)
    readonly property color cardBgHover: Qt.alpha(window.surface1, 0.65)
    readonly property color hairline: Qt.alpha(window.text, 0.08)
    readonly property color hairlineStrong: Qt.alpha(window.text, 0.16)

    // -------------------------------------------------------------------------
    // STATE & NETWORK LOGIC
    // -------------------------------------------------------------------------
    readonly property string scriptsDir: Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/network"

    property string activeMode: "bt"
    readonly property color activeColor: {
        if (activeMode === "eth") return window.sapphire;
        if (activeMode === "wifi") return window.blue;
        return window.mauve;
    }
    readonly property color activeColorEnd: Qt.lighter(activeColor, 1.18)

    property var busyTasks: ({})
    property var disconnectingDevices: ({})
    property string connectingId: ""
    property string failedId: ""
    property bool ipCopiedFeedback: false

    Timer { id: busyTimeout; interval: 15000; onTriggered: { window.busyTasks = ({}); window.disconnectingDevices = ({}); window.connectingId = ""; } }
    Timer { id: failClearTimer; interval: 4000; onTriggered: window.failedId = "" }
    Timer { id: ipCopiedTimer; interval: 1800; onTriggered: window.ipCopiedFeedback = false }

    Timer { id: ethPendingReset; interval: 8000; onTriggered: { window.ethPowerPending = false; window.expectedEthPower = ""; } }
    Timer { id: wifiPendingReset; interval: 8000; onTriggered: { window.wifiPowerPending = false; window.expectedWifiPower = ""; } }
    Timer { id: btPendingReset; interval: 8000; onTriggered: { window.btPowerPending = false; window.expectedBtPower = ""; } }

    property string pendingWifiSsid: ""
    property string pendingWifiId: ""
    property var savedWifiNetworks: []

    Process {
        id: savedNetworksFetcher
        command: ["bash", "-c", "nmcli -t -f NAME connection show | grep -v 'lo'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let text = this.text.trim();
                window.savedWifiNetworks = text ? text.split('\n') : [];
            }
        }
    }

    Process {
        id: connectProcess
        property string targetId: ""
        property string targetSsid: ""

        onExited: {
            let code = exitCode;
            let bt = window.busyTasks;
            delete bt[targetId];
            window.busyTasks = Object.assign({}, bt);

            if (code !== 0) {
                window.failedId = targetId;
                failClearTimer.restart();
                window.playSfx("error.wav");

                if (window.activeMode === "wifi" && targetSsid !== "") {
                    Quickshell.execDetached(["bash", "-c", "nmcli connection delete '" + targetSsid + "' 2>/dev/null"]);
                    let newSaved = [];
                    for (let i = 0; i < window.savedWifiNetworks.length; i++) {
                        if (window.savedWifiNetworks[i] !== targetSsid) {
                            newSaved.push(window.savedWifiNetworks[i]);
                        }
                    }
                    window.savedWifiNetworks = newSaved;
                }
            }
            window.connectingId = "";
            if (window.activeMode === "eth") ethPoller.running = true;
            else if (window.activeMode === "wifi") wifiPoller.running = true;
            else btPoller.running = true;
        }
    }

    function connectDevice(mode, id, macOrSsid, password) {
        window.connectingId = id;
        window.failedId = "";
        let bt = window.busyTasks;
        bt[id] = true;
        window.busyTasks = Object.assign({}, bt);
        busyTimeout.restart();

        connectProcess.targetId = id;
        connectProcess.targetSsid = (mode === "wifi") ? macOrSsid : "";

        if (mode === "eth") {
            connectProcess.command = ["bash", "-c", "nmcli device connect '" + macOrSsid + "'"];
        } else if (mode === "wifi") {
            if (password !== "") {
                connectProcess.command = ["bash", "-c", "nmcli device wifi connect '" + macOrSsid + "' password '" + password + "'"];
            } else {
                connectProcess.command = ["bash", "-c", "nmcli device wifi connect '" + macOrSsid + "'"];
            }
        } else {
            connectProcess.command = ["bash", "-c", window.scriptsDir + "/bluetooth_panel_logic.sh --connect '" + macOrSsid + "'"];
        }
        connectProcess.running = true;
    }

    function disconnectDevice(mode, id) {
        if (window.disconnectingDevices[id]) return;
        window.playSfx("disconnect.wav");
        let dd = window.disconnectingDevices;
        dd[id] = true;
        window.disconnectingDevices = Object.assign({}, dd);
        busyTimeout.restart();

        let cmd = "";
        if (mode === "eth") cmd = "nmcli device disconnect '" + id + "'";
        else if (mode === "wifi") cmd = "nmcli device disconnect $(nmcli -t -f DEVICE,TYPE d | grep wifi | cut -d: -f1 | head -n1)";
        else cmd = "bash " + window.scriptsDir + "/bluetooth_panel_logic.sh --disconnect '" + id + "'";
        Quickshell.execDetached(["sh", "-c", cmd]);

        if (mode === "eth") ethPoller.running = true;
        else if (mode === "wifi") wifiPoller.running = true;
        else btPoller.running = true;
    }

    function toggleCurrentPower() {
        if (window.pendingWifiId !== "") {
            window.pendingWifiId = "";
            window.pendingWifiSsid = "";
        }

        if (window.activeMode === "eth") {
            if (window.ethPowerPending) return;
            window.expectedEthPower = window.ethPower === "on" ? "off" : "on";
            window.ethPowerPending = true;
            window.playSfx(window.expectedEthPower === "on" ? "power_on.wav" : "power_off.wav");
            ethPendingReset.restart();
            window.ethPower = window.expectedEthPower;
            let targetDev = window.ethDeviceName !== "" ? window.ethDeviceName : (window.ethConnected ? window.ethConnected.id : "");
            if (targetDev !== "") {
                if (window.expectedEthPower === "on") Quickshell.execDetached(["nmcli", "device", "connect", targetDev]);
                else Quickshell.execDetached(["nmcli", "device", "disconnect", targetDev]);
            }
            ethPoller.running = true;
        } else if (window.activeMode === "wifi") {
            if (window.wifiPowerPending) return;
            window.expectedWifiPower = window.wifiPower === "on" ? "off" : "on";
            window.wifiPowerPending = true;
            window.playSfx(window.expectedWifiPower === "on" ? "power_on.wav" : "power_off.wav");
            wifiPendingReset.restart();
            window.wifiPower = window.expectedWifiPower;
            Quickshell.execDetached(["nmcli", "radio", "wifi", window.wifiPower]);
            wifiPoller.running = true;
        } else {
            if (window.btPowerPending) return;
            window.expectedBtPower = window.btPower === "on" ? "off" : "on";
            window.btPowerPending = true;
            window.playSfx(window.expectedBtPower === "on" ? "power_on.wav" : "power_off.wav");
            btPendingReset.restart();
            window.btPower = window.expectedBtPower;
            Quickshell.execDetached(["bash", window.scriptsDir + "/bluetooth_panel_logic.sh", "--toggle"]);
            btPoller.running = true;
        }
    }

    function copyIpAddress(ipStr) {
        if (!ipStr || ipStr === "No IP" || ipStr === "Unknown") return;
        window.playSfx("switch.wav");
        let safeIp = ipStr.replace(/'/g, "'\\''");
        Quickshell.execDetached(["bash", "-c", "printf '%s' '" + safeIp + "' | wl-copy"]);
        window.ipCopiedFeedback = true;
        ipCopiedTimer.restart();
    }

    onActiveModeChanged: {
        if (!window.ignoreNextModeFileUpdate) {
            Quickshell.execDetached(["bash", "-c", "mkdir -p '" + window.cacheDir + "' && echo '" + window.activeMode + "' > '" + window.modeFilePath + "'"]);
        }
        window.ignoreNextModeFileUpdate = false;
        window.pendingWifiId = "";
        window.pendingWifiSsid = "";
        if (window.activeMode === "wifi") savedNetworksFetcher.running = true;
        window.busyTasks = ({});
        window.disconnectingDevices = ({});
    }

    ListModel { id: wifiListModel }
    ListModel { id: btListModel }

    function syncModel(listModel, dataArray) {
        for (let i = listModel.count - 1; i >= 0; i--) {
            let id = listModel.get(i).id;
            let found = false;
            for (let j = 0; j < dataArray.length; j++) {
                if (id === dataArray[j].id) { found = true; break; }
            }
            if (!found) listModel.remove(i);
        }

        for (let i = 0; i < dataArray.length && i < 30; i++) {
            let d = dataArray[i];
            let foundIdx = -1;
            for (let j = i; j < listModel.count; j++) {
                if (listModel.get(j).id === d.id) { foundIdx = j; break; }
            }

            let obj = {
                id: d.id || "",
                ssid: d.ssid || "",
                mac: d.mac || "",
                name: d.name || d.ssid || "",
                icon: d.icon || "",
                security: d.security || "",
                action: d.action || "",
                signal: d.signal !== undefined ? String(d.signal) : ""
            };

            if (foundIdx === -1) {
                listModel.insert(i, obj);
            } else {
                if (foundIdx !== i) listModel.move(foundIdx, i, 1);
                for (let key in obj) {
                    if (listModel.get(i)[key] !== obj[key]) {
                        listModel.setProperty(i, key, obj[key]);
                    }
                }
            }
        }
    }

    property int hoveredCardCount: 0
    readonly property bool isListLocked: hoveredCardCount > 0
    property var nextWifiList: null
    property var nextBtList: null

    onIsListLockedChanged: {
        if (!isListLocked) {
            if (nextWifiList !== null) { window.syncModel(wifiListModel, nextWifiList); window.wifiList = nextWifiList; nextWifiList = null; }
            if (nextBtList !== null) { window.syncModel(btListModel, nextBtList); window.btList = nextBtList; nextBtList = null; }
        }
    }

    // Ethernet State
    property string ethDeviceName: ""
    property bool ethPowerPending: false
    property string expectedEthPower: ""
    property string ethPower: "off"
    property var ethConnected: null
    readonly property bool isEthConn: !!window.ethConnected

    // Wi-Fi State
    property bool wifiPowerPending: false
    property string expectedWifiPower: ""
    property string wifiPower: "off"
    property var wifiConnected: null
    property var wifiList: []
    readonly property bool isWifiConn: !!window.wifiConnected && window.wifiConnected.ssid !== undefined

    onWifiConnectedChanged: {
        if (window.wifiConnected && window.wifiConnected.ssid) {
            cache.lastWifiSsid = window.wifiConnected.ssid;
        }
    }

    // Bluetooth State
    property bool btPowerPending: false
    property string expectedBtPower: ""
    property string btPower: "off"
    property var btConnected: []
    property var btList: []
    readonly property bool isBtConn: window.btConnected.length > 0

    readonly property bool currentPower: activeMode === "eth" ? window.ethPower === "on" : (activeMode === "wifi" ? window.wifiPower === "on" : window.btPower === "on")
    readonly property bool currentPowerPending: activeMode === "eth" ? window.ethPowerPending : (activeMode === "wifi" ? window.wifiPowerPending : window.btPowerPending)
    readonly property bool currentConn: activeMode === "eth" ? window.isEthConn : (activeMode === "wifi" ? window.isWifiConn : window.isBtConn)

    function processEthJson(textData, isCache) {
        if (!isCache && window.ethFirstLoad) window.ethFirstLoad = false;
        if (textData === "") { if (!isCache) validateActiveMode(); return; }
        try {
            let data = JSON.parse(textData);
            window.ethPresent = data.present === true;
            let fetchedDevice = data.device || "";
            if (fetchedDevice !== "") window.ethDeviceName = fetchedDevice;
            let fetchedPower = data.power || "off";

            if (window.ethPowerPending) {
                window.ethPower = window.expectedEthPower;
                if (fetchedPower === window.expectedEthPower) {
                    window.ethPowerPending = false;
                    ethPendingReset.stop();
                }
            } else {
                window.ethPower = fetchedPower;
                window.expectedEthPower = "";
            }

            let newConnected = data.connected;
            if (JSON.stringify(window.ethConnected) !== JSON.stringify(newConnected)) {
                if (!window.isEthConn && newConnected && window.activeMode === "eth") window.playSfx("connect.wav");
                window.ethConnected = newConnected;
            }
        } catch (e) {}
        if (!isCache) validateActiveMode();
    }

    function processWifiJson(textData, isCache) {
        if (!isCache && window.wifiFirstLoad) window.wifiFirstLoad = false;
        if (textData === "") { if (!isCache) validateActiveMode(); return; }
        try {
            let data = JSON.parse(textData);
            window.wifiPresent = data.present === true;
            let fetchedPower = data.power || "off";

            if (window.wifiPowerPending) {
                window.wifiPower = window.expectedWifiPower;
                if (fetchedPower === window.expectedWifiPower) {
                    window.wifiPowerPending = false;
                    wifiPendingReset.stop();
                }
            } else {
                window.wifiPower = fetchedPower;
                window.expectedWifiPower = "";
            }

            let newConnected = data.connected;
            let newNetworks = data.networks ? data.networks : [];

            if (newConnected && newConnected.ssid) {
                let match = newNetworks.find(n => n.id === newConnected.ssid || n.ssid === newConnected.ssid);
                if (match) {
                    newConnected.icon = match.icon || newConnected.icon;
                    newConnected.name = match.name || newConnected.name;
                    newConnected.security = match.security || newConnected.security;
                    newConnected.signal = match.signal || newConnected.signal;
                    newConnected.freq = match.freq || newConnected.freq;
                    newConnected.ip = match.ip || newConnected.ip;
                }
            }

            let isNowWifiConn = !!newConnected && newConnected.ssid !== undefined;

            if (JSON.stringify(window.wifiConnected) !== JSON.stringify(newConnected)) {
                window.wifiConnected = newConnected;
            }

            // Exclude currently connected network from available list to keep it clean
            let filtered = [];
            for (let i = 0; i < newNetworks.length; i++) {
                if (isNowWifiConn && (newNetworks[i].ssid === newConnected.ssid || newNetworks[i].id === newConnected.ssid)) continue;
                filtered.push(newNetworks[i]);
            }
            filtered.sort((a, b) => (parseInt(b.signal || 0) - parseInt(a.signal || 0)) || a.id.localeCompare(b.id));

            if (JSON.stringify(window.wifiList) !== JSON.stringify(filtered)) {
                if (window.isListLocked) window.nextWifiList = filtered;
                else { window.syncModel(wifiListModel, filtered); window.wifiList = filtered; window.nextWifiList = null; }
            }

            if (window.activeMode === "wifi") {
                let dd = window.disconnectingDevices;
                let ddChanged = false;
                for (let ssid in dd) {
                    if (!isNowWifiConn || (newConnected && newConnected.ssid !== ssid)) {
                        delete dd[ssid];
                        ddChanged = true;
                    }
                }
                if (ddChanged) {
                    window.disconnectingDevices = Object.assign({}, dd);
                    if (Object.keys(window.disconnectingDevices).length === 0 && Object.keys(window.busyTasks).length === 0) busyTimeout.stop();
                }

                let bt = window.busyTasks;
                if (isNowWifiConn && newConnected && bt[newConnected.ssid]) {
                    delete bt[newConnected.ssid];
                    window.connectingId = "";
                    window.playSfx("connect.wav");
                    window.busyTasks = Object.assign({}, bt);
                    if (Object.keys(window.busyTasks).length === 0 && Object.keys(window.disconnectingDevices).length === 0) busyTimeout.stop();
                }
            }
        } catch (e) {}
        if (!isCache) validateActiveMode();
    }

    function processBtJson(textData, isCache) {
        if (!isCache && window.btFirstLoad) window.btFirstLoad = false;
        if (textData === "") { if (!isCache) validateActiveMode(); return; }
        try {
            let data = JSON.parse(textData);
            window.btPresent = data.present === true;
            let fetchedPower = data.power || "off";

            if (window.btPowerPending) {
                window.btPower = window.expectedBtPower;
                if (fetchedPower === window.expectedBtPower) {
                    window.btPowerPending = false;
                    btPendingReset.stop();
                }
            } else {
                window.btPower = fetchedPower;
                window.expectedBtPower = "";
            }

            let newBtConnected = data.connected || [];
            if (!Array.isArray(newBtConnected)) newBtConnected = [newBtConnected];

            if (JSON.stringify(window.btConnected) !== JSON.stringify(newBtConnected)) {
                window.btConnected = newBtConnected;
            }

            let newDevices = data.devices ? data.devices : [];
            // Prioritize paired ("Connect") devices at the top, then alphabetical
            newDevices.sort((a, b) => {
                let aPaired = a.action === "Connect" ? 0 : 1;
                let bPaired = b.action === "Connect" ? 0 : 1;
                if (aPaired !== bPaired) return aPaired - bPaired;
                return (a.name || a.id).localeCompare(b.name || b.id);
            });

            if (JSON.stringify(window.btList) !== JSON.stringify(newDevices)) {
                if (window.isListLocked) window.nextBtList = newDevices;
                else { window.syncModel(btListModel, newDevices); window.btList = newDevices; window.nextBtList = null; }
            }

            if (window.activeMode === "bt") {
                let dd = window.disconnectingDevices;
                let ddChanged = false;
                for (let mac in dd) {
                    let stillConnected = false;
                    for (let i = 0; i < newBtConnected.length; i++) {
                        if (newBtConnected[i].mac === mac) { stillConnected = true; break; }
                    }
                    if (!stillConnected) {
                        delete dd[mac];
                        ddChanged = true;
                    }
                }
                if (ddChanged) {
                    window.disconnectingDevices = Object.assign({}, dd);
                    if (Object.keys(window.disconnectingDevices).length === 0 && Object.keys(window.busyTasks).length === 0) busyTimeout.stop();
                }

                let newlyConnected = false;
                let bt = window.busyTasks;
                for (let i = 0; i < newBtConnected.length; i++) {
                    let mac = newBtConnected[i].mac;
                    if (bt[mac]) {
                        newlyConnected = true;
                        delete bt[mac];
                        window.connectingId = "";
                    }
                }
                if (newlyConnected) {
                    window.playSfx("connect.wav");
                    window.busyTasks = Object.assign({}, bt);
                    if (Object.keys(window.busyTasks).length === 0 && Object.keys(window.disconnectingDevices).length === 0) busyTimeout.stop();
                }
            }
        } catch (e) {}
        if (!isCache) validateActiveMode();
    }

    Process {
        id: ethPoller
        command: ["bash", window.scriptsDir + "/eth_panel_logic.sh"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                cache.lastEthJson = this.text.trim();
                processEthJson(cache.lastEthJson, false);
            }
        }
    }

    Process {
        id: wifiPoller
        command: ["bash", window.scriptsDir + "/wifi_panel_logic.sh"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                cache.lastWifiJson = this.text.trim();
                processWifiJson(cache.lastWifiJson, false);
            }
        }
    }

    Process {
        id: btPoller
        command: ["bash", window.scriptsDir + "/bluetooth_panel_logic.sh", "--status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                cache.lastBtJson = this.text.trim();
                processBtJson(cache.lastBtJson, false);
            }
        }
    }

    Timer {
        interval: (Object.keys(window.busyTasks).length > 0 || Object.keys(window.disconnectingDevices).length > 0) ? 1000 : 3000
        running: true
        repeat: true
        onTriggered: {
            if (!ethPoller.running) ethPoller.running = true;
            if (!wifiPoller.running) wifiPoller.running = true;
            if (!btPoller.running) btPoller.running = true;
        }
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

    // Reusable Info Chip for Connected Details
    component InfoChip: Rectangle {
        id: chip
        property string label: ""
        property string value: ""
        property bool copyable: false

        Layout.fillWidth: true
        Layout.preferredHeight: window.s(42)
        radius: window.s(8)
        color: copyable && chipMa.containsMouse ? window.cardBgHover : Qt.alpha(window.crust, 0.35)
        border.width: 1
        border.color: copyable && chipMa.containsMouse ? Qt.alpha(window.activeColor, 0.45) : window.hairline
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: window.s(10)
            anchors.rightMargin: window.s(10)
            anchors.topMargin: window.s(5)
            anchors.bottomMargin: window.s(5)
            spacing: window.s(1)

            Text {
                text: chip.copyable && window.ipCopiedFeedback ? "COPIED" : chip.label
                font.family: "SF Pro Text"
                font.weight: Font.DemiBold
                font.pixelSize: window.s(8)
                font.letterSpacing: window.s(0.6)
                color: chip.copyable && window.ipCopiedFeedback ? window.green : window.subtext0
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: chip.value
                font.family: "SF Mono"
                font.weight: Font.DemiBold
                font.pixelSize: window.s(11)
                color: window.text
            }
        }

        MouseArea {
            id: chipMa
            anchors.fill: parent
            hoverEnabled: chip.copyable
            cursorShape: chip.copyable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (chip.copyable) window.copyIpAddress(chip.value);
            }
        }
    }

    // -------------------------------------------------------------------------
    // MAIN UI LAYOUT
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
            // 1. TOP BAR: MODE SWITCHER + POWER TOGGLE
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(38)
                Layout.maximumHeight: window.s(38)
                spacing: window.s(8)

                // Segmented Mode Switcher
                Rectangle {
                    id: modeTabsContainer
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: window.s(10)
                    color: window.cardBg
                    border.width: 1
                    border.color: window.hairline
                    visible: window.ethPresent || window.wifiPresent || window.btPresent

                    // Sliding Active Pill
                    Rectangle {
                        property real inset: window.s(3)
                        property Item activeItem: {
                            if (window.activeMode === "eth" && window.ethPresent) return ethTabItem;
                            if (window.activeMode === "wifi" && window.wifiPresent) return wifiTabItem;
                            if (window.activeMode === "bt" && window.btPresent) return btTabItem;
                            return null;
                        }
                        y: inset
                        height: parent.height - (inset * 2)
                        radius: window.s(7)
                        x: activeItem ? (inset + activeItem.x) : inset
                        width: activeItem ? activeItem.width : 0
                        opacity: activeItem ? 1.0 : 0.0

                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: window.activeColor; Behavior on color { ColorAnimation { duration: 240 } } }
                            GradientStop { position: 1.0; color: window.activeColorEnd; Behavior on color { ColorAnimation { duration: 240 } } }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: window.s(3)
                        spacing: 0

                        Item {
                            id: ethTabItem
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: window.ethPresent

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: window.s(6)
                                Text {
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(14)
                                    color: window.activeMode === "eth" ? window.crust : (ethTabMa.containsMouse ? window.text : window.subtext0)
                                    text: "󰈀"
                                }
                                Text {
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(11)
                                    color: window.activeMode === "eth" ? window.crust : (ethTabMa.containsMouse ? window.text : window.subtext0)
                                    text: "Ethernet"
                                }
                            }

                            MouseArea {
                                id: ethTabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (window.activeMode !== "eth") {
                                        window.playSfx("switch.wav");
                                        window.activeMode = "eth";
                                    }
                                }
                            }
                        }

                        Item {
                            id: wifiTabItem
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: window.wifiPresent

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: window.s(6)
                                Text {
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(14)
                                    color: window.activeMode === "wifi" ? window.crust : (wifiTabMa.containsMouse ? window.text : window.subtext0)
                                    text: "󰤨"
                                }
                                Text {
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(11)
                                    color: window.activeMode === "wifi" ? window.crust : (wifiTabMa.containsMouse ? window.text : window.subtext0)
                                    text: "Wi-Fi"
                                }
                            }

                            MouseArea {
                                id: wifiTabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (window.activeMode !== "wifi") {
                                        window.playSfx("switch.wav");
                                        window.activeMode = "wifi";
                                    }
                                }
                            }
                        }

                        Item {
                            id: btTabItem
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: window.btPresent

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: window.s(6)
                                Text {
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(14)
                                    color: window.activeMode === "bt" ? window.crust : (btTabMa.containsMouse ? window.text : window.subtext0)
                                    text: "󰂯"
                                }
                                Text {
                                    font.family: "SF Pro Text"
                                    font.weight: Font.Bold
                                    font.pixelSize: window.s(11)
                                    color: window.activeMode === "bt" ? window.crust : (btTabMa.containsMouse ? window.text : window.subtext0)
                                    text: "Bluetooth"
                                }
                            }

                            MouseArea {
                                id: btTabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (window.activeMode !== "bt") {
                                        window.playSfx("switch.wav");
                                        window.activeMode = "bt";
                                    }
                                }
                            }
                        }
                    }
                }

                // Compact Power Toggle Button
                Rectangle {
                    Layout.preferredWidth: window.s(40)
                    Layout.fillHeight: true
                    radius: window.s(10)
                    color: window.currentPower
                        ? Qt.alpha(window.activeColor, pwrMa.containsMouse ? 0.28 : 0.18)
                        : (pwrMa.containsMouse ? window.cardBgHover : window.cardBg)
                    border.width: 1
                    border.color: window.currentPower ? Qt.alpha(window.activeColor, 0.55) : window.hairline
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        id: pwrIcon
                        anchors.centerIn: parent
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: window.s(15)
                        color: window.currentPower ? window.activeColor : window.overlay0
                        text: window.currentPowerPending ? "󰑮" : ""

                        RotationAnimation {
                            target: pwrIcon
                            property: "rotation"
                            from: 0
                            to: 360
                            duration: 800
                            loops: Animation.Infinite
                            running: window.currentPowerPending
                            onRunningChanged: {
                                if (!running) pwrIcon.rotation = 0;
                            }
                        }
                    }

                    MouseArea {
                        id: pwrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.toggleCurrentPower()
                    }
                }
            }

            // =================================================================
            // 2. HERO STATUS / CONNECTED CARD
            // =================================================================
            Rectangle {
                id: heroCard
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.heroCardHeight
                Layout.maximumHeight: window.heroCardHeight
                radius: window.s(12)
                color: window.cardBg
                border.width: 1
                border.color: window.currentPower && window.currentConn ? Qt.alpha(window.activeColor, 0.45) : window.hairline
                Behavior on border.color { ColorAnimation { duration: 220 } }

                // Inset Top Accent Hairline
                Rectangle {
                    visible: window.currentPower
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: parent.radius
                    anchors.rightMargin: parent.radius
                    height: window.s(2)
                    radius: height / 2
                    opacity: window.currentConn ? 0.85 : 0.4
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.15; color: window.activeColor; Behavior on color { ColorAnimation { duration: 240 } } }
                        GradientStop { position: 0.85; color: Qt.alpha(window.activeColorEnd, 0.45); Behavior on color { ColorAnimation { duration: 240 } } }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // STATE A: POWER OFF
                RowLayout {
                    visible: !window.currentPower
                    anchors.fill: parent
                    anchors.leftMargin: window.s(14)
                    anchors.rightMargin: window.s(14)
                    spacing: window.s(12)

                    Rectangle {
                        Layout.preferredWidth: window.s(36)
                        Layout.preferredHeight: window.s(36)
                        radius: window.s(9)
                        color: Qt.alpha(window.text, 0.06)

                        Text {
                            anchors.centerIn: parent
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(17)
                            color: window.overlay0
                            text: window.activeMode === "eth" ? "󰈂" : (window.activeMode === "wifi" ? "󰤭" : "󰂲")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(1)
                        Text {
                            font.family: "SF Pro Display"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(14)
                            color: window.text
                            text: window.activeMode === "eth" ? "Ethernet Disabled" : (window.activeMode === "wifi" ? "Wi-Fi Off" : "Bluetooth Off")
                        }
                        Text {
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(11)
                            color: window.subtext0
                            text: window.currentPowerPending ? "Switching state..." : "Radio is currently powered down"
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: window.s(28)
                        Layout.preferredWidth: enableBtnTxt.implicitWidth + window.s(20)
                        radius: window.s(7)
                        color: enableBtnMa.containsMouse ? window.activeColor : Qt.alpha(window.activeColor, 0.2)
                        border.width: 1
                        border.color: Qt.alpha(window.activeColor, 0.5)
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            id: enableBtnTxt
                            anchors.centerIn: parent
                            text: "Enable"
                            font.family: "SF Pro Text"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(11)
                            color: enableBtnMa.containsMouse ? window.crust : window.activeColor
                        }

                        MouseArea {
                            id: enableBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.toggleCurrentPower()
                        }
                    }
                }

                // STATE B: POWER ON & NOT CONNECTED
                RowLayout {
                    visible: window.currentPower && !window.currentConn
                    anchors.fill: parent
                    anchors.leftMargin: window.s(14)
                    anchors.rightMargin: window.s(14)
                    spacing: window.s(12)

                    Rectangle {
                        Layout.preferredWidth: window.s(34)
                        Layout.preferredHeight: window.s(34)
                        radius: window.s(9)
                        color: Qt.alpha(window.activeColor, 0.14)

                        Text {
                            anchors.centerIn: parent
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(16)
                            color: window.activeColor
                            text: window.activeMode === "eth" ? "󰈂" : (window.activeMode === "wifi" ? "󰤨" : "󰂯")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(1)
                        Text {
                            font.family: "SF Pro Display"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(13)
                            color: window.text
                            text: window.activeMode === "eth" ? "No Cable Connected" : "Not Connected"
                        }
                        Text {
                            font.family: "SF Pro Text"
                            font.pixelSize: window.s(11)
                            color: window.subtext0
                            text: window.activeMode === "eth" ? "Plug in an Ethernet cable to connect" : "Select a device below to connect"
                        }
                    }
                }

                // STATE C: ETHERNET CONNECTED
                ColumnLayout {
                    visible: window.currentPower && window.activeMode === "eth" && window.isEthConn
                    anchors.fill: parent
                    anchors.margins: window.s(13)
                    spacing: window.s(10)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(10)

                        Rectangle {
                            Layout.preferredWidth: window.s(36)
                            Layout.preferredHeight: window.s(36)
                            radius: window.s(9)
                            color: Qt.alpha(window.activeColor, 0.18)

                            Text {
                                anchors.centerIn: parent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(17)
                                color: window.activeColor
                                text: "󰈀"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: window.s(1)
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: "SF Pro Display"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(14)
                                color: window.text
                                text: window.ethConnected ? (window.ethConnected.name || window.ethConnected.id || "Ethernet") : "Ethernet"
                            }
                            Text {
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(10)
                                color: window.green
                                text: (window.ethConnected && window.disconnectingDevices[window.ethConnected.id]) ? "Disconnecting..." : "Connected · Wired"
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: window.s(28)
                            Layout.preferredWidth: window.s(28)
                            radius: window.s(7)
                            color: ethDiscMa.containsMouse ? Qt.alpha(window.red, 0.22) : Qt.alpha(window.text, 0.06)
                            border.width: 1
                            border.color: ethDiscMa.containsMouse ? Qt.alpha(window.red, 0.55) : window.hairline

                            Text {
                                anchors.centerIn: parent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(14)
                                color: ethDiscMa.containsMouse ? window.red : window.subtext0
                                text: "󰈂"
                            }

                            MouseArea {
                                id: ethDiscMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (window.ethConnected) window.disconnectDevice("eth", window.ethConnected.id);
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(6)

                        InfoChip {
                            label: "IP ADDRESS"
                            value: window.ethConnected ? (window.ethConnected.ip || "No IP") : "No IP"
                            copyable: true
                        }
                        InfoChip {
                            label: "LINK SPEED"
                            value: window.ethConnected ? (window.ethConnected.speed || "Unknown") : "Unknown"
                        }
                    }
                }

                // STATE D: WI-FI CONNECTED
                ColumnLayout {
                    visible: window.currentPower && window.activeMode === "wifi" && window.isWifiConn
                    anchors.fill: parent
                    anchors.margins: window.s(13)
                    spacing: window.s(10)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(10)

                        Rectangle {
                            Layout.preferredWidth: window.s(36)
                            Layout.preferredHeight: window.s(36)
                            radius: window.s(9)
                            color: Qt.alpha(window.activeColor, 0.18)

                            Text {
                                anchors.centerIn: parent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(17)
                                color: window.activeColor
                                text: window.wifiConnected ? (window.wifiConnected.icon || "󰤨") : "󰤨"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: window.s(1)
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: "SF Pro Display"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(14)
                                color: window.text
                                text: window.wifiConnected ? (window.wifiConnected.ssid || "") : ""
                            }
                            Text {
                                font.family: "SF Pro Text"
                                font.weight: Font.DemiBold
                                font.pixelSize: window.s(10)
                                color: window.green
                                text: {
                                    if (window.wifiConnected && window.disconnectingDevices[window.wifiConnected.ssid]) return "Disconnecting...";
                                    let sig = window.wifiConnected && window.wifiConnected.signal !== undefined ? window.wifiConnected.signal + "%" : "";
                                    let sec = window.wifiConnected && window.wifiConnected.security ? window.wifiConnected.security : "Open";
                                    return sig ? ("Connected · " + sig + " · " + sec) : ("Connected · " + sec);
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: window.s(28)
                            Layout.preferredWidth: window.s(28)
                            radius: window.s(7)
                            color: wifiDiscMa.containsMouse ? Qt.alpha(window.red, 0.22) : Qt.alpha(window.text, 0.06)
                            border.width: 1
                            border.color: wifiDiscMa.containsMouse ? Qt.alpha(window.red, 0.55) : window.hairline

                            Text {
                                anchors.centerIn: parent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: window.s(14)
                                color: wifiDiscMa.containsMouse ? window.red : window.subtext0
                                text: "󰖪"
                            }

                            MouseArea {
                                id: wifiDiscMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (window.wifiConnected) window.disconnectDevice("wifi", window.wifiConnected.ssid);
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(6)

                        InfoChip {
                            label: "IP ADDRESS"
                            value: window.wifiConnected && window.wifiConnected.ip ? window.wifiConnected.ip : "No IP"
                            copyable: true
                        }
                        InfoChip {
                            label: "BAND"
                            value: window.wifiConnected && window.wifiConnected.freq ? window.wifiConnected.freq : "Auto"
                        }
                    }
                }

                // STATE E: BLUETOOTH CONNECTED (SUPPORTS MULTIPLE DEVICES)
                ColumnLayout {
                    visible: window.currentPower && window.activeMode === "bt" && window.isBtConn
                    anchors.fill: parent
                    anchors.margins: window.s(12)
                    spacing: window.s(6)

                    Repeater {
                        model: window.btConnected.slice(0, 3)

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isDisconnecting: !!window.disconnectingDevices[modelData.mac]

                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(58)
                            radius: window.s(9)
                            color: Qt.alpha(window.crust, 0.35)
                            border.width: 1
                            border.color: window.hairline

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: window.s(10)
                                anchors.rightMargin: window.s(10)
                                spacing: window.s(10)

                                Rectangle {
                                    Layout.preferredWidth: window.s(34)
                                    Layout.preferredHeight: window.s(34)
                                    radius: window.s(8)
                                    color: Qt.alpha(window.activeColor, 0.18)

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(16)
                                        color: window.activeColor
                                        text: modelData.icon || "󰂯"
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: window.s(2)

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        font.family: "SF Pro Display"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(13)
                                        color: window.text
                                        text: modelData.name || modelData.mac || "Bluetooth Device"
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        font.family: "SF Pro Text"
                                        font.pixelSize: window.s(10)
                                        color: isDisconnecting ? window.red : window.subtext0
                                        text: {
                                            if (isDisconnecting) return "Disconnecting...";
                                            let parts = [];
                                            if (modelData.battery && modelData.battery !== "0") parts.push("󰥉 " + modelData.battery + "%");
                                            if (modelData.profile) parts.push(modelData.profile);
                                            if (parts.length === 0) parts.push(modelData.mac || "Connected");
                                            return parts.join(" · ");
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: window.s(28)
                                    Layout.preferredHeight: window.s(28)
                                    radius: window.s(7)
                                    color: btDiscMa.containsMouse ? Qt.alpha(window.red, 0.22) : Qt.alpha(window.text, 0.06)
                                    border.width: 1
                                    border.color: btDiscMa.containsMouse ? Qt.alpha(window.red, 0.55) : window.hairline

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(14)
                                        color: btDiscMa.containsMouse ? window.red : window.subtext0
                                        text: "󰂲"
                                    }

                                    MouseArea {
                                        id: btDiscMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.disconnectDevice("bt", modelData.mac)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3. INLINE WI-FI PASSWORD PROMPT (WHEN CONNECTING TO SECURED SSID)
            // =================================================================
            Rectangle {
                visible: window.activeMode === "wifi" && window.pendingWifiId !== ""
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: window.s(86)
                Layout.maximumHeight: window.s(86)
                radius: window.s(11)
                color: Qt.alpha(window.activeColor, 0.12)
                border.width: 1
                border.color: Qt.alpha(window.activeColor, 0.5)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: window.s(11)
                    spacing: window.s(8)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(6)

                        Text {
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: window.s(13)
                            color: window.activeColor
                            text: "󰦝"
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: "SF Pro Text"
                            font.weight: Font.Bold
                            font.pixelSize: window.s(12)
                            color: window.text
                            text: "Password for " + window.pendingWifiSsid
                        }

                        Text {
                            font.family: "SF Pro Text"
                            font.weight: Font.DemiBold
                            font.pixelSize: window.s(10)
                            color: cancelPwdMa.containsMouse ? window.text : window.subtext0
                            text: "Cancel"

                            MouseArea {
                                id: cancelPwdMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    window.pendingWifiId = "";
                                    window.pendingWifiSsid = "";
                                    wifiPasswordField.text = "";
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(8)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(34)
                            radius: window.s(8)
                            color: Qt.alpha(window.crust, 0.6)
                            border.width: 1
                            border.color: wifiPasswordField.activeFocus ? window.activeColor : window.hairlineStrong

                            TextInput {
                                id: wifiPasswordField
                                anchors.fill: parent
                                anchors.leftMargin: window.s(10)
                                anchors.rightMargin: window.s(10)
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: "SF Pro Text"
                                font.pixelSize: window.s(12)
                                color: window.text
                                echoMode: TextInput.Password
                                clip: true

                                onAccepted: {
                                    if (text.trim() !== "") {
                                        window.connectDevice("wifi", window.pendingWifiId, window.pendingWifiSsid, text);
                                        window.pendingWifiId = "";
                                        window.pendingWifiSsid = "";
                                        text = "";
                                        window.forceActiveFocus();
                                    }
                                }
                                Keys.onEscapePressed: {
                                    window.pendingWifiId = "";
                                    window.pendingWifiSsid = "";
                                    text = "";
                                    window.forceActiveFocus();
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: window.s(34)
                            Layout.preferredWidth: joinTxt.implicitWidth + window.s(20)
                            radius: window.s(8)
                            color: joinBtnMa.containsMouse ? window.activeColorEnd : window.activeColor

                            Text {
                                id: joinTxt
                                anchors.centerIn: parent
                                text: "Join"
                                font.family: "SF Pro Text"
                                font.weight: Font.Bold
                                font.pixelSize: window.s(12)
                                color: window.crust
                            }

                            MouseArea {
                                id: joinBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (wifiPasswordField.text.trim() !== "") {
                                        window.connectDevice("wifi", window.pendingWifiId, window.pendingWifiSsid, wifiPasswordField.text);
                                        window.pendingWifiId = "";
                                        window.pendingWifiSsid = "";
                                        wifiPasswordField.text = "";
                                        window.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                Timer { id: deferFocusTimer; interval: 50; onTriggered: wifiPasswordField.forceActiveFocus() }
                onVisibleChanged: {
                    if (visible) {
                        wifiPasswordField.text = "";
                        deferFocusTimer.start();
                    }
                }
            }

            // =================================================================
            // 4. AVAILABLE NETWORKS / BLUETOOTH DEVICES SECTION
            // =================================================================
            ColumnLayout {
                visible: window.currentPower && window.activeMode !== "eth"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: window.s(6)

                // Section Header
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
                        text: window.activeMode === "wifi" ? "AVAILABLE NETWORKS" : "BLUETOOTH DEVICES"
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        font.family: "SF Mono"
                        font.weight: Font.DemiBold
                        font.pixelSize: window.s(10)
                        color: window.overlay1
                        text: deviceList.count.toString()
                    }
                }

                // Scrollable List
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: deviceList
                        anchors.fill: parent
                        spacing: window.s(6)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        model: window.activeMode === "wifi" ? wifiListModel : btListModel

                        Item {
                            width: deviceList.width
                            height: deviceList.height
                            visible: deviceList.count === 0

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: window.s(8)
                                Text {
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: window.s(16)
                                    color: window.overlay0
                                    text: window.activeMode === "wifi" ? "󰤨" : "󰂯"
                                }
                                Text {
                                    font.family: "SF Pro Text"
                                    font.pixelSize: window.s(12)
                                    color: window.subtext0
                                    text: window.activeMode === "wifi" ? "Scanning for networks..." : "Scanning for devices..."
                                }
                            }
                        }

                        delegate: Rectangle {
                            id: devRow
                            width: deviceList.width
                            height: window.s(48)
                            radius: window.s(10)

                            property string itemId: model.id
                            property bool isMyBusy: window.connectingId === itemId || !!window.busyTasks[itemId]
                            property bool isFailed: window.failedId === itemId
                            property bool isPairedBt: window.activeMode === "bt" && model.action === "Connect"

                            property bool locksList: rowMa.containsMouse || rowMa.pressed
                            onLocksListChanged: { if (locksList) window.hoveredCardCount++; else window.hoveredCardCount--; }
                            Component.onDestruction: { if (locksList) window.hoveredCardCount--; }

                            color: isFailed
                                ? Qt.alpha(window.red, 0.14)
                                : (rowMa.containsMouse ? window.cardBgHover : window.cardBg)
                            border.width: 1
                            border.color: isFailed
                                ? Qt.alpha(window.red, 0.55)
                                : (isMyBusy || rowMa.containsMouse ? Qt.alpha(window.activeColor, 0.45) : window.hairline)
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on border.color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: window.s(11)
                                anchors.rightMargin: window.s(11)
                                spacing: window.s(10)

                                Rectangle {
                                    Layout.preferredWidth: window.s(30)
                                    Layout.preferredHeight: window.s(30)
                                    radius: window.s(8)
                                    color: devRow.isFailed
                                        ? Qt.alpha(window.red, 0.18)
                                        : (devRow.isPairedBt ? Qt.alpha(window.activeColor, 0.16) : Qt.alpha(window.text, 0.06))

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: window.s(15)
                                        color: devRow.isFailed ? window.red : (devRow.isPairedBt ? window.activeColor : window.subtext0)
                                        text: model.icon || (window.activeMode === "wifi" ? "󰤨" : "󰂯")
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
                                        font.pixelSize: window.s(12)
                                        color: devRow.isFailed ? window.red : window.text
                                        text: model.name
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        font.family: "SF Pro Text"
                                        font.pixelSize: window.s(10)
                                        color: devRow.isFailed ? window.maroon : (devRow.isMyBusy ? window.activeColor : window.subtext0)
                                        text: {
                                            if (devRow.isFailed) return "Connection failed";
                                            if (devRow.isMyBusy) return "Connecting...";
                                            if (window.activeMode === "wifi") {
                                                let parts = [];
                                                if (model.signal !== "") parts.push(model.signal + "%");
                                                parts.push(model.security !== "" ? model.security : "Open");
                                                return parts.join(" · ");
                                            }
                                            return model.action === "Connect" ? "Paired" : (model.action || "Available");
                                        }
                                    }
                                }

                                // Right Action Pill
                                Rectangle {
                                    Layout.preferredHeight: window.s(22)
                                    Layout.preferredWidth: rowBadgeTxt.implicitWidth + window.s(14)
                                    radius: window.s(6)
                                    color: devRow.isMyBusy
                                        ? Qt.alpha(window.activeColor, 0.22)
                                        : (rowMa.containsMouse ? window.activeColor : Qt.alpha(window.text, 0.07))
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        id: rowBadgeTxt
                                        anchors.centerIn: parent
                                        font.family: "SF Pro Text"
                                        font.weight: Font.Bold
                                        font.pixelSize: window.s(9)
                                        color: devRow.isMyBusy
                                            ? window.activeColor
                                            : (rowMa.containsMouse ? window.crust : window.subtext0)
                                        text: devRow.isMyBusy ? "..." : (window.activeMode === "wifi" ? "Connect" : (model.action || "Pair"))
                                    }
                                }
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: devRow.isMyBusy ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: {
                                    if (devRow.isMyBusy) return;
                                    if (window.activeMode === "wifi") {
                                        let sec = model.security ? model.security.trim().toLowerCase() : "";
                                        let isSecure = sec !== "" && sec !== "open" && sec !== "--" && sec !== "none";
                                        let isSaved = false;
                                        for (let i = 0; i < window.savedWifiNetworks.length; i++) {
                                            if (window.savedWifiNetworks[i] === model.ssid) { isSaved = true; break; }
                                        }
                                        if (isSecure && !isSaved) {
                                            window.pendingWifiSsid = model.ssid;
                                            window.pendingWifiId = model.id;
                                        } else {
                                            window.connectDevice("wifi", model.id, model.ssid, "");
                                        }
                                    } else {
                                        window.connectDevice("bt", model.id, model.mac, "");
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
