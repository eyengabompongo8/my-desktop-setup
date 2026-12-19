//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../floating"

Item {
    id: root

    // =========================================================
    // --- MODULE CAPABILITIES EXPORT
    // =========================================================
    property int requestedLayoutTemplate: 1
    property string safeActiveEdge: typeof activeEdge !== "undefined" ? activeEdge : "left"
    property string iconFont: "Font Awesome 6 Free Solid"

    function s(val) {
        return typeof scaleFunc === "function" ? scaleFunc(val) : val;
    }

    property real baseW: s(376)
    property real baseL: s(248)

    property real preferredWidth: baseW
    property real preferredExtraLength: baseL

    // =========================================================
    // --- MATUGEN / CATPPUCCIN TOKENS
    // =========================================================
    property color cBase: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.base : "#1e1e2e"
    property color cMantle: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.mantle : "#181825"
    property color cCrust: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.crust : "#11111b"
    property color cSurface0: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.surface0 : "#313244"
    property color cText: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.text : "#cdd6f4"
    property color cSubtext0: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.subtext0 : "#a6adc8"
    property color cMauve: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.mauve : "#cba6f7"
    property color cGreen: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.green : "#a6e3a1"
    property color cPeach: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.peach : "#fab387"
    property color cRed: typeof mochaColors !== "undefined" && mochaColors ? mochaColors.red : "#f38ba8"

    readonly property color cardBg: Qt.alpha(root.cBase, 0.78)
    readonly property color hairline: Qt.alpha(root.cText, 0.10)

    readonly property bool widgetVisible: parent !== null && parent.visible !== undefined ? parent.visible : true

    property real globalWavePhase: 0.0
    NumberAnimation on globalWavePhase {
        from: 0
        to: Math.PI * 2
        duration: 1850
        loops: Animation.Infinite
        running: root.widgetVisible
    }

    // =========================================================
    // --- LIVE SYSTEM DATA
    // =========================================================
    Component.onCompleted: SysData.subscribe()
    Component.onDestruction: SysData.unsubscribe()

    property real rawCpu: isNaN(SysData.cpu) ? 0.0 : Math.max(0.0, Math.min(1.0, SysData.cpu / 100.0))
    property real cpuUsage: rawCpu
    Behavior on cpuUsage { NumberAnimation { duration: 750; easing.type: Easing.OutQuint } }

    property real rawTemp: isNaN(SysData.temp) ? 0.0 : SysData.temp
    property real tempC: rawTemp
    Behavior on tempC { NumberAnimation { duration: 750; easing.type: Easing.OutQuint } }

    property real rawRam: isNaN(SysData.ramPercent) ? 0.0 : Math.max(0.0, Math.min(1.0, SysData.ramPercent / 100.0))
    property real ramUsage: rawRam
    Behavior on ramUsage { NumberAnimation { duration: 750; easing.type: Easing.OutQuint } }

    property real rawRamGb: isNaN(SysData.ramGb) ? 0.0 : SysData.ramGb
    property real ramUsedGb: rawRamGb
    Behavior on ramUsedGb { NumberAnimation { duration: 750; easing.type: Easing.OutQuint } }

    property real netRx: isNaN(SysData.netRx) ? 0 : SysData.netRx
    property real netTx: isNaN(SysData.netTx) ? 0 : SysData.netTx
    readonly property string rxSpeedStr: root.formatBytes(netRx)
    readonly property string txSpeedStr: root.formatBytes(netTx)

    property real diskUsagePercent: 0.0
    Behavior on diskUsagePercent { NumberAnimation { duration: 750; easing.type: Easing.OutQuint } }
    property string diskUsageText: "..."

    function formatBytes(bytes) {
        if (bytes <= 0 || isNaN(bytes)) return "0 B/s";
        let k = 1024;
        let sizes = ["B/s", "KB/s", "MB/s", "GB/s"];
        let i = Math.min(sizes.length - 1, Math.floor(Math.log(bytes) / Math.log(k)));
        return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + " " + sizes[i];
    }

    Timer {
        id: diskTimer
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            diskProc.running = false;
            diskProc.running = true;
        }
    }

    Process {
        id: diskProc
        command: ["bash", "-c", "df -h ~ | awk 'NR==2{printf(\"%s;%s / %s\", $5, $3, $2)}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text ? this.text.trim() : "";
                if (!txt) return;
                let parts = txt.split(";");
                if (parts.length >= 2) {
                    let pct = parseFloat(parts[0].replace("%", ""));
                    if (!isNaN(pct)) root.diskUsagePercent = Math.max(0.0, Math.min(1.0, pct / 100.0));
                    root.diskUsageText = parts[1];
                }
            }
        }
    }

    // =========================================================
    // --- UI LAYOUT (COHESIVE MONOCHROME LIQUID BUCKETS)
    // =========================================================
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.s(6)
        spacing: root.s(8)

        // Minimal QS Header Bar (no LIVE pill)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.s(26)
            Layout.maximumHeight: root.s(26)
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(24)
                Layout.preferredHeight: root.s(24)
                radius: root.s(6)
                color: Qt.alpha(root.cMauve, 0.16)
                border.color: Qt.alpha(root.cMauve, 0.36)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "\uF2DB"
                    font.family: root.iconFont
                    font.pixelSize: root.s(11)
                    color: root.cMauve
                }
            }

            Text {
                text: "SYSTEM RESOURCES"
                font.family: "SF Pro Display"
                font.pixelSize: root.s(11.5)
                font.weight: Font.Black
                font.letterSpacing: 0.8
                color: root.cText
            }

            Item { Layout.fillWidth: true }
        }

        // Hairline Divider
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 1
            color: root.hairline
        }

        // Top Row: CPU / RAM / TEMP Liquid Buckets
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.s(8)

            LiquidBucket {
                Layout.fillWidth: true
                Layout.fillHeight: true
                scaleFactor: root.s(1)
                wavePhase: root.globalWavePhase
                animateWave: root.widgetVisible
                cardBg: root.cardBg
                hairline: root.hairline
                textColor: root.cText
                subtextColor: root.cSubtext0
                crustColor: root.cCrust
                fillColor: root.cpuUsage >= 0.85 ? root.cRed : Qt.lighter(root.cMauve, 1.32)
                value: root.cpuUsage
                icon: "\uF2DB"
                title: "CPU"
                valueText: Math.round(root.cpuUsage * 100) + "%"
            }

            LiquidBucket {
                Layout.fillWidth: true
                Layout.fillHeight: true
                scaleFactor: root.s(1)
                wavePhase: root.globalWavePhase + 0.9
                animateWave: root.widgetVisible
                cardBg: root.cardBg
                hairline: root.hairline
                textColor: root.cText
                subtextColor: root.cSubtext0
                crustColor: root.cCrust
                fillColor: root.ramUsage >= 0.85 ? root.cRed : Qt.lighter(root.cMauve, 1.15)
                value: root.ramUsage
                icon: "\uF538"
                title: "RAM"
                valueText: root.ramUsedGb.toFixed(1) + "G"
            }

            LiquidBucket {
                Layout.fillWidth: true
                Layout.fillHeight: true
                scaleFactor: root.s(1)
                wavePhase: root.globalWavePhase + 1.8
                animateWave: root.widgetVisible
                cardBg: root.cardBg
                hairline: root.hairline
                textColor: root.cText
                subtextColor: root.cSubtext0
                crustColor: root.cCrust
                fillColor: root.tempC >= 82 ? root.cRed : (root.tempC >= 70 ? root.cPeach : root.cMauve)
                value: Math.max(0.0, Math.min(1.0, root.tempC / 100.0))
                icon: "\uF2C9"
                title: "TEMP"
                valueText: Math.round(root.tempC) + "°"
            }
        }

        // Bottom Row: DISK Liquid Bucket + NETWORK Card
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.s(8)

            LiquidBucket {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                scaleFactor: root.s(1)
                wavePhase: root.globalWavePhase + 2.5
                animateWave: root.widgetVisible
                cardBg: root.cardBg
                hairline: root.hairline
                textColor: root.cText
                subtextColor: root.cSubtext0
                crustColor: root.cCrust
                fillColor: root.diskUsagePercent >= 0.90 ? root.cRed : Qt.darker(root.cMauve, 1.16)
                value: root.diskUsagePercent
                icon: "\uF0A0"
                title: "DISK"
                subText: root.diskUsageText
                valueText: Math.round(root.diskUsagePercent * 100) + "%"
            }

            // Network Card
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: root.s(12)
                color: root.cardBg
                border.width: 1
                border.color: root.hairline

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
                        GradientStop { position: 0.5; color: Qt.alpha(root.cMauve, 0.5) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: root.s(12)

                    Text {
                        id: netIcon
                        anchors.top: parent.top
                        anchors.left: parent.left
                        text: "\uF1EB"
                        font.family: root.iconFont
                        font.pixelSize: root.s(14)
                        color: root.cSubtext0
                    }

                    Text {
                        anchors.verticalCenter: netIcon.verticalCenter
                        anchors.right: parent.right
                        text: "NET"
                        font.family: "SF Compact Text"
                        font.bold: true
                        font.letterSpacing: 0.6
                        font.pixelSize: root.s(10)
                        color: root.cSubtext0
                    }

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: root.s(8)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.s(8)
                            Text {
                                text: "\uF063"
                                font.family: root.iconFont
                                font.pixelSize: root.s(13)
                                color: root.cGreen
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.rxSpeedStr
                                font.family: "JetBrainsMono"
                                font.bold: true
                                font.pixelSize: root.s(13.5)
                                color: root.cText
                                elide: Text.ElideRight
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.s(8)
                            Text {
                                text: "\uF062"
                                font.family: root.iconFont
                                font.pixelSize: root.s(13)
                                color: root.cPeach
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: root.txSpeedStr
                                font.family: "JetBrainsMono"
                                font.bold: true
                                font.pixelSize: root.s(13.5)
                                color: root.cText
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
