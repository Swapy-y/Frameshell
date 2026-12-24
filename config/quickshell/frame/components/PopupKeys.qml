import QtQuick
import QtQuick.Window
import Quickshell.Hyprland
import Quickshell.Wayland

// ═══════════════════════════════════════════════════════════════════════════
//  PopupKeys.qml - the keyboard for a pop-up out of the island ("Shut down?", the Wi-Fi /
//  Bluetooth card, the password dialog). `mode` is what its window asks Hyprland for
//  (WlrLayershell.keyboardFocus):
//
//    Exclusive  only until it has the keyboard: Hyprland hands it over at once
//    OnDemand   from then on: it keeps the keyboard, but Hyprland can focus windows. While it
//               is Exclusive it can't - go to another workspace then, and it still takes the
//               window you left for the focused one: closing the pop-up put you back there
//
//  Another workspace or window meanwhile: the window there is the focused one, and the
//  pop-up takes the keyboard back. Put it into the pop-up's window.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property bool open: false
    property bool active: Window.active         // the pop-up's window has the keyboard
    property bool asking: false
    readonly property int mode: !open ? WlrKeyboardFocus.None : (asking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)

    onOpenChanged: asking = open
    Component.onCompleted: asking = open
    onActiveChanged: {
        if (active)
            asking = false;
    }

    // the focus went somewhere else: once that is done
    function back() {
        if (open)
            settle.restart();
    }
    Timer {
        id: settle
        interval: 10
        onTriggered: root.asking = root.open && !root.active
    }
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            root.back();
        }
    }
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            root.back();
        }
    }

    // something else keeps it (another pop-up on top): don't hold on to it, the pointer moving
    // over the pop-up brings it back
    Timer {
        interval: 500
        running: root.asking
        onTriggered: root.asking = false
    }
}
