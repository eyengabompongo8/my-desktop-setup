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

    readonly property bool isFailed: authRoot.lockUI ? Boolean(authRoot.lockUI.failed) : false
    readonly property bool isAuthenticating: authRoot.lockUI ? Boolean(authRoot.lockUI.authenticating) : false
    readonly property bool isUnlocked: authRoot.lockUI ? Boolean(authRoot.lockUI.unlocked) : false
    readonly property string statusTextStr: (authRoot.lockUI && authRoot.lockUI.statusText) ? authRoot.lockUI.statusText : "Locked"

    function forceInputFocus() {
        inputField.forceActiveFocus();
    }

    function resetInputAndFocus() {
        inputField.text = "";
        inputField.oldText = "";
        passModel.clear();
        inputField.forceActiveFocus();
    }

    function maskAllPassDots() {
        for (let i = 0; i < passModel.count; i++) {
            passModel.setProperty(i, "isDot", true);
        }
    }

    function submitPassword() {
        let entered = inputField.text;
        if (entered.length === 0) return;
        if (authRoot.isAuthenticating || authRoot.isUnlocked) return;

        if (authRoot.lockUI) {
            authRoot.lockUI.authenticating = true;
            authRoot.lockUI.statusText = "Authenticating...";
            authRoot.lockUI.failed = false;
        }

        if (authRoot.pam) {
            authRoot.pam.respond(entered);
        }

        inputField.text = "";
        inputField.oldText = "";
        passModel.clear();
    }

    MatugenColors { id: _theme }
    readonly property color text: _theme ? _theme.text : "#e0e2e8"
    readonly property color subtext0: _theme ? _theme.subtext0 : "#c2c7ce"
    readonly property color surface0: _theme ? _theme.surface0 : "#1c2024"
    readonly property color mauve: _theme ? _theme.mauve : "#99ccfa"
    readonly property color red: _theme ? _theme.red : "#ffb4ab"
    readonly property color peach: _theme ? _theme.peach : "#d2bfe7"
    readonly property color green: _theme ? _theme.green : "#b8c8da"

    // Auto-hide input field if empty and idle for 15 seconds
    Timer {
        id: idleTimer
        interval: 15000
        running: authRoot.screenRoot ? (authRoot.screenRoot.inputActive && inputField.text.length === 0) : false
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
        visible: opacity > 0.001 || (authRoot.screenRoot && authRoot.screenRoot.inputActive)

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
                border.color: authRoot.isFailed ? authRoot.red : (authRoot.isUnlocked ? authRoot.green : (authRoot.isAuthenticating ? authRoot.peach : Qt.rgba(authRoot.text.r, authRoot.text.g, authRoot.text.b, 0.5)))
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

                    color: authRoot.isFailed
                        ? Qt.rgba(authRoot.red.r,   authRoot.red.g,   authRoot.red.b,   0.2)
                        : (authRoot.isUnlocked
                            ? Qt.rgba(authRoot.green.r, authRoot.green.g, authRoot.green.b, 0.25)
                            : (authRoot.isAuthenticating
                                ? Qt.rgba(authRoot.peach.r, authRoot.peach.g, authRoot.peach.b, 0.2)
                                : Qt.rgba(authRoot.mauve.r, authRoot.mauve.g, authRoot.mauve.b, 0.15)))
                    border.color: authRoot.isFailed
                        ? authRoot.red
                        : (authRoot.isUnlocked
                            ? authRoot.green
                            : (authRoot.isAuthenticating ? authRoot.peach : authRoot.mauve))
                    border.width: Math.max(1, 1 * authRoot.sc)
                    Behavior on color { ColorAnimation { duration: 300 } }
                    Behavior on border.color { ColorAnimation { duration: 300 } }

                    Text {
                        anchors.centerIn: parent
                        text: authRoot.isFailed ? "󰌾" : (authRoot.isUnlocked ? "󰌿" : (authRoot.isAuthenticating ? "󰌿" : "󰌾"))
                        font.family: "SF Pro "
                        font.pixelSize: 18 * authRoot.sc
                        color: authRoot.isFailed
                            ? authRoot.red
                            : (authRoot.isUnlocked
                                ? authRoot.green
                                : (authRoot.isAuthenticating ? authRoot.peach : authRoot.mauve))
                        Behavior on color { ColorAnimation { duration: 300 } }
                    }
                }

                Text {
                    font.family: "SF Pro Text"
                    font.pixelSize: 14 * authRoot.sc
                    font.weight: Font.Medium
                    font.letterSpacing: 2.0
                    color: authRoot.isFailed
                        ? authRoot.red
                        : (authRoot.isUnlocked
                            ? authRoot.green
                            : (authRoot.isAuthenticating ? authRoot.peach : authRoot.text))
                    text: authRoot.isUnlocked ? "UNLOCKED" : authRoot.statusTextStr.toUpperCase()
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

                color: authRoot.isFailed
                    ? Qt.rgba(authRoot.red.r, authRoot.red.g, authRoot.red.b, 0.15)
                    : (authRoot.isUnlocked
                        ? Qt.rgba(authRoot.green.r, authRoot.green.g, authRoot.green.b, 0.2)
                        : Qt.rgba(authRoot.surface0.r, authRoot.surface0.g, authRoot.surface0.b, 0.5))
                border.width: Math.max(1, 2 * authRoot.sc)
                border.color: {
                    if (authRoot.isFailed) return authRoot.red;
                    if (authRoot.isUnlocked) return authRoot.green;
                    if (authRoot.isAuthenticating) return authRoot.peach;
                    if (inputField.text.length > 0) return authRoot.text;
                    return Qt.rgba(authRoot.text.r, authRoot.text.g, authRoot.text.b, 0.15);
                }

                Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.OutExpo } }
                Behavior on border.color { ColorAnimation { duration: 250; easing.type: Easing.OutExpo } }

                scale: authRoot.isFailed ? 1.05 : (authRoot.isAuthenticating ? 0.98 : 1.0)
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }

                transform: Translate { id: shakeTranslate; x: 0 }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shakeTranslate; property: "x"; from: 0; to: -8 * authRoot.sc; duration: 120; easing.type: Easing.InOutSine }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: -8 * authRoot.sc; to: 8 * authRoot.sc; duration: 120; easing.type: Easing.InOutSine }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: 8 * authRoot.sc; to: 0; duration: 120; easing.type: Easing.InOutSine }
                }

                Connections {
                    target: authRoot.lockUI ? authRoot.lockUI : null
                    function onFailedChanged() {
                        if (authRoot.lockUI && authRoot.lockUI.failed) shakeAnim.restart();
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: authRoot.isUnlocked ? "Welcome back!" : "Enter PIN..."
                    font.family: "SF Pro Text"
                    font.pixelSize: 15 * authRoot.sc
                    font.weight: Font.Medium
                    color: authRoot.isUnlocked ? authRoot.green : Qt.rgba(authRoot.subtext0.r, authRoot.subtext0.g, authRoot.subtext0.b, 0.45)
                    visible: (inputField.text.length === 0 && !authRoot.isAuthenticating) || authRoot.isUnlocked
                }

                TextInput {
                    id: inputField
                    anchors.fill: parent
                    opacity: 0
                    echoMode: TextInput.Password
                    enabled: authRoot.screenRoot ? (!authRoot.screenRoot.isPlayingIntro && !authRoot.isUnlocked) : true

                    property string oldText: ""

                    Component.onCompleted: forceActiveFocus()

                    onActiveFocusChanged: {
                        if (!activeFocus && authRoot.screenRoot && !authRoot.screenRoot.powerMenuOpen && !authRoot.screenRoot.isPlayingIntro && !authRoot.isUnlocked) {
                            forceActiveFocus();
                        }
                    }

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            if (authRoot.screenRoot) authRoot.screenRoot.inputActive = false;
                            text = "";
                            oldText = "";
                            passModel.clear();
                            event.accepted = true;
                        }
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            authRoot.submitPassword();
                            event.accepted = true;
                        }
                        else if (authRoot.screenRoot && !authRoot.screenRoot.inputActive) {
                            authRoot.screenRoot.inputActive = true;
                        }
                    }

                    onAccepted: {
                        authRoot.submitPassword();
                    }

                    onTextChanged: {
                        if (authRoot.isAuthenticating || authRoot.isUnlocked) return;

                        if (text.length > 0 && authRoot.screenRoot && !authRoot.screenRoot.inputActive) {
                            authRoot.screenRoot.inputActive = true;
                        }

                        idleTimer.restart();

                        let hidePass = authRoot.lockSettings ? Boolean(authRoot.lockSettings.hidePassword) : true;

                        if (text !== oldText) {
                            if (text.length > oldText.length) {
                                for (let i = oldText.length; i < text.length; i++) {
                                    passModel.append({ "charStr": text.charAt(i), "isDot": hidePass });
                                }
                            } else if (text.length < oldText.length) {
                                let diff = oldText.length - text.length;
                                for (let i = 0; i < diff; i++) {
                                    passModel.remove(passModel.count - 1);
                                }
                            } else {
                                passModel.clear();
                                for (let i = 0; i < text.length; i++) {
                                    passModel.append({ "charStr": text.charAt(i), "isDot": hidePass });
                                }
                            }
                            oldText = text;
                        }

                        if (authRoot.lockUI) {
                            if (text.length > 0) {
                                authRoot.lockUI.failed = false;
                                authRoot.lockUI.statusText = "Enter PIN";
                            } else {
                                if (!authRoot.lockUI.failed) authRoot.lockUI.statusText = "Locked";
                            }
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
                            delegate: Text {
                                text: model.isDot ? "•" : model.charStr
                                font.family: "SF Mono"
                                font.pixelSize: model.isDot ? (32 * authRoot.sc) : (24 * authRoot.sc)
                                font.weight: Font.Bold
                                color: authRoot.isFailed ? authRoot.red : (authRoot.isUnlocked ? authRoot.green : (authRoot.isAuthenticating ? authRoot.peach : authRoot.text))
                                verticalAlignment: Text.AlignVCenter
                                height: pinPill.height

                                NumberAnimation on opacity { from: 0; to: 1; duration: 150 }

                                Timer {
                                    interval: authRoot.lockSettings ? (authRoot.lockSettings.revealDuration || 300) : 300
                                    running: !model.isDot && (authRoot.lockSettings ? !authRoot.lockSettings.hidePassword : false)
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
