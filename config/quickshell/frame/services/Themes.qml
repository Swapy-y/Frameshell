pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  Themes.qml - the colour themes you can switch between (SUPER + CTRL + Up / Down,
//  the theme switcher in the island, from the first to the last) and the one in use.
//
//  The themes and their colours are in Config.qml (`themes`); the one in use is
//  Config.themeName. Works like services/Wallpapers.qml.
//
//  GTK and Qt apps follow it: scripts/theme.sh switches their themes (and keeps
//  the name for the next start) when you pick one, and once when the shell
//  starts (after an update of the configs, say).
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    readonly property var list: Config.themes
    readonly property int count: list.length
    // the theme in use
    readonly property int index: Math.max(0, list.findIndex(t => t.name === Config.theme.name))

    // ── switching ─────────────────────────────────────────────────────────
    // SUPER + CTRL + Up / Down move through the themes, from the first to the last (no
    // loop: past either end nothing happens); the colours do not change yet.
    // Enter uses the one in the middle (Ui.applySwitcher() calls apply()).
    //
    // `cursor`: the theme the switcher is on, list[cursor].
    property int cursor: 0
    readonly property int selectedIndex: count > 0 ? Math.max(0, Math.min(count - 1, cursor)) : -1
    signal jumped                       // the cursor moved without sliding: the strip follows at once

    // the switcher opens: start at the theme in use
    function startBrowsing() {
        cursor = index;
        jumped();
    }

    // SUPER + CTRL + Up = +1, SUPER + CTRL + Down = -1
    function browse(direction) {
        const next = selectedIndex + direction;
        if (next >= 0 && next < count)
            cursor = next;          // past the first / last: nothing happens
    }

    // a click on a theme `offset` places beside the middle one
    function browseBy(offset) {
        if (count > 0)
            cursor = Math.max(0, Math.min(count - 1, selectedIndex + offset));
    }

    // the theme the switcher is on is used from now on
    function apply() {
        if (selectedIndex < 0)
            return;
        const name = list[selectedIndex].name;
        if (name === Config.theme.name)
            return;
        Config.themeName = name;
        follow();
    }

    // a theme becomes the one in use (the Settings app's Theme page)
    function set(name) {
        if (name === Config.theme.name || !list.some(t => t.name === name))
            return;
        Config.themeName = name;
        follow();
    }

    // a theme's five colours, as its card shows them (the switcher, the Settings app):
    // its greys, its text colours and the focused window's border (windowBorderActive), from the
    // darkest to the lightest
    function dots(theme) {
        if (!theme)
            return [];
        const colours = ["blockDim", "textTertiary", "textSecondary", "text", "windowBorderActive"].map(k => Config.themeColor(theme, k));
        const light = c => {
            const q = Qt.lighter(c, 1);     // any colour text as a colour
            return 0.2126 * q.r + 0.7152 * q.g + 0.0722 * q.b;
        };
        return colours.map(c => ({ c: c, l: light(c) })).sort((a, b) => a.l - b.l).map(d => d.c);
    }

    // ── window borders ────────────────────────────────────────────────────
    // A colour of Config.qml ("#c4c4c4", "#80c4c4c4") as Hyprland writes it
    // ("rgba(c4c4c4ff)"): the window borders of the theme in use (windowBorderActive /
    // windowBorderInactive) go to Hyprland like this (modules/HyprSync.qml).
    function hyprColor(c) {
        const q = Qt.lighter(c, 1);         // any colour text as a colour
        const hex = v => ("0" + Math.max(0, Math.min(255, Math.round(v * 255))).toString(16)).slice(-2);
        return "rgba(" + hex(q.r) + hex(q.g) + hex(q.b) + hex(q.a) + ")";
    }

    // ── the login screen ──────────────────────────────────────────────────
    // SDDM's Frameshell theme (Config.lockTheme) reads theme.conf and, over it,
    // theme.conf.user. install.sh makes that file yours; the shell writes the login
    // colours into it (loginCard ... in Config.qml) and the colour theme's tiles and
    // buttons (Config.frameColors), and the lock screen reads the same two files (modules/Lock.qml).
    property bool loginConfFound: false
    FileView {
        id: loginConf
        path: Config.lockTheme + "/theme.conf.user"
        printErrors: false
        blockLoading: true
        atomicWrites: false             // only this file is yours, not the folder
        onLoaded: {
            root.loginConfFound = true;
            if (Config.themeRead)       // read after the start's follow(): write now
                root.writeLogin();
        }
        onLoadFailed: root.loginConfFound = false
    }

    function writeLogin() {
        if (!loginConfFound)
            return;                     // no login theme, or install.sh did not make the file
        // #rrggbb (a colour's own text can be #aarrggbb or a name)
        const hex = c => {
            const q = Qt.lighter(c, 1);
            const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2);
            return "#" + h(q.r) + h(q.g) + h(q.b);
        };
        const text = "[General]\n" +
            "# Written by the shell (services/Themes.qml): the login screen's colours,\n" +
            "# loginCard ... in ~/.config/quickshell/frame/Config.qml and the\n" +
            "# colour theme's tiles and buttons. It wins over theme.conf; change the colours in Config.qml, not here.\n" +
            "backgroundColor=" + hex(Config.loginCard) + "\n" +
            "textColor=" + hex(Config.loginText) + "\n" +
            "accentColor=" + hex(Config.loginAccent) + "\n" +
            "cornerColor=" + hex(Config.loginCornerText) + "\n" +
            "fieldColor=" + hex(Config.loginField) + "\n" +
            "hourColor=" + hex(Config.loginClockHours) + "\n" +
            "minuteColor=" + hex(Config.loginClockMinutes) + "\n" +
            "errorColor=" + hex(Config.loginErrorCard) + "\n" +
            "accentTextColor=" + hex(Config.loginButtonArrow) + "\n" +
            "# what is on the black: the tiles, the buttons and keys on them (under the pointer,\n" +
            "# a pressed key) and a menu row under the pointer\n" +
            "tileColor=" + hex(Config.frameColors.cardBackground) + "\n" +
            "buttonColor=" + hex(Config.frameColors.tileButton) + "\n" +
            "buttonHoverColor=" + hex(Config.frameColors.tileButtonHover) + "\n" +
            "buttonDownColor=" + hex(Config.frameColors.tileDim) + "\n" +
            "rowHoverColor=" + hex(Config.frameColors.tileHover) + "\n" +
            "# the thin lines between a menu's rows\n" +
            "lineColor=" + hex(Config.divider) + "\n" +
            "# the shell's shapes, in screen pixels: the screen's corners (Corner rounding), the\n" +
            "# panels and notches (cornerRadius); and its power button (the logo or the sign)\n" +
            "cornerRounding=" + Config.cornerRounding + "\n" +
            "cornerRadius=" + Config.cornerRadius + "\n" +
            "powerLogo=" + (Store.powerLogo ? "true" : "false") + "\n";
        if (loginConf.text() !== text)
            loginConf.setText(text);
    }

    // the login screen follows the Settings app's Corner rounding and power button too
    Connections {
        target: Config
        function onCornerRoundingChanged() {
            root.writeLogin();
        }
        function onCornerRadiusChanged() {
            root.writeLogin();
        }
    }
    Connections {
        target: Store
        function onPowerLogoChanged() {
            root.writeLogin();
        }
    }

    // GTK and Qt apps (and the remembered name) follow the theme in use, and the
    // login screen
    function follow() {
        Qt.callLater(runScript);
        writeLogin();
    }
    // once for all changes of one moment (a preset sets the theme and Bubble mode: two runs
    // side by side could end with the older one's kitty config)
    function runScript() {
        // Bubble mode, for kitty's config ("": not read yet, the script looks itself)
        const bubble = Config.blurRead ? String(Config.bubbleMode) : "";
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/theme.sh"), Config.theme.name, bubble]);
    }
    // once at start, when Config.qml has read which theme you picked
    Component.onCompleted: {
        if (Config.themeRead)
            follow();
    }
    Connections {
        target: Config
        function onThemeReadChanged() {
            if (Config.themeRead)
                root.follow();
        }
        // kitty has a config of its own for it
        function onBubbleModeChanged() {
            if (Config.themeRead)
                root.follow();
        }
    }
}
