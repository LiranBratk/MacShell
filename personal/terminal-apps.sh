#!/usr/bin/env bash
# Copilot and Claude Code as apps that open in their own Kitty window: for the Shortcuts widget, the Dock and Spotlight.
# The icons are made from the ones that Copilot, Claude and Kitty installed.
set -euo pipefail

data="${XDG_DATA_HOME:-$HOME/.local/share}"
icons="$data/icons/hicolor/256x256/apps"
mkdir -p "$data/applications" "$icons"
kitty_icon=/usr/share/icons/hicolor/256x256/apps/kitty.png

add() {  # id, name, command, icon of the tool, its size on the 256 px icon, background
    local id="$1" name="$2" cmd="$3" art="$4" size="$5" back="$6" icon=kitty
    command -v "$cmd" >/dev/null || { echo "$cmd is not installed: skipped"; return 0; }
    if [ -f "$art" ] && [ -f "$kitty_icon" ] && command -v magick >/dev/null; then
        magick -size 256x256 xc:none -fill "$back" -draw "roundrectangle 25,25 230,230 48,48" \
            \( "$art" -resize "${size}x${size}" \) -gravity center -composite \
            \( "$kitty_icon" -resize 104x104 \) -gravity southeast -composite "$icons/$id.png"
        icon="$icons/$id.png"
    fi
    cat > "$data/applications/$id.desktop" <<D
[Desktop Entry]
Type=Application
Name=$name
Comment=$name in Kitty
Exec=kitty --class $id $cmd
Icon=$icon
Categories=Development;
StartupWMClass=$id
D
    echo "added: $name"
}

copilot_art=$(ls /usr/share/code/resources/app/extensions/copilot/assets/copilot.png \
    /usr/local/lib/node_modules/@github/copilot/node_modules/@github/copilot-*/assets/copilot.png 2>/dev/null | head -1 || true)
add copilot-kitty Copilot copilot "$copilot_art" 170 white
add claude-kitty "Claude Code" claude "$data/icons/hicolor/256x256/apps/claude-desktop.png" 256 none
