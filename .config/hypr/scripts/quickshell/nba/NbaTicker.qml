pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import "../"

Item {
    id: root

    property var barWindow
    property bool active: false
    property bool isBarVisible: true
    property real speedPxPerSec: 54
    property bool manuallyPaused: false

    MatugenColors { id: mocha }

    readonly property bool isHovered: tickerHover.hovered || tickerMouse.containsMouse
    readonly property bool hasItems: NbaService.tickerItems && NbaService.tickerItems.length > 0
    readonly property real stripWidth: stripA.implicitWidth
    readonly property bool canScroll: root.active && root.isBarVisible && root.width >= root.barWindow.s(110) && root.hasItems && root.stripWidth > 10
    readonly property bool shouldScroll: root.canScroll && !root.isHovered && !root.manuallyPaused

    property real scrollOffset: 0

    function accentFor(name) {
        switch (name) {
            case "red":    return mocha.red;
            case "green":  return mocha.green;
            case "blue":   return mocha.blue;
            case "mauve":  return mocha.mauve;
            case "yellow": return mocha.peach;
            case "peach":  return mocha.peach;
            default:       return mocha.subtext1;
        }
    }

    onActiveChanged: {
        NbaService.active = root.active;
        if (!root.active) {
            root.scrollOffset = 0;
            root.manuallyPaused = false;
        }
    }

    Component.onCompleted: {
        NbaService.active = root.active;
    }

    FrameAnimation {
        id: scrollDriver
        running: root.shouldScroll
        onTriggered: {
            if (root.stripWidth <= 10) return;
            let dt = Math.min(frameTime, 0.05);
            root.scrollOffset = (root.scrollOffset + root.speedPxPerSec * dt) % root.stripWidth;
        }
    }

    opacity: (root.active && root.isBarVisible && root.width >= root.barWindow.s(110)) ? 1.0 : 0.0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    HoverHandler {
        id: tickerHover
    }

    // Left subtle separator where ticker meets CenterIsland
    Rectangle {
        id: leftDivider
        anchors.left: parent.left
        anchors.leftMargin: root.barWindow.s(2)
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: root.barWindow.s(16)
        radius: 1
        color: Qt.alpha(mocha.text, 0.14)
    }

    // Compact status indicator on the left (only visible when a game is LIVE or manually paused)
    Item {
        id: statusTag
        readonly property bool showTag: NbaService.hasLiveGames || root.manuallyPaused
        anchors.left: leftDivider.right
        anchors.leftMargin: showTag ? root.barWindow.s(8) : 0
        anchors.verticalCenter: parent.verticalCenter
        height: root.barWindow.s(26)
        width: showTag ? tagRow.implicitWidth : 0
        visible: width > 0
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Row {
            id: tagRow
            anchors.centerIn: parent
            spacing: root.barWindow.s(6)

            // Pulsing live dot when a game is live
            Rectangle {
                visible: NbaService.hasLiveGames
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(7)
                height: root.barWindow.s(7)
                radius: width / 2
                color: mocha.red

                SequentialAnimation on opacity {
                    running: NbaService.hasLiveGames && root.active && root.isBarVisible
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                }
            }

            // Crisp vector pause badge (only shown when manually paused)
            Rectangle {
                visible: root.manuallyPaused
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(18)
                height: root.barWindow.s(18)
                radius: root.barWindow.s(5)
                color: Qt.alpha(mocha.peach, 0.18)
                border.width: 1
                border.color: Qt.alpha(mocha.peach, 0.42)

                Row {
                    anchors.centerIn: parent
                    spacing: root.barWindow.s(2.5)
                    Rectangle {
                        width: root.barWindow.s(2.2)
                        height: root.barWindow.s(8.5)
                        radius: 1
                        color: mocha.peach
                    }
                    Rectangle {
                        width: root.barWindow.s(2.2)
                        height: root.barWindow.s(8.5)
                        radius: 1
                        color: mocha.peach
                    }
                }
            }
        }
    }

    // Right subtle separator where ticker meets RightStatusRow
    Rectangle {
        id: rightDivider
        anchors.right: parent.right
        anchors.rightMargin: root.barWindow.s(2)
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: root.barWindow.s(16)
        radius: 1
        color: Qt.alpha(mocha.text, 0.14)
    }

    // Shared circular mask source for player headshots
    Item {
        id: avatarCircleMask
        width: root.barWindow.s(22)
        height: root.barWindow.s(22)
        visible: false
        layer.enabled: true
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "white"
        }
    }

    // Alpha gradient mask for seamless edge fade (zero dark overlay on translucent bar)
    Item {
        id: viewportFadeMask
        width: Math.max(1, viewport.width)
        height: Math.max(1, viewport.height)
        visible: false
        layer.enabled: true
        layer.smooth: true

        readonly property real fadeFrac: Math.min(0.16, root.barWindow.s(24) / Math.max(1, width))

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: viewportFadeMask.fadeFrac; color: "white" }
                GradientStop { position: 1.0 - viewportFadeMask.fadeFrac; color: "white" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Reusable Ticker Item Delegate (Grouped Game / Upcoming / News)
    Component {
        id: tickerItemComp

        Item {
            id: cardHost
            required property var modelData
            readonly property string itemType: modelData && modelData.type ? modelData.type : "news"
            height: root.barWindow.barHeight
            width: cardPill.implicitWidth + root.barWindow.s(10)

            Rectangle {
                id: cardPill
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                height: root.barWindow.s(30)
                implicitWidth: contentRow.implicitWidth + root.barWindow.s(18)
                width: implicitWidth
                radius: root.barWindow.s(8)
                color: Qt.alpha(mocha.surface0, 0.52)
                border.width: 1
                border.color: cardHost.itemType === "game" && cardHost.modelData.status === "live"
                    ? Qt.alpha(mocha.red, 0.45)
                    : Qt.alpha(mocha.text, 0.12)

                Row {
                    id: contentRow
                    anchors.centerIn: parent
                    spacing: root.barWindow.s(8)

                    // Category / Status Badge
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: root.barWindow.s(18)
                        width: badgeTxt.implicitWidth + root.barWindow.s(10)
                        radius: root.barWindow.s(4)
                        color: Qt.alpha(root.accentFor(cardHost.modelData.accent), 0.22)
                        border.width: 1
                        border.color: Qt.alpha(root.accentFor(cardHost.modelData.accent), 0.52)

                        Text {
                            id: badgeTxt
                            anchors.centerIn: parent
                            text: cardHost.modelData.badge || ""
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(10)
                            font.weight: Font.Bold
                            color: root.accentFor(cardHost.modelData.accent)
                        }
                    }

                    // --- 1. LIVE / FINAL GAME GROUP (Teams + Logos + Scores + Grouped Player Leaders) ---
                    Row {
                        id: gameRow
                        visible: cardHost.itemType === "game"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.barWindow.s(6)

                        readonly property var away: (cardHost.modelData && cardHost.modelData.away) ? cardHost.modelData.away : ({})
                        readonly property var home: (cardHost.modelData && cardHost.modelData.home) ? cardHost.modelData.home : ({})
                        readonly property bool awayLeads: (away.score || 0) >= (home.score || 0)
                        readonly property bool homeLeads: (home.score || 0) >= (away.score || 0)
                        readonly property var leaders: (cardHost.modelData && cardHost.modelData.leaders && cardHost.modelData.leaders.length > 0) ? cardHost.modelData.leaders : []

                        // Away Team Logo + Abbr + Score
                        Image {
                            visible: Boolean(parent.away.logo)
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.barWindow.s(18)
                            height: root.barWindow.s(18)
                            source: parent.away.logo || ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (parent.away.abbr || "") + " " + (parent.away.score !== undefined ? parent.away.score : "")
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(12)
                            font.weight: parent.awayLeads ? Font.Bold : Font.Medium
                            color: parent.awayLeads ? mocha.text : mocha.subtext1
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "–"
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(12)
                            color: Qt.alpha(mocha.subtext0, 0.7)
                        }

                        // Home Score + Abbr + Logo
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (parent.home.score !== undefined ? parent.home.score : "") + " " + (parent.home.abbr || "")
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(12)
                            font.weight: parent.homeLeads ? Font.Bold : Font.Medium
                            color: parent.homeLeads ? mocha.text : mocha.subtext1
                        }
                        Image {
                            visible: Boolean(parent.home.logo)
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.barWindow.s(18)
                            height: root.barWindow.s(18)
                            source: parent.home.logo || ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }

                        // Live quarter/clock
                        Text {
                            visible: cardHost.modelData.status === "live" && Boolean(cardHost.modelData.status_text)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "· " + (cardHost.modelData.status_text || "")
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(11)
                            font.weight: Font.Bold
                            color: mocha.red
                        }

                        // Inner divider between game score and its grouped player leaders
                        Rectangle {
                            visible: gameRow.leaders.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: root.barWindow.s(14)
                            color: Qt.alpha(mocha.text, 0.14)
                        }

                        // Grouped Player Leaders for THIS game
                        Repeater {
                            model: gameRow.leaders
                            delegate: Row {
                                id: leaderRow
                                required property var modelData
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: root.barWindow.s(5)

                                Text {
                                    visible: leaderRow.index > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "·"
                                    font.pixelSize: root.barWindow.s(12)
                                    color: Qt.alpha(mocha.subtext0, 0.55)
                                    rightPadding: root.barWindow.s(2)
                                }

                                // Circular player headshot
                                Item {
                                    visible: Boolean(leaderRow.modelData.headshot)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.barWindow.s(22)
                                    height: root.barWindow.s(22)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: Qt.alpha(mocha.surface1, 0.85)
                                        border.width: 1
                                        border.color: Qt.alpha(mocha.text, 0.14)
                                    }

                                    Image {
                                        id: headshotImg
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        source: leaderRow.modelData.headshot || ""
                                        fillMode: Image.PreserveAspectCrop
                                        verticalAlignment: Image.AlignTop
                                        smooth: true
                                        mipmap: true
                                        asynchronous: true
                                        layer.enabled: true
                                        layer.effect: MultiEffect {
                                            maskEnabled: true
                                            maskSource: avatarCircleMask
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: leaderRow.modelData.name || ""
                                    font.family: "SF Compact Text"
                                    font.pixelSize: root.barWindow.s(12)
                                    font.weight: Font.DemiBold
                                    color: mocha.text
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: leaderRow.modelData.stats || ""
                                    font.family: "SF Compact Text"
                                    font.pixelSize: root.barWindow.s(11)
                                    font.weight: Font.Medium
                                    color: mocha.subtext1
                                }
                            }
                        }
                    }

                    // --- 2. UPCOMING GAME (Logos + Records + Local Tip-Off) ---
                    Row {
                        visible: cardHost.itemType === "upcoming"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.barWindow.s(6)

                        readonly property var away: (cardHost.modelData && cardHost.modelData.away) ? cardHost.modelData.away : ({})
                        readonly property var home: (cardHost.modelData && cardHost.modelData.home) ? cardHost.modelData.home : ({})

                        Image {
                            visible: Boolean(parent.away.logo)
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.barWindow.s(18)
                            height: root.barWindow.s(18)
                            source: parent.away.logo || ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.away.abbr || ""
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(12)
                            font.weight: Font.DemiBold
                            color: mocha.text
                        }
                        Text {
                            visible: Boolean(parent.away.record)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "(" + (parent.away.record || "") + ")"
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(11)
                            color: mocha.subtext0
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "@"
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(11)
                            font.weight: Font.Bold
                            color: mocha.blue
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.home.abbr || ""
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(12)
                            font.weight: Font.DemiBold
                            color: mocha.text
                        }
                        Text {
                            visible: Boolean(parent.home.record)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "(" + (parent.home.record || "") + ")"
                            font.family: "SF Compact Text"
                            font.pixelSize: root.barWindow.s(11)
                            color: mocha.subtext0
                        }
                        Image {
                            visible: Boolean(parent.home.logo)
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.barWindow.s(18)
                            height: root.barWindow.s(18)
                            source: parent.home.logo || ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }
                    }

                    // --- 3. NEWS HEADLINE ---
                    Text {
                        visible: cardHost.itemType === "news"
                        anchors.verticalCenter: parent.verticalCenter
                        text: cardHost.modelData.text || ""
                        font.family: "SF Compact Text"
                        font.pixelSize: root.barWindow.s(12)
                        font.weight: Font.DemiBold
                        color: mocha.text
                    }
                }
            }
        }
    }

    // Clipped Marquee Viewport with True Alpha Edge Mask
    Item {
        id: viewport
        anchors.left: statusTag.right
        anchors.leftMargin: root.barWindow.s(6)
        anchors.right: rightDivider.left
        anchors.rightMargin: root.barWindow.s(6)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        clip: true

        // Loading / empty state
        Text {
            visible: !root.hasItems
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: root.barWindow.s(10)
            text: NbaService.loading ? "Fetching NBA scores & headlines..." : "NBA feed ready"
            font.family: "SF Compact Text"
            font.pixelSize: root.barWindow.s(12)
            font.weight: Font.Medium
            color: mocha.subtext0
        }

        Item {
            id: maskedContent
            anchors.fill: parent
            visible: root.hasItems
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: viewportFadeMask
            }

            Item {
                id: marqueeTrack
                x: -root.scrollOffset
                height: parent.height
                width: stripA.implicitWidth * 2

                Row {
                    id: stripA
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Repeater {
                        model: NbaService.tickerItems
                        delegate: tickerItemComp
                    }
                }

                Row {
                    id: stripB
                    x: stripA.implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Repeater {
                        model: NbaService.tickerItems
                        delegate: tickerItemComp
                    }
                }
            }
        }
    }

    MouseArea {
        id: tickerMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                NbaService.refreshNow();
            } else if (mouse.button === Qt.MiddleButton) {
                root.manuallyPaused = !root.manuallyPaused;
            } else {
                Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle nba"]);
            }
        }
        onWheel: wheel => {
            if (root.stripWidth <= 10) return;
            let delta = (wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x) * 0.5;
            root.scrollOffset = (root.scrollOffset - delta + root.stripWidth) % root.stripWidth;
        }
    }
}
