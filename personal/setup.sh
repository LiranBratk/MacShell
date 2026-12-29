#!/usr/bin/env bash
# Set up a new computer with my MacShell: my settings, then this branch with everything it needs. For later updates use
# update-local.sh.
#
#   git clone -b local https://github.com/LiranBratk/MacShell ~/dev/MacShell
#   bash ~/dev/MacShell/personal/setup.sh
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
state="${XDG_DATA_HOME:-$HOME/.local/share}/macshell"

[ "$(git branch --show-current)" = local ] || { echo "Switch to the local branch first: git switch local" >&2; exit 1; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }

# before the installer: it adds MacShell to the Hyprland config it finds
python3 personal/settings.py restore
# --local: this branch as it is, not the newest upstream version. No timer: it would install the stock version
bash install.sh --local --no-gui --no-auto-update "$@"
# Copilot and Claude Code in Kitty, for the Shortcuts widget (the ones that are installed)
bash personal/terminal-apps.sh
# from now on install.sh and macshell-update refuse to replace this build with the stock one
mkdir -p "$state"
pwd > "$state/local-clone"
# USB drives mount when they are plugged in
bash personal/usb-automount/install.sh || echo "USB drives will not mount by themselves. Later: bash personal/usb-automount/install.sh" >&2
# links in WhatsApp open in the main Brave window
bash personal/whatsapp-links/install.sh || echo "WhatsApp links will open in WhatsApp's own profile. Later: bash personal/whatsapp-links/install.sh" >&2
# last, because it asks for the password
bash personal/bluetooth/install.sh || echo "The Bluetooth fixes were not installed. Later: bash personal/bluetooth/install.sh" >&2
