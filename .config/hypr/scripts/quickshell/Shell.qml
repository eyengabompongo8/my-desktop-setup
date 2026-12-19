//@ pragma UseQApplication
import QtQuick
import Quickshell
import "monitors"
import "emoji"
import "focustime"

ShellRoot {
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed(errorString) { Quickshell.inhibitReloadPopup() }
    }

    Main {}
    TopBar {}
    Floating {}
    ScreenCorners {}
    Osd {}
    MonitorWindow {}
    EmojiWindow {}
    FocusTimeWindow {}
}

