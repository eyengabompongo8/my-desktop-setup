import QtQuick
import "../"

Item {
    id: preloaderContainer
    visible: false

    required property var masterWindow

    property var widgetCache: ({})

    function preloadWidget(name) {
        if (widgetCache[name]) return;
        let t = masterWindow.getLayout(name);
        if (!t || !t.comp) return;
        let comp = Qt.createComponent("../" + t.comp);
        if (comp.status === Component.Ready) {
            let obj = comp.createObject(preloaderContainer, {
                "notifModel": masterWindow.notifModel,
                "liveNotifs": masterWindow.liveNotifs,
                "visible": false
            });
            if (obj) widgetCache[name] = obj;
        } else if (comp.status === Component.Error) {
            console.log("Error preloading widget " + name + ":", comp.errorString());
        }
    }

    Component.onCompleted: {
        Qt.callLater(() => preloadWidget("settings"));
        Qt.callLater(() => preloadWidget("windowswitcher"));
        preloadStaggerTimer.start();
    }

    Timer {
        id: preloadStaggerTimer
        interval: 900
        repeat: false
        onTriggered: {
            preloadWidget("applauncher");
            Qt.callLater(() => preloadWidget("clipboard"));
        }
    }
}