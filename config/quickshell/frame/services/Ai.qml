pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import "../components/search.js" as Search

// ═══════════════════════════════════════════════════════════════════════════
//  Ai.qml - the AI chat in the island (SUPER + A): what is open, what was said,
//  what it is doing. modules/AiChat.qml draws it, scripts/ai.py does the work: it
//  talks to Claude through Anthropic's API, with your own API key (the Settings app's
//  AI page; kept in ~/.config/frameshell/anthropic-key).
//
//  mode    "normal"    it answers questions, and can search the web
//          "control"   it can also see this screen and use the mouse and the keyboard
//
//  face    what the island shows:
//          ""          nothing
//          "chat"      the chat: it has the keyboard
//          "pill"      it is using the mouse and the keyboard: one line with what it does and
//                      a Stop button - everything else on the screen is free
//          "result"    it is done: a short answer, for a moment (a click opens the chat)
//
//  SUPER + A: opens the chat, closes it - and while it works in Control mode, stops it.
//  By hand:  qs -c frame ipc call ai toggle | open | close | stop
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    readonly property bool enabled: !Store.aiDisabled

    property string mode: "normal"
    property string face: ""
    readonly property bool open: face === "chat"
    property string screenName: ""

    property bool hasKey: false
    property bool keyKnown: false           // ai.py has said whether there is one
    property bool keyChecking: false
    property string keyNote: ""             // what went wrong with a new one

    property bool busy: false               // a question is being worked on
    property bool controlling: false        // ... in Control mode
    property string status: ""              // what it is doing now, in words
    property var question: null             // it waits for your answer: { kind, text, detail, warning }
    property string result: ""              // face "result": the short answer

    // what was said: { role: "user" | "ai" | "error", text, steps (a line each), sources (JSON), info }
    readonly property ListModel messages: ListModel {}
    property int current: -1                // the answer being written: its place in `messages`
    signal said                             // something new at the end

    readonly property string logPath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/frameshell/ai.log"

    // the chat has the keyboard: what you dictate goes into it (services/Speech.qml), and
    // hyprland.lua closes it when another shortcut is used (frameshell_ai)
    onOpenChanged: {
        Ui.aiOpen = open;
        if (Hyprland.usingLua)
            Hyprland.dispatch("(frameshell_ai or function() return function() end end)(" + open + ")");
    }

    onEnabledChanged: {
        if (!enabled) {
            stop();
            face = "";
            helper.running = false;
        }
    }

    // ── opening and closing ───────────────────────────────────────────────
    function show() {
        if (!enabled)
            return;
        Ui.closePopups();
        const names = Quickshell.screens.map(s => s.name);
        const fm = Hyprland.focusedMonitor;
        if (face === "" || names.indexOf(screenName) < 0)
            screenName = fm && names.indexOf(fm.name) >= 0 ? fm.name : (names.length ? names[0] : "");
        helper.running = true;
        resultTimer.stop();
        face = "chat";
    }

    function hide() {
        if (face !== "chat")
            return;
        // closing it is a no to what it asks
        if (question)
            answer(false, "");
        if (Speech.toChat)
            Speech.cancel();
        // (the no above lets it go on: then it takes the island itself)
        face = "";
    }

    // SUPER + A
    function toggle() {
        if (busy && controlling) {
            stop();
            show();
        } else if (open) {
            hide();
        } else {
            show();
        }
    }

    function setMode(m) {
        if (!busy)
            mode = m;
    }

    // ── talking to it ─────────────────────────────────────────────────────
    property int asked: 0                   // the number of the question; events of older ones don't count

    function ask(text) {
        text = text.trim();
        if (text === "" || busy || !hasKey)
            return false;
        asked++;
        messages.append(entry("user", text));
        messages.append(entry("ai", ""));
        current = messages.count - 1;
        busy = true;
        controlling = mode === "control";
        status = "Thinking";
        send({
            "do": "ask",
            id: asked,
            text: text,
            mode: mode,
            screen: screenName,
            model: Store.aiModel,
            web: Store.aiWebSearch,
            steps: Store.aiSteps
        });
        said();
        return true;
    }

    function entry(role, text) {
        return {
            role: role,
            text: text,
            steps: "",
            sources: "",
            info: ""
        };
    }

    // nothing more is clicked or typed from here on (ai.py lets go of every key and button)
    function stop() {
        if (!busy)
            return;
        send({
            "do": "stop"
        });
        finish("Stopped");
    }

    function answer(yes, text) {
        if (!question)
            return;
        question = null;
        send({
            "do": "answer",
            yes: yes,
            text: text
        });
    }

    function newChat() {
        stop();
        messages.clear();
        current = -1;
        send({
            "do": "new"
        });
    }

    // a new API key (checked with Anthropic first), or "" to forget the one there is
    function setKey(key) {
        keyNote = "";
        keyChecking = true;
        send({
            "do": "key",
            key: key
        });
    }

    // the pill has taken the chat's place and the windows have the keyboard back (modules/AiChat.qml)
    function outOfTheWay() {
        send({
            "do": "clear"
        });
    }

    // ── what scripts/ai.py says ───────────────────────────────────────────
    function heard(line) {
        let e = null;
        try {
            e = JSON.parse(line);
        } catch (err) {
            return;
        }
        if (e.ev === "ready") {
            hasKey = e.key;
            keyKnown = true;
            return;
        }
        if (e.ev === "key") {
            hasKey = e.have;
            keyNote = e.text;
            keyChecking = false;
            return;
        }
        if (e.id !== asked || !busy)
            return;
        const at = current;
        const now = at >= 0 && at < messages.count ? messages.get(at) : null;
        if (!now)
            return;
        if (e.ev === "delta") {
            messages.setProperty(at, "text", now.text + e.text);
            said();
        } else if (e.ev === "again") {
            messages.setProperty(at, "text", e.text);
        } else if (e.ev === "note") {
            // it was no answer but a word on what it does next: "step" puts it into the list
            messages.setProperty(at, "text", "");
        } else if (e.ev === "status") {
            status = e.text;
        } else if (e.ev === "step") {
            messages.setProperty(at, "steps", (now.steps === "" ? "" : now.steps + "\n") + e.text);
            said();
        } else if (e.ev === "sources") {
            messages.setProperty(at, "sources", JSON.stringify(e.list));
            said();
        } else if (e.ev === "acting") {
            if (e.on)
                face = "pill";
        } else if (e.ev === "ask") {
            question = {
                kind: e.kind,
                text: e.text,
                detail: e.detail,
                warning: e.warning
            };
            show();
            said();
        } else if (e.ev === "open") {
            send({
                "do": "opened",
                name: startApp(e.name)
            });
        } else if (e.ev === "error") {
            messages.append(entry("error", e.text));
            failed = true;
            said();
        } else if (e.ev === "done") {
            const parts = [];
            if (e.steps > 0)
                parts.push(e.steps === 1 ? "1 step" : e.steps + " steps");
            if (e.steps > 0 && e.cost > 0)
                parts.push(e.cost < 0.01 ? "less than $0.01" : "about $" + e.cost.toFixed(2));
            finish(parts.join(" · "));
        }
    }

    property bool failed: false             // the question ended with an error

    function finish(info) {
        const at = current;
        const was = face;
        const last = at >= 0 && at < messages.count ? messages.get(at) : null;
        const text = last ? last.text : "";
        if (last) {
            if (info !== "")
                messages.setProperty(at, "info", info);
            // nothing was said and nothing done: no empty answer in the chat
            if (text === "" && last.steps === "" && info === "")
                messages.remove(at);
        }
        current = -1;
        busy = false;
        controlling = false;
        question = null;
        status = "";
        const bad = failed;
        failed = false;
        if (was === "pill") {
            // done with the mouse and keyboard: a short answer shows for a moment, a long one
            // (or what went wrong) in the chat
            if (bad || info === "Stopped" || text.length > 260 || text.indexOf("\n") >= 0) {
                show();
            } else {
                result = text === "" ? "Done" : text;
                face = "result";
                resultTimer.interval = 3500 + 45 * result.length;
                resultTimer.restart();
            }
        }
        said();
    }

    Timer {
        id: resultTimer
        onTriggered: {
            if (root.face === "result")
                root.face = "";
        }
    }
    // the pointer is on the short answer: it stays
    function holdResult(on) {
        if (face !== "result")
            return;
        if (on)
            resultTimer.stop();
        else
            resultTimer.restart();
    }

    // an app by its name, found and started as in the launcher: its name, "" when there is none
    function startApp(name) {
        const apps = [];
        const list = DesktopEntries.applications.values;
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e.noDisplay)
                apps.push({
                    id: e.id,
                    name: e.name,
                    generic: e.genericName,
                    keywords: e.keywords ? e.keywords.join(";") : "",
                    comment: e.comment,
                    exec: e.execString,
                    entry: e
                });
        }
        const found = Search.rank(apps, name, {})[0];
        if (!found)
            return "";
        const e = found.entry;
        if (e.runInTerminal)
            Quickshell.execDetached([Config.terminal, "-e"].concat(Array.from(e.command)));
        else
            e.execute();
        return found.name;
    }

    // ── scripts/ai.py, running from the first time the chat opens ──────────
    property var queue: []
    function send(order) {
        const line = JSON.stringify(order) + "\n";
        if (helper.running && ready) {
            helper.write(line);
        } else {
            queue = queue.concat([line]);
            helper.running = true;
        }
    }
    property bool ready: false

    Process {
        id: helper
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("scripts/ai.py"), "--log", root.logPath]
        stdout: SplitParser {
            onRead: line => root.heard(line)
        }
        onStarted: {
            root.ready = true;
            const q = root.queue;
            root.queue = [];
            for (const line of q)
                helper.write(line);
        }
        onExited: (code, status) => {
            root.ready = false;
            root.keyChecking = false;
            if (root.busy) {
                root.messages.append(root.entry("error", "The AI helper stopped – see ai.log"));
                root.failed = true;
                root.finish("");
            }
        }
    }

    // the Settings app's AI page: is there a key?
    function wake() {
        if (enabled)
            helper.running = true;
    }

    // ── keys and commands ─────────────────────────────────────────────────
    // hyprland.lua: SUPER + A sends "custom>>frameshell-ai toggle", another shortcut "... close"
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "custom")
                return;
            if (event.data === "frameshell-ai toggle")
                root.toggle();
            else if (event.data === "frameshell-ai close")
                root.hide();
        }
    }

    IpcHandler {
        target: "ai"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }

        function stop(): void {
            root.stop();
        }
    }
}
