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
    readonly property color base: _theme ? _theme.base : "#0b0f12"
    readonly property color crust: _theme ? _theme.crust : "#101418"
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
            if (authRoot.lockUI && authRoot.lockUI.pendingPowerAction !== "") {
                authRoot.lockUI.pendingPowerAction = "";
                if (!authRoot.lockUI.failed) authRoot.lockUI.statusText = "Locked";
            }
            if (authRoot.screenRoot) authRoot.screenRoot.inputActive = false;
        }
    }

    // --- AUTHENTICATION MODULE (Input State) ---
    Rectangle {
        id: authModule
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (authRoot.screenRoot && authRoot.screenRoot.inputActive) ? (-24 * authRoot.sc) : (16 * authRoot.sc)
        width: authRow.implicitWidth + (48 * authRoot.sc)
        height: authRow.implicitHeight + (40 * authRoot.sc)
        radius: 13 * authRoot.sc
        clip: true

        color: Qt.alpha(authRoot.base, 0.42)
        border.width: Math.max(1, 1 * authRoot.sc)
        border.color: authRoot.isFailed
            ? Qt.alpha(authRoot.red, 0.35)
            : (authRoot.isUnlocked
                ? Qt.alpha(authRoot.green, 0.35)
                : (authRoot.isAuthenticating ? Qt.alpha(authRoot.peach, 0.35) : Qt.alpha(authRoot.text, 0.10)))

        opacity: (authRoot.screenRoot && authRoot.screenRoot.inputActive) ? 1.0 : 0.0
        scale: (authRoot.screenRoot && authRoot.screenRoot.inputActive) ? 1.0 : 0.96
        visible: opacity > 0.001 || (authRoot.screenRoot && authRoot.screenRoot.inputActive)

        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        // Inset top accent hairline
        Rectangle {
            height: 1
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: parent.radius
            anchors.rightMargin: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop {
                    position: 0.5
                    color: authRoot.isFailed
                        ? Qt.alpha(authRoot.red, 0.55)
                        : (authRoot.isUnlocked
                            ? Qt.alpha(authRoot.green, 0.55)
                            : (authRoot.isAuthenticating ? Qt.alpha(authRoot.peach, 0.55) : Qt.alpha(authRoot.mauve, 0.45)))
                }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        RowLayout {
            id: authRow
            anchors.centerIn: parent
            spacing: 24 * authRoot.sc

            // Left: Avatar
            Item {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 108 * authRoot.sc
                Layout.preferredHeight: 108 * authRoot.sc

                Rectangle {
                    id: avatarMask
                    anchors.fill: parent
                    radius: 10 * authRoot.sc
                    color: "black"
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 10 * authRoot.sc
                    color: Qt.alpha(authRoot.crust, 0.55)
                    visible: avatarImg.status !== Image.Ready

                    Text {
                        anchors.centerIn: parent
                        text: "󰄽"
                        font.family: "SF Pro "
                        font.pixelSize: 44 * authRoot.sc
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
                    radius: 10 * authRoot.sc
                    color: "transparent"
                    border.color: authRoot.isFailed
                        ? Qt.alpha(authRoot.red, 0.55)
                        : (authRoot.isUnlocked
                            ? Qt.alpha(authRoot.green, 0.55)
                            : (authRoot.isAuthenticating ? Qt.alpha(authRoot.peach, 0.55) : Qt.alpha(authRoot.text, 0.14)))
                    border.width: Math.max(1, 1 * authRoot.sc)
                    Behavior on border.color { ColorAnimation { duration: 160 } }
                }
            }

            // Right: Text Details & Input
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 10 * authRoot.sc

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: 10 * authRoot.sc

                    Text {
                        text: authRoot.currentUser
                        font.family: "SF Compact Display"
                        font.pixelSize: 22 * authRoot.sc
                        font.weight: Font.Bold
                        color: authRoot.text
                    }

                    Rectangle {
                        Layout.preferredHeight: 22 * authRoot.sc
                        Layout.preferredWidth: statusRow.implicitWidth + (14 * authRoot.sc)
                        radius: 6 * authRoot.sc
                        color: authRoot.isFailed
                            ? Qt.alpha(authRoot.red, 0.14)
                            : (authRoot.isUnlocked
                                ? Qt.alpha(authRoot.green, 0.16)
                                : (authRoot.isAuthenticating ? Qt.alpha(authRoot.peach, 0.14) : Qt.alpha(authRoot.mauve, 0.12)))
                        border.width: Math.max(1, 1 * authRoot.sc)
                        border.color: authRoot.isFailed
                            ? Qt.alpha(authRoot.red, 0.35)
                            : (authRoot.isUnlocked
                                ? Qt.alpha(authRoot.green, 0.35)
                                : (authRoot.isAuthenticating ? Qt.alpha(authRoot.peach, 0.35) : Qt.alpha(authRoot.mauve, 0.25)))
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 5 * authRoot.sc

                            Text {
                                text: authRoot.isFailed ? "󰌾" : (authRoot.isUnlocked ? "󰌿" : (authRoot.isAuthenticating ? "󰌿" : "󰌾"))
                                font.family: "SF Pro "
                                font.pixelSize: 11 * authRoot.sc
                                color: authRoot.isFailed
                                    ? authRoot.red
                                    : (authRoot.isUnlocked
                                        ? authRoot.green
                                        : (authRoot.isAuthenticating ? authRoot.peach : authRoot.mauve))
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            Text {
                                font.family: "SF Compact Text"
                                font.pixelSize: 10 * authRoot.sc
                                font.weight: Font.Bold
                                font.letterSpacing: 1.0
                                color: authRoot.isFailed
                                    ? authRoot.red
                                    : (authRoot.isUnlocked
                                        ? authRoot.green
                                        : (authRoot.isAuthenticating ? authRoot.peach : authRoot.mauve))
                                text: authRoot.isUnlocked ? "UNLOCKED" : authRoot.statusTextStr.toUpperCase()
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }
                        }
                    }
                }

                Rectangle {
                    id: pinPill
                    Layout.alignment: Qt.AlignLeft
                    Layout.preferredWidth: 268 * authRoot.sc
                    Layout.preferredHeight: 44 * authRoot.sc
                    radius: 8 * authRoot.sc
                    clip: true

                    color: authRoot.isFailed
                        ? Qt.alpha(authRoot.red, 0.12)
                        : (authRoot.isUnlocked
                            ? Qt.alpha(authRoot.green, 0.14)
                            : Qt.alpha(authRoot.crust, 0.38))
                    border.width: Math.max(1, 1 * authRoot.sc)
                    border.color: {
                        if (authRoot.isFailed) return Qt.alpha(authRoot.red, 0.55);
                        if (authRoot.isUnlocked) return Qt.alpha(authRoot.green, 0.55);
                        if (authRoot.isAuthenticating) return Qt.alpha(authRoot.peach, 0.50);
                        if (inputField.text.length > 0) return Qt.alpha(authRoot.mauve, 0.40);
                        return Qt.alpha(authRoot.text, 0.12);
                    }

                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    transform: Translate { id: shakeTranslate; x: 0 }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: shakeTranslate; property: "x"; from: 0; to: -7 * authRoot.sc; duration: 70; easing.type: Easing.OutCubic }
                        NumberAnimation { target: shakeTranslate; property: "x"; from: -7 * authRoot.sc; to: 7 * authRoot.sc; duration: 70; easing.type: Easing.OutCubic }
                        NumberAnimation { target: shakeTranslate; property: "x"; from: 7 * authRoot.sc; to: 0; duration: 70; easing.type: Easing.OutCubic }
                    }

                    Connections {
                        target: authRoot.lockUI ? authRoot.lockUI : null
                        function onFailedChanged() {
                            if (authRoot.lockUI && authRoot.lockUI.failed) shakeAnim.restart();
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: authRoot.isUnlocked ? "Welcome back" : "Enter PIN..."
                        font.family: "SF Compact Text"
                        font.pixelSize: 13 * authRoot.sc
                        font.weight: Font.Medium
                        color: authRoot.isUnlocked ? authRoot.green : Qt.alpha(authRoot.subtext0, 0.55)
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
                            if (authRoot.lockUI && authRoot.lockUI.pendingPowerAction !== "") {
                                authRoot.lockUI.pendingPowerAction = "";
                                authRoot.lockUI.failed = false;
                                authRoot.lockUI.statusText = "Locked";
                            }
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
                            let pending = authRoot.lockUI.pendingPowerAction || "";
                            let pendingLabel = pending === "suspend" ? "Confirm Suspend"
                                : (pending === "hibernate" ? "Confirm Hibernate"
                                    : (pending === "reboot" ? "Unlock to Reboot"
                                        : (pending === "poweroff" ? "Unlock to Power Off" : "")));
                            if (text.length > 0) {
                                authRoot.lockUI.failed = false;
                                authRoot.lockUI.statusText = pendingLabel !== "" ? pendingLabel : "Enter PIN";
                            } else {
                                if (!authRoot.lockUI.failed) {
                                    authRoot.lockUI.statusText = pendingLabel !== "" ? pendingLabel : "Locked";
                                }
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
                                font.family: "JetBrainsMono"
                                font.pixelSize: model.isDot ? (24 * authRoot.sc) : (18 * authRoot.sc)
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

                // Compact keycap hints
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: 12 * authRoot.sc

                    RowLayout {
                        spacing: 5 * authRoot.sc
                        Rectangle {
                            Layout.preferredWidth: enterKeyText.implicitWidth + (10 * authRoot.sc)
                            Layout.preferredHeight: 18 * authRoot.sc
                            radius: 5 * authRoot.sc
                            color: Qt.alpha(authRoot.crust, 0.40)
                            border.width: Math.max(1, 1 * authRoot.sc)
                            border.color: Qt.alpha(authRoot.text, 0.12)
                            Text {
                                id: enterKeyText
                                anchors.centerIn: parent
                                text: "Enter"
                                font.family: "JetBrainsMono"
                                font.pixelSize: 10 * authRoot.sc
                                color: authRoot.subtext0
                            }
                        }
                        Text {
                            text: "Unlock"
                            font.family: "SF Compact Text"
                            font.pixelSize: 11 * authRoot.sc
                            color: Qt.alpha(authRoot.subtext0, 0.70)
                        }
                    }

                    RowLayout {
                        spacing: 5 * authRoot.sc
                        Rectangle {
                            Layout.preferredWidth: escKeyText.implicitWidth + (10 * authRoot.sc)
                            Layout.preferredHeight: 18 * authRoot.sc
                            radius: 5 * authRoot.sc
                            color: Qt.alpha(authRoot.crust, 0.40)
                            border.width: Math.max(1, 1 * authRoot.sc)
                            border.color: Qt.alpha(authRoot.text, 0.12)
                            Text {
                                id: escKeyText
                                anchors.centerIn: parent
                                text: "Esc"
                                font.family: "JetBrainsMono"
                                font.pixelSize: 10 * authRoot.sc
                                color: authRoot.subtext0
                            }
                        }
                        Text {
                            text: "Clear / Idle"
                            font.family: "SF Compact Text"
                            font.pixelSize: 11 * authRoot.sc
                            color: Qt.alpha(authRoot.subtext0, 0.70)
                        }
                    }
                }
            }
        }
    }
}
