import QtQuick
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  SpeechWave.qml - what speech to text shows (SUPER + Backspace,
//  services/Speech.qml), without a background: the island draws it in itself
//  (modules/Island.qml), the floating capsule over a fullscreen window
//  (components/SpeechCapsule.qml) in a black capsule.
//
//    listening   your voice as a waveform of round-ended bars that scrolls to the
//                left - the newest on the right, growing in; silence is a row of
//                dots; the past fades away on the left
//                Once the first words are heard (`words` + `wordsMaybe`) they take
//                its place: one line in the middle, where a message shows. It moves
//                to the left as you go on, what was said last always in sight; the
//                words that may still change are paler
//    working     the bars stop and settle into an even row of dots, a soft light
//                runs over them - or over the words - while the text is worked out
//    message     a short sentence instead (what it says is kept while it goes)
//
//  push(level) adds the loudness of the next 40 ms (0..1, scripts/speech.py
//  measures it against the room's own noise). The parent sizes it: the
//  waveform and the line of words are `waveW` wide, in the middle; `messageW` is
//  the width the message needs. `running`: on screen (they only move then).
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property string phase: "idle"
    property string message: ""
    property string words: ""           // heard so far: the ones that stay ...
    property string wordsMaybe: ""      // ... and the last ones, which may still change
    property bool running: true
    property color ink: Config.frameColors.text
    property color paper: Config.frameColors.background     // what it is drawn on (the words fade into it)
    property real waveW: Theme.px(212)
    property real maxH: Theme.px(28)

    readonly property real messageW: msgText.implicitWidth

    // what it looks like: the phase, kept while it goes (it fades out as it was)
    property string look: "listening"
    // the message shown: kept while it goes too
    property string shownMessage: ""
    onMessageChanged: {
        if (message !== "")
            shownMessage = message;
    }
    Component.onCompleted: shownMessage = message

    // the words are there (kept, like the message, while it all goes)
    property bool talked: false
    property string shownWords: ""
    readonly property string wordsNow: plain(words) + (words !== "" && wordsMaybe !== "" ? " " : "") + (wordsMaybe !== "" ? "<font color=\"" + Config.frameColors.textSecondary + "\">" + plain(wordsMaybe) + "</font>" : "")
    onWordsNowChanged: Qt.callLater(takeWords)      // (once both have changed)

    function plain(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;");
    }
    function takeWords() {
        if (phase !== "listening" || (words === "" && wordsMaybe === ""))
            return;
        shownWords = wordsNow;      // (first: the line finds its place before it shows)
        talked = true;
    }
    // gone: nothing of it may flash up the next time
    onRunningChanged: {
        if (!running) {
            talked = false;
            shownWords = "";
            look = "listening";
        }
    }

    readonly property real barW: Math.max(2, Theme.px(3))   // a bar, and a dot: as wide as it is round
    readonly property real pitch: Math.max(4, Theme.px(6))  // a bar and the gap after it
    readonly property real minH: barW
    readonly property real dotH: Math.round(barW * 2.6)    // the dots where the light passes (working)
    readonly property real interval: 0.04                   // seconds per level (25 a second)
    readonly property real speed: pitch / interval          // px a second the voice scrolls
    readonly property int count: Math.ceil(waveW / pitch) + 2

    // 0 = the voice, 1 = the dots with the light (working)
    property real workP: look === "working" ? 1 : 0
    Behavior on workP {
        NumberAnimation {
            duration: Theme.ms(360)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveDecel
        }
    }
    // 0 = the voice / the dots, 1 = a message
    property real msgP: look === "message" ? 1 : 0
    Behavior on msgP {
        NumberAnimation {
            duration: Theme.ms(320)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveDecel
        }
    }

    // 0 = the voice (or the dots), 1 = the words in its place
    property real wordsP: talked ? 1 : 0
    Behavior on wordsP {
        NumberAnimation {
            duration: Theme.ms(300)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveDecel
        }
    }

    // the waveform: {v: 0..1, t: when it came, on the `scroll` clock}, the newest last
    property var vals: []
    property real clock: 0          // seconds, every frame (the light)
    property real scroll: 0         // seconds of scrolling: it stops once you let go

    function push(v) {
        if (phase !== "listening" || wordsP === 1)
            return;
        const last = vals.length ? vals[vals.length - 1] : null;
        const prev = last ? last.v : 0;
        // evenly spaced, gently pulled back to the clock should they come early or late
        const due = last ? last.t + interval : scroll;
        const t = due + 0.25 * (scroll - due);
        const list = vals.slice(Math.max(0, vals.length - count - 2));
        list.push({
            v: Math.max(0, Math.min(1, 0.72 * v + 0.28 * prev)),
            t: t
        });
        vals = list;
    }

    // a fresh start: a row of silence all the way across, the voice comes in on the right
    function reset() {
        const list = [];
        for (let k = count + 1; k >= 1; k--)
            list.push({
                v: 0,
                t: scroll - k * interval
            });
        vals = list;
    }

    onPhaseChanged: {
        // (not a binding on the phase: it may not have caught up with the new phase yet)
        if (phase === "listening" || phase === "working" || phase === "message")
            look = phase;
        if (phase === "listening") {
            reset();
            talked = false;
            takeWords();            // (the window went fullscreen while you talk: they are there already)
        }
    }

    FrameAnimation {
        running: root.running && root.look !== "message" && !(root.wordsP === 1 && root.look === "listening")
        onTriggered: {
            const dt = Math.min(0.1, frameTime);
            root.clock += dt;
            if (root.phase === "listening")
                root.scroll += dt;
        }
    }

    function ease01(x) {
        const t = Math.max(0, Math.min(1, x));
        return t * t * (3 - 2 * t);
    }

    // the light running over the dots (working): 0..1 for a dot at x
    function light(x, w) {
        const period = 1.3;
        const p = (clock % period) / period;
        const sweep = -0.2 * w + p * 1.4 * w;
        const d = (x - sweep) / (w * 0.15);
        return Math.exp(-d * d);
    }

    // your voice
    Item {
        id: wave
        x: Math.round((root.width - width) / 2)
        width: root.waveW
        height: root.height
        // (the voice is nearly gone before the words come in: never one over the other)
        opacity: (1 - root.msgP) * (1 - root.ease01(root.wordsP / 0.6))
        visible: opacity > 0.01

        Repeater {
            model: root.count

            Rectangle {
                id: bar
                required property int index

                readonly property var s: {
                    const i = root.vals.length - 1 - index;
                    return i >= 0 ? root.vals[i] : null;
                }
                readonly property real age: s ? root.scroll - s.t : 1e6
                // its middle: the newest at the right edge, older ones further left - and
                // working, in an even row from the right edge (less than a bar away)
                readonly property real cxVoice: wave.width - root.barW / 2 - age * root.speed
                readonly property real cxRow: wave.width - root.barW / 2 - index * root.pitch
                readonly property real cx: cxVoice + (cxRow - cxVoice) * root.workP
                // a new bar grows from a dot to its height in 0.12 s
                readonly property real grow: root.ease01(age / 0.12)
                readonly property real level: s ? Math.pow(s.v, 0.85) : 0
                readonly property real hVoice: root.minH + (root.maxH - root.minH) * level * grow
                readonly property real glow: root.workP > 0 ? root.light(cx, wave.width) : 0
                readonly property real hWork: root.minH + (root.dotH - root.minH) * glow
                // the past fades out on the left (working: both ends a little), the newest fades in
                readonly property real fadeL: wave.width * (0.3 - 0.18 * root.workP)
                readonly property real fadeR: root.pitch * 1.5 + (wave.width * 0.12 - root.pitch * 1.5) * root.workP
                readonly property real edge: root.ease01(cx / fadeL) * root.ease01((wave.width - cx) / fadeR)

                visible: s !== null && cx > -root.barW && cx < wave.width + root.barW
                width: root.barW
                height: hVoice + (hWork - hVoice) * root.workP
                x: cx - width / 2
                y: (wave.height - height) / 2
                radius: width / 2
                antialiasing: true
                color: root.ink
                opacity: edge * (1 - root.workP * (1 - (0.3 + 0.7 * glow)))
            }
        }
    }

    // the words, in its place
    Item {
        id: line
        x: Math.round((root.width - width) / 2)
        width: Math.round(root.waveW)
        height: root.height
        opacity: (1 - root.msgP) * root.ease01((root.wordsP - 0.4) / 0.6)
        visible: opacity > 0.01
        clip: true

        Text {
            id: heard

            // where it belongs: in the middle - longer than the line, its end at the right edge
            property real at: 0
            property real before: 0         // how wide it was
            x: at
            // it glides to the left, on and on while you talk (a new place doesn't stop it)
            Behavior on x {
                enabled: root.wordsP > 0.05 && Theme.ms(420) > 0
                SmoothedAnimation {
                    duration: Theme.ms(420)
                    velocity: -1
                }
            }

            function place() {
                const w = implicitWidth;
                const room = line.width;
                const to = Math.round(w <= room ? (room - w) / 2 : room - w);
                // the last words were heard anew and got a little shorter: it waits for the
                // next ones where it is, instead of going back to the right
                const slack = w <= room ? (at >= 0 ? Theme.px(20) : 0) : Theme.px(80);
                if (root.wordsP <= 0.05 || to < at || to - at > slack)
                    at = to;
                // what is new fades in
                if (root.wordsP > 0.05 && w > before) {
                    fresh.x = before;
                    freshIn.restart();
                }
                before = w;
            }
            onImplicitWidthChanged: place()

            // on the line a message is on, whatever letters are in it
            y: msgText.y + msgText.baselineOffset - baselineOffset
            textFormat: Text.StyledText
            text: root.shownWords
            color: root.ink
            font: msgText.font
            renderType: msgText.renderType

            Rectangle {
                id: fresh
                width: Math.max(0, heard.width - x + Theme.px(2))
                height: heard.height
                color: root.paper
                opacity: 0
                visible: opacity > 0.01
            }
            NumberAnimation {
                id: freshIn
                target: fresh
                property: "opacity"
                from: 1
                to: 0
                duration: Theme.ms(260)
            }
        }

        // longer than the line: it fades out on the left, and comes in softly on the right
        // (these are only as tall as the words: nothing of them shows outside the block)
        Rectangle {
            width: Theme.px(48)
            y: heard.y
            height: heard.height
            opacity: Math.max(0, Math.min(1, -heard.x / Theme.px(12)))
            visible: opacity > 0.01
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: root.paper
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(root.paper, 0)
                }
            }
        }
        Rectangle {
            x: parent.width - width
            width: Theme.px(28)
            y: heard.y
            height: heard.height
            opacity: Math.max(0, Math.min(1, (heard.x + heard.width - line.width) / Theme.px(12)))
            visible: opacity > 0.01
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.alpha(root.paper, 0)
                }
                GradientStop {
                    position: 1
                    color: root.paper
                }
            }
        }

        // let go: they are dimmed, and the light that runs over the dots runs over them
        Rectangle {
            readonly property real run: (root.clock % 1.3) / 1.3
            x: line.width * (1.4 * run - 0.2) - width / 2
            width: 3 * line.width
            y: heard.y
            height: heard.height
            opacity: 0.6 * root.workP
            visible: opacity > 0.01
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0.43
                    color: root.paper
                }
                GradientStop {
                    position: 0.5
                    color: Qt.alpha(root.paper, 0)
                }
                GradientStop {
                    position: 0.57
                    color: root.paper
                }
            }
        }
    }

    // a message instead
    Txt {
        id: msgText
        anchors.centerIn: parent
        text: root.shownMessage
        color: root.ink
        font.pixelSize: Theme.px(15)
        font.weight: Font.Medium
        opacity: root.msgP
        visible: opacity > 0.01
    }
}
