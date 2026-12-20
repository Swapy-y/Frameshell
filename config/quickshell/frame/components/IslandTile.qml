import QtQuick
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  IslandTile.qml - a tile of the open island (Wi-Fi, Bluetooth, notifications),
//  like one of Apple's Control Center: a rounded dark tile, a round icon at its
//  left end, the name and - under it, in grey - how it is.
//
//  The circle says on / off: white with a dark icon = on, grey with a white icon =
//  off. The whole tile is the button; pressed, it dips a little.
//
//    on            white circle / grey circle
//    icon          its icon (components/icons.js), `iconSize` big
//    title         the name ("Wi-Fi")
//    status        the second line ("On", "Off", the network's name ...): cut off with
//                  "..." when it is too long
//    active        its card is open: the tile stays lit
//    headHeight    the height of the row with the circle: a taller tile keeps it at its
//                  top, what is put inside the tile goes under it
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    property bool on: false
    property bool active: false
    property string icon: ""
    property real iconSize: Theme.px(20)
    property string title: ""
    property string status: ""

    property color tileColor: Config.frameColors.cardBackground
    property color activeColor: Config.frameColors.tileHover
    property real radius: Theme.tileRadius
    property real headHeight: height
    property real circle: Theme.px(32)
    readonly property real inset: Math.round((headHeight - circle) / 2)    // the same air left of, above and under the circle
    readonly property real textX: inset + circle + Theme.px(10)

    default property alias content: box.data

    signal clicked

    scale: area.pressed ? 0.97 : 1
    Behavior on scale {
        Anim {
            duration: Theme.durFast
            curve: Theme.curveSpring
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.active ? root.activeColor : root.tileColor
        antialiasing: true

        Behavior on color {
            CAnim {}
        }
    }

    // the circle
    Rectangle {
        x: root.inset
        y: root.inset
        width: root.circle
        height: width
        radius: width / 2
        color: root.on ? Config.text : Config.frameColors.tileButton
        antialiasing: true

        Behavior on color {
            CAnim {}
        }

        Icon {
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            size: root.iconSize
            name: root.icon
            color: root.on ? Config.frameColors.background : Config.text
        }
    }

    // the name and how it is
    Column {
        x: root.textX
        y: Math.round((root.headHeight - height) / 2)
        width: root.width - x - Theme.px(12)

        Txt {
            width: parent.width
            text: root.title
            font.pixelSize: Theme.px(13)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Txt {
            width: parent.width
            text: root.status
            textFormat: Text.PlainText          // a network's / device's own name
            font.pixelSize: Theme.px(12)
            color: Config.frameColors.textSecondary
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    // above the tile's own mouse area: what is put inside can take clicks of its own
    Item {
        id: box
        anchors.fill: parent
    }
}
