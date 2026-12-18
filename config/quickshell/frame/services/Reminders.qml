pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  Reminders.qml - the calendar's reminders (modules/CalendarPanel.qml).
//
//  A reminder belongs to a day and has a title, a time, a colour (Apple's
//  calendar colours: the dot under its day) and can repeat every month on the
//  same day (on the 29th / 30th / 31st: on the last day of a shorter month).
//
//  Notifications (notify-send, so the shell's own notification card shows them):
//    - at its time, on its day. A time that passed while the shell was not
//      running (asleep, restarting) is sent as soon as it is back, the same day.
//    - when a session starts (logging in, starting the computer): every reminder
//      of that day, also the ones still to come (those again at their time).
//      A new session is a new Hyprland (HYPRLAND_INSTANCE_SIGNATURE): reloading
//      the shell is not one.
//  A reminder added or moved to a time already past today is not sent for today.
//
//  Saved in ~/.local/state/quickshell/by-shell/<id>/reminders.json
// ═══════════════════════════════════════════════════════════════════════════
Singleton {
    id: root

    // Apple's calendar colours (dark mode)
    readonly property var palette: [
        { key: "red", value: "#ff453a" },
        { key: "orange", value: "#ff9f0a" },
        { key: "yellow", value: "#ffd60a" },
        { key: "green", value: "#30d158" },
        { key: "blue", value: "#0a84ff" },
        { key: "purple", value: "#bf5af2" },
        { key: "brown", value: "#ac8e68" }
    ]
    readonly property string defaultColor: "blue"
    readonly property int defaultTime: 9 * 60          // 9:00

    function colorOf(key) {
        for (let i = 0; i < palette.length; i++) {
            if (palette[i].key === key)
                return palette[i].value;
        }
        return palette[4].value;
    }

    // { id, date: "yyyy-MM-dd" (its first day), time: minutes after midnight, title, color, monthly }
    property var items: []
    // id -> the day ("yyyy-MM-dd") it was last sent for
    property var fired: ({})
    // the session that already had its start-up notifications
    property string session: ""
    property bool loaded: false
    // false until the start-up notifications are out (nothing is sent before)
    property bool ready: false

    // ── days ──────────────────────────────────────────────────────────────
    function pad(n) {
        return String(n).padStart(2, "0");
    }
    function dayKey(d) {
        return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate());
    }
    function dayOf(key) {
        const p = key.split("-");
        return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
    }
    function minutesOf(d) {
        return d.getHours() * 60 + d.getMinutes();
    }

    // 9:00 AM, or 09:00 with the 24-hour clock (Config.clock24h)
    function timeText(minutes) {
        const h = Math.floor(minutes / 60);
        const m = pad(minutes % 60);
        if (Config.clock24h)
            return pad(h) + ":" + m;
        return (h % 12 === 0 ? 12 : h % 12) + ":" + m + (h < 12 ? " AM" : " PM");
    }

    // 1st, 2nd, 3rd, 4th ... 21st, 22nd ...
    function ordinal(n) {
        const s = (n % 100 >= 11 && n % 100 <= 13) ? "th" : (["th", "st", "nd", "rd"][n % 10] || "th");
        return n + s;
    }

    // does reminder `r` happen on day `d`?
    function occursOn(r, d) {
        const key = dayKey(d);
        if (key < r.date)
            return false;                  // before its first day
        if (!r.monthly)
            return key === r.date;
        // every month on its day - on the last day of a month too short for it
        const day = dayOf(r.date).getDate();
        const last = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
        return d.getDate() === Math.min(day, last);
    }

    // the reminders of day `d`, by time
    function forDay(d) {
        return items.filter(r => occursOn(r, d)).sort((a, b) => a.time - b.time || a.title.localeCompare(b.title));
    }

    // the colours of the dots under day `d`: one per colour, at most 3, in the order of the day
    function dotsOn(d) {
        const list = forDay(d);
        const out = [];
        for (let i = 0; i < list.length && out.length < 3; i++) {
            const c = colorOf(list[i].color);
            if (out.indexOf(c) < 0)
                out.push(c);
        }
        return out;
    }

    // ── changes ───────────────────────────────────────────────────────────
    function add(date, title, time, color, monthly) {
        const r = {
            id: Date.now().toString(36) + Math.random().toString(36).slice(2, 6),
            date: dayKey(date),
            time: time,
            title: title,
            color: color,
            monthly: monthly
        };
        items = items.concat([r]);
        _settle(r);
        _save();
    }

    function update(id, title, time, color, monthly) {
        let changed = null;
        items = items.map(r => {
            if (r.id !== id)
                return r;
            changed = Object.assign({}, r, {
                title: title,
                time: time,
                color: color,
                monthly: monthly
            });
            return changed;
        });
        if (changed)
            _settle(changed);
        _save();
    }

    function remove(id) {
        items = items.filter(r => r.id !== id);
        const f = Object.assign({}, fired);
        delete f[id];
        fired = f;
        _save();
    }

    // after a change: if it is today and its time has passed, it counts as sent for today
    // (no notification for a time already gone); a time still to come today is sent
    function _settle(r) {
        const now = new Date();
        const today = dayKey(now);
        const f = Object.assign({}, fired);
        if (occursOn(r, now) && r.time <= minutesOf(now))
            f[r.id] = today;
        else if (f[r.id] === today)
            delete f[r.id];
        fired = f;
        check();
    }

    // ── notifications ─────────────────────────────────────────────────────
    function _notify(r, body) {
        Quickshell.execDetached(["notify-send", "-a", "Calendar", "-i", "x-office-calendar", r.title, body]);
    }

    // send what is due now (every minute, Clock)
    function check() {
        if (!ready)
            return;
        const now = new Date();
        const today = dayKey(now);
        const mins = minutesOf(now);
        let f = null;
        for (let i = 0; i < items.length; i++) {
            const r = items[i];
            if (r.time <= mins && fired[r.id] !== today && occursOn(r, now)) {
                _notify(r, timeText(r.time));
                f = f || Object.assign({}, fired);
                f[r.id] = today;
            }
        }
        if (f) {
            fired = f;
            _save();
        }
    }

    // a new session: today's reminders, all of them (a few seconds in, so the
    // notification server - the shell itself - is there)
    Timer {
        id: startup
        interval: 4000
        onTriggered: {
            const now = new Date();
            const today = root.dayKey(now);
            const mins = root.minutesOf(now);
            const f = Object.assign({}, root.fired);
            const list = root.forDay(now);
            for (let i = 0; i < list.length; i++) {
                const r = list[i];
                root._notify(r, "Today at " + root.timeText(r.time));
                if (r.time <= mins)
                    f[r.id] = today;           // already sent now: not again
            }
            root.fired = f;
            root.ready = true;
            root._save();
        }
    }

    function _start() {
        loaded = true;
        const sig = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "";
        if (sig !== "" && sig !== session) {
            session = sig;
            startup.start();
        } else {
            ready = true;
            check();
        }
    }

    Connections {
        target: Clock
        function onDateChanged() {
            root.check();
        }
    }

    // ── saving ────────────────────────────────────────────────────────────
    function _save() {
        if (loaded)
            saveTimer.restart();
    }
    Timer {
        id: saveTimer
        interval: 300
        onTriggered: file.setText(JSON.stringify({
            items: root.items,
            fired: root.fired,
            session: root.session
        }, null, 2))
    }

    FileView {
        id: file
        path: Quickshell.statePath("reminders.json")
        printErrors: false
        atomicWrites: true

        onLoaded: {
            try {
                const data = JSON.parse(file.text());
                const list = Array.isArray(data.items) ? data.items : [];
                root.items = list.filter(r => r && typeof r.id === "string" && typeof r.date === "string" && /^\d{4}-\d{2}-\d{2}$/.test(r.date) && typeof r.title === "string").map(r => ({
                    id: r.id,
                    date: r.date,
                    time: Math.max(0, Math.min(1439, Math.round(Number(r.time) || 0))),
                    title: r.title,
                    color: typeof r.color === "string" ? r.color : root.defaultColor,
                    monthly: r.monthly === true
                }));
                root.fired = data.fired && typeof data.fired === "object" ? data.fired : {};
                root.session = typeof data.session === "string" ? data.session : "";
            } catch (e) {
                console.warn("Reminders: could not read reminders.json:", e);
            }
            if (!root.loaded)
                root._start();
        }
        onLoadFailed: {
            if (!root.loaded)
                root._start();             // no file yet
        }
    }
}
