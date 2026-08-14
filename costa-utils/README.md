# Costa Utils

Desktop utility overlays for an Arch + Hyprland workstation — app launcher,
clipboard browser, screenshots, Bluetooth device manager, theme/monitor
pickers, and keybinding guide.

Session chrome (power confirmation, Quick Settings audio/network/media/DND)
lives in Quickshell. Costa Utils owns the heavier interactive GTK tools.

This Rust workspace lives inside
[`arch-hyprland-installer`](https://github.com/tomascosta29/arch-hyprland-installer)
at `./costa-utils`. `install.sh` and `scripts/deploy-user` build and install it.

## Status

| Target | Status |
|--------|--------|
| `--app-menu` / `--runner` | Command palette: recent apps, search, `>` commands, calculator |
| `--clipper` | Clipboard inspector: auto-select, Enter to copy, Del to remove, pins |
| `--bluetooth-menu` | BlueZ pairing agent + device list (opened from Quick Settings) |
| `--theme-menu` | Select and apply a desktop theme pack |
| `--monitor-menu` | Select single / dual-host monitor layout |
| `--keybindings` | Searchable keybinding guide |
| `--blinker` / `--blinker-area` / `--blinker-manager` | Screenshot UI + manager |
| `--shutdown` | Quits the primary instance |

Quickshell owns power, volume, network toggles, and the bar Control Center.

See [docs/MIGRATION.md](docs/MIGRATION.md) for the porting plan.

## Layout

```
crates/
  costa-core/   # targets, command runner, backends (no GTK)
  costa-ui/     # GTK4 + libadwaita windows
  costa-bin/    # `costa-utils` binary
assets/         # icons + desktop file
```

## Build

Needs Rust stable, `gtk4`, and `libadwaita` (Arch: `gtk4` `libadwaita` `base-devel`).

```bash
cargo build --release
./target/release/costa-utils --app-menu
```

Install locally:

```bash
cargo install --path crates/costa-bin
```

Logs: `COSTA_UTILS_LOG_LEVEL=debug costa-utils --app-menu`

## Design notes

- **One process, many overlays** — `org.fcosta.CostaUtils` on the session bus; later
  invocations activate the existing instance.
- **UI-free core** — backends and CLI parsing stay testable without a display.
- **Shared app id** — only one primary can run; use `costa-utils --shutdown` before
  replacing a live binary.
