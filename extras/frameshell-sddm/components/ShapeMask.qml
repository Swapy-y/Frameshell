/**
 * frameshell: a copy of the shell's components/ShapeMask.qml. It cuts a block's content
 * off at the block's own rounded shape while it grows or shrinks (`active`): `clip: true`
 * alone cuts it off at a plain rectangle, so the tile in it would stick out past the
 * rounded corners, square. At rest nothing is masked.
 *
 * As big as the content, whose layer.enabled is `active` and layer.effect is `effect`;
 * `path`: the shape, originX / originY: where the content is in the path's coordinates.
 */
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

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
