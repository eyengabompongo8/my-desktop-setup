import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "floating"
import "floating/FloatingGeometry.js" as Geom

Scope {
    id: floatingScope

    property bool isOpen: false
    property string targetScreenName: ""
    property real anchorX: -1
    property real anchorY: -1
    property int activeIndex: 0
    property int openRevision: 0

    readonly property int tabCount: 3

    readonly property var resolvedScreen: {
        if (targetScreenName !== "") {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === targetScreenName) {
                    return Quickshell.screens[i];
                }
            }
        }
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            for (let j = 0; j < Quickshell.screens.length; j++) {
                if (Quickshell.screens[j].name === Hyprland.focusedMonitor.name) {
                    return Quickshell.screens[j];
                }
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    // =========================================================
    // --- IPC CONTROLS (SINGLETON ACROSS ALL SCREENS)
    // =========================================================
    IpcHandler {
        target: "floating"

        function setIndex(idx: string) {
            let newIdx = parseInt(idx);
            if (!isNaN(newIdx) && newIdx >= 0 && newIdx < floatingScope.tabCount) {
                floatingScope.activeIndex = newIdx;
            }
        }

        function toggleAt(screenName: string, cx: string, cy: string) {
            if (floatingScope.isOpen) {
                floatingScope.isOpen = false;
            } else {
                let px = parseFloat(cx);
                let py = parseFloat(cy);
                floatingScope.targetScreenName = screenName || "";
                floatingScope.anchorX = isNaN(px) ? -1 : px;
                floatingScope.anchorY = isNaN(py) ? -1 : py;
                floatingScope.openRevision++;
                floatingScope.isOpen = true;
            }
        }

        function openAt(screenName: string, cx: string, cy: string) {
            let px = parseFloat(cx);
            let py = parseFloat(cy);
            floatingScope.targetScreenName = screenName || "";
            floatingScope.anchorX = isNaN(px) ? -1 : px;
            floatingScope.anchorY = isNaN(py) ? -1 : py;
            floatingScope.openRevision++;
            floatingScope.isOpen = true;
        }

        function toggle() {
            if (floatingScope.isOpen) {
                floatingScope.isOpen = false;
            } else {
                floatingScope.targetScreenName = "";
                floatingScope.anchorX = -1;
                floatingScope.anchorY = -1;
                floatingScope.openRevision++;
                floatingScope.isOpen = true;
            }
        }

        function open(edge: string) {
            floatingScope.targetScreenName = "";
            floatingScope.anchorX = -1;
            floatingScope.anchorY = -1;
            floatingScope.openRevision++;
            floatingScope.isOpen = true;
        }

        function close() {
            floatingScope.isOpen = false;
        }

        function forceReload() {
            Quickshell.reload(true);
        }
    }

    PanelWindow {
        id: floatingWidget
        screen: floatingScope.resolvedScreen

        WlrLayershell.namespace: "qs-floating-overlay"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        visible: isSidebarVisible || animSidebarW > 1 || currentExtraWidth > 1
        focusable: isSidebarVisible

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Item {
            id: rootStage
            anchors.fill: parent
        }

        Item {
            id: focusTracker
            focus: true
        }

        // =========================================================
        // --- STATE LOGIC
        // =========================================================
        property bool isSidebarVisible: false
        property bool isExpanded: false
        property bool isDragging: false
        property bool disableAnim: false
        property int hoveredBars: 0
        property string activeEdge: "left"

        property int activeIndex: floatingScope.activeIndex
        onActiveIndexChanged: {
            if (floatingScope.activeIndex !== activeIndex) {
                floatingScope.activeIndex = activeIndex;
            }
        }

        Connections {
            target: floatingScope
            function onActiveIndexChanged() {
                if (floatingWidget.activeIndex !== floatingScope.activeIndex) {
                    floatingWidget.activeIndex = floatingScope.activeIndex;
                }
            }
            function onIsOpenChanged() {
                if (floatingScope.isOpen) {
                    floatingWidget.openAtAnchor(floatingScope.anchorX, floatingScope.anchorY);
                } else {
                    floatingWidget.isDragging = false;
                    floatingWidget.isExpanded = false;
                    floatingWidget.isSidebarVisible = false;
                }
            }
            function onOpenRevisionChanged() {
                if (floatingScope.isOpen) {
                    floatingWidget.openAtAnchor(floatingScope.anchorX, floatingScope.anchorY);
                }
            }
        }

        // =========================================================
        // --- MODULE CONFIGURATION
        // =========================================================
        property var tabModules: [
            "quickactions/DrawAction.qml",
            "quickactions/SystemUsage.qml",
            "quickactions/Timer.qml"
        ]

        property var tabMeta: [
            { icon: "\uF1FC", label: "Draw" },
            { icon: "\uF2DB", label: "System" },
            { icon: "\uF017", label: "Watch" }
        ]

        property int tabCount: Math.max(1, tabModules.length)

        property alias moduleRepeater: moduleHost.moduleRepeater
        property alias gridMouseArea: moduleHost.gridMouseArea

        Timer {
            id: hideTimer
            interval: 800
        }

        function kickTimer() {}

        function closePanel() {
            floatingScope.isOpen = false;
        }

        // =========================================================
        // --- UNIVERSAL SHORTCUT ROUTER
        // =========================================================
        function childIntercepts(sequenceStr) {
            if (!isExpanded) return false;
            if (typeof moduleRepeater !== "undefined" && activeIndex >= 0 && activeIndex < moduleRepeater.count) {
                let loader = moduleRepeater.itemAt(activeIndex);
                if (loader && loader.status === Loader.Ready && loader.item) {
                    if (loader.item.interceptedShortcuts !== undefined) {
                        return loader.item.interceptedShortcuts.includes(sequenceStr);
                    }
                }
            }
            return false;
        }

        // =========================================================
        // --- KEYBOARD SHORTCUTS
        // =========================================================
        Shortcut {
            enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Tab")
            sequence: "Tab"
            onActivated: floatingWidget.activeIndex = (floatingWidget.activeIndex + 1) % floatingWidget.tabCount
        }
        Shortcut {
            enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Shift+Tab")
            sequence: "Shift+Tab"
            onActivated: floatingWidget.activeIndex = (floatingWidget.activeIndex + (floatingWidget.tabCount - 1)) % floatingWidget.tabCount
        }
        Shortcut {
            enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Up")
            sequence: "Up"
            onActivated: floatingWidget.activeIndex = Math.max(0, floatingWidget.activeIndex - 1)
        }
        Shortcut {
            enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Down")
            sequence: "Down"
            onActivated: floatingWidget.activeIndex = Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + 1)
        }
        Shortcut {
            enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Escape")
            sequence: "Escape"
            onActivated: floatingScope.isOpen = false
        }

        // =========================================================
        // --- SCALER & THEMING
        // =========================================================
        Scaler {
            id: scaler
            currentWidth: floatingWidget.screen ? floatingWidget.screen.width : 1920
            currentHeight: floatingWidget.screen ? floatingWidget.screen.height : 1080
        }

        property real baseScale: scaler.baseScale
        function s(val) {
            let res = scaler.s(val);
            return isNaN(res) ? val : res;
        }

        MatugenColors { id: mocha }

        // =========================================================
        // --- DYNAMIC LAYOUT & DIMENSIONS
        // =========================================================
        property var currentLayoutTemplate: [{x: 0, y: 0, w: 1, h: 1}]

        property real h_in: s(32)
        property real h_ac: s(32)
        property real itemSpacing: s(8)
        property real buttonSize: s(28)
        property real controlAreaHeight: buttonSize
        property real barOffsetY: controlAreaHeight + s(14)

        function getTargetY(idx, activeIdx) {
            return Geom.getTargetY(idx, activeIdx, h_ac, h_in, itemSpacing);
        }

        property real baseSidebarH: {
            let count = floatingWidget.tabCount;
            let tabsH = count * floatingWidget.h_in;
            let tabsSpacing = Math.max(0, count - 1) * floatingWidget.itemSpacing;
            let controlSpacing = count > 0 ? floatingWidget.s(14) : 0;
            let margins = floatingWidget.s(18);
            return floatingWidget.controlAreaHeight + controlSpacing + tabsH + tabsSpacing + margins;
        }

        property real sidebarW: s(50)
        property real baseExpandedWidth: s(378)
        property real baseExpandedExtraLength: s(260)
        property real expandedPadding: s(15)
        property real targetExpandedExtraLength: baseExpandedExtraLength

        property real expandedWidth: baseExpandedWidth
        property real expandedExtraLength: baseExpandedExtraLength

        Behavior on expandedWidth {
            enabled: !floatingWidget.disableAnim
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on expandedExtraLength {
            enabled: !floatingWidget.disableAnim
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        property real expandProgress: isExpanded ? 1.0 : 0.0
        Behavior on expandProgress {
            enabled: !floatingWidget.disableAnim
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        property real animSidebarW: isSidebarVisible ? sidebarW : 0
        Behavior on animSidebarW {
            enabled: !floatingWidget.disableAnim
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        property real animSidebarH: isSidebarVisible ? baseSidebarH : 0
        Behavior on animSidebarH {
            enabled: !floatingWidget.disableAnim
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        property real currentExtraWidth: Math.max(0, (expandedWidth + expandedPadding) * expandProgress)
        property real currentExtraLength: Math.max(0, expandedExtraLength * expandProgress)

        readonly property real totalPanelW: Math.max(0, animSidebarW) + currentExtraWidth
        readonly property real totalPanelH: Math.max(0, animSidebarH) + currentExtraLength
        readonly property real targetPanelW: sidebarW + (isExpanded ? (expandedWidth + expandedPadding) : 0)
        readonly property real targetPanelH: baseSidebarH + (isExpanded ? targetExpandedExtraLength : 0)

        // =========================================================
        // --- FREE-FLOATING POSITIONING & CLAMPING
        // =========================================================
        readonly property real topClearance: s(56)
        readonly property real edgeMargin: s(14)

        property real panelX: 100
        property real panelY: 100
        property real dragOriginPanelX: 0
        property real dragOriginPanelY: 0

        function clampPanelPosition(xVal, yVal, wVal, hVal) {
            let screenW = floatingWidget.screen ? floatingWidget.screen.width : (floatingWidget.width > 0 ? floatingWidget.width : 1920);
            let screenH = floatingWidget.screen ? floatingWidget.screen.height : (floatingWidget.height > 0 ? floatingWidget.height : 1080);

            let minX = edgeMargin;
            let maxX = Math.max(minX, screenW - wVal - edgeMargin);
            let minY = topClearance;
            let maxY = Math.max(minY, screenH - hVal - edgeMargin);

            return {
                x: Math.max(minX, Math.min(maxX, xVal)),
                y: Math.max(minY, Math.min(maxY, yVal))
            };
        }

        function clampCurrentPosition() {
            if (!isSidebarVisible || isDragging) return;
            let clamped = clampPanelPosition(panelX, panelY, targetPanelW, targetPanelH);
            panelX = clamped.x;
            panelY = clamped.y;
        }

        function openAtAnchor(cx, cy) {
            let screenW = floatingWidget.screen ? floatingWidget.screen.width : (floatingWidget.width > 0 ? floatingWidget.width : 1920);
            let screenH = floatingWidget.screen ? floatingWidget.screen.height : (floatingWidget.height > 0 ? floatingWidget.height : 1080);

            let desiredW = sidebarW + expandedWidth + expandedPadding;
            let desiredH = baseSidebarH + targetExpandedExtraLength;

            let rawX = (cx >= 0) ? (cx - sidebarW / 2) : ((screenW - desiredW) / 2);
            let rawY = (cy >= 0) ? (cy - desiredH / 2) : ((screenH - desiredH) / 2);
            let clamped = clampPanelPosition(rawX, rawY, desiredW, desiredH);

            disableAnim = true;
            panelX = clamped.x;
            panelY = clamped.y;
            disableAnim = false;

            isSidebarVisible = true;
            isExpanded = true;
        }

        function beginDrag() {
            dragOriginPanelX = panelX;
            dragOriginPanelY = panelY;
            isDragging = true;
        }

        function updateDrag(gpStartX, gpStartY, gpMouseX, gpMouseY) {
            if (!isDragging) beginDrag();
            let nextX = dragOriginPanelX + (gpMouseX - gpStartX);
            let nextY = dragOriginPanelY + (gpMouseY - gpStartY);
            let clamped = clampPanelPosition(nextX, nextY, totalPanelW, totalPanelH);
            panelX = clamped.x;
            panelY = clamped.y;
        }

        function endDrag() {
            isDragging = false;
        }

        onTargetPanelWChanged: clampCurrentPosition()
        onTargetPanelHChanged: clampCurrentPosition()
        onWidthChanged: clampCurrentPosition()
        onHeightChanged: clampCurrentPosition()

        // =========================================================
        // --- WAYLAND INPUT MASK (NO EDGE HITBOXES)
        // =========================================================
        mask: Region {
            x: floatingWidget.isDragging ? 0 : (floatingWidget.isSidebarVisible ? Math.max(0, Math.floor(floatingWidget.panelX - floatingWidget.s(4))) : 0)
            y: floatingWidget.isDragging ? 0 : (floatingWidget.isSidebarVisible ? Math.max(0, Math.floor(floatingWidget.panelY - floatingWidget.s(4))) : 0)
            width: floatingWidget.isDragging ? floatingWidget.width : (floatingWidget.isSidebarVisible ? Math.ceil(floatingWidget.totalPanelW + floatingWidget.s(8)) : 0)
            height: floatingWidget.isDragging ? floatingWidget.height : (floatingWidget.isSidebarVisible ? Math.ceil(floatingWidget.totalPanelH + floatingWidget.s(8)) : 0)
        }

        // =========================================================
        // --- FLOATING PANEL CONTAINER
        // =========================================================
        Item {
            id: panelContainer

            x: floatingWidget.panelX
            y: floatingWidget.panelY
            width: floatingWidget.totalPanelW
            height: floatingWidget.totalPanelH

            Behavior on x {
                enabled: !floatingWidget.disableAnim && !floatingWidget.isDragging && floatingWidget.isSidebarVisible
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                enabled: !floatingWidget.disableAnim && !floatingWidget.isDragging && floatingWidget.isSidebarVisible
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            readonly property real revealProgress: Math.min(
                floatingWidget.animSidebarW / floatingWidget.s(24),
                floatingWidget.animSidebarH / floatingWidget.s(60)
            )
            opacity: Math.max(0, Math.min(1.0, revealProgress))
            scale: 0.94 + 0.06 * opacity
            transformOrigin: Item.Center
            visible: (floatingWidget.animSidebarW > 1 && floatingWidget.animSidebarH > 1) || floatingWidget.currentExtraWidth > 1

            HoverHandler {
                id: mainHoverTracker
            }

            Rectangle {
                id: panelBackground
                anchors.fill: parent
                radius: floatingWidget.s(14)
                color: Qt.alpha(mocha.base, 0.88)
                border.width: 1
                border.color: Qt.alpha(mocha.text, floatingWidget.isExpanded ? 0.14 : 0.10)
                z: -1

                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on border.color { ColorAnimation { duration: 160 } }
            }

            MouseArea {
                id: sidebarDragArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: floatingWidget.isSidebarVisible
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor

                property real startGlobalX: 0
                property real startGlobalY: 0

                onPressed: mouse => {
                    let gp = mapToItem(rootStage, mouse.x, mouse.y);
                    startGlobalX = gp.x;
                    startGlobalY = gp.y;
                    floatingWidget.beginDrag();
                }
                onPositionChanged: mouse => {
                    if (!pressed) return;
                    let gp = mapToItem(rootStage, mouse.x, mouse.y);
                    floatingWidget.updateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                }
                onReleased: floatingWidget.endDrag()
                onCanceled: floatingWidget.endDrag()
            }

            FloatingModuleHost {
                id: moduleHost
                floatingWidget: floatingWidget
                mocha: mocha
                hideTimer: hideTimer
                sidebarDragArea: sidebarDragArea
            }

            Item {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, floatingWidget.animSidebarW)
                height: Math.max(0, floatingWidget.animSidebarH)
                clip: !floatingWidget.isSidebarVisible || floatingWidget.animSidebarW < floatingWidget.sidebarW - 1 || floatingWidget.animSidebarH < floatingWidget.baseSidebarH - 1

                FloatingTabStrip {
                    id: tabStrip
                    floatingWidget: floatingWidget
                    mocha: mocha
                    mainHitArea: rootStage
                    hideTimer: hideTimer
                }
            }
        }
    }
}
