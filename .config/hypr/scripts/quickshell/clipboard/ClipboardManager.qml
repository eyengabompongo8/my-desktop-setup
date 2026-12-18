import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: window
    focus: true

    Caching { id: paths }

    Scaler {
        id: scaler
        currentWidth: Window.window ? Window.window.width : Screen.width
        currentHeight: Window.window ? Window.window.height : Screen.height
    }
    
    function s(val) { 
        return scaler.s(val); 
    }

    MatugenColors { id: _theme }
    
    readonly property color base: _theme.base
    readonly property color crust: _theme.crust
    readonly property color text: _theme.text
    readonly property color subtext0: _theme.subtext0
    readonly property color surface0: _theme.surface0
    readonly property color surface1: _theme.surface1
    readonly property color surface2: _theme.surface2
    readonly property color mauve: _theme.mauve || "#cba6f7"
    readonly property color blue: _theme.blue

    property var allClips: []
    
    // Pagination properties
    property int currentOffset: 0
    property int fetchLimit: 24 
    property bool isLoading: false
    property bool hasMore: true
    
    // Global state
    property int navDuration: 0
    property bool previewMode: false
    property bool previewAnimationDone: false
    property string fullTextPreview: ""
    property int pendingIndex: -1
    property bool videoPreviewMuted: false

    function formatMs(ms) {
        let totalSec = Math.max(0, Math.floor((ms || 0) / 1000));
        let h = Math.floor(totalSec / 3600);
        let m = Math.floor((totalSec % 3600) / 60);
        let sec = totalSec % 60;
        let secStr = sec < 10 ? "0" + sec : "" + sec;
        if (h > 0) {
            let mStr = m < 10 ? "0" + m : "" + m;
            return h + ":" + mStr + ":" + secStr;
        }
        return m + ":" + secStr;
    }

    property real layoutWidth: width
    property real layoutHeight: height

    // Startup state to prevent accordion layout shifts
    property bool isInitialLoad: true

    // Multi-select state
    property var selectedItems: []
    property int selectionVersion: 0

    function selectionOrderOf(id) {
        let _v = window.selectionVersion;
        let sid = String(id);
        for (let i = 0; i < window.selectedItems.length; i++) {
            if (String(window.selectedItems[i].id) === sid) return i + 1;
        }
        return 0;
    }

    function toggleSelectItem(id, type, videoPath) {
        let sid = String(id);
        let next = [];
        let found = false;
        for (let i = 0; i < window.selectedItems.length; i++) {
            if (String(window.selectedItems[i].id) === sid) {
                found = true;
            } else {
                next.push(window.selectedItems[i]);
            }
        }
        if (!found) {
            next.push({ id: sid, type: type || "text", videoPath: videoPath || "" });
        }
        window.selectedItems = next;
        window.selectionVersion++;
    }

    function clearSelection() {
        if (window.selectedItems.length > 0) {
            window.selectedItems = [];
            window.selectionVersion++;
        }
    }

    function selectionSummary() {
        let _v = window.selectionVersion;
        let imgs = 0, vids = 0, txts = 0;
        for (let i = 0; i < window.selectedItems.length; i++) {
            let t = window.selectedItems[i].type;
            if (t === "image") imgs++;
            else if (t === "video") vids++;
            else txts++;
        }
        let parts = [];
        if (imgs > 0) parts.push(imgs + (imgs === 1 ? " image" : " images"));
        if (vids > 0) parts.push(vids + (vids === 1 ? " video" : " videos"));
        if (txts > 0) parts.push(txts + (txts === 1 ? " text" : " texts"));
        let modeHint = (imgs === 0 && vids === 0) ? "joined" : "as files";
        return parts.join(" + ") + " · " + modeHint;
    }

    function canStitchSelection() {
        let _v = window.selectionVersion;
        if (window.selectedItems.length < 2) return false;
        for (let i = 0; i < window.selectedItems.length; i++) {
            if (window.selectedItems[i].type !== "image") return false;
        }
        return true;
    }

    function copySelected(mode) {
        if (window.selectedItems.length === 0) return;
        let scriptPath = Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/clipboard/clip_multi_copy.py";
        let payload = JSON.stringify(window.selectedItems);
        Quickshell.execDetached(["python3", scriptPath, "--mode", mode || "auto", payload]);
        window.clearSelection();
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
    }

    Shortcut {
        sequence: "Escape"
        enabled: window.visible
        onActivated: {
            if (window.previewMode) {
                window.previewMode = false;
            } else if (window.selectedItems.length > 0) {
                window.clearSelection();
            } else {
                Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
            }
        }
    }

    onPreviewModeChanged: {
        if (!previewMode) {
            fullTextPreview = "";
            previewAnimationDone = false;
            videoPreviewContainer.userPaused = false;
            videoPreviewPlayer.stop();
        } else {
            videoPreviewContainer.userPaused = false;
            if (videoPreviewPlayer.source.toString() !== "") {
                Qt.callLater(() => {
                    if (window.previewMode && !videoPreviewContainer.userPaused) {
                        videoPreviewPlayer.play();
                    }
                });
            }
        }
    }

    function toggleVideoPlayback() {
        if (videoPreviewPlayer.playbackState === MediaPlayer.PlayingState) {
            videoPreviewContainer.userPaused = true;
            videoPreviewPlayer.pause();
        } else {
            videoPreviewContainer.userPaused = false;
            videoPreviewPlayer.play();
        }
    }

    Process {
        id: fullTextFetcher
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                window.fullTextPreview = this.text;
            }
        }
    }

    function updatePreviewText() {
        window.fullTextPreview = "";
        let item = clipModel.get(clipList.currentIndex);
        if (item && item.type === "text") {
            fullTextFetcher.command = ["cliphist", "decode", item.id.toString()];
            fullTextFetcher.running = true;
        }
    }

    Process {
        id: clipFetcher
        running: false
        command: ["python3", Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/clipboard/clip_fetcher.py", window.currentOffset, window.fetchLimit, paths.getCacheDir("clipboard")]
        
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0) {
                        let newItems = JSON.parse(this.text);
                        
                        if (newItems.length < window.fetchLimit) {
                            window.hasMore = false;
                        }
                        
                        if (window.currentOffset === 0) {
                            let isDifferent = window.allClips.length !== newItems.length;
                            if (!isDifferent) {
                                for (let i = 0; i < newItems.length; i++) {
                                    if (window.allClips[i].id !== newItems[i].id) {
                                        isDifferent = true;
                                        break;
                                    }
                                }
                            }

                            if (isDifferent || window.allClips.length === 0) {
                                window.allClips = newItems;
                                window.filterClips(searchInput.text);
                            }
                        } else {
                            window.appendClips(newItems);
                        }
                    }
                } catch(e) {
                    console.log("Error parsing clipboard list: ", e);
                } finally {
                    window.isLoading = false;
                    window.isInitialLoad = false;
                }
            }
        }
    }

    ListModel {
        id: clipModel
    }

    function loadMore() {
        if (isLoading || !hasMore) return;
        isLoading = true;
        currentOffset += fetchLimit;
        clipFetcher.command = ["python3", Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/clipboard/clip_fetcher.py", window.currentOffset, window.fetchLimit, paths.getCacheDir("clipboard")];
        clipFetcher.running = true;
    }

    function matchesSearch(item, q) {
        if (q === "" || item.type === "image") return true;
        if (item.type === "video") {
            return (item.fileName && item.fileName.toLowerCase().includes(q)) ||
                   (item.videoPath && item.videoPath.toLowerCase().includes(q)) ||
                   "video".includes(q);
        }
        return item.content.toLowerCase().includes(q);
    }

    function appendClips(newItems) {
        let q = searchInput.text.toLowerCase();
        for (let i = 0; i < newItems.length; i++) {
            allClips.push(newItems[i]);
            if (matchesSearch(newItems[i], q)) {
                clipModel.append(newItems[i]);
            }
        }
        
        if (window.pendingIndex !== -1) {
            if (window.pendingIndex < clipModel.count) {
                clipList.currentIndex = window.pendingIndex;
            } else {
                clipList.currentIndex = clipModel.count - 1;
            }
            window.pendingIndex = -1;
        }
    }

    function filterClips(query) {
        clipList.currentIndex = -1;
        clipList.positionViewAtBeginning();

        let q = query.toLowerCase();
        clipModel.clear();

        for (let i = 0; i < allClips.length; i++) {
            if (matchesSearch(allClips[i], q)) {
                clipModel.append(allClips[i]);
            }
        }

        if (clipModel.count > 0) {
            clipList.currentIndex = 0;
        }
    }

    function copyToClipboard(id, type, videoPath) {
        if (type === "video" && videoPath) {
            Quickshell.execDetached([
                "bash", "-c",
                "uri=$(python3 -c 'import pathlib, sys; print(pathlib.Path(sys.argv[1]).resolve().as_uri())' \"$1\") && printf '%s\\r\\n' \"$uri\" | wl-copy -t text/uri-list",
                "_",
                videoPath
            ]);
        } else {
            Quickshell.execDetached(["bash", "-c", "cliphist decode " + id + " | wl-copy"]);
        }
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
    }

    Timer {
        id: focusTimer
        interval: 50
        running: true
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    Connections {
        target: window
        function onVisibleChanged() {
            if (window.visible) {
                if (window.allClips.length === 0) {
                    window.isInitialLoad = true;
                }

                focusTimer.restart();
                introPhaseAnim.restart();
                window.navDuration = 0; 
                window.previewMode = false;
                window.previewAnimationDone = false;
                window.fullTextPreview = "";
                window.pendingIndex = -1;
                
                window.currentOffset = 0;
                window.hasMore = true;
                window.isLoading = true;
                clipFetcher.running = false;
                clipFetcher.command = ["python3", Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/clipboard/clip_fetcher.py", 0, window.fetchLimit, paths.getCacheDir("clipboard")];
                clipFetcher.running = true;
                Qt.callLater(function() { clipList.forceLayout(); });
            } else {
                window.previewMode = false;
                window.clearSelection();
                videoPreviewPlayer.stop();
                window.pendingIndex = -1;
                if (searchInput.text !== "") {
                    searchInput.text = "";
                } else {
                    window.filterClips("");
                }
                if (clipModel.count > 0) {
                    clipList.currentIndex = 0;
                    clipList.positionViewAtBeginning();
                }
            }
        }
    }

    property real introPhase: 0
    NumberAnimation on introPhase {
        id: introPhaseAnim
        from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic; running: true
    }

    Rectangle {
        id: mainBg
        width: window.width > 0 ? window.width : layoutWidth
        
        property real searchHeight: window.s(65)
        property real separatorHeight: 1
        
        property int cols: 3
        property real cellH: window.s(145) 
        
        property real maxVisibleRows: 4 
        property real visibleRows: maxVisibleRows
        property real animatedListHeight: visibleRows * cellH
        property real animatedMargins: window.s(20)

        height: searchHeight + separatorHeight + animatedMargins + animatedListHeight

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        radius: window.s(12)
        color: Qt.alpha(window.base, 0.84)
        border.color: Qt.alpha(window.text, 0.10)
        border.width: 1
        clip: true

        transform: Translate { y: (window.introPhase - 1) * window.s(16) }
        opacity: window.introPhase

        // Inset top accent hairline
        Rectangle {
            z: 200
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: parent.radius
            anchors.rightMargin: parent.radius
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(window.mauve, 0.65) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            id: headerArea
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: mainBg.searchHeight
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: window.s(12)
                anchors.bottomMargin: window.s(12)
                anchors.leftMargin: window.s(14)
                anchors.rightMargin: window.s(14)
                radius: window.s(8)
                color: Qt.alpha(window.crust, 0.50)
                border.width: 1
                border.color: searchInput.activeFocus ? Qt.alpha(window.mauve, 0.30) : Qt.alpha(window.text, 0.08)
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: window.s(12)
                    anchors.rightMargin: window.s(10)
                    spacing: window.s(10)

                    Item {
                        Layout.preferredWidth: window.s(18)
                        Layout.preferredHeight: window.s(18)

                        Text {
                            anchors.centerIn: parent
                            text: "󰅌"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(16)
                            color: searchInput.activeFocus ? window.mauve : window.subtext0

                            opacity: !window.previewMode ? 1 : 0
                            scale: !window.previewMode ? 1 : 0.85

                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰈈"
                            font.family: "SF Pro "
                            font.pixelSize: window.s(16)
                            color: window.mauve

                            opacity: window.previewMode ? 1 : 0
                            scale: window.previewMode ? 1 : 0.85

                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }
                    }

                    TextField {
                        id: searchInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        background: Item {}
                        color: window.text
                        font.family: "SF Compact Text"
                        font.pixelSize: window.s(14)

                        placeholderText: "Search clipboard history..."
                        placeholderTextColor: Qt.alpha(window.subtext0, 0.7)

                        verticalAlignment: TextInput.AlignVCenter
                        focus: true

                    onTextChanged: {
                        if (window.previewMode) { window.previewMode = false; }
                        window.pendingIndex = -1;
                        filterClips(text);
                    }

                    Keys.onTabPressed: {
                        if (clipModel.count > 0) {
                            window.previewMode = !window.previewMode;
                            if (window.previewMode) {
                                window.updatePreviewText();
                            }
                        }
                        event.accepted = true;
                    }

                    function navRight() {
                        window.previewMode = false;
                        window.navDuration = 250;
                        window.pendingIndex = -1;

                        let targetIdx = clipList.currentIndex + 1;
                        if (targetIdx < clipModel.count) {
                            clipList.currentIndex = targetIdx;
                        } else if (window.hasMore) {
                            window.pendingIndex = targetIdx;
                            window.loadMore();
                        }
                    }

                    function navLeft() {
                        window.previewMode = false;
                        window.navDuration = 250;
                        window.pendingIndex = -1;

                        if (clipList.currentIndex > 0) { clipList.currentIndex--; }
                    }

                    function navDown() {
                        if (window.previewMode && textPreviewFlickable.visible) {
                            textPreviewFlickable.contentY = Math.min(textPreviewFlickable.contentY + window.s(60), Math.max(0, textPreviewFlickable.contentHeight - textPreviewFlickable.height));
                        } else {
                            window.previewMode = false;
                            window.navDuration = 250;
                            window.pendingIndex = -1;

                            let targetIdx = clipList.currentIndex + mainBg.cols;
                            if (targetIdx < clipModel.count) {
                                clipList.currentIndex = targetIdx;
                            } else if (window.hasMore) {
                                window.pendingIndex = targetIdx;
                                window.loadMore();
                            } else {
                                clipList.currentIndex = clipModel.count - 1;
                            }
                        }
                    }

                    function navUp() {
                        if (window.previewMode && textPreviewFlickable.visible) {
                            textPreviewFlickable.contentY = Math.max(textPreviewFlickable.contentY - window.s(60), 0);
                        } else {
                            window.previewMode = false;
                            window.navDuration = 250;
                            window.pendingIndex = -1;

                            if (clipList.currentIndex - mainBg.cols >= 0) { clipList.currentIndex -= mainBg.cols; }
                        }
                    }

                    Keys.onPressed: (event) => {
                        if (window.previewMode && previewMorph.curItem && previewMorph.curItem.type === "video" && event.key === Qt.Key_Space) {
                            window.toggleVideoPlayback();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Space && ((event.modifiers & Qt.ControlModifier) || (!window.previewMode && searchInput.text === ""))) {
                            if (clipList.currentIndex >= 0 && clipList.currentIndex < clipModel.count) {
                                let cur = clipModel.get(clipList.currentIndex);
                                window.toggleSelectItem(cur.id, cur.type, cur.videoPath);
                            }
                            event.accepted = true;
                            return;
                        }
                        if (event.modifiers & Qt.ControlModifier) {
                            if (event.key === Qt.Key_H) { navLeft(); event.accepted = true; }
                            else if (event.key === Qt.Key_L) { navRight(); event.accepted = true; }
                            else if (event.key === Qt.Key_J) { navDown(); event.accepted = true; }
                            else if (event.key === Qt.Key_K) { navUp(); event.accepted = true; }
                        }
                    }

                    Keys.onRightPressed: { navRight(); event.accepted = true; }
                    Keys.onLeftPressed: { navLeft(); event.accepted = true; }
                    Keys.onDownPressed: { navDown(); event.accepted = true; }
                    Keys.onUpPressed: { navUp(); event.accepted = true; }
                    
                    Keys.onReturnPressed: {
                        if (window.selectedItems.length > 0) {
                            window.copySelected("auto");
                        } else if (clipList.currentIndex >= 0 && clipList.currentIndex < clipModel.count) {
                            let cur = clipModel.get(clipList.currentIndex);
                            copyToClipboard(cur.id, cur.type, cur.videoPath);
                        }
                        event.accepted = true;
                    }
                    
                        Keys.onEscapePressed: {
                            if (window.previewMode) {
                                window.previewMode = false;
                            } else if (window.selectedItems.length > 0) {
                                window.clearSelection();
                            } else {
                                Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/qs_manager.sh", "close"]);
                            }
                            event.accepted = true;
                        }
                    }

                    // Compact keycap hints
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: window.s(8)

                        RowLayout {
                            spacing: window.s(4)
                            Rectangle {
                                Layout.preferredWidth: tabKeyTxt.implicitWidth + window.s(10)
                                Layout.preferredHeight: window.s(20)
                                radius: window.s(5)
                                color: Qt.alpha(window.surface0, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(window.text, 0.10)
                                Text {
                                    id: tabKeyTxt
                                    anchors.centerIn: parent
                                    text: "Tab"
                                    font.family: "SF Compact Display"
                                    font.pixelSize: window.s(10)
                                    font.weight: Font.Medium
                                    color: window.subtext0
                                }
                            }
                            Text {
                                text: window.previewMode ? "Grid" : "Preview"
                                font.family: "SF Compact Text"
                                font.pixelSize: window.s(11)
                                color: Qt.alpha(window.subtext0, 0.8)
                            }
                        }

                        RowLayout {
                            spacing: window.s(4)
                            Rectangle {
                                Layout.preferredWidth: enterKeyTxt.implicitWidth + window.s(10)
                                Layout.preferredHeight: window.s(20)
                                radius: window.s(5)
                                color: Qt.alpha(window.surface0, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(window.text, 0.10)
                                Text {
                                    id: enterKeyTxt
                                    anchors.centerIn: parent
                                    text: "↵"
                                    font.family: "SF Compact Display"
                                    font.pixelSize: window.s(10)
                                    font.weight: Font.Medium
                                    color: window.subtext0
                                }
                            }
                            Text {
                                text: "Paste"
                                font.family: "SF Compact Text"
                                font.pixelSize: window.s(11)
                                color: Qt.alpha(window.subtext0, 0.8)
                            }
                        }

                        RowLayout {
                            spacing: window.s(4)
                            Rectangle {
                                Layout.preferredWidth: escKeyTxt.implicitWidth + window.s(10)
                                Layout.preferredHeight: window.s(20)
                                radius: window.s(5)
                                color: Qt.alpha(window.surface0, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(window.text, 0.10)
                                Text {
                                    id: escKeyTxt
                                    anchors.centerIn: parent
                                    text: "Esc"
                                    font.family: "SF Compact Display"
                                    font.pixelSize: window.s(10)
                                    font.weight: Font.Medium
                                    color: window.subtext0
                                }
                            }
                            Text {
                                text: window.previewMode ? "Back" : "Close"
                                font.family: "SF Compact Text"
                                font.pixelSize: window.s(11)
                                color: Qt.alpha(window.subtext0, 0.8)
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: separatorLine
            anchors.top: headerArea.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: mainBg.separatorHeight
            color: Qt.alpha(window.text, 0.08)
        }

        GridView {
            id: clipList
            anchors.top: separatorLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: mainBg.animatedMargins / 2
            anchors.bottomMargin: mainBg.animatedMargins / 2
            anchors.leftMargin: window.s(10)
            anchors.rightMargin: window.s(10)
            height: mainBg.animatedListHeight
            
            clip: true
            model: clipModel

            cellWidth: Math.max(1, Math.floor(width / mainBg.cols))
            cellHeight: Math.max(1, mainBg.cellH)

            onCellWidthChanged: Qt.callLater(function() { clipList.forceLayout(); })
            onCellHeightChanged: Qt.callLater(function() { clipList.forceLayout(); })
            
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds

            highlightFollowsCurrentItem: false

            onContentYChanged: {
                if (window.visible && clipModel.count > 0 && contentY + height >= contentHeight - window.s(80)) {
                    window.loadMore();
                }
            }

            Behavior on contentY {
                enabled: window.navDuration > 0
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            onCurrentIndexChanged: {
                if (currentIndex >= 0 && clipList.model !== null) {
                    if (currentIndex >= clipModel.count - (mainBg.cols * 2)) {
                        window.loadMore();
                    }
                    
                    let row = Math.floor(currentIndex / mainBg.cols);
                    let targetTop = row * mainBg.cellH;
                    let targetBottom = targetTop + mainBg.cellH;

                    if (window.navDuration > 0) {
                        if (targetTop < contentY) {
                            contentY = targetTop;
                        } else if (targetBottom > contentY + height) {
                            contentY = targetBottom - height;
                        }
                    } else {
                        positionViewAtIndex(currentIndex, GridView.Contain);
                    }
                }
            }

            ScrollBar.vertical: ScrollBar {
                active: true
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    implicitWidth: window.s(4)
                    radius: window.s(2)
                    color: window.surface2
                    opacity: 0.5
                }
            }

            highlight: Item {
                z: 0
                Rectangle {
                    id: activeHighlight
                    width: clipList.cellWidth - window.s(10)
                    height: clipList.cellHeight - window.s(10)
                    radius: window.s(8)
                    color: Qt.alpha(window.mauve, 0.16)
                    border.width: 1
                    border.color: Qt.alpha(window.mauve, 0.35)

                    property int curIdx: clipList.currentIndex
                    property real targetX: curIdx === -1 || clipList.model === null ? 0 : (curIdx % mainBg.cols) * clipList.cellWidth
                    property real targetY: curIdx === -1 || clipList.model === null ? 0 : Math.floor(curIdx / mainBg.cols) * clipList.cellHeight

                    Behavior on x { NumberAnimation { duration: window.navDuration > 0 ? window.navDuration : 180; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: window.navDuration > 0 ? window.navDuration : 180; easing.type: Easing.OutCubic } }

                    x: targetX + window.s(5)
                    y: targetY + window.s(5)
                    opacity: clipList.count > 0 && clipList.currentIndex >= 0 && clipList.model !== null ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }

            delegate: Item {
                id: delegateRoot
                width: clipList.cellWidth
                height: clipList.cellHeight
                
                z: index === clipList.currentIndex ? 50 : 1
                
                Rectangle {
                    id: cardBg
                    property int selOrder: window.selectionOrderOf(model.id)
                    property bool isSelected: selOrder > 0
                    x: window.s(5)
                    y: window.s(5)
                    width: parent.width - window.s(10)
                    height: parent.height - window.s(10)

                    radius: window.s(8)

                    color: isSelected
                           ? Qt.alpha(window.blue, 0.16)
                           : (index === clipList.currentIndex
                              ? "transparent"
                              : (ma.containsMouse ? Qt.alpha(window.surface0, 0.45) : Qt.alpha(window.crust, 0.40)))
                    border.width: isSelected ? 2 : (index === clipList.currentIndex ? 0 : 1)
                    border.color: isSelected
                                  ? Qt.alpha(window.blue, 0.75)
                                  : (ma.containsMouse ? Qt.alpha(window.text, 0.14) : Qt.alpha(window.text, 0.08))
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        z: 2
                        x: window.s(8)
                        y: window.s(8)
                        width: window.s(22)
                        height: window.s(22)
                        radius: window.s(6)

                        color: index === clipList.currentIndex ? Qt.alpha(window.mauve, 0.22) : Qt.alpha(window.surface0, 0.70)
                        border.width: 1
                        border.color: index === clipList.currentIndex ? Qt.alpha(window.mauve, 0.35) : Qt.alpha(window.text, 0.10)

                        Text {
                            anchors.centerIn: parent
                            text: (index + 1)
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(11)
                            font.weight: Font.Bold
                            color: index === clipList.currentIndex ? window.mauve : window.text
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: window.s(4)
                        visible: model.type === "image"
                        color: "transparent"
                        radius: window.s(6)
                        clip: true
                        
                        Image {
                            anchors.fill: parent
                            source: model.type === "image" ? "file://" + model.content : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true 
                            cache: true
                            smooth: true
                            mipmap: true
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: window.s(4)
                        visible: model.type === "video"
                        color: "transparent"
                        radius: window.s(6)
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: model.type === "video" ? "file://" + model.content : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: window.s(36)
                            height: window.s(36)
                            radius: width / 2
                            color: Qt.alpha(window.crust, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(window.text, 0.18)

                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: window.s(1)
                                text: "󰐊"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(18)
                                color: window.text
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: window.s(6)
                            visible: model.duration !== undefined && model.duration !== ""
                            width: durationTxt.implicitWidth + window.s(10)
                            height: window.s(18)
                            radius: window.s(5)
                            color: Qt.alpha(window.crust, 0.78)
                            border.width: 1
                            border.color: Qt.alpha(window.text, 0.12)

                            Text {
                                id: durationTxt
                                anchors.centerIn: parent
                                text: model.duration || ""
                                font.family: "SF Compact Display"
                                font.pixelSize: window.s(10)
                                font.weight: Font.Medium
                                color: window.text
                            }
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: window.s(12)
                        anchors.topMargin: window.s(36)
                        visible: model.type === "text"
                        clip: true

                        Text {
                            anchors.fill: parent
                            text: model.content
                            font.family: "JetBrainsMono"
                            font.pixelSize: window.s(12)
                            font.weight: index === clipList.currentIndex ? Font.DemiBold : Font.Medium
                            color: window.text
                            wrapMode: Text.Wrap
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignTop
                            maximumLineCount: 4

                            property real textShift: index === clipList.currentIndex ? window.s(3) : 0
                            transform: Translate { x: textShift }
                            Behavior on textShift { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                    }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: !window.previewMode
                        enabled: !window.previewMode
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => {
                            window.navDuration = 250;
                            clipList.currentIndex = index;
                            
                            if (mouse.button === Qt.RightButton) {
                                window.previewMode = true;
                                window.updatePreviewText();
                            } else if ((mouse.modifiers & Qt.ControlModifier) || window.selectedItems.length > 0) {
                                window.toggleSelectItem(model.id, model.type, model.videoPath);
                            } else {
                                copyToClipboard(model.id, model.type, model.videoPath);
                            }
                        }
                    }

                    // Top-right multi-select badge / checkbox
                    Rectangle {
                        id: selectBadge
                        z: 4
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: window.s(8)
                        width: window.s(22)
                        height: window.s(22)
                        radius: window.s(6)
                        visible: !window.previewMode && (cardBg.isSelected || ma.containsMouse || selectBadgeMa.containsMouse || window.selectedItems.length > 0)
                        color: cardBg.isSelected
                               ? window.blue
                               : (selectBadgeMa.containsMouse ? Qt.alpha(window.surface1, 0.90) : Qt.alpha(window.crust, 0.72))
                        border.width: 1
                        border.color: cardBg.isSelected
                                      ? window.blue
                                      : (selectBadgeMa.containsMouse ? Qt.alpha(window.blue, 0.65) : Qt.alpha(window.text, 0.22))

                        Text {
                            anchors.centerIn: parent
                            text: cardBg.isSelected ? cardBg.selOrder : ""
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(11)
                            font.weight: Font.Bold
                            color: window.crust
                        }

                        MouseArea {
                            id: selectBadgeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                mouse.accepted = true;
                                clipList.currentIndex = index;
                                window.toggleSelectItem(model.id, model.type, model.videoPath);
                            }
                        }
                    }
                }
            }
        }

        // FLOATING MULTI-SELECT ACTION BAR
        Rectangle {
            id: multiSelectBar
            z: 80
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: window.s(14)
            width: Math.min(parent.width - window.s(28), multiBarRow.implicitWidth + window.s(24))
            height: window.s(40)
            radius: window.s(10)
            color: Qt.alpha(window.crust, 0.94)
            border.width: 1
            border.color: Qt.alpha(window.blue, 0.45)
            visible: window.selectedItems.length > 0 && !window.previewMode

            RowLayout {
                id: multiBarRow
                anchors.centerIn: parent
                spacing: window.s(10)

                Text {
                    text: window.selectionSummary()
                    font.family: "SF Compact Text"
                    font.pixelSize: window.s(12)
                    font.weight: Font.Medium
                    color: window.text
                }

                Rectangle {
                    visible: window.canStitchSelection()
                    Layout.preferredWidth: stitchTxt.implicitWidth + window.s(16)
                    Layout.preferredHeight: window.s(26)
                    radius: window.s(6)
                    color: stitchMa.containsMouse ? Qt.alpha(window.mauve, 0.28) : Qt.alpha(window.mauve, 0.16)
                    border.width: 1
                    border.color: Qt.alpha(window.mauve, 0.45)

                    Text {
                        id: stitchTxt
                        anchors.centerIn: parent
                        text: "Stitch PNG"
                        font.family: "SF Compact Display"
                        font.pixelSize: window.s(11)
                        font.weight: Font.SemiBold
                        color: window.mauve
                    }

                    MouseArea {
                        id: stitchMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.copySelected("stitch")
                    }
                }

                Rectangle {
                    Layout.preferredWidth: clearSelTxt.implicitWidth + window.s(14)
                    Layout.preferredHeight: window.s(26)
                    radius: window.s(6)
                    color: clearSelMa.containsMouse ? Qt.alpha(window.surface1, 0.75) : Qt.alpha(window.surface0, 0.55)
                    border.width: 1
                    border.color: Qt.alpha(window.text, 0.12)

                    Text {
                        id: clearSelTxt
                        anchors.centerIn: parent
                        text: "Clear"
                        font.family: "SF Compact Display"
                        font.pixelSize: window.s(11)
                        font.weight: Font.Medium
                        color: window.subtext0
                    }

                    MouseArea {
                        id: clearSelMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.clearSelection()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: copySelTxt.implicitWidth + window.s(18)
                    Layout.preferredHeight: window.s(26)
                    radius: window.s(6)
                    color: copySelMa.containsMouse ? Qt.lighter(window.blue, 1.08) : window.blue

                    Text {
                        id: copySelTxt
                        anchors.centerIn: parent
                        text: "Copy " + window.selectedItems.length + " (↵)"
                        font.family: "SF Compact Display"
                        font.pixelSize: window.s(11)
                        font.weight: Font.Bold
                        color: window.crust
                    }

                    MouseArea {
                        id: copySelMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.copySelected("auto")
                    }
                }
            }
        }

        // FULL SCREEN PREVIEW OVERLAY
        Rectangle {
            id: previewMorph
            z: 100
            
            property var curItem: clipList.currentIndex >= 0 && clipModel.count > 0 ? clipModel.get(clipList.currentIndex) : null
            property int curIdx: clipList.currentIndex !== -1 ? clipList.currentIndex : 0
            
            property real gridX: window.s(10)
            property real gridY: mainBg.searchHeight + mainBg.separatorHeight + mainBg.animatedMargins / 2
            property real gridW: mainBg.width - window.s(20)
            property real gridH: mainBg.animatedListHeight
            
            property real startX: gridX + (curIdx % mainBg.cols) * clipList.cellWidth + window.s(5)
            property real startY: gridY + Math.floor(curIdx / mainBg.cols) * clipList.cellHeight - clipList.contentY + window.s(5)
            property real startW: clipList.cellWidth - window.s(10)
            property real startH: clipList.cellHeight - window.s(10)
            
            color: Qt.alpha(window.crust, 0.92)
            border.color: Qt.alpha(window.mauve, 0.32)
            border.width: window.previewMode ? 1 : 0
            Behavior on border.width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            clip: true

            // Inset top accent hairline
            Rectangle {
                z: 10
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: 1
                anchors.leftMargin: parent.radius
                anchors.rightMargin: parent.radius
                height: 1
                visible: window.previewMode
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.alpha(window.mauve, 0.65) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            
            Image {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: window.s(20)
                
                source: (previewMorph.curItem && previewMorph.curItem.type === "image") ? "file://" + previewMorph.curItem.content : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true 
                visible: previewMorph.curItem && previewMorph.curItem.type === "image"
                
                opacity: window.previewMode ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150;  } }
            }

            Item {
                id: videoPreviewContainer
                property bool userPaused: false
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: window.s(16)
                visible: previewMorph.curItem && previewMorph.curItem.type === "video"
                opacity: window.previewMode ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }

                MediaPlayer {
                    id: videoPreviewPlayer
                    source: (window.previewMode && previewMorph.curItem && previewMorph.curItem.type === "video")
                            ? ("file://" + previewMorph.curItem.videoPath)
                            : ""
                    loops: MediaPlayer.Infinite
                    audioOutput: AudioOutput {
                        id: videoPreviewAudio
                        muted: window.videoPreviewMuted
                        volume: 0.85
                    }
                    videoOutput: videoPreviewOutput
                    onSourceChanged: {
                        if (window.previewMode && !videoPreviewContainer.userPaused && source.toString() !== "") {
                            play();
                        }
                    }
                    onMediaStatusChanged: {
                        if (window.previewMode && !videoPreviewContainer.userPaused &&
                                (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) &&
                                playbackState !== MediaPlayer.PlayingState) {
                            play();
                        }
                    }
                }

                VideoOutput {
                    id: videoPreviewOutput
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: videoControlsBar.top
                    anchors.bottomMargin: window.s(10)
                    fillMode: VideoOutput.PreserveAspectFit

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.toggleVideoPlayback()
                    }
                }

                Rectangle {
                    id: videoControlsBar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: window.s(38)
                    radius: window.s(8)
                    color: Qt.alpha(window.crust, 0.82)
                    border.width: 1
                    border.color: Qt.alpha(window.text, 0.12)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: window.s(10)
                        anchors.rightMargin: window.s(10)
                        spacing: window.s(10)

                        Rectangle {
                            Layout.preferredWidth: window.s(26)
                            Layout.preferredHeight: window.s(26)
                            radius: window.s(6)
                            color: playPauseMa.containsMouse ? Qt.alpha(window.surface0, 0.8) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: videoPreviewPlayer.playbackState === MediaPlayer.PlayingState ? "󰏤" : "󰐊"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(14)
                                color: window.text
                            }

                            MouseArea {
                                id: playPauseMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.toggleVideoPlayback()
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(16)

                            Rectangle {
                                id: seekTrack
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: window.s(4)
                                radius: window.s(2)
                                color: Qt.alpha(window.surface2, 0.6)

                                Rectangle {
                                    width: videoPreviewPlayer.duration > 0
                                           ? Math.min(parent.width, parent.width * (videoPreviewPlayer.position / videoPreviewPlayer.duration))
                                           : 0
                                    height: parent.height
                                    radius: parent.radius
                                    color: window.mauve
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (videoPreviewPlayer.duration > 0) {
                                        let ratio = Math.max(0, Math.min(1, mouse.x / width));
                                        videoPreviewPlayer.position = Math.floor(ratio * videoPreviewPlayer.duration);
                                    }
                                }
                            }
                        }

                        Text {
                            text: window.formatMs(videoPreviewPlayer.position) + " / " + window.formatMs(videoPreviewPlayer.duration)
                            font.family: "SF Compact Display"
                            font.pixelSize: window.s(11)
                            color: window.subtext0
                        }

                        Text {
                            Layout.maximumWidth: window.s(180)
                            text: previewMorph.curItem ? (previewMorph.curItem.fileName || "") : ""
                            font.family: "SF Compact Text"
                            font.pixelSize: window.s(11)
                            color: window.text
                            elide: Text.ElideMiddle
                        }

                        Rectangle {
                            Layout.preferredWidth: window.s(26)
                            Layout.preferredHeight: window.s(26)
                            radius: window.s(6)
                            color: muteMa.containsMouse ? Qt.alpha(window.surface0, 0.8) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: window.videoPreviewMuted ? "󰖁" : "󰕾"
                                font.family: "SF Pro "
                                font.pixelSize: window.s(14)
                                color: window.videoPreviewMuted ? window.subtext0 : window.text
                            }

                            MouseArea {
                                id: muteMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.videoPreviewMuted = !window.videoPreviewMuted
                            }
                        }
                    }
                }
            }
            
            Flickable {
                id: textPreviewFlickable
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: window.s(20)
                
                contentWidth: width
                contentHeight: textPreviewContent.paintedHeight
                clip: true
                
                Behavior on contentY { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                
                visible: previewMorph.curItem && previewMorph.curItem.type === "text"
                opacity: window.previewMode ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150;  } }
                
                TextEdit {
                    id: textPreviewContent
                    width: parent.width
                    
                    text: {
                        if (!window.previewMode || !previewMorph.curItem || previewMorph.curItem.type !== "text") return "";
                        
                        if (window.fullTextPreview !== "") {
                            if (!window.previewAnimationDone && window.fullTextPreview.length > 3000) {
                                return window.fullTextPreview.substring(0, 3000);
                            }
                            return window.fullTextPreview;
                        }
                        
                        return previewMorph.curItem.content; 
                    }
                    
                    color: window.text
                    font.family: "JetBrainsMono"
                    font.pixelSize: window.s(13)
                    wrapMode: TextEdit.Wrap
                    readOnly: true
                    selectByMouse: true
                    selectionColor: window.surface2
                    selectedTextColor: window.mauve
                }
            }
            
            states: [
                State {
                    name: "hidden"
                    when: !window.previewMode
                    PropertyChanges { 
                        target: previewMorph; 
                        opacity: 0; 
                        x: previewMorph.startX; 
                        y: previewMorph.startY; 
                        width: previewMorph.startW; 
                        height: previewMorph.startH; 
                        radius: window.s(8) 
                    }
                },
                State {
                    name: "visible"
                    when: window.previewMode
                    PropertyChanges { 
                        target: previewMorph; 
                        opacity: 1; 
                        x: previewMorph.gridX; 
                        y: previewMorph.gridY; 
                        width: previewMorph.gridW; 
                        height: previewMorph.gridH; 
                        radius: window.s(12) 
                    }
                }
            ]
            
            transitions: [
                Transition {
                    from: "hidden"; to: "visible"
                    SequentialAnimation {
                        ParallelAnimation {
                            NumberAnimation { target: previewMorph; property: "opacity"; duration: 120; easing.type: Easing.OutCubic }
                            NumberAnimation { properties: "x,y,width,height,radius"; duration: 200; easing.type: Easing.OutCubic }
                        }
                        ScriptAction { script: { window.previewAnimationDone = true; } }
                    }
                },
                Transition {
                    from: "visible"; to: "hidden"
                    ParallelAnimation {
                        NumberAnimation { properties: "x,y,width,height,radius"; duration: 180; easing.type: Easing.OutCubic }
                        NumberAnimation { target: previewMorph; property: "opacity"; to: 0; duration: 140; easing.type: Easing.OutCubic }
                    }
                }
            ]
        }
    }
}
