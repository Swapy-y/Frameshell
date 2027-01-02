pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  Speech.qml - speech to text. Hold SUPER + Backspace and talk; let go and what
//  you said is typed into the window you are in, and copied to the clipboard.
//
//  hyprland.lua tells the shell when the keys go down and up (events on Hyprland's
//  socket, modules/SpeechOverlay.qml passes them on), with where the focused window
//  is - only a window you can see on the screen counts. While you talk the island
//  grows and shows your voice (modules/Island.qml, components/SpeechWave.qml).
//  Over a window that covers the whole screen (the island is hidden then) a
//  capsule at the top shows it (components/SpeechCapsule.qml).
//  The first words you say take its place and go on as you speak (Store.speechLive),
//  the last ones still changing. With the AI chat open (SUPER + A) they go into its text field instead of
//  a window - by the same keys, or the chat's microphone button (`toChat`).
//  Esc while it listens or works it out cancels it: nothing is typed (hyprland.lua
//  binds Esc only for that long - `busy`, handed to it below).
//
//  The words come from OpenAI's Whisper, an open-source speech model, run on this
//  computer by whisper.cpp (scripts/speech.py records, turns it into text and types
//  it; scripts/speech-model.sh downloads the model). Nothing leaves the computer.
//  Which model and language: Config.qml, "Speech to text".
//
//  phase   "idle"       nothing to show
//          "listening"  the keys are held: recording
//          "working"    let go: turning it into text (and typing it)
//          "message"    something went wrong, or the text only went to the
//                       clipboard: `message` says what, for a moment
//
//  The Settings app's Speech to text page ("Disable speech to text",
//  Store.speechDisabled) switches it off: the keys do nothing, nothing runs.
//  By hand:  qs -c frame ipc call speech toggle   (press once to talk, again to stop)
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    readonly property bool enabled: !Store.speechDisabled
    property string phase: "idle"
    property string message: ""

    // where you talk to: the screen, and on it the focused window as {x, y, w, h} (layout
    // pixels from the screen's top-left corner, the border not included) - null when no
    // window has the focus (the text only goes to the clipboard then)
    property string screenName: ""
    property var target: null
    // that window covers the whole screen (fullscreen: the island is hidden there) - or
    // the shell itself is faded out there (Ui.coveredScreens)
    property bool fullscreen: false
    readonly property bool islandCovered: fullscreen || Ui.coveredScreens.indexOf(screenName) >= 0

    // it goes into the AI chat (modules/AiChat.qml): `chatText` hands the text over
    property bool toChat: false
    signal chatText(string text)

    // the words so far, while you talk: the ones that stay, and the last ones that may still change
    property string words: ""
    property string wordsMaybe: ""

    // listening or working it out
    readonly property bool dimmed: phase === "listening" || phase === "working"

    // how loud the microphone is now, 0..1, 25 times a second while listening (the waveform)
    signal level(real value)

    readonly property string modelPath: Config.speechModelDir + "/ggml-" + Config.speechModel + ".bin"
    readonly property string logPath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/frameshell/speech.log"

    property bool keysUp: true          // SUPER is up again: typing can't set off a shortcut
    property string pending: ""         // the text, waiting for that
    property real pressedAt: 0
    property real heldFor: 0            // ms the keys were held

    // ── what hyprland.lua says (modules/SpeechOverlay.qml) ─────────────────
    // SUPER + Backspace went down: record
    function press(screen, box, full) {
        if (!enabled || phase === "listening" || phase === "working")
            return;
        say.stop();
        screenName = screen;
        target = box;
        toChat = Ui.aiOpen;
        words = wordsMaybe = "";
        fullscreen = full === true && box !== null;
        keysUp = false;
        pending = "";
        pressedAt = Date.now();
        heldFor = 0;
        send(Store.speechLive ? "start live" : "start");
        phase = "listening";
        startWatch.restart();
    }

    // Backspace went up: stop recording, turn it into text
    function stop() {
        if (phase !== "listening")
            return;
        heldFor = Date.now() - pressedAt;
        send("stop");
        phase = "working";
    }

    // SUPER went up (or both, the other way round): the same, and the text may be typed now
    function release() {
        keysUp = true;
        stop();
        if (pending !== "")
            put();
    }

    // the focused window changed while you talk: follow it
    function follow(screen, box, full) {
        if (!dimmed)
            return;
        screenName = screen;
        target = box;
        fullscreen = full === true && box !== null;
    }

    // forget it all: Esc (hyprland.lua), switched off while talking ...
    function cancel() {
        if (phase === "idle")
            return;
        send("cancel");
        pending = "";
        keysUp = true;
        say.stop();
        startWatch.stop();
        phase = "idle";
    }

    // ── what scripts/speech.py says ───────────────────────────────────────
    function heard(line) {
        const sp = line.indexOf(" ");
        const what = sp < 0 ? line : line.slice(0, sp);
        const rest = sp < 0 ? "" : line.slice(sp + 1);
        if (what !== "level")
            startWatch.stop();
        if (what === "level") {
            if (phase === "listening")
                level(Math.max(0, Math.min(1, parseFloat(rest) || 0)));
        } else if (what === "partial") {
            if (phase !== "listening")
                return;
            try {
                const now = JSON.parse(rest);
                words = now.sure;
                wordsMaybe = now.maybe;
            } catch (e) {}
        } else if (what === "working") {
            // the longest recording (Config.speechMaxSeconds) ended it
            if (phase === "listening")
                phase = "working";
        } else if (what === "text") {
            let text = "";
            try {
                text = JSON.parse(rest);
            } catch (e) {}
            gotText(typeof text === "string" ? text : "");
        } else if (what === "typed") {
            if (phase !== "working")
                return;
            if (rest === "clipboard")
                tell("Copied – paste it with Ctrl + V", 1200);
            else if (rest === "failed")
                tell("Couldn’t type the text");
            else
                phase = "idle";
        } else if (what === "error") {
            if (phase !== "listening" && phase !== "working")
                return;
            pending = "";
            tell({
                "model": "Speech model missing – run install.sh",
                "engine": "whisper.cpp isn’t installed",
                "mic": "No microphone found",
                "silent": "The microphone is muted",
                "failed": "Couldn’t turn that into text"
            }[rest] || "Speech to text didn’t work");
        }
    }

    function gotText(text) {
        if (phase !== "working" && phase !== "listening")
            return;                                     // canceled meanwhile
        phase = "working";
        if (toChat && text !== "") {
            phase = "idle";
            chatText(text);
            return;
        }
        if (text === "") {
            // a quick tap: nothing to say; else nothing was heard
            if (heldFor > 0 && heldFor < 450)
                phase = "idle";
            else
                tell("Didn’t catch that", 1200);
            return;
        }
        pending = text;
        if (keysUp)
            put();
        else
            keysWait.restart();
    }

    // the text to the window and the clipboard (with none focused, only to the clipboard)
    function put() {
        keysWait.stop();
        const text = pending;
        pending = "";
        if (text !== "")
            send((target ? "type " : "copy ") + JSON.stringify(text));
    }

    // (ms: how long it stays)
    function tell(text, ms) {
        message = text;
        say.interval = ms || 2600;
        phase = "message";
        say.restart();
    }

    // scripts/speech.py never answered the press (python3 missing, ...)
    Timer {
        id: startWatch
        interval: 5000
        onTriggered: {
            if (root.phase === "listening" || root.phase === "working") {
                root.send("cancel");
                root.pending = "";
                root.tell("Speech to text didn’t start – see speech.log");
            }
        }
    }

    // SUPER not reported up in time (a missed key event): type it anyway
    Timer {
        id: keysWait
        interval: 1500
        onTriggered: {
            root.keysUp = true;
            if (root.pending !== "")
                root.put();
        }
    }

    // a message goes again (`tell` says when)
    Timer {
        id: say
        interval: 2600
        onTriggered: {
            if (root.phase === "message")
                root.phase = "idle";
        }
    }

    // hyprland.lua binds Esc (cancel) only while it listens or works it out
    readonly property bool busy: phase === "listening" || phase === "working"
    function tellHyprland() {
        if (Hyprland.usingLua)
            Hyprland.dispatch('(frameshell_speech or function() return function() end end)("' + (busy ? "busy" : "idle") + '")');
    }
    onBusyChanged: tellHyprland()

    onEnabledChanged: {
        if (enabled) {
            helper.running = true;
        } else {
            cancel();
            helper.running = false;
        }
    }

    // ── scripts/speech.py, running while speech to text is on ─────────────
    property var queue: []
    function send(cmd) {
        if (helper.running) {
            helper.write(cmd + "\n");
        } else {
            queue = queue.concat([cmd]);
            helper.running = true;
        }
    }

    Process {
        id: helper
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("scripts/speech.py"), "--model", root.modelPath, "--language", Config.speechLanguage || "en", "--idle", String(Math.max(0, Config.speechKeepLoaded)), "--max-seconds", String(Math.max(5, Config.speechMaxSeconds)), "--log", root.logPath].concat(Config.speechSpace ? ["--space"] : [])
        stdout: SplitParser {
            onRead: line => root.heard(line.trim())
        }
        onStarted: {
            const q = root.queue;
            root.queue = [];
            for (const cmd of q)
                helper.write(cmd + "\n");
        }
        onExited: (code, status) => {
            // it ended by itself (python3 missing, a crash): say so if you were talking;
            // the next press starts it again
            if (root.phase === "listening" || root.phase === "working")
                root.tell("Speech to text stopped – see speech.log");
        }
    }

    // ready before the first press (it starts in a moment, the model loads only when you talk)
    Component.onCompleted: {
        if (enabled)
            helper.running = true;
        tellHyprland();         // (a reload in the middle of it: Esc is free again)
    }
}
