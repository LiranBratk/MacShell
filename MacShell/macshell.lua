-- >>> MacShell module (added by install.sh) >>>
-- autostart (remove other bars / docks / notification daemons first).
-- install.sh adds this for you; macshell-start waits for the compositor and restarts the shell if it crashes.
hl.on("hyprland.start", function()
    hl.exec_cmd("awww-daemon")
    -- Install/update Hypridle's before_sleep_cmd hook (lid close is covered when it suspends).
    hl.exec_cmd("sh ~/.config/quickshell/MacLock/enable-sleep-lock.sh")
    hl.exec_cmd("sh ~/.local/bin/macshell-start")
end)
-- The Settings window floats and centres itself: the shell registers its own window rule at start-up, so this file needs none.

-- keybinds (the name after -c is the config folder name, case-sensitive)
local qs = "qs -c MacShell ipc call "

hl.bind("SUPER + Z",          hl.dsp.exec_cmd(qs .. "settings toggle"))
hl.bind("SUPER + V",          hl.dsp.exec_cmd(qs .. "spotlight clipboard"))
hl.bind("SUPER + period",     hl.dsp.exec_cmd(qs .. "spotlight emoji"))
hl.bind("SUPER + Space",      hl.dsp.exec_cmd(qs .. "spotlight toggle"))
hl.bind("SUPER + TAB",        hl.dsp.exec_cmd(qs .. "switcher next"))
hl.bind("CTRL + ALT + W",     hl.dsp.exec_cmd(qs .. "wallpapers toggle"))
pcall(hl.unbind, "SUPER + P")   -- Hyprland's example config has "pseudo" on it
hl.bind("SUPER + P",          hl.dsp.exec_cmd(qs .. "projection next"))
hl.bind("PRINT",              hl.dsp.exec_cmd(qs .. "screenshot region"))

-- Hardware keys (laptop buttons too): volume, mute, brightness, media. MacShell handles them itself and shows its
-- on-screen display. If the shell is not running, wpctl / brightnessctl do the work instead.
-- "locked" keeps the keys working on the lock screen. Any earlier bind on the same key is dropped first, so a key never fires twice.
local function hw(action, fallback)
    return "sh -c '" .. qs .. "hardware " .. action .. " >/dev/null 2>&1 || " .. fallback .. "'"
