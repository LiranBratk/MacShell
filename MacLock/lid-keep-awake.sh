#!/bin/sh
# Keep a closed laptop awake for as long as another screen is plugged in (macshell.lua starts this).
# systemd only counts a screen that is switched on. When the idle lock screen switches the screens off it finds none and suspends.
# One copy runs per session. It ends, and a closed laptop sleeps as usual, once the last cable is out or Hyprland is gone.
set -u

session="${XDG_RUNTIME_DIR:?}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:?}"

if [ "${1:-}" != hold ]; then
    exec flock -n "$session/lid-keep-awake.lock" \
        systemd-inhibit --what=handle-lid-switch --mode=block --who=MacShell --why="Another screen is connected" sh "$0" hold
fi

plugged_in() {
    for f in /sys/class/drm/card*-*/status; do
        case "$f" in *-eDP-*|*-LVDS-*|*-DSI-*|*-Writeback-*|*-Virtual-*) continue ;; esac
        [ "$(cat "$f" 2>/dev/null)" = connected ] && return 0
    done
    return 1
}

read -r hyprland < "$session/hyprland.lock" || exit 1
missed=0
# twice in a row: a cable that is being plugged in can drop out for a second
while [ "$missed" -lt 2 ] && kill -0 "$hyprland" 2>/dev/null; do
    sleep 2
    if plugged_in; then missed=0; else missed=$((missed + 1)); fi
done
