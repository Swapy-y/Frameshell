import QtQuick
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  SpeechCapsule.qml - speech to text (SUPER + Backspace, services/Speech.qml)
//  where the island can't show it: over a window that covers the whole screen
//  (fullscreen hides the island). A black capsule, the island's colour, at the
//  top in the middle, with what the island would show (components/SpeechWave.qml).
//  It pops in with a little spring and shrinks away.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property string phase: "idle"
    property string message: ""

    readonly property bool active: phase === "listening" || phase === "working" || phase === "message"
    // still on screen (also while it goes): its window stays until then
    readonly property bool shown: active || appear > 0.001

    readonly property real capH: Theme.px(50)
    readonly property real waveCapW: Theme.px(300)
    readonly property real padX: Theme.px(26)
    readonly property real msgCapW: Math.min(Theme.px(440), wave.messageW + 2 * padX)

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

        width: root.waveCapW + (root.msgCapW - root.waveCapW) * wave.msgP
        height: root.capH
        x: Math.round((root.width - width) / 2)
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
            anchors.fill: parent
            phase: root.phase
            message: root.message
            running: root.shown
            waveW: root.waveCapW - 2 * root.padX
            maxH: root.capH - Theme.px(22)
        }
    }
}
