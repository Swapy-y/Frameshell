import QtQuick
import Quickshell.Widgets
import qs
import qs.services
import qs.components
import "../components/shapes.js" as Shapes

// ═══════════════════════════════════════════════════════════════════════════
//  ClipboardPanel.qml - the clipboard history, on the left edge of the screen
//  (hover the middle of the left edge), the twin of the quick note on the
//  right.
//
//  All of it sits on one rounded dark tile, like the calendar and the power menu: the
//  title on top, under it the entries, a thin line between them (modules/PowerMenu.qml).
//
//  Newest first: text (up to three lines, … when there is more)
//  and pictures. Click an entry to copy it again (it moves to the top),
//  middle-click to delete it. Enter copies the one at the top - while you
//  search: the first one found. Scroll for older ones. The history itself is
//  kept by cliphist (services/Clipboard.qml).
//
//  The round magnifier button next to the title opens the search field: it
//  shows only the text entries with what you type in them. So does just typing
//  while the pointer is on the panel (`takesKeys`). While you type the
//  panel stays open; Esc (or a click outside the shell) clears the search and
//  lets it fold again. With "Remove headers" on (Config.removeHeaders, the Settings
//  app's Experimental page) there is no title and no button, only the entries -
//  and the search field over them while you search (by typing).
//
//  What you copy is put at the top in the background, so it is there already when the
//  panel opens; copied while it is open, it pops in and the others slide down.
//  How far the mouse wheel scrolls: Config.scrollStep.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    // true while the pointer touches the hot strip of the frame (set by Overlay.qml)
    property bool hot: false

    // (not while the power menu is open: they share the left edge)
    HoverLatch {
        id: latch
        input: !Ui.powerOpen && (root.hot || panelHover.hovered || Ui.clipboardSearching)
    }

    // out while the latch is (Click to expand: peeking until clicked, components/Panel.qml)
    peekable: true
    hovering: latch.open
    attachLeft: true

    // Like the quick note: as tall as the entries need (the last one has no line), at most
    // Config.noteMaxHeightFraction of the screen (the note's maximum), then it scrolls.
    readonly property real maxHeight: Math.max(minHeight, parent.height * Config.noteMaxHeightFraction)
    contentW: Theme.clipW
    contentH: Shapes.clamp(listTop + list.contentHeight - (rows.count > 0 ? 1 : 0) + pad, minHeight, maxHeight)

    // what is typed in the search field, and the entries shown: all of them, or
    // the text entries that have it in them (any case)
    property string query: ""
    readonly property string needle: query.trim().toLowerCase()
    readonly property var shown: needle === "" ? Clipboard.entries : Clipboard.entries.filter(e => e.kind !== "image" && String(e.text).toLowerCase().indexOf(needle) >= 0)
    onNeedleChanged: list.positionViewAtBeginning()

    // The list shows `rows`, kept in step with `shown` one entry at a time
    // (insert / move / remove) instead of being replaced: entries already on
    // screen stay, and the ones that come and go are animated.
    //
    // Not with ListView's own transitions (add, displaced ...): those move the entries
    // themselves, and one that was pushed out of the list while another change came in
    // was sometimes left where it was, on top of the entry that belongs there, until you
    // scrolled to its real place. Here the list puts every entry where it belongs at once;
    // what you see of it (`shift`, the delegate's `look`) starts where it was and slides
    // there, so however it is interrupted it ends in the right place.
    ListModel {
        id: rows
    }
    // the ones just removed, where they were: only to fade out there
    ListModel {
        id: gone
    }
    Timer {
        id: goneOver
        interval: Theme.durSmall + 50
        onTriggered: gone.clear()
    }

    function syncRows() {
        const wanted = shown;
        // folded away (or no animations): nothing to animate, the list just follows
        const live = visible && Theme.durClose > 0;
        // where each entry is now, in the list's view - in the middle of a slide: where it has got to
        const was = {};
        const fresh = {};
        const atTop = live && list.contentY <= list.originY + 1;
        if (live) {
            for (let i = 0; i < rows.count; i++) {
                const item = list.itemAtIndex(i);
                if (item)
                    was[item.eid] = {
                        y: item.y + item.shift - list.contentY,
                        h: item.height
                    };
            }
        }
        const want = {};
        for (let i = 0; i < wanted.length; i++)
            want[String(wanted[i].key)] = true;
        // gone (deleted, filtered out, pushed out by newer ones)
        for (let i = rows.count - 1; i >= 0; i--) {
            const row = rows.get(i);
            if (want[row.eid])
                continue;
            const at = was[row.eid];
            if (at && at.y + at.h > 0 && at.y < list.height) {
                gone.append({
                    kind: row.kind,
                    body: row.body,
                    path: row.path,
                    iw: row.iw,
                    ih: row.ih,
                    at: at.y
                });
                goneOver.restart();
            }
            rows.remove(i);
        }
        // new ones in, moved ones to their place
        for (let i = 0; i < wanted.length; i++) {
            const e = wanted[i];
            const id = String(e.key);
            let from = -1;
            for (let k = i; k < rows.count; k++) {
                if (rows.get(k).eid === id) {
                    from = k;
                    break;
                }
            }
            if (from >= 0) {
                // copied again: cliphist has it under a new id (and its picture in a new file)
                if (rows.get(from).cid !== String(e.id)) {
                    rows.setProperty(from, "cid", String(e.id));
                    if (e.kind === "image")
                        rows.setProperty(from, "path", String(e.path));
                }
                if (from === i)
                    continue;
                // to the top (clicked): it fades out where it was and pops in there, as something
                // new does, instead of sliding across the text of all the others
                const at = was[id];
                if (i === 0 && live) {
                    if (at && at.y + at.h > 0 && at.y < list.height) {
                        const row = rows.get(from);
                        gone.append({
                            kind: row.kind,
                            body: row.body,
                            path: row.path,
                            iw: row.iw,
                            ih: row.ih,
                            at: at.y
                        });
                        goneOver.restart();
                    }
                    delete was[id];
                    fresh[id] = true;
                }
                rows.move(from, i, 1);
            } else {
                const image = e.kind === "image";
                fresh[id] = true;
                rows.insert(i, {
                    eid: id,
                    cid: String(e.id),
                    kind: String(e.kind),
                    body: image ? "" : String(e.text),
                    path: image ? String(e.path) : "",
                    iw: Number(e.w) || 0,
                    ih: Number(e.h) || 0
                });
            }
        }
        if (!live)
            return;

        // everything to its place now: at the top it stays at the top, and never past the end
        list.forceLayout();
        const end = Math.max(list.originY, list.originY + list.contentHeight - list.height);
        if (atTop) {
            list.positionViewAtBeginning();
        } else if (list.contentY > end) {
            wheel.slide.stop();
            list.contentY = end;
        }
        // ... and the looks from where they were
        for (let i = 0; i < rows.count; i++) {
            const item = list.itemAtIndex(i);
            if (!item)
                continue;
            if (was[item.eid])
                item.slideFrom(was[item.eid].y - (item.y - list.contentY));
            else if (fresh[item.eid])
                item.popIn();
        }
    }

    // (also while it is folded: what you copied is at the top already when it opens)
    onShownChanged: syncRows()
    Component.onCompleted: syncRows()

    onOpenChanged: {
        if (open) {
            Clipboard.refresh();
            list.positionViewAtBeginning();
        } else {
            // folded: the next time it opens without a search (the button again)
            endSearch();
        }
    }

    // Enter: a click on the entry at the top of what is shown (all of them, or what the search
    // found). Pressed as long as the key is down, copied when it is let go. A held key repeats:
    // that is still the same press
    property string enterKey: ""        // the pressed entry's key
    function pressTop() {
        if (enterKey === "" && shown.length > 0)
            enterKey = String(shown[0].key);
    }
    function releaseTop() {
        const key = enterKey;
        enterKey = "";
        if (key !== "")
            Clipboard.copy({
                key: key
            });
    }

    function endSearch() {
        field.text = "";
        Ui.clipboardSearching = false;
        searchOpen = false;
        typed = false;
    }

    // The pointer is on the open panel: it has the keyboard (Overlay.qml asks Hyprland for
    // it, and the window you were in gets it back when the pointer leaves), so what you type
    // goes to the search field - the first letter opens it. Not while something else of the
    // shell has the keyboard (the note's text, a reminder being typed ...).
    readonly property bool takesKeys: open && panelHover.hovered && !Ui.otherPopup
    property bool typed: false          // the search was opened by typing, not with the button
    onTakesKeysChanged: {
        if (takesKeys) {
            field.forceActiveFocus();
        } else if (!searchOpen) {
            field.focus = false;
        } else if (typed && field.text.length === 0) {
            endSearch();                // typed and deleted again: nothing to stay open for
        }
    }

    HoverHandler {
        id: panelHover
    }

    // the tile behind it all: the same air on every side, a little less
    // towards the edge of the screen (edgePad; Theme.edge: the frame's strip on
    // the left, off the screen when frameless)
    readonly property real pad: Theme.sideTilePad
    readonly property real edgePad: Theme.sideTileEdgePad
    readonly property real tileX: Theme.edge + edgePad
    readonly property real tileW: Theme.clipW - Theme.edge - pad - edgePad
    readonly property real inset: Theme.px(12)          // the text and the lines, from the tile's sides
    readonly property real hoverGap: Theme.px(4)        // an entry's highlight, from the lines and the tile's sides
    readonly property color lineColor: Config.divider     // as the power menu's
    readonly property color buttonColor: Config.frameColors.tileButton   // as the circles in the island's tiles
    readonly property color fieldColor: Config.frameColors.tileField    // the search field (as the calendar's fields)
    readonly property color hoverColor: Config.frameColors.tileHover    // the entry under the pointer (as the power menu's)

    // the title row, the tile's first: the button in its middle, then a line
    readonly property real headerPad: Theme.px(9)
    readonly property real headerH: headerPad + searchH + headerPad + 1
    // where the entries start, and the least the panel is high (Remove headers: at the top
    // - under the search field while there is one)
    readonly property real listTop: Config.removeHeaders ? Math.round(Shapes.lerp(pad, pad + headerH, sp)) : pad + headerH
    readonly property real minHeight: Theme.noteMinH - (Config.removeHeaders ? headerH : 0)

    // ── the title and the search ─────────────────────────────────────────
    // Closed: "Clipboard" and a round magnifier button (the island's buttons:
    // a grey circle), the
    // two in the middle. A click widens the circle into a short search field,
    // the title and the field still in the middle together; Esc, folding the
    // panel or leaving the field empty turns it back into the button.
    property bool searchOpen: false
    property real sp: searchOpen ? 1 : 0          // 0 = the button, 1 = the search field
    Behavior on sp {
        Anim {
            duration: Theme.durClose
        }
    }

    readonly property real headerGap: Theme.px(10)
    readonly property real searchH: Theme.px(28)
    readonly property real titleW: Math.ceil(title.width)
    // the title's place: with the button or the field after it, the two in the middle
    // of the tile
    // as long as its "Search" (the magnifier, the word, the same gap after it as before the magnifier)
    readonly property real searchWOpen: Math.min(Theme.px(27) + Math.ceil(placeholder.implicitWidth) + Theme.px(9), tileW - 2 * headerPad - titleW - headerGap)
    readonly property real titleXClosed: tileX + Math.round((tileW - (titleW + headerGap + searchH)) / 2)
    readonly property real titleXOpen: tileX + Math.round((tileW - (titleW + headerGap + searchWOpen)) / 2)

    function openSearch() {
        typed = false;
        searchOpen = true;
        field.forceActiveFocus();
        Ui.clipboardSearching = field.activeFocus;      // (it may have had it already: takesKeys)
    }

    // the tile (h: the panel's height while it changes, so the tile glides along with it)
    Rectangle {
        x: root.tileX
        y: root.pad
        width: root.tileW
        height: root.h - 2 * root.pad
        radius: Theme.sideTileRadius
        color: Config.frameColors.fieldBackground
        antialiasing: true
    }

    // the line under the title row
    Rectangle {
        x: root.tileX + root.inset
        y: root.listTop - 1
        width: root.tileW - 2 * root.inset
        height: 1
        color: root.lineColor
        opacity: Config.removeHeaders ? root.sp : 1
    }

    // the panel's name, like the calendar's month
    Txt {
        id: title
        visible: !Config.removeHeaders
        x: Math.round(Shapes.lerp(root.titleXClosed, root.titleXOpen, root.sp))
        y: Math.round(search.y + (search.height - height) / 2)
        text: "Clipboard"
        font.pixelSize: Theme.px(21)
        font.family: Theme.fontDisplay
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: search
        // (not `visible`: the field in it has the keyboard before it shows)
        opacity: Config.removeHeaders ? root.sp : 1
        // Remove headers: as wide as the tile allows, over the entries
        x: Config.removeHeaders ? root.tileX + root.headerPad : title.x + root.titleW + root.headerGap
        y: root.pad + root.headerPad
        width: Config.removeHeaders ? root.tileW - 2 * root.headerPad : Math.round(Shapes.lerp(root.searchH, root.searchWOpen, root.sp))
        height: root.searchH
        // a circle that turns into a rounded field
        radius: Shapes.lerp(height / 2, Theme.px(9), root.sp)
        antialiasing: true
        // a button's grey, a field's darker one
        color: root.searchOpen ? root.fieldColor : root.buttonColor
        // the button dips when pressed
        scale: root.searchOpen ? 1 : (searchArea.pressed ? 0.9 : 1)

        Behavior on color {
            CAnim {}
        }
        Behavior on scale {
            Anim {
                duration: Theme.durFast
                curve: Theme.curveSpring
            }
        }

        // the button opens the field; on the field: puts the cursor in it (the
        // text itself handles its own clicks)
        MouseArea {
            id: searchArea
            anchors.fill: parent
            enabled: root.searchOpen || !Config.removeHeaders
            hoverEnabled: true
            cursorShape: root.searchOpen ? Qt.IBeamCursor : Qt.PointingHandCursor
            onClicked: root.openSearch()
        }

        // the magnifier: in the middle of the button, at the start of the field
        Icon {
            x: Math.round(Shapes.lerp((root.searchH - width) / 2, Theme.px(9), root.sp))
            y: Math.round((parent.height - height) / 2)
            size: Math.round(Shapes.lerp(Theme.px(14), Theme.px(12), root.sp))
            name: "search"
            color: root.searchOpen ? Config.frameColors.textSecondary : Config.text
        }

        Txt {
            id: placeholder
            x: field.x
            y: Math.round((parent.height - height) / 2)
            visible: field.text.length === 0 && opacity > 0.01
            opacity: Shapes.clamp((root.sp - 0.5) / 0.5, 0, 1)
            text: "Search"
            font.pixelSize: Theme.px(13)
            font.weight: Font.Medium
            color: Config.frameColors.textSecondary
        }

        TextInput {
            id: field
            x: Theme.px(27)
            y: Math.round((parent.height - height) / 2)
            width: Math.max(0, parent.width - x - Theme.px(9))
            opacity: root.searchOpen ? 1 : 0    // (not `visible`: closed it can have the keyboard too, takesKeys)
            enabled: root.searchOpen || root.takesKeys
            clip: true
            font.family: Theme.font
            font.pixelSize: Theme.px(13)
            font.weight: Font.Medium
            color: Config.text
            selectionColor: Config.frameColors.selectionBackground
            selectedTextColor: Config.text
            selectByMouse: true
            activeFocusOnPress: true
            cursorDelegate: Rectangle {
                width: Math.max(1, Theme.px(1.5))
                color: Config.text
                visible: field.activeFocus && root.searchOpen
            }

            onTextChanged: {
                root.query = text;
                // typed with the pointer on the panel: the field opens
                if (text.length > 0 && !root.searchOpen) {
                    root.typed = true;
                    root.searchOpen = true;
                    Ui.clipboardSearching = activeFocus;
                }
            }
            // searching lasts as long as the field has the keyboard (like the quick
            // note); left empty, it turns back into the button
            onActiveFocusChanged: {
                Ui.clipboardSearching = activeFocus && root.searchOpen;
                if (!activeFocus)
                    root.enterKey = "";     // left with Enter down: not copied
                if (!activeFocus && text.length === 0)
                    root.searchOpen = false;
            }
            // Enter (either one)
            Keys.onPressed: event => {
                if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
                    return;
                event.accepted = true;
                if (!event.isAutoRepeat)
                    root.pressTop();
            }
            Keys.onReleased: event => {
                if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
                    return;
                event.accepted = true;
                if (!event.isAutoRepeat)
                    root.releaseTop();
            }
            Keys.onEscapePressed: {
                root.endSearch();
                focus = false;
                // the pointer still on the panel: ready for the next thing you type
                if (root.takesKeys)
                    forceActiveFocus();
            }
        }
    }

    // when searching stops (a click outside the shell ...), drop the text cursor
    Connections {
        target: Ui

        function onClipboardSearchingChanged() {
            if (!Ui.clipboardSearching)
                field.focus = false;
        }
    }

    // nothing to show: a quiet line in the middle of the tile, under the title
    Txt {
        visible: (Clipboard.loaded && Clipboard.entries.length === 0) || (Clipboard.entries.length > 0 && root.shown.length === 0)
        x: root.tileX
        width: root.tileW
        y: Math.round((root.listTop + root.contentH - root.pad - height) / 2)
        horizontalAlignment: Text.AlignHCenter
        text: Clipboard.entries.length === 0 ? "Nothing copied yet" : "No matches"
        color: Config.frameColors.textSecondary
        font.pixelSize: Theme.px(14)
        font.weight: Font.Medium
    }

    // the entries, down to the end of the tile (also while the panel changes its height)
    Item {
        x: root.tileX
        y: root.listTop
        width: root.tileW
        height: Math.max(0, root.h - root.listTop - root.pad)
        clip: true

        // a deleted entry fades out where it was (under the others, which close up over it)
        Repeater {
            model: gone

            EntryLook {
                id: leaving
                required property real at
                y: at
                width: list.width

                Anim on opacity {
                    from: 1
                    to: 0
                    duration: Theme.durSmall
                }
                Anim on scale {
                    from: 1
                    to: 0.9
                    duration: Theme.durSmall
                }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: root.contentH - root.listTop - root.pad
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: false          // scrolled by WheelScroll (below)
            model: rows

            // the entries a screen further up and down are there too (not seen: clipped), so
            // the ones pushed out of the list, or pulled into it, can be seen sliding
            displayMarginBeginning: root.maxHeight
            displayMarginEnd: root.maxHeight

            delegate: Item {
                id: entry
                required property int index
                required property string eid      // its key: stays the same
                required property string cid      // its id in cliphist
                required property string kind
                required property string body
                required property string path
                required property real iw
                required property real ih
                // the entry as services/Clipboard.qml has it (to copy or delete it)
                readonly property var entryData: ({
                        key: eid,
                        id: cid,
                        kind: kind,
                        text: body,
                        path: path,
                        w: iw,
                        h: ih
                    })

                width: list.width
                height: look.height

                // how far from its place you see it: something new pops in (it fades in and
                // grows from a little smaller) while the entries under it slide down to make room
                property real shift: 0
                function slideFrom(d) {
                    if (Math.abs(d - shift) < 0.5)
                        return;                     // it is on its way there already
                    slide.stop();
                    shift = d;
                    slide.start();
                }
                // pressed: its text or picture shrinks to 0.98 (short text: more) while the left
                // button (or Enter, on the top one) is held and springs back when you let go, as the
                // shell's buttons do. The highlight behind it stays as it is
                readonly property bool down: (area.pressedButtons & Qt.LeftButton) !== 0 || root.enterKey === eid

                function popIn() {
                    slide.stop();
                    shift = 0;
                    look.opacity = 0;
                    look.scale = 0.8;
                    pop.restart();
                }
                Anim {
                    id: slide
                    target: entry
                    property: "shift"
                    to: 0
                    duration: Theme.durClose
                    curve: Theme.curveDecel
                }
                SequentialAnimation {
                    id: pop
                    PauseAnimation {
                        duration: Theme.ms(60)
                    }
                    ParallelAnimation {
                        Anim {
                            target: look
                            property: "opacity"
                            to: 1
                            duration: Theme.durSmall
                            curve: Theme.curveDecel
                        }
                        Anim {
                            target: look
                            property: "scale"
                            to: 1
                            duration: Theme.durPop
                            curve: Theme.curveSpring
                        }
                    }
                }

                EntryLook {
                    id: look
                    y: entry.shift
                    width: entry.width
                    kind: entry.kind
                    body: entry.body
                    path: entry.path
                    iw: entry.iw
                    ih: entry.ih

                    contentScale: entry.down ? 0.98 : 1
                    Behavior on contentScale {
                        Anim {
                            duration: Theme.durFast
                            curve: Theme.curveSpring
                        }
                    }

                    // a rounded highlight under the pointer (as the power menu's). Only behind the part
                    // of the entry that shows: scrolled, it is never cut off by the line under the
                    // title or the tile's round corners
                    Rectangle {
                        readonly property real seenY: entry.y + entry.shift - list.contentY     // the entry's, in the view
                        readonly property real from: Math.max(0, -seenY) + root.hoverGap
                        readonly property real to: Math.min(entry.height - 1, list.height - seenY) - root.hoverGap
                        z: -1
                        x: root.hoverGap
                        y: from
                        width: parent.width - 2 * root.hoverGap
                        height: Math.max(0, to - from)
                        radius: Theme.sideTileRadius - root.hoverGap     // follows the tile's corners
                        color: root.hoverColor
                        antialiasing: true
                        opacity: area.containsMouse ? 1 : 0

                        Behavior on opacity {
                            Anim {
                                duration: Theme.durFast
                            }
                        }
                    }

                    // the line under it (none under the last one)
                    Rectangle {
                        visible: entry.index < rows.count - 1
                        x: root.inset
                        anchors.bottom: parent.bottom
                        width: parent.width - 2 * root.inset
                        height: 1
                        color: root.lineColor
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton)
                                Clipboard.remove(entry.entryData);
                            else
                                Clipboard.copy(entry.entryData);
                        }
                    }
                }
            }
        }

        // the wheel over the list: Qt's scrolling, Config.scrollStep px a notch
        Item {
            anchors.fill: parent

            WheelScroll {
                id: wheel
                flickable: list
            }
        }
    }

    // the list is clipped to a square box: a ring in the panel's colour round the tile keeps
    // what is scrolled half out of it (a picture's corner) inside the tile's round corners
    Rectangle {
        x: root.tileX - border.width
        y: root.pad - border.width
        width: root.tileW + 2 * border.width
        height: root.h - 2 * root.pad + 2 * border.width
        radius: Theme.sideTileRadius + border.width
        color: "transparent"
        border.width: root.pad
        border.color: Config.frameColors.background
        antialiasing: true
    }

    // what an entry looks like: its text or its picture
    component EntryLook: Item {
        id: view
        required property string kind
        required property string body
        required property string path
        required property real iw
        required property real ih

        readonly property bool isImage: kind === "image"
        property real contentScale: 1                   // the text / picture only (the press)
        readonly property real pad: Theme.px(12)         // left and right (the panel's `inset`); a picture: all round
        readonly property real textPad: Theme.px(11)     // text: top and bottom

        // pictures: as wide as the text, at most 160 px tall
        readonly property real aspect: isImage && iw > 0 ? ih / iw : 0
        readonly property real picH: isImage ? Math.round(Math.min((width - 2 * pad) * aspect, Theme.px(160))) : 0
        readonly property real picW: isImage ? (aspect > 0 ? Math.round(picH / aspect) : 0) : 0

        height: (isImage ? picH + 2 * pad : textPad + label.height + textPad) + 1      // + the line

        // text: up to three lines, ending in … when there is more
        Txt {
            id: label
            visible: !view.isImage
            // pressed: into the middle of the text itself, not of the whole row (text written
            // from right to left sits on the right)
            transform: Scale {
                readonly property real half: Math.min(label.contentWidth, label.width) / 2
                // 2 % of a short text is hardly a pixel: the smaller it is, the more it shrinks (up
                // to 6 times as much), so the press looks about as strong as on text as wide as the row
                readonly property real size: Math.max(1, 2 * half, label.contentHeight)
                readonly property real boost: Shapes.clamp(Math.pow(label.width / size, 0.7), 1, 6)
                readonly property real pressed: 1 - (1 - view.contentScale) * boost
                origin.x: label.effectiveHorizontalAlignment === Text.AlignRight ? label.width - half : half
                origin.y: label.height / 2
                xScale: pressed
                yScale: pressed
            }
            x: view.pad
            y: view.textPad
            width: view.width - 2 * view.pad
            text: view.body
            textFormat: Text.PlainText
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 3
            elide: Text.ElideRight
            verticalAlignment: Text.AlignTop
            font.pixelSize: Theme.px(16)
            font.weight: Font.Medium
        }

        // picture, with rounded corners
        ClippingRectangle {
            visible: view.isImage
            scale: view.contentScale
            x: Math.round((view.width - width) / 2)
            y: view.pad
            width: view.picW
            height: view.picH
            radius: Theme.px(8)
            color: "transparent"

            Image {
                anchors.fill: parent
                source: view.isImage ? "file://" + view.path : ""
                sourceSize.width: Math.ceil(view.picW * 1.5)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                retainWhileLoading: true        // the same picture from a new file: no blink
                smooth: true
                mipmap: true
            }
        }
    }
}
