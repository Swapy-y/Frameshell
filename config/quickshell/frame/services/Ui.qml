pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

// ═══════════════════════════════════════════════════════════════════════════
//  Ui.qml - Shared UI state (what is open right now).
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    property bool powerOpen: false
    property bool calendarOpen: false
    property bool calendarTyping: false     // typing a reminder in the calendar (modules/CalendarPanel.qml)
    property bool noteEditing: false
    property bool clipboardSearching: false // typing in the clipboard's search field (modules/ClipboardPanel.qml)
    property string confirm: ""             // "shutdown" / "reboot" / "logout": the "Shut down?" / "Restart?" / "Log out?" card (modules/PowerConfirm.qml)
    property bool loggingOut: false         // the screen fades to black and the session ends (modules/Curtain.qml, PowerActions.logout())

    // After logging in the whole desktop (wallpaper, frame, bar) fades in together,
    // once the wallpaper has loaded (modules/Wallpaper.qml sets these, Overlay follows).
    // Instant after a reload of the shell.
    property bool revealed: false
    property bool revealInstant: false

    property string netPage: ""             // "wifi" / "bluetooth": the card out of the island (modules/NetPopup.qml)
    property bool wallpaperOpen: false      // the wallpaper switcher in the island (SUPER + CTRL + Left / Right, modules/Island.qml)
    property bool themeOpen: false          // the theme switcher in the island (SUPER + CTRL + Up / Down, the same place)
    property bool settingsOpen: false       // the Settings app's window (modules/Settings.qml)
    property string settingsPage: ""        // ... go to this page of it ("ai"); it empties this again
    property bool aiOpen: false             // the AI chat is open and has the keyboard (services/Ai.qml)
    // launcher / switcher sheets growing out of the island, open or still closing
    // (components/IslandSheet.qml): while there is one the island's top row steps aside
    property int islandSheets: 0
    // the screens where a window covers the whole screen as a floating window (F11 on a
    // workspace without tiling, hyprland.lua: ipc call ui cover): the overlay hides there, as
    // Hyprland hides it for its own fullscreen (modules/Overlay.qml)
    property var coveredScreens: []
    property bool coverSnap: false          // the overlay hides without its fade this once (setCovered)
    function setCovered(screens, snap) {
        coverSnap = snap === true;
        coveredScreens = screens;
        if (coverSnap)
            Qt.callLater(() => coverSnap = false);
    }
    signal wallpaperShown                   // ... a key was pressed: the picture it is on counts from now
    signal themeShown                       // ... the same for the theme switcher

    // what takes the keyboard in the overlay (the Wi-Fi / Bluetooth card is its own window, with its
    // own backdrop): typing in a panel, and the wallpaper / theme switcher. Esc or a click outside
    // ends it. Not the power menu and the calendar themselves: they leave the keyboard and the focus
    // to your windows (so they stay open while you go to another workspace)
    readonly property bool anyPopup: otherPopup || clipboardSearching
    readonly property bool otherPopup: calendarTyping || noteEditing || wallpaperOpen || themeOpen      // ... without the clipboard's search

    // The power menu / the calendar is open: until a click anywhere off it, or the pointer jumps to
    // a window that gets the focus (Config.cursorFollowsFocus: the focus keys). hyprland.lua tells
    // of both meanwhile (modules/UiIpc.qml); Overlay.qml, one per screen, answers menuClick when
    // the click was on the panel.
    readonly property bool menuOpen: powerOpen || calendarOpen
    signal menuClick
    property bool clickOnMenu: false
    function menuClicked() {
        clickOnMenu = false;
        menuClick();
        if (!clickOnMenu)
            closeMenus();
    }
    function closeMenus() {
        powerOpen = false;
        calendarOpen = false;
    }

    function togglePower() {
        calendarOpen = false;
        netPage = "";
        powerOpen = !powerOpen;
    }

    // the Wi-Fi / Bluetooth buttons of the island: open that list, or close it
    function toggleNet(page) {
        powerOpen = false;
        calendarOpen = false;
        netPage = netPage === page ? "" : page;
    }

    // SUPER + CTRL + Left / Right: the island turns into the wallpaper switcher and
    // moves one picture (an open Wi-Fi / Bluetooth card closes, it would cover
    // it). Opening it starts at the wallpaper on screen. Enter (applySwitcher())
    // makes the picture in the middle the wallpaper; closed any other way (Esc,
    // a click outside, closePopups(), SUPER + CTRL + Up / Down) the wallpaper stays.
    function browseWallpapers(direction) {
        netPage = "";
        // the theme switcher was open: it turns into the wallpaper switcher (opened
        // first, so the island stays open), the theme stays
        const opening = !wallpaperOpen;
        if (opening)
            Wallpapers.startBrowsing();
        wallpaperOpen = true;
        themeOpen = false;
        Wallpapers.browse(direction);
        // opening: it grows open on the next picture already, like the island
        // grows open (no sideways slide at the same time); later presses slide
        if (opening)
            Wallpapers.jumped();
        wallpaperShown();
    }

    // Enter in the wallpaper / theme switcher (modules/Overlay.qml), or a click on the
    // picture / theme in the middle (modules/Island.qml): it is used, the switcher closes
    function applySwitcher() {
        if (wallpaperOpen) {
            Wallpapers.apply();
            wallpaperOpen = false;
        }
        if (themeOpen) {
            Themes.apply();
            themeOpen = false;
        }
    }

    // the arrow keys while the switcher is open (modules/Overlay.qml): one step in
    // the one that is open; false when none is
    function browseSwitcher(direction) {
        if (wallpaperOpen) {
            if (Wallpapers.count > 0)
                browseWallpapers(direction);
            return true;
        }
        if (themeOpen) {
            if (Themes.count > 0)
                browseThemes(direction);
            return true;
        }
        return false;
    }

    // SUPER + CTRL + Up / Down: the same with the colour themes (services/Themes.qml);
    // from the wallpaper switcher: that one closes without a change
    function browseThemes(direction) {
        netPage = "";
        const opening = !themeOpen;
        if (opening)
            Themes.startBrowsing();
        themeOpen = true;
        wallpaperOpen = false;
        Themes.browse(direction);
        if (opening)
            Themes.jumped();
        themeShown();
    }

    // The Settings app: opens its window, or brings it to the front (it may be on
    // another workspace, or minimized) when it is open already.
    function openSettings(page) {
        if (page)
            settingsPage = page;
        if (!settingsOpen) {
            settingsOpen = true;
            return;
        }
        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            if (Apps.isSettings(list[i])) {
                Apps.activate(list[i]);
                return;
            }
        }
    }

    // opening the calendar also closes the quick note (they share the right edge)
    function toggleCalendar() {
        powerOpen = false;
        netPage = "";
        calendarOpen = !calendarOpen;
        if (calendarOpen)
            noteEditing = false;
    }

    // "Shut down?" / "Restart?" / "Log out?" (the power menu, SUPER + M)
    function ask(action) {
        if (loggingOut)
            return;
        powerOpen = false;
        calendarOpen = false;
        netPage = "";
        confirm = action;
    }

    function closePopups() {
        powerOpen = false;
        calendarOpen = false;
        releaseKeyboard();
    }

    // only what holds the keyboard: the power menu and the calendar stay open
    function releaseKeyboard() {
        calendarTyping = false;
        noteEditing = false;
        clipboardSearching = false;
        confirm = "";
        netPage = "";
        wallpaperOpen = false;
        themeOpen = false;
    }

    // Safety net next to the overlay's focus grab: when another window becomes the
    // active one (you clicked it, Super+Space, a new window opened) what holds the keyboard
    // lets go of it.
    // `null` is ignored — that is just the shell taking the keyboard for a text cursor.
    Connections {
        target: ToplevelManager

        function onActiveToplevelChanged() {
            if (ToplevelManager.activeToplevel && root.anyPopup)
                root.releaseKeyboard();
        }
    }
}
