# My MacShell

This fork is [0-ss/MacShell](https://github.com/0-ss/MacShell) plus my own changes. Everything in `personal/` is only for me.

| Branch | What it is |
| --- | --- |
| `main` | The original project, unchanged |
| `fix/*`, `feat/*` | One change each, cut from `main` |
| `feat/personal-tools` | This folder and `update-local.sh` |
| `local` | `main` with every branch above: what runs on my computer |
| `archive/*` | Old versions of changes, kept as a backup |

The closed pull requests in this fork show which changes fit the original project (label **upstream**) and which stay here (label **personal**). New changes get a branch, not a pull request.

## Set up a new computer

Needs Hyprland 0.55 or newer, git, python3 and numpy (it makes the sounds; the installer does not add it):
`sudo dnf install git python3-numpy`. USB drives that mount by themselves (`personal/usb-automount`) also need `gvfs python3-gobject`.

```bash
git clone -b local https://github.com/LiranBratk/MacShell ~/dev/MacShell
bash ~/dev/MacShell/personal/setup.sh
```

It asks for the password once more at the end, for `personal/bluetooth/install.sh`: a Bluetooth keyboard or mouse may wake the
computer, and Bluetooth restarts by itself when one of them connects after sleep but does nothing.

Links clicked in WhatsApp open in the main Brave window (`personal/whatsapp-links`). The WhatsApp, Notes and Brave launchers have to
exist first; if they are added later, run `bash personal/whatsapp-links/install.sh` again and restart Brave.

Set by hand afterwards, because this repository is public or the files are large:

- wallpapers: copy them to `~/Pictures/Wallpapers`
- the city of the Weather widget
- the Notes web app in the Dock
- the WhiteSur icon theme
- Copilot and Claude Code: after installing them, run `bash personal/terminal-apps.sh` (adds them as apps that open in Kitty)

## Update

```bash
bash ~/dev/MacShell/update-local.sh
```

It merges the newest original version into `local` and installs it. On a conflict nothing is installed. Merging needs
`git config --global user.name` and `user.email`.

## Save changed settings

```bash
python3 personal/settings.py save
git diff personal/config
```

Read the diff before committing: the repository is public.

## Add a change

Cut a branch from `main`, commit, merge it into `local`, then run `update-local.sh`. Push the branch and `local`.

## Send a change to the original project

Only branches labelled **upstream**. Nothing is sent until this is run:

```bash
gh pr create --repo 0-ss/MacShell --base main --head LiranBratk:fix/glass-redraw
```

`feat/calendar-events` contains `fix/calendar-widget-centering`, so send that one first.
