import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs
import qs.services
import qs.components
import "../components/shapes.js" as Shapes

// ═══════════════════════════════════════════════════════════════════════════
//  QuickNote.qml - a note that opens on the right edge of the screen (hover
//  the middle of the right edge). It grows with the text, stays centred
//  vertically, and stops at Config.noteMaxHeightFraction of the screen height
//  (then it scrolls). Click into it to type; Esc or clicking elsewhere stops
//  editing. The text is saved automatically (services/Notes.qml). All of it sits on one
//  rounded dark tile, like the clipboard: the title on top, a thin line, the text.
//
//  The round button next to the title: Save (a copy of the note in a text
//  file you pick; the file dialog is zenity's, scripts/note.sh). Ctrl + S does the
//  same while the pointer is on the note or you write in it. With "Remove
//  headers" on (Config.removeHeaders, the Settings app's Experimental page) there
//  is no title and no button, only the note.
//
//  It is shown formatted, like a .md file (render() below):
//    "[ ]" / "[x]"  a checkbox, a click ticks it (without writing in the note)
//    "- " at the start of a line  a bullet point      "->" or "-->"  an arrow
//    "```" before and after       a code block, in JetBrains Mono as it is typed, with a
//                                 button (top right) that copies it ("```bash": a language is not shown or copied)
//  Click into it to write and it is the plain text you typed. That is what is saved, too.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    // true while the pointer touches the hot strip of the frame (set by Overlay.qml)
    property bool hot: false

    HoverLatch {
        id: latch
        // the calendar closes the note right away and keeps it closed while it is open
        input: !Ui.calendarOpen && (root.hot || panelHover.hovered || Ui.noteEditing)
    }

    // out while the latch is (Click to expand: peeking until clicked, components/Panel.qml)
    peekable: true
    hovering: latch.open && !Ui.calendarOpen
    attachRight: true
    resizeDuration: Theme.durFast        // follow typing quickly

    // the tile behind it all, as the clipboard's: the same air on every side, a little
    // less towards the edge of the screen (edgePad; Theme.edge: the
    // frame's strip on the right, off the screen when frameless)
    readonly property real pad: Theme.sideTilePad
    readonly property real edgePad: Theme.sideTileEdgePad
    readonly property real tileW: Theme.noteW - Theme.edge - pad - edgePad
    // the title row, the tile's first: the button in its middle, then a line
    readonly property real buttonSize: Theme.px(28)
    readonly property real headerPad: Theme.px(9)
    readonly property real headerH: headerPad + buttonSize + headerPad + 1
    // where the note starts (Remove headers: at the top), and the panel that much lower
    readonly property real textTop: pad + (Config.removeHeaders ? 0 : headerH)
    readonly property real minHeight: Theme.noteMinH - (Config.removeHeaders ? headerH : 0)
    readonly property real maxHeight: Math.max(minHeight, parent.height * Config.noteMaxHeightFraction)

    // the text, as far from the tile's sides and the line as a clipboard entry's
    readonly property real textPadX: Theme.px(12)
    readonly property real textPadY: Theme.px(11)

    readonly property real textH: editing ? edit.contentHeight : view.height

    contentW: Theme.noteW
    contentH: Shapes.clamp(textTop + 2 * textPadY + textH + pad, minHeight, maxHeight)

    HoverHandler {
        id: panelHover
    }

    // the tile (h: the panel's height while it changes, so the tile glides along with it)
    Rectangle {
        x: root.pad
        y: root.pad
        width: root.tileW
        height: root.h - 2 * root.pad
        radius: Theme.sideTileRadius
        color: Config.frameColors.fieldBackground
        antialiasing: true
    }

    // the line under the title row
    Rectangle {
        visible: !Config.removeHeaders
        x: root.pad + root.textPadX
        y: root.textTop - 1
        width: root.tileW - 2 * root.textPadX
        height: 1
        color: Config.divider    // as the clipboard's and the power menu's
    }

    // "Quick note" and its Save button (the island's round buttons), the two in
    // the middle of the tile
    Item {
        id: header
        visible: !Config.removeHeaders
        readonly property real gap: Theme.px(10)
        x: root.pad + Math.round((root.tileW - width) / 2)
        y: root.pad + root.headerPad
        width: Math.ceil(title.width) + gap + saveButton.width
        height: root.buttonSize

        Txt {
            id: title
            y: Math.round((parent.height - height) / 2)
            text: "Quick note"
            font.pixelSize: Theme.px(21)
            font.family: Theme.fontDisplay
            font.weight: Font.DemiBold
        }

        RingButton {
            id: saveButton
            x: Math.ceil(title.width) + header.gap
            width: root.buttonSize
            icon: "note-save"
            iconSize: Theme.px(16)
            outline: false
            offColor: Config.frameColors.tileButton    // as the circles in the island's tiles
            hoverColor: offColor             // no change under the pointer
            iconColor: Config.text
            onClicked: root.save()
        }
    }

    // ── Formatting ────────────────────────────────────────────────────────
    readonly property bool editing: edit.activeFocus
    // the character under every checkbox, ticked or not (☒ can come from another font and be a
    // little wider: the text after it would move when you tick it). The box itself is drawn.
    readonly property string boxSign: "☐"

    // the note as it is shown while you don't write in it, from top to bottom:
    //   { code: false, text, raw, boxes }   text
    //       text   what is shown
    //       raw    for each of its characters where that is in the note (and its end)
    //       boxes  the checkboxes: at (in `text`), raw + length (in the note), done
    //   { code: true, text, at }            a code block; at: where its text is in the note
    // (kept up while you write, too: the height is right the moment you stop)
    readonly property var shown: split(note)
    property string note: ""            // edit.text, but not halfway through a tick
    property bool ticking: false

    function split(note) {
        const parts = [];
        let from = 0;                           // the first row that is in no part yet
        const fence = /(^|\n)([ \t]*```)([\s\S]*?)```[ \t]*(?=\n|$)/g;
        for (let m = fence.exec(note); m; m = fence.exec(note)) {
            const start = m.index + m[1].length;
            let at = start + m[2].length;
            let code = m[3];
            const first = code.match(/^[ \t]*([\w+#.-]*)[ \t]*\n/);      // the rest of the row with the ```: a language
            if (first && (first[1] === "" || code.substring(first[0].length).trim() !== "")) {
                at += first[0].length;
                code = code.substring(first[0].length);
            } else {
                const spaces = code.match(/^[ \t]*/)[0].length;     // it starts in that row already
                at += spaces;
                code = code.substring(spaces).replace(/\s+$/, "");
            }
            code = code.replace(/\n[ \t]*$/, "");
            if (code.trim() === "")
                continue;                       // nothing in it (yet)
            if (start > from)
                parts.push(render(note.substring(from, start - 1), from));
            parts.push({ code: true, text: code, at: at });
            from = m.index + m[0].length + 1;
        }
        if (parts.length === 0 || from < note.length)
            parts.push(render(note.substring(from), from));
        return parts;
    }

    // `note`: rows of the note, `from`: where they are in it
    function render(note, from) {
        let text = "";
        const raw = [];
        const boxes = [];
        const put = (what, from) => {           // as it is
            for (let i = 0; i < what.length; i++)
                raw.push(from + i);
            text += what;
        };
        const sign = (what, from) => {          // one character for several
            raw.push(from);
            text += what;
        };
        let start = from;
        for (const line of note.split("\n")) {
            if (start > from)
                put("\n", start - 1);
            let i = 0;
            const item = line.match(/^(\s*)- (?=(\[[ xX]\])?)/);
            if (item) {
                put(item[1], start);
                i = item[1].length;
                if (item[2])
                    i += 2;                     // "- [ ]": the box instead of the bullet
                else
                    sign("•", start + i++);
            }
            const signs = /\[[ xX]\]|[☐☒]|-+>/g;
            signs.lastIndex = i;
            for (let m = signs.exec(line); m; m = signs.exec(line)) {
                const at = m.index;
                const end = at + m[0].length;
                const arrow = m[0].endsWith(">");
                // "--->" is no arrow, "a[x]" and "[x](link)" are no boxes
                if (arrow ? m[0].length > 3 : m[0].length === 3 && ((at > 0 && !/\s/.test(line[at - 1])) || line[end] === "("))
                    continue;
                put(line.substring(i, at), start + i);
                const done = /[xX☒]/.test(m[0]);
                if (!arrow)
                    boxes.push({ at: text.length, raw: start + at, length: m[0].length, done: done });
                sign(arrow ? "→" : boxSign, start + at);
                i = end;
            }
            put(line.substring(i), start + i);
            start += line.length + 1;
        }
        raw.push(from + note.length);
        return { code: false, text: text, raw: raw, boxes: boxes };
    }

    // tick a checkbox, or clear it. In between the note has no checkbox there: shown, the box
    // under the pointer would be made anew, and the pointer's shape would flicker
    function tick(box) {
        ticking = true;
        edit.remove(box.raw, box.raw + box.length);
        edit.insert(box.raw, box.done ? "[ ]" : "[x]");
        ticking = false;
        textEdited();
    }

    function textEdited() {
        if (ticking)
            return;
        note = edit.text;
        // one-way: the stored note is loaded once, afterwards edits are saved
        if (synced)
            Notes.edit(note);
    }

    // a code block on the clipboard (as plain text: wl-copy would take some code for a file type
    // of its own, which a text field does not paste)
    function copyCode(code) {
        Quickshell.execDetached(["wl-copy", "--type", "text/plain", "--", code]);
    }

    TextMetrics {
        id: boxMetrics
        font: edit.font
        text: root.boxSign
    }

    // the line breaks (Enter) in the selection: a TextEdit marks only characters, so you would
    // not see these, and an empty row would look unselected. Each gets a mark as wide as a
    // space, at the end of its row (drawn behind `edit`).
    // Selecting upwards looks like selecting downwards: an empty row with the text cursor in
    // it has no mark, the empty row you started from has it instead.
    readonly property var selectedBreaks: {
        const laidOut = [edit.width, edit.contentHeight, edit.font];     // (again when these change)
        const note = edit.text;
        const from = edit.selectionStart;
        const to = edit.selectionEnd;
        const upwards = from < to && edit.cursorPosition === from;
        const emptyRow = i => (i === 0 || note[i - 1] === "\n") && (i === note.length || note[i] === "\n");
        const breaks = [];
        for (let i = from; i < to; i++) {
            if (note[i] === "\n" && !(upwards && i === from && emptyRow(i)))
                breaks.push(edit.positionToRectangle(i));
        }
        if (upwards && emptyRow(to))
            breaks.push(edit.positionToRectangle(to));
        return breaks;
    }

    TextMetrics {
        id: spaceMetrics
        font: edit.font
        text: " "
    }

    // ── Save ──────────────────────────────────────────────────────────────
    // scripts/note.sh shows the "Save As" dialog and prints the file picked; the
    // shell writes the note into it
    function save() {
        if (!picker.running)
            picker.running = true;
    }

    // Ctrl + S: hyprland.lua binds it only while the pointer is on the open note (or you write
    // in it) - so it works without a click into the note, the window you are in keeps the
    // keyboard, and Ctrl + S is its own again as soon as the pointer leaves. Pressed, it comes
    // back as an event: "custom>>frameshell-note save" (as speech to text's Esc).
    readonly property bool takesSave: open && (panelHover.hovered || edit.activeFocus)
    function tellHyprland() {
        if (Hyprland.usingLua)
            Hyprland.dispatch('(frameshell_note or function() return function() end end)("' + (takesSave ? "on" : "off") + '")');
    }
    onTakesSaveChanged: tellHyprland()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "custom" && event.data === "frameshell-note save" && root.takesSave)
                root.save();
        }
    }

    Process {
        id: picker
        command: ["bash", Quickshell.shellPath("scripts/note.sh"), "pick-save"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path.length === 0)
                    return;                 // cancelled
                saveFile.path = path;
                saveFile.setText(edit.text);
            }
        }
    }

    FileView {
        id: saveFile
        preload: false          // only written
        atomicWrites: true
        printErrors: false
    }

    // the note, down to the end of the tile (also while the panel changes its height)
    Item {
        id: card
        x: root.pad
        y: root.textTop
        width: root.tileW
        height: Math.max(0, root.h - root.textTop - root.pad)
        clip: true

        // a long note scrolls right to the tile's edge: cut off at the tile's rounded
        // corners there (components/ShapeMask.qml), so a code block does not show past them
        layer.enabled: tileMask.active
        layer.effect: tileMask.effect
        ShapeMask {
            id: tileMask
            width: card.width
            height: card.height
            active: root.visible && flick.contentHeight > flick.height + 0.5
            path: {
                const w = card.width;
                const h = card.height;
                const r = Math.min(Theme.sideTileRadius, h / 2);
                const t = Config.removeHeaders ? r : 0;     // (else the title row is above it)
                const to = (radius, x, y) => (radius > 0 ? " A" + radius + "," + radius + " 0 0 1 " : " L") + x + "," + y;
                return "M" + t + ",0 L" + (w - t) + ",0" + to(t, w, t) + " L" + w + "," + (h - r) + to(r, w - r, h)
                     + " L" + r + "," + h + to(r, 0, h - r) + " L0," + t + to(t, t, 0) + " Z";
            }
        }

        // a click on the tile around the text puts the cursor in the row beside it:
        // left of a row → its start, right of it → its end, above the text → the
        // first visible row; under the last row → the end of the note. Dragging from
        // there selects, like dragging in the text.
        MouseArea {
            id: cardMouse
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor

            // the place in the note for a point of the tile (null: under the last row)
            function textPos(mx, my) {
                const on = root.editing ? edit : view;
                const p = mapToItem(on, mx, my);
                if (p.y >= root.textH)
                    return null;
                // keep to the rows on screen (the note may be scrolled)
                const scrolled = flick.contentY - root.textPadY;
                const top = Math.max(0, scrolled + 1);
                const bottom = Math.max(top, Math.min(root.textH, scrolled + flick.height) - 1);
                const x = Shapes.clamp(p.x, 0, on.width);
                const y = Shapes.clamp(p.y, top, bottom);
                return on.positionAt(x, y);
            }

            // write from there on
            property point pressedAt
            property bool dragging: false
            function press(mx, my) {
                pressedAt = Qt.point(mx, my);
                dragging = false;
                const pos = textPos(mx, my);        // (first: the text changes as you write in it)
                edit.cursorPosition = pos === null ? edit.length : pos;
                edit.forceActiveFocus();            // (then: it scrolls to the text cursor)
            }
            function drag(mx, my) {
                // not for a click that trembles: the plain text is not quite where the
                // formatted was, so that would select a letter or two
                if (!dragging && Math.abs(mx - pressedAt.x) + Math.abs(my - pressedAt.y) < Theme.px(8))
                    return;
                dragging = true;
                const pos = textPos(mx, my);
                edit.moveCursorSelection(pos === null ? edit.length : pos, TextEdit.SelectCharacters);
            }

            onPressed: mouse => press(mouse.x, mouse.y)
            onPositionChanged: mouse => {
                if (pressed)
                    drag(mouse.x, mouse.y);
            }
        }

        Flickable {
            id: flick
            // as the clipboard's list: from the line to the end of the tile. The air above and
            // under the text (textPadY) scrolls with it
            x: root.textPadX
            width: card.width - 2 * root.textPadX
            height: root.contentH - root.textTop - root.pad
            contentWidth: width
            contentHeight: root.textH + 2 * root.textPadY
            // (formatted it can be less: not past its end)
            onContentHeightChanged: contentY = Shapes.clamp(contentY, 0, Math.max(0, contentHeight - height))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: false          // scrolled by WheelScroll (below) and by the text cursor

            // (r: in the text; with textPadY of air above and under it)
            function ensureVisible(r) {
                const end = r.y + r.height + 2 * root.textPadY;
                if (contentY >= r.y)
                    contentY = r.y;
                else if (contentY + height <= end)
                    contentY = end - height;
            }

            // the selection's mark on line breaks
            Repeater {
                model: root.editing ? root.selectedBreaks : []

                Rectangle {
                    required property var modelData
                    x: modelData.x
                    y: root.textPadY + modelData.y
                    width: spaceMetrics.advanceWidth
                    height: modelData.height
                    color: edit.selectionColor
                }
            }

            TextEdit {
                id: edit
                y: root.textPadY
                width: flick.width
                opacity: root.editing ? 1 : 0       // (else `view` is what you see)
                color: Config.text
                selectionColor: Config.frameColors.selectionBackground
                selectedTextColor: Config.text
                // the clipboard entries' text: the shell font, Medium, 16 px
                font.family: Theme.font
                font.pixelSize: Theme.px(16)
                font.weight: Font.Medium
                font.features: ({ "calt": 0 })      // (Inter draws "->" as an arrow by itself)
                renderType: Text.QtRendering
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                selectByMouse: true
                persistentSelection: false
                activeFocusOnPress: true
                cursorDelegate: Rectangle {
                    width: Math.max(1, Theme.px(1.5))
                    color: Config.text
                    visible: edit.activeFocus
                }

                onTextChanged: root.textEdited()
                onCursorRectangleChanged: {
                    if (root.editing)
                        flick.ensureVisible(cursorRectangle);
                }

                // editing lasts exactly as long as the editor has the keyboard; losing it
                // (click elsewhere, another window takes focus) lets the panel fold again
                onActiveFocusChanged: {
                    Ui.noteEditing = activeFocus;
                    if (activeFocus)
                        flick.ensureVisible(cursorRectangle);
                }

                Keys.onEscapePressed: {
                    Ui.noteEditing = false;
                    focus = false;
                }
            }

            // a click into the formatted note (below): write there (and drag to select, like in
            // the text). Under it: its checkboxes and buttons come first
            MouseArea {
                id: viewMouse
                anchors.fill: view
                visible: !root.editing || pressed
                cursorShape: Qt.IBeamCursor
                onPressed: mouse => {
                    const p = mapToItem(cardMouse, mouse.x, mouse.y);
                    cardMouse.press(p.x, p.y);
                }
                onPositionChanged: mouse => {
                    const p = mapToItem(cardMouse, mouse.x, mouse.y);
                    if (pressed)
                        cardMouse.drag(p.x, p.y);
                }
            }

            // the note formatted, while you don't write in it: its parts (`shown`) one under the other
            Item {
                id: view
                y: root.textPadY
                width: flick.width
                height: startOf(root.shown.length) - gap
                visible: !root.editing

                readonly property real gap: Theme.px(8)         // above and below a code block
                // how high each part is (they say so themselves), and where one starts
                property var heights: []
                function setHeight(index, h) {
                    if (heights[index] === h)
                        return;
                    const all = heights.slice();
                    all[index] = h;
                    heights = all;
                }
                function startOf(index) {
                    let y = 0;
                    for (let i = 0; i < index; i++)
                        y += (heights[i] ?? 0) + gap;
                    return y;
                }

                // the place in the note for a point
                function positionAt(px, py) {
                    let i = root.shown.length - 1;
                    while (i > 0 && py < startOf(i))
                        i--;
                    return parts.itemAt(i).positionAt(px, py - startOf(i));
                }

                Repeater {
                    id: parts
                    model: root.shown.length

                    Item {
                        id: part
                        required property int index
                        readonly property var info: root.shown[index] ?? ({ code: false, text: "", raw: [0], boxes: [] })

                        y: view.startOf(index)
                        width: view.width
                        height: info.code ? block.height : words.contentHeight
                        onHeightChanged: view.setHeight(index, height)
                        Component.onCompleted: view.setHeight(index, height)

                        function positionAt(px, py) {
                            if (!info.code)
                                return info.raw[words.positionAt(px, py)];
                            const p = mapToItem(firstRow, px, py);
                            if (p.y < firstRow.height || !block.more)
                                return info.at + Math.min(block.rowEnd, firstRow.positionAt(p.x, Shapes.clamp(p.y, 0, firstRow.height - 1)));
                            return info.at + block.otherStart + otherRows.positionAt(p.x, p.y - firstRow.height);
                        }

                        // ── text ──
                        TextEdit {
                            id: words
                            width: parent.width
                            visible: !part.info.code
                            enabled: false
                            readOnly: true
                            text: part.info.code ? "" : part.info.text
                            color: edit.color
                            font: edit.font
                            renderType: edit.renderType
                            wrapMode: edit.wrapMode
                            textFormat: TextEdit.PlainText
                        }

                        // where the checkboxes are
                        readonly property var boxes: {
                            const laidOut = [words.width, words.contentWidth, words.contentHeight, words.font];     // (again when these change)
                            return !info.code && words.text === info.text ? info.boxes.map(b => {
                                const r = words.positionToRectangle(b.at);
                                return { box: b, done: b.done, x: r.x, y: r.y, height: r.height };
                            }) : [];
                        }

                        // the checkboxes, drawn over their characters (those come from another font on
                        // every system)
                        Repeater {
                            model: root.editing ? 0 : part.boxes.length

                            Rectangle {
                                id: box
                                required property int index
                                readonly property var info: part.boxes[index] ?? ({ box: null, done: false, x: 0, y: 0, height: 0 })

                                x: info.x
                                y: info.y
                                width: Math.ceil(boxMetrics.advanceWidth)
                                height: info.height
                                color: Config.frameColors.fieldBackground

                                Rectangle {
                                    id: square
                                    anchors.centerIn: parent
                                    width: Theme.px(14)
                                    height: width
                                    radius: Theme.px(4)
                                    antialiasing: true
                                    color: box.info.done ? Config.text : "transparent"
                                    border.width: box.info.done ? 0 : Math.max(1, Theme.px(1.5))
                                    border.color: Config.text

                                    Shape {
                                        anchors.fill: parent
                                        visible: box.info.done
                                        preferredRendererType: Shape.CurveRenderer

                                        ShapePath {
                                            strokeColor: Config.frameColors.fieldBackground
                                            strokeWidth: Math.max(1, Theme.px(1.8))
                                            fillColor: "transparent"
                                            capStyle: ShapePath.RoundCap
                                            joinStyle: ShapePath.RoundJoin
                                            startX: square.width * 0.26
                                            startY: square.height * 0.52
                                            PathLine {
                                                x: square.width * 0.44
                                                y: square.height * 0.70
                                            }
                                            PathLine {
                                                x: square.width * 0.75
                                                y: square.height * 0.33
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.leftMargin: -Theme.px(3)
                                    anchors.rightMargin: -Theme.px(3)
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Qt.callLater(root.tick, box.info.box)       // (after the click: the boxes are made anew)
                                }
                            }
                        }

                        // ── a code block ──
                        // its first row ends before the button, the others have the whole width
                        Rectangle {
                            id: block
                            readonly property real pad: Theme.px(10)
                            readonly property string source: part.info.code ? part.info.text : ""
                            readonly property string line: source.split("\n")[0]
                            // where the first row ends in `source`: with its line, or where that wraps
                            readonly property int rowEnd: {
                                const laidOut = [firstRow.text, firstRow.width, firstRow.contentWidth, firstRow.contentHeight, firstRow.font];     // (again when these change)
                                let low = 0;
                                let high = line.length;
                                if (firstRow.lineCount < 2)
                                    return high;
                                while (low < high) {
                                    const i = Math.floor((low + high) / 2);
                                    if (firstRow.positionToRectangle(i).y > 0)
                                        high = i;
                                    else
                                        low = i + 1;
                                }
                                return low;
                            }
                            readonly property int otherStart: rowEnd < line.length ? rowEnd : line.length + 1
                            readonly property bool more: rowEnd < source.length

                            visible: part.info.code
                            width: parent.width
                            height: 2 * pad + firstRow.height + (more ? otherRows.contentHeight : 0)
                            radius: Theme.px(10)
                            color: Config.frameColors.tileField
                            antialiasing: true

                            TextEdit {
                                id: firstRow
                                x: block.pad
                                y: block.pad
                                width: copyButton.x - x
                                height: lineCount > 1 ? positionToRectangle(block.rowEnd).y : contentHeight
                                clip: true              // (the rest of a line that wraps: in `otherRows`)
                                enabled: false
                                readOnly: true
                                text: block.line
                                color: Config.text
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.px(14)
                                font.features: ({ "calt": 0 })      // as it is typed: no "->" drawn as an arrow
                                renderType: edit.renderType
                                wrapMode: TextEdit.Wrap
                                textFormat: TextEdit.PlainText
                            }

                            TextEdit {
                                id: otherRows
                                x: block.pad
                                y: firstRow.y + firstRow.height
                                width: block.width - 2 * block.pad
                                visible: block.more
                                enabled: false
                                readOnly: true
                                text: block.source.substring(block.otherStart)
                                color: firstRow.color
                                font: firstRow.font
                                renderType: firstRow.renderType
                                wrapMode: firstRow.wrapMode
                                textFormat: TextEdit.PlainText
                            }

                            // at the end of the first row: copies the block
                            RingButton {
                                id: copyButton
                                x: block.width - width - Theme.px(6)
                                y: block.pad + Math.round((firstRow.height - height) / 2)
                                width: Theme.px(25)
                                icon: "copy"
                                iconSize: Theme.px(15)      // (13 px of it drawn: the same air above and below in a block of one row)
                                outline: false
                                offColor: block.color        // just the icon
                                hoverColor: offColor
                                iconColor: Config.text
                                onClicked: root.copyCode(part.info.text)
                            }
                        }
                    }
                }
            }

            Txt {
                y: root.textPadY
                visible: edit.text.length === 0 && !edit.activeFocus
                text: "Click to write a note…"
                color: Config.frameColors.textTertiary
                font.pixelSize: Theme.px(16)
                font.weight: Font.Medium
            }
        }

        // the wheel over the text: Qt's scrolling, Config.scrollStep px a notch
        Item {
            anchors.fill: flick

            WheelScroll {
                flickable: flick
            }
        }
    }

    // load the stored note into the editor once
    property bool synced: false

    function sync() {
        if (Notes.loaded && !synced) {
            edit.text = Notes.text;
            synced = true;
        }
    }

    Component.onCompleted: {
        sync();
        tellHyprland();         // (a reload with the pointer on it: Ctrl + S is free again)
    }

    Connections {
        target: Notes

        function onLoadedChanged() {
            root.sync();
        }
    }

    // when editing stops, drop the text cursor
    Connections {
        target: Ui

        function onNoteEditingChanged() {
            if (!Ui.noteEditing)
                edit.focus = false;
        }
    }
}
