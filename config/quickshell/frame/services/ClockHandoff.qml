pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ═══════════════════════════════════════════════════════════════════════════
//  ClockHandoff.qml - where the island's clock is, for the lock screen.
//
//  Locking the screen (SUPER + Escape), the clock in the island grows down into
//  the lock screen's big clock, and shrinks back up into the island when you are
//  back in (modules/LockView.qml). The lock screen is its own process
//  (lock.qml), so it can't look at the island: each island (modules/Island.qml,
//  one per screen) says here where its clock is on the screen and how it looks,
//  and this writes it down in
//
//    $XDG_RUNTIME_DIR/frameshell-island-clock.json
//
//  line 1: this process's id (the lock screen ignores the file once that process
//  is gone), then { "screens": { "<screen>": { x, y, width, height, text,
//  family, size, weight, color, fill, cover: { x, y, width, height } } } }.
//  A screen is only in it while its island is closed and still (nothing open,
//  growing or hidden in it), so it changes on hover, and the file is tiny.
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/frameshell-island-clock.json"

    // screen name -> what its island said (only screens whose clock is there to see)
    property var screens: ({})
    // this process's id: the parent of the `sh` below
    property string pid: ""

    // info null: no clock to grow from on that screen now
    function report(name, info) {
        if (!name)
            return;
        const next = Object.assign({}, screens);
        if (info)
            next[name] = info;
        else if (next[name] !== undefined)
            delete next[name];
        else
            return;
        screens = next;
        Qt.callLater(root.write);       // several screens in one go: one write
    }

    function write() {
        if (pid.length === 0)
            return;                     // written once the id is known
        file.setText(pid + "\n" + JSON.stringify({
            screens: screens
        }) + "\n");
    }

    FileView {
        id: file
        path: root.path
        preload: false                  // only written here
        printErrors: false
        atomicWrites: true              // the lock screen never reads half a file
    }

    Process {
        running: true
        command: ["sh", "-c", "echo \"$PPID\""]
        stdout: StdioCollector {
            onStreamFinished: {
                root.pid = text.trim();
                root.write();
            }
        }
    }
}
