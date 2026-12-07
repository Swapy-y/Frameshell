import QtQuick
import QtQuick.Shapes
import qs
import "osk.js" as Layout

// ═══════════════════════════════════════════════════════════════════════════
//  OskKeys.qml - the keys of the on-screen keyboard (components/osk.js), drawn
//  like the frame's buttons: dark on the black with a faint outline, a
//  modifier that is on white with the label dark on it. The shell's keyboard
//  (modules/OnScreenKeyboard.qml) and the lock screen's (modules/LockView.qml)
//  are this; what a key does is up to them:
//    shift, caps, ctrl, alt, superOn   the modifiers that are on (drawn white)
//    off       kinds or key names that do nothing there: dimmed, not clickable
//              (the lock screen's Ctrl, Alt, Super, Tab, Up, Down)
//    active    false: no key takes a click (while it opens and closes)
//    keyPressed(key) / keyReleased()
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property real unit: Theme.px(46)        // one key and the gap after it
    property real gap: Theme.px(6)
    property real keyH: Theme.px(44)
    property real keyRadius: Theme.px(10)
    property real charSize: Theme.px(17)    // a letter, a digit ...
    property real labelSize: Theme.px(14)   // Esc, Ctrl, Super ...
    property real iconSize: Theme.px(18)

    property bool shift: false
    property bool caps: false
    property bool ctrl: false
    property bool alt: false
    property bool superOn: false
    property var off: []
    property bool active: true

    // the frame's colours
    property color textColor: Config.frameColors.text
    property color keyColor: Config.frameColors.controlBackground
    property color keyHover: Config.frameColors.controlHover
    property color keyDown: Config.frameColors.inactive
    property color inkOnColor: Config.frameColors.background      // the label on a white key
    property real outlineW: Theme.outlineW
    property color outlineColor: Theme.outlineColor
    property string fontFamily: Theme.font

    signal keyPressed(var key)
    signal keyReleased

    readonly property int rowCount: Layout.rows.length
    implicitWidth: Layout.unitsWide * unit - gap
    implicitHeight: rowCount * keyH + (rowCount - 1) * gap

    // a key's picture: 18 x 18, drawn with lines
    component KeyIcon: Item {
        id: ki

        property string name: ""
        property color tint: "white"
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

        // drawn as a picture: a Shape lying wholly outside a panel's clip can still be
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

    Repeater {
        model: Layout.keys

        Rectangle {
            id: keyItem
            required property var modelData
            readonly property var k: modelData.key
            readonly property bool latched: (k.kind === "shift" && root.shift) || (k.kind === "caps" && root.caps) || (k.kind === "ctrl" && root.ctrl) || (k.kind === "alt" && root.alt) || (k.kind === "super" && root.superOn)
            readonly property bool usable: root.off.indexOf(k.kind) < 0 && (k.k === "" || root.off.indexOf(k.k) < 0)
            readonly property color ink: latched ? root.inkOnColor : root.textColor

            x: modelData.x * root.unit
            y: modelData.row * (root.keyH + root.gap)
            width: k.w * root.unit - root.gap
            height: root.keyH
            radius: root.keyRadius
            color: latched ? root.textColor : (keyMouse.pressed ? root.keyDown : (keyMouse.containsMouse ? root.keyHover : root.keyColor))
            border.width: latched ? 0 : root.outlineW
            border.color: root.outlineColor

            Text {
                visible: !keyItem.k.icon
                anchors.centerIn: parent
                text: Layout.label(keyItem.k, root.shift, root.caps)
                color: keyItem.ink
                opacity: keyItem.usable ? 1 : 0.3
                font.family: root.fontFamily
                font.pixelSize: keyItem.k.kind === "char" ? root.charSize : root.labelSize
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
            KeyIcon {
                visible: !!keyItem.k.icon
                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                name: keyItem.k.icon || ""
                tint: keyItem.ink
                filled: keyItem.latched
                opacity: keyItem.usable ? 1 : 0.3
            }

            MouseArea {
                id: keyMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: root.active && keyItem.usable
                onPressed: root.keyPressed(keyItem.k)
                onReleased: root.keyReleased()
                onCanceled: root.keyReleased()
            }
        }
    }
}
