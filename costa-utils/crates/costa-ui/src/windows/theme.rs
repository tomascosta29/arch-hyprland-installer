use crate::focus_guard::FocusLossGuard;
use crate::popup::{install_popup_dismiss, present_popup};
use adw::prelude::*;
use gtk4::gdk;
use gtk4::glib;
use std::cell::RefCell;
use std::fs;
use std::path::PathBuf;
use std::rc::Rc;
use tracing::info;

pub struct ThemeWindow {
    window: adw::ApplicationWindow,
    focus_guard: Rc<RefCell<FocusLossGuard>>,
}

impl ThemeWindow {
    pub fn new(app: &adw::Application) -> Self {
        let window = adw::ApplicationWindow::builder()
            .application(app)
            .title("Desktop Theme")
            .default_width(520)
            .default_height(420)
            .resizable(false)
            .build();
        crate::theme::style_window(&window);

        let focus_guard = Rc::new(RefCell::new(FocusLossGuard::new()));

        let main_box = gtk4::Box::new(gtk4::Orientation::Vertical, 16);
        main_box.set_margin_top(16);
        main_box.set_margin_bottom(20);
        main_box.set_margin_start(20);
        main_box.set_margin_end(20);
        window.set_content(Some(&main_box));

        let header = crate::theme::header("Desktop Theme", "Select an installed theme pack");
        main_box.append(&header);

        let scroll = gtk4::ScrolledWindow::builder()
            .vexpand(true)
            .hscrollbar_policy(gtk4::PolicyType::Never)
            .min_content_height(260)
            .build();
        main_box.append(&scroll);

        let content_box = gtk4::Box::new(gtk4::Orientation::Vertical, 12);
        scroll.set_child(Some(&content_box));

        let current = detect_current_theme();
        let themes = list_theme_names();

        if themes.is_empty() {
            let empty = gtk4::Label::new(Some("No theme packs found under ~/.config/themes"));
            empty.add_css_class("dim-label");
            empty.set_halign(gtk4::Align::Center);
            content_box.append(&empty);
        }

        for theme_name in themes {
            let is_active = current.as_deref() == Some(theme_name.as_str());

            let card = gtk4::Button::new();
            card.add_css_class("card-box");
            card.add_css_class("toggle-card");
            if is_active {
                card.add_css_class("toggle-card-active");
            }

            let row = gtk4::Box::new(gtk4::Orientation::Horizontal, 16);
            row.set_valign(gtk4::Align::Center);

            let icon = gtk4::Image::from_icon_name("preferences-desktop-theme-symbolic");
            icon.set_pixel_size(28);
            icon.add_css_class("toggle-icon");
            row.append(&icon);

            let text_box = gtk4::Box::new(gtk4::Orientation::Vertical, 2);
            text_box.set_hexpand(true);

            let title_lbl = gtk4::Label::new(Some(&theme_name));
            title_lbl.add_css_class("toggle-title");
            title_lbl.set_halign(gtk4::Align::Start);

            let desc = theme_description(&theme_name);
            let desc_lbl = gtk4::Label::new(Some(&desc));
            desc_lbl.add_css_class("toggle-subtitle");
            desc_lbl.set_halign(gtk4::Align::Start);

            text_box.append(&title_lbl);
            text_box.append(&desc_lbl);
            row.append(&text_box);

            if is_active {
                let badge = gtk4::Label::new(Some("Active"));
                badge.add_css_class("preview-info-pill");
                row.append(&badge);
            }

            card.set_child(Some(&row));

            let window_weak = window.downgrade();
            let theme_id = theme_name.clone();

            card.connect_clicked(move |_| {
                if let Some(win) = window_weak.upgrade() {
                    win.set_visible(false);
                }
                info!(theme = %theme_id, "applying desktop theme");
                let script_path = dirs_home_script("theme-select");
                let _ = costa_core::command::spawn(&[script_path.as_str(), theme_id.as_str()]);
            });

            content_box.append(&card);
        }

        let hint = gtk4::Label::new(Some("Press Esc to cancel"));
        hint.add_css_class("dim-label");
        hint.set_halign(gtk4::Align::Center);
        main_box.append(&hint);

        let key = gtk4::EventControllerKey::new();
        key.set_propagation_phase(gtk4::PropagationPhase::Capture);
        let window_weak = window.downgrade();
        key.connect_key_pressed(move |_, keyval, _, _| {
            if keyval == gdk::Key::Escape {
                if let Some(win) = window_weak.upgrade() {
                    win.set_visible(false);
                }
                return glib::Propagation::Stop;
            }
            glib::Propagation::Proceed
        });
        window.add_controller(key);

        install_popup_dismiss(&window, focus_guard.clone());

        Self {
            window,
            focus_guard,
        }
    }

    pub fn present(&self) {
        present_popup(&self.window, &self.focus_guard);
    }
}

fn themes_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_CONFIG_HOME") {
        return PathBuf::from(xdg).join("themes");
    }
    if let Ok(home) = std::env::var("HOME") {
        return PathBuf::from(home).join(".config/themes");
    }
    PathBuf::from("themes")
}

fn list_theme_names() -> Vec<String> {
    let mut names = Vec::new();
    let Ok(entries) = fs::read_dir(themes_dir()) else {
        return names;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if !path.is_dir() {
            continue;
        }
        if let Some(name) = path.file_name().and_then(|s| s.to_str()) {
            if name
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '_' | '-'))
            {
                names.push(name.to_string());
            }
        }
    }
    names.sort();
    names
}

fn detect_current_theme() -> Option<String> {
    let home = std::env::var("HOME").ok()?;
    let config = std::env::var("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(home).join(".config"));
    let name_file = config.join("costa/current-theme.name");
    fs::read_to_string(name_file)
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
}

fn theme_description(name: &str) -> String {
    match name {
        "fcosta" => "Default Costa palette (Nordfox-based)".into(),
        "catppuccin-macchiato" => "Catppuccin Macchiato".into(),
        "tokyo-night" => "Tokyo Night".into(),
        _ => format!("Theme pack '{name}'"),
    }
}

fn dirs_home_script(script_name: &str) -> String {
    if let Ok(home) = std::env::var("HOME") {
        let path = PathBuf::from(home).join(format!(".config/scripts/{script_name}"));
        if path.exists() {
            return path.to_string_lossy().to_string();
        }
    }
    script_name.to_string()
}
