//@ pragma UseQApplication
import QtQuick
import Quickshell
import "monitors"
import "emoji"
import "focustime"
import "calendar"
import "music"
import "nba"
import "windowswitcher"
import "overview"

ShellRoot {
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed(errorString) { Quickshell.inhibitReloadPopup() }
    }

    Main {}
    TopBar {
        calendarWindow: calWindow
        musicWindow: musWindow
        nbaWindow: nbaWinRef
    }
    Floating {}
    ScreenCorners {}
    Osd {}
    WindowSwitcherWindow {}
    OverviewWindow {}
    MonitorWindow {}
    EmojiWindow {}
    FocusTimeWindow {}
    CalendarWindow {
        id: calWindow
        onDockedOpened: {
            musWindow.closeIfDocked()
            nbaWinRef.closeIfDocked()
        }
    }
    MusicWindow {
        id: musWindow
        onDockedOpened: {
            calWindow.closeIfDocked()
            nbaWinRef.closeIfDocked()
        }
    }
    NbaWindow {
        id: nbaWinRef
        onDockedOpened: {
            calWindow.closeIfDocked()
            musWindow.closeIfDocked()
        }
    }
}

