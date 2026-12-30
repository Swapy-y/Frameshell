pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  Clipboard.qml - the clipboard history shown by the Clipboard panel (left
//  edge). The history is kept by cliphist; scripts/clipboard.sh reads it,
//  copies an entry back and deletes entries.
//
//  entries: newest first, each { id, kind: "text", text } or
//           { id, kind: "image", path, w, h }
//           and `key`: cliphist gives an entry a new id when it is copied again,
//           its key stays the same (so the panel knows it is the same one)
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    property var entries: []
    property bool loaded: false

    readonly property string script: Quickshell.shellPath("scripts/clipboard.sh")

    // read the history again (when it changes, below; the panel also does it when it opens)
    function refresh() {
        if (lister.running)
            _again = true;
        else
            lister.running = true;
    }

    // put an entry on the clipboard again. It is at the top at once; cliphist stores it
    // there a moment later, under a new id: until then it is in _pending
    function copy(entry) {
        const e = entries.find(x => x.key === entry.key);
        if (!e)
            return;
        const at = _pending.findIndex(p => p.entry.key === e.key);
        if (at < 0) {
            _pending.push({
                entry: e,
                since: Date.now(),
                again: false,
                removed: false
            });
            _put(e);
        } else if (at < _pending.length - 1) {
            // copied, then another one, then this one again: its id may be an old one by
            // now, so it is copied when the history has been read
            const p = _pending.splice(at, 1)[0];
            p.again = true;
            _pending.push(p);
        }
        if (entries[0] !== e)
            entries = [e].concat(entries.filter(x => x !== e));
    }

    function _put(entry) {
        let type = "";
        if (entry.kind === "image") {
            const ext = entry.path.slice(entry.path.lastIndexOf(".") + 1);
            type = "image/" + ext;
        }
        _run(["bash", script, "copy", entry.id].concat(type.length > 0 ? [type] : []));
    }

    function remove(entry) {
        const p = _pending.find(p => p.entry.key === entry.key);
        if (p)
            p.removed = true;           // (under its new id too, once it has one)
        entries = entries.filter(e => e.key !== entry.key);
        _run(["bash", script, "delete", entry.id]);
    }

    property bool _again: false

    // copied from the panel, not seen in cliphist's history yet; the last one clicked is last
    property var _pending: []
    property var _keys: ({})            // id -> key, of the entries that got a new id

    // the history as just read (`out`), with the keys, and with what was copied a moment
    // ago at the top even if cliphist has not stored it yet
    function _settled(out) {
        const now = Date.now();
        for (const x of out)
            x.key = _keys[x.id] ?? x.id;
        let waiting = [];
        for (const p of _pending) {
            const e = p.entry;
            const stored = out.find(x => x.kind === e.kind && Number(x.id) > Number(e.id) && (e.kind === "image" ? x.w === e.w && x.h === e.h : x.text === e.text) && !entries.some(o => o.id === x.id));
            if (stored) {
                waiting = [];           // the ones before it were replaced before they were stored
                stored.key = e.key;
                if (p.removed) {
                    out = out.filter(x => x !== stored);
                    _run(["bash", script, "delete", stored.id]);
                    continue;
                }
                if (!p.again)
                    continue;
                p.entry = stored;
            }
            if (p.again && !p.removed && out.some(x => x.id === p.entry.id)) {
                p.again = false;
                p.since = now;
                _put(p.entry);
            }
            // (never stored: after a while the list shows what the history really is)
            if (now - p.since < 3000)
                waiting.push(p);
        }
        for (const p of waiting) {
            out = out.filter(x => x.id !== p.entry.id);
            if (!p.removed)
                out.unshift(p.entry);
        }
        _pending = waiting;
        if (waiting.length > 0)
            settle.restart();
        const keys = {};
        for (const x of out) {
            if (x.key !== x.id)
                keys[x.id] = x.key;
        }
        _keys = keys;
        return out;
    }

    // read it once at the start too, so the panel already has its right size the
    // first time it opens (instead of growing while it opens)
    Component.onCompleted: refresh()

    // detached: wl-copy keeps running in the background to serve the clipboard
    function _run(cmd) {
        Quickshell.execDetached(cmd);
        settle.restart();
    }

    // the history changes a moment later (cliphist stores the copy): read it again
    Timer {
        id: settle
        interval: 400
        onTriggered: root.refresh()
    }

    // Something was copied (cliphist wrote its file): read the history right away, so it is
    // there already when the panel opens. The file is only watched, never read here (it is big)
    FileView {
        path: {
            const own = Quickshell.env("CLIPHIST_DB_PATH");
            return own ? own : (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/cliphist/db";
        }
        preload: false
        printErrors: false
        watchChanges: true
        onFileChanged: changed.restart()
    }
    Timer {
        id: changed
        interval: 50                    // one copy is several writes
        onTriggered: root.refresh()
    }

    Process {
        id: lister
        command: ["bash", root.script, "list", String(Config.clipboardMaxItems)]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i].length === 0)
                        continue;
                    try {
                        const e = JSON.parse(lines[i]);
                        if (e.kind === "text") {
                            // trim, and skip entries that are only spaces
                            e.text = e.text.replace(/\t/g, "    ").replace(/^\s+|\s+$/g, "");
                            if (e.text.length === 0)
                                continue;
                        }
                        out.push(e);
                    } catch (err) {
                    }
                }
                out = root._settled(out);
                // only when something changed: a new list rebuilds the panel's
                // entries, and that made its content move while it was opening
                if (JSON.stringify(out) !== JSON.stringify(root.entries))
                    root.entries = out;
                root.loaded = true;
            }
        }
        onExited: {
            if (root._again) {
                root._again = false;
                running = true;
            }
        }
    }
}
