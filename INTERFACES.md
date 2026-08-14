# Desktop interface contracts

Stable contracts between pieces of this monolithic installer. Paths are under
`$XDG_CONFIG_HOME` (default `~/.config`) unless noted. Changing a contract
requires updating this file, the implementing script, and the repository tests.

```mermaid
flowchart LR
  themePacks[Theme packs]
  themeSync[theme-sync]
  themeSelect[theme-select]
  quickshell[Quickshell]
  hypr[Hyprland plus session]
  costa[costa-utils]
  profiles[Profile scripts]
  deploy[install and deploy-user]

  themePacks --> themeSync
  themeSync --> themeSelect
  themeSelect --> quickshell
  themeSelect --> hypr
  themeSelect --> costa
  profiles --> quickshell
  profiles --> hypr
  deploy --> themeSelect
  deploy --> profiles
  deploy --> costa
  hypr --> quickshell
  hypr --> costa
  quickshell --> costa
```

## Ownership split

| Surface | Owner |
|---|---|
| Bar chrome, Quick Settings, power confirmation, telemetry, calendar | Quickshell |
| App launcher / runner, clipper, Bluetooth devices, theme/monitor pickers, keybindings, blinker | costa-utils |

## 1. Theme pack schema

**Provider:** `~/.config/themes/<name>/`  
**Consumers:** `theme-select`, Quickshell (via `colors.css` symlink), Hyprland, Kitty, Dunst, GTK/Libadwaita, Hyprlock, Hyprpaper, Firefox, SDDM, Starship, Qt6ct

### Canonical source

Edit **`colors.css` only** in each pack. Run `theme-sync <name>` (or
`theme-sync --all`) to regenerate every other themed file from shared templates
in `dotfiles/theme-templates/`. `theme-select` always runs `theme-sync` first.
Generated members are gitignored in the repository and rematerialized by
`theme-sync` during install and `deploy-user`.

Optional palette keys (fallbacks apply when omitted): `background-deep`,
`soft-blue-bright`, `pink`.

### Required files

| Relative path | Consumer |
|---|---|
| `colors.css` | **Hand-edited palette** (Quickshell, template input) |
| `colors.lua` | Hyprland `require("current_colors")` (generated) |
| `lock.conf` | Hyprlock via `current_lock.conf` (generated) |
| `wallpaper.png` or `wallpaper.jpg` | Hyprpaper / Hyprlock (generated solid unless `.wallpaper-custom`) |
| `gtk-4.0/gtk.css` | Libadwaita / costa-utils (generated) |
| `kitty-theme.conf` | Kitty (generated) |
| `dunstrc` | Dunst (generated) |
| `sddm-theme.conf` | SDDM greeter / install sync (generated) |
| `starship.toml` | Starship prompt (generated) |
| `qt6ct-colors.conf` | Qt6ct palette (generated) |
| `firefox/user.js` | Firefox profile prefs (generated) |
| `firefox/chrome/*.css` | Firefox profile chrome (generated) |

### Palette CSS variables (`colors.css`)

Each pack must define these as `@define-color <name> #RRGGBB;`:

- `background`, `background-alt1`, `background-alt2`, `background-alt3`, `background-alt4`
- `foreground`, `foreground-dim`
- `soft-blue`, `soft-cyan`, `soft-green`, `soft-yellow`, `soft-peach`, `soft-lavender`, `soft-red`, `soft-grey`

Quickshell loads this file at runtime (`~/.config/quickshell/costa/colors.css`) and
maps it into the `Colors` singleton. There is no parallel Quickshell palette file
in theme packs.

### Libadwaita surfaces (`gtk-4.0/gtk.css`)

Each pack must declare at least these `:root` variables (and matching `@define-color` aliases):

- `--window-bg-color`, `--window-fg-color`
- `--view-bg-color`, `--view-fg-color`
- `--headerbar-bg-color`, `--headerbar-fg-color`
- `--sidebar-bg-color`, `--sidebar-fg-color`
- `--popover-bg-color`, `--popover-fg-color`
- `--accent-bg-color`, `--accent-fg-color`

### Hyprland colors (`colors.lua`)

Must begin with `hl.config({` and pass `luac -p` when `luac` is available.

## 2. theme-sync

**Path:** `~/.config/scripts/theme-sync`  
**Templates:** `~/.config/theme-templates/` (from `dotfiles/theme-templates/`)

