import QtQuick
import QtQuick.Shapes
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  OnScreenKeyboard.qml - the on-screen keyboard (SUPER + \): an English (US)
//  keyboard that grows up out of the dock in the middle of the bottom edge, like
//  the shell's other panels (components/Panel.qml): black like the frame, rounded
//  top corners, concave ears where it meets the bar. In notch mode (the dock is a
//  notch, Store.dockNotch) it grows out of the bottom edge round the dock's notch,
//  the dock's apps under the keys; with the dock hidden (auto hide, Disable dock)
//  straight out of the bottom edge. It rides up and down with the dock as it comes
//  out and goes.
//
//  It is drawn in the overlay (Overlay.qml) on the screen with the focused window;
//  what the keys do - and the keys themselves - is services/Osk.qml. The keyboard
//  never takes the focus and is not a window Hyprland tiles: everything beside it
//  stays clickable, so click the window you want to type into, then the keys.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    property string screenName: ""          // the screen of this overlay
    // how far the dock comes up from the bottom edge (Overlay.qml's dockTop: the bar, the
    // notch, or only the frame while it hides): the keys sit on top of it
    property real dockTop: Theme.bar
    // notch mode: how wide the dock's notch is - the keyboard is never narrower, so the
    // notch stays inside it
    property real dockNotchW: 0

    open: Osk.open && Osk.screenName === screenName
    attachBottom: true
    // it follows the dock at once (the dock has its own animation)
    resizeDuration: 0

    readonly property real unit: Theme.px(46)          // one key and the gap after it
    readonly property real gap: Theme.px(6)
    readonly property real keyH: Theme.px(44)
    readonly property real pad: Theme.px(16)           // round the keys (above the dock too)
    readonly property real keysW: Osk.unitsWide * unit - gap
    readonly property real keysH: Osk.rows.length * keyH + (Osk.rows.length - 1) * gap

    contentW: Math.max(keysW + 2 * pad, dockNotchW)
    contentH: pad + keysH + pad + dockTop

    // a key's picture: 18 x 18, drawn with lines
    component KeyIcon: Item {
        id: ki

        property string name: ""
        property color tint: Config.frameColors.text
        property bool filled: false
        readonly property var paths: ({
                "backspace": "M6.5 4 L16 4 L16 14 L6.5 14 L2 9 Z M8.8 6.8 L13.2 11.2 M13.2 6.8 L8.8 11.2",
                "tab": "M2.5 9 L13 9 M9 5 L13 9 L9 13 M15.5 4.5 L15.5 13.5",
                "enter": "M15 3.5 L15 9 Q15 11.5 12.5 11.5 L3.5 11.5 M7 8 L3.5 11.5 L7 15",
                "shift": "M9 2.5 L15.5 9 L12 9 L12 15 L6 15 L6 9 L2.5 9 Z",
                "caps": "M9 2 L15.5 8.5 L12 8.5 L12 12.5 L6 12.5 L6 8.5 L2.5 8.5 Z M6 15.5 L12 15.5",
                "up": "M9 14.5 L9 3.5 M4.5 8 L9 3.5 L13.5 8",
                "down": "M9 3.5 L9 14.5 M4.5 10 L9 14.5 L13.5 10",
                "left": "M14.5 9 L3.5 9 M8 4.5 L3.5 9 L8 13.5",
                "right": "M3.5 9 L14.5 9 M10 4.5 L14.5 9 L10 13.5",
                "hide": "M2 2.5 L16 2.5 L16 11 L2 11 Z M5 5.5 L5.01 5.5 M8 5.5 L8.01 5.5 M10 5.5 L10.01 5.5 M13 5.5 L13.01 5.5 M6 8.3 L12 8.3 M6.5 13.5 L9 16 L11.5 13.5"
            })

        implicitWidth: Theme.px(18)
        implicitHeight: Theme.px(18)
        // drawn as a picture: a Shape lying wholly outside the panel's clip can still be
        // drawn, so while the panel grows the icons of keys not yet uncovered would float
        // beside it - a layer is clipped like any picture
        layer.enabled: true
        layer.smooth: true

        Shape {
            width: 18
            height: 18
            scale: ki.width / 18
            transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: ki.tint
                strokeWidth: 1.6
                fillColor: ki.filled ? ki.tint : "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathSvg {
                    path: ki.paths[ki.name] || ""
                }
            }
        }
    }

    // the keys, in the middle of the panel above the dock
    Item {
        id: keyArea
        x: Math.round((root.w - width) / 2)
        y: root.pad
        width: root.keysW
        height: root.keysH

        Repeater {
            model: Osk.keys

            Rectangle {
                id: keyItem
                required property var modelData
                readonly property var k: modelData.key
                readonly property bool latched: Osk.latched(k)
                readonly property color ink: latched ? Config.frameColors.background : Config.frameColors.text

                x: modelData.x * root.unit
                y: modelData.row * (root.keyH + root.gap)
                width: k.w * root.unit - root.gap
                height: root.keyH
                radius: Theme.px(10)
                // the frame's buttons: dark on the black, a modifier that is on white
                color: latched ? Config.frameColors.text : (keyMouse.pressed ? Config.frameColors.inactive : (keyMouse.containsMouse ? Config.frameColors.controlHover : Config.frameColors.controlBackground))
                border.width: latched ? 0 : Theme.outlineW
                border.color: Theme.outlineColor

                Txt {
                    visible: !keyItem.k.icon
                    anchors.centerIn: parent
                    text: Osk.label(keyItem.k)
                    color: keyItem.ink
                    font.pixelSize: keyItem.k.kind === "char" ? Theme.px(17) : Theme.px(14)
                    font.weight: Font.Medium
                }
                KeyIcon {
                    visible: !!keyItem.k.icon
                    anchors.centerIn: parent
                    name: keyItem.k.icon || ""
                    tint: keyItem.ink
                    filled: keyItem.latched
                }

                MouseArea {
                    id: keyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.open
                    onPressed: Osk.press(keyItem.k)
                    onReleased: Osk.release()
                    onCanceled: Osk.release()
                }
            }
        }
    }
}
