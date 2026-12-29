// macOS  style Calendar widget (month grid, today in red).
//   size:  "small" 158x158 · "medium" 338x158 · "large" 338x354   (macOS point sizes, times scaleF) – same as the Weather widget
//   style: "liquid" – Liquid Glass: the wallpaper behind the widget is blurred + refracted by liquidglass.frag, using the
//                     Appearance sliders (Translucency / Blur / Liquid strength)
//          "normal" – solid card
//   mode:  "auto"  – follows the shell's Dark / Light setting (Settings → Appearance)
//          "light" – bright glass, dark text
//          "dark"  – dark glass, white text
//
//   small  : month name + month grid
//   medium : weekday + big day number + month on the left, month grid on the right
//   large  : big month / year header + large month grid
//
// Days with events get dots in the colours of their calendars, and a click on a day lists its events: in place of the month
// (small, large) or on the left of it (medium). The data comes from MacWidgets.qml; without it this is the plain month.
//
// The buttons at the top go to other months and back to today: "‹ Today ›" like the Calendar app (large), "‹ ● ›" like the
// small month in its sidebar (small, medium).
//
// The item's own x / y are its position on the screen, which is how the glass knows which part of the wallpaper
// sits behind it (it follows the widget while it is dragged).
import QtQuick
import QtQuick.Effects
import "Fonts.js" as Fonts
import "I18n.js" as I18n

