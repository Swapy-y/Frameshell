pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  Osk.qml - the on-screen keyboard's keys and state (SUPER + \). What it looks
//  like is modules/OnScreenKeyboard.qml: a panel that grows up out of the dock in
//  the middle of the bottom edge (Overlay.qml), on the screen with the focused window.
//
//  A click on a key types it into the focused window, as if pressed on the
//  keyboard; held, it repeats (at the Settings app's Repeat delay / rate).
//  The keyboard never takes the focus itself: click the window you want to type
//  into, then the keys.
//  Shift, Ctrl and Alt hold for the next key (click again to let go), Caps
//  stays until clicked again. The key next to the arrows hides the keyboard,
//  like SUPER + \ again.
//
//  The keys go to Hyprland (hl.dsp.send_shortcut: the key with Shift / Ctrl /
//  Alt, to the window with the keyboard focus), so it needs hyprland.lua (Lua
//  Hyprland).
//
//  Started by hyprland.lua with an event on Hyprland's socket
//  ("custom>>frameshell-osk toggle"), or by hand:
//    qs -c frame ipc call keyboard toggle | open | close
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    property bool open: false
    property string screenName: ""          // the screen it is on

    // the modifiers held for the next key
    property bool shift: false
    property bool caps: false
    property bool ctrl: false
    property bool alt: false

    // ── the keys: 15 units wide, five rows ───────────────────────────────
    //   k      the key (an xkb key name: Hyprland finds it on the keyboard layout)
    //   l / s  its label, and with Shift
    //   kind   "char" (types something), "key" (Esc, Enter, arrows ...), "shift", "caps",
    //          "ctrl", "alt", "hide"
    //   icon   drawn instead of a label (OnScreenKeyboard.qml's KeyIcon)
    //   w      width in units (1 = a letter)
    readonly property int unitsWide: 15
    readonly property var rows: {
        function chars(list) {
            return list.map(c => ({
                        k: c[0],
                        l: c[1],
                        s: c[2],
                        kind: "char",
                        letter: false,
                        w: 1
                    }));
        }
        function letters(str) {
            return str.split("").map(c => ({
                        k: c,
                        l: c,
                        s: c.toUpperCase(),
                        kind: "char",
                        letter: true,
                        w: 1
                    }));
        }
        function key(k, w, extra) {
            return Object.assign({
                k: k,
                l: "",
                s: "",
                kind: "key",
                letter: false,
                w: w
            }, extra || {});
        }
        return [chars([["grave", "`", "~"], ["1", "1", "!"], ["2", "2", "@"], ["3", "3", "#"], ["4", "4", "$"], ["5", "5", "%"], ["6", "6", "^"], ["7", "7", "&"], ["8", "8", "*"], ["9", "9", "("], ["0", "0", ")"], ["minus", "-", "_"], ["equal", "=", "+"]]).concat([key("BackSpace", 2, {
                    icon: "backspace"
                })]), [key("Tab", 1.5, {
                    icon: "tab"
                })].concat(letters("qwertyuiop"), chars([["bracketleft", "[", "{"], ["bracketright", "]", "}"], ["backslash", "\\", "|"]])).map((c, i) => i === 13 ? Object.assign({}, c, {
                        w: 1.5
                    }) : c), [key("", 1.75, {
                    kind: "caps",
                    icon: "caps"
                })].concat(letters("asdfghjkl"), chars([["semicolon", ";", ":"], ["apostrophe", "'", "\""]]), [key("Return", 2.25, {
                        icon: "enter"
                    })]), [key("", 2.5, {
                    kind: "shift",
                    icon: "shift"
                })].concat(letters("zxcvbnm"), chars([["comma", ",", "<"], ["period", ".", ">"], ["slash", "/", "?"]]), [key("Up", 1.25, {
                        icon: "up"
                    }), key("", 1.25, {
                        kind: "shift",
                        icon: "shift"
                    })]), [key("Escape", 1.25, {
                    l: "Esc",
                    s: "Esc"
                }), key("", 1.25, {
                    kind: "ctrl",
                    l: "Ctrl",
                    s: "Ctrl"
                }), key("", 1.25, {
                    kind: "alt",
                    l: "Alt",
                    s: "Alt"
                }), key("space", 6.25), key("", 1.25, {
                    kind: "hide",
                    icon: "hide"
                }), key("Left", 1.25, {
                    icon: "left"
                }), key("Down", 1.25, {
                    icon: "down"
                }), key("Right", 1.25, {
                    icon: "right"
                })]];
    }

    // every key with its place: {key, row, x (units)}
    readonly property var keys: {
        const out = [];
        for (let r = 0; r < rows.length; r++) {
            let x = 0;
            for (const k of rows[r]) {
                out.push({
                    key: k,
                    row: r,
                    x: x
                });
                x += k.w;
            }
        }
        return out;
    }

    function show() {
        const names = Quickshell.screens.map(s => s.name);
        const fm = Hyprland.focusedMonitor;
        screenName = fm && names.indexOf(fm.name) >= 0 ? fm.name : (names.length ? names[0] : "");
        open = true;
    }

    function hide() {
        open = false;
        held.stop();
        shift = false;
        ctrl = false;
        alt = false;
    }

    function toggle() {
        if (open)
            hide();
        else
            show();
    }

    // a letter in capitals (Caps or Shift, not both)
    readonly property bool upper: caps !== shift

    // what a key shows: its label, with Shift (or, for a letter, in capitals)
    function label(k) {
        if (k.kind !== "char")
            return k.l;
        return (k.letter ? upper : shift) ? k.s : k.l;
    }

    // a modifier key that is on
    function latched(k) {
        return (k.kind === "shift" && shift) || (k.kind === "caps" && caps) || (k.kind === "ctrl" && ctrl) || (k.kind === "alt" && alt);
    }

    // the modifiers to send with a key: a letter gets Shift for a capital (Caps only without
    // Ctrl / Alt: Ctrl + C stays Ctrl + C), anything else with Shift held
    function modsFor(k) {
        const m = [];
        if (k.letter ? (ctrl || alt ? shift : upper) : shift)
            m.push("SHIFT");
        if (ctrl)
            m.push("CTRL");
        if (alt)
            m.push("ALT");
        return m.join(" ");
    }

    // the key to the window with the keyboard focus (through Hyprland)
    function send(mods, name) {
        if (Hyprland.usingLua)
            Hyprland.dispatch('hl.dsp.send_shortcut({ mods = "' + mods + '", key = "' + name + '" })');
    }

    // a key pressed: a modifier switches, any other key is sent (and lets go of Shift / Ctrl / Alt)
    function press(k) {
        if (k.kind === "shift") {
            shift = !shift;
        } else if (k.kind === "caps") {
            caps = !caps;
        } else if (k.kind === "ctrl") {
            ctrl = !ctrl;
        } else if (k.kind === "alt") {
            alt = !alt;
        } else if (k.kind === "hide") {
            hide();
        } else {
            const mods = modsFor(k);
            send(mods, k.k);
            shift = false;
            ctrl = false;
            alt = false;
            // held: it repeats, with the same modifiers (Esc does not)
            if (k.k !== "Escape" && Config.repeatRate > 0) {
                held.mods = mods;
                held.name = k.k;
                held.interval = Math.max(100, Math.round(Config.repeatDelay));
                held.restart();
            }
        }
    }

    // the key was let go: no more repeating
    function release() {
        held.stop();
    }

    // a held key repeating
    Timer {
        id: held
        property string mods: ""
        property string name: ""
        repeat: true
        onTriggered: {
            interval = Math.max(10, Math.round(1000 / Config.repeatRate));
            root.send(mods, name);
        }
    }

    IpcHandler {
        target: "keyboard"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }
    }

    // SUPER + \ (hyprland.lua): "custom>>frameshell-osk toggle"
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "custom" && event.data === "frameshell-osk toggle")
                root.toggle();
        }
    }
}
