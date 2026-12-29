#!/usr/bin/env python3
"""Keep my MacShell and Hyprland settings in this repository.

    python3 personal/settings.py save      copy the settings of this computer into personal/config
    python3 personal/settings.py restore   put them back (a file that differs is kept as <name>.before-restore)

The repository is public. What says something about me rather than about the look (city, app usage, links to notes) is
left out when saving. Read "git diff" before committing: a new setting may need the same treatment.
"""
import json
import os
import shutil
import sys

HOME = os.path.expanduser("~")
CONFIG = os.environ.get("XDG_CONFIG_HOME") or os.path.join(HOME, ".config")
STORE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "config")
FILES = ["hypr/hyprland.lua", "hypr/hypridle.conf", "xkb/rules/evdev", "xkb/symbols/macshell", "macshell/env",
         "macbar/settings.json", "macdock/settings.json", "macdock/pinned.json", "macwidgets/settings.json",
         "macwidgets/shortcuts.json", "maclock/settings.json"]
PRIVATE = {"macbar/settings.json": ["appUsage", "emojiRecent"], "macwidgets/settings.json": ["locMode", "cityName"]}
WIDGET_KEYS = ["id", "type", "style", "size", "mode", "x", "y"]  # not "src" or text typed into a widget


def public(name, text):
    if name.endswith(".json"):
        data = json.loads(text)
        for key in PRIVATE.get(name, []):
            data.pop(key, None)
        if name == "macdock/pinned.json":
            data = [app for app in data if app and "notes_note" not in app]  # the id holds my iCloud user id
        if name == "macwidgets/settings.json":
            data["widgets"] = [{k: w[k] for k in WIDGET_KEYS if k in w} for w in data.get("widgets", [])]
        text = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    return text.replace(HOME, "@HOME@")


def save():
    for name in FILES:
        source = os.path.join(CONFIG, name)
        if not os.path.exists(source):
            print("not here:", name)
            continue
        target = os.path.join(STORE, name)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(source, encoding="utf-8") as f:
            text = public(name, f.read())
        with open(target, "w", encoding="utf-8") as f:
            f.write(text)
        print("saved:", name)
    print("Read the changes before you commit them: git diff personal/config")


def restore():
    for name in FILES:
        source, target = os.path.join(STORE, name), os.path.join(CONFIG, name)
        if not os.path.exists(source):
            continue
        with open(source, encoding="utf-8") as f:
            text = f.read().replace("@HOME@", HOME)
        if os.path.exists(target):
            with open(target, encoding="utf-8") as f:
                if f.read() == text:
                    continue
            backup = target + ".before-restore"
            if not os.path.exists(backup):
                shutil.copy2(target, backup)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "w", encoding="utf-8") as f:
            f.write(text)
        print("restored:", name)


if __name__ == "__main__":
    actions = {"save": save, "restore": restore}
    if len(sys.argv) != 2 or sys.argv[1] not in actions:
        sys.exit(__doc__)
    actions[sys.argv[1]]()
