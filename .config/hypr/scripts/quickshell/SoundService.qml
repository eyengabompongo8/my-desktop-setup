pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "./"

Item {
    id: soundService

    readonly property string soundsDir: Quickshell.env("HOME") + "/.config/hypr/scripts/quickshell/sounds"
    readonly property string scriptPath: soundsDir + "/play_sound.sh"

    property bool enabled: Config.getSetting("sfxEnabled", true)
    property real volume: Config.getSetting("sfxVolume", 0.7)
    property string pack: Config.getSetting("sfxPack", "default")
    property bool notificationsEnabled: Config.getSetting("sfxNotifications", true)
    property bool togglesEnabled: Config.getSetting("sfxToggles", true)
    property bool screenshotsEnabled: Config.getSetting("sfxScreenshots", true)
    property bool warningsEnabled: Config.getSetting("sfxWarnings", true)

    Connections {
        target: Config
        function onDataReadyChanged() {
            if (Config.dataReady) {
                soundService.enabled = Config.getSetting("sfxEnabled", soundService.enabled);
                soundService.volume = Config.getSetting("sfxVolume", soundService.volume);
                soundService.pack = Config.getSetting("sfxPack", soundService.pack);
                soundService.notificationsEnabled = Config.getSetting("sfxNotifications", soundService.notificationsEnabled);
                soundService.togglesEnabled = Config.getSetting("sfxToggles", soundService.togglesEnabled);
                soundService.screenshotsEnabled = Config.getSetting("sfxScreenshots", soundService.screenshotsEnabled);
                soundService.warningsEnabled = Config.getSetting("sfxWarnings", soundService.warningsEnabled);
            }
        }
    }

    function setEnabled(val) {
        let b = Boolean(val);
        soundService.enabled = b;
        Config.setSetting("sfxEnabled", b);
    }

    function setVolume(val) {
        let clamped = Math.max(0.0, Math.min(1.0, Number(val)));
        let rounded = Math.round(clamped * 100) / 100;
        soundService.volume = rounded;
        Config.setSetting("sfxVolume", rounded);
    }

    function setPack(val) {
        let p = String(val || "default");
        soundService.pack = p;
        Config.setSetting("sfxPack", p);
    }

    function setNotificationsEnabled(val) {
        let b = Boolean(val);
        soundService.notificationsEnabled = b;
        Config.setSetting("sfxNotifications", b);
    }

    function setTogglesEnabled(val) {
        let b = Boolean(val);
        soundService.togglesEnabled = b;
        Config.setSetting("sfxToggles", b);
    }

    function setScreenshotsEnabled(val) {
        let b = Boolean(val);
        soundService.screenshotsEnabled = b;
        Config.setSetting("sfxScreenshots", b);
    }

    function setWarningsEnabled(val) {
        let b = Boolean(val);
        soundService.warningsEnabled = b;
        Config.setSetting("sfxWarnings", b);
    }

    function play(eventName, optVolume) {
        if (!soundService.enabled) return;

        let vol = (optVolume !== undefined && optVolume !== null) ? Number(optVolume) : soundService.volume;
        if (vol <= 0.0) return;
        if (vol > 1.0) vol = 1.0;

        let name = String(eventName || "").trim();
        if (name === "") return;

        if ((name === "notification" || name === "message") && !soundService.notificationsEnabled) return;
        if (name === "toggle" && !soundService.togglesEnabled) return;
        if (name === "screenshot" && !soundService.screenshotsEnabled) return;
        if (name === "warning" && !soundService.warningsEnabled) return;

        Quickshell.execDetached(["bash", scriptPath, name, String(vol), soundService.pack]);
    }

    function playNotification() { play("notification"); }
    function playToggle() { play("toggle"); }
    function playScreenshot() { play("screenshot"); }
    function playWarning() { play("warning"); }
    function playConnect() { play("connect"); }
    function playDisconnect() { play("disconnect"); }
    function playVolume() { play("volume"); }
}
