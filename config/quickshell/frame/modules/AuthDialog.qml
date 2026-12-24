import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  AuthDialog.qml - the password dialog for apps that need admin rights
//  (pkexec, saving a system file, installing software). It is drawn like the
//  launcher: a black card that grows out of the island
//  (components/IslandSheet.qml), all of it on a rounded tile, with only "Authentication required" (no icon,
//  like the other pop-ups) and the password field - no buttons (the password
//  is asked for the account polkit picks).
//
//  Type the password and press Enter; Esc says no. A wrong password says so
//  under the field and you can try again.
//
//  This file only draws the dialog. PolkitAuth.qml is the agent that receives
//  the requests and sets `flow` (a Quickshell AuthFlow, null when nothing is
//  being asked).
// ═══════════════════════════════════════════════════════════════════════════
Scope {
    id: root

    property var flow: null
    readonly property bool open: flow !== null && flow !== undefined

    property bool busy: false           // password sent, waiting for the answer
    property string errorText: ""

    // what the card shows; kept while it fades out after the request is done
    property bool showInput: false      // the request wants the typed text visible (not a password)

    onFlowChanged: {
        if (!flow)
            return;
        busy = false;
        errorText = "";
        refreshPrompt();
        input.text = "";
        focusTimer.restart();
    }

    function refreshPrompt() {
        if (!flow)
            return;
        showInput = !!flow.responseVisible;
        if (flow.supplementaryMessage && flow.supplementaryMessage.length > 0)
            errorText = flow.supplementaryMessage;
    }

    function submit() {
        if (!flow || busy || !flow.isResponseRequired)
            return;
        busy = true;
        errorText = "";
        flow.submit(input.text);
    }

    function cancel() {
        if (flow)
            flow.cancelAuthenticationRequest();
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true

        function onIsResponseRequiredChanged() {
            if (root.flow.isResponseRequired) {
                root.busy = false;
                root.refreshPrompt();
                focusTimer.restart();
            }
        }
        function onInputPromptChanged() {
            root.refreshPrompt();
        }
        function onResponseVisibleChanged() {
            root.refreshPrompt();
        }
        function onSupplementaryMessageChanged() {
            root.refreshPrompt();
        }
        function onAuthenticationFailed() {
            root.busy = false;
            root.errorText = "Wrong password, try again";
            input.text = "";
            focusTimer.restart();
        }
    }

    // the keyboard arrives a moment after the window maps
    Timer {
        id: focusTimer
        interval: 50
        onTriggered: input.forceActiveFocus()
    }

    PanelWindow {
        id: win
        // black like the frame, in every theme: the frame's colours for its pieces too
        readonly property bool framePalette: true

        visible: root.open || sheet.shown

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "frame-auth"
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

        // it catches every click while the dialog is open
        MouseArea {
            anchors.fill: parent
            onPressed: input.forceActiveFocus()
        }

        // the card, out of the island (components/IslandSheet.qml)
        IslandSheet {
            id: sheet
            open: root.open
            sheetW: card.width
            sheetH: sheet.contentTop + card.height

            Item {
                id: card

                // the sizes of the other pop-ups ("Shut down?", the Wi-Fi / Bluetooth card)
                // from the tile's sides to what is on it
                readonly property real inset: Theme.px(14)
                readonly property real pad: Theme.sheetPad + inset
                readonly property real padTop: Theme.sheetPadTop + inset
                readonly property real innerW: width - 2 * pad

                width: Theme.px(380) + Theme.sheetExtraW
                height: padTop + column.height + pad
                x: 0
                y: sheet.contentTop


                // swallow clicks so they do not reach the backdrop
                MouseArea {
                    anchors.fill: parent
                    onPressed: input.forceActiveFocus()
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
                    width: card.innerW
                    spacing: Theme.px(10)

                    // only the title on top, like the other pop-ups (no icon)
                    Txt {
                        width: parent.width
                        height: Theme.px(30)
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: "Authentication required"
                        font.pixelSize: Theme.px(24)
                        font.family: Theme.fontDisplay
                        font.weight: Font.Medium
                    }

                    Item {
                        width: 1
                        height: Theme.px(4)
                    }

                    // password field, like the launcher's search bar: a filled field, no outline,
                    // no placeholder
                    Rectangle {
                        width: parent.width
                        height: Theme.px(40)
                        radius: Theme.px(12)
                        color: Config.frameColors.tileButton

                        TextInput {
                            id: input
                            anchors.fill: parent
                            anchors.leftMargin: Theme.px(14)
                            anchors.rightMargin: Theme.px(14)
                            verticalAlignment: TextInput.AlignVCenter
                            // the dots in the middle, like the login screen's (shown text: from the left)
                            horizontalAlignment: root.showInput ? TextInput.AlignLeft : TextInput.AlignHCenter
                            echoMode: root.showInput ? TextInput.Normal : TextInput.Password
                            // the dots as on the login screen (SDDM) and the lock screen:
                            // "●" in the system's sans font, 13 px, 2 px apart (LockView.qml)
                            passwordCharacter: "\u25CF"
                            enabled: root.open && !root.busy
                            color: Config.text
                            selectionColor: Config.frameColors.selectionBackground
                            selectedTextColor: Config.text
                            font.family: root.showInput ? Theme.font : "Sans Serif"
                            font.pixelSize: root.showInput ? Theme.px(17) : Theme.px(13)
                            font.letterSpacing: root.showInput ? 0 : Theme.px(2)
                            renderType: Text.QtRendering
                            clip: true
                            // no text cursor: no blinking caret in the field ...
                            cursorDelegate: Item {}
                            // ... and the normal arrow over it, not the I-beam
                            HoverHandler {
                                cursorShape: Qt.ArrowCursor
                            }

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    root.cancel();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.submit();
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    // wrong password / messages from the system: only there when there is one
                    Txt {
                        visible: root.errorText !== ""
                        width: parent.width
                        height: Theme.px(16)
                        horizontalAlignment: Text.AlignHCenter
                        text: root.errorText
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Config.frameColors.warning
                        font.pixelSize: Theme.px(13)
                    }
                }
            }
        }
    }
}
