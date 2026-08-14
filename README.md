# Arch Hyprland Installer

An opinionated Arch Linux workstation installer for AMD systems and QEMU/KVM
guests. It installs Hyprland, a coherent Wayland desktop, themed dotfiles, and
the Rust GTK4 `costa-utils` suite.

> [!CAUTION]
> `install.sh` is destructive. It replaces the partition table on the selected
> whole disk and erases every partition on that disk. A Windows installation on
> a different disk is supported and left untouched, but same-disk dual boot,
> encryption, a separate home partition, and swap are not provided. Back up
> your data and verify the target device carefully.

## Supported setup

- UEFI x86-64 system using GPT. GRUB remains the default compatibility
  bootloader; an owner-controlled Secure Boot path using systemd-boot and a
  signed Unified Kernel Image (UKI) is optional.
- AMD CPU and AMD GPU as the primary hardware target.
- QEMU/KVM guest using VirtIO graphics and the QEMU guest agent.
- Dual-disk Windows installations discovered by GRUB through `os-prober`.
- Current Arch packages and Hyprland 0.55 or newer.
- One normal user with sudo access; direct root login remains locked.

The shared desktop baseline includes Mesa and graphics diagnostic tools. The
bare-metal profile adds `amd-ucode`, RADV (`vulkan-radeon`),
brightness controls, firmware updates, NVMe/SMART diagnostics, and NTFS support
for the separate Windows disk. The VM profile adds only the QEMU guest and
SPICE agents.

## Deliberate desktop choices

There is one default tool for each core job:

| Job | Choice |
|---|---|
| Compositor | Hyprland |
| Terminal | Kitty |
| Browser | Firefox |
| File manager | Nautilus |
| Application launcher | Costa Utils |
| Lock and idle | Hyprlock + Hypridle |
| Display manager | SDDM (`costa` theme) |
| Notifications | Dunst |
| Wallpaper | Hyprpaper |
| Night light | Hyprsunset |
| Policy agent | Hyprpolkitagent |
| Network | NetworkManager |
| Audio | PipeWire + WirePlumber |
| Package updates | Pacman + `checkupdates` |
| System monitor | htop in Kitty |

## Release Flavors

The installer supports two distinct release flavors:

| Flavor | Default Shell | Neovim Setup | Profile Characteristics |
|---|---|---|---|
| **Full** (default) | `zsh` with Starship and packaged plugins | Repository-managed Neovim development environment | Full-featured, opinionated configuration |
| **Light** | `bash` | Stock Neovim, no pre-installed configs | Minimal, less opinionated, unbloated |

The light flavor omits Zsh, Starship, Zoxide, FZF, Eza, and the Zsh plugins
from the installed system. Pre-packaged release archives default to their
respective flavor. The bootstrap downloads the matching SHA-256 file and
verifies the archive before executing the installer.

To package these releases locally:
```bash
./scripts/build-release.sh
```

## Installation

Boot the latest Arch installation ISO in UEFI mode, connect it to the network, and run the single-command bootstrap installer:

```bash
curl -fsSL https://arch.tomascosta.pt | bash
```

Alternatively, if you prefer cloning the repository manually:

```bash
pacman -Syu --needed git
git clone https://github.com/tomascosta29/arch-hyprland-installer.git
cd arch-hyprland-installer
chmod +x install.sh
./install.sh
```

The installer:

1. validates UEFI mode, input values, target capacity, mounts, active swap,
   clock health, and Arch mirror reachability before asking for a password or
   destructive confirmation;
2. selects a detected `bare-metal` or `vm` package profile;
3. optionally provisions owner-controlled Secure Boot with systemd-boot, a
   signed UKI, and Microsoft compatibility certificates;
4. requires the full canonical disk path as destructive confirmation;
5. leaves every non-target disk untouched, allowing a separate Windows disk;
6. creates a 1 GiB EFI partition and an ext4 root partition, then discovers and
   verifies both through `lsblk` instead of guessing device suffixes;
7. writes the generated filesystem table to `/etc/fstab`;
8. installs the shared desktop packages and the selected hardware profile;
9. creates the user before deploying dotfiles;
10. enables NetworkManager, firewalld, and SDDM;
11. configures SDDM login unlocking and password synchronization for GNOME
    Keyring;
12. applies the default `fcosta` theme; and
13. unmounts the target filesystems on success or failure.

Remove the ISO and reboot after the success message.

For a two-drive Windows setup, select only the drive dedicated to Arch. The
installer destroys that selected drive, never repartitions the Windows drive,
and includes the Windows boot entry when `os-prober` can discover it.

### Optional Secure Boot

The Secure Boot option deliberately uses systemd-boot and a UKI instead of the
installer's GRUB compatibility path. Before starting the installer:

