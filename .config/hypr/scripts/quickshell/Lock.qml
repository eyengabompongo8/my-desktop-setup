import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "./lock"
import "./shapes"

ShellRoot {
    id: root

    // Session Settings (Changed from Settings to QtObject to fix the Qt 6.11 initialization error)
    QtObject {
        id: lockSettings
        property bool hidePassword: true
        property int revealDuration: 300
    }

    // Shared state across all monitors
    QtObject {
        id: lockUI
        property bool failed: false
        property bool authenticating: false
        property string statusText: "Locked"
    }

    // Timer to safely decouple PAM execution from the main QML event loop
    Timer {
        id: pamActionTimer
        interval: 50
        onTriggered: pam.start()
    }

    // System Authentication hook
    PamContext {
        id: pam

        // Defer start until after component initialization to prevent memory segfaults
        Component.onCompleted: pamActionTimer.start()

        onCompleted: (result) => {
            lockUI.authenticating = false;
            if (result === PamResult.Success) {
                rootLock.locked = false;
                Qt.quit();
            } else {
                lockUI.failed = true;
                lockUI.statusText = "Access Denied";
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

            Item {
                id: screenRoot
                anchors.fill: parent

                Scaler {
                    id: scaler
                    currentWidth: screenRoot.width > 0 ? screenRoot.width : Screen.width
                }
                readonly property real sc: scaler.baseScale

                // UI States
                property real introState: 0.0
                property bool powerMenuOpen: false
                property bool inputActive: false
                property bool isPlayingIntro: true

                Component.onCompleted: {
                    introOverlay.start();
                }

                LockState {
                    id: lockState
                }

                // 1. LIVING BACKGROUND
                LockBackground {
                    sc: screenRoot.sc
                    staticWallpaperPath: lockState.staticWallpaperPath
                    inputActive: screenRoot.inputActive
                    introState: screenRoot.introState
                    failed: lockUI.failed
                }

                // 2. MAIN CONTENT LAYER
                MouseArea {
                    anchors.fill: parent
                    enabled: !screenRoot.isPlayingIntro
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
                        lockUI: lockUI
                        lockSettings: lockSettings
                        pam: pam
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
                    lockSettings: lockSettings
                    authView: authView
                }

                // 5. INTRO ANIMATION OVERLAY
                LockIntroOverlay {
                    id: introOverlay
                    sc: screenRoot.sc
                    screenRoot: screenRoot
                    authView: authView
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


