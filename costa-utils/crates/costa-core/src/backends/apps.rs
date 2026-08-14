//! App launcher filtering, launch history, and runner history.

use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

pub const RECENT_APP_LIMIT: usize = 12;
pub const SEARCH_APP_LIMIT: usize = 50;

const HIDDEN_APP_IDS: &[&str] = &[
    "org.fcosta.costautils",
    "avahi-discover",
    "bssh",
    "bvnc",
    "qv4l2",
    "qvidcap",
    "htop",
    "nvim",
    "nvim-qt",
    "cmake-gui",
    "electron",
    "nm-connection-editor",
    "pavucontrol",
    "org.pulseaudio.pavucontrol",
    "blueman-manager",
    "blueman-adapters",
    "chromium",
    "chromium-browser",
    "org.chromium.chromium",
    "google-chrome",
    "com.google.chrome",
    "brave-browser",
    "org.brave.browser",
    "microsoft-edge",
    "opera",
    "vivaldi-stable",
    "librewolf",
    "org.gnome.software",
    "org.freedesktop.xwayland",
    "xdvi",
    "lstopo",
    "xgps",
    "xgpsspeed",
    "rofi",
    "rofi-theme-selector",
];

const HIDDEN_PREFIXES: &[&str] = &[
    "org.gnome.settings",
    "org.gnome.systemmonitor",
    "gnome-system-monitor",
    "qv4l2",
];

pub fn normalize_app_id(app_id: &str) -> String {
    app_id
        .trim()
        .strip_suffix(".desktop")
        .unwrap_or(app_id)
        .to_ascii_lowercase()
}

pub fn should_list_app_id(app_id: &str, categories: &str) -> bool {
    let id = normalize_app_id(app_id);
    if id.is_empty() {
        return false;
    }
    if HIDDEN_APP_IDS.contains(&id.as_str()) {
        return false;
    }
    if HIDDEN_PREFIXES.iter().any(|prefix| id.starts_with(prefix)) {
        return false;
    }
    let categories = categories
        .split(';')
        .map(|c| c.trim().to_ascii_lowercase())
        .filter(|c| !c.is_empty())
        .collect::<Vec<_>>();
    if categories.iter().any(|c| c == "webbrowser")
        && id != "firefox"
        && id != "org.mozilla.firefox"
    {
        return false;
    }
    true
}

pub fn history_path() -> PathBuf {
    let state = std::env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| dirs::home_dir().unwrap_or_default().join(".local/state"));
    state.join("costa-utils/runner_history.json")
}

fn app_launch_history_path() -> PathBuf {
    let state = std::env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| dirs::home_dir().unwrap_or_default().join(".local/state"));
    state.join("costa-utils/app_launch_history.json")
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
struct AppLaunchRecord {
    id: String,
    count: u32,
    last_launched: u64,
}

#[derive(Debug, Default, Serialize, Deserialize)]
struct AppLaunchHistory {
    entries: Vec<AppLaunchRecord>,
}

fn load_app_launch_history() -> AppLaunchHistory {
    let path = app_launch_history_path();
    let Ok(text) = fs::read_to_string(path) else {
        return AppLaunchHistory::default();
    };
    serde_json::from_str(&text).unwrap_or_default()
}

fn save_app_launch_history(history: &AppLaunchHistory) {
    let path = app_launch_history_path();
    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    let payload = serde_json::to_string(history).unwrap_or_else(|_| "{\"entries\":[]}".into());
    let _ = fs::write(&path, payload);
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(&path, fs::Permissions::from_mode(0o600));
    }
}

fn now_unix() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

pub fn remember_app_launch(app_id: &str) {
    let id = normalize_app_id(app_id);
    if id.is_empty() {
        return;
    }
    let mut history = load_app_launch_history();
    let now = now_unix();
    if let Some(record) = history.entries.iter_mut().find(|entry| entry.id == id) {
        record.count = record.count.saturating_add(1);
        record.last_launched = now;
        let updated = record.clone();
        history.entries.retain(|entry| entry.id != id);
        history.entries.insert(0, updated);
    } else {
        history.entries.insert(
            0,
            AppLaunchRecord {
                id,
                count: 1,
                last_launched: now,
            },
        );
    }
    history.entries.truncate(100);
    save_app_launch_history(&history);
}

pub fn recent_app_ids(limit: usize) -> Vec<String> {
    load_app_launch_history()
        .entries
        .into_iter()
        .take(limit)
        .map(|entry| entry.id)
        .collect()
}

#[derive(Debug, Clone)]
pub struct AppSearchItem {
    pub id: String,
    pub search_text: String,
}

