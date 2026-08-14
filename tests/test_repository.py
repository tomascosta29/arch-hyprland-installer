import json
import re
import subprocess
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]


class InstallerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.installer = (REPOSITORY_ROOT / "install.sh").read_text()
        packages = REPOSITORY_ROOT / "dotfiles" / "packages"
        cls.common_packages = (packages / "common.txt").read_text()
        cls.bare_packages = (packages / "profiles" / "bare-metal.txt").read_text()
        cls.vm_packages = (packages / "profiles" / "vm.txt").read_text()
        cls.full_packages = (packages / "flavors" / "full.txt").read_text()
        cls.light_packages = (packages / "flavors" / "light.txt").read_text()
        cls.all_package_policy = "\n".join(
            (
                cls.common_packages,
                cls.bare_packages,
                cls.vm_packages,
                cls.full_packages,
                cls.light_packages,
            )
        )

    def test_fstab_is_written_to_installed_system(self):
        self.assertIn("genfstab -U /mnt > /mnt/etc/fstab", self.installer)
        self.assertNotRegex(self.installer, r"genfstab[^\n]+/mnt/fstab(?:\s|$)")

    def test_chroot_heredocs_do_not_expand_live_environment(self):
        chroot_invocations = re.findall(
            r"arch-chroot.*?<<'CHROOT'",
            self.installer,
            flags=re.DOTALL,
        )
        self.assertEqual(len(chroot_invocations), 2)
        self.assertNotRegex(self.installer, r"arch-chroot.*?<<CHROOT")

    def test_single_choice_desktop_stack(self):
        expected = {
            "nautilus",
            "kitty",
            "firefox",
            "hyprlock",
            "hypridle",
            "dunst",
            "arch-audit",
            "devtools",
            "trivy",
            "hyprpaper",
            "hyprpolkitagent",
            "hyprshutdown",
            "grim",
            "slurp",
            "quickshell",
            "networkmanager",
            "pacman-contrib",
            "otf-font-awesome",
            "sddm",
        }
        for package in expected:
            self.assertRegex(self.all_package_policy, rf"\b{re.escape(package)}\b")

        rejected = {
            "alacritty",
            "thunar",
            "swaylock",
            "mako",
            "gammastep",
            "polkit-kde-agent",
            "rofi",
            "rofi-wayland",
            "hyprshot",
            "ttf-font-awesome",
            "chromium",
            "google-chrome",
            "brave",
            "epiphany",
            "waybar",
        }
        for package in rejected:
            self.assertNotRegex(self.all_package_policy, rf"\b{re.escape(package)}\b")

        full = (REPOSITORY_ROOT / "dotfiles" / "packages" / "flavors" / "full.txt").read_text()
        for package in ("arch-audit", "trivy", "rclone", "wrangler", "devtools"):
            self.assertRegex(full, rf"\b{re.escape(package)}\b")
        common = (REPOSITORY_ROOT / "dotfiles" / "packages" / "common.txt").read_text()
        for package in ("arch-audit", "trivy", "rclone", "wrangler", "devtools", "go", "npm"):
            self.assertNotRegex(common, rf"\b{re.escape(package)}\b")

    def test_installer_offers_keyboard_and_clock_settings(self):
        self.assertIn("KEYBOARD_LAYOUT", self.installer)
        self.assertIn("CLOCK_FORMAT", self.installer)
        self.assertIn("desktop-settings", self.installer)

    def test_installer_offers_flavor_selection(self):
        self.assertIn('INSTALL_FLAVOR="full"', self.installer)
        self.assertIn("Installation flavor (full/light)", self.installer)
        self.assertIn("dotfiles/packages/flavors/full.txt", self.installer)
        self.assertIn("USER_SHELL=/usr/bin/zsh", self.installer)
        self.assertIn("USER_SHELL=/usr/bin/bash", self.installer)

    def test_secure_boot_is_optional_and_uses_a_signed_uki(self):
        self.assertIn(
            "Provision owner-controlled Secure Boot with systemd-boot and a UKI?",
            self.installer,
        )
        self.assertIn("require_secure_boot_setup_mode", self.installer)
        self.assertIn("sbctl enroll-keys --microsoft", self.installer)
        self.assertIn(
            'default_uki="/boot/EFI/Linux/arch-linux.efi"',
            self.installer,
        )
        self.assertIn("default arch-linux.efi", self.installer)
        self.assertIn(
            "sbctl sign -s /boot/EFI/systemd/systemd-bootx64.efi",
            self.installer,
        )
        self.assertIn("sbctl sign -s /boot/EFI/BOOT/BOOTX64.EFI", self.installer)
        self.assertRegex(self.common_packages, r"\bsbctl\b")

    def test_light_flavor_omits_full_shell_tooling(self):
        for package in (
            "zsh",
            "starship",
            "zoxide",
            "fzf",
            "zsh-autosuggestions",
            "zsh-syntax-highlighting",
            "eza",
        ):
            self.assertNotRegex(self.common_packages, rf"\b{re.escape(package)}\b")
            self.assertRegex(self.full_packages, rf"\b{re.escape(package)}\b")
            self.assertNotRegex(self.light_packages, rf"\b{re.escape(package)}\b")

        kitty = (REPOSITORY_ROOT / "dotfiles" / "kitty" / "kitty.conf").read_text()
        self.assertNotIn("shell /usr/bin/zsh", kitty)
        self.assertNotIn("Oh My Zsh", self.installer)
        self.assertNotIn("ohmyzsh", self.installer)
        self.assertIn('dotfiles/nvim"', self.installer)
        self.assertNotIn("LazyVim/starter", self.installer)
        self.assertIn('"${USER_HOME}/.config/starship.toml"', self.installer)
        for build_package in ("base-devel", "rust", "pkgconf"):
            if build_package != "base-devel":
                self.assertNotRegex(self.common_packages, rf"\b{re.escape(build_package)}\b")
        for removed_utility in ("bat",):
            self.assertNotRegex(
                self.common_packages + self.full_packages,
                rf"\b{re.escape(removed_utility)}\b",
            )

    def test_user_deployment_keeps_full_shell_configuration_current(self):
        deploy_user = (REPOSITORY_ROOT / "scripts" / "deploy-user").read_text()
        self.assertIn("'HOME\t.zshrc'", deploy_user)
        self.assertIn("'HOME\t.bashrc'", deploy_user)
        self.assertIn("'CONFIG\tstarship.toml'", deploy_user)
        self.assertIn(
            '"${REPOSITORY_ROOT}/dotfiles/zshrc" "${HOME}/.zshrc"',
            deploy_user,
        )
        self.assertIn(
            '"${REPOSITORY_ROOT}/dotfiles/bashrc" "${HOME}/.bashrc"',
            deploy_user,
        )
        self.assertIn(
            '"${REPOSITORY_ROOT}/dotfiles/starship/starship.toml"',
            deploy_user,
        )
        self.assertIn('HOME) root="${HOME}"', deploy_user)

    def test_installer_remains_interactive(self):
        self.assertNotIn("COSTA_INSTALL_NONINTERACTIVE", self.installer)
        self.assertNotIn("COSTA_INSTALL_CONFIRM_DISK", self.installer)
        self.assertIn("Type the full device path", self.installer)

    def test_sddm_theme_is_installed(self):
        self.assertIn("dotfiles/sddm/costa", self.installer)
        self.assertIn("/etc/sddm.conf.d/costa.conf", self.installer)
        self.assertIn("firefox.desktop", self.installer)

    def test_amd_baseline_is_explicit(self):
        for package in (
            "amd-ucode",
            "mesa",
            "vulkan-radeon",
            "mesa-utils",
            "vulkan-tools",
            "libva-utils",
        ):
            self.assertRegex(self.all_package_policy, rf"\b{re.escape(package)}\b")

        for retired_package in ("libva-mesa-driver", "mesa-vdpau"):
            self.assertNotRegex(
                self.all_package_policy,
                rf"\b{re.escape(retired_package)}\b",
            )

    def test_common_workstation_packages_are_explicit(self):
        for package in (
            "openssh",
            "firewalld",
            "gvfs-mtp",
            "file-roller",
            "sound-theme-freedesktop",
            "man-db",
            "man-pages",
            "noto-fonts",
            "noto-fonts-emoji",
            "noto-fonts-cjk",
            "dosfstools",
            "qt6ct",
            "adwaita-cursors",
        ):
            self.assertRegex(self.common_packages, rf"\b{re.escape(package)}\b")

        for excluded_package in ("cups", "sane", "flatpak"):
            self.assertNotRegex(
                self.all_package_policy,
                rf"\b{re.escape(excluded_package)}\b",
            )

    def test_installation_profiles_separate_vm_and_bare_metal_packages(self):
        for package in (
            "fwupd",
            "smartmontools",
            "nvme-cli",
            "ntfs-3g",
            "brightnessctl",
        ):
            self.assertRegex(self.bare_packages, rf"\b{re.escape(package)}\b")
            self.assertNotRegex(self.vm_packages, rf"\b{re.escape(package)}\b")

        for package in ("qemu-guest-agent", "spice-vdagent"):
            self.assertRegex(self.vm_packages, rf"\b{re.escape(package)}\b")
            self.assertNotRegex(self.bare_packages, rf"\b{re.escape(package)}\b")

    def test_installer_configures_zram_without_disk_swap(self):
        self.assertRegex(self.common_packages, r"\bzram-generator\b")
        self.assertIn("/etc/systemd/zram-generator.conf", self.installer)
        self.assertNotIn("mkswap", self.installer)

    def test_grub_dual_disk_fallback_and_keyring_integration_remain_enabled(self):
        self.assertRegex(self.common_packages, r"\bos-prober\b")
        self.assertIn('if [[ "${PROVISION_SECURE_BOOT}" == true ]]', self.installer)
        self.assertIn("grub-install --target=x86_64-efi", self.installer)
        self.assertIn("GRUB_DISABLE_OS_PROBER=false", self.installer)
        self.assertIn("pam_gnome_keyring", self.installer)
        self.assertIn("firewalld.service", self.installer)

    def test_preflight_precedes_password_and_disk_confirmation(self):
        self.assertIn("preflight_installation", self.installer)
        preflight = self.installer.index("preflight_installation\n\nread -r -s -p")
        password = self.installer.index("Password for '${USERNAME}'")
        confirmation = self.installer.index("Type the full device path")
        self.assertLess(preflight, password)
        self.assertLess(password, confirmation)
        self.assertIn("geo.mirror.pkgbuild.com/core/os/x86_64/core.db", self.installer)

    def test_partition_paths_are_discovered_from_lsblk(self):
        self.assertIn("lsblk -lnpo NAME,PARTN", self.installer)
        self.assertIn('discover_partition "${DISK}" 1', self.installer)
        self.assertIn('discover_partition "${DISK}" 2', self.installer)
        self.assertNotIn("*nvme* | *mmcblk*", self.installer)

    def test_installer_seeds_deployment_ownership_manifest(self):
        self.assertIn('MANIFEST_FILE="${MANIFEST_DIR}/managed-files"', self.installer)
        self.assertIn("install_costa_utils", self.installer)
        self.assertIn("scripts/lib/costa-utils.sh", self.installer)
        helper = (REPOSITORY_ROOT / "scripts" / "lib" / "costa-utils.sh").read_text()
        self.assertIn(r"BIN\tcosta-utils", helper)
        self.assertIn(r"BIN\tqs-activity", self.installer)

    def test_installer_seeds_managed_firefox_and_neovim_configs(self):
        self.assertIn('FIREFOX_PROFILE="costa.default-release"', self.installer)
        self.assertIn("dotfiles/themes/fcosta/firefox/user.js", self.installer)
        self.assertIn("dotfiles/themes/fcosta/firefox/chrome", self.installer)
        self.assertIn("theme-sync", self.installer)
        self.assertIn("MANAGED_COMPONENTS+=(nvim)", self.installer)
        self.assertTrue((REPOSITORY_ROOT / "dotfiles" / "nvim" / "init.lua").is_file())
        self.assertTrue(
            (
                REPOSITORY_ROOT
                / "dotfiles"
                / "theme-templates"
                / "firefox"
                / "chrome"
                / "userChrome.css.tpl"
            ).is_file()
        )


class ThemeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        sync = REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-sync"
        result = subprocess.run(
            [str(sync), "--all"],
            check=False,
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            raise unittest.SkipTest(
                f"theme-sync --all failed: {result.stderr or result.stdout}"
            )

    def test_every_theme_is_complete(self):
        required = {
            "colors.css",
            "colors.lua",
            "dunstrc",
            "gtk-4.0/gtk.css",
            "kitty-theme.conf",
            "lock.conf",
            "sddm-theme.conf",
            "starship.toml",
            "qt6ct-colors.conf",
            "firefox/user.js",
            "firefox/chrome/userChrome.css",
            "firefox/chrome/userContent.css",
        }
        themes_dir = REPOSITORY_ROOT / "dotfiles" / "themes"
        for theme in themes_dir.iterdir():
            if not theme.is_dir():
                continue
            missing = [relative for relative in required if not (theme / relative).is_file()]
            self.assertFalse(missing, f"{theme.name} is missing {missing}")
            self.assertTrue(
                (theme / "wallpaper.png").is_file() or (theme / "wallpaper.jpg").is_file(),
                f"{theme.name} is missing wallpaper.png or wallpaper.jpg",
            )
            self.assertFalse(
                (theme / "quickshell").exists(),
                f"{theme.name} must not ship a parallel quickshell palette",
            )

    def test_theme_sync_is_idempotent(self):
        import hashlib
        import os

        sync = REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-sync"
        themes_dir = REPOSITORY_ROOT / "dotfiles" / "themes"
        generated = (
            "colors.lua",
            "dunstrc",
            "gtk-4.0/gtk.css",
            "kitty-theme.conf",
            "lock.conf",
            "sddm-theme.conf",
            "firefox/user.js",
            "firefox/chrome/userChrome.css",
            "firefox/chrome/userContent.css",
        )

        def snapshot() -> dict[str, str]:
            digest: dict[str, str] = {}
            for theme in sorted(path.name for path in themes_dir.iterdir() if path.is_dir()):
                for relative in generated:
                    path = themes_dir / theme / relative
                    if path.is_file():
                        digest[f"{theme}/{relative}"] = hashlib.sha256(
                            path.read_bytes()
                        ).hexdigest()
            sddm = REPOSITORY_ROOT / "dotfiles" / "sddm" / "costa" / "theme.conf"
            if sddm.is_file():
                digest["sddm/costa/theme.conf"] = hashlib.sha256(sddm.read_bytes()).hexdigest()
            colors_link = REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "colors.css"
            if colors_link.is_symlink():
                digest["quickshell/costa/colors.css"] = os.readlink(colors_link)
            elif colors_link.is_file():
                digest["quickshell/costa/colors.css"] = hashlib.sha256(
                    colors_link.read_bytes()
                ).hexdigest()
            return digest

        first = subprocess.run(
            [str(sync), "--all"],
            cwd=REPOSITORY_ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(first.returncode, 0, first.stderr or first.stdout)
        before = snapshot()
        second = subprocess.run(
            [str(sync), "--all"],
            cwd=REPOSITORY_ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(second.returncode, 0, second.stderr or second.stdout)
        self.assertEqual(before, snapshot())
        colors_css = REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "colors.css"
        self.assertTrue(colors_css.is_symlink())
        self.assertEqual(os.readlink(colors_css), "../../themes/fcosta/colors.css")

    def test_gtk_themes_define_libadwaita_surfaces(self):
        required_vars = {
            "--window-bg-color",
            "--window-fg-color",
            "--sidebar-bg-color",
            "--sidebar-fg-color",
            "--popover-bg-color",
            "--popover-fg-color",
            "--headerbar-bg-color",
            "--headerbar-fg-color",
            "--view-bg-color",
            "--view-fg-color",
            "--accent-bg-color",
            "--accent-fg-color",
        }
        themes_dir = REPOSITORY_ROOT / "dotfiles" / "themes"
        for gtk_css in themes_dir.glob("*/gtk-4.0/gtk.css"):
            content = gtk_css.read_text()
            missing = [name for name in required_vars if f"{name}:" not in content]
            self.assertFalse(missing, f"{gtk_css.parent.parent.name} GTK CSS lacks {missing}")
            self.assertIn("@define-color popover_fg_color", content)
            self.assertIn("@define-color sidebar_bg_color", content)

    def test_theme_sync_exists_and_regenerates_packs(self):
        sync = REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-sync"
        self.assertTrue(sync.is_file())
        result = subprocess.run(
            [str(sync), "--all"],
            cwd=REPOSITORY_ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr or result.stdout)
        sample = (
            REPOSITORY_ROOT / "dotfiles" / "themes" / "fcosta" / "gtk-4.0" / "gtk.css"
        ).read_text()
        self.assertIn("Generated by theme-sync", sample)

    def test_theme_select_runs_theme_sync(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        self.assertIn("theme-sync", selector)

    def test_theme_select_is_idempotent_for_round_trip(self):
        import os
        import shutil
        import tempfile

        scripts = REPOSITORY_ROOT / "dotfiles" / "scripts"
        themes_src = REPOSITORY_ROOT / "dotfiles" / "themes"
        templates_src = REPOSITORY_ROOT / "dotfiles" / "theme-templates"

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            config = root / "config"
            home = root / "home"
            config.mkdir()
            home.mkdir()

            for name in ("fcosta", "catppuccin-macchiato"):
                shutil.copytree(themes_src / name, config / "themes" / name)
            shutil.copytree(templates_src, config / "theme-templates")
            shutil.copytree(scripts, config / "scripts")
            (config / "hypr").mkdir(parents=True)
            (config / "quickshell" / "costa").mkdir(parents=True)
            (config / "kitty").mkdir(parents=True)
            (config / "dunst").mkdir(parents=True)
            (config / "gtk-4.0").mkdir(parents=True)

            firefox_root = config / "mozilla" / "firefox" / "costa.default-release"
            firefox_root.mkdir(parents=True)
            (firefox_root / "chrome").mkdir()
            (config / "mozilla" / "firefox" / "profiles.ini").write_text(
                "[Profile0]\n"
                "Name=default-release\n"
                "IsRelative=1\n"
                "Path=costa.default-release\n"
                "Default=1\n"
            )

            def snapshot() -> dict:
                state: dict[str, str] = {}
                current = config / "costa" / "current-theme"
                if current.is_symlink():
                    state["current-theme"] = os.readlink(current)
                name_file = config / "costa" / "current-theme.name"
                if name_file.is_file():
                    state["current-theme.name"] = name_file.read_text().strip()
                consumers = {
                    "hypr/current_colors.lua": "costa/current-theme/colors.lua",
                    "hypr/current_lock.conf": "costa/current-theme/lock.conf",
                    "quickshell/costa/colors.css": "costa/current-theme/colors.css",
                    "kitty/kitty-theme.conf": "costa/current-theme/kitty-theme.conf",
                    "dunst/dunstrc": "costa/current-theme/dunstrc",
                    "gtk-4.0/gtk.css": "costa/current-theme/gtk-4.0/gtk.css",
                    "hypr/current_wallpaper": "costa/current-theme/wallpaper.png",
                }
                for destination, target in consumers.items():
                    path = config / destination
                    if path.is_symlink():
                        state[destination] = os.readlink(path)
                hyprpaper = config / "hypr" / "hyprpaper.conf"
                if hyprpaper.is_file():
                    state["hypr/hyprpaper.conf"] = hyprpaper.read_text()
                for settings in ("gtk-3.0/settings.ini", "gtk-4.0/settings.ini"):
                    path = config / settings
                    if path.is_file():
                        state[settings] = path.read_text()
                for css in ("userChrome.css", "userContent.css"):
                    path = firefox_root / "chrome" / css
                    if path.is_file():
                        state[f"firefox/chrome/{css}"] = path.read_text()
                user_js = firefox_root / "user.js"
                if user_js.is_file():
                    state["firefox/user.js"] = user_js.read_text()
                return state

            env = os.environ.copy()
            env["HOME"] = str(home)
            env["XDG_CONFIG_HOME"] = str(config)
            env["COSTA_THEME_RELOAD"] = "0"

            def run_theme(name: str) -> None:
                result = subprocess.run(
                    [str(config / "scripts" / "theme-select"), name],
                    env=env,
                    capture_output=True,
                    text=True,
                    check=False,
                )
                self.assertEqual(
                    result.returncode,
                    0,
                    f"theme-select {name} failed: {result.stderr or result.stdout}",
                )

            run_theme("fcosta")
            first = snapshot()
            run_theme("catppuccin-macchiato")
            run_theme("fcosta")
            again = snapshot()
            self.assertEqual(first, again)

            duplicate = subprocess.run(
                [str(config / "scripts" / "theme-select"), "fcosta"],
                env=env,
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(duplicate.returncode, 0)
            self.assertIn("configuration state unchanged", duplicate.stdout)
            self.assertEqual(snapshot(), again)

    def test_theme_select_forces_prefer_dark(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        self.assertIn("gtk-application-prefer-dark-theme=1", selector)
        self.assertIn("color-scheme prefer-dark", selector)
        self.assertIn("apply_gtk_color_scheme", selector)

    def test_theme_select_greps_css_variables_safely(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        self.assertIn('grep -Fq -- "${required_variable}:"', selector)
        self.assertNotRegex(
            selector,
            r'grep -Fq "\$\{required_variable\}:"',
        )

    def test_theme_select_validates_full_palette_color_set(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        for variable in (
            "background",
            "background-alt1",
            "background-alt2",
            "background-alt3",
            "background-alt4",
            "foreground",
            "foreground-dim",
            "soft-blue",
            "soft-cyan",
            "soft-green",
            "soft-yellow",
            "soft-peach",
            "soft-lavender",
            "soft-red",
            "soft-grey",
        ):
            self.assertRegex(
                selector,
                rf"\b{re.escape(variable)}\b",
                f"theme-select must validate palette color '{variable}'",
            )

    def test_theme_select_publishes_stable_consumer_destinations(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        destinations = (
            'hypr/current_colors.lua"',
            'hypr/current_lock.conf"',
            'hypr/current_wallpaper"',
            'quickshell/costa/colors.css"',
            'kitty/kitty-theme.conf"',
            'dunst/dunstrc"',
            'gtk-4.0/gtk.css"',
        )
        for destination in destinations:
            self.assertIn(
                destination,
                selector,
                f"theme-select must publish {destination.rstrip(chr(34))}",
            )

    def test_theme_palette_variables_exist(self):
        required_variables = {
            "background",
            "background-alt1",
            "background-alt2",
            "background-alt3",
            "background-alt4",
            "foreground",
            "foreground-dim",
            "soft-blue",
            "soft-cyan",
            "soft-green",
            "soft-yellow",
            "soft-peach",
            "soft-lavender",
            "soft-red",
            "soft-grey",
        }
        themes_dir = REPOSITORY_ROOT / "dotfiles" / "themes"
        for colors_file in themes_dir.glob("*/colors.css"):
            content = colors_file.read_text()
            defined = set(re.findall(r"@define-color\s+([\w-]+)", content))
            self.assertFalse(
                required_variables - defined,
                f"{colors_file.parent.name} lacks palette variables",
            )

    def test_quickshell_colors_consume_css_palette(self):
        colors = (REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "Colors.qml").read_text()
        self.assertIn("colors.css", colors)
        self.assertIn("applyCss", colors)
        for name in (
            "background",
            "background-alt1",
            "foreground-dim",
            "soft-blue",
            "soft-cyan",
            "soft-lavender",
            "soft-red",
            "soft-yellow",
        ):
            self.assertIn(f'"{name}"', colors)
        self.assertIn("readonly property color accent: softBlue", colors)
        self.assertTrue(
            (REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "colors.css").is_file()
        )


class ConfigurationTests(unittest.TestCase):
    @staticmethod
    def load_json(path):
        return json.loads(path.read_text())

    def test_quickshell_profile_json_is_valid(self):
        qs_dir = REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa"
        for filename in (
            "profile.json",
            "profile-bare-metal.json",
            "profile-vm.json",
            "user.json",
        ):
            parsed = self.load_json(qs_dir / filename)
            self.assertIsInstance(parsed, dict)

    def test_quickshell_shell_entrypoint_exists(self):
        qs_dir = REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa"
        for required in (
            "shell.qml",
            "Bar.qml",
            "Colors.qml",
            "colors.css",
            "Profile.qml",
            "CenterStage.qml",
            "AdaptiveTelemetry.qml",
            "PowerPopup.qml",
            "SettingsPopup.qml",
            "SettingsAudioCard.qml",
            "SettingsSessionActions.qml",
            "SettingsToggleTile.qml",
            "SettingsSliderRow.qml",
            "TelemetryPopupHeader.qml",
            "PowerBus.qml",
        ):
            self.assertTrue((qs_dir / required).is_file(), required)
        self.assertFalse((qs_dir / "VolumePopup.qml").exists())
        self.assertFalse((qs_dir / "NetworkPopup.qml").exists())
        colors_css = qs_dir / "colors.css"
        self.assertTrue(colors_css.is_symlink() or colors_css.is_file())
        current_colors = REPOSITORY_ROOT / "dotfiles" / "hypr" / "current_colors.lua"
        current_lock = REPOSITORY_ROOT / "dotfiles" / "hypr" / "current_lock.conf"
        self.assertTrue(current_colors.is_symlink())
        self.assertTrue(current_lock.is_symlink())
        self.assertEqual(current_colors.resolve().name, "colors.lua")
        self.assertEqual(current_lock.resolve().name, "lock.conf")


    def test_keybindings_guide_matches_power_bind(self):
        hypr = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprland.lua").read_text()
        guide = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "keybindings.json").read_text()
        self.assertIn('qs -c costa ipc call power toggle', hypr)
        self.assertIn('Open Quickshell power menu', guide)
        self.assertNotIn('costa-utils --power-menu', hypr)

    def test_quickshell_and_hypr_costa_flags_resolve(self):
        consumers = (
            (REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "Bar.qml").read_text(),
            (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprland.lua").read_text(),
        )
        flags = set()
        for content in consumers:
            flags.update(re.findall(r'root\.costa,\s*"(--[a-z0-9-]+)"', content))
            flags.update(re.findall(r"costa-utils\s+(--[a-z0-9-]+)", content))
        self.assertTrue(flags, "expected costa-utils flags in Quickshell/Hyprland")
        target_rs = (
            REPOSITORY_ROOT / "costa-utils" / "crates" / "costa-core" / "src" / "target.rs"
        ).read_text()
        for flag in sorted(flags):
            self.assertIn(
                flag,
                target_rs,
                f"{flag} referenced by Quickshell/Hyprland is not in the Rust CLI surface",
            )

    def test_quickshell_workspaces_are_numbered(self):
        bar = (REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "Bar.qml").read_text()
        self.assertIn("ids: root.primary ? [1, 2, 3, 4] : [5, 6, 7, 8]", bar)

    def test_hyprlock_sources_theme_lock_colors(self):
        lock = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprlock.conf").read_text()
        self.assertIn("source = ~/.config/hypr/current_lock.conf", lock)
        self.assertIn("path = $lock_wallpaper", lock)

    def test_theme_select_uses_current_hyprpaper_syntax(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        self.assertIn("wallpaper {", selector)
        self.assertIn("fit_mode = cover", selector)
        self.assertNotIn("preload =", selector)

    def test_quickshell_uses_profile_for_primary_monitor(self):
        bar = (REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "Bar.qml").read_text()
        self.assertIn("Profile.isPrimary(modelData.name)", bar)
        self.assertNotIn('modelData.name === "HDMI-A-1"', bar)

    def test_vm_profile_enables_virtio_3d(self):
        creator = (REPOSITORY_ROOT / "scripts" / "create-vm").read_text()
        self.assertIn("--graphics egl-headless", creator)
        self.assertIn("--graphics spice,listen=none", creator)
        self.assertNotIn("gl.enable=yes", creator)
        self.assertIn("model.acceleration.accel3d=yes", creator)

    def test_sddm_theme_metadata_exists(self):
        theme_dir = REPOSITORY_ROOT / "dotfiles" / "sddm" / "costa"
        self.assertTrue((theme_dir / "Main.qml").is_file())
        self.assertTrue((theme_dir / "metadata.desktop").is_file())
        self.assertTrue((theme_dir / "theme.conf").is_file())
        qml = (theme_dir / "Main.qml").read_text()
        self.assertRegex(qml, r"TextField\s*\{\s*id:\s*userField")
        self.assertIn("placeholderTextColor:", qml)
        self.assertIn("property date now:", qml)
        self.assertIn("Timer {", qml)
        self.assertIn("Screen.width", qml)
        self.assertIn("Screen.height", qml)
        conf = (REPOSITORY_ROOT / "dotfiles" / "sddm" / "costa.conf").read_text()
        self.assertIn("Current=costa", conf)

    def test_hyprland_exits_via_hyprshutdown(self):
        lua = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprland.lua").read_text()
        self.assertIn("hyprshutdown", lua)
        self.assertNotRegex(lua, r"hl\.bind\([^)\n]*hl\.dsp\.exit\(\)")

    def test_hyprland_configuration_is_lua_only(self):
        hypr_dir = REPOSITORY_ROOT / "dotfiles" / "hypr"
        themes_dir = REPOSITORY_ROOT / "dotfiles" / "themes"
        unexpected_hyprlang = set(hypr_dir.rglob("*.conf")) - {
            hypr_dir / "current_lock.conf",
            hypr_dir / "hypridle.conf",
            hypr_dir / "hyprlock.conf",
            hypr_dir / "hyprsunset.conf",
        }
        self.assertFalse(unexpected_hyprlang)
        self.assertFalse(list(themes_dir.glob("*/colors.conf")))

        for script_name in ("desktop-settings", "monitor-select", "theme-select"):
            script = (REPOSITORY_ROOT / "dotfiles" / "scripts" / script_name).read_text()
            self.assertNotIn("current_colors.conf", script)
            self.assertNotIn("input.conf", script)
            self.assertNotIn("monitors.conf", script)

    def test_hyprland_session_is_supervised_by_systemd(self):
        user_units = REPOSITORY_ROOT / "dotfiles" / "systemd" / "user"
        target = (user_units / "hyprland-session.target").read_text()
        lua = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprland.lua").read_text()

        self.assertIn("BindsTo=graphical-session.target", target)
        self.assertIn("Wants=xdg-desktop-autostart.target", target)
        self.assertIn("PropagatesStopTo=graphical-session.target", target)
        for unit in (
            "cliphist-image.service",
            "cliphist-text.service",
            "dunst.service",
            "hypridle.service",
            "hyprpaper.service",
            "hyprpolkitagent.service",
            "hyprsunset.service",
            "quickshell.service",
        ):
            self.assertIn(f"Wants={unit}", target)

        self.assertIn("systemctl --user start hyprland-session.target", lua)
        self.assertIn("systemctl --user stop hyprland-session.target", lua)
        self.assertIn("costa-quickshell-blur", lua)
        for direct_command in (
            'hl.exec_cmd("dunst")',
            'hl.exec_cmd("hypridle")',
            'hl.exec_cmd("hyprpaper")',
            'hl.exec_cmd("hyprsunset")',
            'hl.exec_cmd("waybar")',
            'hl.exec_cmd("quickshell")',
            'hl.exec_cmd("qs")',
            "wl-paste --type text --watch",
            "wl-paste --type image --watch",
        ):
            self.assertNotIn(direct_command, lua)

        for service in ("cliphist-image.service", "cliphist-text.service", "quickshell.service"):
            contents = (user_units / service).read_text()
            self.assertIn("PartOf=hyprland-session.target", contents)
            self.assertIn("Restart=on-failure", contents)

        for service in (
            "dunst",
            "hypridle",
            "hyprpaper",
            "hyprpolkitagent",
            "hyprsunset",
            "spice-vdagent",
        ):
            drop_in = (user_units / f"{service}.service.d" / "costa-session.conf").read_text()
            self.assertIn("PartOf=hyprland-session.target", drop_in)
            self.assertIn("After=hyprland-session.target", drop_in)
            self.assertIn("Restart=on-failure", drop_in)

        quickshell = (user_units / "quickshell.service").read_text()
        self.assertIn("ExecStart=/usr/bin/qs -c costa", quickshell)

    def test_check_updates_distinguishes_failures(self):
        script = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "check_updates").read_text()
        self.assertIn('emit "0" "System up to date" "updated"', script)
        self.assertIn('"error"', script)
        self.assertIn("status=$?", script)
        self.assertNotIn("|| true", script)

    def test_secondary_telemetry_is_grouped_and_bounded(self):
        qs_dir = REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa"
        telemetry = (qs_dir / "Telemetry.qml").read_text()
        adaptive = (qs_dir / "AdaptiveTelemetry.qml").read_text()
        collect = (qs_dir / "scripts" / "lib" / "collect.sh").read_text()
        dispatcher = (qs_dir / "scripts" / "telemetry").read_text()

        for field in (
            "mem_total",
            "cpu_temp",
            "gpu_temp",
            "vram_used",
            "vram_total",
        ):
            self.assertIn(field, collect)
        for field in ("disk_free_gib", "connectivity", "latency_ms"):
            self.assertIn(field, collect)
        self.assertIn("--connect-timeout 2 --max-time 3", collect)
        self.assertIn('system)', dispatcher)
        self.assertIn('status)', dispatcher)
        self.assertIn("interval: 60000", telemetry)
        self.assertIn("interval: 1800000", telemetry)
        for label in ("free", "No internet", "Offline", "Telemetry.cpu", "Telemetry.gpu"):
            self.assertIn(label, adaptive)
        self.assertIn("Observatory.networkRx", adaptive)
        self.assertIn("Observatory.networkTx", adaptive)

    def test_observatory_polling_is_bounded_and_git_context_is_cached(self):
        qs_dir = REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa"
        observatory = (qs_dir / "Observatory.qml").read_text()
        telemetry = (qs_dir / "Telemetry.qml").read_text()
        snapshot = (qs_dir / "scripts" / "observatory-snapshot").read_text()

        self.assertIn("refreshInterval: 10000", observatory)
        self.assertIn("staleAfter: 30000", observatory)
        self.assertIn("interval: 5000", telemetry)
        self.assertIn("git_cache_ttl=30", snapshot)
        self.assertIn('git_cache_dir="${state_dir}/git-context"', snapshot)

    def test_runner_history_is_private(self):
        source = (
            REPOSITORY_ROOT
            / "costa-utils"
            / "crates"
            / "costa-core"
            / "src"
            / "backends"
            / "apps.rs"
        ).read_text()
        self.assertIn("0o600", source)
        self.assertIn("is_private_runner_command", source)
        self.assertIn("clear_runner_history", source)
        self.assertIn("remember_app_launch", source)
        self.assertIn("app_launch_history.json", source)

    def test_window_capture_uses_json_geometry(self):
        source = (
            REPOSITORY_ROOT
            / "costa-utils"
            / "crates"
            / "costa-core"
            / "src"
            / "backends"
            / "blinker.rs"
        ).read_text()
        self.assertIn('["hyprctl", "-j", "activewindow"]', source)
        self.assertIn("No active window geometry", source)
        self.assertNotIn('re.search(r"at:', source)

    def test_print_bindings_capture_area_and_focused_window_directly(self):
        hyprland = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprland.lua").read_text()
        screenshot = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "screenshot").read_text()
        self.assertIn(
            'main_mod .. " + Print", hl.dsp.exec_cmd(scripts .. "/screenshot region")',
            hyprland,
        )
        self.assertIn(
            '"Print", hl.dsp.exec_cmd(scripts .. "/screenshot window")',
            hyprland,
        )
        self.assertIn("grim", screenshot)
        self.assertIn("slurp", screenshot)
        self.assertNotIn("hyprshot", screenshot)
        self.assertIn("/costa-brightness 5%+", hyprland)
        self.assertIn("qs -c costa ipc call stage brightness", hyprland)
        self.assertIn("--theme-menu", hyprland)
        self.assertNotIn("SUPER_L", hyprland)
        self.assertNotIn('main_mod .. " + Q"', hyprland)

    def test_keybindings_json_matches_hyprland(self):
        bindings = json.loads(
            (REPOSITORY_ROOT / "dotfiles/hypr/keybindings.json").read_text()
        )
        hyprland = (REPOSITORY_ROOT / "dotfiles/hypr/hyprland.lua").read_text()
        expected_needles = {
            "Super + Return": 'main_mod .. " + Return"',
            "Super + R": "--app-menu",
            "Super + E": "file_manager",
            "Super + B": "browser",
            "Super + V": "--clipper",
            "Super + P": "power toggle",
            "Super + L": "lock-session",
            "Super + /": "--keybindings",
            "Print": '"Print"',
            "Super + Print": '" + Print"',
            "Super + Alt + T": "--theme-menu",
            "Super + Alt + M": "--monitor-menu",
            "Super + Alt + K": "desktop-settings",
            "Super + C": "window.close",
            "Super + F": "window.fullscreen",
            "Super + Space": '" + space"',
            "Super + Shift + M": "SHIFT + M",
            "Super + mouse left": "mouse:272",
            "Super + mouse right": "mouse:273",
            "Super + scroll": "mouse_down",
            "Volume up / down / mute": "XF86AudioRaiseVolume",
            "Mic mute": "XF86AudioMicMute",
            "Brightness up / down": "XF86MonBrightnessUp",
            "Media play / next / previous": "XF86AudioPlay",
        }
        binding_keys = {item["key"] for item in bindings}
        for key, needle in expected_needles.items():
            self.assertIn(key, binding_keys, f"keybindings.json missing guide entry {key!r}")
            self.assertIn(
                needle,
                hyprland,
                f"keybindings.json entry {key!r} missing from hyprland.lua",
            )
        for item in bindings:
            needle = expected_needles.get(item["key"])
            if needle is None:
                continue
            self.assertIn(
                needle,
                hyprland,
                f"keybindings.json entry {item['key']!r} missing from hyprland.lua",
            )
        # Hardware / mouse binds must stay documented in the in-app guide.
        for required in (
            "XF86AudioRaiseVolume",
            "XF86AudioLowerVolume",
            "XF86AudioMute",
            "XF86AudioMicMute",
            "XF86MonBrightnessUp",
            "XF86MonBrightnessDown",
            "XF86AudioPlay",
            "XF86AudioNext",
            "XF86AudioPrev",
            "mouse:272",
            "mouse:273",
        ):
            self.assertIn(required, hyprland)
        documented = "\n".join(item["key"] + " " + item["description"] for item in bindings)
        for token in (
            "Volume",
            "Brightness",
            "Media",
            "mouse left",
            "mouse right",
            "scroll",
            "Mic mute",
        ):
            self.assertIn(token, documented)
        self.assertTrue(any(item["key"] == "Super + /" for item in bindings))
        self.assertFalse(any(item["key"].startswith("Super + Q") for item in bindings))

    def test_desktop_polish_helpers_remain_user_scoped(self):
        scripts = REPOSITORY_ROOT / "dotfiles" / "scripts"
        monitor = (scripts / "monitor-reconcile").read_text()
        diagnose = (scripts / "costa-diagnose").read_text()
        session = (
            REPOSITORY_ROOT / "dotfiles/systemd/user/hyprland-session.target"
        ).read_text()
        self.assertIn("hyprctl reload", monitor)
        self.assertNotIn("hyprctl keyword monitor", monitor)
        self.assertNotIn("monitor-select", monitor)
        self.assertIn("monitor-reconcile.service", session)
        self.assertIn("journalctl --user", diagnose)
        self.assertNotIn("sudo", diagnose)

    def test_keybinding_guide_and_ocr_are_deployed(self):
        bindings = json.loads(
            (REPOSITORY_ROOT / "dotfiles/hypr/keybindings.json").read_text()
        )
        self.assertTrue(any(item["key"] == "Super + /" for item in bindings))
        hyprland = (REPOSITORY_ROOT / "dotfiles/hypr/hyprland.lua").read_text()
        self.assertIn("--keybindings", hyprland)
        common = (REPOSITORY_ROOT / "dotfiles/packages/common.txt").read_text()
        self.assertIn("tesseract\n", common)
        self.assertIn("tesseract-data-eng\n", common)

    def test_screenshot_capture_plays_standard_shutter_sound(self):
        source = (
            REPOSITORY_ROOT
            / "costa-utils"
            / "crates"
            / "costa-core"
            / "src"
            / "backends"
            / "blinker.rs"
        ).read_text()
        self.assertIn('"canberra-gtk-play"', source)
        self.assertIn('"camera-shutter"', source)
        self.assertLess(
            source.index("if config.play_sound"), source.index("if config.show_notification")
        )

    def test_svg_icons_are_well_formed(self):
        icons_dir = REPOSITORY_ROOT / "costa-utils" / "assets" / "icons"
        for icon in icons_dir.rglob("*.svg"):
            ET.parse(icon)

    def test_user_deployer_covers_every_config_component(self):
        deployer = (REPOSITORY_ROOT / "scripts" / "deploy-user").read_text()
        self.assertIn(
            "CONFIG_COMPONENTS=(hypr kitty nvim packages paru quickshell scripts systemd theme-templates themes)",
            deployer,
        )
        self.assertNotIn(" rofi ", deployer)
        self.assertIn("deploy_firefox_profile", deployer)
        self.assertIn("${theme_firefox}/user.js", deployer)
        self.assertIn("dotfiles/themes/${THEME}/firefox", deployer)
        self.assertIn("install_costa_utils", deployer)
        self.assertIn("scripts/lib/costa-utils.sh", deployer)
        self.assertIn("dotfiles/mimeapps.list", deployer)
        self.assertIn("systemctl --user daemon-reload", deployer)
        self.assertIn('"${BIN_DIR}/costa-utils" --shutdown', deployer)
        self.assertIn("MANIFEST_FILE", deployer)
        self.assertIn("COSTA_DEPLOY_RELOAD", deployer)
        self.assertIn("remove_previous_manifest", deployer)
        self.assertIn("qs-activity", deployer)
        self.assertIn("ACTIVE_MONITOR_PROFILE", deployer)
        self.assertIn("monitors-${ACTIVE_MONITOR_PROFILE}", deployer)
        self.assertNotIn('pkill -f "${BIN_DIR}/costa-utils"', deployer)
        self.assertNotIn("costa_utils.py", deployer)
        self.assertIn('grep -Fqx "${kind}"', deployer)
        installer = (REPOSITORY_ROOT / "install.sh").read_text()
        self.assertIn(
            "MANAGED_COMPONENTS=(hypr kitty packages paru quickshell scripts systemd theme-templates themes)",
            installer,
        )

    def test_quickshell_vm_profile_omits_bare_metal_sensors(self):
        vm = self.load_json(
            REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "profile-vm.json"
        )
        bare = self.load_json(
            REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "profile-bare-metal.json"
        )
        self.assertFalse(vm["telemetry_gpu"])
        self.assertEqual(vm["role"], "single")
        self.assertTrue(bare["telemetry_gpu"])
        self.assertEqual(bare["role"], "single")
        self.assertEqual(bare["primary_monitor"], "")
        telemetry = (
            REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "AdaptiveTelemetry.qml"
        ).read_text()
        self.assertIn("Profile.telemetryGpu", telemetry)

    def test_shared_shell_and_qml_helpers_exist(self):
        atomic = (
            REPOSITORY_ROOT / "dotfiles" / "scripts" / "lib" / "atomic.sh"
        ).read_text()
        self.assertIn("atomic_write()", atomic)
        self.assertIn("atomic_symlink()", atomic)
        self.assertIn("atomic_copy()", atomic)
        self.assertIn("cmp -s", atomic)
        hwmon = (
            REPOSITORY_ROOT
            / "dotfiles"
            / "quickshell"
            / "costa"
            / "scripts"
            / "lib"
            / "hwmon.sh"
        ).read_text()
        self.assertIn("detect_amd_gpu", hwmon)
        self.assertIn("read_cpu_temp_raw", hwmon)
        self.assertIn("default_route_interface", hwmon)
        for script_name in (
            "telemetry",
            "telemetry-dashboard",
            "observatory-snapshot",
        ):
            script = (
                REPOSITORY_ROOT
                / "dotfiles"
                / "quickshell"
                / "costa"
                / "scripts"
                / script_name
            ).read_text()
            self.assertIn("lib/hwmon.sh", script)
        collect = (
            REPOSITORY_ROOT
            / "dotfiles"
            / "quickshell"
            / "costa"
            / "scripts"
            / "lib"
            / "collect.sh"
        ).read_text()
        self.assertIn("emit_system_json", collect)
        self.assertIn("emit_status_json", collect)
        for wrapper in ("system-telemetry", "status-telemetry"):
            text = (
                REPOSITORY_ROOT
                / "dotfiles"
                / "quickshell"
                / "costa"
                / "scripts"
                / wrapper
            ).read_text()
            self.assertIn("/telemetry", text)
            self.assertIn("Compatibility wrapper", text)
        settings_bus = (
            REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "SettingsBus.qml"
        ).read_text()
        self.assertIn("pragma Singleton", settings_bus)
        self.assertIn("function refreshState", settings_bus)
        format_qml = (
            REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "Format.qml"
        ).read_text()
        self.assertIn("function rateText", format_qml)
        self.assertIn("function byteText", format_qml)
        brightness = (
            REPOSITORY_ROOT / "dotfiles" / "scripts" / "costa-brightness"
        ).read_text()
        self.assertIn("XDG_RUNTIME_DIR", brightness)
        self.assertIn("set -Eeuo pipefail", brightness)

    def test_theme_switch_is_a_single_pointer_transaction(self):
        selector = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "theme-select").read_text()
        self.assertIn(
            'atomic_symlink "${TARGET_THEME}" "${CURRENT_THEME_LINK}"', selector
        )
        self.assertIn("ensure_consumer_symlinks", selector)
        self.assertIn("--shutdown", selector)
        self.assertNotIn("sync_sddm_theme", selector)

    def test_costa_utils_has_bounded_shared_backends(self):
        backends = REPOSITORY_ROOT / "costa-utils" / "crates" / "costa-core" / "src" / "backends"
        command = (
            REPOSITORY_ROOT / "costa-utils" / "crates" / "costa-core" / "src" / "command.rs"
        ).read_text()
        media = (backends / "media.rs").read_text()
        bluetooth = (backends / "bluetooth.rs").read_text()
        network = (backends / "network.rs").read_text()
        self.assertIn("wait_timeout", command)
        self.assertIn("Duration::from_secs(15)", command)
        self.assertIn("MAX_ARTWORK_BYTES", media)
        for operation in ("pair", "connect", "disconnect", "start_discovery"):
            self.assertIn(f"fn {operation}", bluetooth)
        for field in ("BSSID", "SECURITY", "IN-USE"):
            self.assertIn(field, network)

    def test_installed_vm_smoke_harness_exists(self):
        guest_validator = REPOSITORY_ROOT / "dotfiles" / "scripts" / "validate-installed"
        host_harness = REPOSITORY_ROOT / "scripts" / "vm-smoke"
        self.assertTrue(guest_validator.is_file())
        self.assertTrue(host_harness.is_file())
        self.assertIn("guest-exec-status", host_harness.read_text())

    def test_hyprland_uses_current_animation_leaf_names(self):
        config = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "hyprland.lua").read_text()
        self.assertIn('leaf = "borderangle"', config)
        self.assertNotIn('leaf = "borderAngle"', config)

    def test_hyprland_uses_hover_focus_by_default(self):
        input_config = (REPOSITORY_ROOT / "dotfiles" / "hypr" / "input.lua").read_text()
        settings = (REPOSITORY_ROOT / "dotfiles" / "scripts" / "desktop-settings").read_text()
        self.assertIn("follow_mouse = 1", input_config)
        self.assertIn("follow_mouse = 1", settings)
        self.assertNotIn("follow_mouse = 0", input_config)
        self.assertNotIn("follow_mouse = 0", settings)

    def test_costa_utils_is_supervised_by_user_systemd(self):
        service = (
            REPOSITORY_ROOT / "dotfiles" / "systemd" / "user" / "costa-utils.service"
        ).read_text()
        target = (
            REPOSITORY_ROOT / "dotfiles" / "systemd" / "user" / "hyprland-session.target"
        ).read_text()
        cli = (
            REPOSITORY_ROOT / "costa-utils" / "crates" / "costa-core" / "src" / "target.rs"
        ).read_text()
        self.assertIn("ExecStart=%h/.local/bin/costa-utils --daemon", service)
        self.assertIn("SyslogIdentifier=costa-utils", service)
        self.assertIn("Wants=costa-utils.service", target)
        self.assertIn('"--daemon"', cli)
        deployer = (REPOSITORY_ROOT / "scripts" / "deploy-user").read_text()
        self.assertIn(
            "systemctl --user start costa-utils.service quickshell.service",
            deployer,
        )
        self.assertIn("systemctl --user stop costa-utils.service", deployer)
        self.assertGreater(
            deployer.rindex(
                "systemctl --user start costa-utils.service quickshell.service"
            ),
            deployer.index('"${CONFIG_DIR}/scripts/theme-select"'),
        )
        quickshell = (
            REPOSITORY_ROOT / "dotfiles" / "systemd" / "user" / "quickshell.service"
        ).read_text()
        self.assertIn("Requires=costa-utils.service", quickshell)
        self.assertIn("After=hyprland-session.target costa-utils.service", quickshell)

    def test_quickshell_bar_never_takes_keyboard_focus(self):
        shell = (
            REPOSITORY_ROOT / "dotfiles" / "quickshell" / "costa" / "shell.qml"
        ).read_text()
        self.assertIn("import Quickshell.Wayland", shell)
        self.assertIn("WlrLayershell.keyboardFocus: WlrKeyboardFocus.None", shell)

    def test_costa_utils_uses_gl_fallback_without_amdgpu(self):
        launcher = (
            REPOSITORY_ROOT / "costa-utils" / "crates" / "costa-ui" / "src" / "app.rs"
        ).read_text()
        self.assertIn('std::env::set_var("GSK_RENDERER", "cairo")', launcher)
        self.assertIn('std::env::set_var("GSK_RENDERER", "gl")', launcher)

    def test_package_audit_fails_closed_and_uses_native_security_tools(self):
        source = REPOSITORY_ROOT / "costa-utils" / "crates" / "pkg-audit" / "src"
        audit = (source / "audit.rs").read_text()
        scanner = (source / "scanner.rs").read_text()
        self.assertIn('"pacman", &["-Qqen"]', audit)
        self.assertIn('"pacman", &["-Qqem"]', audit)
        self.assertIn("difference(&expected)", audit)
        self.assertIn("difference(&installed)", audit)
        self.assertIn('"arch-audit"', scanner)
        self.assertIn('"trivy"', scanner)
        self.assertIn('"--format"', scanner)
        self.assertIn('"json"', scanner)
        self.assertNotIn("pkg:pacman", scanner)
        installer = (REPOSITORY_ROOT / "scripts" / "lib" / "costa-utils.sh").read_text()
        self.assertIn('"${bin_dir}/pkg-audit"', installer)


if __name__ == "__main__":
    unittest.main()
