/**
 * frameshell: the shell's round button (its components/RingButton.qml) as the
 * power menu draws it - an icon on a soft grey circle;
 * `on`, or under the pointer with `fillOnHover`, the circle fills (`onColor`)
 * and the icon turns dark. It dips when pressed. Set `hot` / `down` from the
 * row it sits in.
 */
import QtQuick

Item {
    id: root

    property string icon: "power"
    property real iconSize: 16
    property color iconColor: "white"
    property color onColor: "white"
    property color offColor: "#070707"
    property color hoverColor: "#070707"
    property color darkColor: "black"       // the icon on a filled circle
    property bool on: false
    property bool fillOnHover: false
    property bool hot: false
    property bool down: false

    readonly property bool filled: on || (fillOnHover && hot)

    width: 32
    height: width

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.filled ? root.onColor : (root.hot ? root.hoverColor : root.offColor)
        antialiasing: true
        scale: root.down ? 0.9 : 1
        Behavior on color { ColorAnimation { duration: 110 } }
        Behavior on scale {
            NumberAnimation { duration: 110; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] }
        }

        ShellIcon {
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            size: root.iconSize
            name: root.icon
            color: root.filled ? root.darkColor : root.iconColor
            Behavior on color { ColorAnimation { duration: 110 } }
        }
    }
}