pub fn filter_app_indices(
    items: &[AppSearchItem],
    query: &str,
    recent_ids: &[String],
) -> Vec<usize> {
    let lower = query.trim().to_ascii_lowercase();
    let recent_rank: HashMap<String, usize> = recent_ids
        .iter()
        .enumerate()
        .map(|(index, id)| (normalize_app_id(id), index))
        .collect();

    let mut idxs: Vec<usize> = if lower.is_empty() {
        if recent_ids.is_empty() {
            (0..items.len().min(RECENT_APP_LIMIT)).collect()
        } else {
            recent_ids
                .iter()
                .filter_map(|id| {
                    let normalized = normalize_app_id(id);
                    items
                        .iter()
                        .position(|item| normalize_app_id(&item.id) == normalized)
                })
                .take(RECENT_APP_LIMIT)
                .collect()
        }
    } else {
        items
            .iter()
            .enumerate()
            .filter(|(_, item)| item.search_text.contains(&lower))
            .map(|(index, _)| index)
            .collect()
    };

    idxs.sort_by_key(|&index| {
        let item = &items[index];
        let name = item
            .search_text
            .split_whitespace()
            .next()
            .unwrap_or("")
            .to_string();
        let recent = recent_rank
            .get(&normalize_app_id(&item.id))
            .copied()
            .unwrap_or(usize::MAX);
        let score = if lower.is_empty() {
            0
        } else if name == lower {
            0
        } else if name.starts_with(&lower) {
            1
        } else if name.contains(&format!(" {lower}")) {
            2
        } else if name.contains(&lower) {
            3
        } else {
            4
        };
        (score, recent, name)
    });

    let limit = if lower.is_empty() {
        RECENT_APP_LIMIT
    } else {
        SEARCH_APP_LIMIT
    };
    idxs.truncate(limit);
    idxs
}

pub fn load_runner_history() -> Vec<String> {
    let Ok(text) = fs::read_to_string(history_path()) else {
        return Vec::new();
    };
    match serde_json::from_str::<Value>(&text) {
        Ok(Value::Array(items)) => items
            .into_iter()
            .filter_map(|v| v.as_str().map(str::to_string))
            .collect(),
        _ => Vec::new(),
    }
}

pub fn save_runner_history(history: &[String]) {
    let path = history_path();
    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    let payload = serde_json::to_string(&history.iter().take(50).collect::<Vec<_>>())
        .unwrap_or_else(|_| "[]".into());
    let _ = fs::write(&path, payload);
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(&path, fs::Permissions::from_mode(0o600));
    }
}

pub fn clear_runner_history() {
    let path = history_path();
    let _ = fs::write(&path, "[]");
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(&path, fs::Permissions::from_mode(0o600));
    }
}

pub fn is_private_runner_command(cmd: &str) -> bool {
    cmd.starts_with(' ')
}

pub fn remember_runner_command(history: &mut Vec<String>, cmd: &str) {
    if is_private_runner_command(cmd) {
        return;
    }
    let cmd = cmd.trim();
    if cmd.is_empty() {
        return;
    }
    history.retain(|item| item != cmd);
    history.insert(0, cmd.to_string());
    save_runner_history(history);
}

pub fn evaluate_math(query: &str) -> Option<String> {
    if !query
        .chars()
        .all(|c| c.is_ascii_digit() || " +-*/().%".contains(c))
    {
        return None;
    }
    if !query.chars().any(|c| "+-*/%".contains(c)) || query.contains("**") {
        return None;
    }
    // Use python for safe-ish eval parity with the original tool.
    let output = std::process::Command::new("python3")
        .args([
            "-c",
            &format!(
                "import math\nprint(eval({query:?}, {{'__builtins__': None, 'math': math}}))"
            ),
        ])
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }
    let text = String::from_utf8_lossy(&output.stdout).trim().to_string();
    if text.is_empty() {
        None
    } else {
        Some(text)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::{Mutex, OnceLock};

    fn lock_state() -> std::sync::MutexGuard<'static, ()> {
        static LOCK: OnceLock<Mutex<()>> = OnceLock::new();
        LOCK.get_or_init(|| Mutex::new(()))
            .lock()
            .unwrap_or_else(|err| err.into_inner())
    }

    #[test]
    fn remembers_and_orders_recent_apps() {
        let _guard = lock_state();
        let path = app_launch_history_path();
        let _ = fs::remove_file(&path);
        remember_app_launch("firefox.desktop");
        remember_app_launch("kitty.desktop");
        remember_app_launch("firefox.desktop");
        let recent = recent_app_ids(5);
        assert_eq!(recent, vec!["firefox".to_string(), "kitty".to_string()]);
    }

    #[test]
    fn filters_apps_by_search_text_and_recent_order() {
        let items = vec![
            AppSearchItem {
                id: "firefox".into(),
                search_text: "firefox browser".into(),
            },
            AppSearchItem {
                id: "kitty".into(),
                search_text: "kitty terminal".into(),
            },
            AppSearchItem {
                id: "nautilus".into(),
                search_text: "files file manager".into(),
            },
        ];
        let recent = vec!["kitty".into(), "firefox".into()];
        let empty = filter_app_indices(&items, "", &recent);
        assert_eq!(empty, vec![1, 0]);
        let filtered = filter_app_indices(&items, "file", &recent);
        assert_eq!(filtered, vec![2]);
    }
}
