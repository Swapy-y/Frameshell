/**
 * frameshell: a row of the shell's power menu (its modules/PowerMenu.qml): the
 * icon on a soft grey circle, the label (Medium), a thin line under it. Under
 * the pointer a rounded highlight lights up behind the circle and the label,
 * and the circle fills (in the row's colour) with the icon dark on it. `on`:
 * filled all the time (the session in use).
 */
import QtQuick

Item {
    id: row

    property string icon: "power"
    property real iconSize: 16
    property string label: ""
    property color tint: "white"            // the label, the icon, the filled circle
    property bool on: false
    property bool divider: true             // the line under it
    property string fontFamily: ""
    // the shell's colours on a tile: tileHover, tileButton
    property color highlight: "#121212"
    property color circleColor: "#242424"
    property color dividerColor: "#242424"
    property color darkColor: "black"
    property real ringSize: 32
    property real gap: 12                   // between the circle and the label
    readonly property bool hovered: area.containsMouse

    signal clicked

    height: 47

    // the row without its line (the last pixel row): everything is centred in it
    readonly property real cellH: height - 1

    Rectangle {
        y: 2
        width: parent.width
        height: row.cellH - 4
        radius: 10
        color: row.highlight
        opacity: area.containsMouse ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 110 } }
    }

    RingIcon {
        x: 0
        y: Math.round((row.cellH - height) / 2)
        width: row.ringSize
        icon: row.icon
        iconSize: row.iconSize
        iconColor: row.tint
        onColor: row.tint
        on: row.on
        fillOnHover: true
        offColor: row.circleColor
        hoverColor: row.circleColor
        darkColor: row.darkColor
        hot: area.containsMouse
        down: area.pressed
    }

    Text {
        x: row.ringSize + row.gap
        width: parent.width - x
        height: row.cellH
        verticalAlignment: Text.AlignVCenter
        text: row.label
        elide: Text.ElideRight
        color: row.tint
        font.family: row.fontFamily
        font.pixelSize: 15
        font.weight: Font.Medium
    }

    Rectangle {
        visible: row.divider
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: row.dividerColor
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }
}
