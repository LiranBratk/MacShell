// Run with sh tests/hover-shadow-benchmark.sh.
// This synthetic benchmark repeatedly recreates a tooltip; it is not a measurement of live compositor frame times.
import QtQuick
import Quickshell
import "components" as MacShell

ShellRoot {
    Window {
        id: win
        width: 800
        height: 200
        visible: true
        color: "#222222"
        property int count: 0
        property real total: 0
        property real maxElapsed: 0
        property real last: 0
        property int slowFrames: 0
        property var panel: null
        property bool enabled: Quickshell.env("BENCH_LABELS") !== "0"
        Timer {
            interval: 16
            repeat: true
            running: true
            onTriggered: {
                var now = Date.now()
                if (win.last !== 0) {
                    var elapsed = now - win.last
                    win.total += elapsed
                    win.maxElapsed = Math.max(win.maxElapsed, elapsed)
                    if (elapsed > 32) win.slowFrames++
                }
                win.last = now
                if (win.panel) win.panel.destroy()
                if (win.enabled) win.panel = bubble.createObject(win.contentItem)
                if (++win.count >= 50) {
                    console.warn("BENCH labels=" + win.enabled + " mean_ms=" + (win.total / (win.count - 1))
                                 + " max_ms=" + win.maxElapsed + " slow_frames=" + win.slowFrames)
                    Qt.quit()
                }
            }
        }
        Component {
            id: bubble
            MacShell.DockGlassPanel {
                width: 220
                bodyH: 39
                k: 1.5
                radius: 16
                tailW: 31
                tailH: 9
                live: false
                dark: true
            }
        }
    }
}
