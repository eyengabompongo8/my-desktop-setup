import QtQuick
import Quickshell
import Quickshell.Wayland
import "shapes"

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: cornerOverlay
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-screen-corners"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Zero input interception: clicks pass through completely
            mask: Region {}

            CornerOverlayItem {
                screenWidth: cornerOverlay.screen.width
                screenHeight: cornerOverlay.screen.height
            }
        }
    }
}
