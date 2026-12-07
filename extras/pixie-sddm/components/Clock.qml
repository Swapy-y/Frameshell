/**
 * frameshell: the clock of the login screen - one line, the time only ("9:41",
 * or "09:41" with use24HourClock=true), in the rounded font.
 *
 * The item is exactly as big as the digits' ink (what you see), so Main.qml
 * can place the visible time precisely; the Text inside is moved to match.
 * The font's own (proportional) digits, so "11:11" is not spaced out; the
 * time stays centred as it changes. A soft shadow keeps it readable on a
 * light wallpaper.
 */
import QtQuick
import QtQuick.Effects

Item {
    id: clock

    property bool use24h: false
    property color hourColor: "white"
    property color minuteColor: hourColor
    property string fontFamily: ""
    property int pixelSize: 160
    property int fontWeight: Font.Bold

    property date now: new Date()
    readonly property string hourText: {
        var h = now.getHours();
        if (!use24h) {
            h = h % 12;
            if (h === 0)
                h = 12;
            return "" + h;              // 12-hour: no leading zero (9:41)
        }
        return (h < 10 ? "0" : "") + h; // 24-hour: 09:41
    }
    readonly property string minuteText: (now.getMinutes() < 10 ? "0" : "") + now.getMinutes()
    readonly property string plainText: hourText + ":" + minuteText

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            var d = new Date();
            if (d.getMinutes() !== clock.now.getMinutes() || d.getHours() !== clock.now.getHours())
                clock.now = d;
        }
    }

    // where the ink is: the digits' height, the current text's width
    TextMetrics {
        id: digitsInk
        font: label.font
        text: "0123456789"
    }
    TextMetrics {
        id: textInk
        font: label.font
        text: clock.plainText
    }

    implicitWidth: Math.ceil(textInk.tightBoundingRect.width)
    implicitHeight: Math.ceil(digitsInk.tightBoundingRect.height)

    Text {
        id: label
        // the colon takes the hours' colour
        text: Qt.colorEqual(clock.hourColor, clock.minuteColor) ? clock.plainText
            : "<font color=\"" + clock.hourColor + "\">" + clock.hourText + ":</font><font color=\""
              + clock.minuteColor + "\">" + clock.minuteText + "</font>"
        textFormat: Qt.colorEqual(clock.hourColor, clock.minuteColor) ? Text.PlainText : Text.StyledText
        color: clock.hourColor
        font.family: clock.fontFamily
        font.pixelSize: clock.pixelSize
        font.weight: clock.fontWeight
        x: -textInk.tightBoundingRect.x
        y: -(baselineOffset + digitsInk.tightBoundingRect.y)
        antialiasing: true
        // drawn from the font's exact curves: smooth edges at this size (Qt 6.7+)
        renderType: Text.CurveRendering !== undefined ? Text.CurveRendering : Text.QtRendering

        layer.enabled: true
        layer.smooth: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "black"
            shadowOpacity: 0.28
            shadowBlur: 0.9
            shadowVerticalOffset: 2
            autoPaddingEnabled: true
        }
    }
}
