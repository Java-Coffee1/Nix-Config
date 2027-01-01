---------------------
---- KEYBINDINGS ----
---------------------
require("var") -- Load variables from a separate file (mainMod, terminal, etc.)

local ipc = "noctalia msg "

-- Core binds
hl.bind(mainMod .. "+r", hl.dsp.exec_cmd(ipc .. "panel-toggle launcher"))
hl.bind(mainMod .. "+S", hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))
hl.bind(mainMod .. "+comma", hl.dsp.exec_cmd(ipc .. "settings-toggle"))
hl.bind("ALT + Tab", hl.dsp.exec_cmd(ipc .. "window-switcher"))
hl.bind("PRINT", hl.dsp.exec_cmd(ipc .. "screenshot-region"))
hl.bind("SHIFT + PRINT", hl.dsp.exec_cmd(ipc .. "screenshot-fullscreen"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(ipc .. "screenshot-region"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("playerctl -a pause; " .. ipc .. "session lock"))
-- ───────── Window Management ─────────
-- NOTE: "drag windows".
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. "+ C", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + 1", hl.dsp.window.move({ workspace = 1 }))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + ALT + mouse:272", hl.dsp.window.resize(), { mouse = true })

-- Media keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(ipc .. "volume-up"))
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(ipc .. "volume-down"))
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(ipc .. "volume-mute"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(ipc .. "brightness-up"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(ipc .. "brightness-down"))

-- Noctalia Settings
hl.window_rule({
    match = { class = "dev.noctalia.Noctalia" },
    float = true,
    size = { 1080, 920 },
})

hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(ipc .. "panel-toggle clipboard"))


-- ───────── Applications & Launchers ─────────
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("firefox"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(terminal .. " -e zsh -ic 'y; exec zsh'"))
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))


-- ───────── Media & Audio ─────────
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })

hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"), { locked = true })
hl.bind("XF86AudioMute",    hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), { locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("swayosd-client --output-volume lower"), { locked = true, repeating = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume raise"), { locked = true, repeating = true })

for i = 1, 10 do
local key = i % 10 -- 10 maps to key 0
hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- ───────── MACRO ─────────
-- Framework macropad, Set A positions 13-20 (MACRO(5-8), MACRO(1-4)).
-- Each one runs app-focus-or-launch (lazy-scripts/fw/app-focus-or-launch.nix):
-- focuses the app's window if it's already open, otherwise launches it.
-- The web apps open as a plain tab in the existing Firefox window (no
-- --new-window) — title-matching only catches them if that tab is
-- currently the active one in some window; a backgrounded tab opens a
-- duplicate instead of being found.
hl.bind("CTRL + SHIFT + ALT + F1", hl.dsp.exec_cmd("app-focus-or-launch class firefox firefox"))
hl.bind("CTRL + SHIFT + ALT + F2", hl.dsp.exec_cmd("app-focus-or-launch class discord discord"))
hl.bind("CTRL + SHIFT + ALT + F3", hl.dsp.exec_cmd("app-focus-or-launch class code code"))
hl.bind("CTRL + SHIFT + ALT + F4", hl.dsp.exec_cmd("app-focus-or-launch class slack slack"))
hl.bind("CTRL + SHIFT + ALT + F5", hl.dsp.exec_cmd("app-focus-or-launch title Outline firefox https://outline.javamurray.com"))
hl.bind("CTRL + SHIFT + ALT + F6", hl.dsp.exec_cmd("app-focus-or-launch title copyparty firefox https://fs.jv.ax"))
hl.bind("CTRL + SHIFT + ALT + F7", hl.dsp.exec_cmd("app-focus-or-launch title Onshape firefox https://cad.onshape.com/documents"))
hl.bind("CTRL + SHIFT + ALT + F8", hl.dsp.exec_cmd("app-focus-or-launch title Gmail firefox https://mail.google.com"))
-- Framework macropad, Set A position 9 (MACRO(9), Ctrl+Shift+Alt+F9): SSH into lab
hl.bind("CTRL + SHIFT + ALT + F9", hl.dsp.exec_cmd(terminal .. " -e zsh -ic 'lab; exec zsh'"))
hl.bind("CTRL + SHIFT + ALT + F12", hl.dsp.exec_cmd("app-focus-or-launch class moe.sable.next sable"))
hl.bind("CTRL + SHIFT + ALT + F11", hl.dsp.exec_cmd("code -n ~/Nix-Config/"))

-- Native Linux KSP (Mod = Right-Shift)
hl.bind(mainMod .. " + F8", hl.dsp.send_shortcut({ mods = "SHIFT", key = "F12" }))-- Steam Proton KSP (Mod = Left-Alt) — swap in if SHIFT doesn't open the menu
-- hl.bind("F9", hl.dsp.sendshortcut("ALT", "F12", "activewindow"))
