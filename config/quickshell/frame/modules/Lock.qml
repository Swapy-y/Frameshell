import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  Lock.qml - the lock screen. It is the login screen (SDDM theme "pixie",
//  installed by install.sh) drawn by Quickshell: same wallpaper, colours,
//  fonts, clock, picture, name and password field, so locking and logging in
//  look the same. LockView.qml draws it, this file has the logic.
//
//  It runs as its own small Quickshell process (lock.qml), separate from the
//  shell. scripts/lock.sh starts it at login and it waits in the background,
//  ready, so locking is instant (see "locking" below). If it ever fails,
//  lock.sh starts hyprlock instead, and Hyprland keeps the screen locked in
//  between.
//
//  It fades in over the desktop and, after the right password, fades out
//  again to show the desktop (see "fading in and out" below).
//
//  The password is checked by PAM with /etc/pam.d/hyprlock (installed with
//  hyprlock; it asks for your normal password), or /etc/pam.d/login.
//
//  Settings: Config.lockTheme (where the theme is) and Config.lockPowerButtons.
//  Wallpaper, colours and fonts come from the theme's theme.conf and, over it,
//  theme.conf.user (where the shell writes the login colours of the colour theme
//  in use, services/Themes.qml) - the same two files the login screen reads.
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    // ── the Pixie theme: theme.conf and theme.conf.user ([General] section) ──
    readonly property string themeDir: Config.lockTheme
    property var themeBase: ({})            // theme.conf
    property var themeUser: ({})            // theme.conf.user: its keys win, like in SDDM
    readonly property var theme: Object.assign({}, themeBase, themeUser)
    property bool themeFound: false

    // The wallpaper you picked on the desktop (SUPER + CTRL + Left / Right;
    // scripts/wallpaper.sh writes this file). While the theme shows frameshell's
    // copy of the desktop wallpaper (theme.conf background=assets/wallpaper.png,
    // what install.sh writes) the lock screen shows that picture itself, so it is
    // always the one on the desktop.
    property string desktopWallpaper: ""
    property string brokenWallpaper: ""         // could not be read: the theme's own copy instead
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/frameshell/wallpaper"
        printErrors: false
        blockLoading: true
        watchChanges: true                      // picked another one while the lock screen waits
        onFileChanged: reload()
        onLoaded: root.desktopWallpaper = text().trim()
        onLoadFailed: root.desktopWallpaper = ""
    }

    // values of theme.conf(.user); without them, the colour theme's login colours (Config.qml)
    readonly property string background: {
        const b = theme.background || "";
        const desktopCopy = b.length === 0 || b === "assets/wallpaper.png" || b === themeDir + "/assets/wallpaper.png";
        if (desktopCopy && desktopWallpaper.length > 0 && desktopWallpaper !== brokenWallpaper)
            return desktopWallpaper;
        if (b.length === 0)
            return Config.wallpaper;            // no theme: the default desktop wallpaper
        return b.startsWith("/") ? b : themeDir + "/" + b;
    }
    readonly property color baseColor: theme.backgroundColor || Config.loginCard
    readonly property color textColor: theme.textColor || Config.loginText
    readonly property color configuredAccent: theme.accentColor || Config.loginAccent
    readonly property color accentTextColor: theme.accentTextColor || (themeFound ? "white" : Config.loginButtonArrow)
    readonly property bool autoColor: theme.autoColor === "true"       // like Pixie: only when it says so
    readonly property bool use24h: theme.use24HourClock === undefined ? Config.clock24h : theme.use24HourClock === "true"
    readonly property string fontFamily: theme.fontFamily || ""
    readonly property color surfaceColor: Qt.lighter(baseColor, 1.3)
    readonly property color surfaceVariantColor: Qt.lighter(baseColor, 1.6)

    // the accent: theme.conf accentColor, or (autoColor=true) picked from the
    // wallpaper by LockView, the same way Pixie does it
    property color extracted: configuredAccent
    property string extractedFor: ""
    readonly property bool accentReady: !autoColor || extractedFor === background
    readonly property color accent: autoColor && accentReady ? extracted : configuredAccent
    // the power button in the corner (cornerColor; fieldColor is not used any more): like
    // Pixie, the accent when theme.conf(.user) leaves it empty or picks the colours from
    // the wallpaper (autoColor=true)
    readonly property color cornerColor: !autoColor && theme.cornerColor ? theme.cornerColor : (themeFound ? accent : Config.loginCornerText)
    readonly property color fieldColor: !autoColor && theme.fieldColor ? theme.fieldColor : (themeFound ? accent : Config.loginField)
    // the clock's hours and minutes (hourColor / minuteColor): "" = like Pixie, the colour
    // LockView makes from the accent; the password field after a wrong password (errorColor)
    readonly property string hourColor: !autoColor && theme.hourColor ? theme.hourColor : (themeFound ? "" : String(Config.loginClockHours))
    readonly property string minuteColor: !autoColor && theme.minuteColor ? theme.minuteColor : (themeFound ? "" : String(Config.loginClockMinutes))
    readonly property color errorColor: theme.errorColor || (themeFound ? "#442222" : Config.loginErrorCard)

    function setExtracted(c) {
        extracted = c;
        extractedFor = background;
    }

    function parseIni(text) {
        const out = {};
        let section = "";
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.length === 0 || line.startsWith("#") || line.startsWith(";"))
                continue;
            if (line.startsWith("[")) {
                section = line;
                continue;
            }
            const eq = line.indexOf("=");
            if (section === "[General]" && eq > 0)
                out[line.slice(0, eq).trim()] = line.slice(eq + 1).trim();
        }
        return out;
    }

    FileView {
        path: root.themeDir + "/theme.conf"
        printErrors: false
        blockLoading: true          // known before the first frame is drawn
        watchChanges: true          // edited while the lock screen keeps running: read it again
        onFileChanged: reload()
        onLoaded: {
            root.themeBase = root.parseIni(text());
            root.themeFound = true;
        }
        onLoadFailed: {
            root.themeBase = {};
            root.themeFound = false;
        }
    }
    FileView {
        path: root.themeDir + "/theme.conf.user"
        printErrors: false
        blockLoading: true
        watchChanges: true          // the shell writes it when you switch colour themes
        onFileChanged: reload()
        onLoaded: root.themeUser = root.parseIni(text())
        onLoadFailed: root.themeUser = {}
    }

    // ── who is locked in ──────────────────────────────────────────────────
    readonly property string user: Quickshell.env("USER") || "user"
    property string realName: ""                 // from /etc/passwd, like SDDM shows it
    readonly property string shownName: {
        // SDDM: the real name, else the user name; "-" and "_" become spaces
        let s = realName.length > 0 ? realName : user;
        s = s.replace(/[-_]/g, " ");
        return s.charAt(0).toUpperCase() + s.slice(1);
    }

    // read again each time the screen locks (the Settings app's Profile card may have changed it)
    FileView {
        id: passwd
        path: "/etc/passwd"
        printErrors: false
        onLoaded: {
            const lines = text().split("\n");
            for (let i = 0; i < lines.length; i++) {
                const f = lines[i].split(":");
                if (f[0] === root.user && f.length > 4) {
                    root.realName = f[4].split(",")[0].trim();
                    break;
                }
            }
        }
    }

    // the picture: ~/.face (the Settings app's Profile card saves it there), else
    // ~/.face.icon, else the theme's avatar (install.sh and the Settings app copy it
    // there for the login screen, which can't read your home folder) - looked for
    // again each time the screen locks; its time makes a new picture in the same
    // file read again
    property string avatar: ""
    property string avatarStamp: ""

    Process {
        id: probe
        // line 1: the avatar file (or nothing), line 2: its time
        command: ["sh", "-c", 'a=""; for f in "$HOME/.face" "$HOME/.face.icon" "$1/assets/avatar.jpg"; do ' + 'if [ -r "$f" ] && [ -s "$f" ]; then a="$f"; break; fi; done; printf "%s\\n" "$a"; ' + '[ -n "$a" ] && stat -c %Y "$a" 2>/dev/null', "sh", root.themeDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.avatar = lines[0].trim();
                root.avatarStamp = (lines[1] || "").trim();
            }
        }
    }

    // Caps Lock state, from Hyprland (the password field shows the Caps Lock
    // sign, like the login screen): read when the screen locks, when Caps Lock
    // is pressed and released (it turns ON on the press but OFF only on the
    // release), and every second while locked (another keyboard, a key event
    // the field did not get)
    property bool capsLock: false
    Timer {
        interval: 1000
        repeat: true
        running: root.loginVisible && !root.unlocked && root.onHyprland
        onTriggered: root.checkCapsLock()
    }
    function checkCapsLock() {
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
            capsLockTimer.restart();
    }
    Timer {
        id: capsLockTimer
        interval: 120          // after the key press has been handled
        onTriggered: capsLockProc.running = true
    }
    Process {
        id: capsLockProc
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards || [];
                    root.capsLock = kb.some(k => k.capsLock === true);
                } catch (e) {
                    root.capsLock = false;
                }
            }
        }
    }

    // PAM service: hyprlock's (hyprlock is installed as the fallback locker), else login
    property bool hyprlockPam: false
    FileView {
        path: "/etc/pam.d/hyprlock"
        printErrors: false
        onLoaded: root.hyprlockPam = true
        onLoadFailed: root.hyprlockPam = false
    }

    // ── locking ───────────────────────────────────────────────────────────
    // lock.sh starts this process once per login and keeps it in the
    // background, unlocked ("resident", FRAME_LOCK_RESIDENT=1): everything is
    // loaded and the wallpaper is decoded already, so locking only has to
    // show it. lock.sh asks over IPC:
    //   qs -p ~/.config/quickshell/frame/lock.qml ipc call lock lock   fade in
    //   qs -p ~/.config/quickshell/frame/lock.qml ipc call lock now    at once (before a suspend)
    // and follows it through the file FRAME_LOCK_MARKER: "locked" once the
    // lock screen is up, "unlocked" after the right password ("ended" if the
    // lock ended some other way). Started on its own (qs -p .../lock.qml) it
    // locks right away and quits once you are back in.
    readonly property bool resident: Quickshell.env("FRAME_LOCK_RESIDENT") === "1"
    readonly property string startMode: Quickshell.env("FRAME_LOCK_START") || (Quickshell.env("FRAME_LOCK_INSTANT") === "1" ? "now" : "lock")

    Component.onCompleted: {
        // the same greys in every colour theme, like the login screen (Config.frameBase)
        Config.plainFrame = true;
        probe.running = true;
        if (startMode !== "idle")
            lockScreen(startMode === "now");
    }

    function lockScreen(now) {
        if (lockObj.locked) {
            if (unlocked) {
                // locked again while it was still fading out after the password: stay locked
                // (the island's clock flies back down on the plan it had)
                unlocked = false;
                fadingOut = false;
                waking = false;
                planStage = "";
                planWait.stop();
                wake.stop();
                fadeOut.stop();
                fadeOutAnyway.stop();
                loginVisible = true;
                failed = false;
                writeState("locked");
                if (now)
                    showNow();
                else
                    fadeIn.start();
            } else if (now) {
                showNow();
            }
            return;
        }
        quitTimer.stop();
        released.stop();
        refreshWarm.stop();
        // your picture and name, as they are now
        passwd.reload();
        if (!probe.running)
            probe.running = true;
        unlocked = false;
        busy = false;
        failed = false;
        pending = "";
        oskOpen = false;
        loginVisible = true;
        fadingOut = false;
        waking = false;
        fadeStarted = false;
        drew = false;
        fadeIn.stop();
        fadeOut.stop();
        fadeOutAnyway.stop();
        wake.stop();
        // nearly invisible, not 0: the first frame (the slowest one: textures,
        // shaders) is drawn before the fade starts, so none of the fade is lost
        shown = now || Theme.durLock === 0 ? 1 : 0.02;
        // the island's clock grows into the big one: where is it? (none until that is known)
        flightPlan = ({});
        planStage = "";
        planWait.stop();
        if (!now)
            planFlight("in");
        checkCapsLock();
        confirmTimer.restart();
        lockObj.locked = true;
    }

    // the lock state for lock.sh
    readonly property string marker: Quickshell.env("FRAME_LOCK_MARKER") || ""
    FileView {
        id: markerFile
        path: root.marker
        blockWrites: true
        printErrors: false
    }
    function writeState(s) {
        if (marker.length > 0)
            markerFile.setText(s + "\n");
    }

    // Hyprland has not confirmed the lock after 5 s: something is wrong, exit
    // with an error so lock.sh starts hyprlock instead
    Timer {
        id: confirmTimer
        interval: 5000
        onTriggered: {
            if (lockObj.locked && !lockObj.secure && !root.unlocked) {
                console.error("lock: the compositor did not confirm the lock");
                Qt.exit(1);
            }
        }
    }

    // resident: keep the wallpaper decoded (a 4K picture takes a moment), so
    // the lock screen does not wait for it. Read again a little after each
    // unlock, so a new wallpaper shows the next time. (Started to lock right
    // away, the lock screen reads it itself the first time.)
    property bool keepWarm: startMode === "idle"
    readonly property string warmSource: resident && keepWarm && background.length > 0 ? "file://" + background : ""
    Image {
        id: warm
        visible: false
        asynchronous: true
        fillMode: Image.PreserveAspectCrop    // like LockView's: part of what makes it the same picture to Qt's cache
        source: root.warmSource
    }
    Timer {
        id: refreshWarm
        interval: 3000
        onTriggered: {
            warm.source = "";
            warm.source = Qt.binding(() => root.warmSource);
        }
    }

    // ── state ─────────────────────────────────────────────────────────────
    // the password field shows the whole time (Pixie's "clock first, card after a key" is
    // gone); the name is kept for the Caps Lock check above
    property bool loginVisible: true
    property bool busy: false                    // PAM is checking the password
    property bool failed: false                  // wrong password (the field shakes)
    property bool unlocked: false
    // the on-screen keyboard is open (the power menu's "Keyboard", LockView.qml); unlocked with
    // it open, the shell's keyboard opens (services/Osk.qml), so it stays on
    property bool oskOpen: false
    // the password was sent: PAM checks it, or it was right and the lock screen
    // fades out. The field keeps its "logging in" look (dimmed, with a spinner)
    // all that time, like the login screen's
    readonly property bool loggingIn: busy || unlocked
    property string pending: ""                  // the password until PAM asks for it
    signal shake

    function showLogin() {
        if (!unlocked)
            loginVisible = true;
        checkCapsLock();
    }

    function submit(password) {
        if (busy || unlocked)
            return;
        busy = true;
        failed = false;
        pending = password;
        pam.config = hyprlockPam ? "hyprlock" : "login";
        if (pam.active)
            pam.abort();
        if (!pam.start())
            fail();
    }

    function fail() {
        busy = false;
        pending = "";
        failed = true;
        shake();
    }

    // ── fading in and out ─────────────────────────────────────────────────
    // The lock screen fades in over the desktop, and out again once you are
    // back in. For that Hyprland keeps drawing the desktop under it
    // (misc:session_lock_xray), but only during the fades: lock.sh switches it
    // on, it goes off as soon as the lock screen is fully there (so while you
    // are away nothing of the desktop is drawn) and on again for the fade out.
    // Before a suspend (lock.sh --instant) the lock screen appears at once, so
    // the screen never wakes up half see-through.
    readonly property bool onHyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "").length > 0
    property real shown: 0                       // 0 = see-through, 1 = the lock screen
    property bool drew: false                    // the lock screen has drawn its first frame
    property bool fadeStarted: false
    property bool fadingOut: false
    // whatever theme.conf says, the bottom of the lock screen is never see-through
    readonly property color solidBase: Qt.rgba(baseColor.r, baseColor.g, baseColor.b, 1)

    NumberAnimation {
        id: fadeIn
        target: root
        property: "shown"
        to: 1
        duration: Theme.durLock
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.curveStandard
        onFinished: xrayOff.running = root.onHyprland && !root.unlocked
    }

    NumberAnimation {
        id: fadeOut
        target: root
        property: "shown"
        to: 0
        duration: Theme.durLock
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.curveStandard
        onFinished: root.release()
    }

    Process {
        id: xrayOff
        command: ["hyprctl", "eval", "hl.config({ misc = { session_lock_xray = false } })"]
    }
    Process {
        id: xrayOn
        command: ["hyprctl", "eval", "hl.config({ misc = { session_lock_xray = true } })"]
        onExited: root.wakeDesktop()
    }

    // While locked, Hyprland did not draw the desktop, so the shell stopped
    // drawing too. For a moment before the fade out the lock screen keeps
    // drawing (an invisible change), so Hyprland draws the desktop under it and
    // the shell wakes up and draws a fresh frame: the fade out always shows the
    // real desktop, never a stale or dark one.
    property bool waking: false
    NumberAnimation {
        id: wake
        target: root
        property: "shown"
        to: 0.995
        duration: 160
        onFinished: root.startFadeOut()
    }
    function wakeDesktop() {
        if (waking || fadingOut || !unlocked)
            return;
        waking = true;
        fadeOutAnyway.stop();
        wake.start();
    }
    // hyprctl did not answer quickly: fade out anyway (rather late than over a
    // black screen with the desktop popping in halfway)
    Timer {
        id: fadeOutAnyway
        interval: 600
        onTriggered: root.wakeDesktop()
    }

    // The fade starts once Hyprland confirmed the lock AND the lock screen
    // drew its first frame (never more than 0.3 s after the confirmation).
    function surfaceDrew() {
        if (drew)
            return;
        drew = true;
        maybeFadeIn();
    }
    function maybeFadeIn() {
        if (fadeStarted || unlocked || !lockObj.locked || !lockObj.secure || !drew || planStage === "in")
            return;
        fadeStarted = true;
        if (shown < 1)
            fadeIn.start();
        else
            xrayOff.running = onHyprland;
    }
    Timer {
        id: drawWait
        interval: 300
        onTriggered: {
            root.drew = true;
            root.maybeFadeIn();
        }
    }

    // a suspend is next (lock.sh --instant while this one is still fading in)
    function showNow() {
        if (unlocked)
            return;
        fadeIn.stop();
        planStage = "";
        planWait.stop();
        fadeStarted = true;
        shown = 1;
        xrayOff.running = onHyprland;
    }

    function startFadeOut() {
        if (fadingOut || !unlocked)
            return;
        fadingOut = true;
        // the island's clock flies back on the plan there is now (a newer one is too late)
        planStage = "";
        planWait.stop();
        fadeOutAnyway.stop();
        wake.stop();
        fadeIn.stop();
        fadeOut.start();
    }

    // ── the island's clock growing into the big one ───────────────────────
    // Locking, the clock in the shell's island grows down into the big clock while the lock
    // screen fades in, and shrinks back up into the island while it fades out (LockView.qml
    // draws it; Config.lockClockFromIsland switches it off). This process can't see the
    // island, so the shell writes down where its clock is (services/ClockHandoff.qml). That
    // is read when the screen locks, and again when you are back in, together with
    // Hyprland's screens and windows (Hyprland hides the island under a fullscreen window):
    // the plan, per screen. The fade in waits for it (never more than 0.3 s; until then the
    // lock screen is see-through, so the island's own clock shows), and it never changes
    // while a fade runs.
    readonly property bool flightWanted: Config.lockClockFromIsland && Theme.durLock > 0
    readonly property string islandClockPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/frameshell-island-clock.json"
    // screen name -> the island's clock there, as the shell wrote it; a screen not in it
    // (the island hidden or open there, a fullscreen window ...): the big clock just fades
    property var flightPlan: ({})
    // "in": the plan for locking is being made (the fade in waits), "out": the one for the
    // way back (the fade out doesn't wait: it keeps the one it has if this is late)
    property string planStage: ""

    function planFlight(stage) {
        if (!flightWanted)
            return;
        planStage = stage;
        planWait.restart();
        if (!flightProbe.running)
            flightProbe.running = true;     // (one still running answers this one too)
    }

    // the shell's file (only while the shell that wrote it runs), then on Hyprland its
    // screens and windows, each after a "@@" line
    Process {
        id: flightProbe
        command: ["sh", "-c", 'f="$1"; { read -r pid <"$f"; } 2>/dev/null || exit 0; ' + 'case $pid in "" | *[!0-9]*) exit 0 ;; esac; kill -0 "$pid" 2>/dev/null || exit 0; ' + 'sed 1d "$f"; [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || exit 0; ' + 'printf "\\n@@\\n"; hyprctl -j monitors; printf "\\n@@\\n"; hyprctl -j clients', "sh", root.islandClockPath]
        stdout: StdioCollector {
            onStreamFinished: root.takeFlightPlan(text)
        }
    }

    // no answer in time: locking, it fades in without it; the way back keeps the plan it has
    Timer {
        id: planWait
        interval: 300
        onTriggered: {
            const stage = root.planStage;
            root.planStage = "";
            if (stage === "in")
                root.maybeFadeIn();
        }
    }

    function takeFlightPlan(out) {
        const stage = planStage;
        if (stage.length === 0)
            return;         // too late: the fade has started without it
        planStage = "";
        planWait.stop();
        flightPlan = parseFlightPlan(out);
        if (stage === "in")
            maybeFadeIn();
    }

    function parseFlightPlan(out) {
        const plan = {};
        const parts = String(out || "").split("\n@@\n");
        let screens = null;
        try {
            screens = JSON.parse(parts[0]).screens;
        } catch (e) {
            return plan;    // no file, or its shell is gone
        }
        if (!screens || typeof screens !== "object")
            return plan;
        // the screens where a fullscreen window hides the island (Hyprland doesn't say:
        // no flight at all - better than a clock out of nowhere)
        const hidden = {};
        if (onHyprland) {
            let monitors = null;
            let clients = null;
            try {
                monitors = JSON.parse(parts[1]);
                clients = JSON.parse(parts[2]);
            } catch (e) {
                return plan;
            }
            if (!Array.isArray(monitors) || !Array.isArray(clients))
                return plan;
            for (const m of monitors) {
                // the workspace it shows, and a special one open over it
                const seen = [m.activeWorkspace ? m.activeWorkspace.id : 0, m.specialWorkspace ? m.specialWorkspace.id : 0].filter(id => typeof id === "number" && id !== 0);
                hidden[m.name] = clients.some(c => {
                    if (!c || !c.workspace || seen.indexOf(c.workspace.id) < 0 || c.mapped === false || c.hidden === true)
                        return false;
                    // fullscreen 2 (3: fullscreen over maximized; 1 is maximized, the island
                    // stays); before Hyprland 0.42: true, with fullscreenMode 0
                    return typeof c.fullscreen === "number" ? (c.fullscreen & 2) !== 0 : (c.fullscreen === true && c.fullscreenMode !== 1);
                });
            }
        }
        for (const name in screens) {
            const s = screens[name];
            if (hidden[name] === true || !s || !s.cover)
                continue;
            const nums = [s.x, s.y, s.width, s.height, s.size, s.weight, s.cover.x, s.cover.y, s.cover.width, s.cover.height];
            if (nums.every(v => typeof v === "number" && isFinite(v)) && typeof s.text === "string")
                plan[name] = s;
        }
        return plan;
    }

    IpcHandler {
        target: "lock"

        // fade in
        function lock(): void {
            root.lockScreen(false);
        }

        // at once (or finish a fade that is still going)
        function now(): void {
            root.lockScreen(true);
        }
    }

    // the right password: tell lock.sh (so it never falls back to hyprlock
    // after this), fade out, unlock
    function unlock() {
        if (unlocked)
            return;
        unlocked = true;
        busy = false;
        pending = "";
        // where the island's clock is now, for the flight back up (ready long before the fade)
        planFlight("out");
        // logged in with the on-screen keyboard: the shell's stays on (it opens under the
        // lock screen as that fades out)
        if (oskOpen)
            Quickshell.execDetached(["qs", "-c", "frame", "ipc", "call", "keyboard", "open"]);
        // "unlocking", not "unlocked" yet: lock.sh must not stop Hyprland drawing
        // the desktop under the lock screen while it still fades out
        writeState("unlocking");
        // the desktop has to be drawn under the lock screen before it fades out
        if (onHyprland) {
            xrayOn.running = true;
            fadeOutAnyway.start();
        } else {
            startFadeOut();
        }
    }

    function release() {
        lockObj.locked = false;
        released.start();
    }

    // the fade is over and the unlock has reached Hyprland: now tell lock.sh
    Timer {
        id: released
        interval: 150
        onTriggered: {
            root.writeState("unlocked");
            if (root.resident) {
                root.keepWarm = true;
                refreshWarm.restart();
            } else {
                Qt.quit();
            }
        }
    }

    Timer {
        id: quitTimer
        interval: 200           // lets the "unlock" reach the compositor first
        onTriggered: Qt.quit()
    }

    // a PAM check never takes this long (a wrong password: ~2 s): give the field back
    Timer {
        interval: 15000
        running: root.busy
        onTriggered: {
            pam.abort();
            root.fail();
        }
    }

    PamContext {
        id: pam

        // PAM asks for the password (and maybe more): answer with what was typed
        onPamMessage: {
            if (responseRequired) {
                respond(root.pending);
                root.pending = "";
            }
        }
        onCompleted: result => {
            if (result === PamResult.Success)
                root.unlock();
            else
                root.fail();
        }
        onError: () => root.fail()
    }

    // ── the lock itself ───────────────────────────────────────────────────
    WlSessionLock {
        id: lockObj
        locked: false           // lockScreen() locks

        // the lock ended without the password (another locker took over)
        onLockStateChanged: {
            if (!locked && !root.unlocked) {
                root.writeState("ended");
                if (!root.resident)
                    quitTimer.start();
            }
        }

        // Hyprland confirmed the lock: it is on every screen now
        onSecureStateChanged: {
            if (secure) {
                root.writeState("locked");
                drawWait.restart();
                root.maybeFadeIn();
            }
        }

        WlSessionLockSurface {
            id: surface
            // see-through, so the desktop shows while the lock screen fades
            // (Quickshell: transparent window + a coloured item on it)
            color: "transparent"
            // the shell's buttons in it (RingButton) take the frame's black colours, like the
            // power menu's (Config.paletteFor)
            readonly property bool framePalette: true

            // under the fading lock screen: while the island's clock flies, a block of the
            // island's black over the island's own clock, so there is only ever one (LockView)
            Item {
                id: clockCover
                anchors.fill: parent
            }

            Item {
                id: face
                anchors.fill: parent
                opacity: root.shown
                // while it fades, the lock screen fades as one picture: otherwise its
                // dark grey base shines through the wallpaper on it for a moment
                layer.enabled: root.shown < 1

                // the first frame is on the screen
                Connections {
                    target: face.Window.window
                    enabled: !root.drew
                    function onFrameSwapped() {
                        root.surfaceDrew();
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: root.solidBase
                }

                LockView {
                    anchors.fill: parent
                    lock: root
                    screenName: surface.screen ? surface.screen.name : ""
                    coverLayer: clockCover
                    flightLayer: clockFlight
                }
            }

            // over it: the flying clock, at full strength while the rest fades (LockView)
            Item {
                id: clockFlight
                anchors.fill: parent
            }
        }
    }
}
