import QtQuick
import qs

// ═══════════════════════════════════════════════════════════════════════════
//  PanelKeep.qml - keeps a panel that a click opened (the power menu, the
//  calendar) open the way the quick note and the clipboard are: as long as the
//  pointer is on it - or `busy`, something is typed in it - and `pointerLeft` once it
//  is not. It covers the panel and the button in its corner, as big as the
//  panel is going to be (so the pointer can't outrun it while it still grows).
//  It takes the pointer's place from the whole window's HoverHandler (`pointer`): one
//  of its own would keep the hover from the rows and buttons under it.
//
//  Opened without the pointer (qs ipc call ui power / calendar) the panel stays
//  until the pointer has been on it and leaves, or it is toggled again.
// ═══════════════════════════════════════════════════════════════════════════
Item {
    id: root

    required property Panel panel       // on the bottom edge, in the left or right corner
    required property HoverHandler pointer
    property bool busy: false
    signal pointerLeft

    // The panel got lower under the pointer (a month with fewer weeks, the reminder form
    // closed): up to where the pointer is it still counts as on it, until it moves back onto
    // the panel or away. How far up from the bottom it was on the panel last:
    property real pointerUp: 0
    readonly property real slack: Theme.px(12)

    visible: panel.open
    width: visible ? panel.contentW : 0
    height: visible ? (pointerUp > panel.contentH ? pointerUp + slack : panel.contentH) : 0
    x: panel.attachRight ? parent.width - width : 0
    y: parent.height - height
    onVisibleChanged: pointerUp = 0

    readonly property point at: pointer.point.scenePosition
    readonly property bool hovered: visible && pointer.hovered && at.x >= x && at.x < x + width && at.y >= y && at.y < y + height
    onAtChanged: {
        const up = parent.height - at.y;
        if (hovered && up <= panel.contentH)
            pointerUp = up;
    }

    HoverLatch {
        input: root.hovered || root.busy
        onOpenChanged: {
            if (!open)
                root.pointerLeft();
        }
    }
}
