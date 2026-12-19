pragma ComponentBehavior: Bound
import QtQuick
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

    readonly property bool isHovered: tickerMouse.containsMouse
    readonly property bool hasItems: NbaService.tickerItems && NbaService.tickerItems.length > 0
    readonly property real stripWidth: stripA.implicitWidth
    readonly property bool canScroll: root.active && root.isBarVisible && root.width >= root.barWindow.s(110) && root.hasItems && root.stripWidth > 10
    readonly property bool shouldScroll: root.canScroll && !root.isHovered && !root.manuallyPaused

    property real scrollOffset: 0
    property double lastTickMs: 0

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
        if (!root.active) {
            root.scrollOffset = 0;
            root.manuallyPaused = false;
        }
    }

    onShouldScrollChanged: {
        if (root.shouldScroll) {
            root.lastTickMs = Date.now();
        }
    }

    Timer {
        id: scrollDriver
        interval: 33
        repeat: true
        running: root.shouldScroll
        onTriggered: {
            if (root.stripWidth <= 10) return;
            let now = Date.now();
            let dt = Math.min(0.05, Math.max(0.0, (now - root.lastTickMs) / 1000.0));
            root.lastTickMs = now;
            root.scrollOffset = (root.scrollOffset + root.speedPxPerSec * dt) % root.stripWidth;
        }
    }

    opacity: (root.active && root.isBarVisible && root.width >= root.barWindow.s(110)) ? 1.0 : 0.0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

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

            // Static live dot when a game is live (no idle repaint animation)
            Rectangle {
                visible: NbaService.hasLiveGames
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(7)
                height: root.barWindow.s(7)
                radius: width / 2
                color: mocha.red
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

    // --- 1. LIVE / FINAL GAME BODY ---
    Component {
        id: gameCardBody

        Row {
            id: gameRow
            property var cardData: null
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.barWindow.s(6)

            readonly property var away: (cardData && cardData.away) ? cardData.away : ({})
            readonly property var home: (cardData && cardData.home) ? cardData.home : ({})
            readonly property bool awayLeads: (away.score || 0) >= (home.score || 0)
            readonly property bool homeLeads: (home.score || 0) >= (away.score || 0)
            readonly property var leaders: (cardData && cardData.leaders && cardData.leaders.length > 0) ? cardData.leaders : []

            Image {
                visible: Boolean(gameRow.away.logo)
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(18)
                height: root.barWindow.s(18)
                sourceSize: Qt.size(36, 36)
                source: gameRow.away.logo || ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (gameRow.away.abbr || "") + " " + (gameRow.away.score !== undefined ? gameRow.away.score : "")
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(12)
                font.weight: gameRow.awayLeads ? Font.Bold : Font.Medium
                color: gameRow.awayLeads ? mocha.text : mocha.subtext1
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "–"
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(12)
                color: Qt.alpha(mocha.subtext0, 0.7)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (gameRow.home.score !== undefined ? gameRow.home.score : "") + " " + (gameRow.home.abbr || "")
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(12)
                font.weight: gameRow.homeLeads ? Font.Bold : Font.Medium
                color: gameRow.homeLeads ? mocha.text : mocha.subtext1
            }
            Image {
                visible: Boolean(gameRow.home.logo)
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(18)
                height: root.barWindow.s(18)
                sourceSize: Qt.size(36, 36)
                source: gameRow.home.logo || ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
            }

            Text {
                visible: gameRow.cardData && gameRow.cardData.status === "live" && Boolean(gameRow.cardData.status_text)
                anchors.verticalCenter: parent.verticalCenter
                text: "· " + ((gameRow.cardData && gameRow.cardData.status_text) || "")
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(11)
                font.weight: Font.Bold
                color: mocha.red
            }

            Rectangle {
                visible: gameRow.leaders.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: root.barWindow.s(14)
                color: Qt.alpha(mocha.text, 0.14)
            }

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

                    // Pre-clipped circular player headshot (no GPU MultiEffect FBO)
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
                            sourceSize: Qt.size(44, 44)
                            source: leaderRow.modelData.headshot || ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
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
    }

    // --- 2. UPCOMING GAME BODY ---
    Component {
        id: upcomingCardBody

        Row {
            id: upcomingRow
            property var cardData: null
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.barWindow.s(6)

            readonly property var away: (cardData && cardData.away) ? cardData.away : ({})
            readonly property var home: (cardData && cardData.home) ? cardData.home : ({})

            Image {
                visible: Boolean(upcomingRow.away.logo)
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(18)
                height: root.barWindow.s(18)
                sourceSize: Qt.size(36, 36)
                source: upcomingRow.away.logo || ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: upcomingRow.away.abbr || ""
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(12)
                font.weight: Font.DemiBold
                color: mocha.text
            }
            Text {
                visible: Boolean(upcomingRow.away.record)
                anchors.verticalCenter: parent.verticalCenter
                text: "(" + (upcomingRow.away.record || "") + ")"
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
                text: upcomingRow.home.abbr || ""
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(12)
                font.weight: Font.DemiBold
                color: mocha.text
            }
            Text {
                visible: Boolean(upcomingRow.home.record)
                anchors.verticalCenter: parent.verticalCenter
                text: "(" + (upcomingRow.home.record || "") + ")"
                font.family: "SF Compact Text"
                font.pixelSize: root.barWindow.s(11)
                color: mocha.subtext0
            }
            Image {
                visible: Boolean(upcomingRow.home.logo)
                anchors.verticalCenter: parent.verticalCenter
                width: root.barWindow.s(18)
                height: root.barWindow.s(18)
                sourceSize: Qt.size(36, 36)
                source: upcomingRow.home.logo || ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
            }
        }
    }

    // --- 3. NEWS HEADLINE BODY ---
    Component {
        id: newsCardBody

        Text {
            property var cardData: null
            anchors.verticalCenter: parent.verticalCenter
            text: (cardData && cardData.text) || ""
            font.family: "SF Compact Text"
            font.pixelSize: root.barWindow.s(12)
            font.weight: Font.DemiBold
            color: mocha.text
        }
    }

    // Reusable Ticker Item Delegate (instantiates only the matching card body)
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

                    Loader {
                        anchors.verticalCenter: parent.verticalCenter
                        sourceComponent: cardHost.itemType === "game"
                            ? gameCardBody
                            : (cardHost.itemType === "upcoming" ? upcomingCardBody : newsCardBody)
                        onLoaded: {
                            if (item) {
                                item.cardData = Qt.binding(function() { return cardHost.modelData; });
                            }
                        }
                    }
                }
            }
        }
    }

    // Clipped Marquee Viewport (no offscreen MultiEffect FBO)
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
            id: marqueeTrack
            visible: root.hasItems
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

    MouseArea {
        id: tickerMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            if (root.barWindow && typeof root.barWindow.pulseNbaIfDetached === "function") {
                root.barWindow.pulseNbaIfDetached();
            }
        }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                NbaService.refreshNow();
            } else if (mouse.button === Qt.MiddleButton) {
                root.manuallyPaused = !root.manuallyPaused;
            } else {
                let targetTab = "games";
                if (root.stripWidth > 10) {
                    let vp = viewport.mapFromItem(tickerMouse, mouse.x, mouse.y);
                    let localX = ((vp.x + root.scrollOffset) % root.stripWidth + root.stripWidth) % root.stripWidth;
                    let hit = stripA.childAt(localX, stripA.height / 2);
                    if (hit && hit.itemType === "news") {
                        targetTab = "news";
                    }
                }
                NbaService.requestedTab = targetTab;
                let alreadyOpen = Boolean(root.barWindow && root.barWindow.isNbaOpen);
                if (!alreadyOpen || NbaService.currentPopupTab === targetTab) {
                    if (root.barWindow && typeof root.barWindow.handleCenterClick === "function") {
                        root.barWindow.handleCenterClick("nba");
                    } else {
                        Quickshell.execDetached(["bash", "-c", "~/.config/hypr/scripts/qs_manager.sh toggle nba"]);
                    }
                }
            }
        }
        onWheel: wheel => {
            if (root.stripWidth <= 10) return;
            let delta = (wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x) * 0.5;
            root.scrollOffset = ((root.scrollOffset - delta) % root.stripWidth + root.stripWidth) % root.stripWidth;
        }
    }
}
