// One event of a day: a bar in the colour of its calendar, the title, and the time below it.
// Used by the Calendar widget and by the calendar in the menu bar.
import QtQuick
import "Fonts.js" as Fonts
import "I18n.js" as I18n

Item {
    id: ev
    property var event: ({})            // { t: title, c: colour, a: all day, s / e: minutes, -1 = another day } (calendar-events.py)
    property bool use24h: true
    property color fg: "white"
    property color fgSub: "grey"
    property string fam: "Open Runde"
    property real titlePx: 16
    property real timePx: 13
    property real barW: 4
    property real gap: 8                // between the bar and the text
    height: col.height

    function clock(minutes) {
        var h = Math.floor(minutes / 60) % 24, m = String(minutes % 60).padStart(2, "0");
        return use24h ? String(h).padStart(2, "0") + ":" + m : (h % 12 === 0 ? 12 : h % 12) + ":" + m + (h < 12 ? " AM" : " PM");
    }
    readonly property string time: {
        if (event.a) return I18n.tr("All day");
        if (event.s === event.e) return clock(event.s);
        if (event.s < 0) return I18n.tr("until") + " " + clock(event.e);        // began the day before
        return clock(event.s) + " \u2013" + (event.e >= 0 ? " " + clock(event.e) : "");
    }

    Rectangle {
        width: ev.barW; height: parent.height
        radius: width / 2
        color: ev.event.c
    }
    Column {
        id: col
        x: Math.round(ev.barW + ev.gap)
        width: parent.width - x
        Text {
            width: parent.width
            text: ev.event.t || I18n.tr("Untitled")
            textFormat: Text.PlainText           // titles come from other people's invitations
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
            maximumLineCount: 1
            color: ev.fg
            font.family: Fonts.forWeight(Font.DemiBold, ev.fam)
            font.pixelSize: ev.titlePx
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            text: ev.time
            elide: Text.ElideRight
            color: ev.fgSub
            font.family: ev.fam
            font.pixelSize: ev.timePx
        }
    }
}
