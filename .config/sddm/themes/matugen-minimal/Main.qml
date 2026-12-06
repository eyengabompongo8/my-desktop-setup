import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: Colors.base

    readonly property real sc: Math.max(0.65, Math.min(width / 1920, height / 1080))

    // Core States
    property int currentUserIndex: 0
    property int nextUserIndexTarget: 0
    property string currentUserName: userModel.count > 0 ? userModel.data(userModel.index(currentUserIndex, 0), 257) : "User"

    property bool inputActive: false
    property bool loginFailed: false
    property bool loggingIn: false

    Component.onCompleted: {
        let idx = 0;
        if (userModel.lastUser !== "") {
            for (let i = 0; i < userModel.count; ++i) {
                if (userModel.data(userModel.index(i, 0), 257) === userModel.lastUser) {
                    idx = i;
                    break;
                }
            }
        }
        currentUserIndex = idx;
    }

    function nextUser() {
        if (userModel.count <= 1 || switchUserAnim.running) return;
        nextUserIndexTarget = (currentUserIndex + 1) % userModel.count;
        switchUserAnim.restart();
    }

    function prevUser() {
        if (userModel.count <= 1 || switchUserAnim.running) return;
        nextUserIndexTarget = (currentUserIndex - 1 + userModel.count) % userModel.count;
        switchUserAnim.restart();
    }

    function submitLogin() {
        if (passwordField.text.length === 0 || root.loggingIn) return;
        root.loginFailed = false;
        root.loggingIn = true;
        sddm.login(root.currentUserName, passwordField.text, sessionMenu.currentIndex);
    }

    onInputActiveChanged: {
        if (inputActive) {
            passwordField.forceActiveFocus();
            idleTimer.restart();
        } else {
            idleCapture.forceActiveFocus();
            passwordField.text = "";
            root.loginFailed = false;
            root.loggingIn = false;
        }
    }

    // Auto-return to idle clock after 15s when input is empty and session menu is closed
    Timer {
        id: idleTimer
        interval: 15000
        running: root.inputActive && passwordField.text.length === 0 && !root.loggingIn && !sessionMenu.popup.visible
        repeat: false
        onTriggered: {
            root.inputActive = false;
        }
    }

    // Smooth transition animation for switching users
    SequentialAnimation {
        id: switchUserAnim
        ParallelAnimation {
            NumberAnimation { target: innerAuthLayout; property: "opacity"; to: 0.0; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: innerAuthLayout; property: "scale"; to: 0.96; duration: 140; easing.type: Easing.OutCubic }
        }
        ScriptAction {
            script: {
                root.currentUserIndex = root.nextUserIndexTarget;
                passwordField.text = "";
                root.loginFailed = false;
                root.loggingIn = false;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: innerAuthLayout; property: "opacity"; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: innerAuthLayout; property: "scale"; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    // Capture global key presses while idle to activate input mode
    Item {
        id: idleCapture
        anchors.fill: parent
        focus: !root.inputActive
        Keys.onPressed: (event) => {
            if (!root.inputActive) {
                let isPrintable = event.text.length === 1
                    && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                    && event.key !== Qt.Key_Escape
                    && event.key !== Qt.Key_Return
                    && event.key !== Qt.Key_Enter
                    && event.key !== Qt.Key_Tab
                    && event.key !== Qt.Key_Backtab
                    && event.key !== Qt.Key_Backspace;
                root.inputActive = true;
                if (isPrintable) {
                    passwordField.text = event.text;
                    passwordField.cursorPosition = passwordField.text.length;
                }
                event.accepted = true;
            }
        }
    }

    // SDDM Connections for error handling
    Connections {
        target: sddm
        function onLoginFailed() {
            passwordField.text = "";
            root.loggingIn = false;
            root.loginFailed = true;
            shakeAnim.restart();
            errorResetTimer.restart();
            passwordField.forceActiveFocus();
        }
        function onLoginSucceeded() {
            root.loggingIn = false;
            root.loginFailed = false;
        }
    }

    Timer {
        id: errorResetTimer
        interval: 3500
        onTriggered: {
            if (passwordField.text.length === 0) {
                root.loginFailed = false;
            }
        }
    }

    // 1. BACKGROUND & DYNAMIC BLUR (Clock-only radial blur on idle, full-screen blur on login)
    Item {
        id: bgLayer
        anchors.fill: parent
        clip: true

        property real bgBlur: root.inputActive ? 1.0 : 0.0
        Behavior on bgBlur { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

        Image {
            id: bgWallpaper
            anchors.fill: parent
            anchors.margins: -48 * root.sc
            source: config.background
            fillMode: Image.PreserveAspectCrop
            visible: true
        }

        // Soft feathered radial mask centered behind the idle clock & date
        Item {
            id: clockBlurMaskContainer
            anchors.fill: bgWallpaper
            visible: false
            layer.enabled: true

            Canvas {
                id: clockBlurMaskCanvas
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -40 * root.sc
                width: 960 * root.sc
                height: 520 * root.sc
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.save();
                    ctx.translate(width / 2, height / 2);
                    ctx.scale(1.0, height / Math.max(1, width));
                    let r = width / 2;
                    let grad = ctx.createRadialGradient(0, 0, 0, 0, 0, r);
                    grad.addColorStop(0.0, "rgba(0, 0, 0, 1.0)");
                    grad.addColorStop(0.25, "rgba(0, 0, 0, 0.88)");
                    grad.addColorStop(0.48, "rgba(0, 0, 0, 0.55)");
                    grad.addColorStop(0.70, "rgba(0, 0, 0, 0.22)");
                    grad.addColorStop(0.86, "rgba(0, 0, 0, 0.06)");
                    grad.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                    ctx.fillStyle = grad;
                    ctx.fillRect(-r, -r, r * 2, r * 2);
                    ctx.restore();
                }
            }
        }

        // Idle clock-only halo blur
        MultiEffect {
            anchors.fill: bgWallpaper
            source: bgWallpaper
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 48 * root.sc
            blur: 0.65
            maskEnabled: true
            maskSource: clockBlurMaskContainer
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.5
            opacity: 1.0 - bgLayer.bgBlur
            visible: opacity > 0.01
        }

        // Matching subtle radial scrim behind the idle clock & date
        Canvas {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40 * root.sc
            width: 960 * root.sc
            height: 520 * root.sc
            opacity: 1.0 - bgLayer.bgBlur
            visible: opacity > 0.01
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.save();
                ctx.translate(width / 2, height / 2);
                ctx.scale(1.0, height / Math.max(1, width));
                let r = width / 2;
                let grad = ctx.createRadialGradient(0, 0, 0, 0, 0, r);
                grad.addColorStop(0.0, "rgba(0, 0, 0, 0.24)");
                grad.addColorStop(0.35, "rgba(0, 0, 0, 0.14)");
                grad.addColorStop(0.65, "rgba(0, 0, 0, 0.05)");
                grad.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                ctx.fillStyle = grad;
                ctx.fillRect(-r, -r, r * 2, r * 2);
                ctx.restore();
            }
        }

        // Full-screen blur on login
        MultiEffect {
            anchors.fill: bgWallpaper
            source: bgWallpaper
            autoPaddingEnabled: false
            blurEnabled: bgLayer.bgBlur > 0.01
            blurMax: 64 * root.sc
            blur: bgLayer.bgBlur
            opacity: bgLayer.bgBlur
            visible: bgLayer.bgBlur > 0.01
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.34 * bgLayer.bgBlur
        }

        // Subtle semantic failure tint
        Rectangle {
            anchors.fill: parent
            color: Colors.red
            opacity: root.loginFailed ? 0.06 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
    }

    // Click anywhere on backdrop to activate input mode or refocus password field
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            if (!root.inputActive) {
                root.inputActive = true;
            } else {
                passwordField.forceActiveFocus();
                idleTimer.restart();
            }
        }
    }

    // 2. MAIN CONTENT LAYER (Cross-fading Clock & Auth)
    Item {
        anchors.fill: parent

        // --- CLOCK MODULE (Idle State) ---
        ColumnLayout {
            id: clockModule
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.inputActive ? (-120 * root.sc) : (-40 * root.sc)
            spacing: -10 * root.sc

            opacity: root.inputActive ? 0.0 : 1.0
            scale: root.inputActive ? 0.96 : 1.0
            visible: opacity > 0.01

            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 0

                Text {
                    id: clockHours
                    font.family: "SF Pro Display"
                    font.pixelSize: 140 * root.sc
                    font.weight: Font.Bold
                    color: Qt.alpha(Colors.text, 0.80)
                }

                Text {
                    text: ":"
                    font.family: "SF Pro Display"
                    font.pixelSize: 140 * root.sc
                    font.weight: Font.Bold
                    opacity: 0.5
                    color: Qt.alpha(Colors.text, 0.80)
                }

                Text {
                    id: clockMinutes
                    font.family: "SF Pro Display"
                    font.pixelSize: 140 * root.sc
                    font.weight: Font.Bold
                    color: Qt.alpha(Colors.text, 0.80)
                }
            }

            Text {
                id: dateText
                Layout.alignment: Qt.AlignHCenter
                font.family: "SF Pro Text"
                font.pixelSize: 22 * root.sc
                font.weight: Font.Bold
                color: Qt.alpha(Colors.text, 0.80)
            }

            Timer {
                interval: 1000
                running: true
                repeat: true
                triggeredOnStart: true
                onTriggered: {
                    let d = new Date();
                    clockHours.text = Qt.formatDateTime(d, "hh");
                    clockMinutes.text = Qt.formatDateTime(d, "mm");
                    dateText.text = Qt.formatDateTime(d, "dddd, MMMM dd");
                }
            }
        }

        // --- AUTHENTICATION MODULE (Input State) ---
        RowLayout {
            id: authContainer
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.inputActive ? (-24 * root.sc) : (16 * root.sc)
            spacing: 16 * root.sc

            opacity: root.inputActive ? 1.0 : 0.0
            scale: root.inputActive ? 1.0 : 0.96
            visible: opacity > 0.001 || root.inputActive

            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            // Left User Switcher Arrow
            Rectangle {
                Layout.preferredWidth: 36 * root.sc
                Layout.preferredHeight: 36 * root.sc
                Layout.alignment: Qt.AlignVCenter
                radius: 8 * root.sc
                visible: userModel.count > 1
                color: leftArrowMa.containsMouse ? Qt.alpha(Colors.base, 0.60) : Qt.alpha(Colors.base, 0.35)
                border.width: Math.max(1, 1 * root.sc)
                border.color: leftArrowMa.containsMouse ? Qt.alpha(Colors.mauve, 0.35) : Qt.alpha(Colors.text, 0.10)
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: "SF Pro "
                    font.pixelSize: 15 * root.sc
                    color: leftArrowMa.containsMouse ? Colors.text : Colors.subtext0
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                MouseArea {
                    id: leftArrowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.prevUser()
                }
            }

            // Frosted Auth Card (matching LockAuthView.qml)
            Rectangle {
                id: authCard
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: innerAuthLayout.implicitWidth + (48 * root.sc)
                Layout.preferredHeight: innerAuthLayout.implicitHeight + (40 * root.sc)
                radius: 13 * root.sc
                clip: true

                color: Qt.alpha(Colors.base, 0.42)
                border.width: Math.max(1, 1 * root.sc)
                border.color: root.loginFailed
                    ? Qt.alpha(Colors.red, 0.35)
                    : (root.loggingIn ? Qt.alpha(Colors.peach, 0.35) : Qt.alpha(Colors.text, 0.10))

                Behavior on border.color { ColorAnimation { duration: 160 } }

                // Absorb clicks inside the card
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        passwordField.forceActiveFocus();
                        idleTimer.restart();
                    }
                }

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
                            color: root.loginFailed
                                ? Qt.alpha(Colors.red, 0.55)
                                : (root.loggingIn ? Qt.alpha(Colors.peach, 0.55) : Qt.alpha(Colors.mauve, 0.45))
                        }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                RowLayout {
                    id: innerAuthLayout
                    anchors.centerIn: parent
                    spacing: 24 * root.sc

                    // Avatar (rounded square matching LockAuthView.qml)
                    Item {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 108 * root.sc
                        Layout.preferredHeight: 108 * root.sc

                        Rectangle {
                            id: avatarMask
                            anchors.fill: parent
                            radius: 10 * root.sc
                            color: "black"
                            visible: false
                            layer.enabled: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 10 * root.sc
                            color: Qt.alpha(Colors.crust, 0.55)
                            visible: avatarImage.status !== Image.Ready

                            Text {
                                anchors.centerIn: parent
                                text: "󰄽"
                                font.family: "SF Pro "
                                font.pixelSize: 44 * root.sc
                                color: Colors.subtext0
                            }
                        }

                        Image {
                            id: avatarImage
                            anchors.fill: parent
                            source: "/usr/share/sddm/faces/" + root.currentUserName + ".face.icon"
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                            asynchronous: true
                            onStatusChanged: {
                                if (status === Image.Error) source = "";
                            }
                        }

                        MultiEffect {
                            anchors.fill: avatarImage
                            source: avatarImage
                            maskEnabled: true
                            maskSource: avatarMask
                            visible: avatarImage.status === Image.Ready
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 10 * root.sc
                            color: "transparent"
                            border.color: root.loginFailed
                                ? Qt.alpha(Colors.red, 0.55)
                                : (root.loggingIn ? Qt.alpha(Colors.peach, 0.55) : Qt.alpha(Colors.text, 0.14))
                            border.width: Math.max(1, 1 * root.sc)
                            Behavior on border.color { ColorAnimation { duration: 160 } }
                        }
                    }

                    // User Details & Password Input
                    ColumnLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 10 * root.sc

                        // Username + Status Badge
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            spacing: 10 * root.sc

                            Text {
                                text: root.currentUserName
                                font.family: "SF Compact Display"
                                font.pixelSize: 22 * root.sc
                                font.weight: Font.Bold
                                color: Colors.text
                            }

                            Rectangle {
                                Layout.preferredHeight: 22 * root.sc
                                Layout.preferredWidth: statusRow.implicitWidth + (14 * root.sc)
                                radius: 6 * root.sc
                                color: root.loginFailed
                                    ? Qt.alpha(Colors.red, 0.14)
                                    : (root.loggingIn ? Qt.alpha(Colors.peach, 0.14) : Qt.alpha(Colors.mauve, 0.12))
                                border.width: Math.max(1, 1 * root.sc)
                                border.color: root.loginFailed
                                    ? Qt.alpha(Colors.red, 0.35)
                                    : (root.loggingIn ? Qt.alpha(Colors.peach, 0.35) : Qt.alpha(Colors.mauve, 0.25))
                                Behavior on color { ColorAnimation { duration: 160 } }
                                Behavior on border.color { ColorAnimation { duration: 160 } }

                                RowLayout {
                                    id: statusRow
                                    anchors.centerIn: parent
                                    spacing: 5 * root.sc

                                    Text {
                                        text: root.loggingIn ? "󰌿" : "󰌾"
                                        font.family: "SF Pro "
                                        font.pixelSize: 11 * root.sc
                                        color: root.loginFailed
                                            ? Colors.red
                                            : (root.loggingIn ? Colors.peach : Colors.mauve)
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }

                                    Text {
                                        font.family: "SF Compact Text"
                                        font.pixelSize: 10 * root.sc
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1.0
                                        color: root.loginFailed
                                            ? Colors.red
                                            : (root.loggingIn ? Colors.peach : Colors.mauve)
                                        text: root.loginFailed
                                            ? "LOGIN FAILED"
                                            : (root.loggingIn ? "AUTHENTICATING..." : (passwordField.text.length > 0 ? "ENTER PASSWORD" : "SIGN IN"))
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }
                                }
                            }
                        }

                        // Recessed Password Well
                        Rectangle {
                            id: passwordWell
                            Layout.alignment: Qt.AlignLeft
                            Layout.preferredWidth: 268 * root.sc
                            Layout.preferredHeight: 44 * root.sc
                            radius: 8 * root.sc
                            clip: true

                            color: root.loginFailed ? Qt.alpha(Colors.red, 0.12) : Qt.alpha(Colors.crust, 0.38)
                            border.width: Math.max(1, 1 * root.sc)
                            border.color: {
                                if (root.loginFailed) return Qt.alpha(Colors.red, 0.55);
                                if (root.loggingIn) return Qt.alpha(Colors.peach, 0.50);
                                if (passwordField.text.length > 0) return Qt.alpha(Colors.mauve, 0.40);
                                return Qt.alpha(Colors.text, 0.12);
                            }

                            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            transform: Translate { id: shakeTranslate; x: 0 }

                            SequentialAnimation {
                                id: shakeAnim
                                NumberAnimation { target: shakeTranslate; property: "x"; from: 0; to: -7 * root.sc; duration: 70; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shakeTranslate; property: "x"; from: -7 * root.sc; to: 7 * root.sc; duration: 70; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shakeTranslate; property: "x"; from: 7 * root.sc; to: 0; duration: 70; easing.type: Easing.OutCubic }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Enter password..."
                                font.family: "SF Compact Text"
                                font.pixelSize: 13 * root.sc
                                font.weight: Font.Medium
                                color: Qt.alpha(Colors.subtext0, 0.55)
                                visible: passwordField.text.length === 0 && !passwordField.inputMethodComposing && !root.loggingIn
                            }

                            TextInput {
                                id: passwordField
                                anchors.fill: parent
                                anchors.leftMargin: 16 * root.sc
                                anchors.rightMargin: 16 * root.sc
                                verticalAlignment: TextInput.AlignVCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                clip: true
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                font.family: "JetBrainsMono"
                                font.pixelSize: 20 * root.sc
                                font.weight: Font.Bold
                                color: root.loginFailed ? Colors.red : (root.loggingIn ? Colors.peach : Colors.text)
                                selectionColor: Qt.alpha(Colors.mauve, 0.35)
                                selectedTextColor: Colors.text
                                enabled: !root.loggingIn

                                Keys.onEscapePressed: {
                                    root.inputActive = false;
                                }

                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Tab) {
                                        root.nextUser();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Backtab) {
                                        root.prevUser();
                                        event.accepted = true;
                                    }
                                }

                                onAccepted: {
                                    root.submitLogin();
                                }

                                onTextChanged: {
                                    idleTimer.restart();
                                    if (root.loginFailed && text.length > 0) {
                                        root.loginFailed = false;
                                    }
                                }
                            }
                        }

                        // Compact Keycap Hints
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            spacing: 12 * root.sc

                            RowLayout {
                                spacing: 5 * root.sc
                                Rectangle {
                                    Layout.preferredWidth: enterKeyText.implicitWidth + (10 * root.sc)
                                    Layout.preferredHeight: 18 * root.sc
                                    radius: 5 * root.sc
                                    color: Qt.alpha(Colors.crust, 0.40)
                                    border.width: Math.max(1, 1 * root.sc)
                                    border.color: Qt.alpha(Colors.text, 0.12)
                                    Text {
                                        id: enterKeyText
                                        anchors.centerIn: parent
                                        text: "Enter"
                                        font.family: "JetBrainsMono"
                                        font.pixelSize: 10 * root.sc
                                        color: Colors.subtext0
                                    }
                                }
                                Text {
                                    text: "Sign in"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: 11 * root.sc
                                    color: Qt.alpha(Colors.subtext0, 0.70)
                                }
                            }

                            RowLayout {
                                spacing: 5 * root.sc
                                Rectangle {
                                    Layout.preferredWidth: escKeyText.implicitWidth + (10 * root.sc)
                                    Layout.preferredHeight: 18 * root.sc
                                    radius: 5 * root.sc
                                    color: Qt.alpha(Colors.crust, 0.40)
                                    border.width: Math.max(1, 1 * root.sc)
                                    border.color: Qt.alpha(Colors.text, 0.12)
                                    Text {
                                        id: escKeyText
                                        anchors.centerIn: parent
                                        text: "Esc"
                                        font.family: "JetBrainsMono"
                                        font.pixelSize: 10 * root.sc
                                        color: Colors.subtext0
                                    }
                                }
                                Text {
                                    text: "Idle"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: 11 * root.sc
                                    color: Qt.alpha(Colors.subtext0, 0.70)
                                }
                            }

                            RowLayout {
                                spacing: 5 * root.sc
                                visible: userModel.count > 1
                                Rectangle {
                                    Layout.preferredWidth: tabKeyText.implicitWidth + (10 * root.sc)
                                    Layout.preferredHeight: 18 * root.sc
                                    radius: 5 * root.sc
                                    color: Qt.alpha(Colors.crust, 0.40)
                                    border.width: Math.max(1, 1 * root.sc)
                                    border.color: Qt.alpha(Colors.text, 0.12)
                                    Text {
                                        id: tabKeyText
                                        anchors.centerIn: parent
                                        text: "Tab"
                                        font.family: "JetBrainsMono"
                                        font.pixelSize: 10 * root.sc
                                        color: Colors.subtext0
                                    }
                                }
                                Text {
                                    text: "User"
                                    font.family: "SF Compact Text"
                                    font.pixelSize: 11 * root.sc
                                    color: Qt.alpha(Colors.subtext0, 0.70)
                                }
                            }
                        }
                    }
                }
            }

            // Right User Switcher Arrow
            Rectangle {
                Layout.preferredWidth: 36 * root.sc
                Layout.preferredHeight: 36 * root.sc
                Layout.alignment: Qt.AlignVCenter
                radius: 8 * root.sc
                visible: userModel.count > 1
                color: rightArrowMa.containsMouse ? Qt.alpha(Colors.base, 0.60) : Qt.alpha(Colors.base, 0.35)
                border.width: Math.max(1, 1 * root.sc)
                border.color: rightArrowMa.containsMouse ? Qt.alpha(Colors.mauve, 0.35) : Qt.alpha(Colors.text, 0.10)
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: "SF Pro "
                    font.pixelSize: 15 * root.sc
                    color: rightArrowMa.containsMouse ? Colors.text : Colors.subtext0
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                MouseArea {
                    id: rightArrowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.nextUser()
                }
            }
        }
    }

    // 3. BOTTOM CONTROLS (Session Switcher & Power Pill)
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 40 * root.sc
        spacing: 12 * root.sc

        // Session Switcher Pill
        ComboBox {
            id: sessionMenu
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 196 * root.sc
            Layout.preferredHeight: 38 * root.sc
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex
            font.family: "SF Compact Text"
            font.pixelSize: 12 * root.sc
            font.weight: Font.Bold

            background: Rectangle {
                color: (sessionMenu.hovered || sessionMenu.popup.visible)
                    ? Qt.alpha(Colors.base, 0.88)
                    : Qt.alpha(Colors.base, 0.80)
                radius: 8 * root.sc
                border.width: Math.max(1, 1 * root.sc)
                border.color: (sessionMenu.hovered || sessionMenu.popup.visible)
                    ? Qt.alpha(Colors.mauve, 0.32)
                    : Qt.alpha(Colors.text, 0.10)

                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on border.color { ColorAnimation { duration: 160 } }
            }

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12 * root.sc
                anchors.rightMargin: 28 * root.sc
                spacing: 7 * root.sc

                Text {
                    text: "󰧨"
                    font.family: "SF Pro "
                    font.pixelSize: 15 * root.sc
                    color: (sessionMenu.hovered || sessionMenu.popup.visible) ? Colors.mauve : Colors.subtext0
                    Behavior on color { ColorAnimation { duration: 160 } }
                }

                Text {
                    Layout.fillWidth: true
                    text: sessionMenu.currentText
                    color: Colors.text
                    font: sessionMenu.font
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }

            indicator: Text {
                x: sessionMenu.width - width - (12 * root.sc)
                y: (sessionMenu.height - height) / 2
                text: ""
                font.family: "SF Pro "
                font.pixelSize: 11 * root.sc
                color: (sessionMenu.hovered || sessionMenu.popup.visible) ? Colors.text : Colors.subtext0
                rotation: sessionMenu.popup.visible ? 180 : 0
                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }

            popup: Popup {
                id: sessionPopup
                y: -(height + (8 * root.sc))
                width: sessionMenu.width
                padding: 6 * root.sc
                transformOrigin: Item.Bottom

                enter: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 0.0
                            to: 1.0
                            duration: 170
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            property: "scale"
                            from: 0.95
                            to: 1.0
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                exit: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 1.0
                            to: 0.0
                            duration: 120
                            easing.type: Easing.InCubic
                        }
                        NumberAnimation {
                            property: "scale"
                            from: 1.0
                            to: 0.96
                            duration: 120
                            easing.type: Easing.InCubic
                        }
                    }
                }

                background: Rectangle {
                    color: Qt.alpha(Colors.base, 0.90)
                    radius: 12 * root.sc
                    border.width: Math.max(1, 1 * root.sc)
                    border.color: Qt.alpha(Colors.text, 0.12)
                    clip: true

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
                            GradientStop { position: 0.5; color: Qt.alpha(Colors.mauve, 0.55) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                }

                onOpened: sessionList.hoveredIndex = -1

                contentItem: ListView {
                    id: sessionList
                    property int hoveredIndex: -1
                    clip: true
                    implicitHeight: Math.min(contentHeight, 220 * root.sc)
                    spacing: 2 * root.sc
                    model: sessionMenu.popup.visible ? sessionMenu.delegateModel : null
                    currentIndex: hoveredIndex >= 0 ? hoveredIndex : sessionMenu.highlightedIndex
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: 150
                    highlightMoveVelocity: -1
                    highlightResizeDuration: 120

                    highlight: Rectangle {
                        radius: 7 * root.sc
                        color: Qt.alpha(Colors.mauve, 0.16)
                        border.width: Math.max(1, 1 * root.sc)
                        border.color: Qt.alpha(Colors.mauve, 0.30)
                    }

                    ScrollIndicator.vertical: ScrollIndicator {}
                }
            }

            delegate: ItemDelegate {
                id: sessionDelegate
                width: sessionMenu.popup.width - (12 * root.sc)
                height: 34 * root.sc
                padding: 8 * root.sc
                hoverEnabled: true
                highlighted: sessionMenu.highlightedIndex === index
                scale: down ? 0.97 : 1.0

                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                onHoveredChanged: {
                    if (hovered) {
                        sessionList.hoveredIndex = index;
                    } else if (sessionList.hoveredIndex === index) {
                        sessionList.hoveredIndex = -1;
                    }
                }

                contentItem: RowLayout {
                    spacing: 8 * root.sc

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        width: 4 * root.sc
                        height: (sessionMenu.currentIndex === index) ? 14 * root.sc : 0
                        radius: 2 * root.sc
                        color: Colors.mauve
                        opacity: (sessionMenu.currentIndex === index) ? 1.0 : 0.0
                        Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: model.name
                        color: (sessionDelegate.hovered || sessionDelegate.highlighted || sessionMenu.currentIndex === index)
                            ? Colors.mauve
                            : Colors.text
                        font: sessionMenu.font
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: (sessionDelegate.hovered || sessionDelegate.highlighted) ? 3 * root.sc : 0
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on leftPadding { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }
                }

                background: Rectangle {
                    radius: 7 * root.sc
                    color: "transparent"
                }
            }
        }

        // Power Actions Pill
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: 38 * root.sc
            Layout.preferredWidth: powerRow.implicitWidth + (8 * root.sc)
            radius: 8 * root.sc
            color: Qt.alpha(Colors.base, 0.80)
            border.width: Math.max(1, 1 * root.sc)
            border.color: Qt.alpha(Colors.text, 0.10)

            RowLayout {
                id: powerRow
                anchors.centerIn: parent
                spacing: 4 * root.sc

                // Suspend
                Rectangle {
                    Layout.preferredWidth: 30 * root.sc
                    Layout.preferredHeight: 30 * root.sc
                    radius: 6 * root.sc
                    visible: sddm.canSuspend
                    color: suspendMa.containsMouse ? Qt.alpha(Colors.mauve, 0.14) : "transparent"
                    border.width: Math.max(1, 1 * root.sc)
                    border.color: suspendMa.containsMouse ? Qt.alpha(Colors.mauve, 0.28) : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒲"
                        font.family: "SF Pro "
                        font.pixelSize: 16 * root.sc
                        color: suspendMa.containsMouse ? Colors.mauve : Colors.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: suspendMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: sddm.suspend()
                    }
                }

                // Hibernate
                Rectangle {
                    Layout.preferredWidth: 30 * root.sc
                    Layout.preferredHeight: 30 * root.sc
                    radius: 6 * root.sc
                    visible: sddm.canHibernate
                    color: hibernateMa.containsMouse ? Qt.alpha(Colors.peach, 0.14) : "transparent"
                    border.width: Math.max(1, 1 * root.sc)
                    border.color: hibernateMa.containsMouse ? Qt.alpha(Colors.peach, 0.28) : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.family: "SF Pro "
                        font.pixelSize: 15 * root.sc
                        color: hibernateMa.containsMouse ? Colors.peach : Colors.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: hibernateMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: sddm.hibernate()
                    }
                }

                // Reboot
                Rectangle {
                    Layout.preferredWidth: 30 * root.sc
                    Layout.preferredHeight: 30 * root.sc
                    radius: 6 * root.sc
                    visible: sddm.canReboot
                    color: rebootMa.containsMouse ? Qt.alpha(Colors.blue, 0.14) : "transparent"
                    border.width: Math.max(1, 1 * root.sc)
                    border.color: rebootMa.containsMouse ? Qt.alpha(Colors.blue, 0.28) : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰜉"
                        font.family: "SF Pro "
                        font.pixelSize: 16 * root.sc
                        color: rebootMa.containsMouse ? Colors.blue : Colors.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: rebootMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: sddm.reboot()
                    }
                }

                // Power Off
                Rectangle {
                    Layout.preferredWidth: 30 * root.sc
                    Layout.preferredHeight: 30 * root.sc
                    radius: 6 * root.sc
                    visible: sddm.canPowerOff
                    color: powerMa.containsMouse ? Qt.alpha(Colors.red, 0.14) : "transparent"
                    border.width: Math.max(1, 1 * root.sc)
                    border.color: powerMa.containsMouse ? Qt.alpha(Colors.red, 0.28) : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        font.family: "SF Pro "
                        font.pixelSize: 16 * root.sc
                        color: powerMa.containsMouse ? Colors.red : Colors.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    MouseArea {
                        id: powerMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: sddm.powerOff()
                    }
                }
            }
        }
    }
}
