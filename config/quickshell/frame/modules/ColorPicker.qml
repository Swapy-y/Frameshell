import QtQuick
import Quickshell
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  ColorPicker.qml - the small colour picker block in the top-right corner.
//  It pops out while the pointer is on the top-right corner of the frame (or
//  on the block itself), like the volume / brightness panel top left. Click
//  it, then click anywhere on the screen (hyprpicker): the colour's hex code
//  is copied and shown in a notification (scripts/colorpicker.sh).
//  Right-click or Esc cancels.
//
//  It shares the corner with the notification card, so it stays away while a
//  notification is on screen.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    // true while the pointer touches the corner of the frame (set by Overlay.qml)
    property bool hot: false
    // a notification card is on screen (or about to be): set by Overlay.qml
    property bool blocked: false

    HoverLatch {
        id: latch
        input: Config.colorPicker && !root.blocked && (root.hot || panelHover.hovered)
    }

    HoverHandler {
        id: panelHover
    }

    // out while the latch is (Click to expand: peeking until clicked - then a click picks,
    // components/Panel.qml)
    peekable: true
    hovering: latch.open && !root.blocked
    attachTop: true
    attachRight: true

    // the circle and the air round it: 3 px less on the top and right, so it sits
    // towards the corner (Theme.edge: the frame's strip there, off the screen when frameless)
    contentW: padIn + circleSize + pad + Theme.edge
    contentH: Theme.edge + pad + circleSize + padIn

    readonly property real pad: Theme.px(6)           // on the top and right
    readonly property real padIn: Theme.px(9)         // on the left and bottom
    readonly property real circleSize: Theme.px(32)   // as the island's and the sliders' circles

    readonly property string script: Quickshell.shellPath("scripts/colorpicker.sh")

    // the button: the icon on a circle, like the ones in the open island's tiles
    // (components/IslandTile.qml) and in the sound / brightness block; pressed, all of it dips
    Rectangle {
        id: circle
        x: root.padIn
        y: Theme.edge + root.pad
        width: root.circleSize
        height: width
        radius: width / 2
        color: Config.frameColors.tileButton
        antialiasing: true
        scale: area.pressed ? 0.9 : 1

        Behavior on scale {
            Anim {
                duration: Theme.durFast
                curve: Theme.curveSpring
            }
        }

        Icon {
            x: (parent.width - size) / 2
            y: (parent.height - size) / 2
            size: Theme.px(22)
            name: "picker"
            color: area.containsMouse ? Config.text : Config.frameColors.colorPickerIcon
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Quickshell.execDetached(["bash", root.script])
    }
}
