import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "osd"

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: osdWindow
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            focusable: false
            color: "transparent"
            mask: Region {}

            anchors {
                bottom: true
            }

            Scaler {
                id: scaler
                currentWidth: osdWindow.screen.width
                currentHeight: osdWindow.screen.height
            }

            property real baseScale: scaler.baseScale
            function s(val) {
                return scaler.s(val);
            }

            MatugenColors { id: mocha }

            OsdController {
                id: controller
            }

            property real pillHeight: s(44)
            implicitWidth: s(400)
            implicitHeight: pillHeight + s(24)

            // Center window at the bottom of the screen
            margins {
                bottom: 0
                left: Math.max(0, (osdWindow.screen.width - implicitWidth) / 2)
                right: Math.max(0, (osdWindow.screen.width - implicitWidth) / 2)
            }

            IpcHandler {
                target: "osd"

                function showVolume(val: string, muted: string) {
                    controller.showVolumeInternal(val, muted);
                }

                function showMic(val: string, muted: string) {
                    controller.showMicInternal(val, muted);
                }

                function showBrightness(val: string) {
                    controller.showBrightnessInternal(val);
                }

                function showKbdBacklight(val: string) {
                    controller.showKbdInternal(val);
                }

                function showCaps(state: string) {
                    controller.showCapsInternal(state);
                }

                function showNum(state: string) {
                    controller.showNumInternal(state);
                }

                function showCamera(state: string) {
                    controller.showCameraInternal(state);
                }

                function showProfile(profile: string) {
                    controller.showProfileInternal(profile);
                }

                function show(type: string, val: string, muted: string, text: string) {
                    if (type === "volume") controller.showVolumeInternal(val, muted);
                    else if (type === "mic") controller.showMicInternal(val, muted);
                    else if (type === "brightness") controller.showBrightnessInternal(val);
                    else if (type === "kbd") controller.showKbdInternal(val);
                    else if (type === "caps") controller.showCapsInternal(val);
                    else if (type === "num") controller.showNumInternal(val);
                    else if (type === "camera") controller.showCameraInternal(val);
                    else if (type === "power" || type === "profile") controller.showProfileInternal(val);
                }
            }

            OsdPill {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: osdWindow.s(10)
                anchors.horizontalCenter: parent.horizontalCenter
                controller: controller
                scaler: scaler
                mocha: mocha
            }
        }
    }
}
