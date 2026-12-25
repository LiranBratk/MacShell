#!/bin/sh
# Switch every screen on or off (hypridle runs this, see enable-sleep-lock.sh).
#   screen-power.sh on | off | off-if-locked
set -u

dpms() {
    # Hyprland with a Lua config takes the first form, an older hyprland.conf session the second
    [ "$(hyprctl dispatch "hl.dsp.dpms({ action = \"$1\" })" 2>/dev/null)" = ok ] || hyprctl dispatch dpms "$1" >/dev/null
}

case "${1:-}" in
    on|off) dpms "$1" ;;
    off-if-locked) if hyprctl locked | grep -q true; then dpms off; fi ;;
    *) echo "usage: screen-power.sh on | off | off-if-locked" >&2; exit 2 ;;
esac
