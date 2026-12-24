import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  PowerConfirm.qml - "Shut down?", "Restart?" and "Log out?" before it happens
//  (Shut down / Restart / Log out in the power menu, SUPER + M open
//  it: Ui.ask()).
//  Drawn like the password dialog: a black card that grows out of the island
//  (components/IslandSheet.qml), all of it on a rounded tile. No countdown: nothing happens until you choose.
//
//  Enter or the white button goes ahead; Esc, "Cancel" or a click outside the
//  card closes it. Logging out fades the screen to black first
//  (PowerActions.logout(), modules/Curtain.qml).
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    readonly property bool open: Ui.confirm !== ""

    // what the card says; kept while it fades out, so the text never jumps
    readonly property var kinds: ({
            shutdown: {
                title: "Shut down?",
                text: "Save your work before shutting down.",
                button: "Shut down"
            },
            reboot: {
                title: "Restart?",
                text: "Save your work before restarting.",
                button: "Restart"
            },
            logout: {
                title: "Log out?",
                text: "Save your work before logging out.",
                button: "Log out"
            }
        })
    property string shown: "shutdown"
    readonly property var kind: kinds[shown] || kinds.shutdown

    Connections {
        target: Ui
        function onConfirmChanged() {
            if (Ui.confirm !== "" && root.kinds[Ui.confirm] !== undefined)
                root.shown = Ui.confirm;
        }
    }

    function confirm() {
        if (!open)
            return;
        const action = shown;
        if (action === "logout") {
            PowerActions.logout();      // closes the card itself
            return;
        }
        Ui.confirm = "";
        PowerActions.run(action);
    }

    function cancel() {
        Ui.confirm = "";
    }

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
        WlrLayershell.namespace: "frame-confirm"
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

        // Esc / Enter
        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                if (!root.open)
                    return;
                if (event.key === Qt.Key_Escape) {
                    root.cancel();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.confirm();
                    event.accepted = true;
                }
            }
        }

        // a click outside the card says no
        MouseArea {
            anchors.fill: parent
            enabled: root.open
            onPressed: root.cancel()
        }

        // the card, out of the island (components/IslandSheet.qml)
        IslandSheet {
            id: sheet
            open: root.open
            sheetW: card.width
            sheetH: sheet.contentTop + card.height

            Item {
                id: card

                // from the tile's sides to what is on it
                readonly property real inset: Theme.px(14)
                readonly property real pad: Theme.sheetPad + inset
                readonly property real padTop: Theme.sheetPadTop + inset

                width: Theme.px(380) + Theme.sheetExtraW
                height: padTop + column.height + pad
                x: 0
                y: sheet.contentTop



                // swallow clicks so they do not reach the backdrop
                MouseArea {
                    anchors.fill: parent
                }

                // the tile behind it all: the same air on its left, right and bottom, a little less above it
                Rectangle {
                    x: Theme.sheetPad
                    y: Theme.sheetPadTop
                    width: card.width - 2 * x
                    height: card.height - y - Theme.sheetPad
                    radius: Theme.sheetTileRadius
                    color: Config.frameColors.cardBackground
                    antialiasing: true
                }

                Column {
                    id: column
                    x: card.pad
                    y: card.padTop
                    width: card.width - 2 * card.pad
                    spacing: Theme.px(10)

                    // only the title on top (like the Wi-Fi / Bluetooth card)
                    Txt {
                        width: parent.width
                        height: Theme.px(30)
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: root.kind.title
                        font.pixelSize: Theme.px(24)
                        font.family: Theme.fontDisplay
                        font.weight: Font.Medium
                    }

                    Txt {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.kind.text
                        wrapMode: Text.Wrap
                        color: Config.frameColors.textSecondary
                        font.pixelSize: Theme.px(17)
                    }

                    Item {
                        width: 1
                        height: Theme.px(8)
                    }

                    Row {
                        width: parent.width
                        spacing: Theme.px(10)

                        Repeater {
                            model: [
                                {
                                    cancel: true
                                },
                                {
                                    cancel: false
                                }
                            ]

                            Rectangle {
                                id: button
                                required property var modelData
                                readonly property bool primary: !modelData.cancel

                                width: (parent.width - parent.spacing) / 2
                                height: Theme.px(38)
                                radius: Theme.px(14)
                                color: primary ? Config.text : (buttonArea.containsMouse ? Config.frameColors.tileButtonHover : Config.frameColors.tileButton)
                                scale: buttonArea.pressed ? 0.97 : 1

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
                                    text: button.primary ? root.kind.button : "Cancel"
                                    color: button.primary ? Config.frameColors.background : Config.text
                                    font.pixelSize: Theme.px(17)
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: buttonArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.open
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (button.primary)
                                            root.confirm();
                                        else
                                            root.cancel();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
