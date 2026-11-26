import QtQuick
import "../"

Item {
    id: expandedContainer

    required property var floatingWidget
    required property var mocha
    required property var hideTimer
    required property var sidebarDragArea

    property alias moduleRepeater: moduleRepeater
    property alias gridMouseArea: gridMouseArea

    x: floatingWidget.sidebarW
    y: 0
    height: parent.height
    width: floatingWidget.currentExtraWidth
    opacity: Math.max(0, Math.min(1.0, floatingWidget.expandProgress))
    scale: 0.94 + 0.06 * opacity
    transformOrigin: Item.Left
    clip: true

    // Subtle hairline divider between dock rail and expanded module
    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: Math.max(0, parent.height - floatingWidget.s(30))
        color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.12)
        visible: floatingWidget.expandProgress > 0.05
    }

    component EmptyBlock : Rectangle {
        radius: floatingWidget.s(12)
        color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.05)
        border.width: 1
        border.color: Qt.rgba(mocha.text.r, mocha.text.g, mocha.text.b, 0.08)
        clip: true
    }

    // =========================================================
    // --- ADAPTIVE INNER COUNTER-ROTATION FIX
    // =========================================================
    Item {
        anchors.fill: parent
        anchors.topMargin: floatingWidget.s(15)
        anchors.bottomMargin: floatingWidget.s(15)
        anchors.leftMargin: floatingWidget.s(15)
        anchors.rightMargin: floatingWidget.s(15)
        visible: floatingWidget.expandProgress > 0.01

        Item {
            anchors.centerIn: parent
            width: floatingWidget.activeEdge === "bottom" ? parent.height : parent.width
            height: floatingWidget.activeEdge === "bottom" ? parent.width : parent.height
            rotation: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : 0)

            property real sp: floatingWidget.s(10)
            property real cw: Math.max(0, width)
            property real ch: Math.max(0, height)

            Repeater {
                model: floatingWidget.currentLayoutTemplate
                delegate: EmptyBlock {
                    x: (modelData.x * parent.cw) + (modelData.x > 0 ? parent.sp / 2 : 0)
                    y: (modelData.y * parent.ch) + (modelData.y > 0 ? parent.sp / 2 : 0)
                    width: (modelData.w * parent.cw) - ((modelData.x > 0 ? parent.sp / 2 : 0) + ((modelData.x + modelData.w) < 0.99 ? parent.sp / 2 : 0))
                    height: (modelData.h * parent.ch) - ((modelData.y > 0 ? parent.sp / 2 : 0) + ((modelData.y + modelData.h) < 0.99 ? parent.sp / 2 : 0))
                }
            }
        }
    }

    Repeater {
        id: moduleRepeater
        model: floatingWidget.tabModules

        delegate: Loader {
            id: contentLoader
            z: 10
            anchors.fill: parent
            anchors.topMargin: floatingWidget.s(15)
            anchors.bottomMargin: floatingWidget.s(15)
            anchors.leftMargin: floatingWidget.s(15)
            anchors.rightMargin: floatingWidget.s(15)

            visible: index === floatingWidget.activeIndex && floatingWidget.expandProgress > 0.01
            source: "../" + modelData
            asynchronous: false

            property var scaleFunc: floatingWidget.s
            property var mochaColors: mocha
            property string activeEdge: floatingWidget.activeEdge

            property bool isCurrentTarget: index === floatingWidget.activeIndex
            property real modWidth: (status === Loader.Ready && item && item.preferredWidth !== undefined) ? item.preferredWidth : floatingWidget.baseExpandedWidth
            property real modExt: (status === Loader.Ready && item && item.preferredExtraLength !== undefined) ? item.preferredExtraLength : floatingWidget.baseExpandedExtraLength

            property var modLayout: {
                if (status === Loader.Ready && item && item.requestedLayoutTemplate !== undefined) {
                    let req = item.requestedLayoutTemplate;
                    if (typeof req === "number") {
                        if (req === 0) return [ {x:0, y:0, w:0.5, h:0.5}, {x:0.5, y:0, w:0.5, h:0.5}, {x:0, y:0.5, w:0.5, h:0.5}, {x:0.5, y:0.5, w:0.5, h:0.5} ];
                        else return [ {x:0, y:0, w:1, h:1} ];
                    }
                    return req;
                }
                return [ {x:0, y:0, w:1, h:1} ];
            }

            function updateSizes() {
                if (isCurrentTarget) {
                    floatingWidget.targetExpandedExtraLength = modExt;
                    floatingWidget.expandedWidth = modWidth;
                    floatingWidget.expandedExtraLength = modExt;
                    floatingWidget.currentLayoutTemplate = modLayout;
                }
            }

            onLoaded: updateSizes()
            onIsCurrentTargetChanged: updateSizes()
            onModWidthChanged: updateSizes()
            onModExtChanged: updateSizes()
            onModLayoutChanged: updateSizes()
            Component.onCompleted: updateSizes()
        }
    }

    MouseArea {
        id: gridMouseArea
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true

        onEntered: hideTimer.stop()
        onExited: { if (!sidebarDragArea.containsMouse) floatingWidget.kickTimer(); }
        onWheel: wheel => {
            let step = 0;
            if (wheel.angleDelta.y > 0) step = floatingWidget.activeEdge === "right" ? 1 : -1;
            else if (wheel.angleDelta.y < 0) step = floatingWidget.activeEdge === "right" ? -1 : 1;

            if (step !== 0) {
                floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step));
            }
        }
    }
}