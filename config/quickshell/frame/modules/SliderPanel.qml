import QtQuick
import qs
import qs.services
import qs.components

// ═══════════════════════════════════════════════════════════════════════════
//  SliderPanel.qml - volume and brightness sliders. Opens when the pointer
//  touches the top-left corner of the screen (a few pixels along the edges act
//  as the hot zone, see Overlay.qml).
//
//  Both rows sit on one rounded dark tile, like the open island's
//  (components/IslandTile.qml). Each row: the icon on a grey circle, the name and the
//  value (in %) above the slider. A click on the speaker mutes / unmutes.
//
//  The panel only shows the rows that work: if your monitor has no brightness
//  control (no brightnessctl / DDC), the brightness row is left out and the
//  panel is shorter.
// ═══════════════════════════════════════════════════════════════════════════
Panel {
    id: root

    // true while the pointer touches the hot corner of the frame (set by Overlay.qml)
    property bool hot: false

    HoverLatch {
        id: latch
        input: root.hot || panelHover.hovered || (root.open && (volumeSlider.dragging || brightnessSlider.dragging))
    }

    // out while the latch is (Click to expand: peeking until clicked, components/Panel.qml)
    peekable: true
    hovering: latch.open
    attachTop: true
    attachLeft: true

    // space between the panel's edges (the frame's inner edge on the top and left -
    // Theme.edge, where the frame is; frameless the panel moves a frame's width out into
    // its place, Theme.frameShift, so it starts at the edge of the screen) and the tile:
    // the same on every side, but for `nudge`: the tile (and the rows on it) sits that much
    // further up and left - the panel itself keeps its place and size
    readonly property real pad: Theme.px(10)
    readonly property real nudge: Theme.px(2)
    readonly property real tileRadius: Theme.tileRadius
    // inside the tile: round the circles, and right of the values / the sliders' ends
    readonly property real inset: Theme.px(9)
    readonly property real insetRight: Theme.px(15)
    readonly property real circle: Theme.px(32)       // a row is as tall as its circle
    readonly property real rowGap: Theme.px(13)       // between the two rows
    readonly property real gap: Theme.px(12)          // between the circle and the label / slider
    readonly property bool showBrightness: Backlight.supported || !Backlight.probed
    // where the names and the sliders start: right of the circles
    readonly property real lead: circle + gap

    contentW: Theme.slidersW
    contentH: Theme.edge + pad + tile.height + pad

    HoverHandler {
        id: panelHover
    }

    // the row names and their values
    component Label: Txt {
        font.pixelSize: Theme.px(13)
        font.weight: Font.Medium
    }

    // the circle behind a row's icon: the same grey as in the island's tiles
    readonly property color circleColor: Config.frameColors.tileButton

    // the tile behind the rows
    Rectangle {
        id: tile
        x: Theme.edge + root.pad - root.nudge
        y: Theme.edge + root.pad - root.nudge
        width: root.contentW - Theme.edge - 2 * root.pad
        height: rows.height + 2 * root.inset
        radius: root.tileRadius
        color: Config.frameColors.cardBackground
        antialiasing: true
    }

    Column {
        id: rows
        x: tile.x + root.inset
        y: tile.y + root.inset
        width: tile.width - root.inset - root.insetRight
        spacing: root.rowGap

        // A row: the icon on a grey circle, the name and the value next to its top, the
        // slider next to its bottom.

        // ── sound ──
        Item {
            width: parent.width
            height: root.circle

            // the speaker: a click mutes / unmutes; it dips when pressed
            Rectangle {
                id: soundCircle
                width: root.circle
                height: width
                radius: width / 2
                color: root.circleColor
                antialiasing: true
                scale: muteArea.pressed ? 0.9 : 1

                Behavior on color {
                    CAnim {}
                }
                Behavior on scale {
                    Anim {
                        duration: Theme.durFast
                        curve: Theme.curveSpring
                    }
                }

                VolumeIcon {
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round((parent.height - height) / 2)
                    size: Theme.px(22)
                    level: Volume.volume
                    muted: Volume.muted
                    color: Volume.muted ? Config.frameColors.textSecondary : Config.text
                    dim: Config.frameColors.tileDim      // (the parts not lit: lighter than the circle)
                }

                MouseArea {
                    id: muteArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: Volume.ready
                    onClicked: Volume.toggleMute()
                }
            }

            Label {
                x: root.lead
                y: 0
                text: "Sound"
            }
            Label {
                anchors.right: parent.right
                y: 0
                text: !Volume.ready ? "" : (Volume.muted ? "Muted" : Math.round(Volume.volume * 100) + "%")
                color: Config.frameColors.textSecondary
            }

            FSlider {
                id: volumeSlider
                x: root.lead
                y: Theme.px(19)
                width: parent.width - x
                trackColor: Config.frameColors.tileTrack
                value: Volume.muted ? 0 : Volume.volume
                interactive: Volume.ready
                onMoved: v => Volume.setVolume(v)
            }
        }

        // ── brightness (left out when the screen cannot be controlled) ──
        Item {
            visible: root.showBrightness
            width: parent.width
            height: root.circle

            Rectangle {
                width: root.circle
                height: width
                radius: width / 2
                color: root.circleColor
                antialiasing: true

                Icon {
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round((parent.height - height) / 2)
                    size: Theme.px(22)
                    name: "sun"
                }
            }

            Label {
                x: root.lead
                y: 0
                text: "Brightness"
            }
            Label {
                anchors.right: parent.right
                y: 0
                text: Backlight.supported ? Math.round(Backlight.value * 100) + "%" : ""
                color: Config.frameColors.textSecondary
            }

            FSlider {
                id: brightnessSlider
                x: root.lead
                y: Theme.px(19)
                width: parent.width - x
                trackColor: Config.frameColors.tileTrack
                value: Backlight.value
                interactive: Backlight.supported
                onMoved: v => Backlight.setValue(v)
            }
        }
    }
}
