-- Hyprland 0.55+ configuration.

require("current_colors")
require("monitors")
require("input")

local terminal = "kitty"
local file_manager = "nautilus"
local browser = "firefox"
local costa_utils = "~/.local/bin/costa-utils"
local scripts = "~/.config/scripts"
local main_mod = "SUPER"

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_STYLE_OVERRIDE", "Fusion")

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,
        layout = "dwindle",
        allow_tearing = false,
    },
    decoration = {
        rounding = 8,
        active_opacity = 1.0,
        inactive_opacity = 0.95,
        blur = {
            enabled = true,
            size = 3,
            passes = 1,
            vibrancy = 0.1696,
        },
        shadow = {
            enabled = true,
            range = 4,
            render_power = 3,
        },
    },
    animations = {
        enabled = true,
    },
    dwindle = {
        preserve_split = true,
    },
    misc = {
        disable_hyprland_logo = true,
        force_default_wallpaper = 0,
    },
})

hl.curve("costaEase", {
    type = "bezier",
    -- Keep the curve at or below 1.0 so floating windows do not grow past
    -- their final geometry and snap back at the end of the animation.
    points = { { 0.05, 0.9 }, { 0.1, 1.0 } },
})
hl.animation({ leaf = "windows", enabled = true, speed = 7, bezier = "costaEase" })
hl.animation({
    leaf = "windowsOut",
    enabled = true,
    speed = 7,
    bezier = "default",
    style = "popin 80%",
})
hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8, bezier = "default" })
hl.animation({ leaf = "fade", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "default" })

hl.window_rule({
    name = "costa-utils-float",
    match = { class = "^org\\.fcosta\\..*$" },
    float = true,
    center = true,
    -- Keep opacity locked so inactive→active (0.95→1.0) does not flash.
    no_blur = true,
    opaque = true,
    opacity = "1.0 override 1.0 override",
})

hl.layer_rule({
    name = "costa-quickshell-blur",
    match = { namespace = "^quickshell$" },
    blur = true,
    ignore_alpha = 0.35,
})

hl.on("hyprland.start", function()
    hl.exec_cmd(
        "dbus-update-activation-environment --systemd "
            .. "WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE "
            .. "&& systemctl --user start hyprland-session.target"
    )
end)

hl.on("hyprland.shutdown", function()
    os.execute("systemctl --user stop hyprland-session.target && sleep 0.1")
end)

hl.bind(main_mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(main_mod .. " + C", hl.dsp.window.close())
hl.bind(
    main_mod .. " + SHIFT + M",
    hl.dsp.exec_cmd(
        "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"
    )
)
hl.bind(main_mod .. " + E", hl.dsp.exec_cmd(file_manager))
hl.bind(main_mod .. " + B", hl.dsp.exec_cmd(browser))
hl.bind(main_mod .. " + V", hl.dsp.exec_cmd(costa_utils .. " --clipper"))
hl.bind(main_mod .. " + P", hl.dsp.exec_cmd("qs -c costa ipc call power toggle"))
hl.bind(main_mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(main_mod .. " + space", function()
    local win = hl.get_active_window()
    if not win then
        return
    end
    local was_floating = win.floating
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    if not was_floating then
        hl.dispatch(hl.dsp.window.resize({ x = 800, y = 600, relative = false }))
        hl.dispatch(hl.dsp.window.center())
    end
end)
hl.bind(main_mod .. " + R", hl.dsp.exec_cmd(costa_utils .. " --app-menu"))
hl.bind(main_mod .. " + ALT + T", hl.dsp.exec_cmd(costa_utils .. " --theme-menu"))
hl.bind(main_mod .. " + ALT + M", hl.dsp.exec_cmd(costa_utils .. " --monitor-menu"))
hl.bind(main_mod .. " + ALT + K", hl.dsp.exec_cmd(scripts .. "/desktop-settings"))
hl.bind(main_mod .. " + slash", hl.dsp.exec_cmd(costa_utils .. " --keybindings"))
hl.bind(main_mod .. " + Print", hl.dsp.exec_cmd(scripts .. "/screenshot region"))
hl.bind("Print", hl.dsp.exec_cmd(scripts .. "/screenshot window"))
hl.bind(main_mod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))

for key, direction in pairs({
    h = "l",
    l = "r",
    k = "u",
    j = "d",
    left = "l",
    right = "r",
    up = "u",
    down = "d",
}) do
    hl.bind(main_mod .. " + " .. key, hl.dsp.focus({ direction = direction }))
end

for key, delta in pairs({
    h = { x = -20, y = 0 },
    l = { x = 20, y = 0 },
    k = { x = 0, y = -20 },
    j = { x = 0, y = 20 },
    left = { x = -20, y = 0 },
    right = { x = 20, y = 0 },
    up = { x = 0, y = -20 },
    down = { x = 0, y = 20 },
}) do
    hl.bind(
        main_mod .. " + CTRL + " .. key,
        hl.dsp.window.resize({ x = delta.x, y = delta.y, relative = true }),
        { repeating = true }
    )
end

for workspace = 1, 10 do
    local key = workspace % 10
    hl.bind(main_mod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
    hl.bind(
        main_mod .. " + SHIFT + " .. key,
        hl.dsp.window.move({ workspace = workspace })
    )
end

hl.bind(main_mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(main_mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(main_mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(main_mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true }
)
hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true }
)
hl.bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd(
        scripts
            .. "/costa-brightness 5%+; qs -c costa ipc call stage brightness >/dev/null 2>&1 || true"
    ),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd(
        scripts
            .. "/costa-brightness 5%-; qs -c costa ipc call stage brightness >/dev/null 2>&1 || true"
    ),
    { locked = true, repeating = true }
)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
