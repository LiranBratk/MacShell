#!/usr/bin/env bash
# Two Bluetooth fixes for the whole system, asks for the password:
#   90-bluetooth-wake.rules   a key press or mouse move wakes the computer (plugging in HDMI can't)
#   bt-hid-watch              restarts Bluetooth when a mouse or keyboard says "connected" after sleep but does nothing
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
sudo install -m 644 90-bluetooth-wake.rules /etc/udev/rules.d/
sudo install -m 755 bt-hid-watch /usr/local/bin/
sudo install -m 644 bt-hid-watch.service /etc/systemd/system/
sudo udevadm control --reload
sudo udevadm trigger --action=change --subsystem-match=usb
sudo systemctl daemon-reload
sudo systemctl enable --now bt-hid-watch.service
