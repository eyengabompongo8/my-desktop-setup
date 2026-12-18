import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "../"

FloatingWindow {
    id: monitorWin

    MatugenColors { id: _theme }
    Scaler {
        id: scaler
        currentWidth: Screen.width
    }

    title: "Display Settings"
    visible: false
    implicitWidth: scaler.s(900)
    implicitHeight: scaler.s(490)
    minimumSize: Qt.size(scaler.s(760), scaler.s(440))
    color: _theme.base

    IpcHandler {
        target: "monitors"

        function toggle() {
            monitorWin.visible = !monitorWin.visible;
        }

        function open() {
            monitorWin.visible = true;
        }

        function close() {
            monitorWin.visible = false;
        }
    }

    Loader {
        id: monitorLoader
        anchors.fill: parent
        active: monitorWin.visible
        source: "MonitorPopup.qml"

        onLoaded: {
            if (item) {
                item.standaloneWindow = true;
                item.requestClose.connect(function() {
                    monitorWin.visible = false;
                });
                item.forceActiveFocus();
            }
        }
    }
}
