import QtQuick
import QtQuick.Shapes
import "shapes/IslandPathBuilder.js" as PathBuilder

Item {
    id: root

    property real pillWidth: parent ? parent.width : 0
    property real pillHeight: parent ? parent.height : 0
    property real earRadius: 14
    property real bottomRadius: 14

    property bool hasTopLeftEar: true
    property bool hasTopRightEar: true
    property bool hasBottomLeftEar: false
    property bool hasBottomRightEar: false

    property bool hasBottomLeftRadius: !hasBottomLeftEar
    property bool hasBottomRightRadius: !hasBottomRightEar

    // Aliases for convenience
    property alias hasLeftEar: root.hasTopLeftEar
    property alias hasRightEar: root.hasTopRightEar

    readonly property real leftOffset: hasTopLeftEar ? root.earRadius : 0
    readonly property real rightOffset: (hasTopRightEar && !hasBottomRightEar) ? root.earRadius : 0
    readonly property real bottomOffset: (hasBottomLeftEar || hasBottomRightEar) ? root.earRadius : 0

    property color fillColor: Qt.rgba(0.12, 0.12, 0.18, 0.75)
    property color strokeColor: Qt.rgba(1, 1, 1, 0.12)
    property real strokeWidth: 1.2

    property real overshootExtension: 0
    readonly property real topExtension: root.overshootExtension
    readonly property real leftBezelExtension: root.hasBottomLeftEar ? root.overshootExtension : 0
    readonly property real rightBezelExtension: root.hasBottomRightEar ? root.overshootExtension : 0

    readonly property var paths: PathBuilder.buildTopIsland(
        root.hasBottomLeftEar,
        root.hasBottomRightEar,
        root.pillWidth,
        root.pillHeight,
        root.earRadius,
        root.bottomRadius,
        root.topExtension,
        root.leftBezelExtension,
        root.rightBezelExtension
    )

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.left: parent ? parent.left : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.topMargin: -root.topExtension
    anchors.leftMargin: -(root.leftOffset + root.leftBezelExtension)
    anchors.rightMargin: -(root.rightOffset + root.rightBezelExtension)
    anchors.bottomMargin: -root.bottomOffset

    z: -1

    // Fill Shape (closed polygon)
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4
        smooth: true

        ShapePath {
            fillColor: root.fillColor
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg { path: root.paths.fill }
        }
    }

    // Border Stroke Shape (open path: outlines floating perimeter only)
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4
        smooth: true
        visible: root.strokeWidth > 0 && root.strokeColor !== "transparent"

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.strokeColor
            strokeWidth: root.strokeWidth
            capStyle: ShapePath.RoundCap
            PathSvg { path: root.paths.stroke }
        }
    }
}
