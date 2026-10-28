import QtQuick
import QtQuick.Shapes
import "shapes/IslandPathBuilder.js" as PathBuilder

Item {
    id: root

    property real pillWidth: parent ? parent.width : 0
    property real pillHeight: parent ? parent.height : 0
    property real earRadius: 14
    property real cornerRadius: 14

    property bool hasTopEar: true
    property bool hasBottomEar: true

    // Dynamically constrain radii if pillWidth is narrower than earRadius + cornerRadius
    readonly property real scaleFactor: (root.pillWidth > 0 && (root.earRadius + root.cornerRadius) > root.pillWidth)
        ? (root.pillWidth / (root.earRadius + root.cornerRadius))
        : 1.0

    readonly property real effectiveEar: root.earRadius * scaleFactor
    readonly property real effectiveCorner: Math.min(root.cornerRadius * scaleFactor, root.pillHeight > 0 ? root.pillHeight * 0.45 : root.cornerRadius)

    readonly property real topOffset: hasTopEar ? root.effectiveEar : 0
    readonly property real bottomOffset: hasBottomEar ? root.effectiveEar : 0

    property color fillColor: Qt.rgba(0.12, 0.12, 0.18, 0.75)
    property color strokeColor: Qt.rgba(1, 1, 1, 0.12)
    property real strokeWidth: 1.2

    property real overshootExtension: 0

    readonly property var paths: PathBuilder.buildSideIsland(
        root.pillWidth,
        root.pillHeight,
        root.effectiveEar,
        root.effectiveCorner,
        root.topOffset,
        root.overshootExtension
    )

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.left: parent ? parent.left : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.topMargin: -root.topOffset
    anchors.bottomMargin: -root.bottomOffset
    anchors.leftMargin: -root.overshootExtension
    anchors.rightMargin: 0

    z: -1

    // Fill Shape (closed polygon)
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4
        smooth: true
        visible: root.pillWidth > 0 && root.pillHeight > 0

        ShapePath {
            fillColor: root.fillColor
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg { path: root.paths.fill }
        }
    }

    // Border Stroke Shape (open path: outlines floating perimeter and ears only, not along bezel)
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4
        smooth: true
        visible: root.pillWidth > 0 && root.pillHeight > 0 && root.strokeWidth > 0 && root.strokeColor !== "transparent"

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.strokeColor
            strokeWidth: root.strokeWidth
            capStyle: ShapePath.RoundCap
            PathSvg { path: root.paths.stroke }
        }
    }
}
