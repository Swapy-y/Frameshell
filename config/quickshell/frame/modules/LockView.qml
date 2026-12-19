import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs
import qs.components
import qs.services
import "../components/shapes.js" as Shapes
import "../components/osk.js" as OskLayout

// ═══════════════════════════════════════════════════════════════════════════
//  LockView.qml - what the lock screen shows: the login screen (the SDDM theme
//  in Config.lockTheme, frameshell's rework of Pixie - extras/pixie-sddm)
//  redrawn for the shell, with the wallpaper, colours and fonts of that theme.
//
//  The login screen draws for 1920x1080; everything here is multiplied by `s`
//  (screen height / 1080), exactly like install.sh scales the login screen, so
//  both look the same on any screen.
//
//    top           the time, big, on one line in Apple's SF Pro Rounded when it
//                  is installed (else the theme's rounded font); no date
//    bottom        the password field, a notch in the bottom edge like the shell's;
//                  it grows out of the middle of the edge once a key is pressed -
//                  type and press Enter; Esc empties and hides it, a wrong
//                  password just empties it (plain black)
//    bottom left   the shell's power button, coming out of the corner while the
//                  pointer is on it; a click opens the shell's power menu:
//                  Shut down, Restart, Log out (Config.lockPowerButtons) and
//                  Keyboard - the on-screen keyboard, grown out of the password
//                  notch (the notch is the black strip under its keys); log in with
//                  it on and the shell's keyboard is on once you are back in
//    corners       rounded like the shell's (its Corner rounding)
//  The wallpaper stays sharp (no blur), a little darker at the top and the
//  bottom so the text reads well. The notch, the menu and the corners are solid
//  black (the theme's backgroundColor).
//
//  Those three ask first, like the shell's power menu: a "Shut down?" / "Restart?" /
//  "Log out?" sheet that grows down out of the middle of the top edge, like the
//  shell's pop-ups out of the island (`asking`). Enter or the white button goes
//  ahead; Esc, "Cancel" or a click outside says no.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: view

    required property var lock          // Lock.qml: theme, colours, state, submit()

    readonly property real s: height > 0 ? height / 1080 : 1
    // space between the buttons in the corners and the screen edges
    readonly property real edgeGap: px(40)
    function px(v) {
        return Math.round(v * s);
    }

    // ── "Restart?" / "Shut down?" (those two ask first) ──────────────────
    readonly property var askKinds: ({
            reboot: {
                title: "Restart?",
                text: "Save your work before restarting.",
                button: "Restart",
                cmd: ["systemctl", "reboot"]
            },
            poweroff: {
                title: "Shut down?",
                text: "Save your work before shutting down.",
                button: "Shut down",
                cmd: ["systemctl", "poweroff"]
            },
            // the shell's log out (scripts/power.sh: closes every app, quits Hyprland)
            logout: {
                title: "Log out?",
                text: "Save your work before logging out.",
                button: "Log out",
                cmd: ["bash", Quickshell.shellPath("scripts/power.sh"), "logout"]
            }
        })
    property string asking: ""          // "reboot" / "poweroff" while its card shows
    property string askShown: "poweroff" // what the card says; kept while it fades out
    readonly property var askKind: askKinds[askShown] || askKinds.poweroff
    function ask(what) {
        if (view.lock.unlocked || askKinds[what] === undefined)
            return;
        askShown = what;
        asking = what;
        view.forceActiveFocus();       // Esc / Enter come here, not to the password
    }
    function cancelAsk() {
        asking = "";
        passwordField.forceActiveFocus();
    }

    // an empty field, and no red after a wrong password (the on-screen keyboard goes too)
    function clearField() {
        passwordField.text = "";
        view.lock.failed = false;
        fieldShown = false;
        view.lock.oskOpen = false;
    }

    // the password, from the field's Enter or the on-screen keyboard's
    function submitField() {
        if (passwordField.text.length > 0)
            view.lock.submit(passwordField.text);
        else
            shake.restart();
    }

    // ── the on-screen keyboard (the power menu's "Keyboard") ─────────────
    // The shell's keys (components/OskKeys.qml, components/osk.js), typing into the
    // password field: Shift for the next key, Caps until clicked again, Backspace and
    // a held key repeat, Enter logs in, Esc empties the field, the arrows left and right
    // move in it, the key left of them hides the keyboard. Ctrl, Alt, Super, Tab, Up and
    // Down do nothing here (dimmed).
    property bool oskShift: false
    property bool oskCaps: false
    readonly property var oskOff: ["ctrl", "alt", "super", "Tab", "Up", "Down"]
    function toggleKeyboard() {
        view.lock.oskOpen = !view.lock.oskOpen;
        if (view.lock.oskOpen)
            view.fieldShown = true;
        passwordField.forceActiveFocus();
    }
    Connections {
        target: view.lock
        function onOskOpenChanged() {
            if (!view.lock.oskOpen) {
                view.oskShift = false;
                view.oskCaps = false;
                oskRepeat.stop();
            }
        }
    }
    // what a key does to the field (true: it repeats while held)
    function oskType(k) {
        const f = passwordField;
        if (!f.enabled)
            return false;
        const t = OskLayout.text(k, oskShift, oskCaps);
        if (t.length > 0) {
            if (f.selectedText.length > 0)
                f.remove(f.selectionStart, f.selectionEnd);
            f.insert(f.cursorPosition, t);
            view.fieldShown = true;
            return true;
        }
        if (k.k === "BackSpace") {
            if (f.selectedText.length > 0)
                f.remove(f.selectionStart, f.selectionEnd);
            else if (f.cursorPosition > 0)
                f.remove(f.cursorPosition - 1, f.cursorPosition);
            return true;
        }
        if (k.k === "Left" || k.k === "Right") {
            f.cursorPosition = Math.max(0, Math.min(f.text.length, f.cursorPosition + (k.k === "Left" ? -1 : 1)));
            return true;
        }
        if (k.k === "Return")
            view.submitField();
        else if (k.k === "Escape")
            f.text = "";
        return false;
    }
    function oskPress(k) {
        if (k.kind === "shift") {
            oskShift = !oskShift;
        } else if (k.kind === "caps") {
            oskCaps = !oskCaps;
        } else if (k.kind === "hide") {
            view.lock.oskOpen = false;
        } else if (oskType(k)) {
            oskShift = false;
            oskRepeat.key = k;
            oskRepeat.interval = Math.max(100, Math.round(Config.repeatDelay));
            if (Config.repeatRate > 0)
                oskRepeat.restart();
        }
        passwordField.forceActiveFocus();
    }
    // a held key repeating (at the Settings app's Repeat delay / rate)
    Timer {
        id: oskRepeat
        property var key: null
        repeat: true
        onTriggered: {
            interval = Math.max(10, Math.round(1000 / Math.max(1, Config.repeatRate)));
            if (!key || !view.oskType(key))
                stop();
        }
    }
    property bool fieldShown: false         // a key was pressed: the password field shows
    // the field, empty, hides again after 10 s
    Timer {
        interval: 10000
        running: view.fieldShown && passwordField.text.length === 0 && !view.lock.loggingIn
        onTriggered: {
            view.fieldShown = false;
            view.lock.failed = false;
        }
    }
    function confirmAsk() {
        const k = askKinds[asking];
        asking = "";
        if (k)
            Quickshell.execDetached(k.cmd);
    }
    // unlocked meanwhile: not asking any more, menu closed (nor the next time it locks);
    // locked again while it still faded out: an empty field (the right password was in it)
    Connections {
        target: view.lock
        function onUnlockedChanged() {
            if (view.lock.unlocked) {
                view.asking = "";
            } else {
                view.clearField();
                passwordField.forceActiveFocus();
            }
        }
    }

    focus: true
    Component.onCompleted: {
        passwordField.forceActiveFocus();
        takePlan();         // the island's clock (below)
    }

    // ── fonts of the theme ────────────────────────────────────────────────
    readonly property string fontDir: lock.themeFound ? "file://" + lock.themeDir + "/assets/fonts/" : ""
    FontLoader {
        id: fontRegular
        source: view.fontDir.length > 0 ? view.fontDir + "FlexRounded-R.ttf" : ""
    }
    FontLoader {
        id: fontMedium          // Medium and Bold: the same family, other weights
        source: view.fontDir.length > 0 ? view.fontDir + "FlexRounded-M.ttf" : ""
    }
    FontLoader {
        id: fontBold
        source: view.fontDir.length > 0 ? view.fontDir + "FlexRounded-B.ttf" : ""
    }

    // Apple's SF Pro Rounded when it is installed (AUR apple-fonts - not bundled: Apple's
    // licence). Some packages name each weight as its own family: then the regular one.
    readonly property string sfRounded: {
        const fams = Qt.fontFamilies();
        for (const n of ["SF Pro Rounded", "SF Pro Rounded Regular", "SF Pro Rounded Medium"])
            if (fams.indexOf(n) >= 0)
                return n;
        return "";
    }
    // the text: theme.conf fontFamily if it is installed, else SF Pro Rounded, else the
    // theme's rounded font, else the shell's
    readonly property string uiFont: {
        const f = lock.fontFamily;
        if (f.length > 0 && Qt.fontFamilies().indexOf(f) >= 0)
            return f;
        if (sfRounded.length > 0)
            return sfRounded;
        return fontRegular.status === FontLoader.Ready ? fontRegular.name : Theme.font;
    }
    // the clock: theme.conf clockFont if it is installed, else the same font
    readonly property string clockFont: {
        const f = lock.theme.clockFont || "";
        return f.length > 0 && Qt.fontFamilies().indexOf(f) >= 0 ? f : uiFont;
    }
    // bolder: SF Pro Rounded Semibold (the bundled font has Medium and Bold: Medium)
    readonly property int clockWeight: sfRounded.length > 0 && uiFont === sfRounded ? Font.DemiBold : Font.Medium
    // the password dots: the font the login screen (SDDM) draws them in - your system's
    // sans font ("Sans Serif" is the name Qt gives it there). The rounded font has no "●",
    // so the dots would come from another, taller font.
    readonly property string fieldFont: "Sans Serif"

    // ── colours ───────────────────────────────────────────────────────────
    readonly property color accent: lock.accent
    readonly property color glass: lock.baseColor           // the field, the button, the menu (solid)
    // the clock and the controls appear once the accent is known (never wait
    // more than 2 s, a broken wallpaper must not hide the password field)
    property bool waitedEnough: false
    readonly property bool uiReady: lock.accentReady || waitedEnough
    Timer {
        interval: 2000
        running: !view.uiReady
        onTriggered: view.waitedEnough = true
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── wallpaper, sharp ──────────────────────────────────────────────────
    Image {
        id: backgroundImage
        anchors.fill: parent
        source: view.lock.background.length > 0 ? "file://" + view.lock.background : ""
        fillMode: Image.PreserveAspectCrop
        onStatusChanged: {
            if (status === Image.Ready)
                extractor.start();
            else if (status === Image.Error && view.lock.background === view.lock.desktopWallpaper)
                view.lock.brokenWallpaper = view.lock.desktopWallpaper;   // the picked one is gone: the theme's copy
            else if (status === Image.Error)
                view.waitedEnough = true;     // no wallpaper: show the controls with the theme accent
        }
    }

    // a little darker at the top and the bottom, where the text is
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.rgba(0, 0, 0, 0.34)
            }
            GradientStop {
                position: 0.34
                color: Qt.rgba(0, 0, 0, 0.10)
            }
            GradientStop {
                position: 0.62
                color: Qt.rgba(0, 0, 0, 0.12)
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(0, 0, 0, 0.50)
            }
        }
    }

    // ── accent from the wallpaper (theme.conf autoColor=true) ─────────────
    // Pixie's own method: the most common vibrant hue of a 60x60 thumbnail.
    // The result is kept in Lock.qml, so it is only worked out once per wallpaper.
    Canvas {
        id: extractor
        width: 60
        height: 60
        x: -100
        y: -100
        z: -1
        renderTarget: Canvas.Image
        property int retries: 0
        readonly property bool needed: view.lock.autoColor && !view.lock.accentReady

        function start() {
            if (needed) {
                retries = 0;
                requestPaint();
            }
        }
        Component.onCompleted: {
            if (backgroundImage.status === Image.Ready)
                start();
        }

        Timer {
            id: retry
            interval: 250
            onTriggered: extractor.requestPaint()
        }

        onPaint: {
            if (!needed)
                return;
            const ctx = getContext("2d");
            const res = 60;
            ctx.clearRect(0, 0, res, res);
            ctx.drawImage(backgroundImage, 0, 0, res, res);
            const img = ctx.getImageData(0, 0, res, res).data;
            if (!img || img.length === 0) {
                retry.restart();
                return;
            }

            // all black: the GPU was not ready yet - or a truly black wallpaper
            let sum = 0;
            for (let p = 0; p < img.length; p++)
                sum += img[p];
            if (sum === 0) {
                retries++;
                if (retries > 3)
                    view.lock.setExtracted("#D0D0D0");
                else
                    retry.restart();
                return;
            }

            // 36 buckets of 10 degrees, weighted by saturation x value
            const histogram = new Array(36).fill(0);
            const samples = new Array(36).fill(null);
            let vibrant = false;
            for (let i = 0; i < img.length; i += 4) {
                const c = Qt.rgba(img[i] / 255, img[i + 1] / 255, img[i + 2] / 255, 1);
                if (c.hsvSaturation > 0.3 && c.hsvValue > 0.15) {
                    const h = c.hsvHue * 360;
                    if (h < 0)
                        continue;
                    const b = Math.floor(h / 10) % 36;
                    const w = c.hsvSaturation * c.hsvValue;
                    histogram[b] += w;
                    if (!samples[b] || w > samples[b].hsvSaturation * samples[b].hsvValue)
                        samples[b] = c;
                    vibrant = true;
                }
            }

            if (!vibrant) {
                // grey wallpaper: light or dark neutral depending on its brightness
                let total = 0;
                for (let k = 0; k < img.length; k += 4)
                    total += 0.299 * img[k] / 255 + 0.587 * img[k + 1] / 255 + 0.114 * img[k + 2] / 255;
                view.lock.setExtracted(total / (img.length / 4) < 0.5 ? "#D0D0D0" : "#404040");
                return;
            }

            histogram[0] += histogram[35];      // red wraps around
            let best = -1;
            let winner = -1;
            for (let j = 0; j < 35; j++) {
                if (histogram[j] > best) {
                    best = histogram[j];
                    winner = j;
                }
            }
            if (winner !== -1 && samples[winner]) {
                const c = samples[winner];
                const sat = Math.max(0.35, Math.min(0.55, c.hsvSaturation * 0.9));
                view.lock.setExtracted(Qt.hsva(c.hsvHue, sat, 0.95, 1));
            }
        }
    }

    // a click anywhere else: back to the password field
    MouseArea {
        anchors.fill: parent
        onClicked: passwordField.forceActiveFocus()
    }

    // a soft shadow under the white text, so it reads on a light wallpaper
    component SoftShadow: MultiEffect {
        shadowEnabled: true
        shadowColor: "black"
        shadowOpacity: 0.3
        shadowBlur: 0.7
        shadowVerticalOffset: 2
        autoPaddingEnabled: true
    }

    // ── the time ──────────────────────────────────────────────────────────
    // one line, 9:41 (12-hour, no leading zero) or 09:41; the item is exactly
    // as big as the digits' ink, the text inside is moved to match
    Item {
        id: bigClock
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(view.height * 0.17)
        width: Math.ceil(textInk.tightBoundingRect.width)
        height: Math.ceil(digitsInk.tightBoundingRect.height)
        // it steps aside while "Shut down?" grows down out of the top edge (askCard), gone
        // before the sheet reaches it
        property real readyOpacity: view.uiReady ? 0.96 : 0
        Behavior on readyOpacity {
            NumberAnimation {
                duration: 300
            }
        }
        readonly property real restOpacity: readyOpacity * (1 - Shapes.clamp(askCard.p / 0.5, 0, 1))
        // while the island's clock flies (below) its copy takes this one's place
        opacity: view.flying ? 0 : restOpacity

        readonly property string hourText: {
            let h = clock.hours;
            if (!view.lock.use24h) {
                h = h % 12;
                if (h === 0)
                    h = 12;
                return "" + h;
            }
            return (h < 10 ? "0" : "") + h;
        }
        readonly property string minuteText: (clock.minutes < 10 ? "0" : "") + clock.minutes
        readonly property string plainText: hourText + ":" + minuteText

        // theme.conf hourColor / minuteColor, else Pixie's colour made from the accent
        readonly property color smartColor: {
            const b = view.accent;
            if (b.hsvSaturation < 0.15)
                return Qt.lighter(b, 1.3);
            if (b.hsvValue < 0.5)
                return Qt.hsva(b.hsvHue, 0.7, 0.9, 1);
            if (b.hsvValue > 0.8 && b.hsvSaturation < 0.2)
                return Qt.hsva(b.hsvHue, 0.8, 0.7, 1);
            return Qt.hsva(b.hsvHue, Math.min(1, b.hsvSaturation * 1.3), 0.95, 1);
        }
        readonly property color hourColor: view.lock.hourColor !== "" ? view.lock.hourColor : smartColor
        readonly property color minuteColor: view.lock.minuteColor !== "" ? view.lock.minuteColor : hourColor
        readonly property bool oneColour: Qt.colorEqual(hourColor, minuteColor)

        TextMetrics {
            id: digitsInk
            font: clockText.font
            text: "0123456789"
        }
        TextMetrics {
            id: textInk
            font: clockText.font
            text: bigClock.plainText
        }

        Text {
            id: clockText
            // the colon takes the hours' colour
            text: bigClock.oneColour ? bigClock.plainText : "<font color=\"" + bigClock.hourColor + "\">" + bigClock.hourText + ":</font><font color=\"" + bigClock.minuteColor + "\">" + bigClock.minuteText + "</font>"
            textFormat: bigClock.oneColour ? Text.PlainText : Text.StyledText
            color: bigClock.hourColor
            font.family: view.clockFont
            font.pixelSize: view.px(224)
            font.weight: view.clockWeight
            x: -textInk.tightBoundingRect.x
            y: -(baselineOffset + digitsInk.tightBoundingRect.y)
            antialiasing: true
            // drawn from the font's exact curves: smooth edges at this size (Qt 6.7+)
            renderType: Text.CurveRendering !== undefined ? Text.CurveRendering : Text.QtRendering
            layer.enabled: true
            layer.smooth: true
            layer.effect: SoftShadow {
                shadowOpacity: 0.28
                shadowBlur: 0.9
            }
        }
    }

    // ── the island's clock growing into the big one ──────────────────────
    // Locking, the clock in the shell's island grows down into the big clock while the lock
    // screen fades in around it; back in, it shrinks up into the island again while the lock
    // screen fades out. Lock.qml finds out where the island's clock is on each screen (its
    // plan: `flightFrom`). Meanwhile a copy of the clock is drawn above the fading lock screen,
    // at full strength (Lock.qml's clockFlight): the island's clock - its font, size and
    // colour, exactly where it is - moving and growing in a straight line to the big one's
    // place and turning into the big one on the way (a quick crossfade while it is still
    // small; the shadow comes with it). Under the lock screen (Lock.qml's clockCover) a block
    // of the island's black hides the island's own clock, so there is only ever one. How far
    // it has got follows the fade (Lock.qml's `shown`), so both end together. No plan for this
    // screen: the big clock fades in and out with the rest, as before.
    property string screenName: ""
    property Item coverLayer: null
    property Item flightLayer: null
    // the island's clock on this screen ({ x, y, width, height, text, family, size, weight,
    // color, fill, cover }), or null: no flight. Taken when Lock.qml has a new plan (never
    // while a fade runs), and only with the big clock's colours known (uiReady): it has to
    // land looking exactly like it
    property var flightFrom: null
    function takePlan() {
        const p = view.lock.flightPlan[view.screenName];
        view.flightFrom = view.uiReady && p ? p : null;
    }
    Connections {
        target: view.lock
        function onFlightPlanChanged() {
            view.takePlan();
        }
    }
    onScreenNameChanged: takePlan()
    readonly property bool flying: flightFrom !== null && flightLayer !== null && coverLayer !== null && lock.shown < 1
    // 0 = the island's clock, 1 = the big one: as far as the fade (`shown` is 0.02 until the
    // fade starts, and 0.995 for a moment before it fades out)
    readonly property real flight: Shapes.clamp((lock.shown - 0.02) / 0.975, 0, 1)
    // the crossfade from the one to the other: early, quick, smooth
    readonly property real swap: {
        const t = Shapes.clamp((flight - 0.06) / 0.34, 0, 1);
        return t * t * (3 - 2 * t);
    }

    // Where the two meet: the middle of the digits' ink, and how tall the digits are -
    // the island's ...
    TextMetrics {
        id: islandInk
        font: flyFrom.font
        text: flyFrom.text
    }
    TextMetrics {
        id: islandDigits
        font: flyFrom.font
        text: "0123456789"
    }
    readonly property real fromX: flightFrom ? flightFrom.x + flyFrom.midX : 0
    readonly property real fromY: flightFrom ? flightFrom.y + flyFrom.midY : 0
    readonly property real fromH: Math.max(1, islandDigits.tightBoundingRect.height)
    // ... and the big one's (its item is exactly its ink, see above)
    readonly property real toX: bigClock.x + flyTo.midX
    readonly property real toY: bigClock.y + flyTo.midY
    readonly property real toH: Math.max(1, digitsInk.tightBoundingRect.height)
    // where it is on the way, and how tall (a straight line, growing evenly)
    readonly property real flyX: Shapes.lerp(fromX, toX, flight)
    readonly property real flyY: Shapes.lerp(fromY, toY, flight)
    readonly property real flyH: Shapes.lerp(fromH, toH, flight)

    // the island's black over the island's own clock
    Rectangle {
        parent: view.coverLayer
        readonly property var box: view.flightFrom ? view.flightFrom.cover : null
        visible: view.flying && box !== null
        x: box ? box.x : 0
        y: box ? box.y : 0
        width: box ? box.width : 0
        height: box ? box.height : 0
        color: view.flightFrom ? view.flightFrom.fill : "black"
    }

    // the island's clock: its text, font, size and colour (lock.qml loads the shell's font)
    Txt {
        id: flyFrom
        parent: view.flightLayer
        visible: view.flying
        readonly property var src: view.flightFrom
        text: src ? src.text : ""
        color: src ? src.color : Config.text
        font.family: src ? src.family : Theme.font
        font.pixelSize: src ? src.size : Theme.fsClock
        font.weight: src ? src.weight : Font.DemiBold
        // the middle of its digits' ink, from its top-left corner
        readonly property real midX: islandInk.tightBoundingRect.x + islandInk.tightBoundingRect.width / 2
        readonly property real midY: baselineOffset + islandDigits.tightBoundingRect.y + islandDigits.tightBoundingRect.height / 2
        // exactly on the island's own at the start
        x: src && view.flight <= 0 ? src.x : view.flyX - midX
        y: src && view.flight <= 0 ? src.y : view.flyY - midY
        opacity: 1 - view.swap
        transform: Scale {
            origin.x: flyFrom.midX
            origin.y: flyFrom.midY
            xScale: view.flyH / view.fromH
            yScale: view.flyH / view.fromH
        }
    }

    // the big clock: drawn like it (its text, colours, font and shadow)
    Item {
        id: flyTo
        parent: view.flightLayer
        visible: view.flying
        width: bigClock.width
        height: bigClock.height
        readonly property real midX: textInk.tightBoundingRect.width / 2
        readonly property real midY: digitsInk.tightBoundingRect.height / 2
        // exactly on the big clock at the end
        x: view.flight >= 1 ? bigClock.x : view.flyX - midX
        y: view.flight >= 1 ? bigClock.y : view.flyY - midY
        opacity: view.swap * bigClock.restOpacity
        transform: Scale {
            origin.x: flyTo.midX
            origin.y: flyTo.midY
            xScale: view.flyH / view.toH
            yScale: view.flyH / view.toH
        }

        Text {
            x: clockText.x
            y: clockText.y
            text: clockText.text
            textFormat: clockText.textFormat
            color: clockText.color
            font: clockText.font
            antialiasing: true
            renderType: clockText.renderType
            layer.enabled: true
            layer.smooth: true
            layer.mipmap: true          // drawn smaller than it is on the way: smooth, not grainy
            layer.effect: SoftShadow {
                shadowOpacity: 0.28
                shadowBlur: 0.9
            }
        }
    }

    // ── the password field: a notch in the bottom edge ───────────────────
    // drawn like the shell's notches: black, rounded top corners and concave "ears" just
    // as round where it meets the edge of the screen. No placeholder, no caret. Hidden
    // until a key is pressed (that key already goes into it); then it grows out of the
    // middle of the bottom edge, like the shell's island with auto hide (wider and
    // taller together, the corners shrunk to fit while it is small, the shell's panel
    // timing, its content fading in), and shrinks back
    // into it on Esc or after 10 s left empty. After a wrong password it is just empty
    // again.
    Item {
        id: fieldBox
        readonly property int bodyW: view.px(300)
        readonly property int bodyH: view.px(60)
        readonly property int pad: view.px(10)                  // round the tiles: the password's and the keys'
        readonly property real radius: Theme.panelRadius    // top corners and ears alike (the shell's), shrunk to fit below
        readonly property bool shown: view.uiReady && (view.fieldShown || passwordField.text.length > 0 || view.lock.loggingIn || view.lock.failed || kbOpen)
        // 0 = gone into the edge, 1 = open; the size follows it (fractional while it
        // moves, so the edges glide)
        property real grow: 0
        onShownChanged: {
            growAnim.stop();
            growAnim.to = shown ? 1 : 0;
            // the shell's panel timing (PanelAnim): out quickly with a long soft landing,
            // back in easing off and then landing softly in the edge
            growAnim.duration = shown ? Theme.durOpen : Theme.durClose;
            growAnim.easing.bezierCurve = shown ? Theme.curveDecel : Theme.curveAccel;
            growAnim.start();
        }
        NumberAnimation {
            id: growAnim
            target: fieldBox
            property: "grow"
            easing.type: Easing.BezierSpline
        }
        // the on-screen keyboard: the notch grows on into a keyboard - its keys on top, the
        // password under them, where it was (0 = only the field, 1 = the keyboard)
        readonly property bool kbOpen: view.lock.oskOpen && view.uiReady
        property real kb: 0
        onKbOpenChanged: {
            kbAnim.stop();
            kbAnim.to = kbOpen ? 1 : 0;
            kbAnim.duration = kbOpen ? Theme.durOpen : Theme.durClose;
            kbAnim.easing.bezierCurve = kbOpen ? Theme.curveDecel : Theme.curveAccel;
            kbAnim.start();
        }
        NumberAnimation {
            id: kbAnim
            target: fieldBox
            property: "kb"
            easing.type: Easing.BezierSpline
        }
        readonly property int kbPad: pad + view.px(10)        // round the keys: the air round their tile and inside it
        readonly property int kbW: Math.max(bodyW, oskKeys.implicitWidth + 2 * kbPad)
        readonly property int kbH: kbPad + oskKeys.implicitHeight + (kbPad - pad) + bodyH
        readonly property real fw: bodyW * grow + (kbW - bodyW) * kb
        readonly property real fh: bodyH * grow + (kbH - bodyH) * kb
        // the radius, shrunk while the notch is too small for it (like the shell's shapes)
        readonly property real r: radius * Math.min(1, fh / (2 * radius), fw / (2 * radius))

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: fw + 2 * r
        height: fh
        property real shakeX: 0
        transform: Translate { x: fieldBox.shakeX }

        // the outline: ears from the screen's edge up into the sides, rounded top corners
        // (it reaches 2 px below the screen, so no line shows along the edge)
        readonly property string notchPath: {
            if (fw < 0.5 || fh < 0.5)
                return "";
            const e = r, w = width, h = height, x0 = r, x1 = width - r;
            return "M0," + (h + 2) + " L0," + h
                 + " A" + e + "," + e + " 0 0 0 " + x0 + "," + (h - e)
                 + " L" + x0 + "," + r
                 + " A" + r + "," + r + " 0 0 1 " + (x0 + r) + ",0"
                 + " L" + (x1 - r) + ",0"
                 + " A" + r + "," + r + " 0 0 1 " + x1 + "," + r
                 + " L" + x1 + "," + (h - e)
                 + " A" + e + "," + e + " 0 0 0 " + w + "," + h
                 + " L" + w + "," + (h + 2) + " Z";
        }

        Shape {
            anchors.fill: parent
            visible: fieldBox.fw >= 0.5
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: view.glass
                strokeColor: "transparent"
                strokeWidth: 0
                Behavior on fillColor { ColorAnimation { duration: 200 } }
                PathSvg { path: fieldBox.notchPath }
            }
        }

        // what is in it: a body of the full size, cut off at the notch while it grows,
        // so nothing moves or reflows inside - the keyboard's, the field at its bottom
        Item {
            id: kbClip
            x: fieldBox.r
            width: fieldBox.fw
            height: fieldBox.fh
            clip: true

            // the keys' tile on top, the password's under it. They grow with the notch, and the
            // black round them from nothing to `pad` as they fade in: at first they fill it, with
            // its corners.
            // What is on them keeps its place, and is cut off `pad` from the notch's edge
            Rectangle {
                id: keysTile
                readonly property real pad: fieldBox.pad * opacity
                readonly property real round: fieldBox.radius + (view.px(16) - fieldBox.radius) * opacity
                x: pad
                y: pad
                width: Math.max(0, fieldBox.fw - 2 * pad)
                height: Math.max(0, fieldBox.fh - fieldBox.bodyH - pad)
                radius: Math.min(round, width / 2, height / 2)
                color: Config.frameColors.cardBackground
                antialiasing: true
                visible: oskKeys.visible
                opacity: oskKeys.opacity
            }
            Rectangle {
                id: fieldTile
                readonly property real pad: fieldBox.pad * opacity
                readonly property real round: fieldBox.radius + (view.px(16) - fieldBox.radius) * opacity
                x: pad
                y: parent.height - pad - height
                width: Math.max(0, fieldBox.fw - 2 * pad)
                height: Math.max(0, Math.min(fieldBox.bodyH, fieldBox.fh) - 2 * pad)
                radius: Math.min(round, width / 2, height / 2)
                color: Config.frameColors.cardBackground
                antialiasing: true
                opacity: fieldBody.opacity
            }

            Item {
                x: fieldBox.pad
                y: fieldBox.pad
                width: Math.max(0, fieldBox.fw - 2 * fieldBox.pad)
                height: Math.max(0, fieldBox.fh - fieldBox.bodyH - fieldBox.pad)
                clip: true

                // the keys, fading in as the keyboard opens (like a panel's content)
                OskKeys {
                    id: oskKeys
                    // (its place in the open notch, whose bottom edge and middle stay where they are)
                    x: (fieldBox.fw - fieldBox.kbW) / 2 + fieldBox.kbPad - parent.x
                    y: fieldBox.fh - fieldBox.kbH + fieldBox.kbPad - parent.y
                    width: implicitWidth
                    height: implicitHeight
                    visible: fieldBox.kb > 0.001
                    opacity: Math.max(0, Math.min(1, (fieldBox.kb - 0.3) / 0.7))
                    unit: view.px(46)
                    gap: view.px(6)
                    keyH: view.px(44)
                    keyRadius: view.px(10)
                    charSize: view.px(17)
                    labelSize: view.px(14)
                    iconSize: view.px(18)
                    shift: view.oskShift
                    caps: view.oskCaps
                    off: view.oskOff
                    active: fieldBox.kbOpen && !view.lock.unlocked
                    onKeyPressed: key => view.oskPress(key)
                    onKeyReleased: oskRepeat.stop()
                }
            }
            Item {
                x: fieldBox.pad
                y: parent.height - fieldBox.pad - height
                width: Math.max(0, fieldBox.fw - 2 * fieldBox.pad)
                height: Math.max(0, Math.min(fieldBox.bodyH, fieldBox.fh) - 2 * fieldBox.pad)
                clip: true

                Item {
                    id: fieldBody
                    width: fieldBox.bodyW
                    height: fieldBox.bodyH
                    x: (fieldBox.fw - width) / 2 - parent.x
                    y: fieldBox.fh - height - parent.y
                    // fading in as the notch opens, like a shell panel's content
                    opacity: Math.max(0, Math.min(1, (fieldBox.grow - 0.3) / 0.7))

                    TextField {
                        id: passwordField
                        anchors.fill: parent
                        leftPadding: view.px(50)
                        rightPadding: view.px(50)
                        topPadding: 0
                        bottomPadding: 0
                        echoMode: TextInput.Password
                        passwordCharacter: "\u25CF"
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        // dimmer while the password is checked
                        color: view.lock.loggingIn ? Qt.rgba(view.lock.textColor.r, view.lock.textColor.g, view.lock.textColor.b, 0.45) : view.lock.textColor
                        selectionColor: Qt.rgba(1, 1, 1, 0.3)
                        font.family: view.fieldFont
                        font.pixelSize: view.px(13)
                        font.letterSpacing: view.px(2)
                        enabled: !view.lock.loggingIn
                        selectByMouse: false
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        background: Item {}
                        cursorDelegate: Item {}         // no caret

                        onTextChanged: {
                            if (text.length > 0)
                                view.lock.failed = false;
                        }
                        onAccepted: view.submitField()
                        // any key shows the field (and still goes into it); Esc empties and hides it.
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                // Esc closes an open power menu first
                                if (powerPanel.expanded)
                                    powerPanel.expanded = false;
                                else
                                    view.clearField();
                                event.accepted = true;
                                return;
                            }
                            view.fieldShown = true;
                            event.accepted = false;
                        }
                    }
                }
            }
        }

        SequentialAnimation {
            id: shake
            NumberAnimation {
                target: fieldBox
                property: "shakeX"
                to: -view.px(12)
                duration: 50
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: fieldBox
                property: "shakeX"
                to: view.px(11)
                duration: 70
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                target: fieldBox
                property: "shakeX"
                to: -view.px(8)
                duration: 65
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                target: fieldBox
                property: "shakeX"
                to: view.px(5)
                duration: 60
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                target: fieldBox
                property: "shakeX"
                to: 0
                duration: 55
                easing.type: Easing.OutQuad
            }
        }

        // a wrong password: the notch just empties - plain black, no red, no shake
        Connections {
            target: view.lock
            function onShake() {
                passwordField.text = "";
                passwordField.forceActiveFocus();
            }
        }
    }

    // ── the screen's rounded corners, like the shell's (its Corner rounding) ──
    Shape {
        anchors.fill: parent
        visible: Config.cornerRounding > 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: view.glass
            fillRule: ShapePath.WindingFill
            PathSvg {
                path: Shapes.ringPath(view.width, view.height, 0, 0, Config.cornerRounding)
            }
        }
    }

    // ── bottom left: the power menu ───────────────────────────────────────
    // The shell's power menu (modules/PowerMenu.qml: the same rows, its power button
    // in the corner under them), growing out of the corner while the pointer is on
    // it: Shut down, Restart and Log out - each asks first (Config.lockPowerButtons
    // false: not these three) - and Keyboard, which opens / closes the on-screen
    // keyboard at once (its circle filled while it is open).
    readonly property var powerActions: (Config.lockPowerButtons ? [
            {
                label: "Shut down",
                icon: "power",
                ask: "poweroff",
                red: true
            },
            {
                label: "Restart",
                icon: "restart",
                ask: "reboot",
                red: false
            },
            {
                label: "Log out",
                icon: "logout",
                ask: "logout",
                red: false
            }
        ] : []).concat([
            {
                label: "Keyboard",
                icon: "bt-keyboard",
                keyboard: true,
                red: false
            }
        ])
    FontMetrics {
        id: rowMetrics
        font.family: Theme.font
        font.pixelSize: Theme.px(15)
        font.weight: Font.Medium
    }
    readonly property real powerLabelW: Math.ceil(Math.max.apply(null, powerActions.map(a => rowMetrics.advanceWidth(a.label))))

    // A corner that works like the shell's dock in notch mode (PowerCorner.qml +
    // PowerMenu.qml): while the pointer is on the bottom-left corner a small block comes
    // out of it (the power button); a click on it opens the whole menu, which grows out
    // of the same corner over it. A click on the block again, anywhere else or Esc
    // closes it; the block goes back once the pointer has left. Both are drawn like the
    // shell's panels (Panel.qml + Flap.qml): black, a rounded corner on the free side,
    // concave ears where they meet the screen's edges, the shell's timing. Their
    // content sits in a body of the full size that the growing shape only reveals.
    component CornerPanel: Item {
        id: panel
        property bool active: true
        property real blockW: 50                // the small block (and the corner the pointer opens it from)
        property real blockH: 42
        property real fullW: 160                // the whole menu
        property real fullH: 200
        property color fillColor: "black"
        property real tilePad: 10               // the rounded tile behind the content: from the edges
        property real tileUnder: blockH          // ... and the room under it (the block's)
        property real tileRadius: 16
        property color tileColor: "#070707"
        property bool expanded: false
        readonly property bool blockPressed: blockMouse.pressed
        default property alias content: menuBody.data
        property alias block: blockBody.data

        // the block: out while the pointer is on the corner / the block / the menu (it goes
        // a moment after the pointer left: the shell's HoverLatch) or the menu is open
        readonly property bool pointerOn: blockHover.hovered || menuHover.hovered
        property bool hovering: false
        onPointerOnChanged: {
            if (pointerOn) {
                closeDelay.stop();
                hovering = true;
            } else {
                closeDelay.restart();
            }
        }
        Timer {
            id: closeDelay
            interval: Theme.hoverClose
            onTriggered: panel.hovering = false
        }
        readonly property bool blockOut: active && (hovering || expanded)
        onActiveChanged: {
            if (!active)
                expanded = false;
        }

        // 0 = in the corner, 1 = out: the shell's PanelAnim
        property real pb: 0
        property real pm: 0
        function animate(anim, out) {
            anim.stop();
            anim.to = out ? 1 : 0;
            anim.duration = out ? Theme.durOpen : Theme.durClose;
            anim.easing.bezierCurve = out ? Theme.curveDecel : Theme.curveAccel;
            anim.start();
        }
        onBlockOutChanged: animate(blockAnim, blockOut)
        onExpandedChanged: animate(menuAnim, expanded)
        NumberAnimation {
            id: blockAnim
            target: panel
            property: "pb"
            easing.type: Easing.BezierSpline
        }
        NumberAnimation {
            id: menuAnim
            target: panel
            property: "pm"
            easing.type: Easing.BezierSpline
        }

        readonly property real bw: blockW * pb
        readonly property real bh: blockH * pb
        readonly property real mw: fullW * pm
        readonly property real mh: fullH * pm
        function shapeFor(w, h) {
            return Shapes.flapPath({
                W: panel.width,
                H: panel.height,
                F: 0,
                B: 0,
                x: 0,
                y: panel.height - h,
                w: w,
                h: h,
                top: false,
                bottom: true,
                left: true,
                right: false,
                rb: Theme.panelRadius,
                re: Theme.earRadius
            });
        }

        // both shapes in one colour: the menu grows out of the corner over the block
        Shape {
            anchors.fill: parent
            visible: panel.pb > 0.001 || panel.pm > 0.001
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: panel.fillColor
                PathSvg {
                    path: panel.shapeFor(panel.bw, panel.bh)
                }
            }
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: panel.fillColor
                PathSvg {
                    path: panel.shapeFor(panel.mw, panel.mh)
                }
            }
        }

        // what the menu shows of its content
        Item {
            y: panel.height - height
            width: panel.mw
            height: panel.mh
            clip: true
            visible: panel.pm > 0.001
            HoverHandler {
                id: menuHover
            }
            // the tile grows with the panel, and the black round it from nothing to tilePad as it
            // fades in: at first the tile fills the panel, with its corners
            Rectangle {
                id: tile
                readonly property real pad: panel.tilePad * opacity
                readonly property real round: Theme.panelRadius + (panel.tileRadius - Theme.panelRadius) * opacity
                x: pad
                y: pad
                width: Math.max(0, panel.mw - 2 * pad)
                height: Math.max(0, panel.mh - pad - panel.tileUnder)
                radius: Math.min(round, width / 2, height / 2)
                color: panel.tileColor
                antialiasing: true
                opacity: menuBody.opacity
            }
            // what is on it keeps its place, and is cut off tilePad from the panel's edge (there a
            // square corner still lies inside the round one)
            Item {
                x: panel.tilePad
                y: panel.tilePad
                width: Math.max(0, panel.mw - 2 * panel.tilePad)
                height: Math.max(0, panel.mh - panel.tilePad - panel.tileUnder)
                clip: true

                Item {
                    id: menuBody
                    width: panel.fullW
                    height: panel.fullH
                    x: -panel.tilePad
                    y: panel.mh - height - panel.tilePad
                    opacity: Math.max(0, Math.min(1, (panel.pm - 0.3) / 0.7))
                }
            }
        }

        // the block: its place in the corner is also where the pointer brings it out
        Item {
            y: panel.height - height
            width: panel.blockW
            height: panel.blockH
            HoverHandler {
                id: blockHover
            }
            Item {
                y: parent.height - height
                width: panel.bw
                height: panel.bh
                clip: true
                Item {
                    id: blockBody
                    width: panel.blockW
                    height: panel.blockH
                    y: parent.height - height
                    opacity: Math.max(0, Math.min(1, (panel.pb - 0.3) / 0.7))
                }
            }
            // a click on the block opens the menu, or closes it
            MouseArea {
                id: blockMouse
                anchors.fill: parent
                enabled: panel.pb > 0.5
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.expanded = !panel.expanded
            }
        }
    }

    CornerPanel {
        id: powerPanel
        anchors.fill: parent
        z: 40
        active: view.powerActions.length > 0 && !view.lock.unlocked && view.asking === ""
        fillColor: view.glass
        tilePad: pad
        tileUnder: Theme.bar
        tileRadius: Theme.px(16)
        tileColor: Config.frameColors.cardBackground
        // the shell's sizes (modules/PowerMenu.qml): rows 47, circles 32, 12 between circle and
        // label, all on a rounded tile 10 from the edges, the bar's height under it (where the
        // power button is)
        readonly property real rowH: Theme.px(47)
        readonly property real ringSize: Theme.px(32)
        readonly property real gap: Theme.px(12)
        readonly property real pad: Theme.px(10)
        readonly property real insetX: Theme.px(9)
        readonly property real insetY: insetX - Math.round((rowH - 1 - ringSize) / 2)
        readonly property real rowW: ringSize + gap + view.powerLabelW + Theme.px(16)
        blockW: Theme.px(8) + Theme.px(32) + Theme.px(10)
        blockH: Theme.bar
        fullW: 2 * (pad + insetX) + rowW
        fullH: pad + 2 * insetY + view.powerActions.length * rowH - 1 + Theme.bar

        // the block: the shell's power button (the logo, or the power sign: the Settings
        // app's "Use Frameshell logo as power button")
        block: RingButton {
            x: Theme.px(8)
            y: Math.round((Theme.bar - height) / 2)
            width: Theme.px(32)
            icon: Store.powerLogo ? "power-logo" : "power"
            iconSize: Store.powerLogo ? Theme.px(16) : Theme.px(18)
            iconColor: Config.frameColors.text
            outline: false
            offColor: "transparent"
            hoverColor: "transparent"
            interactive: false
            down: powerPanel.blockPressed
        }

        Column {
            x: powerPanel.pad + powerPanel.insetX
            y: powerPanel.pad + powerPanel.insetY
            width: powerPanel.rowW

            Repeater {
                model: view.powerActions

                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property color tint: modelData.red ? Config.frameColors.warning : Config.frameColors.text
                    readonly property real cellH: height - 1
                    width: powerPanel.rowW
                    height: powerPanel.rowH

                    // hover highlight behind the circle and the label
                    Rectangle {
                        y: Theme.px(2)
                        width: parent.width
                        height: row.cellH - 2 * Theme.px(2)
                        radius: Theme.px(10)
                        color: Config.frameColors.tileHover
                        opacity: rowArea.containsMouse ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.durFast
                            }
                        }
                    }
                    // the icon on a soft grey circle; under the pointer it fills (white,
                    // red for Shut down) and the icon turns dark
                    RingButton {
                        y: Math.round((row.cellH - height) / 2)
                        width: powerPanel.ringSize
                        icon: row.modelData.icon
                        iconSize: Theme.px(16)
                        iconColor: row.tint
                        onColor: row.tint
                        on: !!row.modelData.keyboard && view.lock.oskOpen
                        fillOnHover: true
                        outline: false
                        offColor: Config.frameColors.tileButton
                        hoverColor: offColor
                        interactive: false
                        hot: rowArea.containsMouse
                        down: rowArea.pressed
                    }
                    Txt {
                        x: powerPanel.ringSize + powerPanel.gap
                        y: Math.round((row.cellH - height) / 2)
                        text: row.modelData.label
                        font.pixelSize: Theme.px(15)
                        font.weight: Font.Medium
                        color: row.tint
                    }
                    // thin line between the rows
                    Rectangle {
                        visible: row.index < view.powerActions.length - 1
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Config.frameColors.tileButton
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            powerPanel.expanded = false;
                            if (row.modelData.keyboard)
                                view.toggleKeyboard();
                            else
                                view.ask(row.modelData.ask);
                        }
                    }
                }
            }
        }

    }

    // the open menu: a click anywhere else closes it (like the shell's popups)
    MouseArea {
        anchors.fill: parent
        z: 39
        enabled: powerPanel.expanded
        onClicked: {
            powerPanel.expanded = false;
            passwordField.forceActiveFocus();
        }
    }

    // keys that reach the view: the "Restart?" / "Shut down?" card's, else back to the field
    Keys.onPressed: event => {
        // "Restart?" / "Shut down?": Esc says no, Enter goes ahead, other keys do nothing
        if (view.asking !== "") {
            if (event.key === Qt.Key_Escape)
                view.cancelAsk();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                view.confirmAsk();
            event.accepted = true;
            return;
        }
        if (view.lock.unlocked || passwordField.activeFocus)
            return;
        passwordField.forceActiveFocus();
        if (event.key !== Qt.Key_Escape)
            view.fieldShown = true;
        if (event.text.length > 0 && event.text.charCodeAt(0) >= 32 && passwordField.enabled) {
            passwordField.insert(passwordField.cursorPosition, event.text);
            event.accepted = true;
        }
    }

    // ── "Restart?" / "Shut down?" / "Log out?" ───────────────────────────
    // drawn exactly like the shell's (modules/PowerConfirm.qml, components/IslandSheet.qml):
    // the same title, text and buttons, no icon - a black sheet that grows down out of the middle of the top edge - like the shell's
    // island with auto hide, there being no notch here - with concave ears where it meets
    // the edge, the shell's sheet timing (out fast, a soft landing; back into the edge like
    // a panel), its content fading in once it is most of the way out. The clock steps
    // aside while it is out (`p`), as the island's top row does for the shell's sheets.
    // No dimming: a click anywhere else says no.
    Item {
        id: askCard
        readonly property bool open: view.asking !== "" && !view.lock.unlocked
        anchors.fill: parent
        z: 200
        visible: shown

        // 0 = in the edge, 1 = out
        property real p: 0
        onOpenChanged: {
            askAnim.stop();
            askAnim.to = open ? 1 : 0;
            askAnim.duration = open ? Theme.durSheet : Theme.durClose;
            askAnim.easing.bezierCurve = open ? Theme.curveSheet : Theme.curveAccel;
            askAnim.start();
        }
        NumberAnimation {
            id: askAnim
            target: askCard
            property: "p"
            easing.type: Easing.BezierSpline
        }
        readonly property bool shown: p > 0.001

        // the shape: from nothing in the middle of the top edge to the sheet's size; its
        // width keeps the screen's odd/even-ness, so it rests on whole pixels
        readonly property real openW: Shapes.sameParity(askBox.width, width)
        readonly property real fw: openW * p
        readonly property real fh: askBox.height * p
        readonly property real fx: (width - fw) / 2
        readonly property string sheetPath: Shapes.flapPath({
            W: askCard.width,
            H: askCard.height,
            F: 0,
            B: 0,
            x: askCard.fx,
            y: 0,
            w: askCard.fw,
            h: askCard.fh,
            top: true,
            bottom: false,
            left: false,
            right: false,
            rb: Theme.panelRadius,
            re: Theme.earRadius
        })

        // a click outside the sheet says no
        MouseArea {
            anchors.fill: parent
            enabled: askCard.open
            onPressed: view.cancelAsk()
        }

        // soft shadow: a blurred copy of the shape, as under the shell's sheets
        Item {
            anchors.fill: parent
            visible: Config.shadows && Config.shadowStrength > 0 && askCard.shown
            opacity: Shapes.clamp(askCard.p / 0.25, 0, 1)

            ShaderEffectSource {
                id: askShadowSource
                anchors.fill: parent
                sourceItem: askShape
                textureSize: Qt.size(Math.max(1, width / 2), Math.max(1, height / 2))
                live: parent.visible
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: askShadowSource
                shadowEnabled: true
                shadowColor: "#000000"
                shadowOpacity: Math.min(1, Config.shadowStrength)
                shadowBlur: 1.0
                blurMax: 64
                shadowVerticalOffset: Theme.px(3)
                shadowHorizontalOffset: 0
            }
        }

        Shape {
            id: askShape
            anchors.fill: parent
            visible: askCard.sheetPath.length > 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: view.glass
                PathSvg {
                    path: askCard.sheetPath
                }
            }
        }

        // what the sheet shows of its content: a body of the full size, cut off at the
        // sheet while it grows, so nothing moves or reflows inside
        Item {
            id: askClip
            x: Math.round(askCard.fx)
            width: Math.round(askCard.fw)
            height: Math.round(askCard.fh)
            clip: true
            opacity: Shapes.clamp((askCard.p - 0.3) / 0.5, 0, 1)
            visible: opacity > 0.01

            // the tile behind it all grows with the sheet, and the black round it from nothing to
            // `pad`: at first it fills the sheet, with its corners. What is on it keeps its place,
            // and is cut off `pad` from the sheet's edge
            Rectangle {
                id: askTile
                readonly property real pad: Theme.px(10)
                readonly property real round: Theme.panelRadius + (Theme.px(16) - Theme.panelRadius) * q
                // 0 until it starts to show, 1 = open
                readonly property real q: Math.max(0, Math.min(1, (askCard.p - 0.3) / 0.7))
                x: pad * q
                y: x
                width: Math.max(0, askClip.width - 2 * x)
                height: Math.max(0, askClip.height - 2 * y)
                radius: Math.min(round, width / 2, height / 2)
                color: Config.frameColors.cardBackground
                antialiasing: true
            }
            Item {
                x: askTile.pad
                y: askTile.pad
                width: Math.max(0, askClip.width - 2 * askTile.pad)
                height: Math.max(0, askClip.height - 2 * askTile.pad)
                clip: true

                Item {
                    id: askBox
                    readonly property real pad: Theme.px(24)
                    x: Math.round((askCard.width - askCard.openW) / 2) - askClip.x - parent.x
                    y: -parent.y
                    width: Theme.px(380)
                    height: askColumn.height + 2 * pad

                    // swallow clicks so they do not reach the backdrop
                    MouseArea {
                        anchors.fill: parent
                    }

                    Column {
                        id: askColumn
                        x: askBox.pad
                        y: askBox.pad
                        width: askBox.width - 2 * askBox.pad
                        spacing: Theme.px(10)

                        // only the title on top, like the shell's (no icon)
                        Txt {
                            width: parent.width
                            height: Theme.px(30)
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: view.askKind.title
                            color: Config.frameColors.text
                            font.pixelSize: Theme.px(24)
                            font.family: Theme.fontDisplay
                            font.weight: Font.Medium
                        }
                        Txt {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: view.askKind.text
                            wrapMode: Text.Wrap
                            color: Config.frameColors.textSecondary
                            font.pixelSize: Theme.px(17)
                        }
                        Item {
                            width: 1
                            height: Theme.px(8)
                        }
                        Row {
                            width: parent.width
                            spacing: Theme.px(10)

                            Repeater {
                                model: [false, true]          // Cancel, then Restart / Shut down

                                Rectangle {
                                    id: askButton
                                    required property bool modelData
                                    readonly property bool primary: modelData
                                    width: (parent.width - parent.spacing) / 2
                                    height: Theme.px(38)
                                    radius: Theme.px(14)
                                    color: primary ? Config.frameColors.text : (askArea.containsMouse ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton)
                                    scale: askArea.pressed ? 0.97 : 1
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: Theme.durFast
                                        }
                                    }
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: Theme.durFast
                                        }
                                    }

                                    Txt {
                                        anchors.centerIn: parent
                                        text: askButton.primary ? view.askKind.button : "Cancel"
                                        color: askButton.primary ? Config.frameColors.background : Config.frameColors.text
                                        font.pixelSize: Theme.px(17)
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        id: askArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: askCard.open
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (askButton.primary)
                                                view.confirmAsk();
                                            else
                                                view.cancelAsk();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
