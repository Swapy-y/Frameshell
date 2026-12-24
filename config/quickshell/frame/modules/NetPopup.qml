import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  NetPopup.qml - the Wi-Fi / Bluetooth card. The Wi-Fi and Bluetooth buttons
//  of the island open it (Ui.netPage). Drawn like "Shut down?": a black card
//  that grows out of the island (components/IslandSheet.qml). Esc, "Done" or a
//  click outside the card closes it.
//
//  All of it sits on one rounded dark tile, like the clipboard and the power menu: on
//  top the icon on its circle (white = on, as in the island's tiles), the title and the
//  on/off switch, a thin line, the rows with a line between them, and "Done".
//
//  Wi-Fi:      the cable connection (if any), then the networks:
//              connected first, saved ones, then by signal. Click a network to
//              connect (a password field opens when it needs one), click the
//              connected one to disconnect; saved networks show "Forget" on hover.
//  Bluetooth:  the devices: connected, paired, then new ones
//              found while the card is open. Click to connect / disconnect; a new
//              device is paired first (put it in pairing mode), then trusted.
//
//  The data comes from services/Net.qml (NetworkManager and BlueZ).
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    readonly property bool open: Ui.netPage !== ""

    // the page on screen; kept while the card fades out, so it never jumps
    property string page: "wifi"
    Connections {
        target: Ui

        function onNetPageChanged() {
            if (Ui.netPage !== "")
                root.page = Ui.netPage;
        }
    }

    // look for networks / devices only while their list is on screen
    Binding {
        target: Net
        property: "scanWifi"
        value: Ui.netPage === "wifi"
    }
    Binding {
        target: Net
        property: "scanBt"
        value: Ui.netPage === "bluetooth"
    }

    function close() {
        Ui.netPage = "";
    }

    // ── sizes (the card and its tile like "Shut down?", the rows like the power menu's) ──
    readonly property real pad: Theme.sheetPad          // round the tile
    readonly property real padTop: Theme.sheetPadTop    // ... above it
    readonly property real cardW: Theme.px(380) + Theme.sheetExtraW
    readonly property real tileW: cardW - 2 * pad
    readonly property real inset: Theme.px(14)          // the circles, the lines and "Done", from the tile's sides
    readonly property real circleSize: Theme.px(32)
    readonly property real headerH: circleSize + 2 * Theme.px(12)
    readonly property real rowH: Theme.px(46)           // without the line under it
    readonly property real maxListH: Math.max(1, Config.netMaxRows) * (rowH + 1) - 1
    readonly property color tileColor: Config.frameColors.cardBackground
    readonly property color lineColor: Config.divider        // as the power menu's

    // the keyboard arrives a moment after the window maps
    Timer {
        id: focusTimer
        interval: 50
        onTriggered: keys.forceActiveFocus()
    }

    PanelWindow {
        id: win
        // black like the frame, in every theme: the frame's colours for its pieces too
        readonly property bool framePalette: true

        visible: root.open || sheet.shown

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "frame-network"
        WlrLayershell.keyboardFocus: popupKeys.mode
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        onVisibleChanged: {
            if (visible)
                focusTimer.restart();
        }

        PopupKeys {
            id: popupKeys
            open: root.open
        }

        // Esc closes the card (in the password field it closes the field first)
        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                if (root.open && event.key === Qt.Key_Escape) {
                    root.close();
                    event.accepted = true;
                }
            }
        }

        // a click outside the card closes it
        MouseArea {
            anchors.fill: parent
            enabled: root.open
            onPressed: root.close()
        }

        // the card, out of the island (components/IslandSheet.qml)
        IslandSheet {
            id: sheet
            open: root.open
            sheetW: card.width
            sheetH: sheet.contentTop + card.height

            Item {
                id: card

                readonly property real wantH: root.padTop + top.height + 1 + pages.height + Theme.px(8) + doneBtn.height + root.inset + root.pad

                width: root.cardW
                height: wantH
                x: 0
                y: sheet.contentTop



                // clicks on the empty parts stay in the card (and give the keyboard
                // back to it, so Esc works)
                MouseArea {
                    anchors.fill: parent
                    onPressed: keys.forceActiveFocus()
                }

                // the tile behind it all (it grows and shrinks with the list)
                Rectangle {
                    x: root.pad
                    y: root.padTop
                    width: root.tileW
                    height: card.height - root.padTop - root.pad
                    radius: Theme.sheetTileRadius
                    color: root.tileColor
                    antialiasing: true
                }

                // ── the icon and the title, with the on/off switch on the right ──
                Item {
                    id: top
                    readonly property bool on: root.page === "wifi" ? wifiPage.hasDevice && wifiPage.w.enabled : btPage.on
                    x: root.pad
                    y: root.padTop
                    width: root.tileW
                    height: root.headerH

                    // white with a dark icon = on, grey with a white one = off (components/IslandTile.qml)
                    Rectangle {
                        id: topCircle
                        x: root.inset
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.circleSize
                        height: width
                        radius: width / 2
                        color: top.on ? Config.text : Config.frameColors.tileButton
                        antialiasing: true

                        Behavior on color {
                            CAnim {}
                        }

                        Icon {
                            x: Math.round((parent.width - width) / 2)
                            y: Math.round((parent.height - height) / 2)
                            size: root.page === "wifi" ? Theme.px(23) : Theme.px(22)      // as in the island's tiles
                            name: root.page
                            color: top.on ? Config.frameColors.background : Config.text
                        }
                    }

                    Txt {
                        anchors.left: topCircle.right
                        anchors.leftMargin: Theme.px(12)
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.page === "wifi" ? "Wi-Fi" : "Bluetooth"
                        font.pixelSize: Theme.px(21)
                        font.family: Theme.fontDisplay
                        font.weight: Font.DemiBold
                    }

                    Toggle {
                        anchors.right: parent.right
                        anchors.rightMargin: root.inset
                        anchors.verticalCenter: parent.verticalCenter
                        offColor: Config.frameColors.tileButton
                        visible: root.page === "wifi" ? wifiPage.hasDevice : btPage.ready
                        enabled: root.page === "wifi" ? wifiPage.hasDevice && wifiPage.w.hardwareEnabled : btPage.ready && !btPage.b.busy
                        checked: root.page === "wifi" ? wifiPage.hasDevice && wifiPage.w.enabled : btPage.on
                        onToggled: on => {
                            if (root.page === "wifi")
                                wifiPage.w.setEnabled(on);
                            else
                                btPage.b.setEnabled(on);
                        }
                    }
                }

                // the line under the title
                Rectangle {
                    x: root.pad + root.inset
                    y: top.y + top.height
                    width: root.tileW - 2 * root.inset
                    height: 1
                    color: root.lineColor
                }

                // ── the list of the page on screen ────────────────────────────
                // its height glides when the list grows or shrinks (the card follows)
                Item {
                    id: pages
                    x: root.pad
                    y: top.y + top.height + 1
                    width: root.tileW
                    height: Math.max(1, root.page === "wifi" ? wifiPage.wantH : btPage.wantH)
                    clip: true

                    Behavior on height {
                        enabled: root.open && sheet.p > 0.99
                        Anim {
                            curve: Theme.curveDecel
                            duration: Theme.durOpen
                        }
                    }

                    // ── Wi-Fi ─────────────────────────────────────────────────────────────
                    Item {
                        id: wifiPage
                        width: root.tileW
                        height: wantH
                        visible: opacity > 0.01
                        opacity: root.page === "wifi" ? 1 : 0

                        Behavior on opacity {
                            Anim {
                                duration: Theme.durSmall
                            }
                        }

                        readonly property var w: Net.wifi
                        readonly property bool ready: w !== null && w.running
                        readonly property bool hasDevice: ready && w.device !== null
                        readonly property string message: w === null ? "Wi-Fi needs Quickshell's network module" : !w.running ? "NetworkManager isn't running" : w.device === null ? (w.wiredConnected ? "" : "No Wi-Fi adapter") : !w.hardwareEnabled ? "Wi-Fi is switched off on the computer" : !w.enabled ? "Wi-Fi is off" : w.networks.length === 0 ? "Looking for networks…" : ""
                        readonly property var nets: hasDevice && w.enabled ? w.networks : []
                        // room for the password field and an error line on top of the rows
                        readonly property real extraH: wifiPage.ready ? (w.askNet !== null ? Theme.px(46) : 0) + (w.errorNet !== null && w.errorText.length > 0 ? Theme.px(22) : 0) : 0
                        readonly property real listH: Math.min(wifiList.contentHeight, root.maxListH + extraH)
                        readonly property real wantH: listH + (message.length > 0 ? root.rowH : 0)

                        ListView {
                            id: wifiList
                            x: 0
                            y: 0
                            width: root.tileW
                            height: wifiPage.listH
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: wifiPage.nets

                            // the cable, when one is plugged in
                            header: Item {
                                width: wifiList.width
                                height: wifiPage.ready && wifiPage.w.wiredConnected ? root.rowH + (wifiPage.nets.length > 0 ? 1 : 0) : 0
                                visible: height > 0

                                ListRow {
                                    id: wiredRow
                                    width: parent.width
                                    title: "Wired connection"
                                    status: "Connected"
                                    highlighted: true

                                    // even-sized, so it sits exactly in the middle of the (even) badge
                                    Icon {
                                        size: Theme.px(16)
                                        x: Math.round((parent.width - width) / 2)
                                        y: Math.round((parent.height - height) / 2)
                                        name: "ethernet"
                                        color: wiredRow.glyphColor
                                    }
                                }

                                Line {
                                    visible: wifiPage.nets.length > 0
                                    anchors.bottom: parent.bottom
                                }
                            }

                            delegate: Column {
                                id: netItem
                                required property var modelData
                                required property int index
                                readonly property var net: modelData
                                readonly property var w: wifiPage.w
                                readonly property bool asking: w.askNet === net
                                readonly property bool failed: w.errorNet === net && w.errorText.length > 0

                                width: wifiList.width
                                spacing: 0

                                // the password field takes the keyboard as soon as it opens, and gives
                                // it back to the card when it closes (so Esc closes the card again)
                                onAskingChanged: {
                                    if (asking)
                                        Qt.callLater(() => pass.forceActiveFocus());
                                    else if (pass.activeFocus)
                                        keys.forceActiveFocus();
                                }

                                ListRow {
                                    id: netRow
                                    title: netItem.net.name
                                    highlighted: netItem.net.connected
                                    showLock: netItem.w.secured(netItem.net) && !netItem.net.known
                                    status: netItem.net.stateChanging ? (netItem.net.connected ? "Disconnecting…" : "Connecting…") : netItem.net.connected ? "Connected" : ""
                                    hoverStatus: netItem.net.connected && !netItem.net.stateChanging ? "Disconnect" : ""
                                    sideAction: netItem.net.known && !netItem.net.connected && !netItem.net.stateChanging ? "Forget" : ""
                                    onClicked: netItem.w.activate(netItem.net)
                                    onSideClicked: netItem.w.forget(netItem.net)

                                    WifiIcon {
                                        anchors.centerIn: parent
                                        size: Theme.px(18)
                                        level: netItem.w.level(netItem.net.signalStrength)
                                        color: netRow.glyphColor
                                        dim: netRow.glyphDim
                                    }
                                }

                                // password: Enter (or the button) connects, Esc closes the field
                                Item {
                                    width: parent.width
                                    height: netItem.asking ? Theme.px(46) : 0
                                    visible: netItem.asking

                                    Rectangle {
                                        id: field
                                        x: root.inset
                                        y: Theme.px(2)
                                        width: parent.width - joinBtn.width - 2 * root.inset - Theme.px(8)
                                        height: Theme.px(34)
                                        radius: Theme.px(10)
                                        color: Config.frameColors.tileButton

                                        TextInput {
                                            id: pass
                                            anchors.fill: parent
                                            anchors.leftMargin: Theme.px(12)
                                            anchors.rightMargin: Theme.px(12)
                                            verticalAlignment: TextInput.AlignVCenter
                                            echoMode: TextInput.Password
                                            passwordCharacter: "•"
                                            color: Config.text
                                            selectionColor: Config.frameColors.selectionBackground
                                            selectedTextColor: Config.text
                                            font.family: Theme.font
                                            font.pixelSize: Theme.px(15)
                                            renderType: Text.QtRendering
                                            clip: true
                                            focus: netItem.asking

                                            Component.onCompleted: {
                                                if (netItem.asking)
                                                    Qt.callLater(() => forceActiveFocus());
                                            }

                                            Keys.onReturnPressed: netItem.w.submit(netItem.net, text)
                                            Keys.onEnterPressed: netItem.w.submit(netItem.net, text)
                                            Keys.onEscapePressed: netItem.w.cancelAsk()
                                        }

                                        Txt {
                                            anchors.fill: pass
                                            visible: pass.text.length === 0
                                            text: "Password"
                                            color: Config.frameColors.textTertiary
                                            font.pixelSize: Theme.px(15)
                                        }
                                    }

                                    Rectangle {
                                        id: joinBtn
                                        anchors.right: parent.right
                                        anchors.rightMargin: root.inset
                                        y: field.y
                                        width: Math.ceil(joinText.implicitWidth) + Theme.px(24)
                                        height: field.height
                                        radius: Theme.px(10)
                                        color: pass.text.length > 0 ? Config.text : Config.frameColors.tileButton
                                        scale: joinArea.pressed ? 0.95 : 1

                                        Behavior on color {
                                            CAnim {}
                                        }

                                        Txt {
                                            id: joinText
                                            anchors.centerIn: parent
                                            text: "Join"
                                            font.pixelSize: Theme.px(14)
                                            font.weight: Font.Medium
                                            color: pass.text.length > 0 ? Config.frameColors.background : Config.frameColors.textSecondary
                                        }

                                        MouseArea {
                                            id: joinArea
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: netItem.w.submit(netItem.net, pass.text)
                                        }
                                    }
                                }

                                // why the last attempt failed
                                Txt {
                                    width: parent.width
                                    height: netItem.failed ? Theme.px(22) : 0
                                    visible: netItem.failed
                                    // in line with the text in the password field, without one with the name
                                    leftPadding: root.inset + Theme.px(12) + (netItem.asking ? 0 : root.circleSize)
                                    rightPadding: root.inset
                                    text: netItem.failed ? netItem.w.errorText : ""
                                    font.pixelSize: Theme.fsTiny + 1
                                    color: Config.frameColors.warning
                                    elide: Text.ElideRight
                                }

                                Line {
                                    visible: netItem.index < wifiPage.nets.length - 1
                                }
                            }
                        }

                        ScrollFade {
                            list: wifiList
                        }
                        ListScrollBar {
                            list: wifiList
                        }

                        Note {
                            y: wifiPage.listH
                            visible: wifiPage.message.length > 0
                            text: wifiPage.message
                        }
                    }

                    // ── Bluetooth ─────────────────────────────────────────────────────────
                    Item {
                        id: btPage
                        width: root.tileW
                        height: wantH
                        visible: opacity > 0.01
                        opacity: root.page === "bluetooth" ? 1 : 0

                        Behavior on opacity {
                            Anim {
                                duration: Theme.durSmall
                            }
                        }

                        readonly property var b: Net.bt
                        readonly property bool ready: b !== null && b.available
                        readonly property bool on: ready && b.enabled
                        readonly property bool searching: on && b.adapter.discovering
                        readonly property string message: b === null ? "Bluetooth needs Quickshell's Bluetooth module" : !b.available ? "No Bluetooth adapter (is bluetooth.service running?)" : !b.enabled ? "Bluetooth is off" : b.devices.length === 0 ? "Looking for devices…" : searching ? "Looking for new devices…" : ""
                        readonly property var devs: on ? b.devices : []
                        readonly property real listH: Math.min(btList.contentHeight, root.maxListH + (ready && b.errorDev !== null && b.errorText.length > 0 ? Theme.px(22) : 0))
                        readonly property real wantH: listH + (message.length > 0 ? root.rowH : 0)

                        ListView {
                            id: btList
                            x: 0
                            y: 0
                            width: root.tileW
                            height: btPage.listH
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: btPage.devs

                            delegate: Column {
                                id: devItem
                                required property var modelData
                                required property int index
                                readonly property var dev: modelData
                                readonly property var b: btPage.b
                                readonly property bool known: dev.paired || dev.bonded
                                readonly property bool failed: b.errorDev === dev && b.errorText.length > 0
                                readonly property string battery: dev.connected && dev.batteryAvailable ? Math.round(dev.battery * 100) + "%  ·  " : ""
                                readonly property string glyph: b.glyph(dev)

                                width: btList.width

                                ListRow {
                                    id: devRow
                                    readonly property string busyText: devItem.b.stateText(devItem.dev)
                                    readonly property bool idle: busyText.length === 0
                                    title: devItem.b.label(devItem.dev)
                                    highlighted: devItem.dev.connected
                                    status: !idle ? busyText : devItem.dev.connected ? devItem.battery + "Connected" : ""
                                    hoverStatus: devItem.dev.pairing ? "Cancel" : !idle ? "" : devItem.dev.connected ? "Disconnect" : !devItem.known ? "Pair" : ""
                                    sideAction: idle && devItem.known && !devItem.dev.connected ? "Forget" : ""
                                    onClicked: devItem.b.activate(devItem.dev)
                                    onSideClicked: devItem.b.forget(devItem.dev)

                                    // the kind of device (headphones, mouse …), else the Bluetooth sign
                                    Icon {
                                        anchors.centerIn: parent
                                        size: devItem.glyph === "bluetooth" ? Theme.px(16) : Theme.px(18)
                                        name: devItem.glyph
                                        color: devRow.glyphColor
                                    }
                                }

                                Txt {
                                    width: parent.width
                                    height: devItem.failed ? Theme.px(22) : 0
                                    visible: devItem.failed
                                    leftPadding: root.inset + root.circleSize + Theme.px(12)
                                    rightPadding: root.inset
                                    text: devItem.failed ? devItem.b.errorText : ""
                                    font.pixelSize: Theme.fsTiny + 1
                                    color: Config.frameColors.warning
                                    elide: Text.ElideRight
                                }

                                Line {
                                    visible: devItem.index < btPage.devs.length - 1
                                }
                            }
                        }

                        ScrollFade {
                            list: btList
                        }
                        ListScrollBar {
                            list: btList
                        }

                        Note {
                            y: btPage.listH
                            visible: btPage.message.length > 0
                            text: btPage.message
                        }
                    }
                }

                // ── Done ──────────────────────────────────────────────────────
                Rectangle {
                    id: doneBtn
                    x: root.pad + root.inset
                    y: pages.y + pages.height + Theme.px(8)
                    width: root.tileW - 2 * root.inset
                    height: Theme.px(38)
                    radius: Theme.px(14)
                    color: doneArea.containsMouse ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton
                    scale: doneArea.pressed ? 0.97 : 1

                    Behavior on color {
                        CAnim {}
                    }
                    Behavior on scale {
                        Anim {
                            duration: Theme.durFast
                        }
                    }

                    Txt {
                        anchors.centerIn: parent
                        text: "Done"
                        font.pixelSize: Theme.px(17)
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: doneArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.open
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }
        }
    }

    // ── building blocks ───────────────────────────────────────────────────
    // one network / device
    component ListRow: Item {
        id: row
        property string title
        property string status            // right side, dim
        property string hoverStatus       // right side while the pointer is on the row
        property string sideAction        // e.g. "Forget": its own click, shown on hover
        property bool highlighted         // connected: a white badge with a dark icon (Apple's Control Center)
        property bool showLock
        default property alias icon: iconSlot.data
        readonly property bool hovered: rowArea.containsMouse || sideArea.containsMouse
        // the icon's colours: dark on the white badge, white on the grey one
        readonly property color glyphColor: highlighted ? Config.frameColors.background : Config.text
        readonly property color glyphDim: highlighted ? Qt.rgba(0, 0, 0, 0.3) : Config.frameColors.tileDim
        signal clicked
        signal sideClicked

        width: parent ? parent.width : 0
        height: root.rowH

        // a rounded highlight under the pointer, a little away from the lines and the tile's sides
        Rectangle {
            x: Theme.px(6)
            y: Theme.px(2)
            width: parent.width - 2 * x
            height: parent.height - 2 * y
            radius: Theme.px(12)
            color: Config.frameColors.tileHover
            antialiasing: true
            opacity: row.hovered ? 1 : 0

            Behavior on opacity {
                Anim {
                    duration: Theme.durFast
                }
            }
        }

        // the round badge the icon sits on: white when connected, else grey
        Rectangle {
            id: badge
            x: root.inset
            width: root.circleSize
            height: width
            y: Math.round((parent.height - height) / 2)
            radius: width / 2
            color: row.highlighted ? Config.text : Config.frameColors.tileButton
            antialiasing: true

            Behavior on color {
                CAnim {}
            }
        }

        Item {
            id: iconSlot
            x: badge.x
            width: badge.width
            height: parent.height
        }

        Txt {
            id: nameText
            anchors.left: iconSlot.right
            anchors.leftMargin: Theme.px(12)
            anchors.right: side.left
            anchors.rightMargin: Theme.px(8)
            anchors.verticalCenter: parent.verticalCenter
            text: row.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: Theme.px(15)
            font.weight: Font.Medium
            color: Config.text
        }

        // right side: status text, or the lock of a secured network
        Item {
            id: side
            anchors.right: parent.right
            anchors.rightMargin: root.inset
            height: parent.height
            width: Math.max(statusText.visible ? statusText.implicitWidth : 0, lock.visible ? lock.width : 0, sideText.visible ? sideText.implicitWidth : 0)

            readonly property string shownStatus: row.hovered && row.hoverStatus.length > 0 ? row.hoverStatus : row.status

            Txt {
                id: statusText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !sideText.visible && side.shownStatus.length > 0
                text: side.shownStatus
                font.pixelSize: Theme.fsTiny + 1
                color: Config.frameColors.textSecondary
            }

            Icon {
                id: lock
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: row.showLock && !statusText.visible && !sideText.visible
                size: Theme.px(12)
                name: "lock"
                color: Config.frameColors.textSecondary
            }

            Txt {
                id: sideText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: row.hovered && row.sideAction.length > 0
                text: row.sideAction
                font.pixelSize: Theme.fsTiny + 1
                color: sideArea.containsMouse ? Config.text : Config.frameColors.textSecondary
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }

        // on top of the row's own click area
        MouseArea {
            id: sideArea
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: sideText.implicitWidth + 2 * root.inset
            height: parent.height
            enabled: row.sideAction.length > 0 && row.hovered
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.sideClicked()
        }
    }

    // the thin line between two rows
    component Line: Rectangle {
        x: root.inset
        width: root.tileW - 2 * root.inset
        height: 1
        color: root.lineColor
    }

    // a grey line of text: "Wi-Fi is off", "Looking for networks…"
    component Note: Txt {
        x: 0
        width: root.tileW
        leftPadding: root.inset
        rightPadding: root.inset
        height: root.rowH
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.fsSmall
        color: Config.frameColors.textSecondary
    }

    // the bottom of a list fades out while there is more to scroll to
    component ScrollFade: Rectangle {
        required property ListView list
        x: list.x
        y: list.y + list.height - height
        width: list.width
        height: Theme.px(22)
        opacity: list.contentHeight > list.height + 1 && !list.atYEnd ? 1 : 0
        visible: opacity > 0.01
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(root.tileColor.r, root.tileColor.g, root.tileColor.b, 0)
            }
            GradientStop {
                position: 1
                color: root.tileColor
            }
        }

        Behavior on opacity {
            Anim {
                duration: Theme.durFast
            }
        }
    }

    // a thin bar at the right edge of the tile showing where you are in a long list
    component ListScrollBar: Rectangle {
        required property ListView list
        readonly property bool overflows: list.contentHeight > list.height + 1
        x: list.x + list.width - Theme.px(5)
        y: list.y + Math.max(0, list.visibleArea.yPosition) * list.height
        width: Theme.px(3)
        height: Math.min(list.visibleArea.heightRatio, 1 - Math.max(0, list.visibleArea.yPosition)) * list.height
        radius: width / 2
        color: Config.frameColors.scrollbar
        opacity: overflows ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            Anim {
                duration: Theme.durFast
            }
        }
    }
}
