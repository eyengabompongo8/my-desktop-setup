import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import "./topbar"
import "./shapes"
import "./nba"

Scope {
    id: topBarScope

    property bool isBarHidden: false
    property bool forceUpdateShow: false
    property bool pendingReload: false

    signal rightPanelCommand(string cmd, string widget)
    signal cancelCenterCloseRequested()
    signal setWidgetHoveredRequested(bool hovered)

    function toggleNbaTicker() {
        Config.setNbaTickerEnabled(!Config.nbaTickerEnabled);
    }

    function setNbaTicker(enabled) {
        Config.setNbaTickerEnabled(Boolean(enabled));
    }

    TopBarState {
        id: sharedBarState
    }

    IpcHandler {
        target: "topbar"
        function forceReload() {
            Quickshell.reload(true)
        }
        function queueReload() {
            if (sharedBarState.activeWidget !== "settings") {
                Quickshell.reload(true)
            } else {
                topBarScope.pendingReload = true
            }
        }
        function toggleUpdate() {
            topBarScope.forceUpdateShow = !topBarScope.forceUpdateShow
        }
        function toggleBar() {
            topBarScope.isBarHidden = !topBarScope.isBarHidden;
        }
        function hideBar() {
            topBarScope.isBarHidden = true;
        }
        function showBar() {
            topBarScope.isBarHidden = false;
        }
        function toggleNbaTicker() {
            topBarScope.toggleNbaTicker();
        }
        function setNbaTicker(enabled: bool) {
            topBarScope.setNbaTicker(enabled);
        }
        function cancelCenterClose() {
            topBarScope.cancelCenterCloseRequested();
        }
        function setWidgetHovered(hovered: bool) {
            topBarScope.setWidgetHoveredRequested(hovered);
        }
        function handleActionLatest() {
            NotificationService.activateLatestNotification();
        }
        function invokeNotificationAction(uid: int, actionId: string) {
            NotificationService.invokeAction(uid, actionId);
        }
        function handleRightPanel(cmd: string, widget: string) {
            topBarScope.rightPanelCommand(cmd, widget);
        }
    }

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: barWindow
            property alias centerHoverCloseTimer: centerHoverCloseTimer
            readonly property bool nbaTickerEnabled: Config.nbaTickerEnabled

            // 0 = three separate pills, 1 = center pill expanded to meet left & right pills
            property real unifiedExpand: 0.0
            Component.onCompleted: {
                unifiedExpand = nbaTickerEnabled ? 1.0 : 0.0;
            }
            onNbaTickerEnabledChanged: {
                unifiedExpandAnim.stop();
                unifiedExpandAnim.to = nbaTickerEnabled ? 1.0 : 0.0;
                unifiedExpandAnim.start();
            }
            NumberAnimation {
                id: unifiedExpandAnim
                target: barWindow
                property: "unifiedExpand"
                duration: 280
                easing.type: Easing.OutCubic
            }
            readonly property bool unifiedSettled: nbaTickerEnabled && unifiedExpand >= 0.995

            function toggleNbaTicker() {
                topBarScope.toggleNbaTicker();
            }

            function setNbaTicker(enabled) {
                topBarScope.setNbaTicker(enabled);
            }

            Caching { id: paths }

            readonly property var barState: sharedBarState

            FullscreenTracker {
                id: fsTracker
                screen: barWindow.screen
            }

            // State bindings for top-level access
            readonly property string activeWidget: sharedBarState.activeWidget
            readonly property bool isSettingsOpen: activeWidget === "settings"
            readonly property bool showHelpIcon: sharedBarState.showHelpIcon
            readonly property bool isRecording: sharedBarState.isRecording
            property bool updateAvailable: false
            readonly property bool forceUpdateShow: topBarScope.forceUpdateShow
            property bool isUpdateVisible: updateAvailable || forceUpdateShow
            readonly property int workspaceCount: sharedBarState.workspaceCount
            readonly property bool hasHwFeatures: sharedBarState.hasHwFeatures
            readonly property bool hasHwBatteryThreshold: sharedBarState.hasHwBatteryThreshold
            readonly property bool hasHwTurbo: sharedBarState.hasHwTurbo
            readonly property bool isHwTurboOn: sharedBarState.isHwTurboOn
            readonly property bool isDesktop: sharedBarState.isDesktop
            readonly property string ethStatus: sharedBarState.ethStatus
            readonly property bool isStartupReady: sharedBarState.isStartupReady
            readonly property bool startupCascadeFinished: sharedBarState.startupCascadeFinished
            readonly property bool isDataReady: sharedBarState.isDataReady
            readonly property string timeStr: sharedBarState.timeStr
            readonly property string dateStr: sharedBarState.dateStr
            readonly property string weatherIcon: sharedBarState.weatherIcon
            readonly property string weatherTemp: sharedBarState.weatherTemp
            readonly property color weatherHex: sharedBarState.weatherHex
            readonly property string wifiStatus: sharedBarState.wifiStatus
            readonly property string wifiIcon: sharedBarState.wifiIcon
            readonly property string wifiSsid: sharedBarState.wifiSsid
            readonly property string btStatus: sharedBarState.btStatus
            readonly property string btIcon: sharedBarState.btIcon
            readonly property string btDevice: sharedBarState.btDevice
            readonly property string volPercent: sharedBarState.volPercent
            readonly property string volIcon: sharedBarState.volIcon
            readonly property bool isMuted: sharedBarState.isMuted
            readonly property string batPercent: sharedBarState.batPercent
            readonly property string batIcon: sharedBarState.batIcon
            readonly property string batStatus: sharedBarState.batStatus
            readonly property var workspacesModel: sharedBarState.workspacesModel
            readonly property var musicData: sharedBarState.musicData
            readonly property string displayTitle: sharedBarState.displayTitle
            readonly property string displayTime: sharedBarState.displayTime
            readonly property string displayArtUrl: sharedBarState.displayArtUrl
            readonly property bool isMediaActive: sharedBarState.isMediaActive
            readonly property bool isWifiOn: sharedBarState.isWifiOn
            readonly property bool isBtOn: sharedBarState.isBtOn
            readonly property bool showEthernet: sharedBarState.showEthernet
            readonly property bool isSoundActive: sharedBarState.isSoundActive
            readonly property color batDynamicColor: sharedBarState.batDynamicColor

            Connections {
                target: topBarScope
                function onCancelCenterCloseRequested() {
                    barWindow.centerHoverCloseTimer.stop();
                }
                function onSetWidgetHoveredRequested(hovered) {
                    if (hovered) {
                        barWindow.centerHoverCloseTimer.stop();
                    } else {
                        if (!barWindow.isCenterPillHovered && barWindow.activeCenterHoverWidget !== "") {
                            barWindow.centerHoverCloseTimer.restart();
                        }
                    }
                }
                function onRightPanelCommand(cmd, widget) {
                    if (cmd === "close" || widget === "") {
                        barWindow.rightPanelWidget = "";
                        return;
                    }
                    let isFocusedScreen = !Hyprland.focusedMonitor || !barWindow.screen || barWindow.screen.name === Hyprland.focusedMonitor.name;
                    if (!isFocusedScreen) return;
                    if (cmd === "toggle") {
                        if (barWindow.rightPanelWidget === widget) {
                            barWindow.rightPanelWidget = "";
                        } else {
                            barWindow.rightPanelWidget = widget;
                        }
                    } else if (cmd === "open") {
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
            readonly property bool isBarHidden: topBarScope.isBarHidden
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

                // Static full-width unified bar backdrop for NBA ticker mode (swaps in once pills have expanded to meet)
                Rectangle {
                    id: unifiedBarBg
                    z: 0
                    x: 0
                    y: 0
                    width: barWindow.width
                    height: rightBox.effectiveTopBarHeight
                    readonly property real earR: barWindow.s(14)
                    readonly property color fillCol: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
                    readonly property color lineCol: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                    color: fillCol
                    opacity: (barWindow.unifiedSettled && rightBox.showLayout && height > 1) ? 1.0 : 0.0
                    visible: opacity > 0.01 && height > 1
                    Behavior on color { ColorAnimation { duration: 200 } }

                    // Bottom hairline border (stops at nbaRightDropdownBg left edge to avoid any seam)
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.rightMargin: (nbaRightDropdownBg.visible && nbaRightDropdownBg.width > 2) ? nbaRightDropdownBg.width : 0
                        anchors.bottom: parent.bottom
                        height: 1
                        color: unifiedBarBg.lineCol
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    // Bottom-left concave ear
                    Shape {
                        x: 0
                        y: unifiedBarBg.height
                        width: unifiedBarBg.earR
                        height: unifiedBarBg.earR
                        layer.enabled: true
                        layer.samples: 4
                        smooth: true
                        ShapePath {
                            fillColor: unifiedBarBg.fillCol
                            strokeColor: "transparent"
                            strokeWidth: 0
                            PathSvg {
                                path: "M 0 0 L " + unifiedBarBg.earR + " 0 A " + unifiedBarBg.earR + " " + unifiedBarBg.earR + " 0 0 0 0 " + unifiedBarBg.earR + " Z"
                            }
                        }
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                            strokeWidth: 1.2
                            capStyle: ShapePath.RoundCap
                            PathSvg {
                                path: "M 0 " + unifiedBarBg.earR + " A " + unifiedBarBg.earR + " " + unifiedBarBg.earR + " 0 0 1 " + unifiedBarBg.earR + " 0"
                            }
                        }
                    }

                    // Bottom-right concave ear (hidden when right dropdown/toast is open)
                    Shape {
                        anchors.right: parent.right
                        y: unifiedBarBg.height
                        width: unifiedBarBg.earR
                        height: unifiedBarBg.earR
                        visible: !(nbaRightDropdownBg.visible && nbaRightDropdownBg.width > 2)
                        layer.enabled: true
                        layer.samples: 4
                        smooth: true
                        ShapePath {
                            fillColor: unifiedBarBg.fillCol
                            strokeColor: "transparent"
                            strokeWidth: 0
                            PathSvg {
                                path: "M 0 0 L " + unifiedBarBg.earR + " 0 L " + unifiedBarBg.earR + " " + unifiedBarBg.earR + " A " + unifiedBarBg.earR + " " + unifiedBarBg.earR + " 0 0 0 0 0 Z"
                            }
                        }
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                            strokeWidth: 1.2
                            capStyle: ShapePath.RoundCap
                            PathSvg {
                                path: "M 0 0 A " + unifiedBarBg.earR + " " + unifiedBarBg.earR + " 0 0 1 " + unifiedBarBg.earR + " " + unifiedBarBg.earR
                            }
                        }
                    }
                }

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
                    active: barWindow.nbaTickerEnabled && barWindow.unifiedExpand >= 0.95
                    visible: barWindow.nbaTickerEnabled && barWindow.unifiedExpand >= 0.95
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
                        : basePillWidth
                    property real effectiveTopBarWidth: targetTopBarWidth
                    Behavior on effectiveTopBarWidth {
                        NumberAnimation {
                            duration: 220
                            easing.type: Easing.OutCubic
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
                        fullWidthMode: false
                        opacity: barWindow.unifiedSettled ? 0.0 : 1.0
                        visible: opacity > 0.01
                        earRadius: barWindow.s(14)
                        bottomRadius: barWindow.s(14)
                        fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
                        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                        strokeWidth: 1.2
                        Behavior on fillColor { ColorAnimation { duration: 200 } }
                        Behavior on strokeColor { ColorAnimation { duration: 200 } }
                    }

                    // Dropdown/Toast backdrop when NBA unified bar is active
                    Rectangle {
                        id: nbaRightDropdownBg
                        z: -1
                        anchors.top: parent.top
                        anchors.topMargin: rightBox.effectiveTopBarHeight
                        anchors.right: parent.right
                        readonly property real earR: barWindow.s(14)
                        width: Math.max(barWindow.animPanelHeight > 2 ? rightBox.currentPanelW : 0, barWindow.animToastHeight > 2 ? rightBox.currentToastW : 0)
                        height: rightBox.currentPanelH + (barWindow.animPanelHeight > 2 ? rightBox.currentToastH : (barWindow.animToastHeight > 2 ? rightBox.currentToastH : 0))
                        bottomLeftRadius: earR
                        color: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.75)
                        opacity: (barWindow.nbaTickerEnabled && height > 2 && width > 2) ? 1.0 : 0.0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 200 } }

                        // Left hairline border
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: nbaRightDropdownBg.earR
                            width: 1
                            color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                        }

                        // Bottom hairline border
                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: nbaRightDropdownBg.earR
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                        }

                        // Top-left concave inner ear
                        Shape {
                            x: -nbaRightDropdownBg.earR
                            y: 0
                            width: nbaRightDropdownBg.earR
                            height: nbaRightDropdownBg.earR
                            layer.enabled: true
                            layer.samples: 4
                            smooth: true
                            ShapePath {
                                fillColor: nbaRightDropdownBg.color
                                strokeColor: "transparent"
                                strokeWidth: 0
                                PathSvg {
                                    path: "M 0 0 L " + nbaRightDropdownBg.earR + " 0 L " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR + " A " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR + " 0 0 0 0 0 Z"
                                }
                            }
                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                                strokeWidth: 1.2
                                capStyle: ShapePath.RoundCap
                                PathSvg {
                                    path: "M 0 0 A " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR + " 0 0 1 " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR
                                }
                            }
                        }

                        // Bottom-right concave outer ear
                        Shape {
                            anchors.right: parent.right
                            y: parent.height
                            width: nbaRightDropdownBg.earR
                            height: nbaRightDropdownBg.earR
                            layer.enabled: true
                            layer.samples: 4
                            smooth: true
                            ShapePath {
                                fillColor: nbaRightDropdownBg.color
                                strokeColor: "transparent"
                                strokeWidth: 0
                                PathSvg {
                                    path: "M 0 0 L " + nbaRightDropdownBg.earR + " 0 L " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR + " A " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR + " 0 0 0 0 0 Z"
                                }
                            }
                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
                                strokeWidth: 1.2
                                capStyle: ShapePath.RoundCap
                                PathSvg {
                                    path: "M 0 0 A " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR + " 0 0 1 " + nbaRightDropdownBg.earR + " " + nbaRightDropdownBg.earR
                                }
                            }
                        }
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
                        clip: barWindow.isRightPillHidden || !rightBox.showLayout
                        visible: rightBox.effectiveTopBarHeight > 1 && rightBox.effectiveTopBarWidth > 1

                        Item {
                            id: rightPillHoverRegion
                            anchors.top: parent.top
                            anchors.right: parent.right
                            width: rightBox.basePillWidth
                            height: barWindow.barHeight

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

                            RightStatusRow {
                                id: sysLayout
                                barWindow: barWindow
                                state: barState
                                rightBox: rightBox
                            }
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
}
