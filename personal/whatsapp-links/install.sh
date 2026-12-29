#!/usr/bin/env bash
# Links clicked in WhatsApp open in the main Brave window. WhatsApp has its own Brave profile, and Brave opens its links there.
# Only for this user, no password. Works after Brave is closed completely and started again.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
extension="$data/brave-whatsapp-links"
host="$HOME/.local/bin/whatsapp-open-link"
id=lnklkblckbhaifdpdinlohmdjdcaijeg   # follows from "key" in extension/manifest.json

install -Dm 755 whatsapp-open-link "$host"
install -Dm 644 -t "$extension" extension/*
hosts="${XDG_CONFIG_HOME:-$HOME/.config}/BraveSoftware/Brave-Browser/NativeMessagingHosts"
mkdir -p "$hosts"
cat > "$hosts/macshell.whatsapp_links.json" <<JSON
{
  "name": "macshell.whatsapp_links",
  "description": "Opens WhatsApp links in the main profile",
  "path": "$host",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://$id/"]
}
JSON

# Brave takes extensions only from the launcher that starts it first, so every launcher gets the flag
for name in whatsapp notes brave-browser com.brave.Browser; do
    launcher="$data/applications/$name.desktop"
    [ -f "$launcher" ] || continue
    sed -i --follow-symlinks -E "/^Exec=.*--password-store=basic/{
        \\#$extension#b
        s#--load-extension=#&$extension,#
        t
        s#--password-store=basic#& --load-extension=$extension#
    }" "$launcher"
done
