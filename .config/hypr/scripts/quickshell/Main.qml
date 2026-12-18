import QtQuick
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "WindowRegistry.js" as Registry
import "main"
import "notifications" as Notifs

PanelWindow {
    id: masterWindow
    color: "transparent"

    Caching { id: paths }

    property alias widgetStack: morphStage.widgetStack
    property alias widgetCache: preloader.widgetCache

    property var mruAddresses: []
    Connections {
        target: Quickshell.Hyprland || null
        function onActiveToplevelChanged() {
            if (Quickshell.Hyprland && Quickshell.Hyprland.activeToplevel && Quickshell.Hyprland.activeToplevel.address) {
                let addr = Quickshell.Hyprland.activeToplevel.address.toString().replace(/^0x/i, "").toLowerCase();
                let newArr = [addr];
                for (let i = 0; i < masterWindow.mruAddresses.length; i++) {
                    if (masterWindow.mruAddresses[i] !== addr) {
                        newArr.push(masterWindow.mruAddresses[i]);
                    }
                }
                masterWindow.mruAddresses = newArr;
            }
        }
    }

    function switcherRelease() {
        if (masterWindow.currentActive !== "windowswitcher") return;
        let currentItem = widgetStack.currentItem;
        if (currentItem && typeof currentItem.activateSelected === "function") {
            currentItem.activateSelected();
        }
        switchWidget("hidden", "");
    }

    IpcHandler {
        target: "main"

        function forceReload() {
            Quickshell.reload(true)
        }

        function switcherCycle(dir: string) {
            if (masterWindow.currentActive !== "windowswitcher" || !masterWindow.isVisible) {
                switchWidget("windowswitcher", dir);
                let currentItem = widgetStack.currentItem;
                if (currentItem && typeof currentItem.openWithDirection === "function") {
                    currentItem.openWithDirection(dir);
                    if (currentItem.targetMasterWidth !== undefined) {
                        let dynW = Math.min(currentItem.targetMasterWidth, Math.max(200, masterWindow.width - 32));
                        masterWindow.animW = dynW;
                        masterWindow.targetW = dynW;
                        masterWindow.animX = Math.floor((masterWindow.width / 2) - (dynW / 2));
                    }
                    if (currentItem.targetMasterHeight !== undefined) {
                        let dynH = currentItem.targetMasterHeight;
                        masterWindow.animH = dynH;
                        masterWindow.targetH = dynH;
                        masterWindow.animY = Math.floor((masterWindow.height / 2) - (dynH / 2));
                    }
                }
            } else {
                let currentItem = widgetStack.currentItem;
                if (currentItem && typeof currentItem.cycleNext === "function") {
                    if (dir === "prev") currentItem.cyclePrev();
                    else currentItem.cycleNext();
                }
            }
        }

        function switcherRelease() {
            masterWindow.switcherRelease();
        }

        function handleCommand(cmd: string, targetWidget: string, arg: string) {
            cmd = cmd || "";
            targetWidget = targetWidget || "";
            arg = arg || "";

            // Guard: right-panel widgets are handled by TopBar, not Main (Step 7)
            let topbarWidgets = ["volume", "battery", "hardware", "notifications", "network"];
            if (topbarWidgets.indexOf(targetWidget) !== -1) {
                return;  // ignore — qs_manager.sh sends a parallel IPC call to topbar
            }

            let isClosing = (masterWindow.currentActive !== "hidden" && !masterWindow.isVisible);
            let effectivelyActive = isClosing ? "hidden" : masterWindow.currentActive;

            if (cmd === "close") {
                switchWidget("hidden", "");
            } else if (cmd === "toggle" || cmd === "open") {
                delayedClear.stop();

                if (targetWidget === effectivelyActive) {
                    let currentItem = widgetStack.currentItem;

                    if (arg !== "" && currentItem && currentItem.activeMode !== undefined && currentItem.activeMode !== arg) {
                        currentItem.activeMode = arg;
                    } else if (cmd === "toggle") {
                        switchWidget("hidden", "");
                    }
                } else if (getLayout(targetWidget)) {
                    switchWidget(targetWidget, arg);
                }
            } else if (getLayout(cmd)) {
                let legacyArg = targetWidget;
                delayedClear.stop();

                if (cmd === effectivelyActive) {
                    let currentItem = widgetStack.currentItem;
                    if (legacyArg !== "" && currentItem && currentItem.activeMode !== undefined && currentItem.activeMode !== legacyArg) {
                        currentItem.activeMode = legacyArg;
                    } else {
                        switchWidget("hidden", "");
                    }
                } else {
                    switchWidget(cmd, legacyArg);
                }
            }
        }
    }

    WlrLayershell.namespace: "qs-master"
    WlrLayershell.layer: WlrLayer.Overlay

    exclusionMode: ExclusionMode.Ignore
    focusable: true

    implicitWidth: masterWindow.screen.width
    implicitHeight: masterWindow.screen.height

    visible: isVisible

    mask: Region { item: topBarHole; intersection: Intersection.Xor }

    Item {
        id: topBarHole
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 60

        anchors.leftMargin: (masterWindow.currentActive !== "hidden" && masterWindow.animX < 10 && masterWindow.animY < height) ? masterWindow.animW : 0
        anchors.rightMargin: (masterWindow.currentActive !== "hidden" && (masterWindow.animX + masterWindow.animW) > (parent.width - 10) && masterWindow.animY < height) ? masterWindow.animW : 0

        Behavior on anchors.leftMargin {
            enabled: masterWindow.currentActive !== "hidden"
            NumberAnimation { duration: masterWindow.morphDuration; easing.type: Easing.OutCubic }
        }
        Behavior on anchors.rightMargin {
            enabled: masterWindow.currentActive !== "hidden"
            NumberAnimation { duration: masterWindow.morphDuration; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: masterWindow.isVisible
        onClicked: switchWidget("hidden", "")
    }

    WidgetPreloader {
        id: preloader
        masterWindow: masterWindow
    }

    property string currentActive: "hidden"

    onCurrentActiveChanged: {
        Quickshell.execDetached(["bash", "-c", "echo '" + currentActive + "' > " + paths.runDir + "/current_widget"]);
    }

    property bool isVisible: false
    property string activeArg: ""
    property bool disableMorph: false

    property int morphDuration: 150
    property int morphDurationSwitch: 120
    property int exitDuration: 90

    property real animW: 1
    property real animH: 1
    property real animX: 0
    property real animY: 0

    property real targetW: 1
    property real targetH: 1

    property real globalUiScale: 1.0

    onGlobalUiScaleChanged: { handleNativeScreenChange(); }

    Process {
        id: settingsReader
        command: ["bash", "-c", "cat ~/.config/hypr/settings.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0 && this.text.trim() !== "{}") {
                        let parsed = JSON.parse(this.text);
                        if (parsed.uiScale !== undefined && masterWindow.globalUiScale !== parsed.uiScale) {
                            masterWindow.globalUiScale = parsed.uiScale;
                        }
                    }
                } catch (e) {
                    console.log("Error parsing settings.json in main.qml:", e);
                }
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

    // =========================================================
    // --- LAYOUT CACHE
    // =========================================================
    property var    _layoutCache:    ({})
    property string _layoutCacheKey: ""

    function getLayout(name) {
        let key = name + "|" + masterWindow.width + "|" + masterWindow.height + "|" + masterWindow.globalUiScale;
        if (_layoutCacheKey === key) return _layoutCache[key];
        let result = Registry.getLayout(name, 0, 0, masterWindow.width, masterWindow.height, masterWindow.globalUiScale);
        _layoutCache = {};
        _layoutCache[key] = result;
        _layoutCacheKey = key;
        return result;
    }

    Connections {
        target: masterWindow
        function onWidthChanged()  { _layoutCacheKey = ""; handleNativeScreenChange(); }
        function onHeightChanged() { _layoutCacheKey = ""; handleNativeScreenChange(); }
    }

    function handleNativeScreenChange() {
        if (masterWindow.currentActive === "hidden") return;

        let t = getLayout(masterWindow.currentActive);
        if (!t) return;

        let currentItem = widgetStack.currentItem;
        if (currentItem) {
            if (currentItem.layoutWidth !== undefined) currentItem.layoutWidth = t.w;
            if (currentItem.layoutHeight !== undefined) currentItem.layoutHeight = t.h;
        }
        let finalW = (currentItem && currentItem.targetMasterWidth  !== undefined)
            ? Math.min(currentItem.targetMasterWidth, Math.max(200, masterWindow.width - 32))
            : t.w;
        let finalH = (currentItem && currentItem.targetMasterHeight !== undefined) ? currentItem.targetMasterHeight : t.h;
        let finalX = t.rx;
        if (currentItem && currentItem.targetMasterWidth !== undefined && finalW !== t.w) {
            finalX = Math.floor((masterWindow.width / 2) - (finalW / 2));
        }

        masterWindow.animX = finalX;
        masterWindow.animY = ((masterWindow.currentActive === "overview" || masterWindow.currentActive === "windowswitcher") && currentItem && currentItem.targetMasterHeight !== undefined) ? Math.floor((masterWindow.height / 2) - (finalH / 2)) : t.ry;
        masterWindow.animW = finalW;
        masterWindow.animH = finalH;
        masterWindow.targetW = finalW;
        masterWindow.targetH = finalH;
    }

    onIsVisibleChanged: {
        if (isVisible) widgetStack.forceActiveFocus();
    }

    MorphingStage {
        id: morphStage
        masterWindow: masterWindow
        paths: paths
    }

    // =========================================================
    // --- WIDGET SWITCHING
    // =========================================================
    function switchWidget(newWidget, arg) {
        delayedClear.stop();

        if (newWidget === "hidden") {
            if (currentActive !== "hidden") {
                masterWindow.morphDuration = masterWindow.exitDuration;
                masterWindow.disableMorph = true;
                masterWindow.isVisible = false;

                delayedClear.start();
            }
        } else {
            let isOverview = (newWidget === "overview");
            let isSwitcher = (newWidget === "windowswitcher");
            if (currentActive === "hidden" || !masterWindow.isVisible) {
                masterWindow.morphDuration = 320;
                masterWindow.disableMorph = isSwitcher;

                let t = getLayout(newWidget);
                if (isSwitcher) {
                    masterWindow.animX = t.rx;
                    masterWindow.animY = t.ry;
                    masterWindow.animW = t.w;
                    masterWindow.animH = t.h;
                } else {
                    // Start smaller from the center/top bar origin and spring expand into final dimensions
                    masterWindow.animX = t.rx + Math.floor(t.w * 0.05);
                    masterWindow.animY = t.ry + Math.floor(t.h * 0.05);
                    masterWindow.animW = Math.floor(t.w * 0.9);
                    masterWindow.animH = Math.floor(t.h * 0.9);
                }
                masterWindow.targetW = t.w;
                masterWindow.targetH = t.h;
            } else {
                masterWindow.morphDuration = masterWindow.morphDurationSwitch;
                masterWindow.disableMorph = isOverview || isSwitcher;
            }

            if (newWidget === "windowswitcher" || isOverview) {
                executeSwitch(newWidget, arg, true);
            } else {
                Qt.callLater(() => executeSwitch(newWidget, arg, false));
            }
        }
    }

    function executeSwitch(newWidget, arg, immediate) {
        masterWindow.currentActive = newWidget;
        masterWindow.activeArg = arg;

        let t = getLayout(newWidget);
        masterWindow.animX = t.rx;
        masterWindow.animY = t.ry;
        masterWindow.animW = t.w;
        masterWindow.animH = t.h;
        masterWindow.targetW = t.w;
        masterWindow.targetH = t.h;

        let props = {};
        props["notifModel"]   = masterWindow.notifModel;
        props["liveNotifs"]   = masterWindow.liveNotifs;
        props["layoutWidth"]  = t.w;
        props["layoutHeight"] = t.h;
        if (newWidget === "wallpaper") props["widgetArg"] = arg;

        let cached = widgetCache[newWidget];
        if (cached) {
            if (cached.notifModel   !== undefined) cached.notifModel   = masterWindow.notifModel;
            if (cached.liveNotifs   !== undefined) cached.liveNotifs   = masterWindow.liveNotifs;
            if (cached.layoutWidth  !== undefined) cached.layoutWidth  = t.w;
            if (cached.layoutHeight !== undefined) cached.layoutHeight = t.h;
            if (newWidget === "wallpaper" && cached.widgetArg !== undefined) cached.widgetArg = arg;
            if (arg !== "" && cached.activeMode !== undefined) cached.activeMode = arg;

            cached.visible = true;
            if (immediate) {
                widgetStack.replace(cached, {}, StackView.Immediate);
            } else {
                widgetStack.replace(cached, {});
            }
        } else {
            if (immediate) {
                widgetStack.replace(t.comp, props, StackView.Immediate);
            } else {
                widgetStack.replace(t.comp, props);
            }
        }

        let currentItem = widgetStack.currentItem;
        if (currentItem) {
            if (currentItem.targetMasterWidth !== undefined) {
                let dynW = Math.min(currentItem.targetMasterWidth, Math.max(200, masterWindow.width - 32));
                masterWindow.animW = dynW;
                masterWindow.targetW = dynW;
                masterWindow.animX = Math.floor((masterWindow.width / 2) - (dynW / 2));
            }
            if (currentItem.targetMasterHeight !== undefined) {
                let dynH = currentItem.targetMasterHeight;
                masterWindow.animH = dynH;
                masterWindow.targetH = dynH;
                if (newWidget === "overview" || newWidget === "windowswitcher") {
                    masterWindow.animY = Math.floor((masterWindow.height / 2) - (dynH / 2));
                }
            }
        }

        masterWindow.isVisible = true;
        if (newWidget !== "windowswitcher") {
            Quickshell.execDetached(["quickshell", "-p", paths.shellQmlPath, "ipc", "call", "topbar", "handleRightPanel", "close", ""]);
        }
    }

    Connections {
        target: widgetStack.currentItem
        ignoreUnknownSignals: true
        function onTargetMasterWidthChanged() {
            if (masterWindow.currentActive === "windowswitcher" && widgetStack.currentItem && widgetStack.currentItem.targetMasterWidth !== undefined) {
                let dynW = Math.min(widgetStack.currentItem.targetMasterWidth, Math.max(200, masterWindow.width - 32));
                masterWindow.animW = dynW;
                masterWindow.targetW = dynW;
                masterWindow.animX = Math.floor((masterWindow.width / 2) - (dynW / 2));
            }
        }
        function onTargetMasterHeightChanged() {
            if (masterWindow.currentActive === "windowswitcher" && widgetStack.currentItem && widgetStack.currentItem.targetMasterHeight !== undefined) {
                let dynH = widgetStack.currentItem.targetMasterHeight;
                masterWindow.animH = dynH;
                masterWindow.targetH = dynH;
                masterWindow.animY = Math.floor((masterWindow.height / 2) - (dynH / 2));
            }
        }
    }

    Timer {
        id: delayedClear
        interval: 100
        onTriggered: {
            masterWindow.currentActive = "hidden";
            widgetStack.clear();
            masterWindow.disableMorph = false;
        }
    }
}