1. disable Secure Boot in firmware;
2. select the firmware's Custom Secure Boot mode;
3. delete only the Platform Key (`PK`) to enter UEFI Setup Mode; and
4. boot the Arch ISO in UEFI mode.

The installer checks both `SecureBoot=0` and `SetupMode=1` before any disk is
erased. When selected, it creates owner keys with `sbctl`, enrolls them together
with Microsoft's certificates for option-ROM compatibility, embeds the kernel,
microcode, initramfs, and command line in `/boot/EFI/Linux/arch-linux.efi`, and
signs both systemd-boot paths. The mkinitcpio `sbctl` post-hook signs subsequent
UKI rebuilds automatically.

After the first successful installed-system boot, enable Secure Boot while
leaving the firmware in Custom mode. Do not restore factory keys. Verify with:

```bash
sudo sbctl status
bootctl list --no-pager
journalctl -b -k --no-pager | grep -i 'secure boot'
```

Back up `/var/lib/sbctl` somewhere private if the owner keys must be recoverable.
Firmware factory-key restoration remains the fallback if those keys are lost.

## VM profile

The expected libvirt guest is named `archlinux`, uses `qemu:///system`, UEFI,
8 GiB RAM, four host-passthrough vCPUs, and a disk of at least 40 GiB. It uses
3D-accelerated VirtIO graphics via `egl-headless` (host GPU virgl) plus a local
SPICE console without SPICE-GL. Hyprland needs the 3D path; skipping SPICE-GL
avoids the common mosaic/tiled console corruption on AMD hosts.

Create that VM and attach an Arch ISO with:

```bash
./scripts/create-vm ~/Downloads/archlinux-x86_64.iso
```

The script disables Secure Boot, starts the VM, and leaves all installation,
testing, and cleanup to you.

The VM profile's `qemu-guest-agent` and `spice-vdagent` packages allow host-side
inspection and clipboard/display integration. They are not installed by the
bare-metal profile.

## Desktop controls

| Shortcut | Action |
|---|---|
| `Super+Return` or `Super+Q` | Kitty |
| `Super+E` | Nautilus |
| `Super+B` | Firefox |
| `Super+R` | Application menu |
| `Super+V` | Clipboard history |
| `Super+P` | Quickshell power confirmation |
| `Super+L` | Lock session |
| `Print` | Capture the focused window |
| `Super+Print` | Select and capture an area |
| `Super+Alt+T` | Theme selector |
| `Super+Alt+M` | Monitor selector |
| `Super+Alt+K` | Keyboard and clock settings |
| `Super+/` | Searchable keybinding guide |
| `Super+Shift+M` | Exit Hyprland |

Hyprland starts a user `hyprland-session.target`. Systemd then supervises
Hyprpaper, Hypridle, Hyprsunset, Quickshell, Dunst, the policy agent, and both
clipboard watchers with restart-on-failure behavior and stops them with the
compositor. The power menu omits hibernate because the installer intentionally
creates no swap. The Costa launcher hides duplicate utilities and non-Firefox
browsers so each role stays singular.

## Themes and monitors

Each pack's **`colors.css`** is the single palette source. Derived files
(GTK, Kitty, Dunst, Hyprland Lua, Firefox, Starship, Qt6ct, solid wallpaper) are
generated by `theme-sync` and are not committed. Install and `deploy-user` run
`theme-sync --all` before copying packs. Apply a theme with:

```bash
~/.config/scripts/theme-sync fcosta
~/.config/scripts/theme-select fcosta
```

`theme-select` runs `theme-sync` automatically and also updates Starship,
Qt6ct, icons (`Papirus-Dark`), and the Adwaita cursor. Switching themes still
works for alternate packs (`catppuccin-macchiato`, `tokyo-night`, …) when present.

Quickshell owns the bar Control Center and power confirmation. Costa Utils owns
the app launcher, clipper, Bluetooth device manager, and theme/monitor pickers.

```bash
~/.config/scripts/monitor-select single
~/.config/scripts/monitor-select dual

~/.config/scripts/desktop-settings --keyboard pt --clock 24h
~/.config/scripts/desktop-settings --show
```

Switching validates the palette in `colors.css` before changing state, then moves
every runtime consumer with one atomic `current-theme` symlink. Supervised
services reload, Kitty receives `SIGUSR1`, and Costa Utils exits cleanly so its
next invocation uses the new GTK theme. SDDM is deliberately installation-time
only because a desktop user should not mutate `/usr/share`. Hyprland 0.55's Lua
format is the only compositor configuration source. The default monitor profile is
`single` (auto-detect). The optional dual-host profile (via
`monitor-select dual` / costa-utils `--monitor-menu`) targets:

- `DP-1`: 2560×1440 at 180 Hz with adaptive sync;
- `HDMI-A-1`: 2560×1440 at 144 Hz.

Use `single` when connector names do not match, in a VM, or on first boot.