Reads `colors.css`, writes generated members of the pack (GTK, Dunst, Kitty,
Hyprland Lua, lock, SDDM snippet, Starship, Qt6ct colors, Firefox, solid
wallpaper). Safe to run in the repository (`dotfiles/themes/`) or on a deployed
`~/.config/themes/` tree.

## 3. theme-select

**Path:** `~/.config/scripts/theme-select`  
**Env:** `COSTA_THEME_RELOAD` ∈ `{0,1}` (default `1`)

### Inputs

- Theme directory `~/.config/themes/<name>/` with a valid `colors.css` palette
- Runs `theme-sync` for that pack before applying
- Interactive selection via `costa-utils --theme-menu`, with a terminal numbered menu fallback

### Outputs (stable consumer destinations)

All point through `~/.config/costa/current-theme/` before that pointer is
atomically retargeted:

| Destination | Pack member |
|---|---|
| `hypr/current_colors.lua` | `colors.lua` |
| `hypr/current_lock.conf` | `lock.conf` |
| `hypr/current_wallpaper` | `wallpaper.png` or `wallpaper.jpg` |
| `quickshell/costa/colors.css` | `colors.css` |
| `kitty/kitty-theme.conf` | `kitty-theme.conf` |
| `dunst/dunstrc` | `dunstrc` |
| `gtk-4.0/gtk.css` | `gtk-4.0/gtk.css` |
| `starship.toml` | `starship.toml` |
| `qt6ct/colors/costa.conf` | `qt6ct-colors.conf` |

Also writes:

- `~/.config/costa/current-theme` → selected pack (atomic symlink)
- `hypr/hyprpaper.conf` using `current_wallpaper`
- `gtk-3.0/settings.ini` and `gtk-4.0/settings.ini` with `gtk-application-prefer-dark-theme=1`
- `qt6ct/qt6ct.conf` pointing at the Costa palette
- optional `gsettings` dark scheme, Papirus-Dark icons, Adwaita cursor
- default Firefox profile: `user.js` and `chrome/*.css` from the active pack (when a profile exists)

Does **not** mutate SDDM (`/usr/share`); that remains install-time only.

### Reload side effects (`COSTA_THEME_RELOAD=1`)

`hyprctl reload` · restart `hyprpaper` · reload/restart `quickshell` and `dunst` ·
`SIGUSR1` to Kitty · `costa-utils --shutdown` · optional `notify-send`.

## 4. Quickshell

**Paths:** `~/.config/quickshell/costa/{shell.qml,Bar.qml,Colors.qml,colors.css,Profile.qml,profile.json,user.json,…}`

### Requires

```text
Files:   shell.qml, Bar.qml, Colors.qml, colors.css, Profile.qml, profile.json, user.json
         SettingsPopup.qml, PowerPopup.qml, TelemetryPopup.qml, …
Theme:   colors.css from theme-select (same CSS palette as theme packs)
Profile: profile.json supplies role / primary_monitor / telemetry_gpu
Clock:   user.json supplies clock_format (12h|24h)
Binaries:
  ~/.local/bin/costa-utils with
    --app-menu | --runner | --clipper | --bluetooth-menu
    | --monitor-menu | --theme-menu | --keybindings | --blinker*
Scripts:
  costa/scripts/telemetry {system|status|dashboard|observatory}
  costa/scripts/{weather,qs-activity}
Session: quickshell.service PartOf=hyprland-session.target
         ExecStart=/usr/bin/qs -c costa
```

### Profile contract

- `quickshell-profile bare-metal|vm` copies `profile-<name>.json` → `profile.json`
- Writes `~/.config/costa/install-profile`
- VM / single: `role=single`, empty `primary_monitor`, `telemetry_gpu=false`
- Bare-metal default: `role=single`, empty `primary_monitor`, `telemetry_gpu=true`
  (`monitor-select dual` later sets `role=dual-host` and `primary_monitor=HDMI-A-1`)

### Outputs

None. Reloaded by `theme-select`, `desktop-settings`, `monitor-select`,
`quickshell-profile`, or `deploy-user` via
`systemctl --user try-reload-or-restart quickshell.service`.

## 5. Hyprland and session target

**Paths:** `hypr/hyprland.lua`, `hypr/{current_colors,monitors,input}.lua`,  
`systemd/user/hyprland-session.target`

### Lua requires

```lua
require("current_colors")  -- theme-select symlink
require("monitors")        -- monitor-select generated require
require("input")           -- desktop-settings generated
```

