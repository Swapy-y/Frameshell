/**
 * frameshell: one of the shell's own icons (icons.js, a copy of the shell's
 * components/icons.js: SVG paths on a 100 x 100 grid), filled in `color`.
 */
import QtQuick
import QtQuick.Shapes
import "icons.js" as IconData

Item {
    id: root

    property string name: "power"
    property color color: "white"
    property real size: 16

    readonly property string pathData: (IconData.data[name] || []).join(" ")

    width: size
    height: size

    Shape {
        width: 100
        height: 100
        scale: root.size / 100
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.color
            fillRule: ShapePath.WindingFill
            PathSvg { path: root.pathData }
        }
    }
}