Display hotplug recovery is runtime-only: if unplugging a monitor leaves
Hyprland with no active output, the user service enables an automatic fallback
without changing the selected monitor profile.

Blinker's `F4` action recognizes text in a selected region with Tesseract and
copies it to the clipboard. Set `COSTA_OCR_LANGS`, for example `eng+deu`, after
installing the corresponding language data.

`~/.config/scripts/costa-diagnose` reports Hyprland errors, managed user-service
state, and recent Costa Utils/Quickshell journal entries. It does not inspect
system packages or upload anything.

After a successful switch, an executable personal hook at
`~/.config/costa/hooks/theme-changed` receives the selected theme name. The hook
is not repository-managed and is terminated after ten seconds.

## Validation

Run the repository checks before installation:

```bash
./scripts/validate
```

The suite checks Bash syntax, Python formatting and lint, unit tests, Lua syntax,
desktop entries, and repository invariants. It covers installer safety and
profile properties, theme completeness/transactions, shared backend parsing,
bounded job delivery, clipboard MIME handling, deployment ownership, launcher
dispatch, and screenshot collision handling.

To update an existing user's checked-out configuration without running the
destructive installer:

```bash
./scripts/deploy-user fcosta
```

The deployer synchronizes an exact ownership manifest while preserving unowned
user files, installs the user service graph and Costa Utils metadata, chooses a
VM or bare-metal Quickshell profile, applies the selected theme, and shuts down an
old Costa Utils singleton through its application protocol. A currently running
older session is migrated to the supervised target without waiting for logout.
It does not alter system packages or partitions. For isolated staging tests,
`COSTA_DEPLOY_RELOAD=0` suppresses every live session reload.

After installing and logging into the VM, validate the deployed machine from
the host through QEMU Guest Agent:

```bash
./scripts/vm-smoke archlinux fcosta
```

The same checks can be run inside an installed machine with
`~/.config/scripts/validate-installed`.

## Package and vulnerability audit

`pkg-audit` is a compiled Rust CLI that compares explicitly installed packages
with reviewed policy for official Arch, AUR/foreign, NPM, Cargo, pipx/uv, and
Go tools. It reports both unmanaged and missing packages and exits
unsuccessfully when collection fails or drift is found.

```bash
pkg-audit policy              # compare installed packages with policy
pkg-audit policy --json       # stable machine-readable report
pkg-audit vulns               # triage high/critical findings
pkg-audit vulns --verbose     # every normalized finding
pkg-audit vulns --component shfmt  # one component with remediation
pkg-audit sbom                # Trivy-generated host CycloneDX SBOM
```

Arch CVEs come from `arch-audit` and the Arch Security Team feed. Trivy scans
user-installed language artifacts and generates the SBOM from the real package
databases; the repository does not synthesize package URLs itself. AUR/foreign
packages are tracked for drift but are explicitly outside Arch advisory
coverage.

The package policy under `dotfiles/packages` is also the installer's package
input. The expected Arch set is composed from `common.txt`, the selected
hardware profile, and the selected full/light flavor, eliminating a second
hand-maintained package list.

## Recovery

If installation stops, the exit trap attempts to unmount `/mnt`. Verify before
retrying:

```bash
findmnt /mnt
lsblk -f
```

To repair an installed system from the ISO:

```bash
mount /dev/disk/by-label/arch-root /mnt
mount /dev/disk/by-label/EFI /mnt/boot
arch-chroot /mnt
```

Inside the chroot, useful checks are:

```bash
cat /etc/fstab
grub-mkconfig -o /boot/grub/grub.cfg  # default GRUB path
mkinitcpio -P                          # optional signed-UKI path
sbctl status                           # optional Secure Boot status
systemctl enable NetworkManager firewalld sddm
```

From a running Hyprland session:

```bash
hyprctl configerrors
systemctl --user status hyprland-session.target
systemctl --user --failed
journalctl --user -b --no-pager
```

## Repository layout

- `install.sh` — destructive Arch installation and system configuration.
- `dotfiles/hypr` — Hyprland 0.55+ Lua configuration and component configs.
- `dotfiles/systemd/user` — supervised graphical-session target and user units.
- `dotfiles/themes` — complete theme bundles.
- `dotfiles/quickshell` — Quickshell `costa` bar (replaces Waybar).
- `dotfiles/packages` — canonical installer and `pkg-audit` package policy.
- `costa-utils` — Rust GTK4/libadwaita desktop utility suite (overlays + CLI).
- `tests` — unit and repository-invariant tests.
- `INTERFACES.md` — stable contracts between desktop components (theme packs,
  Quickshell, session, costa-utils CLI, deploy layout).
- `POLISH.md` — the expert runtime/architecture review and implementation record.

Wallpaper provenance is recorded in [ASSETS.md](ASSETS.md). Code licensing still
needs an explicit decision from the repository owner before public redistribution.
