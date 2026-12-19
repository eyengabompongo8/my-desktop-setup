import QtQuick

Item {
    id: bucket

    property real value: 0.0
    property real wavePhase: 0.0
    property bool animateWave: true
    property real scaleFactor: 1.0

    property color cardBg: "#1e1e2e"
    property color hairline: "#1acdd6f4"
    property color fillColor: "#cba6f7"
    property color textColor: "#cdd6f4"
    property color subtextColor: "#a6adc8"
    property color crustColor: "#11111b"

    property string iconFont: "Font Awesome 6 Free Solid"
    property string icon: ""
    property string title: ""
    property string valueText: ""
    property string subText: ""

    readonly property real fillRatio: Math.max(0.0, Math.min(1.0, bucket.value))
    readonly property real fillY: height * (1.0 - fillRatio)
    readonly property real waveAmp: (fillRatio < 0.99 && fillRatio > 0.01)
        ? (6.0 * scaleFactor) * Math.sin(fillRatio * Math.PI)
        : 0
    readonly property real waveCenterOffset: 0.375 * waveAmp * (Math.sin(wavePhase) - Math.cos(wavePhase))

    onWavePhaseChanged: {
        if (animateWave && value > 0) fluidCanvas.requestPaint();
    }
    onValueChanged: fluidCanvas.requestPaint()
    onFillColorChanged: fluidCanvas.requestPaint()
    onWidthChanged: fluidCanvas.requestPaint()
    onHeightChanged: fluidCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        radius: 12 * bucket.scaleFactor
        color: bucket.cardBg
        border.width: 1
        border.color: bucket.hairline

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
                GradientStop { position: 0.5; color: Qt.alpha(bucket.fillColor, 0.55) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    Canvas {
        id: fluidCanvas
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            let ctx = getContext("2d");
            let w = width;
            let h = height;
            if (w <= 0 || h <= 0) return;
            ctx.clearRect(0, 0, w, h);
            if (bucket.fillRatio <= 0.002) return;

            ctx.save();
            let r = 12 * bucket.scaleFactor;
            ctx.beginPath();
            ctx.moveTo(r, 0);
            ctx.lineTo(w - r, 0);
            ctx.quadraticCurveTo(w, 0, w, r);
            ctx.lineTo(w, h - r);
            ctx.quadraticCurveTo(w, h, w - r, h);
            ctx.lineTo(r, h);
            ctx.quadraticCurveTo(0, h, 0, h - r);
            ctx.lineTo(0, r);
            ctx.quadraticCurveTo(0, 0, r, 0);
            ctx.closePath();
            ctx.clip();

            let fy = bucket.fillY;
            ctx.beginPath();
            ctx.moveTo(0, fy);
            if (bucket.waveAmp > 0) {
                let cp1y = fy + Math.sin(bucket.wavePhase) * bucket.waveAmp;
                let cp2y = fy + Math.cos(bucket.wavePhase + Math.PI) * bucket.waveAmp;
                ctx.bezierCurveTo(w * 0.33, cp2y, w * 0.66, cp1y, w, fy);
            } else {
                ctx.lineTo(w, fy);
            }
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.closePath();

            let grad = ctx.createLinearGradient(0, 0, 0, h);
            grad.addColorStop(0, Qt.lighter(bucket.fillColor, 1.22).toString());
            grad.addColorStop(1, bucket.fillColor.toString());
            ctx.fillStyle = grad;
            ctx.globalAlpha = 0.92;
            ctx.fill();
            ctx.restore();
        }
    }

    // Light text layer (above liquid)
    Item {
        anchors.fill: parent
        anchors.margins: 12 * bucket.scaleFactor

        Text {
            id: topIcon
            anchors.top: parent.top
            anchors.left: parent.left
            text: bucket.icon
            font.family: bucket.iconFont
            font.pixelSize: 15 * bucket.scaleFactor
            color: bucket.subtextColor
        }

        Text {
            anchors.verticalCenter: topIcon.verticalCenter
            anchors.right: parent.right
            text: bucket.title
            font.family: "SF Compact Text"
            font.bold: true
            font.letterSpacing: 0.6
            font.pixelSize: 10 * bucket.scaleFactor
            color: bucket.subtextColor
        }

        Text {
            visible: bucket.subText !== ""
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.bottomMargin: 4 * bucket.scaleFactor
            text: bucket.subText
            font.family: "SF Compact Text"
            font.bold: true
            font.pixelSize: 11 * bucket.scaleFactor
            color: bucket.subtextColor
        }

        Text {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            text: bucket.valueText
            font.family: "SF Compact Display"
            font.weight: Font.Black
            font.pixelSize: 24 * bucket.scaleFactor
            color: bucket.textColor
        }
    }

    // Submerged dark text layer (clipped to liquid wave)
    Item {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.min(parent.height, Math.max(0, (parent.height * bucket.fillRatio) - bucket.waveCenterOffset))
        clip: true
        visible: bucket.fillRatio > 0.002

        Item {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: bucket.height
            anchors.margins: 12 * bucket.scaleFactor

            Text {
                id: subIcon
                anchors.top: parent.top
                anchors.left: parent.left
                text: bucket.icon
                font.family: bucket.iconFont
                font.pixelSize: 15 * bucket.scaleFactor
                color: Qt.alpha(bucket.crustColor, 0.72)
            }

            Text {
                anchors.verticalCenter: subIcon.verticalCenter
                anchors.right: parent.right
                text: bucket.title
                font.family: "SF Compact Text"
                font.bold: true
                font.letterSpacing: 0.6
                font.pixelSize: 10 * bucket.scaleFactor
                color: Qt.alpha(bucket.crustColor, 0.72)
            }

            Text {
                visible: bucket.subText !== ""
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.bottomMargin: 4 * bucket.scaleFactor
                text: bucket.subText
                font.family: "SF Compact Text"
                font.bold: true
                font.pixelSize: 11 * bucket.scaleFactor
                color: bucket.crustColor
            }

            Text {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                text: bucket.valueText
                font.family: "SF Compact Display"
                font.weight: Font.Black
                font.pixelSize: 24 * bucket.scaleFactor
                color: bucket.crustColor
            }
        }
    }
}
