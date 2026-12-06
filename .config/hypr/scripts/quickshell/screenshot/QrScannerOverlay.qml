import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: qrOverlay
    anchors.fill: parent

    required property var rootWindow
    required property var theme
    required property var paths

    function s(val) { return rootWindow.s(val); }

    ListModel { id: qrModel }

    component QrActionBtn: Rectangle {
        id: tBtn
        property string iconTxt: ""
        property bool isDanger: false
        property color hoverAccent: theme.text
        signal clicked()

        Layout.preferredWidth: s(28)
        Layout.preferredHeight: s(28)
        radius: s(7)

        color: tBtn.isDanger
            ? (maBtn.pressed ? Qt.alpha(theme.red, 0.34) : (maBtn.containsMouse ? Qt.alpha(theme.red, 0.22) : Qt.alpha(theme.red, 0.12)))
            : (maBtn.pressed ? Qt.alpha(theme.surface1, 0.85) : (maBtn.containsMouse ? Qt.alpha(theme.surface0, 0.78) : "transparent"))
        border.width: 1
        border.color: tBtn.isDanger
            ? (maBtn.containsMouse ? Qt.alpha(theme.red, 0.65) : Qt.alpha(theme.red, 0.30))
            : (maBtn.containsMouse ? Qt.alpha(theme.text, 0.12) : "transparent")
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }

        Text {
            anchors.centerIn: parent
            font.family: "SF Pro "
            text: tBtn.iconTxt
            color: tBtn.isDanger ? theme.red : (maBtn.containsMouse ? tBtn.hoverAccent : theme.text)
            font.pixelSize: s(15)
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        MouseArea {
            id: maBtn
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tBtn.clicked()
        }
    }

    // Detected QR Bounding Boxes
    Repeater {
        model: qrModel
        delegate: Rectangle {
            visible: opacity > 0
            opacity: (rootWindow.showQrPopup && model.qSuccess && model.qW > 0) ? 1.0 : 0.0
            property real pad: (rootWindow.showQrPopup && model.qSuccess) ? s(4) : 0
            x: model.qW > 0 ? (model.qX - pad) : model.qX
            y: model.qH > 0 ? (model.qY - pad) : model.qY
            width: model.qW > 0 ? (model.qW + (pad * 2)) : 0
            height: model.qH > 0 ? (model.qH + (pad * 2)) : 0
            color: Qt.alpha(theme.green, 0.16)
            border.color: theme.green
            border.width: s(2)
            radius: s(6)
            z: 34
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on pad { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }
    }

    // Precision Translucent QR Result Popups
    Repeater {
        model: qrModel
        delegate: Rectangle {
            id: qrPopupItem
            visible: opacity > 0
            opacity: (rootWindow.showQrPopup && !rootWindow.isSelecting) ? 1.0 : 0.0

            x: model.qTargetX
            y: model.qTargetY + (model.fitsTop ? (1.0 - opacity) * s(10) : -(1.0 - opacity) * s(10))

            width: qrPopupLayout.implicitWidth + s(20)
            height: s(42)
            radius: s(11)
            color: Qt.alpha(theme.base, 0.86)
            border.color: model.qSuccess ? Qt.alpha(theme.green, 0.50) : Qt.alpha(theme.red, 0.50)
            border.width: 1

            property bool isHovered: maHover.containsMouse
            scale: isHovered ? 1.0 : model.qBaseScale
            z: isHovered ? 100 : (40 - index)
            transformOrigin: Item.Center

            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            // Inset Top Semantic Hairline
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
                    GradientStop { position: 0.5; color: Qt.alpha(model.qSuccess ? theme.green : theme.red, 0.80) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            MouseArea { id: maHover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

            RowLayout {
                id: qrPopupLayout
                anchors.centerIn: parent
                spacing: s(6)

                Text {
                    font.family: "SF Pro "
                    text: model.qSuccess ? "󰄬" : "󰅙"
                    color: model.qSuccess ? theme.green : theme.red
                    font.pixelSize: s(14)
                    Layout.leftMargin: s(2)
                }

                Text {
                    text: model.qText
                    color: model.qSuccess ? theme.text : theme.red
                    font.family: "SF Compact Text"
                    font.pixelSize: s(13)
                    font.weight: Font.DemiBold
                    Layout.maximumWidth: s(380)
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }

                Rectangle {
                    visible: model.qSuccess
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: s(16)
                    color: Qt.alpha(theme.text, 0.10)
                }

                QrActionBtn {
                    visible: model.qSuccess
                    iconTxt: "󰆏"
                    hoverAccent: theme.green
                    onClicked: {
                        Quickshell.execDetached(["bash", "-c", `echo -n '${model.qText.replace(/'/g, "'\\''")}' | wl-copy`]);
                        rootWindow.showQrPopup = false;
                    }
                }

                QrActionBtn {
                    visible: model.qSuccess && (model.qText.startsWith("http://") || model.qText.startsWith("https://"))
                    iconTxt: "󰌹"
                    hoverAccent: theme.blue
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", model.qText]);
                        Qt.quit();
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: s(16)
                    color: Qt.alpha(theme.text, 0.10)
                }

                QrActionBtn {
                    iconTxt: "󰅖"
                    isDanger: true
                    onClicked: rootWindow.showQrPopup = false
                }
            }
        }
    }

    Process {
        id: qrReaderProcess
        property string accumulated: ""
        command: ["cat", paths.getRunDir("screenshot") + "/qr_result"]
        stdout: SplitParser { splitMarker: ""; onRead: data => qrReaderProcess.accumulated += data }

        onExited: (exitCode) => {
            let res = qrReaderProcess.accumulated.trim();
            qrReaderProcess.accumulated = "";
            rootWindow.isScanningQr = false;
            qrModel.clear();

            if (exitCode !== 0 || res === "") {
                qrModel.append({
                    qX: rootWindow.selX + (rootWindow.selW / 2), qY: rootWindow.selY + (rootWindow.selH / 2), qW: 0, qH: 0,
                    qText: "Scan timed out or failed.", qSuccess: false,
                    qTargetX: rootWindow.selX + (rootWindow.selW / 2) - s(100), qTargetY: rootWindow.selY + (rootWindow.selH / 2),
                    qBaseScale: 1.0, fitsTop: false
                });
                rootWindow.isQrSuccess = false;
                rootWindow.showQrPopup = true;
                return;
            }

            let lines = res.split('\n');
            let anySuccess = false;
            let qrs = [];

            for (let i = 0; i < lines.length; i++) {
                let line = lines[i].trim();
                if (line === "") continue;
                let delimiterIdx = line.indexOf('|||');
                if (delimiterIdx === -1) continue;

                let coordStr = line.substring(0, delimiterIdx);
                let actualText = line.substring(delimiterIdx + 3).replace(/\\n/g, '\n').replace(/\\\\/g, '\\');
                let coords = coordStr.split(',');

                if (coords.length === 4 && !isNaN(parseInt(coords[0]))) {
                    let x = parseInt(coords[0]); let y = parseInt(coords[1]); let w = parseInt(coords[2]); let h = parseInt(coords[3]);

                    let successState = !(actualText === "NOT_FOUND" || actualText.startsWith("ERROR:"));
                    if (successState) anySuccess = true;
                    let cleanText = successState ? actualText.replace(/^QR-Code:/, "") : (actualText === "NOT_FOUND" ? "No QR code found." : actualText);

                    let estTextWidth = Math.min(s(380), cleanText.length * s(8.0));
                    let pw = estTextWidth + (successState ? s(130) : s(56));
                    let ph = s(42);
                    let absX = rootWindow.selX + x; let absY = rootWindow.selY + y;
                    let cx = absX + (w / 2);
                    let fitsTop = (absY - ph - s(12)) >= rootWindow.selY;
                    let idealX = cx - (pw / 2);
                    let targetX = Math.max(s(10), Math.min(rootWindow.width - pw - s(10), idealX));
                    let targetY = fitsTop ? (absY - ph - s(12)) : (absY + h + s(12));

                    qrs.push({ qX: absX, qY: absY, qW: w, qH: h, qText: cleanText, qSuccess: successState, pw: pw, ph: ph, targetX: targetX, targetY: targetY, cx: targetX + (pw / 2), cy: targetY + (ph / 2), scale: 1.0, fitsTop: fitsTop });
                }
            }

            for (let pass = 0; pass < 5; pass++) {
                for (let i = 0; i < qrs.length; i++) {
                    for (let j = i + 1; j < qrs.length; j++) {
                        let A = qrs[i]; let B = qrs[j];
                        let dx = Math.abs(A.cx - B.cx); let dy = Math.abs(A.cy - B.cy);
                        let req_x = (A.pw * A.scale + B.pw * B.scale) / 2 + s(10);
                        let req_y = (A.ph * A.scale + B.ph * B.scale) / 2 + s(10);

                        if (dx < req_x && dy < req_y) {
                            let factorX = dx > 0 ? (dx - s(10)) * 2 / (A.pw + B.pw) : 0;
                            let factorY = dy > 0 ? (dy - s(10)) * 2 / (A.ph + B.ph) : 0;
                            let maxFactor = Math.max(factorX, factorY);
                            maxFactor = Math.max(0.35, maxFactor);
                            A.scale = Math.min(A.scale, maxFactor); B.scale = Math.min(B.scale, maxFactor);
                        }
                    }
                }
            }

            if (qrs.length === 0) {
                qrModel.append({
                    qX: rootWindow.selX + (rootWindow.selW / 2), qY: rootWindow.selY + (rootWindow.selH / 2), qW: 0, qH: 0,
                    qText: "No QR code found.", qSuccess: false,
                    qTargetX: rootWindow.selX + (rootWindow.selW / 2) - s(100), qTargetY: rootWindow.selY + (rootWindow.selH / 2),
                    qBaseScale: 1.0, fitsTop: false
                });
            } else {
                for (let i = 0; i < qrs.length; i++) {
                    qrModel.append({ qX: qrs[i].qX, qY: qrs[i].qY, qW: qrs[i].qW, qH: qrs[i].qH, qText: qrs[i].qText, qSuccess: qrs[i].qSuccess, qTargetX: qrs[i].targetX, qTargetY: qrs[i].targetY, qBaseScale: qrs[i].scale, fitsTop: qrs[i].fitsTop });
                }
            }

            rootWindow.isQrSuccess = anySuccess;
            rootWindow.showQrPopup = true;
            Quickshell.execDetached(["bash", "-c", "rm -f " + paths.getRunDir("screenshot") + "/qr_result"]);
        }
    }

    Timer {
        id: qrWaitTimer
        interval: 1200
        repeat: false
        onTriggered: qrReaderProcess.running = true
    }

    function stopWaitTimer() {
        qrWaitTimer.stop();
    }

    function performQrScan() {
        Quickshell.execDetached(["bash", "-c", "rm -f " + paths.getRunDir("screenshot") + "/qr_result"]);
        rootWindow.isScanningQr = true; rootWindow.showQrPopup = false; qrModel.clear();
        let cmd = `bash ~/.config/hypr/scripts/screenshot.sh --geometry "${rootWindow.geometryString}" --scan-qr`;
        Quickshell.execDetached(["bash", "-c", cmd]);
        qrWaitTimer.start();
    }
}
