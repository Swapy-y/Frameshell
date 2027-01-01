/**
 * The Frameshell login screen (SDDM): calm, Apple-style. Built on
 * Pixie: a minimal SDDM theme by xCaptaiN09 (MIT),
 * https://github.com/xCaptaiN09/pixie-sddm - see SOURCE.txt for what changed.
 *
 *   top        the time, big, on one line in Apple's SF Pro Rounded when it is
 *              installed (else the theme's rounded font); no date
 *   bottom     the password field, a notch in the bottom edge like the shell's,
 *              which grows out of the middle of the edge when a key is
 *              pressed - type and press Enter. It logs in the user who logged
 *              in last (SDDM remembers who that was), or the one picked in the
 *              bottom right corner
 *   corners    rounded like the shell's (its Corner rounding). Like the shell's
 *              dock in notch mode, the pointer on a bottom corner brings out a
 *              small block, and a click on it opens a panel: bottom left the
 *              power button -> the power menu (Shut down, Restart, Keyboard),
 *              bottom right a gear -> the users and, on a tile of their own
 *              under them, the sessions (and the keyboard layouts when there
 *              are several)
 *   asking     Shut down and Restart ask first, like the shell's power menu and
 *              lock screen: a "Shut down?" / "Restart?" sheet grows down out of
 *              the middle of the top edge. Enter or the white button goes ahead;
 *              Esc, "Cancel" or a click outside says no
 *   keyboard   the power menu's "Keyboard": the shell's on-screen keyboard grows
 *              out of the password notch (the password stays under its keys).
 *              Log in with it on and the shell's keyboard is on once you are in
 *
 * The wallpaper stays sharp (no blur), only a little darker at the top and
 * the bottom so the text reads well. The notch, the panels and the corners are
 * solid black (theme.conf backgroundColor). Drawn for 1920x1080; install.sh scales
 * it to the screen (QT_SCALE_FACTOR). The shell's lock screen
 * (~/.config/quickshell/frame/modules/LockView.qml) draws the same screen.
 */
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import "components"
import "components/shapes.js" as Shapes
import "components/osk.js" as OskLayout

