#!/usr/bin/env bash
# USB drives mount by themselves when they are plugged in, so they show up in the file manager. Hyprland has nothing that does it.
# After an eject it says when everything was written and the drive is safe to unplug.
# Only for this user, no password. Needs gvfs and python3-gobject.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
/usr/bin/python3 -c 'import gi; gi.require_version("Gio", "2.0")' || { echo "python3-gobject is required" >&2; exit 1; }
install -Dm 755 usb-automount "$HOME/.local/bin/usb-automount"
install -Dm 644 usb-automount.service "$HOME/.config/systemd/user/usb-automount.service"
systemctl --user daemon-reload
systemctl --user enable usb-automount.service
systemctl --user restart usb-automount.service
