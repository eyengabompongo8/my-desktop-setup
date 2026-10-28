import QtQuick
import QtQuick.Shapes
import "shapes/IslandPathBuilder.js" as PathBuilder

Item {
    id: root

    property real pillWidth: parent ? parent.width : 0
    property real pillHeight: parent ? parent.height : 0
    property real earRadius: 14
    property real topRadius: 14

    property bool hasLeftEar: true
    property bool hasRightEar: true

    readonly property real leftOffset: hasLeftEar ? root.earRadius : 0
    readonly property real rightOffset: hasRightEar ? root.earRadius : 0

    property color fillColor: Qt.rgba(0.12, 0.12, 0.18, 0.75)
    property color strokeColor: Qt.rgba(1, 1, 1, 0.12)
    property real strokeWidth: 1.2

    property real overshootExtension: 0
    readonly property real bottomExtension: root.overshootExtension

    readonly property var paths: PathBuilder.buildBottomIsland(
        root.pillWidth,
        root.pillHeight,
        root.earRadius,
        root.topRadius,
        root.bottomExtension
    )

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.left: parent ? parent.left : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.leftMargin: -root.leftOffset
    anchors.rightMargin: -root.rightOffset
    anchors.bottomMargin: -root.bottomExtension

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

    // Border Stroke Shape (open path: outlines floating top perimeter and ears)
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