Rectangle {
    id: container
    width: 1920
    height: 1080
    color: "black"
    focus: true             // keys reach Keys.onPressed below when nothing else has the focus

    // ── theme.conf (theme.conf.user wins) ────────────────────────────────
    function conf(key) {
        var v = config[key];
        return (v === undefined || v === null) ? "" : String(v).trim();
    }
    readonly property bool autoColor: conf("autoColor") === "true"
    readonly property bool use24h: conf("use24HourClock") === "true"

    property color extractedAccent: conf("accentColor") || "#c4c4c4"
    readonly property color accent: extractedAccent
    readonly property color baseColor: conf("backgroundColor") || "#000000"   // the field, the buttons, the menus
    readonly property color textColor: conf("textColor") || "#e3e3e3"
    // the colour theme's tiles and buttons, as in the shell's panels: the shell writes them into
    // theme.conf.user (its services/Themes.qml); without them, its Noir theme's
    readonly property color tileColor: conf("tileColor") || "#070707"
    readonly property color buttonColor: conf("buttonColor") || "#242424"
    readonly property color buttonHoverColor: conf("buttonHoverColor") || "#2e2e2e"
    readonly property color buttonDownColor: conf("buttonDownColor") || "#3a3a3a"
    readonly property color rowHoverColor: conf("rowHoverColor") || "#121212"
    readonly property color lineColor: conf("lineColor") || buttonColor        // the thin lines between a menu's rows
    // the colour made from the accent (Pixie's clock colour)
    function smartColor(base) {
        if (base.hsvSaturation < 0.15)
            return Qt.lighter(base, 1.3);
        if (base.hsvValue < 0.5)
            return Qt.hsva(base.hsvHue, 0.7, 0.9, 1.0);
        if (base.hsvValue > 0.8 && base.hsvSaturation < 0.2)
            return Qt.hsva(base.hsvHue, 0.8, 0.7, 1.0);
        return Qt.hsva(base.hsvHue, Math.min(1.0, base.hsvSaturation * 1.3), 0.95, 1.0);
    }
    // a colour of theme.conf, or (empty, or autoColor=true) the one made from the accent
    function themed(key, fallback) {
        return (!autoColor && conf(key).length > 0) ? conf(key) : fallback;
    }
    readonly property color hourColor: themed("hourColor", smartColor(accent))
    readonly property color minuteColor: themed("minuteColor", hourColor)
    readonly property bool uiReady: !autoColor || colorExtractor.processed

    // ── fonts ────────────────────────────────────────────────────────────
    FontLoader { id: fontRegular; source: "assets/fonts/FlexRounded-R.ttf" }
    FontLoader { id: fontMedium; source: "assets/fonts/FlexRounded-M.ttf" }
    FontLoader { id: fontBold; source: "assets/fonts/FlexRounded-B.ttf" }
    // Apple's SF Pro Rounded when it is installed (AUR apple-fonts - not bundled: Apple's
    // licence). Some packages name each weight as its own family: then the regular one.
    function sfRounded() {
        var fams = Qt.fontFamilies();
        var names = ["SF Pro Rounded", "SF Pro Rounded Regular", "SF Pro Rounded Medium"];
        for (var i = 0; i < names.length; i++)
            if (fams.indexOf(names[i]) >= 0)
                return names[i];
        return "";
    }
    // the text: theme.conf fontFamily when it is installed, else SF Pro Rounded, else the
    // bundled rounded font (one family, three weights)
    readonly property string uiFont: {
        var f = conf("fontFamily");
        if (f.length > 0 && Qt.fontFamilies().indexOf(f) >= 0)
            return f;
        var sf = sfRounded();
        return sf.length > 0 ? sf : fontRegular.name;
    }
    // the clock: theme.conf clockFont when it is installed, else the same font
    readonly property string clockFont: (conf("clockFont").length > 0 && Qt.fontFamilies().indexOf(conf("clockFont")) >= 0)
                                        ? conf("clockFont") : uiFont
    // bolder: SF Pro Rounded Semibold (the bundled font has Medium and Bold: Medium)
    readonly property int clockWeight: sfRounded().length > 0 && uiFont === sfRounded() ? Font.DemiBold : Font.Medium

    // ── users and sessions ───────────────────────────────────────────────
    // SDDM's roles: UserModel name +1, realName +2, homeDir +3, icon +4, needsPassword +5;
    // SessionModel file +2, name +4
    readonly property int userCount: typeof userModel !== "undefined" ? userModel.count : 0
    readonly property int sessionCount: typeof sessionModel !== "undefined" ? sessionModel.count : 0
    property int userIndex: 0               // who logs in: the user who logged in last, or the one picked
    property int sessionIndex: 0
    property bool isLoggingIn: false
    property bool failed: false
    property bool fieldShown: false         // a key was pressed: the password field shows

    // the field, empty, hides again after 10 s
    Timer {
        interval: 10000
        running: container.fieldShown && passwordField.text.length === 0 && !container.isLoggingIn
        onTriggered: {
            container.fieldShown = false;
            container.failed = false;
        }
    }

    Component.onCompleted: {
        if (userCount > 0 && userModel.lastIndex >= 0 && userModel.lastIndex < userCount)
            userIndex = userModel.lastIndex;
        if (sessionCount > 0 && sessionModel.lastIndex >= 0 && sessionModel.lastIndex < sessionCount)
            sessionIndex = sessionModel.lastIndex;
        passwordField.forceActiveFocus();
    }

    function modelValue(model, count, i, role) {
        if (i < 0 || i >= count)
            return "";
        var v = model.data(model.index(i, 0), role);
        return (v === undefined || v === null) ? "" : String(v);
    }
    function userLogin(i) { return modelValue(userModel, userCount, i, Qt.UserRole + 1); }
    // the full name, else the user name, as the shell shows it (its services/Profile.qml)
    function userTitle(i) {
        var real = modelValue(userModel, userCount, i, Qt.UserRole + 2).trim();
        return cleanName(real.length > 0 ? real : userLogin(i));
    }
    // another user logs in: what was typed for the one before goes
    function pickUser(i) {
        if (isLoggingIn || i === userIndex)
            return;
        userIndex = i;
        failed = false;
        passwordField.text = "";
    }
    function cleanName(name) {
        var s = name ? String(name) : "";
        if (s.endsWith("/"))
            s = s.substring(0, s.length - 1);
        if (s.indexOf("/") !== -1)
            s = s.substring(s.lastIndexOf("/") + 1);
        if (s.indexOf(".desktop") !== -1)
            s = s.substring(0, s.indexOf(".desktop"));
        s = s.replace(/[-_]/g, " ");
        return s.charAt(0).toUpperCase() + s.slice(1);
    }
    function sessionTitle(i) {
        var n = modelValue(sessionModel, sessionCount, i, Qt.UserRole + 4);
        return n.length > 0 ? n : cleanName(modelValue(sessionModel, sessionCount, i, Qt.UserRole + 2));
    }

    // ── logging in ───────────────────────────────────────────────────────
    function doLogin() {
        if (isLoggingIn)
            return;
        var user = userLogin(userIndex);
        if (!user)
            user = sddm.lastUser ? String(sddm.lastUser) : "";
        var needsPassword = modelValue(userModel, userCount, userIndex, Qt.UserRole + 5) !== "false";
        if (!user || (needsPassword && passwordField.text.length === 0)) {
            shake.restart();
            return;
        }
        var sess = sessionIndex;
        if (sess < 0 || sess >= sessionCount)
            sess = 0;
        failed = false;
        isLoggingIn = true;
        console.log("Frameshell SDDM: logging in [" + user + "], session " + sess);
        tellSession(user.trim());
        sddm.login(user.trim(), passwordField.text, sess);
        loginTimeout.start();
    }

    Timer {
        id: loginTimeout
        interval: 5000
        onTriggered: container.isLoggingIn = false
    }

    // Logging in with the on-screen keyboard on: the shell opens its own once you are in.
    // The shell (its services/Osk.qml) reads /tmp/frameshell-osk-login when it starts:
    // "<time in ms> <user>", or empty with the keyboard off (written at every try, so an
    // earlier one never counts). Writing a file needs QML_XHR_ALLOW_FILE_WRITE=1 in SDDM's
    // GreeterEnvironment (install.sh sets it); without it nothing is written.
    function tellSession(user) {
        try {
            var xhr = new XMLHttpRequest();
            xhr.open("PUT", "file:///tmp/frameshell-osk-login");
            xhr.send(oskOpen ? (Date.now() + " " + user) : "");
        } catch (e) {
            console.log("Frameshell SDDM: could not tell the session about the keyboard: " + e);
        }
    }

    // ── the on-screen keyboard (the power menu's "Keyboard") ─────────────
    // The shell's keys (components/OskKeys.qml, components/osk.js), typing into the
    // password field: Shift for the next key, Caps until clicked again, Backspace and a
    // held key repeat, Enter logs in, Esc empties the field, the arrows left and right
    // move in it, the key left of them hides the keyboard. Ctrl, Alt, Super, Tab, Up and
    // Down do nothing here (dimmed).
    property bool oskOpen: false
    property bool oskShift: false
    property bool oskCaps: false
    readonly property var oskOff: ["ctrl", "alt", "super", "Tab", "Up", "Down"]
    onOskOpenChanged: {
        if (!oskOpen) {
            oskShift = false;
            oskCaps = false;
            oskRepeat.stop();
        }
    }
    function toggleKeyboard() {
        oskOpen = !oskOpen;
        if (oskOpen)
            fieldShown = true;
        passwordField.forceActiveFocus();
    }
    // what a key does to the field (true: it repeats while held)
    function oskType(k) {
        var f = passwordField;
        if (!f.enabled)
            return false;
        var t = OskLayout.text(k, oskShift, oskCaps);
        if (t.length > 0) {
            if (f.selectedText.length > 0)
                f.remove(f.selectionStart, f.selectionEnd);
            f.insert(f.cursorPosition, t);
            fieldShown = true;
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
            doLogin();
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
            oskOpen = false;
        } else if (oskType(k)) {
            oskShift = false;
            oskRepeat.key = k;
            oskRepeat.interval = 300;           // the shell's Repeat delay ...
            oskRepeat.restart();
        }
        passwordField.forceActiveFocus();
    }
    // a held key repeating
    Timer {
        id: oskRepeat
        property var key: null
        repeat: true
        onTriggered: {
            interval = Math.round(1000 / 35);   // ... and Repeat rate (35 a second)
            if (!key || !container.oskType(key))
                stop();
        }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            loginTimeout.stop();
            container.isLoggingIn = false;
            // a wrong password: the notch just empties - plain black, no red, no shake
            container.failed = true;
            passwordField.text = "";
            passwordField.forceActiveFocus();
        }
        function onLoginSucceeded() {
            loginTimeout.stop();
            // fade to black, the desktop then fades in from black
            curtainIn.stop();
            curtainOut.start();
            curtainBack.start();
        }
    }

    // still here long after a successful login (the session did not start): show the
    // login screen again
    Timer {
        id: curtainBack
        interval: 15000
        onTriggered: {
            container.isLoggingIn = false;
            curtainOut.stop();
            curtainIn.start();
        }
    }

    // ── accent from the wallpaper (autoColor=true, Pixie's method) ───────
    // the most common vibrant hue of a 60x60 copy of the wallpaper
    Canvas {
        id: colorExtractor
        width: 60
        height: 60
        x: -100
        y: -100
        z: -1
        renderTarget: Canvas.Image
        property bool processed: false
        property int retries: 0

        Timer {
            interval: 1000
            repeat: true
            running: container.autoColor && backgroundImage.status === Image.Ready && !colorExtractor.processed
            onTriggered: colorExtractor.requestPaint()
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, 60, 60);
            ctx.drawImage(backgroundImage, 0, 0, 60, 60);
            var img = ctx.getImageData(0, 0, 60, 60).data;
            if (!img || img.length === 0)
                return;
            var sum = 0;
            for (var p = 0; p < img.length; p++)
                sum += img[p];
            if (sum === 0) {                        // the GPU was not ready, or a black wallpaper
                if (++retries > 3) {
                    container.extractedAccent = "#D0D0D0";
                    processed = true;
                }
                return;
            }
            retries = 0;
            var histogram = new Array(36).fill(0);
            var samples = new Array(36).fill(null);
            var vibrant = false;
            for (var i = 0; i < img.length; i += 4) {
                var c = Qt.rgba(img[i] / 255, img[i + 1] / 255, img[i + 2] / 255, 1.0);
                if (c.hsvSaturation > 0.3 && c.hsvValue > 0.15 && c.hsvHue >= 0) {
                    var b = Math.floor(c.hsvHue * 36) % 36;
                    var w = c.hsvSaturation * c.hsvValue;
                    histogram[b] += w;
                    if (!samples[b] || w > samples[b].hsvSaturation * samples[b].hsvValue)
                        samples[b] = c;
                    vibrant = true;
                }
            }
            if (!vibrant) {                          // greys: a light or dark neutral
                var light = 0;
                for (var k = 0; k < img.length; k += 4)
                    light += (0.299 * img[k] + 0.587 * img[k + 1] + 0.114 * img[k + 2]) / 255;
                container.extractedAccent = light / (img.length / 4) < 0.5 ? "#D0D0D0" : "#404040";
                processed = true;
                return;
            }
            histogram[0] += histogram[35];          // red wraps around
            var best = -1, winner = -1;
            for (var j = 0; j < 35; j++) {
                if (histogram[j] > best) {
                    best = histogram[j];
                    winner = j;
                }
            }
            if (winner !== -1 && samples[winner]) {
                var f = samples[winner];
                container.extractedAccent = Qt.hsva(f.hsvHue, Math.max(0.35, Math.min(0.55, f.hsvSaturation * 0.9)), 0.95, 1.0);
                processed = true;
            }
        }
    }

    // ── the wallpaper, sharp ─────────────────────────────────────────────
    Image {
        id: backgroundImage
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        onStatusChanged: {
            if (status === Image.Ready) {
                colorExtractor.processed = false;
                colorExtractor.retries = 0;
            }
        }
    }

    // a little darker at the top and the bottom, where the text is
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.34) }
            GradientStop { position: 0.34; color: Qt.rgba(0, 0, 0, 0.10) }
            GradientStop { position: 0.62; color: Qt.rgba(0, 0, 0, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.50) }
        }
    }

    // a click anywhere else: back to the password field
    MouseArea {
        anchors.fill: parent
        onClicked: passwordField.forceActiveFocus()
    }

    // ── the time ─────────────────────────────────────────────────────────
    Clock {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(container.height * 0.17)
        use24h: container.use24h
        hourColor: container.hourColor
        minuteColor: container.minuteColor
        fontFamily: container.clockFont
        pixelSize: 224
        fontWeight: container.clockWeight
        property real readyOpacity: container.uiReady ? 0.96 : 0
        Behavior on readyOpacity { NumberAnimation { duration: 300 } }
        // it steps aside while "Shut down?" / "Restart?" grows down out of the top edge
        opacity: readyOpacity * (1 - Shapes.clamp(askCard.p / 0.5, 0, 1))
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
        readonly property int bodyW: 300
        readonly property int bodyH: 46
        readonly property int pad: 10                  // round the keys' tile
        readonly property real radius: container.panelRadius   // top corners and ears alike (the shell's), shrunk to fit below
        readonly property bool shown: container.uiReady && (container.fieldShown || passwordField.text.length > 0
                                                           || container.isLoggingIn || container.failed || kbOpen)
        // 0 = gone into the edge, 1 = open; the size follows it (fractional while it
        // moves, so the edges glide)
        property real grow: 0
        onShownChanged: {
            growAnim.stop();
            growAnim.to = shown ? 1 : 0;
            // the shell's panel timing (PanelAnim): out quickly with a long soft landing,
            // back in easing off and then landing softly in the edge
            growAnim.duration = shown ? 400 : 250;
            growAnim.easing.bezierCurve = shown ? [0.25, 1, 0.5, 1, 1, 1] : [0.4, 0, 0.2, 1, 1, 1];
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
        readonly property bool kbOpen: container.oskOpen && container.uiReady
        property real kb: 0
        onKbOpenChanged: {
            kbAnim.stop();
            kbAnim.to = kbOpen ? 1 : 0;
            kbAnim.duration = kbOpen ? 400 : 250;
            kbAnim.easing.bezierCurve = kbOpen ? [0.25, 1, 0.5, 1, 1, 1] : [0.4, 0, 0.2, 1, 1, 1];
            kbAnim.start();
        }
        NumberAnimation {
            id: kbAnim
            target: fieldBox
            property: "kb"
            easing.type: Easing.BezierSpline
        }
        readonly property int kbPad: pad + 10        // round the keys: the air round their tile and inside it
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
            var e = r, w = width, h = height, x0 = r, x1 = width - r;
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
                fillColor: container.baseColor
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
            // while the keyboard grows or shrinks, cut to the notch's rounded top corners
            // too (cut square, the top row's keys would show past them)
            layer.enabled: fieldBox.kbMoving
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: kbMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Item {
                width: fieldBox.kbW
                height: fieldBox.kbH
                x: (parent.width - width) / 2
                y: parent.height - height

                // the keys' tile (the panels' rounded one); the password under it is straight on
                // the black
                Rectangle {
                    x: fieldBox.pad
                    y: fieldBox.pad
                    width: fieldBox.kbW - 2 * fieldBox.pad
                    height: oskKeys.height + 2 * (fieldBox.kbPad - fieldBox.pad)
                    radius: 22
                    color: container.tileColor
                    antialiasing: true
                    visible: oskKeys.visible
                    opacity: oskKeys.opacity
                }

                // the keys, fading in as the keyboard opens (like a panel's content)
                OskKeys {
                    id: oskKeys
                    objectName: "oskKeys"
                    x: fieldBox.kbPad
                    y: fieldBox.kbPad
                    width: implicitWidth
                    height: implicitHeight
                    visible: fieldBox.kb > 0.001
                    opacity: Math.max(0, Math.min(1, (fieldBox.kb - 0.3) / 0.7))
                    textColor: container.textColor
                    inkOnColor: container.baseColor
                    keyColor: container.buttonColor
                    keyHover: container.buttonHoverColor
                    keyDown: container.buttonDownColor
                    fontFamily: container.shellFont
                    shift: container.oskShift
                    caps: container.oskCaps
                    off: container.oskOff
                    active: fieldBox.kbOpen && !container.isLoggingIn
                    onKeyPressed: function (key) { container.oskPress(key); }
                    onKeyReleased: oskRepeat.stop()
                }

                Item {
                    id: fieldBody
                    width: fieldBox.bodyW
                    height: fieldBox.bodyH
                    x: (parent.width - width) / 2
                    y: parent.height - height
                    // fading in as the notch opens, like a shell panel's content
                    opacity: Math.max(0, Math.min(1, (fieldBox.grow - 0.3) / 0.7))

                    TextField {
                        id: passwordField
                        objectName: "passwordField"
                        anchors.fill: parent
                        leftPadding: 42
                        rightPadding: 42
                        topPadding: 0
                        bottomPadding: 0
                        echoMode: TextInput.Password
                        passwordCharacter: "\u25CF"
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        // dimmer while the password is checked
                        color: container.isLoggingIn ? Qt.rgba(container.textColor.r, container.textColor.g, container.textColor.b, 0.45)
                                                     : container.textColor
                        selectionColor: Qt.rgba(1, 1, 1, 0.3)
                        font.pixelSize: 13
                        font.letterSpacing: 2
                        enabled: !container.isLoggingIn
                        selectByMouse: false
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        background: Item {}
                        cursorDelegate: Item {}         // no caret

                        onTextChanged: if (text.length > 0) container.failed = false
                        onAccepted: container.doLogin()
                        // any key shows the field (and still goes into it); Esc empties and hides it
                        Keys.onPressed: function (event) {
                            if (event.key === Qt.Key_Escape) {
                                if (container.panelOpen) {
                                    container.closePanels();      // Esc closes an open panel first
                                } else {
                                    text = "";
                                    container.failed = false;
                                    container.fieldShown = false;
                                    container.oskOpen = false;    // and the on-screen keyboard
                                }
                                event.accepted = true;
                            } else {
                                container.fieldShown = true;
                                event.accepted = false;
                            }
                        }
                    }
                }
            }
        }

        // the notch's shape under kbClip: its mask while the keyboard moves
        readonly property bool kbMoving: kb > 0.001 && kb < 0.999
        Item {
            id: kbMask
            x: kbClip.x
            width: kbClip.width
            height: kbClip.height
            visible: false
            layer.enabled: fieldBox.kbMoving
            Shape {
                x: -kbMask.x
                width: fieldBox.width
                height: fieldBox.height
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "black"
                    strokeColor: "transparent"
                    strokeWidth: 0
                    PathSvg { path: fieldBox.notchPath }
                }
            }
        }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: fieldBox; property: "shakeX"; to: -12; duration: 50; easing.type: Easing.OutQuad }
            NumberAnimation { target: fieldBox; property: "shakeX"; to: 11; duration: 70; easing.type: Easing.InOutQuad }
            NumberAnimation { target: fieldBox; property: "shakeX"; to: -8; duration: 65; easing.type: Easing.InOutQuad }
            NumberAnimation { target: fieldBox; property: "shakeX"; to: 5; duration: 60; easing.type: Easing.InOutQuad }
            NumberAnimation { target: fieldBox; property: "shakeX"; to: 0; duration: 55; easing.type: Easing.OutQuad }
        }
    }

    // ── the shell's shapes: sizes from theme.conf(.user) ─────────────────
    // the shell writes its Corner rounding (cornerRounding: the screen's corners) and its
    // cornerRadius (the panels and notches) into theme.conf.user, in screen pixels
    function confNumber(key, fallback) {
        var v = parseFloat(conf(key));
        return isNaN(v) ? fallback : v;
    }
    readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1
    readonly property real screenCornerR: Math.max(0, confNumber("cornerRounding", 30)) / dpr
    readonly property real panelRadius: (Math.max(0, confNumber("cornerRadius", 30)) + 1) / dpr
    readonly property bool powerLogo: conf("powerLogo") !== "false"     // the shell's power button: its logo
    readonly property color warningColor: conf("warningColor") || "#ff6b6b"   // Shut down, like in the shell
    // the shell's text font: Apple's SF Pro Text when it is installed, else Inter (bundled here)
    FontLoader { id: interMedium; source: "assets/fonts/Inter-Medium.otf" }
    readonly property bool sfText: Qt.fontFamilies().indexOf("SF Pro Text") >= 0
    readonly property string shellFont: sfText ? "SF Pro Text" : interMedium.name

    // the screen's rounded corners, like the shell's (its Corner rounding)
    Shape {
        anchors.fill: parent
        visible: container.screenCornerR > 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: container.baseColor
            fillRule: ShapePath.WindingFill
            PathSvg { path: Shapes.ringPath(container.width, container.height, 0, 0, container.screenCornerR) }
        }
    }

    // ── bottom left: the power menu ──────────────────────────────────────
    // Like the shell's dock in notch mode: the pointer on the corner brings out the
    // power button (PowerCorner.qml); a click on it opens the shell's power menu
    // (PowerMenu.qml) over it. Shut down and Restart, each asking first (askCard, below;
    // logging out needs a session: the lock screen has it), and Keyboard: the on-screen
    // keyboard opens / closes (its circle filled while it is open).
    readonly property var powerActions: {
        var a = [];
        if (sddm.canPowerOff !== false)
            a.push({ label: "Shut down", icon: "power", act: "poweroff", red: true });
        if (sddm.canReboot !== false)
            a.push({ label: "Restart", icon: "restart", act: "reboot", red: false });
        a.push({ label: "Keyboard", icon: "bt-keyboard", act: "keyboard", red: false });
        return a;
    }
    FontMetrics {
        id: rowMetrics
        font.family: container.shellFont
        font.pixelSize: 15
        font.weight: Font.Medium
    }
    function labelsWidth(labels) {
        var w = 0;
        for (var i = 0; i < labels.length; i++)
            w = Math.max(w, rowMetrics.advanceWidth(labels[i]));
        return Math.ceil(w);
    }
    // the shell's sizes (1080p): rows 47, circles 32, 12 between circle and label, on a
    // rounded tile (the circles 9 from its sides), the bar's 42 under it. The tile is 8 from
    // the side of the screen it is on, 12 from the panel's other side and from its top
    readonly property int rowH: 47
    readonly property int padNear: 8
    readonly property int padFar: 12
    readonly property int padTile: 12       // above the tile
    readonly property int padTop: 14        // the tile's 12, and 2 to the first row
    readonly property int padRow: 9         // from the tile's sides to the circles
    readonly property int padSides: padNear + padFar + 2 * padRow   // beside the rows, both sides together
    readonly property int barH: 42

    CornerPanel {
        id: powerPanel
        objectName: "powerPanel"
        anchors.fill: parent
        z: 40
        active: container.powerActions.length > 0
        radius: container.panelRadius
        fillColor: container.baseColor
        // the corner block: the shell's power button (notch mode, PowerCorner.qml)
        blockW: 8 + 32 + 10
        blockH: container.barH
        readonly property real rowW: 32 + 12 + container.labelsWidth(container.powerActions.map(function (a) { return a.label; })) + 16
        fullW: rowW + container.padSides
        fullH: container.padTop + container.powerActions.length * container.rowH + 1 + container.barH

        block: RingIcon {
            x: 8
            y: Math.round((container.barH - height) / 2)
            width: 32
            icon: container.powerLogo ? "power-logo" : "power"
            iconSize: container.powerLogo ? 16 : 18
            iconColor: container.textColor
            offColor: "transparent"
            hoverColor: "transparent"
            down: powerPanel.blockPressed
        }

        // the rounded tile behind the rows, as in the shell's power menu
        Rectangle {
            x: container.padNear
            y: container.padTile
            width: powerPanel.fullW - container.padNear - container.padFar
            height: powerPanel.fullH - container.padTile - container.barH
            radius: 22
            color: container.tileColor
            antialiasing: true
        }

        Column {
            x: container.padNear + container.padRow
            y: container.padTop
            width: powerPanel.rowW
            Repeater {
                model: container.powerActions
                MenuRow {
                    required property var modelData
                    required property int index
                    objectName: "powerRow" + index
                    width: powerPanel.rowW
                    icon: modelData.icon
                    label: modelData.label
                    tint: modelData.red ? container.warningColor : container.textColor
                    on: modelData.act === "keyboard" && container.oskOpen
                    darkColor: container.baseColor
                    highlight: container.rowHoverColor
                    circleColor: container.buttonColor
                    dividerColor: container.lineColor
                    fontFamily: container.shellFont
                    divider: index < container.powerActions.length - 1
                    onClicked: {
                        powerPanel.expanded = false;
                        if (modelData.act === "poweroff" || modelData.act === "reboot")
                            container.ask(modelData.act);
                        else if (modelData.act === "keyboard")
                            container.toggleKeyboard();
                    }
                }
            }
        }
    }

    // ── bottom right: the user and the session (and the keyboard layout) ─
    // The same from the other corner: the pointer brings out a gear (the Settings app's
    // System page); a click on it opens two tiles: the users on top, under them your
    // sessions (the ones in use filled white; a click picks another) and the keyboard
    // layouts when there are several.
    readonly property var userRows: {
        var out = [];
        for (var i = 0; i < userCount; i++)
            out.push({ label: userTitle(i), user: i });
        return out;
    }
    readonly property bool severalLayouts: typeof keyboard !== "undefined" && !!keyboard.layouts && keyboard.layouts.length > 1
    readonly property string layoutName: severalLayouts && keyboard.layouts[keyboard.currentLayout]
                                         ? String(keyboard.layouts[keyboard.currentLayout].shortName).toUpperCase() : ""
    readonly property var sessionRows: {
        var out = [];
        for (var i = 0; i < sessionCount; i++)
            out.push({ label: sessionTitle(i), icon: "set-dock", session: i });
        if (severalLayouts)
            out.push({ label: "Keyboard: " + layoutName, icon: "bt-keyboard", session: -1 });
        return out;
    }
    CornerPanel {
        id: sessionPanel
        objectName: "sessionPanel"
        anchors.fill: parent
        z: 40
        rightCorner: true
        active: container.userRows.length > 0 || container.sessionRows.length > 0
        radius: container.panelRadius
        fillColor: container.baseColor
        // the corner block: a gear, the power button's mirror image
        blockW: 10 + 32 + 8
        blockH: container.barH
        readonly property real rowW: Math.min(260, 32 + 12 + container.labelsWidth(container.userRows.concat(container.sessionRows).map(function (r) { return r.label; })) + 16)
        fullW: rowW + container.padSides
        fullH: container.padTile + usersH + sessionsH + container.barH
        // the two tiles: 2 above the rows and 1 under them; more than 6 users scroll
        readonly property int usersShown: Math.min(6, container.userRows.length)
        readonly property int sessionsH: container.sessionRows.length > 0 ? container.sessionRows.length * container.rowH + 3 : 0
        // with the space between the tiles (the island's: 8)
        readonly property int usersH: usersShown > 0 ? usersShown * container.rowH + 3 + (sessionsH > 0 ? 8 : 0) : 0

        block: RingIcon {
            x: 10
            y: Math.round((container.barH - height) / 2)
            width: 32
            icon: "set-system"
            iconSize: 20
            iconColor: container.textColor
            offColor: "transparent"
            hoverColor: "transparent"
            down: sessionPanel.blockPressed
        }

        // the users, on a rounded tile of their own
        Rectangle {
            objectName: "userTile"
            visible: sessionPanel.usersShown > 0
            x: container.padFar
            y: container.padTile
            width: sessionPanel.fullW - container.padNear - container.padFar
            height: sessionPanel.usersShown * container.rowH + 3
            radius: 22
            color: container.tileColor
            antialiasing: true
        }

        Flickable {
            id: userList
            objectName: "userList"
            x: container.padFar + container.padRow
            y: container.padTop
            width: sessionPanel.rowW
            height: sessionPanel.usersShown * container.rowH
            contentHeight: container.userRows.length * container.rowH
            interactive: contentHeight > height
            clip: interactive
            boundsBehavior: Flickable.StopAtBounds
            // a long list opens with the user in use in view
            Connections {
                target: sessionPanel
                function onExpandedChanged() {
                    if (sessionPanel.expanded)
                        userList.contentY = Math.max(0, Math.min(container.userIndex * container.rowH,
                                                                 userList.contentHeight - userList.height));
                }
            }

            Column {
                Repeater {
                    model: container.userRows
                    MenuRow {
                        required property var modelData
                        required property int index
                        objectName: "userRow" + index
                        width: sessionPanel.rowW
                        icon: "user"
                        label: modelData.label
                        tint: container.textColor
                        on: modelData.user === container.userIndex
                        darkColor: container.baseColor
                        highlight: container.rowHoverColor
                        circleColor: container.buttonColor
                        dividerColor: container.lineColor
                        fontFamily: container.shellFont
                        divider: index < container.userRows.length - 1
                        onClicked: {
                            container.pickUser(modelData.user);
                            sessionPanel.expanded = false;
                            passwordField.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // the sessions' tile under it
        Rectangle {
            objectName: "sessionTile"
            visible: container.sessionRows.length > 0
            x: container.padFar
            y: container.padTile + sessionPanel.usersH
            width: sessionPanel.fullW - container.padNear - container.padFar
            height: sessionPanel.sessionsH
            radius: 22
            color: container.tileColor
            antialiasing: true
        }

        Column {
            x: container.padFar + container.padRow
            y: container.padTop + sessionPanel.usersH
            width: sessionPanel.rowW
            Repeater {
                model: container.sessionRows
                MenuRow {
                    required property var modelData
                    required property int index
                    objectName: "sessionRow" + index
                    width: sessionPanel.rowW
                    icon: modelData.icon
                    label: modelData.label
                    tint: container.textColor
                    on: modelData.session >= 0 && modelData.session === container.sessionIndex
                    darkColor: container.baseColor
                    highlight: container.rowHoverColor
                    circleColor: container.buttonColor
                    dividerColor: container.lineColor
                    fontFamily: container.shellFont
                    divider: index < container.sessionRows.length - 1
                    onClicked: {
                        if (modelData.session >= 0) {
                            container.sessionIndex = modelData.session;
                            sessionPanel.expanded = false;
                        } else {
                            keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length;
                        }
                        passwordField.forceActiveFocus();
                    }
                }
            }
        }
    }

    // an open panel: a click anywhere else closes it (like the shell's popups)
    readonly property bool panelOpen: powerPanel.expanded || sessionPanel.expanded
    function closePanels() {
        powerPanel.expanded = false;
        sessionPanel.expanded = false;
        passwordField.forceActiveFocus();
    }
    MouseArea {
        anchors.fill: parent
        z: 39
        enabled: container.panelOpen
        onClicked: container.closePanels()
    }

    // ── "Shut down?" / "Restart?" ────────────────────────────────────────
    // Drawn like the shell's lock screen's (LockView.qml: askCard) and its power menu's
    // question (PowerConfirm.qml): a black sheet that grows down out of the middle of the
    // top edge, with concave ears where it meets the edge, the shell's sheet timing (out
    // fast with a soft landing; back into the edge like a panel) and its content fading
    // in once it is most of the way out. The title, a line, Cancel and the white button.
    // The clock steps aside while it is out. No dimming: a click anywhere else says no.
    readonly property var askKinds: ({
        reboot: { title: "Restart?", text: "The computer will restart now.", button: "Restart" },
        poweroff: { title: "Shut down?", text: "The computer will turn off now.", button: "Shut down" }
    })
    property string asking: ""              // "reboot" / "poweroff" while its sheet is out
    property string askShown: "poweroff"    // what the sheet says; kept while it goes back in
    readonly property var askKind: askKinds[askShown] || askKinds.poweroff
    function ask(what) {
        if (askKinds[what] === undefined || isLoggingIn)
            return;
        closePanels();
        askShown = what;
        asking = what;
        container.forceActiveFocus();       // Esc / Enter come here, not to the password
    }
    function cancelAsk() {
        asking = "";
        passwordField.forceActiveFocus();
    }
    function confirmAsk() {
        var what = asking;
        asking = "";
        if (what === "poweroff")
            sddm.powerOff();
        else if (what === "reboot")
            sddm.reboot();
    }

    Item {
        id: askCard
        objectName: "askCard"
        readonly property bool open: container.asking !== ""
        anchors.fill: parent
        z: 200
        visible: shown

        // 0 = in the edge, 1 = out
        property real p: 0
        onOpenChanged: {
            askAnim.stop();
            askAnim.to = open ? 1 : 0;
            // the shell's sheet (out: 300 ms, 90 % there in a third of it) and panel (in: 250 ms)
            askAnim.duration = open ? 300 : 250;
            askAnim.easing.bezierCurve = open ? [0.15, 1, 0.3, 1, 1, 1] : [0.4, 0, 0.2, 1, 1, 1];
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
            W: askCard.width, H: askCard.height, F: 0, B: 0,
            x: askCard.fx, y: 0, w: askCard.fw, h: askCard.fh,
            top: true, bottom: false, left: false, right: false,
            rb: container.panelRadius, re: container.panelRadius
        })

        // a click outside the sheet says no
        MouseArea {
            anchors.fill: parent
            enabled: askCard.open
            onPressed: container.cancelAsk()
        }

        Shape {
            anchors.fill: parent
            visible: askCard.sheetPath.length > 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: container.baseColor
                PathSvg { path: askCard.sheetPath }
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

            // while it grows or shrinks: cut off at the sheet's rounded shape
            ShapeMask {
                id: askMask
                width: askBox.width
                height: askBox.height
                active: askCard.shown && askCard.p !== 1
                path: askCard.sheetPath
                originX: Math.round((askCard.width - askCard.openW) / 2)
            }

            Item {
                id: askBox
                layer.enabled: askMask.active
                layer.effect: askMask.effect
                // the tile's 12 (10 above it), and 14 to what is on it
                readonly property int pad: 26
                readonly property int padTop: 24
                x: Math.round((askCard.width - askCard.openW) / 2) - askClip.x
                width: 384
                height: padTop + askColumn.height + pad

                // swallow clicks so they do not reach the backdrop
                MouseArea {
                    anchors.fill: parent
                }

                // the tile behind it all: the same air on its left, right and bottom, a little less above it
                Rectangle {
                    x: 12
                    y: 10
                    width: askBox.width - 2 * x
                    height: askBox.height - y - 12
                    radius: 22
                    color: container.tileColor
                    antialiasing: true
                }

                Column {
                    id: askColumn
                    x: askBox.pad
                    y: askBox.padTop
                    width: askBox.width - 2 * askBox.pad
                    spacing: 10

                    // only the title on top, like the shell's (no icon)
                    Text {
                        width: parent.width
                        height: 30
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: container.askKind.title
                        color: container.textColor
                        font.family: container.shellFont
                        font.pixelSize: 24
                        font.weight: Font.Medium
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: container.askKind.text
                        wrapMode: Text.Wrap
                        color: "#8c8c8c"                // the shell's secondary text
                        font.family: container.shellFont
                        font.pixelSize: 17
                    }
                    Item {
                        width: 1
                        height: 8
                    }
                    Row {
                        width: parent.width
                        spacing: 10

                        Repeater {
                            model: [false, true]          // Cancel, then Restart / Shut down

                            Rectangle {
                                id: askButton
                                required property bool modelData
                                readonly property bool primary: modelData
                                objectName: primary ? "askConfirm" : "askCancel"
                                width: (parent.width - parent.spacing) / 2
                                height: 38
                                radius: 14
                                // the shell's frame colours: a white button, a dark one
                                color: primary ? container.textColor : (askArea.containsMouse ? container.buttonHoverColor : container.buttonColor)
                                scale: askArea.pressed ? 0.97 : 1
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on scale { NumberAnimation { duration: 110 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: askButton.primary ? container.askKind.button : "Cancel"
                                    color: askButton.primary ? container.baseColor : container.textColor
                                    font.family: container.shellFont
                                    font.pixelSize: 17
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
                                            container.confirmAsk();
                                        else
                                            container.cancelAsk();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // "Shut down?" / "Restart?": Esc says no, Enter goes ahead, other keys do nothing;
    // else any key while nothing has the focus goes to the password field
    Keys.onPressed: function (event) {
        if (container.asking !== "") {
            if (event.key === Qt.Key_Escape)
                container.cancelAsk();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                container.confirmAsk();
            event.accepted = true;
            return;
        }
        if (!passwordField.activeFocus) {
            passwordField.forceActiveFocus();
            if (event.key !== Qt.Key_Escape)
                container.fieldShown = true;
            if (event.text.length > 0 && event.text.charCodeAt(0) >= 32) {
                passwordField.insert(passwordField.cursorPosition, event.text);
                event.accepted = true;
            }
        }
    }

    // ── the login screen fades in from black (after booting and after you log
    // out) and back to black once the password was right. A Rectangle takes no
    // clicks or keys, so it never gets in the way.
    Rectangle {
        id: curtain
        anchors.fill: parent
        z: 1000
        color: "black"
        opacity: 1
        visible: opacity > 0

        NumberAnimation {
            id: curtainIn
            target: curtain
            property: "opacity"
            to: 0
            duration: 800
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: curtainOut
            target: curtain
            property: "opacity"
            to: 1
            // quick, and fastest at the start: SDDM switches to your session very
            // soon, and a fade cut off halfway would leave a grey moment
            duration: 140
            easing.type: Easing.OutCubic
        }
        // a moment after the first frame, so none of the fade is missed
        Timer {
            interval: 150
            running: true
            onTriggered: curtainIn.start()
        }
    }
}
