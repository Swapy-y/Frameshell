pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import "../components/osk.js" as Layout

// ═══════════════════════════════════════════════════════════════════════════
//  Osk.qml - the on-screen keyboard's state and what its keys do. What it looks
//  like is modules/OnScreenKeyboard.qml: a panel that grows up out of the dock in
//  the middle of the bottom edge (Overlay.qml), on the screen with the focused
//  window. The keys themselves are components/osk.js.
//
//  There is no shortcut for it. It is opened on the lock screen or the login
//  screen (their power menu, "Keyboard"), and stays on after you log in with it:
//    the lock screen   calls `qs -c frame ipc call keyboard open` as it unlocks
//                      (modules/Lock.qml)
//    the login screen  (SDDM, extras/frameshell-sddm) writes the time and your name to
//                      /tmp/frameshell-osk-login as it logs you in; read once when
//                      the shell starts (`fromLogin` below)
//  The key left of the arrows hides it.
//
//  A click on a key types it into the focused window, as if pressed on the
//  keyboard; held, it repeats (at the Settings app's Repeat delay / rate).
//  The keyboard never takes the focus itself: click the window you want to type
//  into, then the keys.
//  Shift, Ctrl and Alt hold for the next key (click again to let go), Caps
//  stays until clicked again. Super stays on until it is clicked again, so you
//  can use one shortcut after another (Super, then A, A, 1 ...): with it on a key
//  does what that SUPER shortcut does in hyprland.lua (frameshell_osk_key) - or,
//  with none on it, goes to the focused window like any key. Clicking Super off
//  is letting go of SUPER (it ends SUPER + Space, and speech to text types then).
//
//  The keys go to Hyprland (hl.dsp.send_shortcut: the key with Shift / Ctrl /
//  Alt, to the window with the keyboard focus), so it needs hyprland.lua (Lua
//  Hyprland).
//
//  From a script:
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
    // Super: on until it is clicked again
    property bool superOn: false

    // the keys (components/osk.js): 15 units wide, five rows
    readonly property int unitsWide: Layout.unitsWide
    readonly property var rows: Layout.rows
    readonly property var keys: Layout.keys

    function show() {
        const names = Quickshell.screens.map(s => s.name);
        const fm = Hyprland.focusedMonitor;
        screenName = fm && names.indexOf(fm.name) >= 0 ? fm.name : (names.length ? names[0] : "");
        open = true;
    }

    function hide() {
        open = false;
        release();
        letGoOfSuper();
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

    // the modifiers to send with a key: a letter gets Shift for a capital (Caps only without
    // Ctrl / Alt / Super: Ctrl + C stays Ctrl + C, SUPER + Q stays SUPER + Q), anything else
    // with Shift held
    function modsFor(k) {
        const m = [];
        if (superOn)
            m.push("SUPER");
        if (k.letter ? (ctrl || alt || superOn ? shift : upper) : shift)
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

    // a key with Super on: Hyprland's shortcut on it ("press", and "release" when the key
    // is let go: hyprland.lua's frameshell_osk_key). A hyprland.lua without it: the key goes
    // to the focused window.
    function shortcut(mods, name, phase) {
        if (!Hyprland.usingLua)
            return;
        const args = '"' + mods + '", "' + name + '", "' + phase + '"';
        const without = phase === "press" ? 'hl.dsp.send_shortcut({ mods = "' + mods + '", key = "' + name + '" })' : "function() end";
        Hyprland.dispatch("frameshell_osk_key and frameshell_osk_key(" + args + ") or " + without);
    }

    // Super off: as if SUPER was let go (the "SUPER + SUPER_L" release bind of hyprland.lua)
    function letGoOfSuper() {
        if (!superOn)
            return;
        superOn = false;
        shortcut("SUPER", "SUPER_L", "release");
    }

    // a shortcut pressed with Super on, until its key is let go
    property var heldShortcut: null

    // a key pressed: a modifier switches, any other key is sent (and lets go of Shift / Ctrl /
    // Alt - Super stays)
    function press(k) {
        if (k.kind === "shift") {
            shift = !shift;
        } else if (k.kind === "caps") {
            caps = !caps;
        } else if (k.kind === "ctrl") {
            ctrl = !ctrl;
        } else if (k.kind === "alt") {
            alt = !alt;
        } else if (k.kind === "super") {
            if (superOn)
                letGoOfSuper();
            else
                superOn = true;
        } else if (k.kind === "hide") {
            hide();
        } else if (superOn) {
            // a shortcut: once per click, no repeating
            release();
            const mods = modsFor(k);
            shortcut(mods, k.k, "press");
            heldShortcut = {
                mods: mods,
                name: k.k
            };
            shift = false;
            ctrl = false;
            alt = false;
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

    // the key was let go: no more repeating; a shortcut's key up
    function release() {
        held.stop();
        const s = heldShortcut;
        if (s) {
            heldShortcut = null;
            shortcut(s.mods, s.name, "release");
        }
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

    // ── logged in on the login screen with the keyboard on ───────────────
    // SDDM's greeter (extras/frameshell-sddm/Main.qml) writes "<time in ms> <user>" to
    // /tmp/frameshell-osk-login as it logs you in with its keyboard on (an empty file
    // without). The shell opens its own when that is yours and under 2 minutes old, once:
    // the time it used goes to $XDG_RUNTIME_DIR, so a restart of the shell does not open
    // it again.
    Process {
        id: fromLogin
        command: ["sh", "-c", 'f=/tmp/frameshell-osk-login; seen="${XDG_RUNTIME_DIR:-/tmp}/frameshell-osk-login-seen"\n' + '[ -r "$f" ] || exit 0\n' + 'read -r t who < "$f" || [ -n "$t" ] || exit 0\n' + 'case "$t" in ""|*[!0-9]*) exit 0 ;; esac\n' + '[ "$who" = "$USER" ] || exit 0\n' + '[ "$(cat "$seen" 2>/dev/null)" = "$t" ] && exit 0\n' + 'now=$(date +%s%3N)\n' + 'case "$now" in ""|*[!0-9]*) exit 0 ;; esac\n' + 'age=$((now - t))\n' + '[ "$age" -ge -5000 ] && [ "$age" -le 120000 ] || exit 0\n' + 'printf "%s\\n" "$t" > "$seen"\n' + 'echo open']
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "open")
                    root.show();
            }
        }
    }
    Component.onCompleted: fromLogin.running = true
}
