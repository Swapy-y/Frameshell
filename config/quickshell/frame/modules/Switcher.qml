import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  Switcher.qml - app switcher ("Switch between open windows", Super+Space).
//
//  Hyprland binds call it through IPC (see hyprland.lua):
//    qs -c frame ipc call switcher next      (Super+Space)
//    qs -c frame ipc call switcher prev      (not bound by default)
//    qs -c frame ipc call switcher release   (Super released -> switch to the selected window)
//
//  Hold Super and tap Space to walk through the apps, let go of Super to
//  switch. Alt works the same way if you bind the switcher to Alt+Tab instead.
//
//  Any other shortcut closes it, without switching (SUPER + arrow keys,
//  SUPER + Q ...): hyprland.lua does that while it knows the switcher is open
//  (frameshell_switcher). So does a click anywhere outside it (SUPER held: Hyprland's
//  SUPER + drag is off meanwhile).
//
//  The island grows into it (components/IslandSheet.qml): the title, a thin line and
//  the apps under it, all on one rounded dark tile, like the launcher. It fits its content: with 2 open apps
//  it shows 2 rows, with more than Config.switcherMaxRows the list scrolls (Space,
//  Tab, arrow keys or the mouse wheel). Its width follows the longest app name.
//  Each row also has its window's title under the name - unless "Less app switcher
//  info" is on (Config.lessSwitcherInfo, the Settings app's Appearance page).
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    property bool open: false
    property var items: []

    // hyprland.lua closes the switcher when another shortcut is used while it is open:
    // tell it when it opens and closes (a hyprland.lua without frameshell_switcher: nothing)
    onOpenChanged: {
        if (Hyprland.usingLua)
            Hyprland.dispatch("(frameshell_switcher or function() return function() end end)(" + open + ")");
    }
    property int index: 0

    // Every IPC call is a separate `qs` process, so on a very quick Super+Space
    // tap the "Super released" call can arrive *before* the "Space pressed" call. We
    // remember a release that found the switcher closed, and if a step follows
    // right after it, we switch immediately instead of opening a switcher that
    // would wait for a release which has already happened.
    property double lastRelease: 0

    function step(dir) {
        if (!open) {
            const list = Apps.ordered.slice();
            if (list.length === 0)
                return;
            const start = list.length > 1 ? (dir > 0 ? 1 : list.length - 1) : 0;
            if (Date.now() - lastRelease < 250) {
                lastRelease = 0;
                Apps.activate(list[start]);
                return;
            }
            items = list;
            index = start;
            open = true;
        } else if (items.length > 0) {
            index = (index + dir + items.length) % items.length;
        }
    }

    // Switch to the selected window. While the switcher holds the keyboard
    // (an "exclusive" layer) Hyprland refuses to give it to a window, and when
    // the switcher lets go it hands the keyboard back to the previous window.
    // So the window is focused right away (the workspace changes at once) and
    // once more a moment later, after the switcher has let go: then it really
    // gets the keyboard and you can type into it straight away.
    property var pending: null

    function confirm() {
        if (!open)
            return;
        open = false;
        const t = items[index];
        if (t) {
            Apps.activate(t);
            pending = t;
            refocus.restart();
        }
    }

    Timer {
        id: refocus
        interval: 120
        onTriggered: {
            const t = root.pending;
            root.pending = null;
            if (t && Apps.ordered.indexOf(t) >= 0)
                Apps.focusOnly(t);
        }
    }

    // Super (or Alt) was released
    function released() {
        if (open)
            confirm();
        else
            lastRelease = Date.now();
    }

    function cancel() {
        open = false;
    }

    IpcHandler {
        target: "switcher"

        function next(): void {
            root.step(1);
        }

        function prev(): void {
            root.step(-1);
        }

        function release(): void {
            root.released();
        }

        function confirm(): void {
            root.confirm();
        }

        function cancel(): void {
            root.cancel();
        }
    }

    // each row shows its window's title in smaller text under the app name (Apps.windowDetail),
    // so two windows of one app (two Firefox windows: the tab each is on) can be told apart -
    // unless "Less app switcher info" is on (the Settings app's Appearance page)
    readonly property bool windowInfo: Config.switcherWindowInfo
    function detailOf(t) {
        return windowInfo ? Apps.windowDetail(t, Apps.info(t).name) : "";
    }

    // geometry: the launcher's tile, rows and sides
    // (the rows a little taller with the window info under the names)
    readonly property real rowH: Theme.pop(windowInfo ? 56 : 50)
    readonly property real rowGap: Theme.pop(2)
    readonly property real pad: Theme.px(10)           // round the tile
    readonly property real rowPad: Theme.px(6)         // from the tile's sides to the rows' cards
    readonly property real minW: Theme.pop(420)
    readonly property real maxW: Theme.pop(620)        // the launcher's width
    function listHeight(rows) {
        return rows * rowH + (rows - 1) * rowGap;
    }

    FontMetrics {
        id: fm
        font.family: Theme.font
        font.pixelSize: Theme.pop(17)
        font.weight: Font.Medium
    }
    FontMetrics {
        id: fmDetail
        font.family: Theme.font
        font.pixelSize: Theme.pop(13)
        font.weight: Font.Normal
    }

    // width: icon + longest name (or window title under it) + paddings (as AppRow lays them
    // out); a long title is cut off with "…" at the launcher's width
    readonly property real wantedW: {
        let longest = 0;
        for (let i = 0; i < items.length; i++) {
            longest = Math.max(longest, fm.advanceWidth(Apps.info(items[i]).name));
            if (windowInfo)
                longest = Math.max(longest, fmDetail.advanceWidth(detailOf(items[i])));
        }
        return Math.min(maxW, Math.max(minW, Math.ceil(2 * (pad + rowPad) + Theme.pop(10 + 32 + 14 + 14) + longest)));
    }
    readonly property real shownRows: Math.max(1, Math.min(items.length, Config.switcherMaxRows))

    // The island grows into it (components/IslandSheet.qml): the title and the open apps
    // on their tile, and it shrinks back into the notch. In its
    // own window above everything (it also opens over a fullscreen app), with the
    // island's colours (framePalette).
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            // the island's colours for its pieces (Config.paletteFor)
            readonly property bool framePalette: true

            // stays alive until it has shrunk back into the notch
            visible: root.open || sheet.shown

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "frame-switcher"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            // the whole screen; while open everything outside it is a click-catcher that
            // closes it (without switching), like the launcher's
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            mask: Region {
                item: root.open ? backdrop : sheet.area
            }

            Item {
                id: backdrop
                anchors.fill: parent

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onPressed: root.cancel()
                }
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        root.cancel();
                    } else if (event.key === Qt.Key_Space && (event.modifiers & (Qt.MetaModifier | Qt.AltModifier))) {
                        // Super+Space reached the switcher itself: next app
                        root.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.confirm();
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                        root.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                        root.step(-1);
                    }
                    event.accepted = true;
                }

                // letting go of Super (or Alt) confirms (when this window already has the keyboard)
                Keys.onReleased: event => {
                    if (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta || event.key === Qt.Key_Alt) {
                        root.confirm();
                        event.accepted = true;
                    }
                }
            }

            IslandSheet {
                id: sheet

                // the title's row, the tile's first; under it the line
                readonly property real titleRowH: Theme.pop(46)
                readonly property real listTop: contentTop + root.pad + titleRowH + 1 + root.rowPad

                open: root.open
                sheetW: root.wantedW
                sheetH: listTop + root.listHeight(root.shownRows) + root.rowPad + root.pad

                // the tile behind it all
                Rectangle {
                    id: tile
                    x: root.pad
                    y: sheet.contentTop + root.pad
                    width: parent.width - 2 * root.pad
                    height: Math.max(0, parent.height - y - root.pad)
                    radius: Theme.px(16)
                    color: Config.frameColors.cardBackground
                    antialiasing: true
                }

                // the title, as the clipboard's
                Txt {
                    x: Math.round((parent.width - width) / 2)
                    y: tile.y + Math.round((sheet.titleRowH - height) / 2)
                    text: "Switch app"
                    font.pixelSize: Theme.pop(21)
                    font.family: Theme.fontDisplay
                    font.weight: Font.DemiBold
                }

                // the line under it, from the icons on (as the launcher's)
                Rectangle {
                    x: root.pad + root.rowPad + Theme.pop(10)
                    y: tile.y + sheet.titleRowH
                    width: parent.width - 2 * x
                    height: 1
                    color: Config.frameColors.tileButton
                }

                ListView {
                    id: list
                    x: root.pad + root.rowPad
                    y: sheet.listTop
                    width: parent.width - 2 * x
                    height: root.listHeight(root.shownRows)
                    interactive: root.items.length > Config.switcherMaxRows     // wheel / drag scrolling
                    clip: true
                    spacing: root.rowGap
                    model: root.items
                    currentIndex: root.index
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0

                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: AppRow {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property var inf: Apps.info(modelData)

                        width: list.width
                        height: root.rowH
                        name: inf.name
                        icon: inf.icon
                        // the window's title (live: a tab switch in Firefox changes it)
                        detail: root.windowInfo ? Apps.windowDetail(modelData, inf.name) : ""
                        selected: index === root.index
                        faded: Apps.isMinimized(modelData)      // minimized (SUPER + H): faded, as on the dock
                        onClicked: {
                            root.index = row.index;
                            root.confirm();
                        }
                    }
                }
            }
        }
    }
}
