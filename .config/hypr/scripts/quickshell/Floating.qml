import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "floating"
import "floating/FloatingGeometry.js" as Geom

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: floatingWidget
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-floating-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore 
            color: "transparent"
            
            focusable: isSidebarVisible && (!isPinned || (typeof mainHoverTracker !== "undefined" && mainHoverTracker.hovered))

            // =========================================================
            // --- FULL SCREEN LAYOUT & TOPBAR CLEARANCE
            // =========================================================
            anchors {
                top: false; bottom: true; left: true; right: true
            }
            implicitHeight: floatingWidget.screen.height - 60

            // =========================================================
            // --- FOCUS TRACKING (FALLBACK CLOSER)
            // =========================================================
            Item {
                id: focusTracker
                focus: true
                onActiveFocusChanged: {
                    if (!activeFocus && !floatingWidget.isPinned) {
                        floatingWidget.isExpanded = false;
                        hideTimer.restart(); 
                    }
                }
            }

            // =========================================================
            // --- STATE LOGIC
            // =========================================================
            property bool isPinned: false 
            property bool useGraceTimer: false // Tracks if the 3s drag grace period is active
            property real edgeCharge: 0.0      // 0..1 visual dwell progress while holding an edge
            
            onIsPinnedChanged: {
                if (!isPinned) kickTimer();
            }

            property int hoveredBars: 0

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
                { icon: "\uF017", label: "Timer" }
            ]

            property int tabCount: Math.max(1, tabModules.length)

            property alias peekHideTimer: edgeTriggers.peekHideTimer
            property alias peekMouse: peekBar.peekMouse
            property alias moduleRepeater: moduleHost.moduleRepeater
            property alias gridMouseArea: moduleHost.gridMouseArea
            property alias pinMouse: tabStrip.pinMouse
            property alias expandMouse: tabStrip.expandMouse

            // =========================================================
            // --- IPC CONTROLS
            // =========================================================
            IpcHandler {
                target: "floating"

                function setIndex(idx: string) {
                    let newIdx = parseInt(idx);
                    if (!isNaN(newIdx) && newIdx >= 0 && newIdx < floatingWidget.tabCount) {
                        floatingWidget.activeIndex = newIdx;
                    }
                }

                function toggle() {
                    if (floatingWidget.isSidebarVisible) {
                        floatingWidget.isSidebarVisible = false;
                        floatingWidget.isExpanded = false;
                    } else {
                        floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.screen.height / 2);
                        floatingWidget.isExpanded = true;
                        floatingWidget.isPinned = true;
                    }
                }

                function open(edge: string) {
                    let targetEdge = (edge === "right" || edge === "bottom") ? edge : "left";
                    let pos = targetEdge === "bottom" ? (floatingWidget.screen.width / 2) : (floatingWidget.screen.height / 2);
                    floatingWidget.showSidebar(targetEdge, pos);
                    floatingWidget.isExpanded = true;
                }

                function peek(edge: string) {
                    let targetEdge = (edge === "right" || edge === "bottom") ? edge : "left";
                    let pos = targetEdge === "bottom" ? (floatingWidget.screen.width / 2) : (floatingWidget.screen.height / 2);
                    floatingWidget.showSidebar(targetEdge, pos);
                }

                function close() {
                    floatingWidget.isSidebarVisible = false;
                    floatingWidget.isExpanded = false;
                    floatingWidget.isPinned = false;
                    floatingWidget.isPeekVisible = false;
                }

                function forceReload() {
                    Quickshell.reload(true) 
                }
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
            // --- KEYBOARD SHORTCUTS & ACTIVITY TRACKER
            // =========================================================
            function kickTimer() {
                if (!isPinned) {
                    if ((typeof mainHoverTracker !== "undefined" && mainHoverTracker.hovered) ||
                        (typeof sidebarDragArea !== "undefined" && (sidebarDragArea.containsMouse || sidebarDragArea.pressed)) ||
                        (typeof gridMouseArea !== "undefined" && (gridMouseArea.containsMouse || gridMouseArea.pressed)) ||
                        (typeof peekMouse !== "undefined" && (peekMouse.containsMouse || peekMouse.pressed)) ||
                        (typeof pinMouse !== "undefined" && pinMouse.containsMouse) ||
                        (typeof expandMouse !== "undefined" && expandMouse.containsMouse) ||
                        floatingWidget.hoveredBars > 0) {
                        return;
                    }
                    hideTimer.restart();
                }
            }

            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Tab"); sequence: "Tab"; onActivated: { floatingWidget.activeIndex = (floatingWidget.activeIndex + 1) % floatingWidget.tabCount; floatingWidget.kickTimer(); } }
            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Shift+Tab"); sequence: "Shift+Tab"; onActivated: { floatingWidget.activeIndex = (floatingWidget.activeIndex + (floatingWidget.tabCount - 1)) % floatingWidget.tabCount; floatingWidget.kickTimer(); } }
            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Return"); sequence: "Return"; onActivated: { floatingWidget.isExpanded = !floatingWidget.isExpanded; floatingWidget.kickTimer(); } }
            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Enter"); sequence: "Enter"; onActivated: { floatingWidget.isExpanded = !floatingWidget.isExpanded; floatingWidget.kickTimer(); } }
            
            Shortcut { 
                enabled: floatingWidget.isSidebarVisible && floatingWidget.activeEdge === "bottom" && !floatingWidget.childIntercepts("Left")
                sequence: "Left"
                onActivated: { floatingWidget.activeIndex = Math.max(0, floatingWidget.activeIndex - 1); floatingWidget.kickTimer(); } 
            }
            Shortcut { 
                enabled: floatingWidget.isSidebarVisible && floatingWidget.activeEdge === "bottom" && !floatingWidget.childIntercepts("Right")
                sequence: "Right"
                onActivated: { floatingWidget.activeIndex = Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + 1); floatingWidget.kickTimer(); } 
            }
            Shortcut { 
                enabled: floatingWidget.isSidebarVisible && (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") && !floatingWidget.childIntercepts("Up")
                sequence: "Up"
                onActivated: { 
                    let step = floatingWidget.activeEdge === "right" ? 1 : -1;
                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step)); 
                    floatingWidget.kickTimer(); 
                } 
            }
            Shortcut { 
                enabled: floatingWidget.isSidebarVisible && (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") && !floatingWidget.childIntercepts("Down")
                sequence: "Down"
                onActivated: { 
                    let step = floatingWidget.activeEdge === "right" ? -1 : 1;
                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step)); 
                    floatingWidget.kickTimer(); 
                } 
            }

            Shortcut { 
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Escape")
                sequence: "Escape"
                onActivated: {
                    if (floatingWidget.isExpanded) {
                        floatingWidget.isExpanded = false;
                        floatingWidget.kickTimer();
                    } else if (!floatingWidget.isPinned) {
                        floatingWidget.isSidebarVisible = false;
                    }
                }
            }

            // =========================================================
            // --- SCALER & THEMING
            // =========================================================
            Scaler {
                id: scaler
                currentWidth: floatingWidget.screen.width
                currentHeight: floatingWidget.screen.height
            }

            property real baseScale: scaler.baseScale
            function s(val) { 
                let res = scaler.s(val); 
                return isNaN(res) ? val : res; 
            }

            MatugenColors { id: mocha }

            // =========================================================
            // --- DYNAMIC LAYOUT LOGIC
            // =========================================================
            property int activeIndex: 0 
            property bool isExpanded: false 

            property var currentLayoutTemplate: [{x: 0, y: 0, w: 1, h: 1}]

            function evaluateDrag(gpStartX, gpStartY, gpMouseX, gpMouseY) {
                let delta = 0;
                if (activeEdge === "left") delta = gpMouseX - gpStartX;
                else if (activeEdge === "right") delta = gpStartX - gpMouseX;
                else if (activeEdge === "bottom") delta = gpStartY - gpMouseY;

                if (delta > s(30) && !isExpanded) {
                    isExpanded = true;
                } else if (delta < -s(30) && (isExpanded || isSidebarVisible)) {
                    isExpanded = false;
                    if (!isPinned) {
                        isSidebarVisible = false;
                    }
                }
            }
            
            property real h_in: s(34)
            property real h_ac: s(34)
            property real itemSpacing: s(8)

            property real buttonSize: s(26)
            property real controlAreaHeight: buttonSize * 2 + s(8)

            property real barOffsetY: activeEdge === "left" ? (controlAreaHeight + s(14)) : 0

            function getTargetY(idx, activeIdx) {
                return Geom.getTargetY(idx, activeIdx, h_ac, h_in, itemSpacing);
            }

            // =========================================================
            // --- SYNCHRONIZED MORPH PROGRESS
            // =========================================================
            property real baseExpandedWidth: s(378)
            property real baseExpandedExtraLength: s(224)
            property real expandedPadding: s(15)
            
            property real targetExpandedExtraLength: baseExpandedExtraLength

            property real expandedWidth: baseExpandedWidth
            property real expandedExtraLength: baseExpandedExtraLength

            Behavior on expandedWidth {
                enabled: !floatingWidget.disableAnim
                SpringAnimation {
                    spring: 3.4
                    damping: 0.30
                    epsilon: 0.25
                }
            }
            Behavior on expandedExtraLength {
                enabled: !floatingWidget.disableAnim
                SpringAnimation {
                    spring: 3.6
                    damping: 0.32
                    epsilon: 0.25
                }
            }

            property real expandProgress: isExpanded ? 1.0 : 0.0
            Behavior on expandProgress { 
                enabled: !floatingWidget.disableAnim
                SpringAnimation {
                    spring: 3.6
                    damping: 0.32
                    epsilon: 0.005
                }
            }

            property real animSidebarW: isSidebarVisible ? sidebarW : 0
            Behavior on animSidebarW {
                enabled: !floatingWidget.disableAnim
                SpringAnimation {
                    spring: 3.6
                    damping: 0.32
                    epsilon: 0.25
                }
            }

            property real animSidebarH: isSidebarVisible ? baseSidebarH : 0
            Behavior on animSidebarH {
                enabled: !floatingWidget.disableAnim
                SpringAnimation {
                    spring: 3.4
                    damping: 0.30
                    epsilon: 0.25
                }
            }

            property real visibleProgress: isSidebarVisible ? 1.0 : 0.0
            Behavior on visibleProgress { 
                enabled: !floatingWidget.disableAnim
                SpringAnimation {
                    spring: 3.6
                    damping: 0.32
                    epsilon: 0.005
                }
            }

            property real currentExtraWidth: Math.max(0, (expandedWidth + expandedPadding) * expandProgress)
            property real currentExtraLength: Math.max(0, expandedExtraLength * expandProgress)
            
            property real totalSidebarWidth: animSidebarW + currentExtraWidth

            // =========================================================
            // --- PRECISE MATHEMATICAL WAYLAND INPUT MASK
            // =========================================================
            property var activeMaskAABB: Geom.computeActiveMaskAABB(
                floatingWidget.isSidebarVisible,
                sidebarContainer.x, sidebarContainer.y, sidebarContainer.width, sidebarContainer.height,
                floatingWidget.sidebarW, floatingWidget.currentExtraWidth,
                floatingWidget.baseSidebarH, floatingWidget.currentExtraLength,
                floatingWidget.s(18), floatingWidget.targetRotation
            )

            property var peekMaskAABB: Geom.computePeekMaskAABB(
                floatingWidget.isPeekVisible,
                peekBar.x, peekBar.y, peekBar.width, peekBar.height,
                floatingWidget.s(18), peekBar.rotation
            )

            mask: Region {
                Region { x: 0; y: 0; width: 4; height: floatingWidget.height }
                Region { x: floatingWidget.width - 4; y: 0; width: 4; height: floatingWidget.height }
                Region { x: 0; y: floatingWidget.height - 4; width: floatingWidget.width; height: 4 }

                Region {
                    x: floatingWidget.isPeekVisible ? floatingWidget.peekMaskAABB.x : 0
                    y: floatingWidget.isPeekVisible ? floatingWidget.peekMaskAABB.y : 0
                    width: floatingWidget.isPeekVisible ? floatingWidget.peekMaskAABB.width : 0
                    height: floatingWidget.isPeekVisible ? floatingWidget.peekMaskAABB.height : 0
                }

                Region {
                    x: floatingWidget.isSidebarVisible ? floatingWidget.activeMaskAABB.x : 0
                    y: floatingWidget.isSidebarVisible ? floatingWidget.activeMaskAABB.y : 0
                    width: floatingWidget.isSidebarVisible ? floatingWidget.activeMaskAABB.width : 0
                    height: floatingWidget.isSidebarVisible ? floatingWidget.activeMaskAABB.height : 0
                }
            }

            // =========================================================
            // --- CLAMPED CENTERING LOGIC
            // =========================================================
            function safeClamp(pos, size, margin) {
                return Geom.safeClamp(pos, size, margin);
            }

            property real targetEdgeMargin: {
                let length = baseSidebarH;
                if (isExpanded) {
                    length += targetExpandedExtraLength;
                }
                return (length / 2) + s(18);
            }

            property real clampedCenterX: safeClamp(currentPos, floatingWidget.width, targetEdgeMargin)
            property real clampedCenterY: safeClamp(currentPos, floatingWidget.height, targetEdgeMargin)

            // =========================================================
            // --- EDGE TRANSITION STATE MACHINE
            // =========================================================
            property string pendingEdge: ""
            property real pendingPos: 0
            property bool pendingWasExpanded: false
            property string pendingMode: "" 

            Timer {
                id: edgeTransitionTimer
                interval: 350
                onTriggered: {
                    floatingWidget.disableAnim = true;
                    floatingWidget.activeEdge = floatingWidget.pendingEdge;
                    floatingWidget.currentPos = floatingWidget.pendingPos;
                    teleportTimer.restart();
                }
            }

            Timer {
                id: teleportTimer
                interval: 32 
                onTriggered: {
                    floatingWidget.disableAnim = false;
                    if (floatingWidget.pendingMode === "sidebar") {
                        floatingWidget.isSidebarVisible = true;
                        floatingWidget.isExpanded = floatingWidget.pendingWasExpanded;
                        floatingWidget.isPeekVisible = false;
                        hideTimer.restart();
                    } else if (floatingWidget.pendingMode === "peek") {
                        floatingWidget.isPeekVisible = true;
                        floatingWidget.isSidebarVisible = false;
                        floatingWidget.isExpanded = false;
                    }
                    floatingWidget.pendingMode = "";
                }
            }

            // =========================================================
            // --- SLIDE-IN POPUP LOGIC & DYNAMIC HEIGHT SCALING
            // =========================================================
            property bool isSidebarVisible: false
            property bool isPeekVisible: false
            property bool disableAnim: false
            
            property string activeEdge: "left"
            property real currentPos: 0

            property real baseSidebarH: {
                let count = floatingWidget.tabCount;
                let tabsH = count * floatingWidget.h_in;
                let tabsSpacing = Math.max(0, count - 1) * floatingWidget.itemSpacing;
                
                let controlSpacing = count > 0 ? floatingWidget.s(14) : 0;
                let margins = floatingWidget.s(18); 
                
                return floatingWidget.controlAreaHeight + controlSpacing + tabsH + tabsSpacing + margins;
            }

            property real sidebarW: s(48)
            
            property real sidebarTargetX: {
                if (activeEdge === "left") return 0;
                if (activeEdge === "right") return floatingWidget.width - sidebarW;
                if (activeEdge === "bottom") return clampedCenterX - sidebarW / 2;
                return 0;
            }

            property real sidebarTargetY: {
                if (activeEdge === "left" || activeEdge === "right") return clampedCenterY - baseSidebarH / 2;
                if (activeEdge === "bottom") return floatingWidget.height - sidebarW / 2 - baseSidebarH / 2; 
                return 0;
            }

            property real targetRotation: {
                if (activeEdge === "left") return 0;
                if (activeEdge === "right") return 180;
                if (activeEdge === "bottom") return -90;
                return 0;
            }

            function showPeek(edge, pos) {
                if (isPinned || isSidebarVisible || pendingMode === "sidebar") return;

                if (activeEdge !== edge) {
                    if (isPeekVisible || edgeTransitionTimer.running) {
                        pendingEdge = edge;
                        pendingPos = pos;
                        pendingMode = "peek";
                        
                        if (!edgeTransitionTimer.running) {
                            isPeekVisible = false;
                            edgeTransitionTimer.restart();
                        }
                    } else {
                        disableAnim = true;
                        activeEdge = edge;
                        currentPos = pos;
                        pendingMode = "peek";
                        teleportTimer.restart();
                    }
                    return;
                } else {
                    if (edgeTransitionTimer.running) {
                        edgeTransitionTimer.stop();
                        pendingMode = "";
                    }
                }

                currentPos = pos;
                isPeekVisible = true;
                peekHideTimer.stop();
            }

            function showSidebar(edge, pos) {
                if (isPinned) return;

                if (activeEdge !== edge) {
                    if (isSidebarVisible || isExpanded || edgeTransitionTimer.running) {
                        pendingEdge = edge;
                        pendingPos = pos;
                        pendingMode = "sidebar";
                        
                        if (!edgeTransitionTimer.running) {
                            pendingWasExpanded = isExpanded;
                            isExpanded = false;
                            isSidebarVisible = false;
                            isPeekVisible = false;
                            edgeTransitionTimer.restart();
                        }
                    } else {
                        disableAnim = true;
                        activeEdge = edge;
                        currentPos = pos;
                        pendingMode = "sidebar";
                        pendingWasExpanded = false;
                        teleportTimer.restart(); 
                    }
                    return; 
                } else {
                    if (edgeTransitionTimer.running) {
                        edgeTransitionTimer.stop();
                        if (pendingMode === "sidebar") {
                            isExpanded = pendingWasExpanded;
                        }
                        pendingMode = "";
                    }
                }

                currentPos = pos;
                isSidebarVisible = true;
                isPeekVisible = false;
                hideTimer.restart();
            }

            Timer {
                id: hideTimer
                interval: floatingWidget.useGraceTimer ? 3000 : 800
                onTriggered: {
                    if (floatingWidget.isPinned) return;

                    if ((typeof sidebarDragArea !== "undefined" && sidebarDragArea.pressed) || 
                        (typeof peekMouse !== "undefined" && peekMouse.pressed) ||
                        (typeof gridMouseArea !== "undefined" && gridMouseArea.pressed)) {
                        hideTimer.restart();
                        return;
                    }

                    floatingWidget.isExpanded = false;
                    floatingWidget.isSidebarVisible = false;
                    floatingWidget.useGraceTimer = false;
                }
            }

            // =========================================================
            // --- EDGE TRIGGERS
            // =========================================================
            FloatingEdgeTriggers {
                id: edgeTriggers
                floatingWidget: floatingWidget
            }

            // =========================================================
            // --- FLOATING PEEK BAR (DRAG HANDLE / DYNAMIC ISLAND TAB)
            // =========================================================
            FloatingPeekBar {
                id: peekBar
                floatingWidget: floatingWidget
                mocha: mocha
                mainHitArea: edgeTriggers
                peekHideTimer: edgeTriggers.peekHideTimer
            }

            // =========================================================
            // --- SIDEBAR CONTAINER
            // =========================================================
            Item {
                id: sidebarContainer
                
                width: floatingWidget.sidebarW
                height: floatingWidget.baseSidebarH

                transformOrigin: Item.Center
                rotation: floatingWidget.targetRotation
                Behavior on rotation { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

                x: floatingWidget.sidebarTargetX
                y: floatingWidget.sidebarTargetY

                Behavior on x { enabled: !floatingWidget.disableAnim && floatingWidget.isSidebarVisible; SpringAnimation { spring: 3.6; damping: 0.34; epsilon: 0.25 } }
                Behavior on y { enabled: !floatingWidget.disableAnim && floatingWidget.isSidebarVisible; SpringAnimation { spring: 3.6; damping: 0.34; epsilon: 0.25 } }

                Item {
                    id: morphOrigin
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    
                    width: Math.max(0, floatingWidget.animSidebarW) + floatingWidget.currentExtraWidth
                    height: Math.max(0, floatingWidget.animSidebarH) + floatingWidget.currentExtraLength

                    readonly property real revealProgress: Math.min(
                        floatingWidget.animSidebarW / floatingWidget.s(24),
                        floatingWidget.animSidebarH / floatingWidget.s(60)
                    )
                    opacity: Math.max(0, Math.min(1.0, revealProgress))
                    scale: 0.94 + 0.06 * opacity
                    transformOrigin: Item.Left
                    visible: (floatingWidget.animSidebarW > 1 && floatingWidget.animSidebarH > 1) || floatingWidget.currentExtraWidth > 1

                    HoverHandler {
                        id: mainHoverTracker
                        onHoveredChanged: {
                            if (hovered) {
                                floatingWidget.useGraceTimer = false;
                                hideTimer.stop();
                            } else {
                                floatingWidget.kickTimer();
                            }
                        }
                    }

                    SideIslandBackground {
                        id: morphingBackground
                        overshootExtension: floatingWidget.s(40)
                        pillWidth: parent.width
                        pillHeight: parent.height
                        earRadius: floatingWidget.s(14)
                        cornerRadius: floatingWidget.s(16)
                        fillColor: Qt.rgba(mocha.base.r, mocha.base.g, mocha.base.b, 0.78)
                        strokeColor: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.14)
                        strokeWidth: floatingWidget.s(1.2)
                        Behavior on fillColor { ColorAnimation { duration: 200 } }
                        Behavior on strokeColor { ColorAnimation { duration: 200 } }
                    }

                    MouseArea {
                        id: sidebarDragArea
                        anchors.fill: parent
                        anchors.margins: floatingWidget.isExpanded ? -floatingWidget.s(60) : -floatingWidget.s(15) 
                        hoverEnabled: true
                        enabled: floatingWidget.isSidebarVisible 
                        
                        property real startGlobalX: 0
                        property real startGlobalY: 0

                        onEntered: hideTimer.stop()
                        onExited: { if (!pressed && !gridMouseArea.containsMouse) floatingWidget.kickTimer(); }
                        onPressed: mouse => { 
                            let gp = mapToItem(edgeTriggers, mouse.x, mouse.y);
                            startGlobalX = gp.x; 
                            startGlobalY = gp.y; 
                            floatingWidget.useGraceTimer = true;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            let gp = mapToItem(edgeTriggers, mouse.x, mouse.y);
                            floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                        }
                        onReleased: { if (!containsMouse) floatingWidget.kickTimer(); }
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
                            mainHitArea: edgeTriggers
                            hideTimer: hideTimer
                        }
                    }
                }
            }
        }
    }
}
