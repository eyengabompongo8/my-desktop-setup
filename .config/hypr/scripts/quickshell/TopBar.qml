import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import "./topbar"
import "./shapes"
import "./nba"

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: barWindow
            property bool pendingReload: false
            property alias centerHoverCloseTimer: centerHoverCloseTimer
            readonly property bool nbaTickerEnabled: Config.nbaTickerEnabled

            function toggleNbaTicker() {
                Config.setNbaTickerEnabled(!Config.nbaTickerEnabled);
            }

            function setNbaTicker(enabled) {
                Config.setNbaTickerEnabled(Boolean(enabled));
            }

            Caching { id: paths }

            TopBarState {
                id: barState
            }

            FullscreenTracker {
                id: fsTracker
                screen: barWindow.screen
            }

            // State aliases for top-level access
            property alias activeWidget: barState.activeWidget
            readonly property bool isSettingsOpen: activeWidget === "settings"
            property alias showHelpIcon: barState.showHelpIcon
            property alias isRecording: barState.isRecording
            property bool updateAvailable: false
            property bool forceUpdateShow: false
            property bool isUpdateVisible: updateAvailable || forceUpdateShow
            property alias workspaceCount: barState.workspaceCount
            property alias hasHwFeatures: barState.hasHwFeatures
            property alias hasHwBatteryThreshold: barState.hasHwBatteryThreshold
            property alias hasHwTurbo: barState.hasHwTurbo
            property alias isHwTurboOn: barState.isHwTurboOn
            property alias isDesktop: barState.isDesktop
            property alias ethStatus: barState.ethStatus
            property alias isStartupReady: barState.isStartupReady
            property alias startupCascadeFinished: barState.startupCascadeFinished
            property alias isDataReady: barState.isDataReady
            property alias timeStr: barState.timeStr
            property alias dateStr: barState.dateStr
            property alias weatherIcon: barState.weatherIcon
            property alias weatherTemp: barState.weatherTemp
            property alias weatherHex: barState.weatherHex
            property alias wifiStatus: barState.wifiStatus
            property alias wifiIcon: barState.wifiIcon
            property alias wifiSsid: barState.wifiSsid
            property alias btStatus: barState.btStatus
            property alias btIcon: barState.btIcon
            property alias btDevice: barState.btDevice
            property alias volPercent: barState.volPercent
            property alias volIcon: barState.volIcon
            property alias isMuted: barState.isMuted
            property alias batPercent: barState.batPercent
            property alias batIcon: barState.batIcon
            property alias batStatus: barState.batStatus
            property alias workspacesModel: barState.workspacesModel
            property alias musicData: barState.musicData
            property alias displayTitle: barState.displayTitle
            property alias displayTime: barState.displayTime
            property alias displayArtUrl: barState.displayArtUrl
            property alias isMediaActive: barState.isMediaActive
            property alias isWifiOn: barState.isWifiOn
            property alias isBtOn: barState.isBtOn
            property alias showEthernet: barState.showEthernet
            property alias isSoundActive: barState.isSoundActive
            property alias batDynamicColor: barState.batDynamicColor

	    Component.onCompleted: {
                SysData.subscribe();
	    }

            Component.onDestruction: {
                SysData.unsubscribe();
            }	     	
        
            IpcHandler {
                target: "topbar"
                function forceReload() {
                    Quickshell.reload(true) 
                }
                function queueReload() {
                    if (!barWindow.isSettingsOpen) {
                        Quickshell.reload(true)
                    } else {
                        barWindow.pendingReload = true
                    }
                }
                function toggleUpdate() {
                    barWindow.forceUpdateShow = !barWindow.forceUpdateShow
                }
                function toggleBar() {
                    barWindow.isBarHidden = !barWindow.isBarHidden;
                }
                function hideBar() {
                    barWindow.isBarHidden = true;
                }
                function showBar() {
                    barWindow.isBarHidden = false;
                }
                function toggleNbaTicker() {
                    barWindow.toggleNbaTicker();
                }
                function setNbaTicker(enabled: bool) {
                    barWindow.setNbaTicker(enabled);
                }
                function cancelCenterClose() {
                    barWindow.centerHoverCloseTimer.stop();
                }
                function setWidgetHovered(hovered: bool) {
                    if (hovered) {
                        barWindow.centerHoverCloseTimer.stop();
                    } else {
                        if (!barWindow.isCenterPillHovered && barWindow.activeCenterHoverWidget !== "") {
                            barWindow.centerHoverCloseTimer.restart();
                        }
                    }
                }
                function handleActionLatest() {
                    NotificationService.activateLatestNotification();
                }
                function invokeNotificationAction(uid: int, actionId: string) {
                    NotificationService.invokeAction(uid, actionId);
                }
                function handleRightPanel(cmd: string, widget: string) {
                    if (cmd === "close" || widget === "") {
                        barWindow.rightPanelWidget = "";
                        return;
                    }
                    if (cmd === "toggle") {
                        if (barWindow.rightPanelWidget === widget) {
                            barWindow.rightPanelWidget = "";
                        } else {
                            barWindow.rightPanelWidget = widget;
                        }
                        return;
                    }
                    if (cmd === "open") {
                        barWindow.rightPanelWidget = widget;
                    }
                }
            }

            property string pendingCenterHover: ""
            property string activeCenterHoverWidget: ""

            readonly property bool isCenterPillHovered: typeof centerBox !== "undefined" && centerBox && centerBox.isPillHovered

            onIsCenterPillHoveredChanged: {
                if (!isCenterPillHovered) {
                    pendingCenterHover = "";
                    centerHoverOpenTimer.stop();
                    if (barWindow.activeCenterHoverWidget !== "") {
                        centerHoverCloseTimer.restart();
                    }
                }
            }

            Timer {
                id: centerHoverOpenTimer
                interval: 160
                repeat: false
                onTriggered: {
                    if (barWindow.pendingCenterHover !== "") {
                        barWindow.activeCenterHoverWidget = barWindow.pendingCenterHover;
                        Quickshell.execDetached(["quickshell", "-p", paths.shellQmlPath, "ipc", "call", "main", "handleCommand", "open", barWindow.pendingCenterHover, ""]);
                    }
                }
            }

            Timer {
                id: centerHoverCloseTimer
                interval: 500
                repeat: false
                onTriggered: {
                    if (!barWindow.isCenterPillHovered) {
                        barWindow.activeCenterHoverWidget = "";
                        Quickshell.execDetached(["quickshell", "-p", paths.shellQmlPath, "ipc", "call", "main", "handleCommand", "close", "", ""]);
                    }
                }
            }

            function handleCenterHover(wName, isHovered) {
                if (isHovered) {
                    centerHoverCloseTimer.stop();
                    if (barWindow.activeCenterHoverWidget !== wName) {
                        pendingCenterHover = wName;
                        centerHoverOpenTimer.restart();
                    }
                } else {
                    if (pendingCenterHover === wName) {
                        pendingCenterHover = "";
                        centerHoverOpenTimer.stop();
                    }
                    if (!barWindow.isCenterPillHovered) {
                        centerHoverCloseTimer.restart();
                    }
                }
            }

            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-topbar"
            WlrLayershell.layer: WlrLayer.Overlay

            focusable: barWindow.rightPanelWidget !== ""

            anchors {
                top: true
                left: true
                right: true
            }

            Scaler {
                id: scaler
                currentWidth: barWindow.width
            }

            property real baseScale: scaler.baseScale

            function s(val) { 
                return scaler.s(val); 
            }

            property int barHeight: s(44)
            property int bottomGap: s(4)

            // Standardized paddings
            readonly property real padSide: barWindow.s(8)
            readonly property real padTop: barWindow.s(6)
            readonly property real padBottom: barWindow.s(6)
            readonly property real itemGap: barWindow.s(6)

            property real toastDynamicHeight: 0
            property real toastDynamicWidth: barWindow.s(380)
            property real actionToastDynamicHeight: 0
            property real actionToastDynamicWidth: barWindow.s(380)

            readonly property real currentToastDynamicHeight: {
                let h = 0;
                if (hasActiveToast) h += (toastDynamicHeight > 0 ? toastDynamicHeight : barWindow.s(80));
                if (hasActiveActionToast) {
                    if (h > 0) h += rightBox.itemGap;
                    h += (actionToastDynamicHeight > 0 ? actionToastDynamicHeight : barWindow.s(80));
                }
                return h;
            }

            readonly property real currentToastDynamicWidth: {
                let w = barWindow.s(380);
                if (hasActiveToast && toastDynamicWidth > 0) w = Math.max(w, toastDynamicWidth);
                if (hasActiveActionToast && actionToastDynamicWidth > 0) w = Math.max(w, actionToastDynamicWidth);
                return w;
            }

            readonly property real targetToastHeight: hasAnyToast ? currentToastDynamicHeight : 0
            readonly property real targetToastWidth: hasAnyToast ? currentToastDynamicWidth : 0

            property real panelDynamicHeight: 0
            property real panelDynamicWidth: 0

            property bool appTrackerPreviewActive: false
            property real appTrackerPreviewX: 0
            property real appTrackerPreviewY: 0
            property real appTrackerPreviewW: 0
            property real appTrackerPreviewH: 0

            function getRightPanelTargetWidth(widget) {
                switch (widget) {
                    case "volume":              return barWindow.s(390);
                    case "battery":             return barWindow.s(480);
                    case "hardware":            return barWindow.s(420);
                    case "network":             return barWindow.s(400);
                    case "notifications":       return barWindow.s(400);
                    default:                    return 0;
                }
            }

            function getRightPanelTargetHeight(widget) {
                switch (widget) {
                    case "volume":              return barWindow.s(700);
                    case "battery":             return barWindow.s(760);
                    case "hardware": {
                        let count = (barWindow.hasHwBatteryThreshold ? 1 : 0) + (barWindow.hasHwTurbo ? 1 : 0);
                        if (count >= 2) return barWindow.s(275);
                        if (count === 1) return barWindow.s(205);
                        return barWindow.s(155);
                    }
                    case "network":             return barWindow.s(560);
                    case "notifications":       return barWindow.s(760);
                    default:                    return 0;
                }
            }

            readonly property real targetPanelHeight: rightPanelWidget !== "" ? (panelDynamicHeight > 0 ? panelDynamicHeight : getRightPanelTargetHeight(rightPanelWidget)) : 0
            readonly property real targetPanelWidth: rightPanelWidget !== "" ? (panelDynamicWidth > 0 ? panelDynamicWidth : getRightPanelTargetWidth(rightPanelWidget)) : 0

            // Smooth animated dimensions
            property real animPanelHeight: targetPanelHeight
            property real animPanelWidth: targetPanelWidth
            property real animToastHeight: targetToastHeight
            property real animToastWidth: targetToastWidth

            Behavior on animPanelHeight {
                SpringAnimation {
                    spring: 3.6
                    damping: 0.32
                    epsilon: 0.25
                }
            }
            Behavior on animPanelWidth {
                SpringAnimation {
                    spring: 3.4
                    damping: 0.30
                    epsilon: 0.25
                }
            }
            Behavior on animToastHeight {
                SpringAnimation {
                    spring: 4.0
                    damping: 0.34
                    epsilon: 0.25
                }
            }
            Behavior on animToastWidth {
                SpringAnimation {
                    spring: 3.6
                    damping: 0.32
                    epsilon: 0.25
                }
            }

            property string latchedWidgetSource: ""

            Shortcut {
                sequence: "Escape"
                enabled: barWindow.rightPanelWidget !== ""
                onActivated: barWindow.rightPanelWidget = ""
            }

            onRightPanelWidgetChanged: {
                if (rightPanelWidget === "notifications") {
                    NotificationService.isNotifWidgetOpen = true;
                    NotificationService.dismissAllToasts();
                } else {
                    NotificationService.isNotifWidgetOpen = false;
                }

                if (rightPanelWidget !== "") {
                    latchedWidgetSource = rightPanelWidget;
                    panelDynamicHeight = 0;
                    panelDynamicWidth = 0;
                    Quickshell.execDetached(["quickshell", "-p", paths.shellQmlPath, "ipc", "call", "main", "handleCommand", "close", "", ""]);
                }
            }

            implicitWidth: barWindow.screen.width
            implicitHeight: barWindow.screen.height

            margins { top: 0; bottom: 0; left: 0; right: 0 }
            
            readonly property bool isWindowFullscreen: fsTracker.isWindowFullscreen
            property bool isBarHidden: false
            readonly property bool isBarEffectiveFullscreen: isWindowFullscreen || isBarHidden

            onIsBarEffectiveFullscreenChanged: {
                isLeftRevealed = false;
                isCenterRevealed = false;
                isRightRevealed = false;
                pendingCenterHover = "";
                activeCenterHoverWidget = "";
                centerHoverOpenTimer.stop();
                centerHoverCloseTimer.stop();
                leftHideTimer.stop();
                centerHideTimer.stop();
                rightHideTimer.stop();
            }
            property bool isLeftRevealed: false
            property bool isCenterRevealed: false
            property bool isRightRevealed: false

            // --- Right Panel State ---
            property string rightPanelWidget: ""   // which right widget is open, or ""
            readonly property bool hasActiveToast: NotificationService.toasts.count > 0 && rightPanelWidget !== "notifications"
            readonly property bool hasActiveActionToast: NotificationService.actionToasts.count > 0
            readonly property bool hasAnyToast: hasActiveToast || hasActiveActionToast
            readonly property bool rightPanelOpen: rightPanelWidget !== "" || hasAnyToast

            readonly property bool isLeftWidgetOpen: isSettingsOpen || activeWidget === "guide" || activeWidget === "help" || activeWidget === "search"
            readonly property bool isCenterWidgetOpen: activeWidget === "music" || activeWidget === "calendar"
            readonly property bool isRightWidgetOpen: (rightPanelWidget !== "" || activeWidget === "monitors")

            readonly property bool isUnifiedRevealed: isLeftRevealed || isCenterRevealed || isRightRevealed || isLeftWidgetOpen || isCenterWidgetOpen || isRightWidgetOpen
            readonly property bool isRightPillRevealed: !isBarEffectiveFullscreen || (nbaTickerEnabled ? isUnifiedRevealed : (isRightRevealed || rightPanelWidget !== ""))
            readonly property bool isRightPillHidden: !isRightPillRevealed
            readonly property bool isStandaloneFullscreenToast: isBarEffectiveFullscreen && isRightPillHidden && (hasAnyToast || animToastHeight > 2)

            readonly property bool isLeftHidden: isBarEffectiveFullscreen && (nbaTickerEnabled ? !isUnifiedRevealed : (!isLeftRevealed && !isLeftWidgetOpen))
            readonly property bool isCenterHidden: isBarEffectiveFullscreen && (nbaTickerEnabled ? !isUnifiedRevealed : (!isCenterRevealed && !isCenterWidgetOpen))
            readonly property bool isRightHidden: isBarEffectiveFullscreen && (nbaTickerEnabled ? (!isUnifiedRevealed && !hasAnyToast && animToastHeight <= 2) : (!isRightRevealed && !isRightWidgetOpen && !hasAnyToast && animToastHeight <= 2))

            exclusionMode: isBarEffectiveFullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: isBarEffectiveFullscreen ? 0 : (barHeight + bottomGap)
            color: "transparent"

            mask: Region {
                // 1. Non-fullscreen: Top Bar horizontal strip
                Region {
                    x: 0; y: 0
                    width: !barWindow.isBarEffectiveFullscreen ? barWindow.width : 0
                    height: !barWindow.isBarEffectiveFullscreen ? (barWindow.barHeight + barWindow.s(16)) : 0
                }

                // 2. Non-fullscreen: Expanded right dynamic island area
                Region {
                    x: (!barWindow.isBarEffectiveFullscreen && (barWindow.rightPanelOpen || barWindow.animPanelHeight > 2 || barWindow.animToastHeight > 2) && typeof rightBox !== "undefined" && rightBox)
                        ? Math.max(0, barWindow.width - Math.max(rightBox.basePillWidth, Math.max(rightBox.currentPanelW, rightBox.currentToastW)) - barWindow.s(10)) : 0
                    y: 0
                    width: (!barWindow.isBarEffectiveFullscreen && (barWindow.rightPanelOpen || barWindow.animPanelHeight > 2 || barWindow.animToastHeight > 2) && typeof rightBox !== "undefined" && rightBox)
                        ? (Math.max(rightBox.basePillWidth, Math.max(rightBox.currentPanelW, rightBox.currentToastW)) + barWindow.s(20)) : 0
                    height: (!barWindow.isBarEffectiveFullscreen && (barWindow.rightPanelOpen || barWindow.animPanelHeight > 2 || barWindow.animToastHeight > 2) && typeof rightBox !== "undefined" && rightBox)
                        ? (rightBox.height + barWindow.s(10)) : 0
                }

                // 2b. Expanded Left Dynamic Island / App Tracker Preview Card area
                Region {
                    x: barWindow.appTrackerPreviewActive ? Math.max(0, barWindow.appTrackerPreviewX - barWindow.s(10)) : 0
                    y: 0
                    width: barWindow.appTrackerPreviewActive ? (barWindow.appTrackerPreviewW + barWindow.s(20)) : 0
                    height: barWindow.appTrackerPreviewActive ? (barWindow.appTrackerPreviewY + barWindow.appTrackerPreviewH + barWindow.s(10)) : 0
                }

                // 3. Fullscreen outside click catcher ONLY when an interactive panel widget is open
                Region {
                    x: 0; y: 0
                    width: barWindow.rightPanelWidget !== "" ? barWindow.width : 0
                    height: barWindow.rightPanelWidget !== "" ? barWindow.height : 0
                }

                // 4. Fullscreen trigger edges
                Region {
                    x: barWindow.isBarEffectiveFullscreen ? (barWindow.nbaTickerEnabled ? 0 : (typeof leftBox !== "undefined" && leftBox ? leftBox.x : 0)) : 0
                    y: 0
                    width: barWindow.isBarEffectiveFullscreen ? (barWindow.nbaTickerEnabled ? Math.floor(barWindow.width / 3) : (typeof leftBox !== "undefined" && leftBox ? leftBox.settledWidth : 0)) : 0
                    height: barWindow.isBarEffectiveFullscreen ? barWindow.s(6) : 0
                }
                Region {
                    x: barWindow.isBarEffectiveFullscreen ? (barWindow.nbaTickerEnabled ? Math.floor(barWindow.width / 3) : (typeof centerBox !== "undefined" && centerBox ? centerBox.x : 0)) : 0
                    y: 0
                    width: barWindow.isBarEffectiveFullscreen ? (barWindow.nbaTickerEnabled ? Math.floor(barWindow.width / 3) : (typeof centerBox !== "undefined" && centerBox ? centerBox.width : 0)) : 0
                    height: barWindow.isBarEffectiveFullscreen ? barWindow.s(6) : 0
                }
                Region {
                    x: barWindow.isBarEffectiveFullscreen ? (barWindow.nbaTickerEnabled ? Math.floor(barWindow.width * 2 / 3) : (typeof rightBox !== "undefined" && rightBox ? (barWindow.width - rightBox.basePillWidth) : 0)) : 0
                    y: 0
                    width: barWindow.isBarEffectiveFullscreen ? (barWindow.nbaTickerEnabled ? (barWindow.width - Math.floor(barWindow.width * 2 / 3)) : (typeof rightBox !== "undefined" && rightBox ? rightBox.basePillWidth : 0)) : 0
                    height: barWindow.isBarEffectiveFullscreen ? barWindow.s(6) : 0
                }

                // 5. Fullscreen revealed islands (Left & Center)
                Region {
                    x: (barWindow.isBarEffectiveFullscreen && (barWindow.isLeftRevealed || barWindow.isLeftWidgetOpen || (typeof leftBox !== "undefined" && leftBox && leftBox.animHeight > 1))) ? Math.max(0, leftBox.x - barWindow.s(10)) : 0
                    y: 0
                    width: (barWindow.isBarEffectiveFullscreen && (barWindow.isLeftRevealed || barWindow.isLeftWidgetOpen || (typeof leftBox !== "undefined" && leftBox && leftBox.animHeight > 1))) ? (leftBox.width + barWindow.s(20)) : 0
                    height: (barWindow.isBarEffectiveFullscreen && (barWindow.isLeftRevealed || barWindow.isLeftWidgetOpen || (typeof leftBox !== "undefined" && leftBox && leftBox.animHeight > 1))) ? (barWindow.barHeight + barWindow.s(16)) : 0
                }
                Region {
                    x: (barWindow.isBarEffectiveFullscreen && (barWindow.isCenterRevealed || barWindow.isCenterWidgetOpen || (typeof centerBox !== "undefined" && centerBox && centerBox.animHeight > 1))) ? Math.max(0, centerBox.x - barWindow.s(10)) : 0
                    y: 0
                    width: (barWindow.isBarEffectiveFullscreen && (barWindow.isCenterRevealed || barWindow.isCenterWidgetOpen || (typeof centerBox !== "undefined" && centerBox && centerBox.animHeight > 1))) ? (centerBox.width + barWindow.s(20)) : 0
                    height: (barWindow.isBarEffectiveFullscreen && (barWindow.isCenterRevealed || barWindow.isCenterWidgetOpen || (typeof centerBox !== "undefined" && centerBox && centerBox.animHeight > 1))) ? (barWindow.barHeight + barWindow.s(16)) : 0
                }

                // 6. Fullscreen revealed right island (when status pill / panel is revealed)
                Region {
                    x: (barWindow.isBarEffectiveFullscreen && (barWindow.isRightPillRevealed || (typeof rightBox !== "undefined" && rightBox && (rightBox.effectiveTopBarHeight > 1 || rightBox.effectiveTopBarWidth > 1)))) ? Math.max(0, rightBox.x - barWindow.s(10)) : 0
                    y: 0
                    width: (barWindow.isBarEffectiveFullscreen && (barWindow.isRightPillRevealed || (typeof rightBox !== "undefined" && rightBox && (rightBox.effectiveTopBarHeight > 1 || rightBox.effectiveTopBarWidth > 1)))) ? (rightBox.width + barWindow.s(20)) : 0
                    height: (barWindow.isBarEffectiveFullscreen && (barWindow.isRightPillRevealed || (typeof rightBox !== "undefined" && rightBox && (rightBox.effectiveTopBarHeight > 1 || rightBox.effectiveTopBarWidth > 1))))
                        ? (rightBox.height + barWindow.s(10))
                        : 0
                }

                // 7. Fullscreen standalone notification toast area ONLY
                Region {
                    x: (barWindow.isBarEffectiveFullscreen && barWindow.isStandaloneFullscreenToast) ? Math.max(0, rightBox.x - barWindow.s(10)) : 0
                    y: 0
                    width: (barWindow.isBarEffectiveFullscreen && barWindow.isStandaloneFullscreenToast) ? (rightBox.width + barWindow.s(20)) : 0
                    height: (barWindow.isBarEffectiveFullscreen && barWindow.isStandaloneFullscreenToast)
                        ? (barWindow.animToastHeight + rightBox.padTop + rightBox.padBottom + barWindow.s(10))
                        : 0
                }
            }



            property bool useLeftGraceTimer: false
            property bool useCenterGraceTimer: false
            property bool useRightGraceTimer: false

            function isLeftHovered() {
                return (typeof leftBox !== "undefined" && leftBox && leftBox.isContentHovered) ||
                       (!barWindow.isLeftRevealed && typeof leftEdgeTrigger !== "undefined" && leftEdgeTrigger.containsMouse) ||
                       barWindow.appTrackerPreviewActive;
            }

            function isCenterHovered() {
                return barWindow.isCenterPillHovered ||
                       (!barWindow.isCenterRevealed && typeof centerEdgeTrigger !== "undefined" && centerEdgeTrigger.containsMouse);
            }

            function isRightHovered() {
                return (typeof rightHoverTracker !== "undefined" && rightHoverTracker.hovered) ||
                       (!barWindow.isRightRevealed && typeof rightEdgeTrigger !== "undefined" && rightEdgeTrigger.containsMouse) ||
                       (typeof rightBoxDragArea !== "undefined" && rightBoxDragArea.pressed) ||
                       (barWindow.nbaTickerEnabled && typeof nbaTicker !== "undefined" && nbaTicker && nbaTicker.isHovered);
            }

            function kickLeftTimer() {
                if (isLeftHovered() && !barWindow.isBarEffectiveFullscreen) return;
                leftHideTimer.interval = barWindow.useLeftGraceTimer ? 3000 : 800;
                leftHideTimer.restart();
            }

            function kickCenterTimer() {
                if (isCenterHovered() && !barWindow.isBarEffectiveFullscreen) return;
                centerHideTimer.interval = barWindow.useCenterGraceTimer ? 3000 : 800;
                centerHideTimer.restart();
            }

            function kickRightTimer() {
                if (isRightHovered() && !barWindow.isBarEffectiveFullscreen) return;
                rightHideTimer.interval = barWindow.useRightGraceTimer ? 3000 : 800;
                rightHideTimer.restart();
            }

            onIsLeftWidgetOpenChanged: {
                if (!isLeftWidgetOpen) {
                    if (!isLeftHovered()) {
                        barWindow.isLeftRevealed = false;
                        barWindow.useLeftGraceTimer = false;
                    } else {
                        kickLeftTimer();
                    }
                }
            }

            onIsCenterWidgetOpenChanged: {
                if (!isCenterWidgetOpen) {
                    if (!isCenterHovered()) {
                        barWindow.isCenterRevealed = false;
                        barWindow.useCenterGraceTimer = false;
                    } else {
                        kickCenterTimer();
                    }
                }
            }

            onIsRightWidgetOpenChanged: {
                if (!isRightWidgetOpen) {
                    if (!isRightHovered()) {
                        barWindow.isRightRevealed = false;
                        barWindow.useRightGraceTimer = false;
                    } else {
                        kickRightTimer();
                    }
                }
            }

            function scheduleFullscreenHide() {
                barWindow.kickLeftTimer();
                barWindow.kickCenterTimer();
                barWindow.kickRightTimer();
                if (typeof leftBox !== "undefined" && leftBox && leftBox.appTracker) {
                    leftBox.appTracker.scheduleHidePreview();
                }
            }

            Connections {
                target: (typeof Hyprland !== "undefined") ? Hyprland : null

                function onActiveToplevelChanged() {
                    if (barWindow.isBarEffectiveFullscreen) {
                        barWindow.scheduleFullscreenHide();
                    }
                }
                function onFocusedWorkspaceChanged() {
                    if (barWindow.isBarEffectiveFullscreen) {
                        barWindow.scheduleFullscreenHide();
                    }
                }
                function onRawEvent(event) {
                    if (!event || !event.name) return;
                    let n = event.name;
                    if (n === "activewindow" || n === "activewindowv2" || n === "workspace") {
                        if (barWindow.isBarEffectiveFullscreen) {
                            barWindow.scheduleFullscreenHide();
                        }
                    }
                }
            }

            Timer { id: leftShowTimer; interval: 0; onTriggered: barWindow.isLeftRevealed = true }
            Timer { id: centerShowTimer; interval: 0; onTriggered: barWindow.isCenterRevealed = true }
            Timer { id: rightShowTimer; interval: 0; onTriggered: barWindow.isRightRevealed = true }

            Timer {
                id: leftHideTimer
                interval: barWindow.useLeftGraceTimer ? 3000 : 800
                onTriggered: {
                    if (barWindow.isLeftHovered() || barWindow.isLeftWidgetOpen) {
                        if (barWindow.isBarEffectiveFullscreen) {
                            leftHideTimer.interval = 400;
                            leftHideTimer.restart();
                        }
                        return;
                    }
                    barWindow.isLeftRevealed = false;
                    barWindow.useLeftGraceTimer = false;
                }
            }
            Timer {
                id: centerHideTimer
                interval: barWindow.useCenterGraceTimer ? 3000 : 800
                onTriggered: {
                    if (barWindow.isCenterHovered() || barWindow.isCenterWidgetOpen) {
                        if (barWindow.isBarEffectiveFullscreen) {
                            centerHideTimer.interval = 400;
                            centerHideTimer.restart();
                        }
                        return;
                    }
                    barWindow.isCenterRevealed = false;
                    barWindow.useCenterGraceTimer = false;
                }
            }
            Timer {
                id: rightHideTimer
                interval: barWindow.useRightGraceTimer ? 3000 : 800
                onTriggered: {
                    if (barWindow.isRightHovered() || barWindow.isRightWidgetOpen) {
                        if (barWindow.isBarEffectiveFullscreen) {
                            rightHideTimer.interval = 400;
                            rightHideTimer.restart();
                        }
                        return;
                    }
                    barWindow.isRightRevealed = false;
                    barWindow.useRightGraceTimer = false;
                }
            }

            MatugenColors {
                id: mocha
            }


            // Edge Triggers for Fullscreen Autohide (Top 6 pixels: full thirds in unified mode, or only under each pill in 3-pills mode)
            MouseArea {
                id: leftEdgeTrigger
                x: barWindow.nbaTickerEnabled ? 0 : leftBox.x
                y: 0
                width: barWindow.nbaTickerEnabled ? Math.floor(parent.width / 3) : leftBox.settledWidth
                height: barWindow.s(6)
                hoverEnabled: true
                z: 100
                enabled: barWindow.isBarEffectiveFullscreen
                onEntered: {
                    leftHideTimer.stop();
                    leftShowTimer.restart();
                }
                onExited: {
                    leftShowTimer.stop();
                    barWindow.kickLeftTimer();
                }
            }
            MouseArea {
                id: centerEdgeTrigger
                x: barWindow.nbaTickerEnabled ? Math.floor(parent.width / 3) : centerBox.x
                y: 0
                width: barWindow.nbaTickerEnabled ? Math.floor(parent.width / 3) : centerBox.width
                height: barWindow.s(6)
                hoverEnabled: true
                z: 100
                enabled: barWindow.isBarEffectiveFullscreen
                onEntered: {
                    centerHideTimer.stop();
                    centerShowTimer.restart();
                }
                onExited: {
                    centerShowTimer.stop();
                    barWindow.kickCenterTimer();
                }
            }
            MouseArea {
                id: rightEdgeTrigger
                x: barWindow.nbaTickerEnabled ? Math.floor(parent.width * 2 / 3) : (parent.width - rightBox.basePillWidth)
                y: 0
                width: barWindow.nbaTickerEnabled ? (parent.width - Math.floor(parent.width * 2 / 3)) : rightBox.basePillWidth
                height: barWindow.s(6)
                hoverEnabled: true
                z: 100
                enabled: barWindow.isBarEffectiveFullscreen
                onEntered: {
                    rightHideTimer.stop();
                    rightShowTimer.restart();
                }
                onExited: {
                    rightShowTimer.stop();
                    barWindow.kickRightTimer();
                }
            }

            Item {
                id: barContainer
                anchors.fill: parent

                // =============================================================
                // --- 1. LEFT DYNAMIC ISLAND (Tools & Workspaces Unified) ---
                // =============================================================
                LeftIsland {
                    id: leftBox
                    z: 2
                    barWindow: barWindow
                    state: barState
                    leftHideTimer: leftHideTimer
                    unifiedMode: barWindow.nbaTickerEnabled
                }

                // =============================================================
                // --- 2. MIDDLE DYNAMIC ISLAND (Media, Clock/Weather, Tray) ---
                // =============================================================
                CenterIsland {
                    id: centerBox
                    z: 2
                    barWindow: barWindow
                    state: barState
                    centerHideTimer: centerHideTimer
                    centerHoverCloseTimer: centerHoverCloseTimer
                    unifiedMode: barWindow.nbaTickerEnabled
                    leftBound: leftBox.x + (typeof leftBox.settledWidth !== "undefined" ? leftBox.settledWidth : leftBox.width)
                    rightBound: parent.width - rightBox.basePillWidth
                }

                // =============================================================
                // --- 2b. NBA NEWS TICKER (Dynamic Flex Space in Unified Bar) -
                // =============================================================
                NbaTicker {
                    id: nbaTicker
                    z: 2
                    barWindow: barWindow
                    active: barWindow.nbaTickerEnabled
                    isBarVisible: !barWindow.isRightPillHidden && rightBox.showLayout
                    speedPxPerSec: Config.nbaTickerSpeed
                    y: 0
                    height: barWindow.barHeight
                    x: centerBox.x + centerBox.width + barWindow.s(6)
                    width: Math.max(0, (barWindow.width - rightBox.basePillWidth - barWindow.s(6)) - x)
                }

                // =============================================================
                // --- 3. RIGHT DYNAMIC ISLAND (Status Indicators & Recording) ---
                // =============================================================
                Item {
                    id: rightBox
                    z: 1
                    property bool showLayout: false
                    anchors.right: parent.right
                    anchors.rightMargin: 0
                    y: 0

                    readonly property real padSide: barWindow.padSide
                    readonly property real padTop: barWindow.padTop
                    readonly property real padBottom: barWindow.padBottom
                    readonly property real itemGap: barWindow.itemGap
                    readonly property real basePillWidth: sysLayout.implicitWidth + barWindow.s(22)

                    property real effectiveTopBarHeight: (barWindow.isRightPillHidden || !showLayout) ? 0 : barWindow.barHeight
                    Behavior on effectiveTopBarHeight {
                        SpringAnimation {
                            spring: 3.6
                            damping: 0.32
                            epsilon: 0.25
                        }
                    }

                    readonly property real targetTopBarWidth: (barWindow.isRightPillHidden || !showLayout)
                        ? 0
                        : (barWindow.nbaTickerEnabled ? barWindow.width : basePillWidth)
                    property real effectiveTopBarWidth: targetTopBarWidth
                    Behavior on effectiveTopBarWidth {
                        SpringAnimation {
                            spring: 3.4
                            damping: 0.30
                            epsilon: 0.25
                        }
                    }

                    readonly property real currentPanelW: barWindow.animPanelWidth + 2 * padSide
                    readonly property real currentToastW: barWindow.animToastWidth + 2 * padSide
                    readonly property real islandTargetW: Math.max(effectiveTopBarWidth, Math.max(barWindow.animPanelHeight > 2 ? currentPanelW : 0, barWindow.animToastHeight > 2 ? currentToastW : 0))

                    readonly property real currentPanelH: barWindow.animPanelHeight > 2 ? (barWindow.animPanelHeight + padTop + padBottom) : 0
                    readonly property real currentToastH: barWindow.animToastHeight > 2 ? (barWindow.animToastHeight + (barWindow.animPanelHeight > 2 ? (itemGap + padBottom) : (padTop + padBottom))) : 0
                    readonly property real islandTargetH: rightBox.effectiveTopBarHeight + currentPanelH + (barWindow.animPanelHeight > 2 ? currentToastH : (barWindow.animToastHeight > 2 ? currentToastH : 0))

                    width: islandTargetW
                    height: islandTargetH

                    readonly property real rightIslandBottomY: islandTargetH + barWindow.s(6)

                    onRightIslandBottomYChanged: {
                        NotificationService.rightIslandBottomY = rightIslandBottomY;
                    }

                    property string pendingHoverWidget: ""

                    Timer {
                        id: hoverOpenTimer
                        interval: barWindow.rightPanelOpen ? 40 : 120
                        repeat: false
                        onTriggered: {
                            if (rightBox.pendingHoverWidget !== "") {
                                barWindow.rightPanelWidget = rightBox.pendingHoverWidget;
                            }
                        }
                    }

                    Timer {
                        id: hoverCloseTimer
                        interval: 250
                        repeat: false
                        onTriggered: {
                            if (!rightHoverTracker.hovered && !(typeof rightPanelContainer !== "undefined" && rightPanelContainer && rightPanelContainer.isPanelHovered)) {
                                barWindow.rightPanelWidget = "";
                            }
                        }
                    }

                    function handlePillHover(wName, isHovered) {
                        if (isHovered) {
                            hoverCloseTimer.stop();
                            pendingHoverWidget = wName;
                            hoverOpenTimer.restart();
                        } else {
                            if (pendingHoverWidget === wName) {
                                pendingHoverWidget = "";
                                hoverOpenTimer.stop();
                            }
                            if (barWindow.rightPanelOpen) {
                                hoverCloseTimer.restart();
                            }
                        }
                    }

                    HoverHandler {
                        id: rightHoverTracker
                        onHoveredChanged: {
                            if (hovered) {
                                hoverCloseTimer.stop();
                                barWindow.useRightGraceTimer = false;
                                rightHideTimer.stop();
                            } else {
                                if (barWindow.rightPanelOpen) {
                                    hoverCloseTimer.restart();
                                }
                                barWindow.kickRightTimer();
                            }
                        }
                    }

                    MouseArea {
                        id: rightBoxDragArea
                        anchors.fill: parent
                        anchors.margins: -barWindow.s(6)
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        z: -1
                        onEntered: {
                            hoverCloseTimer.stop();
                            barWindow.useRightGraceTimer = false;
                            rightHideTimer.stop();
                        }
                        onExited: {
                            if (barWindow.rightPanelOpen) {
                                hoverCloseTimer.restart();
                            }
                            barWindow.kickRightTimer();
                        }
                    }

                    // Single Continuous Living Dynamic Island Background
                    LivingRightIslandBackground {
                        overshootExtension: barWindow.s(40)
                        pillWidth: (rightBox.effectiveTopBarWidth > 1)
                            ? rightBox.effectiveTopBarWidth
                            : (barWindow.animPanelHeight > 2 ? (barWindow.animPanelWidth + 2 * rightBox.padSide) : (barWindow.animToastWidth + 2 * rightBox.padSide))
                        topBarHeight: rightBox.effectiveTopBarHeight
                        widgetWidth: (barWindow.animPanelHeight > 2)
                            ? (barWindow.animPanelWidth + 2 * rightBox.padSide)
                            : ((barWindow.animToastHeight > 2) ? (barWindow.animToastWidth + 2 * rightBox.padSide) : rightBox.basePillWidth)
                        widgetHeight: (barWindow.animPanelHeight > 2)
                            ? (barWindow.animPanelHeight + rightBox.padTop + rightBox.padBottom)
                            : ((barWindow.animToastHeight > 2) ? (barWindow.animToastHeight + rightBox.padTop + rightBox.padBottom) : 0)
                        toastWidth: (barWindow.animPanelHeight > 2 && barWindow.animToastHeight > 2)
                            ? (barWindow.animToastWidth + 2 * rightBox.padSide)
                            : 0
                        toastHeight: (barWindow.animPanelHeight > 2 && barWindow.animToastHeight > 2)
                            ? (barWindow.animToastHeight + rightBox.itemGap + rightBox.padBottom)
                            : 0
                        isOpen: barWindow.rightPanelOpen || barWindow.animPanelHeight > 2 || barWindow.animToastHeight > 2
                        fullWidthMode: barWindow.nbaTickerEnabled && rightBox.effectiveTopBarWidth >= (barWindow.width - barWindow.s(28))
                        opacity: 1.0
                        earRadius: barWindow.s(14)
                        bottomRadius: barWindow.s(14)
                        fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
                        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                        strokeWidth: 1.2
                        Behavior on fillColor { ColorAnimation { duration: 200 } }
                        Behavior on strokeColor { ColorAnimation { duration: 200 } }
                    }
                    
                    readonly property real rightProgress: Math.min(effectiveTopBarHeight / barWindow.s(30), effectiveTopBarWidth / barWindow.s(60))
                    opacity: showLayout ? Math.max(0, Math.min(1.0, (barWindow.animPanelHeight > 2 || barWindow.animToastHeight > 2) ? 1.0 : rightProgress)) : 0.0
                    scale: 0.94 + 0.06 * opacity
                    transformOrigin: Item.TopRight
                    visible: effectiveTopBarHeight > 1 || effectiveTopBarWidth > 1 || barWindow.animPanelHeight > 2 || barWindow.animToastHeight > 2
                    
                    Timer {
                        running: barWindow.isStartupReady
                        interval: 10
                        onTriggered: rightBox.showLayout = true
                    }

                    Item {
                        id: statusRowContainer
                        anchors.top: parent.top
                        anchors.right: parent.right
                        width: rightBox.effectiveTopBarWidth
                        height: rightBox.effectiveTopBarHeight
                        clip: true
                        visible: rightBox.effectiveTopBarHeight > 1 && rightBox.effectiveTopBarWidth > 1

                        RightStatusRow {
                            id: sysLayout
                            barWindow: barWindow
                            state: barState
                            rightBox: rightBox
                        }
                    }

                    // Dropdown Widget Loader inside the living dynamic island
                    RightPanelHost {
                        id: rightPanelContainer
                        barWindow: barWindow
                        rightBox: rightBox
                        hoverCloseTimer: hoverCloseTimer
                    }

                }

                // Dismiss panel when clicking outside
                MouseArea {
                    parent: barWindow.contentItem
                    anchors.fill: parent
                    z: -100
                    enabled: barWindow.rightPanelWidget !== ""
                    acceptedButtons: Qt.LeftButton
                    onClicked: mouse => {
                        let p = rightBox.mapFromItem(barWindow.contentItem, mouse.x, mouse.y);
                        let inTopBar = p.x >= 0 && p.x <= rightBox.width && p.y >= 0 && p.y <= barWindow.barHeight;
                        let panelW = Math.max(rightBox.currentPanelW, rightBox.currentToastW);
                        let inRightPanel = p.x >= (rightBox.width - panelW) && p.x <= rightBox.width && p.y >= 0 && p.y <= rightBox.height;
                        if (inTopBar || inRightPanel) {
                            return;
                        }
                        barWindow.rightPanelWidget = "";
                    }
                }
            }
        }
    }
}