Item {
    id: w

    // ── look ──
    property string style: "liquid"
    property string size: "small"
    property string mode: "auto"        // "auto" | "light" | "dark"
    property real scaleF: 1.0
    property string fam: "Open Runde"
    property real screenX: x
    property real screenY: y
    property int weekStart: 0           // 0 = Sunday, 1 = Monday

    // ── events ──
    property bool hasEvents: false      // there is a calendar service: days can be clicked
    property var eventMonths: ({})      // "2026-12" -> day of the month -> [{ t: title, c: colour, a: all day, s / e: minutes, -1 = another day }]
    property string openDay: ""         // "2026-12-25": the day whose events are listed ("" = none)
    property bool use24h: true
    signal dayClicked(string day)       // the new openDay

    property string shownMonth: ""      // "2027-01": the month on show ("" = the current one)
    signal monthClicked(string month)   // the new shownMonth

    // ── liquid glass inputs (the Appearance sliders) ──
    property bool glassReady: false     // liquidglass.frag.qsb compiled
    property url shaderUrl: ""
    property url wallUrl: ""
    property string wallVideo: ""        // animated wallpaper to play behind the glass ("" = none / real-time glass off)
    property bool wallPaused: false      // desktop covered / Game Mode: keep the decoder idle
    property real screenW: 1920
    property real screenH: 1080
    property real glassOpacity: 0.42    // Translucency
    property real glassBlur: 5          // Blur
    property real glassLiquid: 1.0      // Liquid strength
    property real glassRim: 0.45
    property color borderTint: "#8A9AB5"      // Control Center border colour
    property real glassGrain: 0.03
    property bool darkGlass: true       // the shell's Dark / Light setting (used by mode "auto")
    property bool preview: false        // inside the Settings gallery: no wallpaper, simplified glass

    // ── desktop edit mode ──
    property bool editing: false

    signal glassFailed()                // the shader did not compile / load → MacWidgets falls back to the frosted card

    readonly property bool isSmall: size === "small"
    readonly property bool isMedium: size === "medium"
    readonly property bool isLarge: size === "large"
    // Small / Medium are slightly enlarged; Large shares the widened footprint without stretching its vertical content.
    readonly property real s: scaleF * (isSmall ? 168 / 158 : (isMedium ? 358 / 338 : 1.0))
    readonly property real radiusPx: 28 * s
    readonly property bool glassOn: style === "liquid" && glassReady && !preview && wallUrl != ""
    width: (isSmall ? 158 : (isLarge ? 358 : 338)) * s
    height: (isLarge ? 354 : 168) * scaleF

    // ── light / dark ──
    readonly property bool dark: mode === "dark" || (mode !== "light" && darkGlass)
    readonly property color fg: dark ? Qt.rgba(1, 1, 1, 0.96) : Qt.rgba(0, 0, 0, 0.86)
    readonly property color fgSub: dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.45)
    readonly property color red: dark ? "#FF453A" : "#FF3B30"
    readonly property color line: dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
    // glass tint: stronger than the Weather widget's, so black (light mode) / white (dark mode) text stays readable on any wallpaper
    readonly property real tint: Math.min(0.92, dark ? 0.06 + glassOpacity * 0.5 : 0.45 + glassOpacity * 0.9)

    // ── date ──
    property var now: new Date()
    Timer {   // roll over at midnight (and pick up clock / time-zone changes)
        interval: 30000
        repeat: true
        running: true
        onTriggered: { var d = new Date(); if (d.toDateString() !== w.now.toDateString()) w.now = d; }
    }
    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    readonly property var letters: ["S", "M", "T", "W", "T", "F", "S"]
    function keyOf(d) { return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0"); }
    readonly property string monthKey: shownMonth || keyOf(now)
    readonly property bool isNow: monthKey === keyOf(now)
    readonly property var cal: {        // the month on show; today = 0 when it is another month
        var d = w.now, y = parseInt(w.monthKey.substring(0, 4), 10), m = parseInt(w.monthKey.substring(5), 10) - 1;
        var first = new Date(y, m, 1).getDay();
        return { year: y, month: m, today: w.isNow ? d.getDate() : 0, weekday: d.getDay(),
                 lead: (first - w.weekStart + 7) % 7, days: new Date(y, m + 1, 0).getDate() };
    }
    function goMonth(by) {              // 0 = back to today
        var key = keyOf(by === 0 ? now : new Date(cal.year, cal.month + by, 1));
        monthClicked(key === keyOf(now) ? "" : key);
    }
    // a new month slides in from the side it is on
    property string lastKey: ""
    onMonthKeyChanged: {
        if (lastKey !== "") { slideIn.from = (monthKey > lastKey ? 16 : -16) * s; monthIn.restart(); }
        lastKey = monthKey;
    }
    ParallelAnimation {
        id: monthIn
        NumberAnimation { id: slideIn; target: gridShift; property: "x"; to: 0; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: grid; property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
    }
    // a day of another month (it was left open over midnight) counts as closed
    readonly property int shownDay: hasEvents && openDay.startsWith(monthKey + "-") ? parseInt(openDay.substring(8), 10) : 0
    readonly property bool monthShown: shownDay === 0 || isMedium
    function eventsOn(day) { return hasEvents && eventMonths[monthKey] ? (eventMonths[monthKey][day] || []) : []; }
    function clock(minutes) {
        var h = Math.floor(minutes / 60) % 24, m = String(minutes % 60).padStart(2, "0");
        return use24h ? String(h).padStart(2, "0") + ":" + m : (h % 12 === 0 ? 12 : h % 12) + ":" + m + (h < 12 ? " AM" : " PM");
    }
    function eventTime(ev) {
        if (ev.a) return I18n.tr("All day");
        if (ev.s === ev.e) return clock(ev.s);
        if (ev.s < 0) return I18n.tr("until") + " " + clock(ev.e);        // began the day before
        return clock(ev.s) + " \u2013" + (ev.e >= 0 ? " " + clock(ev.e) : "");
    }

    // ───────────────────────── background ─────────────────────────
    // Normal: solid card
    Rectangle {
        anchors.fill: parent
        visible: w.style === "normal"
        radius: w.radiusPx
        gradient: Gradient {
            GradientStop { position: 0.0; color: w.dark ? "#3A3A3D" : "#FFFFFF" }
            GradientStop { position: 1.0; color: w.dark ? "#2A2A2D" : "#EFEFF3" }
        }
    }

    // Liquid fallback / gallery preview: frosted card (while the shader builds, if it fails, and in Settings)
    Rectangle {
        anchors.fill: parent
        visible: w.style === "liquid" && !w.glassOn
        radius: w.radiusPx
        gradient: Gradient {
            GradientStop { position: 0.0; color: w.dark ? Qt.rgba(0.22, 0.22, 0.25, 0.82) : Qt.rgba(1.0, 1.0, 1.0, 0.88) }
            GradientStop { position: 1.0; color: w.dark ? Qt.rgba(0.13, 0.13, 0.15, 0.82) : Qt.rgba(0.92, 0.92, 0.95, 0.88) }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, w.dark ? 0.10 : 0.35) }
                GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }
    }

    // Liquid Glass: wallpaper crop → blur → refraction shader (the same maths as the Dock and the Weather widget)
    Loader {
        id: glassLoader
        anchors.fill: parent
        active: w.glassOn
        sourceComponent: Item {
            id: gl
            // ── render once, then rest (saves GPU and RAM) ──
            // The wallpaper -> blur textures are captured when something changed (wallpaper, size, position, blur) and then left alone.
            // They only stream while an animated wallpaper plays inside the glass, or for a moment while the widget is moved / resized.
            property bool moving: false
            readonly property bool streaming: w.wallVideo !== "" || moving
            readonly property string capSig: [w.wallUrl, w.screenX, w.screenY, w.screenW, w.screenH, w.width, w.height, w.glassBlur, w.shaderUrl].join("|")
            onCapSigChanged: { moving = true; settle.restart(); }
            property int capStep: 0
            function recap() { capStep = 0; capTimer.restart(); }
            Timer { id: settle; interval: 450; onTriggered: { gl.moving = false; gl.recap(); } }
            Timer {
                id: capTimer
                interval: 60
                onTriggered: {
                    // two stages, in order: the wallpaper capture first, then the blur that reads it
                    if (gl.capStep === 0) bsrc.scheduleUpdate(); else blurred.scheduleUpdate();
                    gl.capStep++;
                    if (gl.capStep < 2) capTimer.restart();
                }
            }
            Component.onCompleted: recap()
            readonly property real margin: 72           // backdrop captured around the widget (blur + refraction reach)
            readonly property real padPx: 10            // shader item padding (soft shadow)
            readonly property real ds: w.glassBlur >= 8 ? 0.5 : 1.0
            readonly property real bn: Math.min(1.0, w.glassBlur * 1.4 * ds / 64.0)

            // the part of the wallpaper behind the widget, laid out exactly like the screen
            Item {
                id: backdrop
                width: w.width + 2 * (gl.padPx + gl.margin)
                height: w.height + 2 * (gl.padPx + gl.margin)
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#2f6bff" }
                        GradientStop { position: 0.5; color: "#b44cff" }
                        GradientStop { position: 1.0; color: "#ff8a3d" }
                    }
                }
                Image {
                    x: -(w.screenX - gl.padPx - gl.margin)
                    y: -(w.screenY - gl.padPx - gl.margin)
                    width: w.screenW
                    height: w.screenH
                    source: w.wallUrl
                    onStatusChanged: if (status === Image.Ready) { gl.moving = true; settle.restart(); }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: w.screenW
                    smooth: true
                }
                LiveWall {
                    x: -(w.screenX - gl.padPx - gl.margin)
                    y: -(w.screenY - gl.padPx - gl.margin)
                    width: w.screenW
                    height: w.screenH
                    video: w.wallVideo
                    live: w.wallVideo !== ""
                    paused: w.wallPaused
                }
            }
            ShaderEffectSource {
                id: bsrc
                sourceItem: backdrop
                hideSource: true
                live: gl.streaming
                visible: false
                textureSize: Qt.size(Math.max(1, Math.round(backdrop.width * gl.ds)),
                                     Math.max(1, Math.round(backdrop.height * gl.ds)))
            }
            MultiEffect {
                id: blurFx
                source: bsrc
                width: backdrop.width * gl.ds
                height: backdrop.height * gl.ds
                blurEnabled: true
                blurMax: 64
                blur: gl.bn
                autoPaddingEnabled: false
                visible: false
            }
            ShaderEffectSource {
                id: blurred
                sourceItem: blurFx
                live: gl.streaming
                visible: false
            }
            ShaderEffect {
                x: -gl.padPx
                y: -gl.padPx
                width: w.width + 2 * gl.padPx
                height: w.height + 2 * gl.padPx
                fragmentShader: w.shaderUrl
                onStatusChanged: if (status === ShaderEffect.Error) w.glassFailed()

                property variant src: blurred
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d glassSize: Qt.vector2d(w.width, w.height)
                property vector2d srcSize: Qt.vector2d(backdrop.width, backdrop.height)
                property vector2d srcOffset: Qt.vector2d(gl.margin, gl.margin)
                property real pad: gl.padPx
                property real radius: w.radiusPx
                property real bezel: Math.min(Math.min(w.width, w.height) * 0.36, 26)
                property real thickness: 30 * w.glassLiquid
                property real dispersion: 0.06 * w.glassLiquid
                property real magnify: 0.08 * w.glassLiquid * Math.min(1, 90 / w.height)
                property real rim: w.glassRim
                property real grain: w.glassGrain * 0.15   // much finer / quieter than the Dock's noise
                property real blurPx: 1.0            // tiny residual smoothing; the real blur is the MultiEffect pre-pass
                property real tintMix: w.tint
                property real saturation: 1.25
                property real dark: w.dark ? 1 : 0   // this widget's own light / dark mode, not the shell's
                property real debug: 0
                property real shadowAmt: 0           // no drop shadow
                property real flatInner: 1           // no darker inner edge (needs the rebuilt liquidglass shader)
                property real rimTint: 1             // rim + border follow the glass's own colour
                property real ringW: 0               // the border is the Control Center CornerBorder below
            }
        }
    }

    // Control Center border (all styles)
    CornerBorder {
        z: 2
        anchors.fill: parent
        cornerR: w.radiusPx
        dark: w.dark
        tint: w.borderTint
        lineW: 0.8
    }

    // ───────────────────────── content ─────────────────────────
    readonly property real pad: 15 * s

    // The month grid: weekday letters, then up to 6 rows of days. Today sits in a red circle.
    //
    // Every position and size below is a whole pixel, and the circle and the day number share one box. Fractional
    // positions made the circle (anti-aliased, can sit on a half pixel) and the digits (text is drawn on whole pixels)
    // land up to a pixel apart, which is what looked off-centre. (Open Runde's digits are exactly as tall as the gap
    // between its ascent and descent, so a text box centred on the circle also centres the digits.)
    //
    // The desktop makes the card larger than the sizes above, so the grid is laid out from the card's real size: `x` / `r` are the
    // gaps left and right of it, `b` the gap below. The weeks this month has (4 to 6) share the height evenly.
    readonly property var gridSpec: isSmall ? { x: 12, r: 12, y: 32, b: 8, wdH: 16, wdPx: 10.5, dayPx: 11.5, circ: 17 }
                                  : (isMedium ? { x: 175, r: 11, y: 11, b: 8, wdH: 18, wdPx: 11, dayPx: 12.5, circ: 18 }
                                              : { x: 15, r: 15, y: 58, b: 8, wdH: 24, wdPx: 13, dayPx: 19, circ: 33 })
    Item {
        id: grid
        visible: w.monthShown
        transform: Translate { id: gridShift }
        x: Math.round(w.gridSpec.x * w.s)
        y: Math.round(w.gridSpec.y * w.s)
        width: Math.round(w.width - w.gridSpec.r * w.s) - x
        height: Math.round(w.height - w.gridSpec.b * w.s) - y
        readonly property real cw: width / 7
        readonly property int wdH: Math.round(w.gridSpec.wdH * w.s)
        readonly property int rows: Math.ceil((w.cal.lead + w.cal.days) / 7)
        readonly property int rowH: Math.floor(Math.min((height - wdH) / rows, cw * 1.25))     // capped, so a 4-week February does not fall apart
        readonly property int dayTop: wdH + Math.round((height - wdH - rows * rowH) / 2)
        readonly property real wdPx: w.gridSpec.wdPx * w.s
        readonly property real dayPx: w.gridSpec.dayPx * w.s
        readonly property int circ: 2 * Math.round(w.gridSpec.circ * w.s / 2)      // even, so the centre is a whole pixel

        Repeater {
            model: 7
            delegate: Text {
                required property int index
                x: Math.round((index + 0.5) * grid.cw - implicitWidth / 2)
                y: Math.round((grid.wdH - implicitHeight) / 2)
                text: w.letters[(index + w.weekStart) % 7]
                color: w.fgSub
                font.family: Fonts.forWeight(Font.DemiBold, w.fam)
                font.pixelSize: grid.wdPx
                font.weight: Font.DemiBold
            }
        }
        // the dots go under the circle, or into its lower edge where the rows are too tight for that
        readonly property int dot: Math.max(3, Math.round((w.isLarge ? 5 : 3) * w.s))
        readonly property bool dotsBelow: rowH - circ >= 2 * (dot + 1)

        Repeater {
            model: 42
            delegate: Item {
                id: cell
                required property int index
                readonly property int day: index - w.cal.lead + 1
                readonly property bool valid: day >= 1 && day <= w.cal.days
                readonly property bool isToday: valid && day === w.cal.today
                readonly property var dotColors: {
                    var evs = valid ? w.eventsOn(day) : [], out = [];
                    for (var i = 0; i < evs.length && out.length < 3; i++) if (out.indexOf(evs[i].c) < 0) out.push(evs[i].c);
                    return out;
                }
                visible: valid
                // the box that holds the circle and the number: a whole-pixel square centred in the cell
                x: Math.round((index % 7 + 0.5) * grid.cw) - grid.circ / 2
                y: grid.dayTop + Math.floor(index / 7) * grid.rowH + Math.round((grid.rowH - grid.circ) / 2)
                width: grid.circ
                height: grid.circ
                Rectangle {
                    visible: cell.isToday
                    anchors.fill: parent
                    radius: width / 2
                    color: w.red
                }
                Rectangle {   // the day listed on the left (medium)
                    visible: !cell.isToday && cell.day === w.shownDay
                    anchors.fill: parent
                    radius: width / 2
                    color: w.line
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: grid.dotsBelow ? grid.circ + 1 : grid.circ - grid.dot
                    spacing: Math.max(1, Math.round(grid.dot / 2))
                    Repeater {
                        model: cell.dotColors
                        delegate: Rectangle {
                            required property string modelData
                            width: grid.dot; height: grid.dot; radius: grid.dot / 2
                            color: cell.isToday && !grid.dotsBelow ? "white" : modelData
                        }
                    }
                }
                MouseArea {   // the whole cell, not only the circle
                    anchors.centerIn: parent
                    width: Math.floor(grid.cw); height: grid.rowH
                    enabled: w.hasEvents
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: w.dayClicked(cell.day === w.shownDay ? "" : w.monthKey + "-" + String(cell.day).padStart(2, "0"))
                }
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: cell.day
                    color: cell.isToday ? "white" : w.fg
                    font.family: Fonts.forWeight((cell.isToday ? Font.Bold : Font.DemiBold), w.fam)
                    font.pixelSize: grid.dayPx
                    font.weight: cell.isToday ? Font.Bold : Font.DemiBold
                }
            }
        }
    }

    // ── small: month name above the grid ──
    Text {
        visible: w.isSmall && w.monthShown
        x: 13 * w.s
        y: 10 * w.s
        width: nav.x - x - 2 * w.s
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9
        text: w.cal.year === w.now.getFullYear() ? w.monthNames[w.cal.month].toUpperCase()
                                                 : w.monthNames[w.cal.month].substring(0, 3).toUpperCase() + " " + w.cal.year
        color: w.red
        font.family: Fonts.forWeight(Font.Bold, w.fam)
        font.pixelSize: 13 * w.s
        font.weight: Font.Bold
    }

    // ── medium: weekday, big day number and month on the left; for another month its name and year ──
    Rectangle {   // divider
        visible: w.isMedium
        x: 164 * w.s; y: 16 * w.s
        width: 1; height: w.height - 32 * w.s
        color: w.line
    }
    Text {
        visible: w.isMedium && w.shownDay === 0
        x: w.pad
        y: 14 * w.s
        width: nav.x - x - 2 * w.s
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9
        text: (w.isNow ? w.dayNames[w.cal.weekday] : w.monthNames[w.cal.month]).toUpperCase()
        color: w.red
        font.family: Fonts.forWeight(Font.Bold, w.fam)
        font.pixelSize: 13 * w.s
        font.weight: Font.Bold
    }
    Text {
        visible: w.isMedium && w.shownDay === 0
        x: w.pad - 1 * w.s
        y: 30 * w.s
        text: w.isNow ? w.cal.today : w.cal.year
        color: w.fg
        font.family: w.fam
        font.pixelSize: 58 * w.s
        font.weight: Font.Light
    }
    Text {
        visible: w.isMedium && w.shownDay === 0 && w.isNow
        x: w.pad
        y: w.height - w.pad + 1 * w.s - implicitHeight
        width: 142 * w.s
        elide: Text.ElideRight
        text: w.monthNames[w.cal.month] + " " + w.cal.year
        color: w.fgSub
        font.family: Fonts.forWeight(Font.DemiBold, w.fam)
        font.pixelSize: 14 * w.s
        font.weight: Font.DemiBold
    }

    // ── large: month + year header, hairline under the weekday row ──
    Row {
        visible: w.isLarge && w.monthShown
        x: w.pad
        y: 13 * w.s
        spacing: 7 * w.s
        Text {
            text: w.monthNames[w.cal.month]
            color: w.red
            font.family: Fonts.forWeight(Font.DemiBold, w.fam)
            font.pixelSize: 26 * w.s
            font.weight: Font.DemiBold
        }
        Text {
            text: w.cal.year
            color: w.fgSub
            font.family: Fonts.forWeight(Font.DemiBold, w.fam)
            font.pixelSize: 26 * w.s
            font.weight: Font.DemiBold
        }
    }
    Rectangle {
        visible: w.isLarge && w.monthShown
        x: w.pad
        y: grid.y + grid.wdH
        width: w.width - 2 * w.pad
        height: 1
        color: w.line
    }

    // ── the events of one day ──
    Item {
        id: dayView
        visible: w.shownDay > 0
        readonly property var events: visible ? w.eventsOn(w.shownDay) : []
        readonly property string weekday: w.dayNames[new Date(w.cal.year, w.cal.month, Math.max(1, w.shownDay)).getDay()]
        x: Math.round((w.isSmall ? 13 : 15) * w.s)
        y: Math.round((w.isSmall ? 10 : (w.isMedium ? 14 : 13)) * w.s)
        width: Math.round(w.isMedium ? 142 * w.s : w.width - 2 * x)
        height: w.height - y - Math.round(10 * w.s)

        // a click anywhere goes back to the month (the list needs its own: it keeps the clicks that land on it)
        component BackArea: MouseArea { cursorShape: Qt.PointingHandCursor; onClicked: w.dayClicked("") }
        BackArea { anchors.fill: parent }

        Row {
            id: dayHead
            spacing: (w.isLarge ? 7 : 4) * w.s
            readonly property real px: (w.isLarge ? 26 : 13) * w.s
            Text {   // back to the month (medium still shows it)
                visible: !w.isMedium
                text: "\u2039"
                color: w.fgSub
                font.family: Fonts.forWeight(Font.DemiBold, w.fam)
                font.pixelSize: dayHead.px
                font.weight: Font.DemiBold
            }
            Text {
                text: w.isLarge ? dayView.weekday : dayView.weekday.substring(0, 3).toUpperCase()
                color: w.red
                font.family: Fonts.forWeight(w.isLarge ? Font.DemiBold : Font.Bold, w.fam)
                font.pixelSize: dayHead.px
                font.weight: w.isLarge ? Font.DemiBold : Font.Bold
            }
            Text {
                text: w.shownDay + " " + w.monthNames[w.cal.month].substring(0, 3)
                color: w.fgSub
                font.family: Fonts.forWeight(w.isLarge ? Font.DemiBold : Font.Bold, w.fam)
                font.pixelSize: dayHead.px
                font.weight: w.isLarge ? Font.DemiBold : Font.Bold
            }
        }
        Text {
            visible: dayView.events.length === 0
            anchors.centerIn: dayList
            text: I18n.tr("No Events")
            color: w.fgSub
            font.family: Fonts.forWeight(Font.DemiBold, w.fam)
            font.pixelSize: (w.isLarge ? 17 : 12) * w.s
            font.weight: Font.DemiBold
        }
        ListView {
            id: dayList
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: dayHead.bottom; topMargin: Math.round((w.isLarge ? 12 : 6) * w.s) }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: Math.round((w.isLarge ? 10 : 5) * w.s)
            model: dayView.events
            BackArea { parent: dayList.contentItem; width: dayList.width; height: Math.max(dayList.height, dayList.contentHeight) }
            delegate: Item {
                id: ev
                required property var modelData
                width: dayList.width
                height: evText.height
                Rectangle {
                    width: Math.max(3, Math.round((w.isLarge ? 4 : 3) * w.s)); height: parent.height
                    radius: width / 2
                    color: ev.modelData.c
                }
                Column {
                    id: evText
                    x: Math.round((w.isLarge ? 12 : 8) * w.s)
                    width: parent.width - x
                    Text {
                        width: parent.width
                        text: ev.modelData.t || I18n.tr("Untitled")
                        textFormat: Text.PlainText           // titles come from other people's invitations
                        horizontalAlignment: Text.AlignLeft
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: w.fg
                        font.family: Fonts.forWeight(Font.DemiBold, w.fam)
                        font.pixelSize: (w.isLarge ? 16 : 12) * w.s
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        text: w.eventTime(ev.modelData)
                        elide: Text.ElideRight
                        color: w.fgSub
                        font.family: w.fam
                        font.pixelSize: (w.isLarge ? 13 : 10.5) * w.s
                    }
                }
            }
        }
    }

    // ── previous month, today, next month ──
    component NavButton: Item {
        id: nb
        property int step: 0            // -1, 0 = today, 1
        readonly property bool big: w.isLarge
        readonly property bool idle: step === 0 && w.isNow      // today is on show already
        width: step === 0 && big ? todayText.implicitWidth + 12 * w.s : (big ? 26 : 14) * w.s
        height: parent.height
        Rectangle {
            anchors.fill: parent
            anchors.margins: nb.big ? 2 * w.s : 0
            radius: nb.big ? height / 2 : 5 * w.s
            color: w.fg
            opacity: nb.idle ? 0 : (nbArea.pressed ? 0.20 : (nbArea.containsMouse ? 0.10 : 0))
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Canvas {   // chevron
            visible: nb.step !== 0
            anchors.centerIn: parent
            width: Math.round((nb.big ? 14 : 10) * w.s); height: width
            property color ink: w.fg
            onInkChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), u = width / 14, tip = 7 + 2.4 * nb.step, end = 7 - 2.4 * nb.step;
                c.reset();
                c.strokeStyle = ink;
                c.lineWidth = (nb.big ? 1.9 : 2.3) * u;
                c.lineCap = "round"; c.lineJoin = "round";
                c.beginPath(); c.moveTo(end * u, 2.2 * u); c.lineTo(tip * u, 7 * u); c.lineTo(end * u, 11.8 * u); c.stroke();
            }
        }
        Rectangle {
            visible: nb.step === 0 && !nb.big
            anchors.centerIn: parent
            width: 2 * Math.round(3 * w.s); height: width; radius: width / 2
            color: nb.idle ? w.fgSub : w.fg
        }
        Text {
            id: todayText
            visible: nb.step === 0 && nb.big
            anchors.centerIn: parent
            text: I18n.tr("Today")
            color: nb.idle ? w.fgSub : w.fg
            font.family: Fonts.forWeight(Font.DemiBold, w.fam)
            font.pixelSize: 13 * w.s
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: nbArea
            anchors.fill: parent
            anchors.topMargin: nb.big ? 0 : -5 * w.s        // the small ones are easier to hit than they look
            anchors.bottomMargin: anchors.topMargin
            enabled: !w.editing
            hoverEnabled: true
            cursorShape: nb.idle ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: if (!nb.idle) w.goMonth(nb.step)
        }
    }
    Item {
        id: nav
        visible: w.monthShown
        x: Math.round((w.isMedium ? 157 * w.s : w.width - (w.isLarge ? 15 : 10) * w.s) - width)
        y: Math.round((w.isLarge ? 16 : (w.isMedium ? 14 : 10)) * w.s)
        width: navRow.width
        height: Math.round((w.isLarge ? 26 : 16) * w.s)
        Rectangle {
            visible: w.isLarge
            anchors.fill: parent
            radius: height / 2
            color: w.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)
        }
        Row {
            id: navRow
            height: parent.height
            NavButton { step: -1 }
            NavButton { step: 0 }
            NavButton { step: 1 }
        }
    }
}