### Session `Wants=`

`dunst`, `hypridle`, `hyprpaper`, `hyprpolkitagent`, `hyprsunset`, `quickshell`,
`cliphist-image`, `cliphist-text` (plus graphical-session-pre / xdg-desktop-autostart).

Hyprland starts the target after exporting Wayland/Hypr env to systemd, and
stops it on shutdown. Desktop helpers are supervised here, not `exec`'d from Lua.
A layer rule blurs the `quickshell` namespace.

Env: `QT_QPA_PLATFORMTHEME=qt6ct`, `XCURSOR_THEME=Adwaita`.

### Bind ownership

| Shortcut | Owner |
|---|---|
| `Super+V` | costa-utils `--clipper` |
| `Super+P` | Quickshell IPC `power toggle` |
| `Super+R` | costa-utils `--app-menu` |
| `Super+Alt+T` | costa-utils `--theme-menu` |
| `Super+Alt+M` | costa-utils `--monitor-menu` |
| `Super+/` | costa-utils `--keybindings` |
| `Print` / `Super+Print` | `screenshot` script |

Window rule: class `^org\.fcosta\..*$` → float + center.

Human-readable guide: `hypr/keybindings.json` (must stay aligned with
`hyprland.lua`).

## 6. costa-utils CLI / D-Bus

**Binary:** `~/.local/bin/costa-utils` (Rust release binary from `./costa-utils`)  
**App id:** `org.fcosta.CostaUtils` (singleton; `--shutdown` quits for theme reload)

### Flags (dispatch surface)

`--app-menu`, `--runner`, `--clipper`,
`--bluetooth-menu`, `--monitor-menu`, `--theme-menu`,
`--keybindings`, `--blinker`, `--blinker-area`, `--blinker-window`,
`--blinker-manager`, `--shutdown`

Retired (Quickshell-owned): `--power-menu`, `--network-menu`, `--volume-menu`,
`--control-center`.

### Runtime tools (feature → dependency)

| Feature | Tools |
|---|---|
| Clipper | `cliphist`, `wl-copy` (fed by cliphist user units) |
| Screenshots | `grim`, `slurp`, `hyprctl`, `jq` |
| Bluetooth | `bluetoothctl` + BlueZ agent |
| Brightness (via Quickshell) | `costa-brightness` |

## 7. Profile and settings scripts

### `quickshell-profile`

- **CLI:** exactly one of `bare-metal` \| `vm`
- **Writes:** `quickshell/costa/profile.json`, `costa/install-profile`
- **Env:** `COSTA_QUICKSHELL_RELOAD` ∈ `{0,1}`

### `monitor-select`

- **CLI:** `single` \| `dual` (`dual-host` alias)
- **Requires:** `hypr/monitors/monitors-single.lua`, `monitors-dual-host.lua`
- **Writes:** `hypr/monitors.lua` → `require("monitors.monitors-<profile>")`
- **Also updates:** `quickshell/costa/profile.json` role / primary_monitor

### `desktop-settings`

- **CLI:** `--keyboard LAYOUT`, `--clock 12h|24h`, `--show`
- **Writes:** `costa/desktop.env`, `hypr/input.lua`, `quickshell/costa/user.json` (`clock_format`)

## 8. install / deploy-user layout

### Managed trees

| Kind | Destination |
|---|---|
| `CONFIG` | `~/.config/{hypr,kitty,quickshell,scripts,systemd,themes,theme-templates}/` plus `mimeapps.list` |
| `DATA` | desktop entry + icons under `~/.local/share/` (+ `costa-utils/icons/`) |
| `BIN` | `~/.local/bin/costa-utils`, `~/.local/bin/qs-activity`, `~/.local/bin/pkg-audit` |
| `HOME` | `.zshrc` (full) or `.bashrc` (light) plus Starship when enabled |

### Orchestration (deploy)

1. `theme-sync --all` in the repository
2. Optional `costa-utils --shutdown`
3. Manifest replace of managed trees
4. `daemon-reload` when reloading
5. `quickshell-profile` from `costa/install-profile` or virt detection
6. Ensure `hyprland-session.target` if Hyprland is up
7. `theme-select <theme>` (default `fcosta`)

Install seeds the same layout, runs `desktop-settings` / `quickshell-profile` /
`theme-select` with reload flags off, and syncs SDDM as root from the theme pack.
