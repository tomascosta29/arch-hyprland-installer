//! CLI / argv0 target resolution — keep Hyprland binds stable.

use crate::Error;
use std::path::Path;

/// Overlay / action the running app should present.
///
/// Session chrome (power confirmation, audio/network toggles, control center)
/// lives in Quickshell. Costa Utils owns heavy interactive pickers and tools.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Target {
    Daemon,
    AppMenu,
    Runner,
    Blinker,
    BlinkerArea,
    BlinkerWindow,
    BlinkerManager,
    Clipper,
    BluetoothMenu,
    MonitorMenu,
    ThemeMenu,
    Keybindings,
    Shutdown,
}

impl Target {
    /// Canonical `--flag` form used by the Python original and desktop file.
    pub fn flag(self) -> &'static str {
        match self {
            Self::Daemon => "--daemon",
            Self::AppMenu => "--app-menu",
            Self::Runner => "--runner",
            Self::Blinker => "--blinker",
            Self::BlinkerArea => "--blinker-area",
            Self::BlinkerWindow => "--blinker-window",
            Self::BlinkerManager => "--blinker-manager",
            Self::Clipper => "--clipper",
            Self::BluetoothMenu => "--bluetooth-menu",
            Self::MonitorMenu => "--monitor-menu",
            Self::ThemeMenu => "--theme-menu",
            Self::Keybindings => "--keybindings",
            Self::Shutdown => "--shutdown",
        }
    }

    pub fn all() -> &'static [Target] {
        &[
            Self::Daemon,
            Self::AppMenu,
            Self::Runner,
            Self::Blinker,
            Self::BlinkerArea,
            Self::BlinkerWindow,
            Self::BlinkerManager,
            Self::Clipper,
            Self::BluetoothMenu,
            Self::MonitorMenu,
            Self::ThemeMenu,
            Self::Keybindings,
            Self::Shutdown,
        ]
    }

    /// Resolve `--app-menu`, `app-menu`, `appmenu`, etc.
    pub fn parse(value: &str) -> crate::Result<Self> {
        let key = value.trim();
        if key.is_empty() {
            return Err(Error::UnknownTarget(value.to_string()));
        }

        let normalized = key.to_ascii_lowercase();
        let matched = match normalized.as_str() {
            "--daemon" | "daemon" => Self::Daemon,
            "--app-menu" | "app-menu" | "appmenu" => Self::AppMenu,
            "--runner" | "runner" => Self::Runner,
            "--blinker" | "blinker" => Self::Blinker,
            "--blinker-area" | "blinker-area" | "blinker_area" => Self::BlinkerArea,
            "--blinker-window" | "blinker-window" | "blinker_window" => Self::BlinkerWindow,
            "--blinker-manager" | "blinker-manager" | "blinker_manager" => Self::BlinkerManager,
            "--clipper" | "clipper" => Self::Clipper,
            "--bluetooth-menu" | "bluetooth-menu" | "bluetooth_menu" | "bluetooth" => {
                Self::BluetoothMenu
            }
            "--monitor-menu" | "monitor-menu" | "monitor_menu" | "monitor" | "monitors" => {
                Self::MonitorMenu
            }
            "--theme-menu" | "theme-menu" | "theme_menu" | "theme" | "themes" => Self::ThemeMenu,
            "--keybindings" | "keybindings" | "keys" => Self::Keybindings,
            "--shutdown" | "shutdown" => Self::Shutdown,
            _ => return Err(Error::UnknownTarget(value.to_string())),
        };
        Ok(matched)
    }

    /// Infer from argv0 basename (symlink aliases like `clipper`).
    pub fn from_argv0(argv0: &str) -> Option<Self> {
        let name = Path::new(argv0)
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or(argv0);
        Self::parse(name).ok()
    }
}

pub const USAGE: &str = "Usage: costa-utils [--daemon | --app-menu | --runner | --blinker | --blinker-area | --blinker-window | --blinker-manager | --clipper | --bluetooth-menu | --monitor-menu | --theme-menu | --keybindings | --shutdown]";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CliMode {
    Help,
    Target(Target),
    None,
}

/// Parse `argv` the same way the Python entrypoint did.
pub fn parse_argv(argv: &[String]) -> crate::Result<CliMode> {
    if argv.len() > 1 {
        let raw = argv[1].as_str();
        if matches!(raw, "-h" | "--help") {
            return Ok(CliMode::Help);
        }
        return Ok(CliMode::Target(Target::parse(raw)?));
    }

    if let Some(inferred) = argv.first().and_then(|a| Target::from_argv0(a)) {
        return Ok(CliMode::Target(inferred));
    }

    Ok(CliMode::None)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_flags_and_aliases() {
        assert_eq!(
            Target::parse("--bluetooth-menu").unwrap(),
            Target::BluetoothMenu
        );
        assert_eq!(Target::parse("--daemon").unwrap(), Target::Daemon);
        assert_eq!(Target::parse("bluetooth").unwrap(), Target::BluetoothMenu);
        assert_eq!(Target::parse("appmenu").unwrap(), Target::AppMenu);
        assert_eq!(
            Target::parse("--blinker-window").unwrap(),
            Target::BlinkerWindow
        );
        assert!(Target::parse("--control-center").is_err());
        assert!(Target::parse("nope").is_err());
    }

    #[test]
    fn infers_from_argv0() {
        assert_eq!(
            Target::from_argv0("/usr/bin/clipper"),
            Some(Target::Clipper)
        );
    }
}
