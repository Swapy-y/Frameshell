import QtQuick
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  PanelKeep.qml - where a click still counts as on a panel that a click opened
//  (the power menu, the calendar): the panel and the button in its corner, as big as
//  the panel is going to be while it still grows. A click anywhere else closes it
//  (Ui.menuClicked, modules/Overlay.qml); the pointer leaving it does not.
//  It takes the pointer's place from the whole window's HoverHandler (`pointer`): one
//  of its own would keep the hover from the rows and buttons under it.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    required property Panel panel       // on the bottom edge, in the left or right corner
    required property HoverHandler pointer

    // The panel got lower under the pointer (a month with fewer weeks, the reminder form
    // closed): up to where the pointer is it still counts, so the next click of a few in a row
    // does not close it - until the pointer moves away. How far up from the bottom it was on
    // the panel last:
    property real pointerUp: 0
    readonly property real slack: Theme.px(12)

    visible: panel.open
    width: visible ? panel.contentW : 0
    height: visible ? (pointerUp > panel.contentH ? pointerUp + slack : panel.contentH) : 0
    x: panel.attachRight ? parent.width - width : 0
    y: parent.height - height

    readonly property point at: pointer.point.scenePosition
    onAtChanged: follow()
    onVisibleChanged: pointerUp = 0

    // is the pointer on it now?
    function hasPointer() {
        return visible && pointer.hovered && at.x >= x && at.x < x + width && at.y >= y && at.y < y + height;
    }

    function follow() {
        const up = parent.height - at.y;
        if (!hasPointer())
            pointerUp = 0;
        else if (up <= panel.contentH)
            pointerUp = up;
    }

    Connections {
        target: root.pointer

        function onHoveredChanged() {
            root.follow();
        }
    }
}
