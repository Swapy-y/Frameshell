import QtQuick
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  OnScreenKeyboard.qml - the on-screen keyboard: an English (US) keyboard that
//  grows up out of the dock in the middle of the bottom edge, like the shell's
//  other panels (components/Panel.qml): black like the frame, rounded top corners,
//  concave ears where it meets the bar, the keys on one rounded dark tile like the
//  other panels' content. In notch mode (the dock is a notch,
//  Store.dockNotch) it grows out of the bottom edge round the dock's notch, the
//  dock's apps under the keys; with the dock hidden (auto hide, Disable dock)
//  straight out of the bottom edge. It rides up and down with the dock as it comes
//  out and goes.
//
//  There is no shortcut for it: it is opened on the lock screen or the login
//  screen (their power menu, "Keyboard") and stays on after you log in with it.
//  Its key left of the arrows hides it.
//
//  It is drawn in the overlay (Overlay.qml) on the screen with the focused window;
//  what the keys do is services/Osk.qml, the keys themselves components/osk.js
//  (drawn by components/OskKeys.qml). The keyboard never takes the focus and is
//  not a window Hyprland tiles: everything beside it stays clickable, so click the
//  window you want to type into, then the keys.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    property string screenName: ""          // the screen of this overlay
    // how far the dock comes up from the bottom edge (Overlay.qml's dockTop: the bar, the
    // notch, or only the frame while it hides): the keys sit on top of it
    property real dockTop: Theme.bar
    // notch mode: how wide the dock's notch is - the keyboard is never narrower, so the
    // notch stays inside it
    property real dockNotchW: 0

    open: Osk.open && Osk.screenName === screenName
    attachBottom: true
    // it follows the dock at once (the dock has its own animation)
    resizeDuration: 0

    readonly property real unit: Theme.px(46)          // one key and the gap after it
    readonly property real gap: Theme.px(6)
    readonly property real keyH: Theme.px(44)
    readonly property real pad: Theme.px(10)           // round the tile (above the dock too)
    readonly property real inset: Theme.px(10)         // from the tile's sides to the keys
    readonly property real keysW: Osk.unitsWide * unit - gap
    readonly property real keysH: Osk.rows.length * keyH + (Osk.rows.length - 1) * gap

    contentW: Math.max(keysW + 2 * (pad + inset), dockNotchW)
    contentH: pad + keysH + 2 * inset + pad + dockTop

    // the tile behind the keys
    Rectangle {
        x: Math.round((root.w - width) / 2)
        y: root.pad
        width: root.keysW + 2 * root.inset
        height: root.keysH + 2 * root.inset
        radius: Theme.tileRadius
        color: Config.frameColors.cardBackground
        antialiasing: true
    }

    // the keys, in the middle of the panel above the dock (components/OskKeys.qml)
    OskKeys {
        x: Math.round((root.w - width) / 2)
        y: root.pad + root.inset
        width: root.keysW
        height: root.keysH
        unit: root.unit
        gap: root.gap
        keyH: root.keyH
        shift: Osk.shift
        caps: Osk.caps
        ctrl: Osk.ctrl
        alt: Osk.alt
        superOn: Osk.superOn
        active: root.open
        onKeyPressed: key => Osk.press(key)
        onKeyReleased: Osk.release()
    }
}
