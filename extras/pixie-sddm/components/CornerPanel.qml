/**
 * frameshell: a corner of the screen that works like the shell's dock in notch
 * mode (its modules/PowerCorner.qml / DateCorner.qml + PowerMenu.qml): while the
 * pointer is on the bottom corner a small block comes out of it (`block`: the
 * power button, the session's name); a click on the block opens the whole
 * panel (`content`), which grows out of the same corner over it. A click on the
 * block again, a click anywhere else or Esc (Main.qml: `expanded = false`)
 * closes it; the block goes back into the corner once the pointer has left.
 *
 * Both are drawn like the shell's panels (Panel.qml + Flap.qml): black, a
 * rounded corner on the free side, concave "ears" where they meet the screen's
 * edges, the shell's timing (0.4 s out, 0.25 s back). Their content sits in a
 * body of the full size that the growing shape only reveals, so nothing moves.
 *
 * Fill the screen with it (anchors.fill: parent).
 */
import QtQuick
import QtQuick.Shapes
import "shapes.js" as Shapes

Item {
    id: panel

    property bool rightCorner: false        // the bottom-right corner (else bottom-left)
    property bool active: true              // false: nothing comes out
    property real blockW: 50                // the small block (and the corner the pointer opens it from)
    property real blockH: 42
    property real fullW: 160                // the whole panel
    property real fullH: 200
    property real radius: 31                // rounded corners and ears (the shell's panelRadius)
    property color fillColor: "black"
    property real tilePad: 10               // the rounded tile behind the content: from the edges
    property real tileUnder: blockH          // ... and the room under it (the block's)
    property real tileRadius: 16
    property color tileColor: "#070707"
    property bool expanded: false           // the whole panel is open
    readonly property bool blockPressed: blockMouse.pressed
    default property alias content: menuBody.data   // the panel's content (fullW x fullH)
    property alias block: blockBody.data            // the block's content (blockW x blockH)

    // ── the block: out while the pointer is on the corner / the block / the panel ──
    // (it goes 40 ms after the pointer left, the shell's HoverLatch) or the panel is open
    readonly property bool pointerOn: blockHover.hovered || menuHover.hovered
    property bool hovering: false
    onPointerOnChanged: {
        if (pointerOn) {
            closeDelay.stop();
            hovering = true;
        } else {
            closeDelay.restart();
        }
    }
    Timer {
        id: closeDelay
        interval: 40
        onTriggered: panel.hovering = false
    }
    readonly property bool blockOut: active && (hovering || expanded)
    onActiveChanged: {
        if (!active)
            expanded = false;
    }

    // 0 = in the corner, 1 = out: the shell's PanelAnim (decelerating out, accelerating in)
    property real pb: 0
    property real pm: 0
    function animate(anim, out) {
        anim.stop();
        anim.to = out ? 1 : 0;
        anim.duration = out ? 400 : 250;
        anim.easing.bezierCurve = out ? [0.25, 1, 0.5, 1, 1, 1] : [0.4, 0, 0.2, 1, 1, 1];
        anim.start();
    }
    onBlockOutChanged: animate(blockAnim, blockOut)
    onExpandedChanged: animate(menuAnim, expanded)
    NumberAnimation {
        id: blockAnim
        target: panel
        property: "pb"
        easing.type: Easing.BezierSpline
    }
    NumberAnimation {
        id: menuAnim
        target: panel
        property: "pm"
        easing.type: Easing.BezierSpline
    }

    // the exact rectangles (fractional while they move, so the edges glide)
    readonly property real bw: blockW * pb
    readonly property real bh: blockH * pb
    readonly property real mw: fullW * pm
    readonly property real mh: fullH * pm
    function shapeFor(w, h) {
        return Shapes.flapPath({
            W: panel.width, H: panel.height, F: 0, B: 0,
            x: panel.rightCorner ? panel.width - w : 0, y: panel.height - h, w: w, h: h,
            top: false, bottom: true, left: !panel.rightCorner, right: panel.rightCorner,
            rb: panel.radius, re: panel.radius
        });
    }

    // both shapes in one colour: the panel grows out of the corner over the block
    Shape {
        anchors.fill: parent
        visible: panel.pb > 0.001 || panel.pm > 0.001
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: panel.fillColor
            PathSvg { path: panel.shapeFor(panel.bw, panel.bh) }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: panel.fillColor
            PathSvg { path: panel.shapeFor(panel.mw, panel.mh) }
        }
    }

    // what the panel shows of its content
    Item {
        x: panel.rightCorner ? panel.width - width : 0
        y: panel.height - height
        width: panel.mw
        height: panel.mh
        clip: true
        visible: panel.pm > 0.001

        HoverHandler {
            id: menuHover
        }

        // the tile grows with the panel, and the black round it from nothing to tilePad as it
        // fades in: at first the tile fills the panel, with its corners
        Rectangle {
            id: tile
            readonly property real pad: panel.tilePad * opacity
            readonly property real round: panel.radius + (panel.tileRadius - panel.radius) * opacity
            x: pad
            y: pad
            width: Math.max(0, panel.mw - 2 * pad)
            height: Math.max(0, panel.mh - pad - panel.tileUnder)
            radius: Math.min(round, width / 2, height / 2)
            color: panel.tileColor
            antialiasing: true
            opacity: menuBody.opacity
        }
        // what is on it keeps its place, and is cut off tilePad from the panel's edge (there a
        // square corner still lies inside the round one)
        Item {
            x: panel.tilePad
            y: panel.tilePad
            width: Math.max(0, panel.mw - 2 * panel.tilePad)
            height: Math.max(0, panel.mh - panel.tilePad - panel.tileUnder)
            clip: true

            Item {
                id: menuBody
                width: panel.fullW
                height: panel.fullH
                x: (panel.rightCorner ? panel.mw - width : 0) - panel.tilePad
                y: panel.mh - height - panel.tilePad
                opacity: Math.max(0, Math.min(1, (panel.pm - 0.3) / 0.7))
            }
        }
    }

    // the block: its place in the corner is also where the pointer brings it out
    Item {
        x: panel.rightCorner ? panel.width - width : 0
        y: panel.height - height
        width: panel.blockW
        height: panel.blockH

        HoverHandler {
            id: blockHover
        }

        // what it shows of its content while it comes out
        Item {
            x: panel.rightCorner ? parent.width - width : 0
            y: parent.height - height
            width: panel.bw
            height: panel.bh
            clip: true

            Item {
                id: blockBody
                width: panel.blockW
                height: panel.blockH
                x: panel.rightCorner ? parent.width - width : 0
                y: parent.height - height
                opacity: Math.max(0, Math.min(1, (panel.pb - 0.3) / 0.7))
            }
        }

        // a click on the block opens the panel, or closes it
        MouseArea {
            id: blockMouse
            anchors.fill: parent
            enabled: panel.pb > 0.5
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.expanded = !panel.expanded
        }
    }
}
