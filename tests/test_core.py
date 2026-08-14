"""Installer-focused unit tests for the costa-utils CLI contract."""

from __future__ import annotations

import re
import unittest
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
COSTA_UTILS_ROOT = REPOSITORY_ROOT / "costa-utils"

KNOWN_TARGETS = {
    "--daemon",
    "--app-menu",
    "--runner",
    "--blinker",
    "--blinker-area",
    "--blinker-window",
    "--blinker-manager",
    "--clipper",
    "--bluetooth-menu",
    "--monitor-menu",
    "--theme-menu",
    "--keybindings",
    "--shutdown",
}

RETIRED_QUICKSHELL_OWNED = {
    "--power-menu",
    "--network-menu",
    "--volume-menu",
    "--control-center",
}

ALIASES = {
    "app-menu": "--app-menu",
    "appmenu": "--app-menu",
    "runner": "--runner",
    "blinker": "--blinker",
    "blinker-area": "--blinker-area",
    "blinker-manager": "--blinker-manager",
    "clipper": "--clipper",
    "bluetooth-menu": "--bluetooth-menu",
    "bluetooth": "--bluetooth-menu",
    "monitor-menu": "--monitor-menu",
    "monitor": "--monitor-menu",
    "theme-menu": "--theme-menu",
    "theme": "--theme-menu",
    "keybindings": "--keybindings",
    "keys": "--keybindings",
    "shutdown": "--shutdown",
    "daemon": "--daemon",
}


def resolve_target(raw: str | None) -> str | None:
    if raw is None:
        return None
    value = raw.strip().lower().replace("_", "-")
    if not value:
        return None
    if value in KNOWN_TARGETS:
        return value
    if value.startswith("--"):
        return value if value in KNOWN_TARGETS else None
    return ALIASES.get(value)


def infer_target_from_argv0(argv0: str) -> str | None:
    return ALIASES.get(Path(argv0).name.lower().replace("_", "-"))


class DispatchTests(unittest.TestCase):
    def test_named_and_flag_targets_resolve(self):
        self.assertEqual(resolve_target("--clipper"), "--clipper")
        self.assertEqual(resolve_target("bluetooth"), "--bluetooth-menu")
        self.assertEqual(resolve_target("blinker-area"), "--blinker-area")
        self.assertEqual(resolve_target("shutdown"), "--shutdown")

    def test_quickshell_owned_targets_are_retired(self):
        for flag in RETIRED_QUICKSHELL_OWNED:
            self.assertIsNone(resolve_target(flag), flag)
            self.assertIsNone(resolve_target(flag.lstrip("-")), flag)

    def test_unknown_target_is_rejected(self):
        self.assertIsNone(resolve_target("not-a-real-tool"))

    def test_target_can_be_inferred_from_symlink_name(self):
        self.assertEqual(
            infer_target_from_argv0("/home/test/.local/bin/blinker-manager"),
            "--blinker-manager",
        )


class CostaUtilsTreeTests(unittest.TestCase):
    def test_rust_workspace_is_present(self):
        self.assertTrue((COSTA_UTILS_ROOT / "Cargo.toml").is_file())
        self.assertTrue((COSTA_UTILS_ROOT / "crates" / "costa-bin").is_dir())
        self.assertTrue((COSTA_UTILS_ROOT / "crates" / "costa-core").is_dir())
        self.assertTrue((COSTA_UTILS_ROOT / "crates" / "costa-ui").is_dir())

    def test_desktop_assets_exist(self):
        self.assertTrue(
            (
                COSTA_UTILS_ROOT / "assets" / "applications" / "org.fcosta.CostaUtils.desktop"
            ).is_file()
        )
        self.assertTrue((COSTA_UTILS_ROOT / "assets" / "icons" / "costa_utils.svg").is_file())

    def test_cli_surface_documents_known_flags(self):
        target_rs = (COSTA_UTILS_ROOT / "crates" / "costa-core" / "src" / "target.rs").read_text()
        usage_match = re.search(r'pub const USAGE: &str = "([^"]+)"', target_rs)
        self.assertIsNotNone(usage_match)
        usage = usage_match.group(1)
        for flag in sorted(KNOWN_TARGETS):
            self.assertIn(flag, usage, f"missing CLI flag {flag} in USAGE")
        for flag in sorted(RETIRED_QUICKSHELL_OWNED):
            self.assertNotIn(flag, usage, f"retired CLI flag still in USAGE: {flag}")
            # Match arm / string literal form for the retired flag.
            self.assertNotIn(
                f'=> "{flag}"',
                target_rs,
                f"retired CLI flag still dispatched: {flag}",
            )


if __name__ == "__main__":
    unittest.main()