end
local hwkeys = {
    { "XF86AudioRaiseVolume",  hw("volumeUp",       "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),   true  },
    { "XF86AudioLowerVolume",  hw("volumeDown",     "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        true  },
    { "XF86AudioMute",         hw("mute",           "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       false },
    { "XF86AudioMicMute",      hw("micMute",        "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     false },
    { "XF86MonBrightnessUp",   hw("brightnessUp",   "brightnessctl -q -c backlight set 5%+ 2>/dev/null || ddcutil setvcp 10 + 5"),                      true  },
    { "XF86MonBrightnessDown", hw("brightnessDown", "brightnessctl -q -n1 -c backlight set 5%- 2>/dev/null || ddcutil setvcp 10 - 5"),                  true  },
    { "XF86KbdBrightnessUp",   "brightnessctl -q -d '*kbd_backlight*' set 10%+",                         true  },
    { "XF86KbdBrightnessDown", "brightnessctl -q -d '*kbd_backlight*' set 10%-",                         true  },
    { "XF86AudioPlay",         "playerctl play-pause",                                                   false },
    { "XF86AudioPause",        "playerctl pause",                                                        false },
    { "XF86AudioNext",         "playerctl next",                                                         false },
    { "XF86AudioPrev",         "playerctl previous",                                                     false },
}
for _, k in ipairs(hwkeys) do
    pcall(hl.unbind, k[1])
    hl.bind(k[1], hl.dsp.exec_cmd(k[2]), { locked = true, repeating = k[3] })
end

-- MacLock (lock screen)
hl.bind("SUPER + L",          hl.dsp.exec_cmd("sh ~/.config/quickshell/MacLock/lock-via-ipc.sh"))

-- Laptop lid. With another screen connected, closing the lid switches the built-in panel off (its windows move to the other screen),
-- and it comes back when the lid opens or the last other screen is unplugged. With no other screen systemd suspends the laptop.
-- As long as the other screen is plugged in the laptop stays awake with the lid closed (lid-keep-awake.sh).
local lid = { closed = false, saved = {}, alone = false, watching = false }
-- Read every time: while the laptop sleeps Hyprland does not see the lid move.
function lid.is_closed()
    for _, n in ipairs({ "LID", "LID0", "LID1" }) do
        local f = io.open("/proc/acpi/button/lid/" .. n .. "/state")
        if f then local s = f:read("a"); f:close(); return s:find("closed") ~= nil end
    end
    return lid.closed
end
function lid.screens(gone)
    local panels, others = {}, 0
    for _, m in ipairs(hl.get_monitors()) do
        if m.name:match("^eDP") or m.name:match("^LVDS") or m.name:match("^DSI") then panels[#panels + 1] = m
        elseif not m.name:match("^HEADLESS") and m.name ~= "FALLBACK" and not (gone and gone.name == m.name) then others = others + 1 end
    end
    return panels, others
end
function lid.sync()
    local panels, others = lid.screens()
    if lid.alone and others == 0 then return end
    if others > 0 then hl.exec_cmd("sh ~/.config/quickshell/MacLock/lid-keep-awake.sh") end
    if lid.is_closed() and others > 0 then
        for _, m in ipairs(panels) do
            lid.saved[m.name] = { output = m.name, disabled = false, mode = string.format("%dx%d@%.3f", m.width, m.height, m.refresh_rate),
                                  position = string.format("%dx%d", m.x, m.y), scale = m.scale, transform = m.transform }
            hl.monitor({ output = m.name, disabled = true })
        end
        lid.watch()
    else
        local saved = lid.saved
        lid.saved = {}
        for _, rule in pairs(saved) do hl.monitor(rule) end
    end
end
-- the lid can also be opened while the laptop sleeps, and no event tells
function lid.watch()
    if lid.watching or next(lid.saved) == nil then return end
    lid.watching = true
    hl.timer(function()
        lid.watching = false
        if not lid.is_closed() then lid.sync() else lid.watch() end
    end, { timeout = 2000, type = "oneshot" })
end
-- a moment later: the list of screens is only settled once the event has been handled
function lid.later() hl.timer(lid.sync, { timeout = 300, type = "oneshot" }) end
hl.bind("switch:on:Lid Switch",  function() lid.closed = true;  lid.later() end, { locked = true })
hl.bind("switch:off:Lid Switch", function() lid.closed = false; lid.later() end, { locked = true })
hl.on("monitor.added",   lid.later)
hl.on("monitor.removed", function(gone)
    local _, others = lid.screens(gone)
    if others > 0 or next(lid.saved) == nil then lid.later() return end
    -- No screen is left. The panel waits: a cable that is being plugged in can drop out for a second, and apps are disconnected
    -- when Hyprland drops its stand-in screen while they are still picking it up.
    if lid.alone then return end
    lid.alone = true
    hl.timer(function() lid.alone = false; lid.sync() end, { timeout = 2000, type = "oneshot" })
end)
hl.on("hyprland.start",  lid.later)
-- (also sent for the very first load, when there are no screens yet and a timer would crash Hyprland)
hl.on("config.reloaded", function() if #hl.get_monitors() > 0 then lid.later() end end)

-- Super+P, the projection menu. The shell calls this with the built-in screen and the names of all the others, because
-- hl.get_monitors() leaves out screens that are off or mirrored.
local projection = { off = nil, turn = 0 }
local function connected(name)
    for card = 0, 9 do
        local f = io.open("/sys/class/drm/card" .. card .. "-" .. name .. "/status")
        if f then local s = f:read("l"); f:close(); return s ~= "disconnected" end
    end
    return true
end
local function is_on(name)
    for _, m in ipairs(hl.get_monitors()) do if m.name == name then return true end end
    return false
end
function macshell_project(mode, main, others, scales)
    lid.saved, projection.off = {}, nil
    projection.turn = projection.turn + 1
    local turn, wait = projection.turn, false
    local function later(ms, fn)      -- dropped when another choice was made meanwhile
        hl.timer(function() if projection.turn == turn then fn() end end, { timeout = ms, type = "oneshot" })
    end
    local function set(name, off)
        -- the mirror has to be cleared by name: a rule without it keeps the old one
        hl.monitor({ output = name, mode = "preferred", position = "auto", scale = scales and scales[name] or "auto",
                     mirror = mode == "mirror" and main or "", disabled = off })
    end
    local function apply()
        for _, name in ipairs(others) do set(name, mode == "internal") end
        if mode == "external" then
            -- only once the other screen is really on
            later(500, function()
                if #hl.get_monitors() > 1 then projection.off = main; hl.monitor({ output = main, disabled = true }) end
            end)
        elseif mode == "internal" then
            -- a screen that is off sends no event when it is unplugged. Forget the choice then, or the next projector stays dark.
            local function check()
                for _, name in ipairs(others) do
                    if not connected(name) then
                        for _, o in ipairs(others) do hl.monitor({ output = o, disabled = false }) end
                        return
                    end
                end
                later(2000, check)
            end
            later(2000, check)
        end
    end
    if mode ~= "external" and not is_on(main) then
        hl.monitor({ output = main, disabled = false })
        wait = mode == "mirror"      -- a screen that is still switching on can't be mirrored
    end
    if mode == "extend" or mode == "external" then
        -- A screen that was switched on or plugged in as a mirror is never announced to the apps, also not when the mirror ends:
        -- it would stay without a bar, Dock and wallpaper. Off and on again announces it.
        for _, name in ipairs(others) do
            if not is_on(name) then set(name, true); wait = true end
        end
    end
    if wait then later(500, apply) else apply() end
end
-- "external only" and the last external screen is gone: the built-in one comes back. Not at once: with no screen left Hyprland
-- makes a stand-in ("FALLBACK") and drops it when a real one is on. Dropped in the same moment, every app that was about to use it
-- is disconnected ("global wl_output is unavailable") and closes.
hl.on("monitor.removed", function(gone)
    if not projection.off or (gone and gone.name == projection.off) then return end
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= "FALLBACK" and m.name ~= projection.off and not (gone and m.name == gone.name) then return end
    end
    local back = projection.off
    projection.off = nil
    hl.timer(function() hl.monitor({ output = back, disabled = false }) end, { timeout = 2000, type = "oneshot" })
end)
-- <<< MacShell module <<<
