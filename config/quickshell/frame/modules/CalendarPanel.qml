import QtQuick
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  CalendarPanel.qml - calendar that opens from the bottom-right corner when
//  the date in the bar is clicked. It stays while the pointer is on it
//  (components/PanelKeep.qml), like the quick note.
//
//  All of it sits on a rounded dark tile, like the open island's
//  (components/IslandTile.qml), down to the bar.
//
//  The month and year on the left, the round ‹ › buttons of the island on the
//  right (or the mouse wheel over the month) change the month; clicking the
//  month name jumps back to today. Under the weekday names a thin line, then the
//  days. The month is only as tall as it needs: 4, 5 or 6 weeks. Today is a white
//  circle with a dark number. Changing the month slides the days in from the
//  direction you moved.
//
//  Reminders (services/Reminders.qml): a day with reminders has a dot under its
//  number in each reminder's colour (up to three). The reminders of the day picked
//  (today, until another day is clicked: a grey circle as big as today's) are listed
//  right under the month - a bar in their colour, the title, the time, "Every month" -
//  and the panel is only as tall as they need (no reminders: the month alone). Moving
//  to another month picks today if it is in it, else the 1st (as Apple's calendar does).
//  The small round + next to ‹ › adds one to the day picked: a small form under the
//  month, straight on the tile (no card of its own, no outline, no buttons): the title, the
//  time of the notification (type it, or scroll / Up / Down over the hours and minutes;
//  AM / PM with the 12-hour clock), the colour and "Every month on the 14th". Enter
//  saves it; Esc or the + (a × meanwhile) closes the form. Click a reminder to change
//  it (Enter saves the change); the bin that shows under the pointer deletes it.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    open: Ui.calendarOpen
    attachBottom: true
    attachRight: true

    // 0 = this month, -1 = last month ...
    property int monthOffset: 0

    // quick slide of the days when the month changes
    property int _lastOffset: 0
    property real slide: 0
    onMonthOffsetChanged: {
        const dir = monthOffset > _lastOffset ? 1 : -1;
        _lastOffset = monthOffset;
        slide = dir * Theme.px(14);
        monthAnim.restart();
        // the day picked follows the month shown: today if it is in it, else the 1st
        cancelForm();
        if (selected.getFullYear() !== shownMonth.getFullYear() || selected.getMonth() !== shownMonth.getMonth())
            selected = today.getFullYear() === shownMonth.getFullYear() && today.getMonth() === shownMonth.getMonth() ? dayOnly(today) : shownMonth;
    }

    ParallelAnimation {
        id: monthAnim
        NumberAnimation {
            target: root
            property: "slide"
            to: 0
            duration: Theme.durSmall
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveDecel
        }
        NumberAnimation {
            target: days
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.durSmall
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveStandard
        }
    }
    readonly property var today: Clock.date
    readonly property var shownMonth: new Date(today.getFullYear(), today.getMonth() + monthOffset, 1)

    // the day picked: its reminders show under the month (today until another is clicked)
    property var selected: dayOnly(new Date())

    function dayOnly(d) {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate());
    }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    readonly property bool selectedIsToday: sameDay(selected, today)

    // pick a day: its reminders show under the month (one of the month before / after
    // shows that month)
    function select(d) {
        cancelForm();
        selected = dayOnly(d);
        monthOffset = (d.getFullYear() - today.getFullYear()) * 12 + d.getMonth() - today.getMonth();
    }

    // opening, it shows this month and today's reminders; closing, an open form is dropped
    onOpenChanged: {
        if (open) {
            monthOffset = 0;
            selected = dayOnly(new Date());
        } else {
            cancelForm();
        }
    }

    // Weeks needed by the shown month (Monday first).
    readonly property int lead: (shownMonth.getDay() + 6) % 7
    readonly property int daysInMonth: new Date(shownMonth.getFullYear(), shownMonth.getMonth() + 1, 0).getDate()
    readonly property int weeks: Math.ceil((lead + daysInMonth) / 7)

    // Day cells; days of the neighbouring months are dimmed.
    readonly property var cells: {
        const first = shownMonth;
        const list = [];
        for (let i = 0; i < weeks * 7; i++) {
            const d = new Date(first.getFullYear(), first.getMonth(), 1 - lead + i);
            list.push({
                date: d,
                day: d.getDate(),
                inMonth: d.getMonth() === first.getMonth(),
                today: d.getFullYear() === today.getFullYear() && d.getMonth() === today.getMonth() && d.getDate() === today.getDate()
            });
        }
        return list;
    }

    readonly property real colW: Theme.px(46)
    readonly property real cellH: Theme.px(42)
    readonly property real circleSize: Theme.px(32)
    readonly property real circleMid: Theme.px(17)          // the middle of a day's circle, from the top of its cell
    readonly property real dotSize: Theme.px(5)
    readonly property real dotMid: Theme.px(37)             // ... and of its reminder dots
    readonly property real gridTop: airTop + Theme.px(97)
    readonly property real gridH: weeks * cellH
    readonly property real gridW: 7 * colW
    readonly property real headerMid: airTop + Theme.px(39)          // the middle of the month / year line
    readonly property real navSize: Theme.px(32)
    // the month's name, the round buttons and the line start / end where the circles of the
    // first / last day of a week do
    readonly property real sideIn: Math.round((colW - circleSize) / 2)

    // the tile behind it all: the same air on its left, top and right (Theme.edge: the frame's
    // strip there, off the screen when frameless), and under it the bar (`under`)
    readonly property real pad: Theme.px(10)
    // the tile (and everything on it) sits this much further right - the panel keeps its width
    // (as the power menu's tile, PowerMenu.qml) - and has this much more air above it
    readonly property real nudge: Theme.px(2)
    readonly property real airTop: Theme.px(2)
    // (the bar's height: the date sits there - notch mode: the corner block. Disable dock,
    // Store.dockDisabled: no date - the frame and the same air as beside it)
    readonly property real under: Store.dockDisabled ? Theme.frame + pad : Theme.bar
    // on the tile, a little lighter than in the rest of the frame (there they are its colour)
    readonly property color buttonColor: Config.frameColors.tileButton       // the round buttons: as the circles in the island's tiles
    readonly property color fieldColor: Config.frameColors.tileField       // the time's fields
    readonly property color fieldHoverColor: Config.frameColors.tileFieldHover
    readonly property color lineColor: Config.divider

    // the day picked's reminders, right under the month (20 px from the last row's
    // numbers to a reminder's bar: they start a little inside the last row's cells,
    // the days stay on top there - z below); the form's title 30 px under the numbers
    // (its row starts inside the last row's cells too: nothing of it is drawn there)
    readonly property real bodyTop: gridTop + gridH - Theme.px(8)
    readonly property real formTop: gridTop + gridH - Theme.px(6)
    readonly property real rowH: Theme.px(46)
    readonly property int maxRows: 4
    readonly property var dayItems: Reminders.forDay(selected)
    readonly property real listH: Math.min(dayItems.length, maxRows) * rowH
    readonly property real formBlockH: formCard.height
    readonly property bool bodyShown: formOpen || dayItems.length > 0
    readonly property real bodyEnd: formOpen ? formTop + formBlockH : bodyTop + listH

    // size follows the content: header + weekday row + the weeks of this month (+ reminders)
    contentW: Theme.px(360)
    contentH: (bodyShown ? bodyEnd + Theme.px(8) : gridTop + gridH + Theme.px(5)) + under

    // centred in what you see of it: less the frame on its right (frameless, the part
    // of the panel off the screen: it moves out into the frame's place, Theme.frameShift)
    readonly property real gridX: Math.round((contentW - gridW) / 2 - Theme.edge / 2) + nudge

    // the tile (w / h: the panel's size while it changes, so the tile glides along with it)
    Rectangle {
        x: root.pad + root.nudge
        y: root.pad + root.airTop
        width: root.w - Theme.edge - 2 * root.pad
        height: root.h - root.pad - root.airTop - root.under
        radius: Theme.tileRadius
        color: Config.frameColors.cardBackground
        antialiasing: true
    }

    // the mouse wheel over the month changes the month
    Item {
        width: root.contentW
        height: root.gridTop + root.gridH

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.monthOffset += event.angleDelta.y > 0 ? -1 : 1
        }
    }

    // Clarity City's digits are not drawn in the middle of their own width (a 1
    // has more room on its right, a 6 on its left). Their side spacings (in
    // 1/1000 of the font size) let each number be centred by what you see, so
    // today's number sits exactly in the middle of its circle. Qt itself only
    // reports this to the nearest whole pixel, too coarse for that.
    readonly property var digitSides: ({
            "regular": {
                "left": [60, 20, 34, 30, 27, 55, 63, 22, 59, 50],
                "right": [60, 105, 57, 63, 27, 52, 50, 28, 60, 63]
            },
            "medium": {
                "left": [56, 21, 36, 29, 28, 50, 59, 24, 55, 47],
                "right": [56, 98, 55, 59, 28, 50, 47, 29, 56, 59]
            },
            "semibold": {
                "left": [52, 22, 37, 28, 29, 45, 54, 26, 51, 44],
                "right": [52, 91, 52, 53, 29, 46, 44, 30, 51, 54]
            }
        })
    function inkShift(text, weight, size) {            // weight: "regular", "medium" or "semibold"
        const t = digitSides[weight];
        const first = parseInt(text.charAt(0));
        const last = parseInt(text.charAt(text.length - 1));
        if (Theme.font !== "Clarity City" || isNaN(first) || isNaN(last))
            return 0;
        return (t.right[last] - t.left[first]) / 2 * size / 1000;
    }

    // October 2026 (the month white, the year grey), left
    Row {
        id: header
        x: root.gridX + root.sideIn
        y: Math.round(root.headerMid - height / 2)
        spacing: Theme.px(6)

        Txt {
            text: Qt.formatDate(root.shownMonth, "MMMM")
            font.pixelSize: Theme.px(19)
            font.weight: Font.DemiBold
        }
        Txt {
            text: root.shownMonth.getFullYear()
            font.pixelSize: Theme.px(19)
            font.weight: Font.Medium
            color: Config.frameColors.textSecondary
        }
    }
    MouseArea {
        x: header.x
        y: header.y
        width: header.width
        height: header.height
        cursorShape: Qt.PointingHandCursor
        // back to today (the day shown under the month too, if one is)
        onClicked: {
            root.cancelForm();
            root.monthOffset = 0;
            root.selected = root.dayOnly(new Date());
        }
    }

    // + a reminder on the day picked, then ‹ › the month before / after, right (the
    // island's round buttons: a soft grey circle with a white icon)
    Row {
        x: root.gridX + root.gridW - root.sideIn - width
        y: Math.round(root.headerMid - root.navSize / 2)
        spacing: Theme.px(8)

        RingButton {
            width: root.navSize
            icon: "plus"
            iconSize: Theme.px(16)                       // as the arrows
            outline: false
            offColor: root.buttonColor
            hoverColor: offColor
            iconColor: Config.text
            rotation: root.formOpen ? 45 : 0             // a × while the form is open
            onClicked: root.formOpen ? root.cancelForm() : root.openNew()

            Behavior on rotation {
                Anim {
                    duration: Theme.durSmall
                    curve: Theme.curveStandard
                }
            }
        }

        RingButton {
            width: root.navSize
            icon: "chev-left"
            iconSize: Theme.px(16)
            outline: false
            offColor: root.buttonColor
            hoverColor: offColor             // no change under the pointer
            iconColor: Config.text
            onClicked: root.monthOffset--
        }
        RingButton {
            width: root.navSize
            icon: "chev-right"
            iconSize: Theme.px(16)
            outline: false
            offColor: root.buttonColor
            hoverColor: offColor             // no change under the pointer
            iconColor: Config.text
            onClicked: root.monthOffset++
        }
    }

    // Mo Tu We Th Fr Sa Su (small, grey) and a thin line under them
    Row {
        x: root.gridX
        y: root.airTop + Theme.px(69)

        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

            Txt {
                required property string modelData
                width: root.colW
                height: Theme.px(16)
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: Theme.px(12)
                font.weight: Font.Medium
                color: Config.frameColors.textSecondary
            }
        }
    }
    Rectangle {
        x: root.gridX + root.sideIn
        y: root.airTop + Theme.px(91)
        width: root.gridW - 2 * root.sideIn
        height: 1
        color: root.lineColor
    }

    // the days
    Grid {
        id: days
        x: root.gridX
        y: root.gridTop + root.slide
        z: 1                    // over the top of the reminders: clicks and dots stay the days'
        columns: 7

        Repeater {
            model: root.cells

            Item {
                id: cell
                required property var modelData
                readonly property bool picked: root.sameDay(modelData.date, root.selected)
                // the colours of its reminders (one dot each, at most three)
                readonly property var dots: Reminders.dotsOn(modelData.date)
                width: root.colW
                height: root.cellH

                // a soft circle under the pointer; a grey one round the day picked - as big as
                // today's, in a grey light enough that its edge doesn't sink into the black
                Rectangle {
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round(root.circleMid - height / 2)
                    width: root.circleSize
                    height: width
                    radius: width / 2
                    visible: !cell.modelData.today
                    color: cell.picked ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.06)
                    opacity: cell.picked || dayArea.containsMouse ? 1 : 0

                    Behavior on opacity {
                        Anim {
                            duration: Theme.durFast
                        }
                    }
                }

                // white circle behind today's number; it pops in when the calendar opens
                Rectangle {
                    id: marker
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round(root.circleMid - height / 2)
                    width: root.circleSize
                    height: width
                    radius: width / 2
                    color: Config.text
                    visible: cell.modelData.today

                    NumberAnimation {
                        id: markerPop
                        target: marker
                        property: "scale"
                        from: 0.5
                        to: 1
                        duration: Theme.durSmall
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.curveSpring
                    }
                }

                Connections {
                    target: root

                    function onOpenChanged() {
                        if (root.open && cell.modelData.today)
                            markerPop.restart();
                    }
                }

                // the number is centred by its ink (the visible digits) from top to
                // bottom, not by its line box (which has room for letters below the
                // line), so today's number sits exactly in the middle of the circle
                TextMetrics {
                    id: dayInk
                    font: dayText.font
                    text: dayText.text
                }
                Txt {
                    id: dayText
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: root.inkShift(text, cell.modelData.today ? "semibold" : "medium", font.pixelSize)
                    y: root.circleMid - (baselineOffset + dayInk.tightBoundingRect.y + dayInk.tightBoundingRect.height / 2)
                    verticalAlignment: Text.AlignTop
                    text: cell.modelData.day
                    font.pixelSize: Theme.px(15)
                    font.weight: cell.modelData.today ? Font.DemiBold : Font.Medium
                    // today: dark number on the white circle; the day picked: white
                    color: cell.modelData.today ? Config.frameColors.background : (cell.modelData.inMonth || cell.picked ? Config.text : Config.frameColors.textTertiary)
                }

                // its reminders: a dot in each colour, under the number (and under today's circle)
                Row {
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round(root.dotMid - root.dotSize / 2)
                    spacing: Theme.px(3)
                    opacity: cell.modelData.inMonth ? 1 : 0.45

                    Repeater {
                        model: cell.dots

                        Rectangle {
                            required property string modelData
                            width: root.dotSize
                            height: width
                            radius: width / 2
                            color: modelData
                        }
                    }
                }

                MouseArea {
                    id: dayArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.select(cell.modelData.date)
                }
            }
        }
    }

    // ── the day picked's reminders, right under the month ────────────────
    Item {
        id: dayList
        x: root.gridX
        y: root.bodyTop
        width: root.gridW
        height: root.listH
        visible: opacity > 0.01
        opacity: !root.formOpen && root.dayItems.length > 0 ? 1 : 0

        Behavior on opacity {
            Anim {
                duration: Theme.durSmall
            }
        }

        ListView {
            id: list
            anchors.fill: parent
            model: root.dayItems
            clip: true
            interactive: false          // the wheel: WheelScroll (below)
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: row
                required property var modelData
                width: list.width
                height: root.rowH

                HoverHandler {
                    id: rowHover
                }

                // a soft card under the pointer
                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: Theme.px(2)
                    anchors.bottomMargin: Theme.px(2)
                    radius: Theme.px(10)
                    color: Qt.rgba(1, 1, 1, 0.05)
                    opacity: rowHover.hovered ? 1 : 0

                    Behavior on opacity {
                        Anim {
                            duration: Theme.durFast
                        }
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openEdit(row.modelData)
                }

                // its colour: a short rounded bar, as in Apple's calendar
                Rectangle {
                    x: Theme.px(10)
                    y: Math.round((parent.height - height) / 2)
                    width: Theme.px(4)
                    height: Theme.px(28)
                    radius: width / 2
                    color: Reminders.colorOf(row.modelData.color)
                }

                Column {
                    x: Theme.px(24)
                    y: Math.round((parent.height - height) / 2)
                    width: parent.width - x - Theme.px(40)
                    spacing: Theme.px(1)

                    Txt {
                        width: parent.width
                        text: row.modelData.title
                        elide: Text.ElideRight
                        font.pixelSize: Theme.px(14)
                        font.weight: Font.Medium
                    }
                    Txt {
                        width: parent.width
                        text: Reminders.timeText(row.modelData.time) + (row.modelData.monthly ? "  ·  Every month" : "")
                        elide: Text.ElideRight
                        font.pixelSize: Theme.px(12)
                        font.weight: Font.Medium
                        color: Config.frameColors.textSecondary
                    }
                }

                // the bin, under the pointer: deletes it
                Item {
                    x: parent.width - width - Theme.px(6)
                    y: Math.round((parent.height - height) / 2)
                    width: Theme.px(28)
                    height: width
                    opacity: rowHover.hovered ? 1 : 0

                    Behavior on opacity {
                        Anim {
                            duration: Theme.durFast
                        }
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "bin"
                        size: Theme.px(14)
                        color: binArea.containsMouse ? Config.frameColors.warning : Config.frameColors.textSecondary
                    }

                    MouseArea {
                        id: binArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Reminders.remove(row.modelData.id)
                    }
                }
            }
        }

        // the wheel over the list (more than four reminders)
        Item {
            anchors.fill: list

            WheelScroll {
                flickable: list
            }
        }
    }

    // ── adding / changing a reminder ──────────────────────────────────────
    property bool formOpen: false
    property string editId: ""                  // "" = a new one
    property int fTime: Reminders.defaultTime
    property string fColor: Reminders.defaultColor
    property bool fMonthly: false
    readonly property bool canSave: titleInput.text.trim().length > 0

    // Only typing in the form takes the keyboard (Ui.calendarTyping: the grab in Overlay.qml), and
    // keeps the calendar open meanwhile, as writing does with the quick note. When it ends some
    // other way (another workspace) and the pointer is on the calendar, the form stays as it is: a
    // click into it goes on typing.
    readonly property bool typing: titleInput.activeFocus || hourSeg.typing || minuteSeg.typing
    onTypingChanged: {
        if (typing)
            Ui.calendarTyping = true;
        else
            Qt.callLater(typingOver);       // not from one field to the next: that is off for a moment
    }
    function typingOver() {
        if (!typing)
            Ui.calendarTyping = false;
    }

    Connections {
        target: Ui

        function onCalendarTypingChanged() {
            if (Ui.calendarTyping || !root.formOpen)
                return;
            titleInput.focus = false;
            hourSeg.focusOut();
            minuteSeg.focusOut();
        }
    }

    function openNew() {
        editId = "";
        titleInput.text = "";
        fTime = Reminders.defaultTime;
        fColor = Reminders.defaultColor;
        fMonthly = false;
        formOpen = true;
        Ui.calendarTyping = true;       // first: the text cursor waits for the window to get the keyboard
        titleInput.forceActiveFocus();
    }

    function openEdit(r) {
        editId = r.id;
        titleInput.text = r.title;
        fTime = r.time;
        fColor = r.color;
        fMonthly = r.monthly;
        formOpen = true;
        Ui.calendarTyping = true;
        titleInput.forceActiveFocus();
        titleInput.selectAll();
    }

    function cancelForm() {
        if (!formOpen)
            return;
        formOpen = false;
        root.forceActiveFocus();        // out of the form's fields ...
        Ui.calendarTyping = false;      // ... and the keyboard back to your window
    }

    function saveForm() {
        hourSeg.commit();
        minuteSeg.commit();
        if (!canSave)
            return;
        const title = titleInput.text.trim();
        if (editId === "")
            Reminders.add(selected, title, fTime, fColor, fMonthly);
        else
            Reminders.update(editId, title, fTime, fColor, fMonthly);
        cancelForm();
    }

    Item {
        id: form
        x: root.gridX
        y: root.formTop
        width: root.gridW
        height: root.formBlockH
        visible: opacity > 0.01
        opacity: root.formOpen ? 1 : 0
        enabled: root.formOpen

        Behavior on opacity {
            Anim {
                duration: Theme.durSmall
            }
        }

        // the title, then Time / Color / Every month - straight on the tile
        // (no card, no outline)
        Item {
            id: formCard
            width: parent.width
            height: formRows.height

            Column {
                id: formRows
                width: parent.width

                // the title, after a dot in its colour
                Item {
                    width: parent.width
                    height: Theme.px(44)

                    Rectangle {
                        x: Theme.px(14)
                        y: Math.round((parent.height - height) / 2)
                        width: Theme.px(10)
                        height: width
                        radius: width / 2
                        color: Reminders.colorOf(root.fColor)

                        Behavior on color {
                            CAnim {}
                        }
                    }

                    Txt {
                        x: titleInput.x
                        anchors.verticalCenter: parent.verticalCenter
                        visible: titleInput.text.length === 0
                        text: root.selectedIsToday ? "Reminder for today" : "Reminder for " + Qt.formatDate(root.selected, "ddd, MMM d")
                        font.pixelSize: Theme.px(15)
                        font.weight: Font.Medium
                        color: Config.frameColors.textTertiary
                    }

                    TextInput {
                        id: titleInput
                        x: Theme.px(32)
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - Theme.px(14)
                        clip: true
                        font.family: Theme.font
                        font.pixelSize: Theme.px(15)
                        font.weight: Font.Medium
                        color: Config.text
                        selectionColor: Config.frameColors.selectionBackground
                        selectedTextColor: Config.text
                        selectByMouse: true
                        activeFocusOnPress: true
                        maximumLength: 120
                        cursorDelegate: Rectangle {
                            width: Math.max(1, Theme.px(1.5))
                            color: Config.text
                            visible: titleInput.activeFocus
                        }

                        Keys.onReturnPressed: root.saveForm()
                        Keys.onEnterPressed: root.saveForm()
                        Keys.onEscapePressed: root.cancelForm()
                    }
                }

                FormLine {}

                // Time: hours : minutes (AM / PM with the 12-hour clock)
                FormRow {
                    label: "Time"

                    Row {
                        id: timeRow
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.px(10)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(4)

                        readonly property int hour: Math.floor(root.fTime / 60)
                        readonly property int minute: root.fTime % 60
                        readonly property bool pm: hour >= 12

                        Segment {
                            id: hourSeg
                            value: Config.clock24h ? timeRow.hour : (timeRow.hour % 12 === 0 ? 12 : timeRow.hour % 12)
                            from: Config.clock24h ? 0 : 1
                            to: Config.clock24h ? 23 : 12
                            padded: Config.clock24h
                            next: minuteSeg
                            onPicked: v => root.fTime = (Config.clock24h ? v : (v % 12) + (timeRow.pm ? 12 : 0)) * 60 + timeRow.minute
                            onSubmit: root.saveForm()
                            onDismiss: root.cancelForm()
                        }
                        Txt {
                            height: hourSeg.height
                            text: ":"
                            font.pixelSize: Theme.px(14)
                            font.weight: Font.DemiBold
                        }
                        Segment {
                            id: minuteSeg
                            value: timeRow.minute
                            from: 0
                            to: 59
                            wheelStep: 5
                            onPicked: v => root.fTime = timeRow.hour * 60 + v
                            onSubmit: root.saveForm()
                            onDismiss: root.cancelForm()
                        }

                        // AM / PM: click to switch
                        Rectangle {
                            visible: !Config.clock24h
                            width: Theme.px(38)
                            height: hourSeg.height
                            radius: Theme.px(7)
                            color: ampmArea.containsMouse ? root.fieldHoverColor : root.fieldColor

                            Txt {
                                anchors.centerIn: parent
                                text: timeRow.pm ? "PM" : "AM"
                                font.pixelSize: Theme.px(13)
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: ampmArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.fTime = (root.fTime + 720) % 1440
                            }
                        }
                    }
                }

                FormLine {}

                // Color: Apple's seven, the one chosen with a ring round it
                FormRow {
                    label: "Color"

                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.px(10)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(4)

                        Repeater {
                            model: Reminders.palette

                            Item {
                                id: swatch
                                required property var modelData
                                readonly property bool chosen: root.fColor === modelData.key
                                width: Theme.px(24)
                                height: width

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: Theme.px(2)
                                    border.color: swatch.modelData.value
                                    opacity: swatch.chosen ? 1 : 0

                                    Behavior on opacity {
                                        Anim {
                                            duration: Theme.durFast
                                        }
                                    }
                                }
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Theme.px(16)
                                    height: width
                                    radius: width / 2
                                    color: swatch.modelData.value
                                    scale: swatchArea.pressed ? 0.85 : (swatchArea.containsMouse && !swatch.chosen ? 1.1 : 1)

                                    Behavior on scale {
                                        Anim {
                                            duration: Theme.durFast
                                            curve: Theme.curveSpring
                                        }
                                    }
                                }
                                MouseArea {
                                    id: swatchArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.fColor = swatch.modelData.key
                                }
                            }
                        }
                    }
                }

                FormLine {}

                // Every month on the 14th
                FormRow {
                    label: "Every month on the " + Reminders.ordinal(root.editedDay)

                    Toggle {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.px(12)
                        anchors.verticalCenter: parent.verticalCenter
                        offColor: root.buttonColor
                        checked: root.fMonthly
                        onToggled: on => root.fMonthly = on
                    }
                }
            }
        }
    }

    // the day of the month a reminder repeats on: its first day (changing one), else the day picked
    readonly property int editedDay: {
        if (editId !== "") {
            const r = Reminders.items.find(x => x.id === editId);
            if (r)
                return Reminders.dayOf(r.date).getDate();
        }
        return selected.getDate();
    }

    // ── building blocks of the form ───────────────────────────────────────
    // a thin line between its rows (from the text's start to where the line over the days ends)
    component FormLine: Rectangle {
        x: Theme.px(14)
        width: parent.width - x - Theme.px(7)
        height: 1
        color: Config.divider
    }

    // a row: its name on the left, its control (the children) on the right
    component FormRow: Item {
        property alias label: rowLabel.text
        width: parent.width
        height: Theme.px(40)

        Txt {
            id: rowLabel
            x: Theme.px(14)
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Theme.px(14)
            font.weight: Font.Medium
        }
    }

    // two digits of the time: type them (two digits, or one that can't start a
    // longer number, go on to the next part), or scroll / Up / Down over it
    component Segment: Rectangle {
        id: seg
        property int value: 0
        property int from: 0
        property int to: 59
        property int wheelStep: 1
        property bool padded: true
        property Item next: null
        signal picked(int v)
        signal submit                   // Enter
        signal dismiss                  // Esc

        width: Theme.px(32)
        height: Theme.px(26)
        radius: Theme.px(7)
        color: input.activeFocus ? Config.frameColors.selectionBackground : (segArea.containsMouse ? Config.frameColors.tileFieldHover : Config.frameColors.tileField)

        Behavior on color {
            CAnim {}
        }

        function fmt(v) {
            return padded ? String(v).padStart(2, "0") : String(v);
        }
        function wrap(v) {
            const n = to - from + 1;
            return ((v - from) % n + n) % n + from;
        }
        function commit() {
            const v = parseInt(input.text);
            if (!isNaN(v))
                picked(Math.max(from, Math.min(to, v)));
            input.text = fmt(value);
        }
        function step(d) {
            picked(wrap(value + d));
            input.text = fmt(value);
            if (input.activeFocus)
                input.selectAll();
        }
        readonly property bool typing: input.activeFocus
        function focusIn() {
            input.forceActiveFocus();
            input.selectAll();
        }
        function focusOut() {
            input.focus = false;
        }

        onValueChanged: {
            if (!input.activeFocus)
                input.text = fmt(value);
        }
        Component.onCompleted: input.text = fmt(value)

        TextInput {
            id: input
            anchors.fill: parent
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            font.family: Theme.font
            font.pixelSize: Theme.px(14)
            font.weight: Font.Medium
            color: Config.text
            selectionColor: "transparent"           // the whole part lights up instead
            selectedTextColor: Config.text
            maximumLength: 2
            validator: RegularExpressionValidator {
                regularExpression: /[0-9]{0,2}/
            }
            activeFocusOnPress: false              // the area below gives it the keyboard
            cursorVisible: false
            cursorDelegate: Item {}

            onActiveFocusChanged: {
                if (!activeFocus)
                    seg.commit();
            }
            onTextEdited: {
                const n = parseInt(text);
                if (text.length >= 2 || (!isNaN(n) && n * 10 > seg.to)) {
                    seg.commit();
                    if (seg.next)
                        seg.next.focusIn();
                    else
                        selectAll();
                }
            }
            Keys.onUpPressed: seg.step(1)
            Keys.onDownPressed: seg.step(-1)
            Keys.onReturnPressed: seg.submit()
            Keys.onEnterPressed: seg.submit()
            Keys.onEscapePressed: seg.dismiss()
        }

        MouseArea {
            id: segArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: seg.focusIn()
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (event.angleDelta.y !== 0)
                    seg.step(event.angleDelta.y > 0 ? seg.wheelStep : -seg.wheelStep);
            }
        }
    }
}
