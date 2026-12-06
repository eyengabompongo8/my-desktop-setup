pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: service

    Caching { id: paths }

    property bool active: false
    property bool loading: false
    property bool stale: false
    property bool hasLiveGames: false
    property string leagueLogo: ""
    property string updatedAt: ""
    property int pollIntervalMs: 600000

    property var games: []
    property var news: []
    property var tickerItems: []

    readonly property string fetcherPath: paths.home + "/.config/hypr/scripts/quickshell/nba/nba_fetcher.py"
    readonly property string cachePath: paths.cacheDir + "/nba/nba_data.json"

    function applyPayload(text) {
        if (!text || text.trim().length === 0) return;
        try {
            let data = JSON.parse(text.trim());
            if (!data || typeof data !== "object") return;
            service.updatedAt = data.updated_at || "";
            service.stale = Boolean(data.stale);
            service.hasLiveGames = Boolean(data.has_live_games);
            service.leagueLogo = data.league_logo || "";
            service.games = Array.isArray(data.games) ? data.games : [];
            service.news = Array.isArray(data.news) ? data.news : [];
            service.tickerItems = Array.isArray(data.ticker_items) ? data.ticker_items : [];
            let sec = parseInt(data.suggested_poll_sec);
            if (!isNaN(sec) && sec >= 30 && sec <= 1800) {
                service.pollIntervalMs = sec * 1000;
            }
            if (service.active) {
                pollTimer.restart();
            }
        } catch (e) {
            console.log("NbaService JSON parse error:", e);
        }
    }

    function refreshNow() {
        if (fetchProc.running) return;
        service.loading = true;
        fetchProc.running = true;
    }

    onActiveChanged: {
        if (active) {
            if (service.tickerItems.length === 0) {
                cacheReader.running = true;
            }
            refreshNow();
        } else {
            pollTimer.stop();
        }
    }

    Timer {
        id: pollTimer
        interval: service.pollIntervalMs
        running: service.active
        repeat: false
        onTriggered: service.refreshNow()
    }

    Process {
        id: cacheReader
        command: ["bash", "-c", "cat \"" + service.cachePath + "\" 2>/dev/null || true"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (service.tickerItems.length === 0) {
                    service.applyPayload(this.text);
                }
            }
        }
    }

    Process {
        id: fetchProc
        command: ["python3", service.fetcherPath]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                service.loading = false;
                service.applyPayload(this.text);
            }
        }
        onExited: function() {
            service.loading = false;
        }
    }
}
