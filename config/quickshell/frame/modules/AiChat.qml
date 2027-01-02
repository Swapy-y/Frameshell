import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.components
import "../components/shapes.js" as Shapes

// ═══════════════════════════════════════════════════════════════════════════
//  AiChat.qml - the AI chat (SUPER + A, services/Ai.qml): the island grows into it
//  (components/IslandSheet.qml), like the launcher.
//
//  On top the switch Normal / Control (also Tab); under it
//  what was said; at the bottom the text field with the microphone and Send. It is as tall
//  as the conversation - with some room left when that is empty or short - up to about a
//  third of the screen, then it scrolls.
//    Enter sends, Shift + Enter is a new line, Esc or a click outside closes it (the
//    conversation stays until you type /clear or the shell restarts).
//    The microphone - a click starts and stops it - or holding SUPER + Backspace: you see
//    the words as you speak them, the last ones paler while they may still change.
//
//  Working in Control mode it shrinks to one line in the island: what it does, and a Stop
//  button. The rest of the screen is free then, and the windows have the keyboard. It comes
//  back when it asks something (the answer is a click: Enter never says yes) and
//  when it is done - a short answer only shows for a moment and goes by itself.
//
//  A reply is Markdown. It can't load anything from the internet: pictures in it turn into
//  links, HTML shows as the text it is. A link opens in the browser when you click it.
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    // ── the reply as pieces: text and code blocks ─────────────────────────
    function pieces(md) {
        const out = [];
        const fence = /(^|\n)[ \t]*```([^\n`]*)\n([\s\S]*?)(?:\n[ \t]*```[ \t]*(?=\n|$)|$)/g;
        let at = 0;
        let m;
        while ((m = fence.exec(md)) !== null) {
            const before = md.slice(at, m.index).trim();
            if (before !== "")
                out.push({
                    code: false,
                    text: tame(before)
                });
            out.push({
                code: true,
                text: m[3].replace(/\s+$/, "")
            });
            at = m.index + m[0].length;
        }
        const rest = md.slice(at).trim();
        if (rest !== "" || out.length === 0)
            out.push({
                code: false,
                text: tame(rest)
            });
        return out;
    }

    // no HTML, no pictures (Qt would fetch them), headings as bold lines, links in the theme's
    // colour (Qt's own is a dark blue) - but not inside `code`
    function tame(md) {
        return md.split(/(`+[^`]+`+)/).map((t, i) => i % 2 ? t : tameText(t)).join("");
    }
    function tameText(t) {
        const link = (url, text) => "<a href=\"" + url + "\" style=\"color:" + Config.frameColors.sliderFill + "\">" + text.replace(/[*_]{2}/g, "") + "</a>";
        t = t.replace(/&/g, "&amp;").replace(/</g, "&lt;");
        // a picture turns into a link to it
        t = t.replace(/!\[([^\]]*)\]\(/g, (all, alt) => "[" + (alt || "picture") + "](").replace(/!\[/g, "!\\[");
        t = t.replace(/(^|\n)#{1,6}[ \t]+([^\n]+)/g, (all, br, head) => br + "**" + head.replace(/\*\*/g, "").trim() + "**");
        // (one pass for both kinds, so the address in a link isn't taken for a bare one)
        return t.replace(/\[([^\[\]\n]+)\]\(((?:https?:\/\/|mailto:)[^\s()"]*(?:\([^\s()"]*\)[^\s()"]*)*)(?:\s+"[^"\n]*")?\)|(https?:\/\/[^\s<>()\[\]"]+[^\s<>()\[\]".,;:!?'*_])/g, (all, text, url, bare) => bare ? link(bare, bare) : link(url, text));
    }

    function plain(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\n/g, "<br>");
    }

    function openLink(url) {
        if (!/^(https?:\/\/|mailto:)/i.test(url))
            return;
        Ai.hide();
        Quickshell.execDetached(["xdg-open", url]);
    }

    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--type", "text/plain", "--", text]);
    }

    // ── small pieces ──────────────────────────────────────────────────────
    component RoundButton: Rectangle {
        id: rb
        property string icon: ""
        property real iconSize: Theme.pop(14)
        property bool filled: false         // white
        property bool usable: true
        signal clicked

        width: Theme.pop(32)
        height: width
        radius: width / 2
        color: filled ? Config.text : (rbArea.containsMouse && usable ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton)
        opacity: usable ? 1 : 0.4
        scale: rbArea.pressed && usable ? 0.92 : 1
        antialiasing: true

        Behavior on color {
            CAnim {}
        }
        Behavior on opacity {
            Anim {
                duration: Theme.durFast
            }
        }
        Behavior on scale {
            Anim {
                duration: Theme.durFast
            }
        }

        Icon {
            x: (parent.width - width) / 2
            y: (parent.height - height) / 2
            size: rb.iconSize
            name: rb.icon
            color: rb.filled ? Config.frameColors.background : Config.text
        }
        MouseArea {
            id: rbArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: rb.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: rb.clicked()
        }
    }

    component WideButton: Rectangle {
        id: wb
        property string label: ""
        property bool primary: false
        property bool usable: true
        // on a card that has the buttons' own colour: a lighter grey
        property bool raised: false
        signal clicked

        width: wbText.implicitWidth + Theme.pop(32)
        height: Theme.pop(34)
        radius: Theme.pop(12)
        color: primary ? Config.text : (wbArea.containsMouse ? (raised ? Config.frameColors.tileDim : Config.frameColors.tileButtonHover) : (raised ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton))
        opacity: usable ? 1 : 0.5
        scale: wbArea.pressed ? 0.97 : 1
        antialiasing: true

        Behavior on color {
            CAnim {}
        }
        Behavior on opacity {
            Anim {
                duration: Theme.durFast
            }
        }
        Behavior on scale {
            Anim {
                duration: Theme.durFast
            }
        }

        Txt {
            id: wbText
            anchors.centerIn: parent
            text: wb.label
            color: wb.primary ? Config.frameColors.background : Config.text
            font.pixelSize: Theme.pop(15)
            font.weight: Font.Medium
        }
        MouseArea {
            id: wbArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: wb.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: wb.clicked()
        }
    }

    // a light that slowly breathes: it is working
    component WorkDot: Rectangle {
        id: dot
        property bool running: true
        width: Theme.pop(8)
        height: width
        radius: width / 2
        color: Config.text
        antialiasing: true

        SequentialAnimation on opacity {
            running: dot.running
            loops: Animation.Infinite
            NumberAnimation {
                from: 1
                to: 0.25
                duration: 700
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                from: 0.25
                to: 1
                duration: 700
                easing.type: Easing.InOutSine
            }
        }
    }

    // one window per screen, only the one on Ai.screenName shows
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            // the island's colours for its pieces (Config.paletteFor)
            readonly property bool framePalette: true
            readonly property bool here: modelData.name === Ai.screenName

            // what it shows: Ai.face, kept while it goes
            property string look: "chat"
            readonly property bool chatOpen: Ai.face === "chat" && here

            screen: modelData
            visible: here && (Ai.face !== "" || sheet.shown)

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "frame-ai"
            WlrLayershell.keyboardFocus: chatOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // the chat: everything outside it is a click-catcher that closes it. The pill and the
            // short answer: only they take clicks
            mask: Region {
                item: win.chatOpen ? backdrop : sheet.area
            }

            onChatOpenChanged: {
                if (chatOpen)
                    input.forceActiveFocus();
            }
            onVisibleChanged: {
                if (visible && chatOpen)
                    input.forceActiveFocus();
            }

            Connections {
                target: Ai
                function onFaceChanged() {
                    if (Ai.face !== "")
                        win.look = Ai.face;
                    if (win.here && Ai.face === "pill")
                        aside.restart();
                }
            }
            Component.onCompleted: {
                if (Ai.face !== "")
                    look = Ai.face;
            }
            // the chat has shrunk to the pill and let go of the keyboard: the AI may start
            Timer {
                id: aside
                interval: Theme.durOpen + 40
                onTriggered: Ai.outOfTheWay()
            }

            Item {
                id: backdrop
                anchors.fill: parent

                MouseArea {
                    anchors.fill: parent
                    enabled: win.chatOpen
                    onPressed: Ai.hide()
                }
            }

            IslandSheet {
                id: sheet
                open: Ai.face !== "" && win.here
                readonly property Item now: win.look === "chat" ? chat : (win.look === "pill" ? pill : result)
                sheetW: now.width
                sheetH: contentTop + now.height
                reshaping: sheetW !== now.width || sheetH !== contentTop + now.height

                // open, it glides from one size to the next
                readonly property bool settled: p > 0.95 && open
                Behavior on sheetW {
                    enabled: sheet.settled
                    Anim {
                        curve: Theme.curveDecel
                        duration: Theme.durOpen
                    }
                }
                Behavior on sheetH {
                    enabled: sheet.settled
                    Anim {
                        curve: Theme.curveDecel
                        duration: Theme.durOpen
                    }
                }

                // ══ the chat ══════════════════════════════════════════════
                Item {
                    id: chat

                    readonly property real pad: Theme.sheetPad
                    readonly property real padTop: Theme.sheetPadTop
                    readonly property real inset: Theme.pop(14)        // from the tile's sides to what is on it
                    readonly property real inner: width - 2 * (pad + inset)
                    readonly property real headH: Theme.pop(44)
                    readonly property real fs: Theme.pop(15)
                    readonly property real askSpace: ask.visible ? ask.height + Theme.pop(12) : 0
                    // how tall it is right now, while the sheet glides to its new height: the text
                    // field sits at that bottom, and what was said has the room above it
                    readonly property real nowH: win.look === "chat" ? sheet.sheetH - sheet.contentTop : height
                    readonly property bool talking: Speech.toChat && (Speech.phase === "listening" || Speech.phase === "working")

                    x: Math.round((parent.width - width) / 2)
                    y: sheet.contentTop
                    width: Theme.pop(580) + Theme.sheetExtraW
                    height: padTop + headH + talk.wanted + askSpace + 1 + bottom.wanted + pad
                    opacity: win.look === "chat" ? 1 : 0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        Anim {
                            duration: Theme.durSmall
                        }
                    }

                    // clicks on it stay on it
                    MouseArea {
                        anchors.fill: parent
                        onClicked: input.forceActiveFocus()
                    }

                    // the tile behind it all
                    Rectangle {
                        x: chat.pad
                        y: chat.padTop
                        width: parent.width - 2 * x
                        height: Math.max(0, chat.nowH - y - chat.pad)
                        radius: Theme.sheetTileRadius
                        color: Config.frameColors.cardBackground
                        antialiasing: true
                    }

                    // ── the top: Normal / Control ──
                    Item {
                        id: head
                        x: chat.pad + chat.inset
                        y: chat.padTop
                        width: chat.inner
                        height: chat.headH

                        Rectangle {
                            id: modes
                            readonly property real part: Theme.pop(84)
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2 * part + 2 * Theme.pop(3)
                            height: Theme.pop(32)
                            radius: height / 2
                            color: Config.frameColors.tileButton
                            opacity: Ai.busy ? 0.5 : 1
                            antialiasing: true

                            Behavior on opacity {
                                Anim {
                                    duration: Theme.durFast
                                }
                            }

                            Rectangle {
                                x: Theme.pop(3) + (Ai.mode === "control" ? modes.part : 0)
                                y: Theme.pop(3)
                                width: modes.part
                                height: parent.height - 2 * y
                                radius: height / 2
                                color: Config.text
                                antialiasing: true

                                Behavior on x {
                                    Anim {
                                        curve: Theme.curveDecel
                                        duration: Theme.durPop
                                    }
                                }
                            }

                            Repeater {
                                model: ["normal", "control"]

                                Item {
                                    id: part
                                    required property string modelData
                                    required property int index
                                    x: Theme.pop(3) + index * modes.part
                                    width: modes.part
                                    height: modes.height

                                    Txt {
                                        anchors.centerIn: parent
                                        text: part.modelData === "normal" ? "Normal" : "Control"
                                        color: Ai.mode === part.modelData ? Config.frameColors.background : Config.frameColors.textSecondary
                                        font.pixelSize: Theme.pop(14)
                                        font.weight: Font.Medium

                                        Behavior on color {
                                            CAnim {}
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !Ai.busy
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Ai.setMode(part.modelData);
                                            input.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                    }

                    // ── what was said ─────────────────────────────────────
                    Flickable {
                        id: talk
                        // the room it keeps when there is nothing (or little) in it, and the tallest it gets
                        readonly property real least: Theme.pop(100)
                        readonly property real full: Math.min(Theme.pop(260), Math.round(win.height * 0.5))
                        // ... less what a question under it and more than one line in the text field take, so the
                        // chat doesn't get taller than that (only a long question makes it)
                        readonly property real most: Math.max(Math.min(Theme.pop(90), full), full - chat.askSpace - (bottom.wanted - bottom.rowH))
                        readonly property real wanted: Math.min(most, Math.max(ask.visible ? 0 : least, contentHeight))
                        property bool stick: true               // at the end: it stays there as more comes

                        x: chat.pad + chat.inset
                        y: head.y + head.height
                        width: chat.inner
                        height: Math.max(0, Math.min(wanted, divider.y - chat.askSpace - y))
                        contentWidth: width
                        contentHeight: said.height > 0 ? said.height + Theme.pop(12) : 0
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        interactive: false                      // scrolled by WheelScroll (below)

                        function toEnd() {
                            if (stick)
                                contentY = Math.max(0, contentHeight - height);
                        }
                        onContentHeightChanged: toEnd()
                        onHeightChanged: toEnd()
                        onContentYChanged: stick = contentY >= contentHeight - height - Theme.pop(6)

                        Connections {
                            target: Ai
                            function onAskedChanged() {
                                talk.stick = true;
                                talk.toEnd();
                            }
                        }

                        Column {
                            id: said
                            width: talk.width
                            spacing: Theme.pop(12)

                            // no API key yet
                            Column {
                                width: parent.width
                                visible: Ai.keyKnown && !Ai.hasKey
                                spacing: Theme.pop(10)
                                bottomPadding: Theme.pop(4)

                                Txt {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: "The AI needs an API key from Anthropic. You make one at platform.claude.com and add it in the settings; each question costs a little from your credit there."
                                    color: Config.frameColors.textSecondary
                                    font.pixelSize: chat.fs
                                }
                                WideButton {
                                    primary: true
                                    label: "Add the key"
                                    onClicked: {
                                        Ai.hide();
                                        Ui.openSettings("ai");
                                    }
                                }
                            }

                            // Control, before the first question
                            Txt {
                                width: parent.width
                                visible: Ai.hasKey && Ai.mode === "control" && Ai.messages.count === 0
                                wrapMode: Text.WordWrap
                                text: "It sees this screen and uses your mouse and keyboard. Super + A stops it at any time."
                                color: Config.frameColors.textSecondary
                                font.pixelSize: Theme.pop(13)
                            }

                            Repeater {
                                model: Ai.messages

                                Item {
                                    id: msg
                                    required property int index
                                    required property string role
                                    required property string text
                                    required property string steps
                                    required property string sources
                                    required property string info
                                    readonly property bool mine: role === "user"
                                    readonly property bool live: index === Ai.current

                                    width: said.width
                                    height: mine ? bubble.height : reply.height

                                    // you
                                    Rectangle {
                                        id: bubble
                                        visible: msg.mine
                                        x: parent.width - width
                                        width: Math.min(mineText.implicitWidth, msg.width * 0.82 - 2 * Theme.pop(13)) + 2 * Theme.pop(13)
                                        height: mineText.height + 2 * Theme.pop(8)
                                        radius: Theme.pop(16)
                                        color: Config.frameColors.tileButton
                                        antialiasing: true

                                        TextEdit {
                                            id: mineText
                                            x: Theme.pop(13)
                                            y: Theme.pop(8)
                                            width: parent.width - 2 * x
                                            text: msg.mine ? msg.text : ""
                                            textFormat: TextEdit.PlainText
                                            wrapMode: TextEdit.Wrap
                                            readOnly: true
                                            selectByMouse: true
                                            color: Config.text
                                            selectionColor: Config.frameColors.selectionBackground
                                            selectedTextColor: Config.text
                                            font.family: Theme.font
                                            font.pixelSize: chat.fs
                                            renderType: Text.QtRendering
                                        }
                                    }

                                    // the AI, or what went wrong
                                    Column {
                                        id: reply
                                        visible: !msg.mine
                                        width: parent.width
                                        spacing: Theme.pop(8)

                                        // what it did on the screen: one line, a click shows them all
                                        Item {
                                            id: did
                                            readonly property var list: msg.steps === "" ? [] : msg.steps.split("\n")
                                            property bool unfolded: false
                                            visible: list.length > 0
                                            width: parent.width
                                            height: didHead.height + (unfolded ? didAll.height + Theme.pop(6) : 0)

                                            Row {
                                                id: didHead
                                                height: Theme.pop(20)
                                                spacing: Theme.pop(7)

                                                Icon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    size: Theme.pop(10)
                                                    name: "chev-right"
                                                    rotation: did.unfolded ? 90 : 0
                                                    color: Config.frameColors.textSecondary
                                                    Behavior on rotation {
                                                        Anim {
                                                            duration: Theme.durSmall
                                                        }
                                                    }
                                                }
                                                Txt {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: did.unfolded ? "What it did" : (did.list.length > 0 ? did.list[did.list.length - 1] : "")
                                                    textFormat: Text.PlainText
                                                    width: Math.min(implicitWidth, msg.width - Theme.pop(24))
                                                    elide: Text.ElideRight
                                                    color: Config.frameColors.textSecondary
                                                    font.pixelSize: Theme.pop(13)
                                                }
                                            }
                                            MouseArea {
                                                width: parent.width
                                                height: didHead.height
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: did.unfolded = !did.unfolded
                                            }
                                            Column {
                                                id: didAll
                                                visible: did.unfolded
                                                x: Theme.pop(17)
                                                y: didHead.height + Theme.pop(6)
                                                width: parent.width - x
                                                spacing: Theme.pop(4)

                                                Repeater {
                                                    model: did.unfolded ? did.list : []
                                                    Txt {
                                                        required property string modelData
                                                        width: didAll.width
                                                        wrapMode: Text.Wrap
                                                        text: modelData
                                                        textFormat: Text.PlainText
                                                        color: Config.frameColors.textSecondary
                                                        font.pixelSize: Theme.pop(13)
                                                    }
                                                }
                                            }
                                        }

                                        Repeater {
                                            id: parts
                                            readonly property var list: msg.mine || msg.text === "" ? [] : root.pieces(msg.text)
                                            // (by their number: as more comes the pieces there are stay, only their text grows)
                                            model: list.length

                                            Item {
                                                id: piece
                                                required property int index
                                                readonly property var info: parts.list[index] ?? ({
                                                        code: false,
                                                        text: ""
                                                    })

                                                width: reply.width
                                                height: info.code ? codeBox.height : words.height

                                                TextEdit {
                                                    id: words
                                                    visible: !piece.info.code
                                                    width: parent.width
                                                    text: piece.info.code ? "" : piece.info.text
                                                    textFormat: msg.role === "error" ? TextEdit.PlainText : TextEdit.MarkdownText
                                                    wrapMode: TextEdit.Wrap
                                                    readOnly: true
                                                    selectByMouse: true
                                                    color: msg.role === "error" ? Config.frameColors.warning : Config.text
                                                    selectionColor: Config.frameColors.selectionBackground
                                                    selectedTextColor: Config.text
                                                    font.family: Theme.font
                                                    font.pixelSize: chat.fs
                                                    renderType: Text.QtRendering
                                                    onLinkActivated: url => root.openLink(url)

                                                    HoverHandler {
                                                        enabled: words.hoveredLink !== ""
                                                        cursorShape: Qt.PointingHandCursor
                                                    }
                                                }

                                                Rectangle {
                                                    id: codeBox
                                                    visible: piece.info.code
                                                    width: parent.width
                                                    height: codeText.height + 2 * Theme.pop(10)
                                                    radius: Theme.pop(12)
                                                    color: Config.frameColors.tileField
                                                    antialiasing: true

                                                    TextEdit {
                                                        id: codeText
                                                        x: Theme.pop(12)
                                                        y: Theme.pop(10)
                                                        width: parent.width - 2 * x - Theme.pop(26)
                                                        text: piece.info.code ? piece.info.text : ""
                                                        textFormat: TextEdit.PlainText
                                                        wrapMode: TextEdit.WrapAnywhere
                                                        readOnly: true
                                                        selectByMouse: true
                                                        color: Config.text
                                                        selectionColor: Config.frameColors.tileDim
                                                        selectedTextColor: Config.text
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Theme.pop(13)
                                                        renderType: Text.QtRendering
                                                    }
                                                    RoundButton {
                                                        x: parent.width - width - Theme.pop(6)
                                                        y: Theme.pop(6)
                                                        width: Theme.pop(26)
                                                        icon: "copy"
                                                        iconSize: Theme.pop(12)
                                                        onClicked: root.copy(piece.info.text)
                                                    }
                                                }
                                            }
                                        }

                                        // the web pages it quotes
                                        Flow {
                                            id: pages
                                            readonly property var list: msg.sources === "" ? [] : JSON.parse(msg.sources)
                                            visible: list.length > 0
                                            width: parent.width
                                            spacing: Theme.pop(6)

                                            Repeater {
                                                model: pages.list

                                                Rectangle {
                                                    id: page
                                                    required property var modelData
                                                    width: Math.min(pageText.implicitWidth, Theme.pop(220)) + Theme.pop(20)
                                                    height: Theme.pop(26)
                                                    radius: height / 2
                                                    color: pageArea.containsMouse ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton
                                                    antialiasing: true

                                                    Behavior on color {
                                                        CAnim {}
                                                    }

                                                    Txt {
                                                        id: pageText
                                                        x: Theme.pop(10)
                                                        width: parent.width - 2 * x
                                                        height: parent.height
                                                        elide: Text.ElideRight
                                                        text: page.modelData.title
                                                        textFormat: Text.PlainText
                                                        font.pixelSize: Theme.pop(12)
                                                        font.weight: Font.Medium
                                                    }
                                                    MouseArea {
                                                        id: pageArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.openLink(page.modelData.url)
                                                    }
                                                }
                                            }
                                        }

                                        // what it is doing now
                                        Row {
                                            visible: msg.live && Ai.question === null && (msg.text === "" || Ai.status.startsWith("Searching"))
                                            height: Theme.pop(20)
                                            spacing: Theme.pop(9)

                                            WorkDot {
                                                anchors.verticalCenter: parent.verticalCenter
                                                running: parent.visible && win.visible
                                            }
                                            Txt {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: Ai.status
                                                textFormat: Text.PlainText
                                                width: Math.min(implicitWidth, msg.width - Theme.pop(24))
                                                elide: Text.ElideRight
                                                color: Config.frameColors.textSecondary
                                                font.pixelSize: Theme.pop(14)
                                            }
                                        }

                                        Txt {
                                            visible: msg.info !== ""
                                            text: msg.info
                                            color: Config.frameColors.textTertiary
                                            font.pixelSize: Theme.pop(12)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        x: talk.x
                        y: talk.y
                        width: talk.width
                        height: talk.height

                        WheelScroll {
                            flickable: talk
                        }
                    }

                    // ── it asks something ─────────────────────────────────
                    Rectangle {
                        id: ask
                        readonly property var now: Ai.question
                        property var kept: ({
                                kind: "",
                                text: "",
                                detail: "",
                                warning: ""
                            })
                        // not in the moment it appears: a click meant for something else is no yes
                        property bool armed: false
                        onNowChanged: {
                            armed = false;
                            if (now) {
                                kept = now;
                                arm.restart();
                            }
                        }
                        Timer {
                            id: arm
                            interval: 600
                            onTriggered: ask.armed = true
                        }

                        visible: now !== null
                        x: chat.pad + chat.inset
                        y: talk.y + talk.height
                        width: chat.inner
                        height: askCol.height + 2 * Theme.pop(14)
                        radius: Theme.pop(16)
                        color: Config.frameColors.tileField
                        antialiasing: true

                        Column {
                            id: askCol
                            x: Theme.pop(14)
                            y: Theme.pop(14)
                            width: parent.width - 2 * x
                            spacing: Theme.pop(10)

                            Txt {
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: ask.kept.text
                                textFormat: Text.PlainText
                                font.pixelSize: Theme.pop(16)
                                font.weight: Font.Medium
                            }
                            Flickable {
                                id: detailFlick
                                visible: ask.kept.detail !== ""
                                width: parent.width
                                height: Math.min(Theme.pop(150), contentHeight)
                                contentHeight: detailText.height
                                boundsBehavior: Flickable.StopAtBounds
                                clip: true

                                Txt {
                                    id: detailText
                                    width: detailFlick.width
                                    wrapMode: Text.Wrap
                                    text: ask.kept.detail
                                    textFormat: Text.PlainText
                                    color: ask.kept.kind === "command" ? Config.text : Config.frameColors.textSecondary
                                    font.family: ask.kept.kind === "command" ? Theme.fontMono : Theme.font
                                    font.pixelSize: Theme.pop(14)
                                }
                            }
                            Txt {
                                visible: ask.kept.warning !== ""
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: ask.kept.warning
                                color: Config.frameColors.batteryCharging
                                font.pixelSize: Theme.pop(13)
                            }
                            Row {
                                spacing: Theme.pop(8)

                                WideButton {
                                    primary: true
                                    usable: ask.armed
                                    label: ask.kept.kind === "command" ? "Run it" : "Yes"
                                    onClicked: Ai.answer(true, "")
                                }
                                WideButton {
                                    raised: true
                                    usable: ask.armed
                                    label: ask.kept.kind === "command" ? "Don’t" : "No"
                                    onClicked: Ai.answer(false, "")
                                }
                            }
                        }
                    }

                    // ── the text field ────────────────────────────────────
                    Rectangle {
                        id: divider
                        x: chat.pad + chat.inset
                        y: Math.round(chat.nowH) - chat.pad - bottom.height - 1
                        width: chat.inner
                        height: 1
                        color: Config.divider
                    }

                    Item {
                        id: bottom
                        x: chat.pad + chat.inset
                        y: divider.y + 1
                        width: chat.inner
                        readonly property real edge: Theme.pop(12)          // above and under the text
                        readonly property real rowH: field.lineH + 2 * edge     // with one line in it
                        // (never up over the top row while the sheet still grows to a new line)
                        readonly property real wanted: Math.max(bottom.rowH, field.full + 2 * edge)
                        height: Math.max(bottom.rowH, Math.min(wanted, Math.round(chat.nowH) - chat.pad - 1 - head.y - head.height))

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onClicked: input.forceActiveFocus()
                        }

                        Flickable {
                            id: field
                            readonly property real lineH: Theme.pop(24)
                            readonly property real wanted: chat.talking ? spoken.implicitHeight : input.contentHeight

                            y: Math.round((parent.height - height) / 2)
                            width: buttons.x - Theme.pop(12)
                            readonly property real full: Math.min(6 * lineH, Math.max(lineH, wanted))
                            height: Math.min(full, bottom.height - 2 * bottom.edge)
                            contentHeight: wanted
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true
                            interactive: contentHeight > height
                            onContentHeightChanged: {
                                if (chat.talking)
                                    contentY = Math.max(0, contentHeight - height);
                            }

                            TextEdit {
                                id: input
                                width: field.width
                                height: Math.max(field.height, contentHeight)
                                verticalAlignment: TextEdit.AlignVCenter
                                textFormat: TextEdit.PlainText
                                wrapMode: TextEdit.Wrap
                                color: Config.text
                                opacity: chat.talking ? 0 : 1
                                selectionColor: Config.frameColors.selectionBackground
                                selectedTextColor: Config.text
                                selectByMouse: true
                                font.family: Theme.font
                                font.pixelSize: Theme.pop(16)
                                renderType: Text.QtRendering
                                focus: true

                                onCursorRectangleChanged: {
                                    if (cursorRectangle.y < field.contentY)
                                        field.contentY = cursorRectangle.y;
                                    else if (cursorRectangle.y + cursorRectangle.height > field.contentY + field.height)
                                        field.contentY = cursorRectangle.y + cursorRectangle.height - field.height;
                                }

                                Keys.onPressed: event => {
                                    const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                                    if (event.key === Qt.Key_Escape) {
                                        Ai.hide();
                                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !shift) {
                                        bottom.submit();
                                    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                        Ai.setMode(Ai.mode === "normal" ? "control" : "normal");
                                    } else {
                                        return;     // normal typing
                                    }
                                    event.accepted = true;
                                }
                            }

                            // while you talk: the words as they come, the last ones paler
                            Text {
                                id: spoken
                                readonly property string before: input.text.trim() === "" ? "" : root.plain(input.text.trim()) + " "
                                readonly property bool some: Speech.words !== "" || Speech.wordsMaybe !== ""

                                visible: chat.talking
                                width: field.width
                                // one line sits in the middle of the field, exactly where typed text is
                                height: Math.max(field.height, implicitHeight)
                                verticalAlignment: Text.AlignVCenter
                                wrapMode: Text.Wrap
                                textFormat: Text.StyledText
                                text: before + (some ? root.plain(Speech.words) + " <font color=\"" + Config.frameColors.textSecondary + "\">" + root.plain(Speech.wordsMaybe) + "</font>" : "<font color=\"" + Config.frameColors.textSecondary + "\">" + (Speech.phase === "working" ? "One moment…" : "Listening…") + "</font>")
                                color: Config.text
                                font.family: Theme.font
                                font.pixelSize: Theme.pop(16)
                                renderType: Text.QtRendering
                            }

                            Txt {
                                visible: input.text.length === 0 && !chat.talking
                                width: field.width
                                height: field.lineH
                                elide: Text.ElideRight
                                text: {
                                    if (Speech.toChat && Speech.phase === "message")
                                        return Speech.message;
                                    if (Ai.question)
                                        return "Or write an answer…";
                                    return Ai.mode === "control" ? "What should I do on this screen?" : "Ask anything…";
                                }
                                color: Config.frameColors.textSecondary
                                font.pixelSize: Theme.pop(16)
                            }
                        }

                        function submit() {
                            if (chat.talking) {
                                Speech.release();       // the words come first (Speech.chatText)
                                return;
                            }
                            const text = input.text.trim();
                            if (text === "")
                                return;                 // (Enter alone never says yes)
                            // a new conversation - also in the middle of an answer: that stops
                            if (text.toLowerCase() === "/clear") {
                                input.text = "";
                                Ai.newChat();
                                return;
                            }
                            if (Ai.question) {
                                Ai.answer(false, text);
                                input.text = "";
                            } else if (Ai.ask(text)) {
                                input.text = "";
                            }
                        }

                        // the microphone button: start talking, and stop (no keys are held)
                        function talk() {
                            if (Speech.phase === "listening") {
                                Speech.release();
                                return;
                            }
                            Speech.press(Ai.screenName, null, false);
                            Speech.keysUp = true;
                        }

                        Connections {
                            target: Speech
                            enabled: win.here
                            function onChatText(text) {
                                const before = input.text.trim();
                                input.text = (before === "" ? "" : before + " ") + text.trim();
                                input.cursorPosition = input.text.length;
                                if (Store.aiVoiceSend)
                                    bottom.submit();
                            }
                            function onLevel(value) {
                                if (Speech.toChat)
                                    mic.level = Math.max(value, mic.level * 0.8);
                            }
                        }

                        Row {
                            id: buttons
                            x: parent.width - width
                            y: parent.height - height - Math.round((bottom.rowH - height) / 2)
                            spacing: Theme.pop(8)

                            // the microphone: a ring grows with your voice
                            Item {
                                id: mic
                                property real level: 0
                                readonly property bool on: Speech.toChat && Speech.phase === "listening"
                                visible: Speech.enabled
                                width: Theme.pop(32)
                                height: width
                                onOnChanged: level = 0

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.width * (1 + 0.45 * mic.level)
                                    height: width
                                    radius: width / 2
                                    color: Config.text
                                    opacity: mic.on ? 0.22 : 0
                                    antialiasing: true

                                    Behavior on width {
                                        NumberAnimation {
                                            duration: 90
                                        }
                                    }
                                }
                                RoundButton {
                                    icon: "mic"
                                    filled: mic.on
                                    usable: Speech.phase !== "working"
                                    onClicked: {
                                        bottom.talk();
                                        input.forceActiveFocus();
                                    }
                                }
                            }

                            RoundButton {
                                icon: Ai.busy && !Ai.question ? "stop" : "send"
                                iconSize: Ai.busy && !Ai.question ? Theme.pop(12) : Theme.pop(15)
                                filled: true
                                usable: Ai.busy && !Ai.question || (input.text.trim() !== "" && (Ai.hasKey || Ai.question !== null))
                                onClicked: {
                                    if (Ai.busy && !Ai.question)
                                        Ai.stop();
                                    else
                                        bottom.submit();
                                    input.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // ══ working in Control mode: one line ═════════════════════
                Item {
                    id: pill
                    readonly property real side: Theme.px(20)

                    x: Math.round((parent.width - width) / 2)
                    y: sheet.contentTop
                    width: Shapes.clamp(pillText.implicitWidth + pillDot.width + pillStop.width + 2 * side + 2 * Theme.px(12), Theme.notchW, Theme.px(560))
                    height: Theme.px(48)
                    opacity: win.look === "pill" ? 1 : 0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        Anim {
                            duration: Theme.durSmall
                        }
                    }

                    WorkDot {
                        id: pillDot
                        x: pill.side
                        y: Math.round((parent.height - height) / 2)
                        running: pill.visible && win.visible
                    }
                    Txt {
                        id: pillText
                        x: pillDot.x + pillDot.width + Theme.px(12)
                        width: pillStop.x - Theme.px(12) - x
                        height: parent.height
                        elide: Text.ElideRight
                        text: Ai.status
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.px(15)
                        font.weight: Font.Medium
                    }
                    Rectangle {
                        id: pillStop
                        x: parent.width - width - Theme.px(12)
                        y: Math.round((parent.height - height) / 2)
                        width: stopText.implicitWidth + Theme.px(22)
                        height: Theme.px(28)
                        radius: height / 2
                        color: stopArea.containsMouse ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton
                        antialiasing: true

                        Txt {
                            id: stopText
                            anchors.centerIn: parent
                            text: "Stop"
                            font.pixelSize: Theme.px(13)
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            id: stopArea
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: win.look === "pill"
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Ai.stop()
                        }
                    }
                }

                // ══ done: a short answer, for a moment ════════════════════
                Item {
                    id: result
                    readonly property real side: Theme.px(24)

                    x: Math.round((parent.width - width) / 2)
                    y: sheet.contentTop
                    width: Shapes.clamp(measure.implicitWidth + 2 * side, Theme.notchW, Theme.px(520))
                    height: Math.max(Theme.px(48), resultText.height + 2 * Theme.px(14))
                    opacity: win.look === "result" ? 1 : 0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        Anim {
                            duration: Theme.durSmall
                        }
                    }

                    // how wide the text is on one line
                    Txt {
                        id: measure
                        visible: false
                        text: resultText.text
                        textFormat: Text.PlainText
                        font.pixelSize: resultText.font.pixelSize
                        font.weight: resultText.font.weight
                    }
                    Txt {
                        id: resultText
                        x: result.side
                        y: Math.round((parent.height - height) / 2)
                        width: parent.width - 2 * x
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: Ai.result.replace(/[*`]/g, "")
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.px(15)
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: win.look === "result"
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: Ai.holdResult(containsMouse)
                        onClicked: Ai.show()
                    }
                }
            }
        }
    }
}
