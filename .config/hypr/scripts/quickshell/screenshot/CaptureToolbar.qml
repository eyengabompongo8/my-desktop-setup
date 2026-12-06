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

    readonly property color activeAccent: rootWindow.isVideoMode ? theme.red : rootWindow.accentColor

    // Animated Revealer for Smooth Mode Switching
    component AnimWrap: Item {
        property bool isShown: false
        property real contentWidth: 0
        property real rightPadding: s(4)
        property real targetWidth: contentWidth + rightPadding

        width: isShown ? targetWidth : 0
        height: parent.height
        opacity: isShown ? 1.0 : 0.0
        clip: true

        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        default property alias content: internalWrapper.children
        Item {
            id: internalWrapper
            width: contentWidth
            height: parent.height
        }
    }

    // Precision Toolbar Icon Button (Borderless at rest, hairline pill on hover/active)
    component ToolbarBtn: Rectangle {
        id: tBtn
        property string iconTxt: ""
        property string label: ""
        property bool isDanger: false
        property bool isActive: false
        property color hoverAccent: theme.text
        signal clicked()

        height: s(32)
        width: label !== "" ? (btnRow.implicitWidth + s(18)) : s(32)
        radius: s(8)

        color: tBtn.isDanger
            ? (maBtn.pressed ? Qt.alpha(theme.red, 0.36) : (maBtn.containsMouse ? Qt.alpha(theme.red, 0.24) : Qt.alpha(theme.red, 0.12)))
            : (tBtn.isActive
                ? Qt.alpha(toolbar.activeAccent, 0.18)
                : (maBtn.pressed ? Qt.alpha(theme.surface1, 0.85) : (maBtn.containsMouse ? Qt.alpha(theme.surface0, 0.78) : "transparent")))

        border.width: 1
        border.color: tBtn.isDanger
            ? (maBtn.containsMouse ? Qt.alpha(theme.red, 0.65) : Qt.alpha(theme.red, 0.30))
            : (tBtn.isActive
                ? Qt.alpha(toolbar.activeAccent, 0.50)
                : (maBtn.containsMouse ? Qt.alpha(theme.text, 0.12) : "transparent"))

        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }

        RowLayout {
            id: btnRow
            anchors.centerIn: parent
            spacing: s(5)

            Text {
                font.family: "SF Pro "
                text: tBtn.iconTxt
                color: tBtn.isDanger
                    ? theme.red
                    : (tBtn.isActive ? toolbar.activeAccent : (maBtn.containsMouse ? tBtn.hoverAccent : theme.text))
                font.pixelSize: s(16)
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            Text {
                visible: tBtn.label !== ""
                font.family: "SF Compact Text"
                font.weight: Font.DemiBold
                text: tBtn.label
                color: tBtn.isDanger ? theme.red : theme.text
                font.pixelSize: s(12)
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

    property real totalHeight: s(92)
    property bool fitsOutsideBottom: (rootWindow.selY + rootWindow.selH + totalHeight + s(12)) <= rootWindow.height

    visible: rootWindow.hasSelection && !rootWindow.isSelecting && !rootWindow.isScanningQr && !rootWindow.showQrPopup

    width: Math.max(toolbarRow.width + s(24), s(296))
    height: totalHeight

    x: Math.max(s(10), Math.min(parent.width - width - s(10), rootWindow.selX + (rootWindow.selW / 2) - (width / 2)))
    y: fitsOutsideBottom
        ? (rootWindow.selY + rootWindow.selH + s(12))
        : ((rootWindow.selY - height - s(12)) >= s(10) ? (rootWindow.selY - height - s(12)) : (rootWindow.height - height - s(12)))

    // Close mic dropdown if switching back to photo mode
    Connections {
        target: rootWindow
        function onIsVideoModeChanged() {
            if (!rootWindow.isVideoMode) micDropdown.visible = false;
        }
    }

    // Translucent Precision Surface
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(theme.base, 0.84)
        border.color: Qt.alpha(theme.text, 0.12)
        border.width: 1
        radius: s(13)

        // Inset Top Accent Hairline
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(toolbar.activeAccent, 0.75) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Mic Device Selector Dropdown
    Rectangle {
        id: micDropdown
        visible: false
        width: s(268)
        height: micModel.count === 0 ? s(40) : Math.min(s(172), micModel.count * s(34) + s(10))
        x: 0
        y: toolbar.fitsOutsideBottom ? (toolbar.height + s(8)) : (-height - s(8))
        color: Qt.alpha(theme.base, 0.92)
        border.color: Qt.alpha(theme.text, 0.12)
        border.width: 1
        radius: s(11)
        z: 50

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(theme.red, 0.65) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Text {
            visible: micModel.count === 0
            anchors.centerIn: parent
            text: "No Microphones Found"
            font.family: "SF Compact Text"
            color: theme.subtext0
            font.pixelSize: s(12)
        }

        ListView {
            visible: micModel.count > 0
            anchors.fill: parent
            anchors.margins: s(5)
            spacing: s(2)
            model: micModel
            clip: true

            delegate: Rectangle {
                id: micRow
                property bool isSelected: rootWindow.micDevice === model.devName
                width: ListView.view.width
                height: s(30)
                radius: s(7)
                color: micRow.isSelected
                    ? Qt.alpha(theme.red, 0.14)
                    : (maList.containsMouse ? Qt.alpha(theme.surface0, 0.72) : "transparent")
                border.width: 1
                border.color: micRow.isSelected ? Qt.alpha(theme.red, 0.35) : "transparent"

                Rectangle {
                    visible: micRow.isSelected
                    anchors.left: parent.left
                    anchors.leftMargin: s(4)
                    anchors.verticalCenter: parent.verticalCenter
                    width: s(2.5)
                    height: s(14)
                    radius: s(1.25)
                    color: theme.red
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: micRow.isSelected ? s(12) : s(9)
                    anchors.rightMargin: s(9)

                    Text {
                        text: model.devDesc
                        color: micRow.isSelected ? theme.text : theme.subtext1
                        font.family: "SF Compact Text"
                        font.weight: micRow.isSelected ? Font.DemiBold : Font.Normal
                        font.pixelSize: s(12)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: maList
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        rootWindow.micDevice = model.devName;
                        rootWindow.saveAudioPrefs();
                        micDropdown.visible = false;
                    }
                }
            }
        }
    }

    // Top Row: Mode Switcher + Context Tools + Maximize + Close
    Row {
        id: toolbarRow
        anchors.top: parent.top
        anchors.topMargin: s(10)
        anchors.horizontalCenter: parent.horizontalCenter
        height: s(32)
        spacing: 0

        // Inset Segmented Mode Switcher (Photo / Video)
        Item {
            width: s(78) + s(6)
            height: parent.height

            Rectangle {
                width: s(78)
                height: s(32)
                radius: s(8)
                color: Qt.alpha(theme.crust, 0.48)
                border.color: Qt.alpha(theme.text, 0.08)
                border.width: 1

                Rectangle {
                    y: s(3)
                    x: rootWindow.isVideoMode ? (parent.width / 2 + s(1)) : s(3)
                    width: parent.width / 2 - s(4)
                    height: parent.height - s(6)
                    radius: s(6)
                    color: Qt.alpha(toolbar.activeAccent, 0.22)
                    border.color: Qt.alpha(toolbar.activeAccent, 0.55)
                    border.width: 1

                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on border.color { ColorAnimation { duration: 160 } }
                }

                Row {
                    anchors.fill: parent
                    z: 1

                    Item {
                        width: parent.width / 2
                        height: parent.height
                        Text {
                            anchors.centerIn: parent
                            font.family: "SF Pro "
                            text: "󰄄"
                            color: !rootWindow.isVideoMode ? theme.mauve : theme.subtext0
                            font.pixelSize: s(15)
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: rootWindow.isVideoMode = false
                        }
                    }

                    Item {
                        width: parent.width / 2
                        height: parent.height
                        Text {
                            anchors.centerIn: parent
                            font.family: "SF Pro "
                            text: ""
                            color: rootWindow.isVideoMode ? theme.red : theme.subtext0
                            font.pixelSize: s(15)
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: rootWindow.isVideoMode = true
                        }
                    }
                }
            }
        }

        // Hairline Divider (Video)
        AnimWrap {
            isShown: rootWindow.isVideoMode
            contentWidth: 1
            rightPadding: s(6)
            Rectangle { width: 1; height: s(16); anchors.verticalCenter: parent.verticalCenter; color: Qt.alpha(theme.text, 0.10) }
        }

        // Desktop Audio Control (Video)
        AnimWrap {
            isShown: rootWindow.isVideoMode
            contentWidth: s(100)
            rightPadding: s(5)
            ScreenshotAudioControl {
                id: deskAudio
                width: parent.width
                height: parent.height
                rootWindow: toolbar.rootWindow
                theme: toolbar.theme
                fitsOutsideBottom: toolbar.fitsOutsideBottom
                iconOn: "󰓃"
                iconOff: "󰓄"
                volumeValue: rootWindow.deskVol
                mutedValue: rootWindow.deskMute
                onVolumeUpdate: (v) => { rootWindow.deskVol = v; rootWindow.saveAudioPrefs() }
                onMuteUpdate: (m) => { rootWindow.deskMute = m; rootWindow.saveAudioPrefs() }
            }
        }

        // Mic Audio Control (Video)
        AnimWrap {
            isShown: rootWindow.isVideoMode
            contentWidth: s(124)
            rightPadding: s(6)
            ScreenshotAudioControl {
                id: micAudio
                width: parent.width
                height: parent.height
                rootWindow: toolbar.rootWindow
                theme: toolbar.theme
                fitsOutsideBottom: toolbar.fitsOutsideBottom
                iconOn: "󰍬"
                iconOff: "󰍭"
                hasDropdown: true
                volumeValue: rootWindow.micVol
                mutedValue: rootWindow.micMute
                onVolumeUpdate: (v) => { rootWindow.micVol = v; rootWindow.saveAudioPrefs() }
                onMuteUpdate: (m) => { rootWindow.micMute = m; rootWindow.saveAudioPrefs() }
                onDropdownClicked: {
                    micDropdown.visible = !micDropdown.visible;
                    let anchorX = mapToItem(toolbar, width / 2, 0).x - (micDropdown.width / 2);
                    let minX = -toolbar.x + s(10);
                    let maxX = rootWindow.width - toolbar.x - micDropdown.width - s(10);
                    micDropdown.x = Math.max(minX, Math.min(maxX, anchorX));
                }
            }
        }

        // Hairline Divider (Photo)
        AnimWrap {
            isShown: !rootWindow.isVideoMode
            contentWidth: 1
            rightPadding: s(6)
            Rectangle { width: 1; height: s(16); anchors.verticalCenter: parent.verticalCenter; color: Qt.alpha(theme.text, 0.10) }
        }

        // Edit Screenshot (Photo)
        AnimWrap {
            isShown: !rootWindow.isVideoMode
            contentWidth: s(32)
            rightPadding: s(3)
            ToolbarBtn { iconTxt: "󰏫"; hoverAccent: theme.blue; onClicked: rootWindow.executeCapture(true, false) }
        }

        // QR Scan (Photo)
        AnimWrap {
            isShown: !rootWindow.isVideoMode
            contentWidth: s(32)
            rightPadding: s(3)
            ToolbarBtn { iconTxt: "⿻"; hoverAccent: theme.green; onClicked: rootWindow.performQrScan() }
        }

        // OCR (Photo)
        AnimWrap {
            isShown: !rootWindow.isVideoMode
            contentWidth: s(32)
            rightPadding: s(6)
            ToolbarBtn { iconTxt: "󱄽"; hoverAccent: theme.peach; onClicked: rootWindow.executeCapture(false, false, true) }
        }

        // Universal Hairline Divider
        Item {
            width: 1 + s(6)
            height: parent.height
            Rectangle { width: 1; height: s(16); anchors.verticalCenter: parent.verticalCenter; color: Qt.alpha(theme.text, 0.10) }
        }

        // Maximize / Restore
        Item {
            width: s(32) + s(4)
            height: parent.height
            ToolbarBtn {
                iconTxt: rootWindow.isMaximized ? "" : ""
                isActive: rootWindow.isMaximized
                onClicked: rootWindow.toggleMaximize()
            }
        }

        // Close
        ToolbarBtn {
            iconTxt: "󰅖"
            isDanger: true
            onClicked: Qt.quit()
        }
    }

    // Bottom Row: Primary Capture / Record Action Bar
    Rectangle {
        id: captureBtn
        anchors.bottom: parent.bottom
        anchors.bottomMargin: s(10)
        anchors.left: parent.left
        anchors.leftMargin: s(12)
        anchors.right: parent.right
        anchors.rightMargin: s(12)
        height: s(32)
        radius: s(8)
        z: 10

        color: actionArea.pressed
            ? Qt.alpha(toolbar.activeAccent, 0.36)
            : (actionArea.containsMouse ? Qt.alpha(toolbar.activeAccent, 0.26) : Qt.alpha(toolbar.activeAccent, 0.16))
        border.color: actionArea.containsMouse
            ? Qt.alpha(toolbar.activeAccent, 0.80)
            : Qt.alpha(toolbar.activeAccent, 0.48)
        border.width: 1

        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }

        RowLayout {
            anchors.centerIn: parent
            spacing: s(8)

            // Record dot (Video) or Camera glyph (Photo)
            Rectangle {
                visible: rootWindow.isVideoMode
                Layout.preferredWidth: s(8)
                Layout.preferredHeight: s(8)
                radius: s(4)
                color: theme.red
            }

            Text {
                visible: !rootWindow.isVideoMode
                font.family: "SF Pro "
                text: "󰄄"
                color: theme.mauve
                font.pixelSize: s(15)
            }

            Text {
                text: rootWindow.isVideoMode ? "Start Recording" : "Capture Region"
                font.family: "SF Compact Display"
                font.weight: Font.DemiBold
                font.pixelSize: s(13)
                color: theme.text
            }

            Rectangle {
                Layout.preferredWidth: s(20)
                Layout.preferredHeight: s(18)
                radius: s(4)
                color: Qt.alpha(theme.crust, 0.42)
                border.color: Qt.alpha(theme.text, 0.10)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "↵"
                    font.family: "SF Compact Text"
                    font.weight: Font.DemiBold
                    font.pixelSize: s(11)
                    color: theme.subtext1
                }
            }
        }

        MouseArea {
            id: actionArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rootWindow.executeCapture(false, rootWindow.isVideoMode)
        }
    }
}
