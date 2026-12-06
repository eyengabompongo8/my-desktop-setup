import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "./lock"
import "./shapes"

ShellRoot {
    id: root

    readonly property alias lockSettings: _lockSettings
    readonly property alias lockUI: _lockUI
    readonly property alias pam: _pam

    // Session Settings
    QtObject {
        id: _lockSettings
        property bool hidePassword: true
        property int revealDuration: 300
    }

    // Shared state across all monitors
    QtObject {
        id: _lockUI
        property bool failed: false
        property bool authenticating: false
        property bool unlocked: false
        property string statusText: "Locked"
        property string pendingPowerAction: ""
        signal sleepAuthorized()
    }

    // Timer to safely decouple PAM execution from the main QML event loop
    Timer {
        id: pamActionTimer
        interval: 50
        onTriggered: _pam.start()
    }

    // System Authentication hook
    PamContext {
        id: _pam

        // Defer start until after component initialization to prevent memory segfaults
        Component.onCompleted: pamActionTimer.start()

        onCompleted: (result) => {
            _lockUI.authenticating = false;
            if (result === PamResult.Success) {
                let pending = _lockUI.pendingPowerAction;
                if (pending === "suspend" || pending === "hibernate") {
                    _lockUI.pendingPowerAction = "";
                    _lockUI.failed = false;
                    _lockUI.statusText = "Locked";
                    _lockUI.sleepAuthorized();
                    pamActionTimer.start();
                    Quickshell.execDetached([
                        "systemctl",
                        pending === "hibernate" ? "hibernate" : "suspend-then-hibernate",
                        "-i"
                    ]);
                } else {
                    _lockUI.unlocked = true;
                    _lockUI.statusText = "Unlocked";
                }
            } else {
                _lockUI.failed = true;
                _lockUI.statusText = "Access Denied";
                // Defer the restart to prevent a recursive crash loop
                pamActionTimer.start();
            }
        }
    }

    WlSessionLock {
        id: rootLock
        locked: true

        WlSessionLockSurface {
            id: surface
            color: "#0b0f12"

            Item {
                id: screenRoot
                anchors.fill: parent
                focus: true

                Scaler {
                    id: scaler
                    currentWidth: screenRoot.width > 0 ? screenRoot.width : Screen.width
                }
                readonly property real sc: scaler.baseScale

                // UI States
                property bool powerMenuOpen: false
                property bool inputActive: false
                property bool isPlayingIntro: true
                property real introState: isPlayingIntro ? 0.0 : 1.0
                property real desktopFade: 0.0
                property real bgBlur: 0.0
                Behavior on introState { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Keys.onPressed: (event) => {
                    if (screenRoot.isPlayingIntro || _lockUI.unlocked) return;
                    if (!screenRoot.inputActive) {
                        screenRoot.inputActive = true;
                    }
                    if (authView) authView.forceInputFocus();
                }

                // Intro fallback timer (guarantees interface is interactive even if an animation hangs)
                Timer {
                    id: introSafetyTimer
                    interval: 1500
                    running: screenRoot.isPlayingIntro
                    repeat: false
                    onTriggered: {
                        if (screenRoot.isPlayingIntro) {
                            screenRoot.isPlayingIntro = false;
                            screenRoot.desktopFade = 1.0;
                            screenRoot.bgBlur = 1.0;
                            introOverlay.visible = false;
                            if (authView) authView.resetInputAndFocus();
                        }
                    }
                }

                // Exit transition animation triggered on successful authentication
                SequentialAnimation {
                    id: unlockSequence

                    PauseAnimation { duration: 120 }

                    ParallelAnimation {
                        NumberAnimation {
                            target: surfaceContent
                            property: "opacity"
                            to: 0.0
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: surfaceContent
                            property: "scale"
                            to: 0.97
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: screenRoot
                            property: "desktopFade"
                            to: 0.0
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: screenRoot
                            property: "bgBlur"
                            to: 0.0
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                    }

                    ScriptAction {
                        script: {
                            if (rootLock.locked) {
                                let pending = _lockUI.pendingPowerAction;
                                _lockUI.pendingPowerAction = "";
                                rootLock.locked = false;
                                if (pending === "reboot") {
                                    Quickshell.execDetached(["hyprshutdown", "-t", "Restarting...", "--post-cmd", "reboot"]);
                                } else if (pending === "poweroff") {
                                    Quickshell.execDetached(["hyprshutdown", "-t", "Shutting down...", "--post-cmd", "shutdown -P 0"]);
                                }
                                Qt.quit();
                            }
                        }
                    }
                }

                Connections {
                    target: root.lockUI
                    function onUnlockedChanged() {
                        if (root.lockUI.unlocked) {
                            unlockSequence.restart();
                        }
                    }
                    function onSleepAuthorized() {
                        screenRoot.inputActive = false;
                        screenRoot.powerMenuOpen = false;
                        if (authView) authView.resetInputAndFocus();
                    }
                }

                Component.onCompleted: {
                    introOverlay.start();
                }

                LockState {
                    id: lockState
                }

                // 1. LIVING BACKGROUND (Remains visible throughout; smoothly blurs on intro, unblurs on exit)
                LockBackground {
                    id: lockBackground
                    sc: screenRoot.sc
                    staticWallpaperPath: lockState.staticWallpaperPath
                    inputActive: screenRoot.inputActive
                    introState: screenRoot.introState
                    bgBlur: screenRoot.bgBlur
                    desktopFade: screenRoot.desktopFade
                    failed: root.lockUI.failed
                }

                // 2. MAIN CONTENT LAYER (Contains interactive widgets; fades and scales during transitions)
                Item {
                    id: surfaceContent
                    anchors.fill: parent
                    opacity: screenRoot.introState
                    transformOrigin: Item.Center

                    // 2. MAIN CONTENT LAYER
                    MouseArea {
                        anchors.fill: parent
                        enabled: !screenRoot.isPlayingIntro && !_lockUI.unlocked
                        onClicked: {
                            if (screenRoot.powerMenuOpen) screenRoot.powerMenuOpen = false;
                            if (!screenRoot.inputActive) screenRoot.inputActive = true;
                            authView.forceInputFocus();
                        }
                    }

                    Item {
                        anchors.fill: parent
                        opacity: screenRoot.introState
                        transform: Translate { y: (30 * screenRoot.sc) * (1.0 - screenRoot.introState) }

                        LockIdleView {
                            sc: screenRoot.sc
                            inputActive: screenRoot.inputActive
                            isPlayingIntro: screenRoot.isPlayingIntro
                            introState: screenRoot.introState
                            musicData: lockState.musicData
                            isMediaActive: lockState.isMediaActive
                            onRequestMusicRefresh: lockState.refreshMusic()
                        }

                        LockAuthView {
                            id: authView
                            sc: screenRoot.sc
                            screenRoot: screenRoot
                            lockUI: root.lockUI
                            lockSettings: root.lockSettings
                            pam: root.pam
                            currentUser: lockState.currentUser
                            faceIconPath: lockState.faceIconPath
                        }
                    }

                    // 3. BOTTOM HARDWARE & SYSTEM PILLS
                    LockBottomBar {
                        sc: screenRoot.sc
                        introState: screenRoot.introState
                        isPlayingIntro: screenRoot.isPlayingIntro
                        lockState: lockState
                    }

                    // 4. POWER MENU
                    LockPowerMenu {
                        sc: screenRoot.sc
                        screenRoot: screenRoot
                        lockUI: root.lockUI
                        lockSettings: root.lockSettings
                        authView: authView
                    }
                }

                // 5. INTRO ANIMATION OVERLAY
                LockIntroOverlay {
                    id: introOverlay
                    sc: screenRoot.sc
                    screenRoot: screenRoot
                    authView: authView
                    onIntroFinished: {
                        screenRoot.isPlayingIntro = false;
                        screenRoot.desktopFade = 1.0;
                        screenRoot.bgBlur = 1.0;
                        if (authView) authView.resetInputAndFocus();
                    }
                }

                // 6. SCREEN CORNERS (ROUNDED OVERLAY)
                CornerOverlayItem {
                    z: 9999
                    screenWidth: screenRoot.width > 0 ? screenRoot.width : Screen.width
                    screenHeight: screenRoot.height > 0 ? screenRoot.height : Screen.height
                }
            }
        }
    }
}
