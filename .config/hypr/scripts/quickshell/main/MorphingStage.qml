import QtQuick
import QtQuick.Controls
import Quickshell
import "../"

Item {
    id: stage

    required property var masterWindow
    required property var paths

    property alias widgetStack: widgetStack
    property alias currentItem: widgetStack.currentItem

    x: masterWindow.animX
    y: masterWindow.animY
    width:  masterWindow.animW
    height: masterWindow.animH
    clip: true
    transformOrigin: Item.Center

    Behavior on x {
        enabled: !masterWindow.disableMorph
        SpringAnimation {
            spring: 3.5
            damping: 0.32
            epsilon: 0.25
        }
    }
    Behavior on y {
        enabled: !masterWindow.disableMorph
        SpringAnimation {
            spring: 3.5
            damping: 0.32
            epsilon: 0.25
        }
    }
    Behavior on width {
        enabled: !masterWindow.disableMorph
        SpringAnimation {
            spring: 3.4
            damping: 0.30
            epsilon: 0.25
        }
    }
    Behavior on height {
        enabled: !masterWindow.disableMorph
        SpringAnimation {
            spring: 3.6
            damping: 0.32
            epsilon: 0.25
        }
    }

    scale: masterWindow.isVisible ? 1.0 : 0.94
    Behavior on scale {
        NumberAnimation {
            duration: masterWindow.isVisible ? 240 : 120
            easing.type: masterWindow.isVisible ? Easing.OutBack : Easing.InCubic
            easing.overshoot: 1.12
        }
    }

    opacity: masterWindow.isVisible ? 1.0 : 0.0
    Behavior on opacity {
        NumberAnimation {
            duration: masterWindow.isVisible ? 140 : 90
            easing.type: masterWindow.isVisible ? Easing.OutCubic : Easing.InCubic
        }
    }

    MouseArea { anchors.fill: parent }

    HoverHandler {
        id: mainMorphHoverTracker
        onHoveredChanged: {
            if (hovered) {
                autoCloseGraceTimer.stop();
                Quickshell.execDetached(["quickshell", "-p", paths.shellQmlPath, "ipc", "call", "topbar", "setWidgetHovered", "true"]);
            } else {
                Quickshell.execDetached(["quickshell", "-p", paths.shellQmlPath, "ipc", "call", "topbar", "setWidgetHovered", "false"]);
                if (masterWindow.isVisible && (masterWindow.currentActive === "music" || masterWindow.currentActive === "calendar")) {
                    autoCloseGraceTimer.restart();
                }
            }
        }
    }

    Timer {
        id: autoCloseGraceTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (!mainMorphHoverTracker.hovered && masterWindow.isVisible && (masterWindow.currentActive === "music" || masterWindow.currentActive === "calendar")) {
                masterWindow.switchWidget("hidden", "");
            }
        }
    }

    Item {
        anchors.fill: parent

        StackView {
            id: widgetStack
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: {
                masterWindow.switchWidget("hidden", "");
                event.accepted = true;
            }

            Keys.onReleased: (event) => {
                if (masterWindow.currentActive === "windowswitcher") {
                    if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr || event.key === Qt.Key_Meta) {
                        masterWindow.switcherRelease();
                        event.accepted = true;
                    }
                }
            }

            onCurrentItemChanged: {
                if (currentItem) currentItem.forceActiveFocus();
            }

            replaceEnter: Transition {
                ParallelAnimation {
                    NumberAnimation {
                        property: "opacity"
                        from: 0.0; to: 1.0
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        property: "scale"
                        from: 0.94; to: 1.0
                        duration: 280
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.15
                    }
                }
            }

            replaceExit: Transition {
                ParallelAnimation {
                    NumberAnimation {
                        property: "opacity"
                        from: 1.0; to: 0.0
                        duration: masterWindow.morphDurationSwitch
                        easing.type: Easing.InQuint
                    }
                    NumberAnimation {
                        property: "scale"
                        from: 1.0; to: 0.98
                        duration: masterWindow.morphDurationSwitch
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }
}