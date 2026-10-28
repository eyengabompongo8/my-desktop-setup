import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import "../"

Item {
    id: root
    anchors.fill: parent

    property real screenWidth: width
    property real screenHeight: height

    property bool cornersEnabled: true
    property real cornerRadius: 14
    property color cornerColor: "#000000"

    Scaler {
        id: scaler
        currentWidth: root.screenWidth
        currentHeight: root.screenHeight
    }

    readonly property real effectiveRadius: scaler.s(root.cornerRadius)

    visible: root.cornersEnabled && root.effectiveRadius > 0

    Process {
        id: settingsReader
        command: ["bash", "-c", "cat ~/.config/hypr/settings.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0 && this.text.trim() !== "{}") {
                        let parsed = JSON.parse(this.text);
                        if (parsed.screenCornersEnabled !== undefined) {
                            root.cornersEnabled = parsed.screenCornersEnabled;
                        }
                        if (parsed.screenCornerRadius !== undefined) {
                            root.cornerRadius = parsed.screenCornerRadius;
                        }
                        if (parsed.screenCornerColor !== undefined) {
                            root.cornerColor = parsed.screenCornerColor;
                        }
                    }
                } catch (e) {}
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

    component CornerPiece: Shape {
        id: piece
        property real radiusVal: root.effectiveRadius
        property color fillCol: root.cornerColor

        width: radiusVal
        height: radiusVal
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillColor: piece.fillCol
            strokeColor: "transparent"
            startX: 0
            startY: 0
            PathLine { x: piece.radiusVal; y: 0 }
            PathArc {
                x: 0
                y: piece.radiusVal
                radiusX: piece.radiusVal
                radiusY: piece.radiusVal
                direction: PathArc.Counterclockwise
            }
            PathLine { x: 0; y: 0 }
        }
    }

    CornerPiece {
        anchors.top: parent.top
        anchors.left: parent.left
        rotation: 0
    }

    CornerPiece {
        anchors.top: parent.top
        anchors.right: parent.right
        rotation: 90
    }

    CornerPiece {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        rotation: 180
    }

    CornerPiece {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        rotation: 270
    }
}
