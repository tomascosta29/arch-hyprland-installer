# costa Quickshell bar

Quickshell configuration shipped with the Arch Hyprland installer. Named shell
`costa` launches as `qs -c costa` under `quickshell.service`.

## Highlights

- Primary control bar with workspaces, system tray, session controls, and a dynamic center stage
- Quick Settings (`SettingsPopup`) owns audio, network, brightness, media, DND/focus, and caffeine
- Bar tooltips explain click / scroll / right-click on session chips and launcher
- Power menu is fully keyboardable (`Super+P`, arrows/hjkl, Enter, Esc, 1–5)
- Brightness keys and theme changes flash the center stage like volume events
- Click the center clock/date to open a daybook calendar (week strip, month
  grid, selected-day copy, local/UTC clocks, shared weather briefing)
- Weather is fetched once via Telemetry (`scripts/weather`) and reused by the
  bar, telemetry popup, and calendar — no duplicate wttr.in calls
- Telemetry collectors share `scripts/telemetry {system|status|dashboard|observatory}`
- Secondary observability bar (dual-host) with active-window context, Git state, task detection, and telemetry
- VM / single-monitor profile collapses to one primary bar without GPU/temp sensors
- Theme colors come from the shared theme-pack `colors.css` via `theme-select`
- Bluetooth device pairing opens costa-utils `--bluetooth-menu` from Quick Settings
- Optional IPC activity reporting through `qs-activity`

## Requirements

- Quickshell 0.3 or newer (`pacman -S quickshell`)
- Hyprland, `jq`, `git`, `procps-ng`, `libpulse` (`pactl`), `iproute2`, `curl`
- JetBrainsMono Nerd Font
- `SettingsPopup.qml` for the unified bar Control Center
- `PowerPopup.qml` remains the confirmation surface for session power actions
- `~/.local/bin/costa-utils` for launcher, clipboard, Bluetooth, theme/monitor pickers

## Profiles

`quickshell-profile bare-metal|vm` writes `profile.json` and `costa/install-profile`.
Bare-metal enables GPU telemetry and defaults to a generic single-monitor role.
Opt into dual-host (`HDMI-A-1` primary + secondary telemetry) with
`monitor-select dual`. VM / single mode treats the first screen as primary.

## Theming

`Colors.qml` watches `~/.config/quickshell/costa/colors.css`, which
`theme-select` points at the active pack's `colors.css`. The CSS
`@define-color` names are the single palette source; QML exposes them plus
aliases (`accent` → `soft-blue`, `backgroundAlt` → `background-alt1`, …).
