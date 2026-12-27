# MacLock Hyprland IPC integration

MacLock has a dedicated Quickshell IPC endpoint, `lockscreen.lock`. The helper `lock-via-ipc.sh` makes the keybind self-starting: it starts an IPC-capable MacLock instance if needed, waits for it to become ready, then requests the lock. Each lock process exits after unlock; the helper starts a fresh one for the next lock because a Wayland session-lock object should not be reused.

## Install

Copy this `MacLock` directory to `~/.config/quickshell/MacLock/` so `shell.qml` is at `~/.config/quickshell/MacLock/shell.qml`.

To lock before suspend (including the usual laptop lid-close action), run:

```sh
sh ~/.config/quickshell/MacLock/enable-sleep-lock.sh
```

The MacShell Hyprland module runs this setup automatically at compositor startup. It adds MacLock to Hypridle's
`before_sleep_cmd`, keeps any existing Hypridle settings and pre-sleep command, creates a one-time backup of the
original config, and restarts Hypridle to apply the change. This covers lid close when the system's logind policy
actually suspends on lid close; if lid close is configured to do nothing, change that system power policy too.

It also switches the screens off when nobody is there: after 30 seconds while locked, after 5 minutes otherwise. Keep Awake,
playing video and other idle inhibitors prevent it. Change the timeouts in `~/.config/hypr/hypridle.conf`; a file that already
has `listener` blocks of its own is left as it is.

In your Lua-driven Hyprland config, add:

```lua
hl.bind("SUPER + L", hl.dsp.exec_cmd("sh ~/.config/quickshell/MacLock/lock-via-ipc.sh"))
```

This uses the `hl.bind` / `hl.dsp.exec_cmd` style. Change `SUPER + L` if that key is already used, and adjust the helper path if you installed MacLock elsewhere.

With another screen connected, closing the lid switches only the built-in panel off, so you can work on the external screen
alone. The laptop then stays awake, also while the idle lock screen has the screens off. The panel comes back when the lid opens or
the screen is unplugged (see the lid section in `macshell.lua`).

Spotify tracks that expose a Spotify track URI or `open.spotify.com/track/...` URL can use the track's looping Canvas
video as the animated background in expanded artwork mode. Other tracks continue to use their album artwork. Lyrics
prefer synchronized NetEase/LRCLIB results and use Genius as a plain-text fallback; Genius lyrics are not time-synced.

## Direct IPC

If an IPC-capable MacLock instance is currently running, the direct IPC command is:

```sh
qs -c MacLock ipc call lockscreen lock
```

The helper launches the IPC-capable process with `MACLOCK_DAEMON=1`. Existing setups that run `qs -c MacLock` directly (for example from `maclock.sh`/hypridle) keep the original one-shot behavior: the session locks immediately and MacLock exits after unlock.

Preview mode is unchanged: `MACLOCK_PREVIEW=1 qs -c MacLock` opens the visual preview and does not request a real lock.
