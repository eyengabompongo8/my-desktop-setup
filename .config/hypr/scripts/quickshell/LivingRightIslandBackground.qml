import QtQuick
import QtQuick.Shapes
import "shapes/IslandPathBuilder.js" as PathBuilder

Item {
    id: root

    property real pillWidth: 350
    property real topBarHeight: 44
    property real widgetWidth: 450
    property real widgetHeight: 0
    property real toastWidth: 380
    property real toastHeight: 0
    property bool isOpen: false
    property bool fullWidthMode: false
    property real gap1Left: 0
    property real gap1Right: 0
    property real gap2Left: 0
    property real gap2Right: 0

    property real earRadius: 14
    property real bottomRadius: 14

    property color fillColor: Qt.rgba(0.12, 0.12, 0.18, 0.75)
    property color strokeColor: Qt.rgba(1, 1, 1, 0.12)
    property real strokeWidth: 1.2

    property real overshootExtension: 0
    readonly property real topExtension: root.overshootExtension
    readonly property real leftBezelExtension: root.fullWidthMode ? root.overshootExtension : 0
    readonly property real rightBezelExtension: root.overshootExtension

    // Geometry anchors
    readonly property real currentBoxW: parent ? parent.width : pillWidth
    readonly property real currentBoxH: parent ? parent.height : topBarHeight

    readonly property real xRight: currentBoxW
    readonly property real xPillLeft: Math.max(0, currentBoxW - pillWidth)
    readonly property real xWidgetLeft: Math.max(0, currentBoxW - widgetWidth)
    readonly property real xToastLeft: Math.max(0, currentBoxW - toastWidth)

    readonly property real yWidgetBottom: topBarHeight + widgetHeight
    readonly property real yToastBottom: yWidgetBottom + toastHeight

    // Continuous mode determination (with hysteresis during spring bounce)
    readonly property bool isStandalone: (topBarHeight <= 4) && (widgetHeight > 4)
    readonly property bool hasSteppedToastWide: !isStandalone && (widgetHeight > 4 && toastHeight > 4 && widgetWidth > (toastWidth + 10) && widgetWidth > (pillWidth + 4))
    readonly property bool hasSteppedToastNarrow: !isStandalone && (widgetHeight > 4 && toastHeight > 4 && widgetWidth > (toastWidth + 10) && !hasSteppedToastWide)
    readonly property bool isWider: !isStandalone && !hasSteppedToastWide && !hasSteppedToastNarrow && (widgetHeight > 4) && (widgetWidth >= (pillWidth - 1))
    readonly property bool isNarrower: !isStandalone && !hasSteppedToastWide && !hasSteppedToastNarrow && !isWider && (widgetHeight > 4)
    readonly property bool isCollapsed: !isStandalone && !hasSteppedToastWide && !hasSteppedToastNarrow && !isWider && !isNarrower

    readonly property var paths: PathBuilder.buildLivingRightIsland(root)

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.left: parent ? parent.left : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.leftMargin: -root.earRadius
    anchors.rightMargin: 0
    anchors.bottomMargin: -root.earRadius

    z: -1

    // Fill Shape (Closed Polygon)
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        smooth: true

        ShapePath {
            fillColor: root.fillColor
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg { path: root.paths.fill }
        }
    }

    // Border Stroke (Exposed Outer Perimeter Only)
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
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

