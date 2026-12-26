#!/bin/sh
# MacShell Game Mode: frees the GPU/CPU for games, and puts everything back afterwards.
#   macshell-gaming.sh on | off | status
# on : saves the current Hyprland blur / shadow / animation settings and the power profile, then turns blur,
#      shadows and animations off, pauses the animated wallpaper (mpvpaper gets SIGSTOP: no decoding at all) and
#      switches to the performance power profile.
# off: restores exactly what was saved. Safe to call twice; "off" without a saved state does nothing.
# MacShell itself drops Liquid Glass to plain blur and stops its live window captures while Game Mode is on.
state="${XDG_RUNTIME_DIR:-/tmp}/macshell-gaming.state"

opt() { hyprctl getoption "$1" 2>/dev/null | awk 'NR==1 {print $2}'; }
# The power profile over D-Bus: power-profiles-daemon and tuned-ppd (which has no powerprofilesctl) answer to the same
# name. powerprofilesctl is only the fallback for systems without busctl.
pp="net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile"
pp_get() {
    if command -v busctl >/dev/null 2>&1; then busctl --system get-property $pp 2>/dev/null | cut -d'"' -f2
    else powerprofilesctl get 2>/dev/null; fi
}
pp_set() {
    if command -v busctl >/dev/null 2>&1; then busctl --system set-property $pp s "$1" >/dev/null 2>&1
    else powerprofilesctl set "$1" 2>/dev/null; fi
}
lua_bool() { case "$1" in 1|true) echo true ;; *) echo false ;; esac; }

case "$1" in
on)
    if [ ! -f "$state" ]; then
        {
            echo "blur=$(opt decoration:blur:enabled)"
            echo "shadow=$(opt decoration:shadow:enabled)"
            echo "anim=$(opt animations:enabled)"
            echo "profile=$(pp_get)"
        } > "$state"
    fi
    hyprctl eval 'hl.config({ decoration = { blur = { enabled = false }, shadow = { enabled = false } }, animations = { enabled = false } })' >/dev/null 2>&1
    pkill -STOP -x mpvpaper 2>/dev/null
    # only leave a profile that can be put back (tuned-ppd says "unknown" for a custom TuneD profile)
    case "$(pp_get)" in power-saver|balanced) pp_set performance ;; esac
    ;;
off)
    [ -f "$state" ] || exit 0
    . "$state"
    hyprctl eval "hl.config({ decoration = { blur = { enabled = $(lua_bool "${blur:-1}") }, shadow = { enabled = $(lua_bool "${shadow:-1}") } }, animations = { enabled = $(lua_bool "${anim:-1}") } })" >/dev/null 2>&1
    pkill -CONT -x mpvpaper 2>/dev/null
    case "$profile" in power-saver|balanced|performance) pp_set "$profile" ;; esac
    rm -f "$state"
    ;;
status)
    [ -f "$state" ] && echo on || echo off
    ;;
*)
    echo "usage: $0 on|off|status" >&2; exit 2 ;;
esac
