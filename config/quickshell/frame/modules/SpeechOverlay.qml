import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  SpeechOverlay.qml - speech to text (SUPER + Backspace, services/Speech.qml):
//  passes on what hyprland.lua says, and shows the voice where the island can't.
//
//  Your voice, then your words show in the island (modules/Island.qml). Over a window
//  that covers the whole screen the island is hidden: then a black capsule at the
//  top in the middle shows them instead (components/SpeechCapsule.qml), on a layer
//  over everything. It never takes the keyboard or a click - the window you talk
//  to keeps the focus.
//
//  hyprland.lua says when the keys go down and up, on Hyprland's socket:
//    custom>>frameshell-speech start <screen> [x y w h [full]]   SUPER + Backspace down, the
//                                                  focused window (full: it covers the screen)
//    custom>>frameshell-speech stop                Backspace up
//    custom>>frameshell-speech release             SUPER up
//    custom>>frameshell-speech window <screen> [x y w h [full]]  the focus moved while you talk
//    custom>>frameshell-speech cancel              Esc while it listens or works it out
//
//  By hand (or for a key of your own):
//    qs -c frame ipc call speech toggle    start talking / stop and type it
//    qs -c frame ipc call speech start | stop | cancel
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    // "x y w h" after the screen's name: the focused window, or null
    function box(words) {
        if (words.length < 7)
            return null;
        const n = words.slice(3, 7).map(Number);
        if (n.some(v => isNaN(v)) || n[2] <= 0 || n[3] <= 0)
            return null;
        return {
            x: n[0],
            y: n[1],
            w: n[2],
            h: n[3]
        };
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "custom" || !event.data.startsWith("frameshell-speech "))
                return;
            const words = event.data.split(" ").filter(s => s.length > 0);
            const what = words[1];
            const full = words[7] === "full";
            if (what === "start")
                Speech.press(words[2] || "", root.box(words), full);
            else if (what === "stop")
                Speech.stop();
            else if (what === "release")
                Speech.release();
            else if (what === "window")
                Speech.follow(words[2] || "", root.box(words), full);
            else if (what === "cancel")
                Speech.cancel();
        }
    }

    // where the focused window is comes from hyprland.lua (frameshell_speech); without it:
    // the focused screen, the text to the clipboard
    function startByHand() {
        if (Hyprland.usingLua) {
            Hyprland.dispatch('(frameshell_speech or function() return function() end end)("start")');
        } else {
            const fm = Hyprland.focusedMonitor;
            Speech.press(fm ? fm.name : "", null, false);
        }
    }

    IpcHandler {
        target: "speech"

        function toggle(): void {
            if (Speech.phase === "listening")
                Speech.release();
            else
                root.startByHand();
        }

        function start(): void {
            root.startByHand();
        }

        function stop(): void {
            Speech.release();
        }

        function cancel(): void {
            Speech.cancel();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool here: Speech.screenName !== "" ? modelData.name === Speech.screenName : modelData === Quickshell.screens[0]
            // only where the island is hidden: a window covers the screen
            // (not over the AI chat, which shows it itself)
            readonly property bool wanted: here && Speech.islandCovered && !Speech.toChat
            // room round the capsule for its shadow (components/CardShadow.qml)
            readonly property real pad: Theme.pop(34) + Theme.pop(8) + Theme.px(4)
            readonly property real top: Theme.px(10)

            screen: modelData
            visible: capsule.shown

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "frame-speech"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None     // the window you talk to keeps the keyboard
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            // only the top edge: Hyprland centres it from left to right
            anchors.top: true
            implicitWidth: capsule.implicitWidth + 2 * pad
            implicitHeight: top + capsule.implicitHeight + pad

            // clicks go through it
            mask: Region {}

            SpeechCapsule {
                id: capsule
                x: win.pad
                y: win.top
                phase: win.wanted ? Speech.phase : "idle"
                message: Speech.message
                words: win.wanted ? Speech.words : ""
                wordsMaybe: win.wanted ? Speech.wordsMaybe : ""
            }

            Connections {
                target: Speech
                function onLevel(value) {
                    if (win.wanted)
                        capsule.push(value);
                }
            }
        }
    }
}
