#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -f "$tmp/hover-shadow-benchmark.qml" "$tmp/components/DockGlassPanel.qml" "$tmp/components/GlassShape.js"; rmdir "$tmp/components" "$tmp"' EXIT
mkdir "$tmp/components"
cp "$root/tests/hover-shadow-benchmark.qml" "$tmp/"
cp "$root/MacShell/DockGlassPanel.qml" "$root/MacShell/GlassShape.js" "$tmp/components/"

env -u WAYLAND_DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QSG_RENDER_LOOP=basic \
    qs -p "$tmp/hover-shadow-benchmark.qml"
