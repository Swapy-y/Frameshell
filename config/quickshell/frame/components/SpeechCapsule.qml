import QtQuick
import qs
import "shapes.js" as Shapes

// ═══════════════════════════════════════════════════════════════════════════
//  SpeechCapsule.qml - speech to text (SUPER + Backspace, services/Speech.qml)
//  where the island can't show it: over a window that covers the whole screen
//  (fullscreen hides the island). A black capsule, the island's colour, at the
//  top in the middle, with what the island would show (components/SpeechWave.qml).
//  It pops in with a little spring, keeps one size and shrinks away.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property string phase: "idle"
    property string message: ""
    property string words: ""
    property string wordsMaybe: ""

    readonly property bool active: phase === "listening" || phase === "working" || phase === "message"
    // still on screen (also while it goes): its window stays until then
    readonly property bool shown: active || appear > 0.001

    readonly property real capH: Theme.px(50)
    readonly property real padX: Theme.px(26)
    // one width whatever it shows (only a message too long for it makes it wider) - as odd /
    // even as the room it is centred in: on whole pixels at rest
    readonly property real baseW: Shapes.sameParity(Theme.px(300), implicitWidth)
    readonly property real msgCapW: Math.max(baseW, Math.min(implicitWidth, Shapes.sameParity(wave.messageW + 2 * padX, implicitWidth)))

    implicitWidth: Theme.px(440)                            // room for the widest message
    implicitHeight: capH

    // 0 = gone, 1 = there (with a little spring coming in)
    property real appear: active ? 1 : 0
    Behavior on appear {
        NumberAnimation {
            duration: root.active ? Theme.ms(420) : Theme.ms(220)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.active ? Theme.curveSpring : Theme.curveAccel
        }
    }

    function push(v) {
        wave.push(v);
    }

    Rectangle {
        id: capsule

        width: root.baseW + (root.msgCapW - root.baseW) * wave.msgP
        height: root.capH
        // exact, not rounded: both of its sides glide while its width changes
        x: (root.width - width) / 2
        y: -(1 - root.appear) * Theme.px(10)
        radius: height / 2
        color: Config.frameColors.background
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        antialiasing: true
        opacity: Math.max(0, Math.min(1, root.appear * 1.4))
        scale: 0.84 + 0.16 * root.appear
        transformOrigin: Item.Center

        // soft shadow, like the other pop-ups
        Loader {
            z: -1
            anchors.fill: parent
            active: Config.shadows && Config.shadowStrength > 0
            source: "CardShadow.qml"
        }

        SpeechWave {
            id: wave
            // a fixed width, in the same place whatever the capsule's width: what it shows stays still
            x: -capsule.x
            width: root.width
            height: parent.height
            phase: root.phase
            message: root.message
            words: root.words
            wordsMaybe: root.wordsMaybe
            running: root.shown
            waveW: root.baseW - 2 * root.padX
            maxH: root.capH - Theme.px(22)
        }
    }
}
