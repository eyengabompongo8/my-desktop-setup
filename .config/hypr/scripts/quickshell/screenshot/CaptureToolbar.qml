import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: toolbar
    z: 30

    required property var rootWindow
    required property var theme
    required property var micModel

    function s(val) { return rootWindow.s(val); }

    // Animated Revealer for Fluid Transitions
    component AnimWrap: Item {
        property bool isShown: false
        property real contentWidth: 0
        property real rightPadding: s(3)
        property real targetWidth: contentWidth + rightPadding

        width: isShown ? targetWidth : 0
        height: parent.height
        opacity: isShown ? 1.0 : 0.0
        clip: true

        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutQuart } }
        Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutQuart } }

        default property alias content: internalWrapper.children
        Item {
            id: internalWrapper
            width: contentWidth
            height: parent.height
        }
    }

    // Reusable Toolbar Button (Matte Edition)
    component ToolbarBtn: Rectangle {
        id: tBtn
        property string iconTxt: ""
        property string label: ""
        property bool isDanger: false
        signal clicked()

        height: s(36)
        width: label !== "" ? (txt.implicitWidth + s(36)) : s(36)
        radius: s(18)

        color: tBtn.isDanger ? theme.red : (maBtn.containsMouse ? theme.surface1 : theme.surface0)
        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.centerIn: parent; spacing: s(6)
            Text {
                font.family: "SF Pro "
                text: tBtn.iconTxt
                color: tBtn.isDanger ? theme.crust : theme.text
                font.pixelSize: s(18)
            }
            Text {
                id: txt
                visible: tBtn.label !== ""
                font.family: "SF Pro Text"
                font.weight: Font.DemiBold
                text: tBtn.label
                color: tBtn.isDanger ? theme.crust : theme.text
                font.pixelSize: s(13)
            }
        }
        MouseArea {
            id: maBtn
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tBtn.clicked()
        }
    }

    // Fully expanded total height
    property real totalHeight: s(120)
    property bool fitsOutsideBottom: (rootWindow.selY + rootWindow.selH + totalHeight + s(15)) <= rootWindow.height

    visible: rootWindow.hasSelection && !rootWindow.isSelecting && !rootWindow.isScanningQr && !rootWindow.showQrPopup

    width: Math.max(toolbarRow.width + s(64), s(340))
    height: totalHeight

    x: Math.max(s(10), Math.min(parent.width - width - s(10), rootWindow.selX + (rootWindow.selW / 2) - (width / 2)))
    y: fitsOutsideBottom ? (rootWindow.selY + rootWindow.selH + s(15)) :
       ((rootWindow.selY - height - s(15)) >= 0 ? (rootWindow.selY - height - s(15)) : (rootWindow.height - height - s(15)))

    // The Smooth Translucent Matte Background
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(theme.base.r, theme.base.g, theme.base.b, 0.85)
        border.color: Qt.rgba(theme.text.r, theme.text.g, theme.text.b, 0.08)
        border.width: s(1)
        radius: s(24)
    }

    Rectangle {
        id: micDropdown
        visible: false
        width: s(280)
        height: micModel.count === 0 ? s(40) : Math.min(s(180), micModel.count * s(36))
        x: -s(140)
        y: toolbar.fitsOutsideBottom ? (toolbar.height + s(8)) : (-height - s(8))
        color: Qt.rgba(theme.base.r, theme.base.g, theme.base.b, 0.95)
        border.color: Qt.rgba(theme.text.r, theme.text.g, theme.text.b, 0.08)
        border.width: s(1)
        radius: s(12)
        z: 50

        Text {
            visible: micModel.count === 0
            anchors.centerIn: parent
            text: "No Microphones (Install pulseaudio)"
            color: theme.subtext0
            font.pixelSize: s(12)
        }

        ListView {
            visible: micModel.count > 0
            anchors.fill: parent; anchors.margins: s(4)
            model: micModel
            clip: true
            delegate: Rectangle {
                width: ListView.view.width; height: s(32); radius: s(6)
                color: maList.containsMouse ? theme.surface0 : "transparent"
                RowLayout {
                    anchors.fill: parent; anchors.margins: s(6)
                    Text { text: model.devDesc; color: rootWindow.micDevice === model.devName ? theme.mauve : theme.text; font.pixelSize: s(12); elide: Text.ElideRight; Layout.fillWidth: true }
                }
                MouseArea {
                    id: maList; anchors.fill: parent; hoverEnabled: true
                    onClicked: { rootWindow.micDevice = model.devName; rootWindow.saveAudioPrefs(); micDropdown.visible = false }
                }
            }
        }
    }

    // Top Content: The Action Tools
    Row {
        id: toolbarRow
        anchors.top: parent.top
        anchors.topMargin: s(12)
        anchors.horizontalCenter: parent.horizontalCenter
        height: rootWindow.s(36)
        spacing: 0

        // Tab Switcher with Morphing Animation (Stretchy Mauve Pill)
        Item {
            width: s(110) + s(3); height: parent.height

            Rectangle {
                width: s(110); height: s(36); radius: s(18)
                color: theme.surface0

                Rectangle {
                    id: activeHighlight
                    y: s(2)
                    height: parent.height - s(4)
                    radius: s(16)
                    color: theme.mauve
                    z: 0

                    property bool curVideoMode: rootWindow.isVideoMode
                    onCurVideoModeChanged: {
                        if (curVideoMode) {
                            rightAnim.duration = 200; leftAnim.duration = 350;
                        } else {
                            leftAnim.duration = 200; rightAnim.duration = 350;
                        }
                    }

                    property real targetLeft: curVideoMode ? (parent.width / 2) : s(2)
                    property real targetRight: targetLeft + (parent.width / 2) - s(2)

                    property real actualLeft: targetLeft
                    property real actualRight: targetRight

                    Behavior on actualLeft { NumberAnimation { id: leftAnim; duration: 250; easing.type: Easing.OutExpo } }
                    Behavior on actualRight { NumberAnimation { id: rightAnim; duration: 250; easing.type: Easing.OutExpo } }

                    x: actualLeft
                    width: actualRight - actualLeft
                }

                Row {
                    anchors.fill: parent
                    z: 1
                    Item {
                        width: parent.width / 2; height: parent.height
                        Text { anchors.centerIn: parent; font.family: "SF Pro "; text: "󰄄"; color: !rootWindow.isVideoMode ? theme.crust : theme.text; font.pixelSize: s(16) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rootWindow.isVideoMode = false }
                    }
                    Item {
                        width: parent.width / 2; height: parent.height
                        Text { anchors.centerIn: parent; font.family: "SF Pro "; text: ""; color: rootWindow.isVideoMode ? theme.crust : theme.text; font.pixelSize: s(16) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rootWindow.isVideoMode = true }
                    }
                }
            }
        }

        // Video Controls
        AnimWrap {
            isShown: rootWindow.isVideoMode; contentWidth: s(2)
            Rectangle { width: s(2); height: s(16); anchors.verticalCenter: parent.verticalCenter; color: theme.surface0; radius: s(1) }
        }

        AnimWrap {
            isShown: rootWindow.isVideoMode; contentWidth: s(94)
            ScreenshotAudioControl {
                id: deskAudio; width: parent.width; height: parent.height
                rootWindow: toolbar.rootWindow
                theme: toolbar.theme
                fitsOutsideBottom: toolbar.fitsOutsideBottom
                iconOn: "󰓃"; iconOff: "󰓄"
                volumeValue: rootWindow.deskVol; mutedValue: rootWindow.deskMute
                onVolumeUpdate: (v) => { rootWindow.deskVol = v; rootWindow.saveAudioPrefs() }
                onMuteUpdate: (m) => { rootWindow.deskMute = m; rootWindow.saveAudioPrefs() }
            }
        }

        AnimWrap {
            isShown: rootWindow.isVideoMode; contentWidth: s(118)
            ScreenshotAudioControl {
                id: micAudio; width: parent.width; height: parent.height
                rootWindow: toolbar.rootWindow
                theme: toolbar.theme
                fitsOutsideBottom: toolbar.fitsOutsideBottom
                iconOn: "󰍬"; iconOff: "󰍭"; hasDropdown: true
                volumeValue: rootWindow.micVol; mutedValue: rootWindow.micMute
                onVolumeUpdate: (v) => { rootWindow.micVol = v; rootWindow.saveAudioPrefs() }
                onMuteUpdate: (m) => { rootWindow.micMute = m; rootWindow.saveAudioPrefs() }
                onDropdownClicked: { micDropdown.visible = !micDropdown.visible; micDropdown.x = mapToItem(toolbar, 0, 0).x - s(120) }
            }
        }

        // Image Controls
        AnimWrap {
            isShown: !rootWindow.isVideoMode; contentWidth: s(2)
            Rectangle { width: s(2); height: s(16); anchors.verticalCenter: parent.verticalCenter; color: theme.surface0; radius: s(1) }
        }

        AnimWrap {
            isShown: !rootWindow.isVideoMode; contentWidth: s(36)
            ToolbarBtn { iconTxt: "󰏫"; onClicked: rootWindow.executeCapture(true, false) }
        }

        AnimWrap {
            isShown: !rootWindow.isVideoMode; contentWidth: s(36)
            ToolbarBtn { iconTxt: "⿻"; onClicked: rootWindow.performQrScan() }
        }

        AnimWrap {
            isShown: !rootWindow.isVideoMode; contentWidth: s(36)
            ToolbarBtn { iconTxt: "󱄽"; onClicked: rootWindow.executeCapture(false, false, true) }
        }

        AnimWrap {
            isShown: true; contentWidth: s(2)
            Rectangle { width: s(2); height: s(16); anchors.verticalCenter: parent.verticalCenter; color: theme.surface0; radius: s(1) }
        }

        AnimWrap {
            isShown: true; contentWidth: s(36)
            ToolbarBtn { iconTxt: rootWindow.isMaximized ? "" : ""; onClicked: rootWindow.toggleMaximize() }
        }

        // Universal Close Button
        Item {
            width: s(2) + s(3) + s(36); height: parent.height
            Row {
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                spacing: s(3)
                Rectangle { width: s(2); height: s(16); anchors.verticalCenter: parent.verticalCenter; color: theme.surface0; radius: s(1) }
                ToolbarBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    iconTxt: "󰅖"; isDanger: true; onClicked: Qt.quit()
                }
            }
        }
    }

    // Bottom Content: Center Capture Layout with Dynamic Gradient Lines
    Item {
        id: captureSection
        anchors.bottom: parent.bottom
        anchors.bottomMargin: s(12)
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: s(56)
        z: 10

        // Smooth Left Line + Hover Wave
        Rectangle {
            id: leftLineBase
            height: s(4)
            radius: s(2)
            color: Qt.rgba(theme.text.r, theme.text.g, theme.text.b, 0.1)
            anchors.left: parent.left
            anchors.leftMargin: s(24)
            anchors.right: actionBtnContainer.left
            anchors.rightMargin: s(16)
            anchors.verticalCenter: parent.verticalCenter
            clip: true

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: actionArea.containsMouse ? parent.width : 0
                radius: s(2)
                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.InOutExpo } }

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: rootWindow.isVideoMode ? theme.red : rootWindow.accentColor }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        // Central Capture Circle
        Item {
            id: actionBtnContainer
            width: s(56)
            height: width
            anchors.centerIn: parent
            z: 20

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.color: rootWindow.isVideoMode ? Qt.alpha(theme.red, 0.4) : Qt.alpha(theme.surface1, 0.8)
                border.width: s(2)
                Behavior on border.color { ColorAnimation { duration: 250 } }
            }

            Rectangle {
                width: actionArea.pressed ? s(32) : (actionArea.containsMouse ? s(40) : s(36))
                height: width
                radius: width / 2
                anchors.centerIn: parent
                color: rootWindow.isVideoMode ? theme.red : rootWindow.accentColor
                Behavior on color { ColorAnimation { duration: 250 } }
                Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutBack } }
            }

            MouseArea {
                id: actionArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.executeCapture(false, rootWindow.isVideoMode)
            }
        }

        // Smooth Right Line + Hover Wave
        Rectangle {
            id: rightLineBase
            height: s(4)
            radius: s(2)
            color: Qt.rgba(theme.text.r, theme.text.g, theme.text.b, 0.1)
            anchors.right: parent.right
            anchors.rightMargin: s(24)
            anchors.left: actionBtnContainer.right
            anchors.leftMargin: s(16)
            anchors.verticalCenter: parent.verticalCenter
            clip: true

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: actionArea.containsMouse ? parent.width : 0
                radius: s(2)
                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.InOutExpo } }

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: rootWindow.isVideoMode ? theme.red : rootWindow.accentColor }
                }
            }
        }
    }
}