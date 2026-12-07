import QtQuick
import QtQuick.Shapes
import qs
import qs.services
import "shapes.js" as Shapes

// ═══════════════════════════════════════════════════════════════════════════
//  SpeechDim.qml - while you talk to speech to text (SUPER + Backspace,
//  services/Speech.qml) the screen is darker except the window your words go
//  into: a sheet of black over the wallpaper and the other windows with that
//  window - and its border - cut out of it.
//
//  Overlay.qml draws it first, under the frame, the island, the dock and the
//  blocks on the edges, so those stay as they are. On another screen than that
//  window's the whole screen is darker; with no window focused too (the text
//  goes to the clipboard then). Should the focus move while you talk, the hole
//  glides to the new window. How dark: Config.speechDim.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property string screenName: ""

    readonly property var box: Speech.screenName === screenName ? Speech.target : null
    readonly property bool cut: box !== null && box !== undefined
    // Hyprland draws the border round the window: the hole takes it in, its corners as
    // round as the windows' (Config.cornerRounding) plus the border
    readonly property real ring: Math.max(0, Config.windowBorder)
    readonly property real cornerR: Math.max(0, Config.cornerRounding) + ring

    // the hole: it glides when the focus moves while it shows, else it is just there
    property real hx: 0
    property real hy: 0
    property real hw: 0
    property real hh: 0
    property bool glide: false

    function place() {
        glide = opacity > 0.01 && hw > 0 && cut;
        if (cut) {
            hx = box.x - ring;
            hy = box.y - ring;
            hw = box.w + 2 * ring;
            hh = box.h + 2 * ring;
        } else {
            hw = 0;
            hh = 0;
        }
    }
    onBoxChanged: place()
    onRingChanged: place()

    Behavior on hx {
        enabled: root.glide
        Anim {
            duration: Theme.durOpen
            curve: Theme.curveDecel
        }
    }
    Behavior on hy {
        enabled: root.glide
        Anim {
            duration: Theme.durOpen
            curve: Theme.curveDecel
        }
    }
    Behavior on hw {
        enabled: root.glide
        Anim {
            duration: Theme.durOpen
            curve: Theme.curveDecel
        }
    }
    Behavior on hh {
        enabled: root.glide
        Anim {
            duration: Theme.durOpen
            curve: Theme.curveDecel
        }
    }

    opacity: Speech.dimmed ? Math.max(0, Math.min(1, Config.speechDim)) : 0
    visible: opacity > 0
    Behavior on opacity {
        Anim {
            duration: Speech.dimmed ? Theme.ms(220) : Theme.ms(320)
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: "#000000"
            fillRule: ShapePath.OddEvenFill
            PathSvg {
                path: Shapes.cutoutPath(root.width, root.height, root.hx, root.hy, root.hw, root.hh, root.cornerR)
            }
        }
    }
}
