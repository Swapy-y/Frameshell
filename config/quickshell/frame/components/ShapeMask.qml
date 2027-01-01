import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// ═══════════════════════════════════════════════════════════════════════════
//  ShapeMask.qml - cuts a block's content off at the block's own rounded shape
//  while it grows or shrinks.
//
//  A block's content keeps its full size and place, and the growing shape only
//  reveals it. `clip: true` alone cuts it off at a plain rectangle: the tile in
//  it would stick out past the shape's rounded corners, square. So while the
//  block moves (`active`), its content is drawn through this:
//
//      Item {
//          id: body
//          layer.enabled: mask.active
//          layer.effect: mask.effect
//      }
//      ShapeMask {
//          id: mask
//          width: body.width       // exactly as big as the content
//          height: body.height
//          active: ...             // moving; at rest nothing is masked (and nothing costs)
//          path: ...               // the shape's fill (components/shapes.js)
//          originX: ...            // where the content is, in the path's coordinates
//          originY: ...
//      }
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property bool active: false
    property string path: ""
    property real originX: 0
    property real originY: 0

    readonly property Component effect: Component {
        MultiEffect {
            maskEnabled: true
            maskSource: root
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    // never seen itself, only used by the effect
    visible: false
    layer.enabled: active

    Shape {
        x: -root.originX
        y: -root.originY
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: "white"
            PathSvg {
                path: root.path
            }
        }
    }
}
