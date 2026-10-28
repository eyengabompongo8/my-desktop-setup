import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../"

Item {
    id: authRoot
    anchors.fill: parent

    property real sc: 1.0
    property var screenRoot
    property var lockUI
    property var lockSettings
    property var pam
    property string currentUser: "User"
    property string faceIconPath: ""

    property alias inputField: inputField
    property alias passModel: passModel

    function forceInputFocus() {
        inputField.forceActiveFocus();
    }

    function resetInputAndFocus() {
        inputField.text = "";
        inputField.forceActiveFocus();
    }

    function maskAllPassDots() {
        for (let i = 0; i < passModel.count; i++) {
            passModel.setProperty(i, "isDot", true);
        }
    }

    MatugenColors { id: _theme }
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color surface0: _theme.surface0
    readonly property color mauve: _theme.mauve
    readonly property color red: _theme.red
    readonly property color peach: _theme.peach

    // Auto-hide input field if empty and idle for 15 seconds
    Timer {
        id: idleTimer
        interval: 15000
        running: authRoot.screenRoot && authRoot.screenRoot.inputActive && inputField.text.length === 0
        repeat: false
        onTriggered: {
            if (authRoot.screenRoot) authRoot.screenRoot.inputActive = false;
        }
    }

    // --- AUTHENTICATION MODULE (Input State) ---
    RowLayout {
        id: authModule
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (authRoot.screenRoot && authRoot.screenRoot.inputActive) ? (-40 * authRoot.sc) : (40 * authRoot.sc)
        spacing: 32 * authRoot.sc

        opacity: (authRoot.screenRoot && authRoot.screenRoot.inputActive) ? 1.0 : 0.0
        scale: (authRoot.screenRoot && authRoot.screenRoot.inputActive) ? 1.0 : 0.9
        visible: opacity > 0.01

        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 600; easing.type: Easing.OutExpo } }
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }

        // Left: Enlarged Avatar
        Item {
            Layout.alignment: Qt.AlignVCenter
            width: 170 * authRoot.sc
            height: width // Force square aspect ratio

            Rectangle {
                id: avatarMask
                anchors.fill: parent
                radius: height / 2 // Dynamic perfect radius
                color: "black"
                visible: false
                layer.enabled: true
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Qt.rgba(authRoot.surface0.r, authRoot.surface0.g, authRoot.surface0.b, 0.5)
                visible: avatarImg.status !== Image.Ready

                Text {
                    anchors.centerIn: parent
                    text: "󰄽"
                    font.family: "SF Pro "
                    font.pixelSize: 64 * authRoot.sc
                    color: authRoot.subtext0
                }
            }

            Image {
                id: avatarImg
                anchors.fill: parent
                source: authRoot.faceIconPath !== "" ? authRoot.faceIconPath : ""
                fillMode: Image.PreserveAspectCrop
                visible: false
                cache: false
                asynchronous: true
            }

            MultiEffect {
                source: avatarImg
                anchors.fill: avatarImg
                maskEnabled: true
                maskSource: avatarMask
                visible: avatarImg.status === Image.Ready
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                border.color: authRoot.lockUI.failed ? authRoot.red : (authRoot.lockUI.authenticating ? authRoot.peach : Qt.rgba(authRoot.text.r, authRoot.text.g, authRoot.text.b, 0.5))
                border.width: Math.max(1, 3 * authRoot.sc)
                Behavior on border.color { ColorAnimation { duration: 300 } }
            }
        }

        // Right: Text Details & Input
        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 16 * authRoot.sc

            Text {
                Layout.alignment: Qt.AlignLeft
                text: authRoot.currentUser
                font.family: "SF Pro Display"
                font.pixelSize: 28 * authRoot.sc
                font.weight: Font.Bold
                color: authRoot.text
            }

            RowLayout {
                Layout.alignment: Qt.AlignLeft
                spacing: 12 * authRoot.sc

                Rectangle {
                    width: 36 * authRoot.sc
                    height: width // Force square
                    radius: height / 2 // Perfect circle

                    color: authRoot.lockUI.failed
                        ? Qt.rgba(authRoot.red.r,   authRoot.red.g,   authRoot.red.b,   0.2)
                        : (authRoot.lockUI.authenticating
                            ? Qt.rgba(authRoot.peach.r, authRoot.peach.g, authRoot.peach.b, 0.2)
                            : Qt.rgba(authRoot.mauve.r, authRoot.mauve.g, authRoot.mauve.b, 0.15))
                    border.color: authRoot.lockUI.failed
                        ? authRoot.red
                        : (authRoot.lockUI.authenticating ? authRoot.peach : authRoot.mauve)
                    border.width: Math.max(1, 1 * authRoot.sc)
                    Behavior on color { ColorAnimation { duration: 300 } }
                    Behavior on border.color { ColorAnimation { duration: 300 } }

                    Text {
                        anchors.centerIn: parent
                        text: authRoot.lockUI.failed ? "󰌾" : (authRoot.lockUI.authenticating ? "󰌿" : "󰌾")
                        font.family: "SF Pro "
                        font.pixelSize: 18 * authRoot.sc
                        color: authRoot.lockUI.failed
                            ? authRoot.red
                            : (authRoot.lockUI.authenticating ? authRoot.peach : authRoot.mauve)
                        Behavior on color { ColorAnimation { duration: 300 } }
                    }
                }

                Text {
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * authRoot.sc
                    font.weight: Font.Medium
                    font.letterSpacing: 2.0
                    color: authRoot.lockUI.failed
                        ? authRoot.red
                        : (authRoot.lockUI.authenticating ? authRoot.peach : authRoot.text)
                    text: authRoot.lockUI.statusText.toUpperCase()
                    Behavior on color { ColorAnimation { duration: 300 } }
                }
            }

            Rectangle {
                id: pinPill
                Layout.alignment: Qt.AlignLeft
                width: 280 * authRoot.sc
                height: 60 * authRoot.sc
                radius: height / 2 // Perfect pill shape natively!
                clip: true

                color: authRoot.lockUI.failed ? Qt.rgba(authRoot.red.r, authRoot.red.g, authRoot.red.b, 0.1) : Qt.rgba(authRoot.surface0.r, authRoot.surface0.g, authRoot.surface0.b, 0.5)
                border.width: Math.max(1, 2 * authRoot.sc)
                border.color: {
                    if (authRoot.lockUI.failed) return authRoot.red;
                    if (authRoot.lockUI.authenticating) return authRoot.peach;
                    if (inputField.text.length > 0) return authRoot.text;
                    return Qt.rgba(authRoot.text.r, authRoot.text.g, authRoot.text.b, 0.08);
                }

                Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.OutExpo } }
                Behavior on border.color { ColorAnimation { duration: 250; easing.type: Easing.OutExpo } }

                scale: authRoot.lockUI.failed ? 1.05 : (authRoot.lockUI.authenticating ? 0.98 : 1.0)
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }

                transform: Translate { id: shakeTranslate; x: 0 }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shakeTranslate; property: "x"; from: 0; to: -8 * authRoot.sc; duration: 120; easing.type: Easing.InOutSine }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: -8 * authRoot.sc; to: 8 * authRoot.sc; duration: 120; easing.type: Easing.InOutSine }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: 8 * authRoot.sc; to: 0; duration: 120; easing.type: Easing.InOutSine }
                }

                Connections {
                    target: authRoot.lockUI
                    function onFailedChanged() {
                        if (authRoot.lockUI.failed) shakeAnim.restart();
                    }
                }

                TextInput {
                    id: inputField
                    anchors.fill: parent
                    opacity: 0
                    echoMode: TextInput.Password
                    enabled: authRoot.screenRoot && !authRoot.screenRoot.isPlayingIntro

                    property string oldText: ""

                    Component.onCompleted: forceActiveFocus()

                    onActiveFocusChanged: {
                        if (!activeFocus && authRoot.screenRoot && !authRoot.screenRoot.powerMenuOpen && !authRoot.screenRoot.isPlayingIntro) {
                            forceActiveFocus();
                        }
                    }

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            if (authRoot.screenRoot) authRoot.screenRoot.inputActive = false;
                            text = "";
                            passModel.clear();
                            event.accepted = true;
                        }
                        else if (authRoot.screenRoot && !authRoot.screenRoot.inputActive) {
                            authRoot.screenRoot.inputActive = true;
                        }
                    }

                    onAccepted: {
                        if (text.length > 0 && authRoot.pam.responseRequired && !authRoot.lockUI.authenticating) {
                            authRoot.lockUI.authenticating = true;
                            authRoot.lockUI.statusText = "Authenticating...";
                            authRoot.lockUI.failed = false;
                            authRoot.pam.respond(text);
                            text = "";
                            oldText = "";
                            passModel.clear();
                        }
                    }

                    onTextChanged: {
                        if (authRoot.lockUI.authenticating) return;

                        if (text.length > 0 && authRoot.screenRoot && !authRoot.screenRoot.inputActive) {
                            authRoot.screenRoot.inputActive = true;
                        }

                        idleTimer.restart();

                        if (text !== oldText) {
                            if (text.length > oldText.length) {
                                for (let i = oldText.length; i < text.length; i++) {
                                    passModel.append({ "charStr": text.charAt(i), "isDot": authRoot.lockSettings.hidePassword });
                                }
                            } else if (text.length < oldText.length) {
                                let diff = oldText.length - text.length;
                                for (let i = 0; i < diff; i++) {
                                    passModel.remove(passModel.count - 1);
                                }
                            } else {
                                passModel.clear();
                                for (let i = 0; i < text.length; i++) {
                                    passModel.append({ "charStr": text.charAt(i), "isDot": authRoot.lockSettings.hidePassword });
                                }
                            }
                            oldText = text;
                        }

                        if (text.length > 0) {
                            authRoot.lockUI.failed = false;
                            authRoot.lockUI.statusText = "Enter PIN";
                        } else {
                            if (!authRoot.lockUI.failed) authRoot.lockUI.statusText = "Locked";
                        }
                    }
                }

                ListModel {
                    id: passModel
                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 20 * authRoot.sc
                    anchors.rightMargin: 20 * authRoot.sc
                    clip: true

                    Row {
                        id: dotRow
                        anchors.verticalCenter: parent.verticalCenter
                        x: width > parent.width ? parent.width - width : (parent.width - width) / 2
                        spacing: 4 * authRoot.sc

                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

                        Repeater {
                            model: passModel
                            // Render text directly as the delegate to avoid circular layout loops
                            delegate: Text {
                                text: model.isDot ? "•" : model.charStr
                                font.family: "SF Mono"
                                font.pixelSize: model.isDot ? (32 * authRoot.sc) : (24 * authRoot.sc)
                                font.weight: Font.Bold
                                color: authRoot.lockUI.failed ? authRoot.red : (authRoot.lockUI.authenticating ? authRoot.peach : authRoot.text)
                                verticalAlignment: Text.AlignVCenter
                                height: pinPill.height

                                NumberAnimation on opacity { from: 0; to: 1; duration: 150 }

                                Timer {
                                    interval: authRoot.lockSettings.revealDuration
                                    running: !model.isDot && !authRoot.lockSettings.hidePassword
                                    onTriggered: {
                                        if (index >= 0 && index < passModel.count) {
                                            passModel.setProperty(index, "isDot", true);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
