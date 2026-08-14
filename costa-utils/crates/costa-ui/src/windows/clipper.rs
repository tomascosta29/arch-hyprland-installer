use crate::artwork;
use crate::focus_guard::FocusLossGuard;
use crate::popup::{install_popup_dismiss, present_popup};
use crate::task::spawn_result;
use adw::prelude::*;
use costa_core::backends::cliphist::{
    fuzzy_match, looks_like_existing_path, ClipBackend, ClipEntry,
};
use costa_core::command;
use gtk4::{gdk, glib};
use std::cell::{Cell, RefCell};
use std::collections::{HashMap, HashSet};
use std::path::PathBuf;
use std::rc::Rc;
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Clone, Copy, PartialEq, Eq)]
enum Filter {
    All,
    Text,
    Images,
    Pinned,
}

struct Inner {
    backend: ClipBackend,
    list: gtk4::ListBox,
    search: gtk4::SearchEntry,
    toast: adw::ToastOverlay,
    entries: RefCell<Vec<ClipEntry>>,
    pins: RefCell<HashSet<String>>,
    seen_times: RefCell<HashMap<String, u64>>,
    filter: Cell<Filter>,
    selected_id: RefCell<Option<String>>,
    preview_stack: gtk4::Stack,
    preview_text: gtk4::TextView,
    preview_image: gtk4::Picture,
    info_label: gtk4::Label,
    result_count: gtk4::Label,
    edit_btn: gtk4::ToggleButton,
    json_btn: gtk4::Button,
    open_path_btn: gtk4::Button,
    copy_icon: gtk4::Image,
    copy_label: gtk4::Label,
    window: adw::ApplicationWindow,
}

pub struct ClipperWindow {
    window: adw::ApplicationWindow,
    focus_guard: Rc<RefCell<FocusLossGuard>>,
    inner: Rc<Inner>,
}

impl ClipperWindow {
    pub fn new(app: &adw::Application) -> Self {
        let window = adw::ApplicationWindow::builder()
            .application(app)
            .title("Clipper")
            .default_width(980)
            .default_height(620)
            .build();
        crate::theme::style_window(&window);

        let toast = adw::ToastOverlay::new();
        window.set_content(Some(&toast));
        let root = gtk4::Box::new(gtk4::Orientation::Vertical, 0);
        toast.set_child(Some(&root));

        let header = crate::theme::header(
            "Clipboard",
            "Enter copies · Del removes · Ctrl+P pins · Esc closes",
        );

        let edit_btn = gtk4::ToggleButton::new();
        edit_btn.set_icon_name("document-edit-symbolic");
        edit_btn.set_tooltip_text(Some("Edit text (Ctrl+E)"));
        edit_btn.add_css_class("clip-header-action");
        let json_btn = gtk4::Button::from_icon_name("text-x-script-symbolic");
        json_btn.set_tooltip_text(Some("Pretty-print JSON"));
        json_btn.set_visible(false);
        json_btn.add_css_class("clip-header-action");
        let open_path_btn = gtk4::Button::from_icon_name("folder-open-symbolic");
        open_path_btn.set_tooltip_text(Some("Open path"));
        open_path_btn.set_visible(false);
        open_path_btn.add_css_class("clip-header-action");
        let wipe = gtk4::Button::from_icon_name("edit-clear-all-symbolic");
        wipe.set_tooltip_text(Some("Clear all unpinned clipboard history"));
        wipe.add_css_class("clip-clear-action");
        header.pack_end(&wipe);
        header.pack_end(&open_path_btn);
        header.pack_end(&json_btn);
        header.pack_end(&edit_btn);
        root.append(&header);

        let split = adw::NavigationSplitView::new();
        split.set_vexpand(true);
        split.set_min_sidebar_width(330.0);
        split.set_max_sidebar_width(440.0);
        root.append(&split);

        let list = gtk4::ListBox::new();
        list.add_css_class("clip-list");
        list.set_selection_mode(gtk4::SelectionMode::Single);
        list.set_activate_on_single_click(false);
        list.set_hexpand(true);
        let scrolled = gtk4::ScrolledWindow::new();
        scrolled.add_css_class("clip-scrolled");
        scrolled.set_policy(gtk4::PolicyType::Never, gtk4::PolicyType::Automatic);
        scrolled.set_vexpand(true);
        scrolled.set_hexpand(true);
        scrolled.set_child(Some(&list));

        let toolbar = gtk4::Box::new(gtk4::Orientation::Vertical, 8);
        toolbar.add_css_class("clip-toolbar");
        toolbar.set_margin_start(12);
        toolbar.set_margin_end(12);
        toolbar.set_margin_top(10);
        toolbar.set_margin_bottom(8);

        let filters = gtk4::Box::new(gtk4::Orientation::Horizontal, 0);
        filters.add_css_class("linked");
        let all = gtk4::ToggleButton::with_label("All");
        all.set_active(true);
        let text = gtk4::ToggleButton::with_label("Text");
        text.set_group(Some(&all));
        let images = gtk4::ToggleButton::with_label("Images");
        images.set_group(Some(&all));
        let pinned = gtk4::ToggleButton::with_label("Pinned");
        pinned.set_group(Some(&all));
        filters.append(&all);
        filters.append(&text);
        filters.append(&images);
        filters.append(&pinned);
        toolbar.append(&filters);

        let search = gtk4::SearchEntry::new();
        search.set_placeholder_text(Some("Search clipboard..."));
        search.set_hexpand(true);
        search.add_css_class("clip-search");
        search.add_css_class("costa-search");
        toolbar.append(&search);

        let result_count = gtk4::Label::new(None);
        result_count.add_css_class("clip-result-count");
        result_count.set_halign(gtk4::Align::Start);
        toolbar.append(&result_count);

        let sidebar = gtk4::Box::new(gtk4::Orientation::Vertical, 0);
        sidebar.add_css_class("clip-sidebar");
        sidebar.set_vexpand(true);
        sidebar.set_hexpand(true);
        sidebar.append(&toolbar);
        sidebar.append(&scrolled);
        let sidebar_page = adw::NavigationPage::new(&sidebar, "History");
        split.set_sidebar(Some(&sidebar_page));

        let preview_stack = gtk4::Stack::new();
        preview_stack.set_transition_type(gtk4::StackTransitionType::Crossfade);
        preview_stack.set_vexpand(true);
        let preview_text = gtk4::TextView::new();
        preview_text.set_monospace(true);
        preview_text.set_wrap_mode(gtk4::WrapMode::WordChar);
        preview_text.set_editable(false);
        preview_text.add_css_class("preview-text");
        let text_scroll = gtk4::ScrolledWindow::new();
        text_scroll.set_child(Some(&preview_text));
        preview_stack.add_named(&text_scroll, Some("text"));

        let preview_image = gtk4::Picture::new();
        preview_image.set_can_shrink(true);
        preview_image.set_content_fit(gtk4::ContentFit::Contain);
        let img_scroll = gtk4::ScrolledWindow::new();
        img_scroll.set_child(Some(&preview_image));
        preview_stack.add_named(&img_scroll, Some("image"));

        let empty = adw::StatusPage::builder()
            .title("No selection")
            .description("Choose an item to preview · Enter copies · Esc closes")
            .icon_name("edit-copy-symbolic")
            .build();
        preview_stack.add_named(&empty, Some("empty"));
        preview_stack.set_visible_child_name("empty");

        let info_label = gtk4::Label::new(None);
        info_label.add_css_class("preview-info");
        info_label.set_halign(gtk4::Align::End);

        let preview_card = gtk4::Box::new(gtk4::Orientation::Vertical, 0);
        preview_card.add_css_class("clip-preview-card");
        preview_card.set_vexpand(true);
        preview_card.set_margin_top(8);
        preview_card.set_margin_bottom(8);
        preview_card.set_margin_start(8);
        preview_card.set_margin_end(8);
        preview_card.append(&preview_stack);

        let meta_bar = gtk4::Box::new(gtk4::Orientation::Horizontal, 0);
        meta_bar.add_css_class("clip-meta-bar");
        info_label.set_hexpand(true);
        meta_bar.append(&info_label);
        preview_card.append(&meta_bar);

        let actions = gtk4::Box::new(gtk4::Orientation::Horizontal, 8);
        actions.add_css_class("clip-actions");
        let action_spacer = gtk4::Box::new(gtk4::Orientation::Horizontal, 0);
        action_spacer.set_hexpand(true);
        actions.append(&action_spacer);

        let normal_actions = gtk4::Box::new(gtk4::Orientation::Horizontal, 8);
        let (copy_btn, copy_icon, copy_label) =
            labeled_button_with_parts("edit-copy-symbolic", "Copy");
        copy_btn.add_css_class("suggested-action");
        copy_btn.set_tooltip_text(Some("Copy selected item (Enter)"));
        let action_pin_btn = labeled_button("user-bookmarks-symbolic", "Pin");
        action_pin_btn.set_tooltip_text(Some("Pin or unpin selected item (P)"));
        let delete_btn = gtk4::Button::from_icon_name("user-trash-symbolic");
        delete_btn.add_css_class("destructive-action");
        delete_btn.set_tooltip_text(Some("Delete selected item (Delete)"));
        normal_actions.append(&copy_btn);
        normal_actions.append(&action_pin_btn);
        normal_actions.append(&delete_btn);
        actions.append(&normal_actions);

        let edit_actions = gtk4::Box::new(gtk4::Orientation::Horizontal, 8);
        edit_actions.set_visible(false);
        let cancel_btn = gtk4::Button::with_label("Cancel");
        cancel_btn.set_tooltip_text(Some("Discard edits (Esc)"));
        let save_btn = labeled_button("document-save-symbolic", "Save copy");
        save_btn.add_css_class("suggested-action");
        save_btn.set_tooltip_text(Some(
            "Save edited text as a new clipboard item (Ctrl+Enter)",
        ));
        edit_actions.append(&cancel_btn);
        edit_actions.append(&save_btn);
        actions.append(&edit_actions);
        preview_card.append(&actions);

        let content_page = adw::NavigationPage::new(&preview_card, "Preview");
        split.set_content(Some(&content_page));

        let backend = ClipBackend::new();
        let pins = backend.load_pins();
        let inner = Rc::new(Inner {
            backend,
            list: list.clone(),
            search: search.clone(),
            toast: toast.clone(),
            entries: RefCell::new(Vec::new()),
            pins: RefCell::new(pins),
            seen_times: RefCell::new(HashMap::new()),
            filter: Cell::new(Filter::All),
            selected_id: RefCell::new(None),
            preview_stack,
            preview_text: preview_text.clone(),
            preview_image,
            info_label,
            result_count,
            edit_btn: edit_btn.clone(),
            json_btn: json_btn.clone(),
            open_path_btn: open_path_btn.clone(),
            copy_icon,
            copy_label,
            window: window.clone(),
        });

        {
            let inner = inner.clone();
            search.connect_search_changed(move |_| apply_filter(&inner));
        }
        {
            let inner = inner.clone();
            all.connect_toggled(move |btn| {
                if btn.is_active() {
                    inner.filter.set(Filter::All);
                    apply_filter(&inner);
                }
            });
        }
        {
            let inner = inner.clone();
            text.connect_toggled(move |btn| {
                if btn.is_active() {
                    inner.filter.set(Filter::Text);
                    apply_filter(&inner);
                }
            });
        }
        {
            let inner = inner.clone();
            images.connect_toggled(move |btn| {
                if btn.is_active() {
                    inner.filter.set(Filter::Images);
                    apply_filter(&inner);
                }
            });
        }
        {
            let inner = inner.clone();
            pinned.connect_toggled(move |btn| {
                if btn.is_active() {
                    inner.filter.set(Filter::Pinned);
                    apply_filter(&inner);
                }
            });
        }
        {
            let inner = inner.clone();
            list.connect_row_selected(move |_, row| {
                let Some(row) = row else {
                    *inner.selected_id.borrow_mut() = None;
                    clear_preview(&inner);
                    return;
                };
                let index = row.index() as usize;
                if let Some(entry) = visible_entries(&inner).get(index).cloned() {
                    *inner.selected_id.borrow_mut() = Some(entry.id.clone());
                    inner.edit_btn.set_active(false);
                    load_preview(&inner, entry);
                }
            });
        }
        {
            let inner = inner.clone();
            list.connect_row_activated(move |_, _| copy_selected(&inner, false));
        }
        {
            let inner = inner.clone();
            let normal_actions = normal_actions.clone();
            let edit_actions = edit_actions.clone();
            edit_btn.connect_toggled(move |btn| {
                let editable = btn.is_active();
                inner.preview_text.set_editable(editable);
                normal_actions.set_visible(!editable);
                edit_actions.set_visible(editable);
                if editable {
                    inner.preview_text.add_css_class("editable");
                    inner.preview_text.grab_focus();
                } else {
                    inner.preview_text.remove_css_class("editable");
                    restore_selected_preview(&inner);
                }
            });
        }
        {
            let inner = inner.clone();
            json_btn.connect_clicked(move |_| {
                let buffer = inner.preview_text.buffer();
                let (start, end) = buffer.bounds();
                let text = buffer.text(&start, &end, true).to_string();
                if let Ok(value) = serde_json::from_str::<serde_json::Value>(&text) {
                    if let Ok(pretty) = serde_json::to_string_pretty(&value) {
                        buffer.set_text(&pretty);
                    }
                }
            });
        }
        {
            let inner = inner.clone();
            open_path_btn.connect_clicked(move |_| {
                let buffer = inner.preview_text.buffer();
                let (start, end) = buffer.bounds();
                let text = buffer.text(&start, &end, true).to_string();
                let path = expand_path(text.trim());
                let open = if path.is_file() {
                    path.parent().map(PathBuf::from).unwrap_or(path)
                } else {
                    path
                };
                let _ = command::spawn(&["xdg-open", open.to_str().unwrap_or(".")]);
            });
        }
        {
            let inner = inner.clone();
            copy_btn.connect_clicked(move |_| copy_selected(&inner, false));
        }
        {
            let inner = inner.clone();
            action_pin_btn.connect_clicked(move |_| toggle_pin(&inner));
        }
        {
            let inner = inner.clone();
            delete_btn.connect_clicked(move |_| delete_selected(&inner));
        }
        {
            let inner = inner.clone();
            cancel_btn.connect_clicked(move |_| inner.edit_btn.set_active(false));
        }
        {
            let inner = inner.clone();
            save_btn.connect_clicked(move |_| save_edited_text(&inner));
        }
        {
            let inner = inner.clone();
            wipe.connect_clicked(move |_| {
                let backend = inner.backend.clone();
                let pins = inner.pins.borrow().clone();
                let inner = inner.clone();
                spawn_result(
                    move || backend.wipe_preserving_pins(&pins),
                    {
                        let inner = inner.clone();
                        move |_| reload(&inner)
                    },
                    {
                        let inner = inner.clone();
                        move |err| {
                            inner
                                .toast
                                .add_toast(adw::Toast::new(&format!("Wipe failed: {err}")));
                        }
                    },
                );
            });
        }

        let key = gtk4::EventControllerKey::new();
        {
            let inner = inner.clone();
            key.connect_key_pressed(move |_, keyval, _, state| {
                if keyval == gdk::Key::Escape {
                    if inner.edit_btn.is_active() {
                        inner.edit_btn.set_active(false);
                        return glib::Propagation::Stop;
                    }
                    if !inner.search.text().is_empty() {
                        inner.search.set_text("");
                        return glib::Propagation::Stop;
                    }
                    inner.window.set_visible(false);
                    return glib::Propagation::Stop;
                }
                if inner.edit_btn.is_active()
                    && (keyval == gdk::Key::Return || keyval == gdk::Key::KP_Enter)
                    && state.contains(gdk::ModifierType::CONTROL_MASK)
                {
                    save_edited_text(&inner);
                    return glib::Propagation::Stop;
                }
                if !inner.edit_btn.is_active()
                    && (keyval == gdk::Key::Up || keyval == gdk::Key::Down)
                {
                    move_selection(&inner.list, if keyval == gdk::Key::Up { -1 } else { 1 });
                    return glib::Propagation::Stop;
                }
                if keyval == gdk::Key::Delete || keyval == gdk::Key::KP_Delete {
                    if !inner.search.has_focus() {
                        delete_selected(&inner);
                        return glib::Propagation::Stop;
                    }
                    return glib::Propagation::Proceed;
                }
                if keyval == gdk::Key::slash && !inner.edit_btn.is_active() {
                    inner.search.grab_focus();
                    return glib::Propagation::Stop;
                }
                if (keyval == gdk::Key::p || keyval == gdk::Key::P)
                    && !inner.search.has_focus()
                    && !inner.edit_btn.is_active()
                    && !state.contains(gdk::ModifierType::CONTROL_MASK)
                {
                    toggle_pin(&inner);
                    return glib::Propagation::Stop;
                }
                if (keyval == gdk::Key::Return || keyval == gdk::Key::KP_Enter)
                    && !inner.edit_btn.is_active()
                {
                    copy_selected(&inner, false);
                    return glib::Propagation::Stop;
                }
                if state.contains(gdk::ModifierType::CONTROL_MASK) {
                    if keyval == gdk::Key::p || keyval == gdk::Key::P {
                        toggle_pin(&inner);
                        return glib::Propagation::Stop;
                    }
                    if keyval == gdk::Key::e || keyval == gdk::Key::E {
                        inner.edit_btn.set_active(!inner.edit_btn.is_active());
                        return glib::Propagation::Stop;
                    }
                    if keyval == gdk::Key::f || keyval == gdk::Key::F {
                        inner.search.grab_focus();
                        return glib::Propagation::Stop;
                    }
                }
                glib::Propagation::Proceed
            });
        }
        window.add_controller(key);

        let focus_guard = Rc::new(RefCell::new(FocusLossGuard::new()));
        install_popup_dismiss(&window, focus_guard.clone());

        Self {
            window,
            focus_guard,
            inner,
        }
    }

    pub fn present(&self) {
        present_popup(&self.window, &self.focus_guard);
        self.inner.search.set_text("");
        reload(&self.inner);
        self.inner.search.grab_focus();
    }
}

fn labeled_button(icon_name: &str, label: &str) -> gtk4::Button {
    labeled_button_with_parts(icon_name, label).0
}

fn labeled_button_with_parts(
    icon_name: &str,
    label_text: &str,
) -> (gtk4::Button, gtk4::Image, gtk4::Label) {
    let content = gtk4::Box::new(gtk4::Orientation::Horizontal, 6);
    let icon = gtk4::Image::from_icon_name(icon_name);
    let label = gtk4::Label::new(Some(label_text));
    content.append(&icon);
    content.append(&label);
    let button = gtk4::Button::new();
    button.set_child(Some(&content));
    (button, icon, label)
}

fn move_selection(list: &gtk4::ListBox, delta: i32) {
    let current = list.selected_row().map(|row| row.index()).unwrap_or(-1);
    let count = (0..)
        .take_while(|index| list.row_at_index(*index).is_some())
        .count() as i32;
    if count == 0 {
        return;
    }
    let next = if current < 0 {
        0
    } else {
        (current + delta).clamp(0, count - 1)
    };
    if let Some(row) = list.row_at_index(next) {
        list.select_row(Some(&row));
        row.grab_focus();
    }
}

fn expand_path(raw: &str) -> PathBuf {
    if let Some(rest) = raw.strip_prefix("~/") {
        PathBuf::from(std::env::var_os("HOME").unwrap_or_else(|| "/".into())).join(rest)
    } else if raw == "~" {
        PathBuf::from(std::env::var_os("HOME").unwrap_or_else(|| "/".into()))
    } else {
        PathBuf::from(raw)
    }
}

fn restore_selected_preview(inner: &Rc<Inner>) {
    let Some(id) = inner.selected_id.borrow().clone() else {
        return;
    };
    let entry = inner
        .entries
        .borrow()
        .iter()
        .find(|entry| entry.id == id)
        .cloned();
    if let Some(entry) = entry {
        load_preview(inner, entry);
    }
}

fn save_edited_text(inner: &Rc<Inner>) {
    if !inner.edit_btn.is_active() {
        return;
    }
    let buffer = inner.preview_text.buffer();
    let (start, end) = buffer.bounds();
    let text = buffer.text(&start, &end, true).to_string();
    let backend = inner.backend.clone();
    let inner_ok = inner.clone();
    let inner_err = inner.clone();
    spawn_result(
        move || backend.copy_text(&text),
        move |_| {
            inner_ok.edit_btn.set_active(false);
            inner_ok
                .toast
                .add_toast(adw::Toast::new("Saved as a new clipboard item"));
            let inner_reload = inner_ok.clone();
            glib::timeout_add_local_once(std::time::Duration::from_millis(150), move || {
                reload(&inner_reload);
            });
        },
        move |err| {
            inner_err
                .toast
                .add_toast(adw::Toast::new(&format!("Save failed: {err}")));
        },
    );
}

fn reload(inner: &Rc<Inner>) {
    let backend = inner.backend.clone();
    let pins = backend.load_pins();
    *inner.pins.borrow_mut() = pins;
    let inner_ok = inner.clone();
    let inner_err = inner.clone();
    spawn_result(
        move || {
            let entries = backend.list()?;
            let seen_times = backend.reconcile_seen_times(&entries);
            Ok((entries, seen_times))
        },
        move |(entries, seen_times)| {
            *inner_ok.entries.borrow_mut() = entries;
            *inner_ok.seen_times.borrow_mut() = seen_times;
            apply_filter(&inner_ok);
        },
        move |err| {
            inner_err
                .toast
                .add_toast(adw::Toast::new(&format!("Clipboard unavailable: {err}")));
        },
    );
}

fn visible_entries(inner: &Inner) -> Vec<ClipEntry> {
    let query = inner.search.text().to_string();
    let filter = inner.filter.get();
    let pins = inner.pins.borrow();
    let mut entries: Vec<_> = inner
        .entries
        .borrow()
        .iter()
        .filter(|entry| match filter {
            Filter::All => true,
            Filter::Text => !entry.is_image,
            Filter::Images => entry.is_image,
            Filter::Pinned => pins.contains(&entry.id),
        })
        .filter(|entry| fuzzy_match(&query, &entry.preview))
        .cloned()
        .collect();
    entries.sort_by_key(|entry| !pins.contains(&entry.id));
    entries
}

fn apply_filter(inner: &Inner) {
    while let Some(row) = inner.list.row_at_index(0) {
        inner.list.remove(&row);
    }
    let pins = inner.pins.borrow().clone();
    let selected = inner.selected_id.borrow().clone();
    let visible = visible_entries(inner);
    inner.result_count.set_text(&match visible.len() {
        0 => "No items".to_string(),
        1 => "1 item".to_string(),
        count => format!("{count} items"),
    });
    let show_groups = visible.len() > 10;
    let seen_times = inner.seen_times.borrow();
    let mut previous_group = None;
    let mut select_index = None;
    for (i, entry) in visible.into_iter().enumerate() {
        let seen_at = seen_times.get(&entry.id).copied().unwrap_or_default();
        let row = gtk4::ListBoxRow::new();
        row.add_css_class("clip-row");
        let action = adw::ActionRow::builder()
            .title(&clip_entry_title(&entry))
            .subtitle(&clip_entry_subtitle(&entry, seen_at))
            .build();
        action.set_hexpand(true);

        let thumb = gtk4::Image::from_icon_name(clip_entry_icon(&entry.preview, entry.is_image));
        thumb.set_pixel_size(if entry.is_image { 48 } else { 24 });
        thumb.add_css_class("clip-type-icon");
        action.add_prefix(&thumb);

        if entry.is_image {
            let backend = inner.backend.clone();
            let id = entry.id.clone();
            let thumb_c = thumb.clone();
            spawn_result(
                move || backend.decode(&id),
                move |bytes| {
                    if let Some(texture) = artwork::texture_from_bytes(&bytes, 48) {
                        thumb_c.set_paintable(Some(&texture));
                        thumb_c.add_css_class("clip-thumb-image");
                    }
                },
                |_| {},
            );
        }

        if pins.contains(&entry.id) {
            let pin = gtk4::Image::from_icon_name("user-bookmarks-symbolic");
            pin.set_pixel_size(14);
            pin.add_css_class("clip-pin-icon");
            action.add_suffix(&pin);
        }
        row.set_child(Some(&action));
        if show_groups {
            let group = age_group(seen_at);
            if previous_group != Some(group) {
                let header = gtk4::Label::new(Some(group));
                header.add_css_class("clip-group-header");
                header.set_halign(gtk4::Align::Start);
                row.set_header(Some(&header));
                previous_group = Some(group);
            }
        }
        inner.list.append(&row);
        if selected.as_ref() == Some(&entry.id) {
            select_index = Some(i as i32);
        }
    }
    if let Some(index) = select_index {
        if let Some(row) = inner.list.row_at_index(index) {
            inner.list.select_row(Some(&row));
        }
    } else if let Some(row) = inner.list.row_at_index(0) {
        inner.list.select_row(Some(&row));
    }
}

fn clear_preview(inner: &Inner) {
    inner.preview_stack.set_visible_child_name("empty");
    inner.info_label.set_text("");
    inner.json_btn.set_visible(false);
    inner.open_path_btn.set_visible(false);
    inner.edit_btn.set_sensitive(false);
}

fn load_preview(inner: &Rc<Inner>, entry: ClipEntry) {
    let age = relative_age(
        inner
            .seen_times
            .borrow()
            .get(&entry.id)
            .copied()
            .unwrap_or_default(),
    );
    inner.edit_btn.set_sensitive(!entry.is_image);
    if entry.is_image {
        inner.edit_btn.set_active(false);
        inner.json_btn.set_visible(false);
        inner.open_path_btn.set_visible(false);
        let backend = inner.backend.clone();
        let id = entry.id.clone();
        let age_ok = age.clone();
        let inner_ok = inner.clone();
        let inner_err = inner.clone();
        spawn_result(
            move || backend.decode(&id),
            move |bytes| {
                if let Some(texture) = artwork::texture_from_bytes(&bytes, 720) {
                    inner_ok.preview_image.set_paintable(Some(&texture));
                    inner_ok.preview_stack.set_visible_child_name("image");
                    let dimensions = artwork::image_dimensions(&bytes)
                        .map(|(width, height)| format!("{width} × {height} · "))
                        .unwrap_or_default();
                    inner_ok.info_label.set_text(&format!(
                        "{dimensions}{} · {age_ok}",
                        format_bytes(bytes.len())
                    ));
                } else {
                    inner_ok.preview_stack.set_visible_child_name("empty");
                }
            },
            move |err| {
                inner_err
                    .toast
                    .add_toast(adw::Toast::new(&format!("Preview failed: {err}")));
            },
        );
        return;
    }

    let backend = inner.backend.clone();
    let id = entry.id.clone();
    let inner_ok = inner.clone();
    let inner_err = inner.clone();
    spawn_result(
        move || backend.decode_text(&id),
        move |text| {
            inner_ok.preview_text.buffer().set_text(&text);
            inner_ok.preview_stack.set_visible_child_name("text");
            inner_ok
                .info_label
                .set_text(&format!("{} chars · {age}", text.chars().count()));
            let looks_json =
                text.trim_start().starts_with('{') || text.trim_start().starts_with('[');
            inner_ok.json_btn.set_visible(looks_json);
            inner_ok
                .open_path_btn
                .set_visible(looks_like_existing_path(&text));
        },
        move |err| {
            inner_err
                .toast
                .add_toast(adw::Toast::new(&format!("Preview failed: {err}")));
        },
    );
}

fn format_bytes(bytes: usize) -> String {
    const KIB: f64 = 1024.0;
    const MIB: f64 = KIB * 1024.0;
    if bytes as f64 >= MIB {
        format!("{:.1} MiB", bytes as f64 / MIB)
    } else if bytes as f64 >= KIB {
        format!("{:.0} KiB", bytes as f64 / KIB)
    } else {
        format!("{bytes} B")
    }
}

fn toggle_pin(inner: &Inner) {
    let Some(id) = inner.selected_id.borrow().clone() else {
        return;
    };
    let pinned = {
        let mut pins = inner.pins.borrow_mut();
        let pinned = if pins.contains(&id) {
            pins.remove(&id);
            false
        } else {
            pins.insert(id);
            true
        };
        let _ = inner.backend.save_pins(&pins);
        pinned
    };
    inner
        .toast
        .add_toast(adw::Toast::new(if pinned { "Pinned" } else { "Unpinned" }));
    apply_filter(inner);
}

fn delete_selected(inner: &Rc<Inner>) {
    let Some(id) = inner.selected_id.borrow().clone() else {
        return;
    };
    let backend = inner.backend.clone();
    let inner_ok = inner.clone();
    let inner_err = inner.clone();
    spawn_result(
        move || backend.delete_id(&id),
        move |_| reload(&inner_ok),
        move |err| {
            inner_err
                .toast
                .add_toast(adw::Toast::new(&format!("Delete failed: {err}")));
        },
    );
}

fn show_copy_success(inner: &Rc<Inner>) {
    inner.copy_icon.set_icon_name(Some("emblem-ok-symbolic"));
    inner.copy_label.set_text("Copied");
    if let Some(button) = inner
        .copy_label
        .parent()
        .and_then(|widget| widget.parent())
        .and_then(|widget| widget.downcast::<gtk4::Button>().ok())
    {
        button.add_css_class("copy-success");
    }
    let inner_reset = inner.clone();
    glib::timeout_add_local_once(std::time::Duration::from_millis(1_200), move || {
        inner_reset
            .copy_icon
            .set_icon_name(Some("edit-copy-symbolic"));
        inner_reset.copy_label.set_text("Copy");
        if let Some(button) = inner_reset
            .copy_label
            .parent()
            .and_then(|widget| widget.parent())
            .and_then(|widget| widget.downcast::<gtk4::Button>().ok())
        {
            button.remove_css_class("copy-success");
        }
    });
}

fn copy_selected(inner: &Rc<Inner>, close: bool) {
    let Some(id) = inner.selected_id.borrow().clone() else {
        return;
    };
    if inner.edit_btn.is_active() {
        let buffer = inner.preview_text.buffer();
        let (start, end) = buffer.bounds();
        let text = buffer.text(&start, &end, true).to_string();
        let backend = inner.backend.clone();
        let inner_ok = inner.clone();
        let inner_err = inner.clone();
        spawn_result(
            move || backend.copy_text(&text),
            move |_| {
                show_copy_success(&inner_ok);
                if close {
                    inner_ok.window.set_visible(false);
                }
            },
            move |err| {
                inner_err
                    .toast
                    .add_toast(adw::Toast::new(&format!("Copy failed: {err}")));
            },
        );
        return;
    }
    let backend = inner.backend.clone();
    let inner_ok = inner.clone();
    let inner_err = inner.clone();
    spawn_result(
        move || backend.copy_id(&id),
        move |_| {
            show_copy_success(&inner_ok);
            if close {
                inner_ok.window.set_visible(false);
            }
        },
        move |err| {
            inner_err
                .toast
                .add_toast(adw::Toast::new(&format!("Copy failed: {err}")));
        },
    );
}

fn clip_entry_title(entry: &ClipEntry) -> String {
    if entry.is_image {
        return "Image".to_string();
    }
    if let Some((domain, _)) = split_link(&entry.preview) {
        return domain.to_string();
    }
    let line = entry
        .preview
        .lines()
        .find(|line| !line.trim().is_empty())
        .unwrap_or(&entry.preview)
        .trim();
    if line.chars().count() > 72 {
        format!("{}…", line.chars().take(72).collect::<String>())
    } else {
        line.to_string()
    }
}

fn clip_entry_subtitle(entry: &ClipEntry, seen_at: u64) -> String {
    let age = relative_age(seen_at);
    if entry.is_image {
        return format!("{} · {age}", binary_image_metadata(&entry.preview));
    }
    let trimmed = entry.preview.trim();
    if let Some((_, remainder)) = split_link(trimmed) {
        return if remainder.is_empty() {
            format!("Link · {age}")
        } else {
            format!("{} · {age}", truncate(remainder, 46))
        };
    }
    let kind = if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
        "Link"
    } else if looks_like_existing_path(trimmed) {
        "Path"
    } else if trimmed.starts_with('$')
        || trimmed.contains("sudo ")
        || trimmed.contains('|')
        || trimmed.starts_with("cd ")
        || trimmed.starts_with("git ")
    {
        "Command"
    } else if trimmed.starts_with('{') || trimmed.starts_with('[') {
        "JSON"
    } else {
        "Text"
    };
    let mut non_empty = entry
        .preview
        .lines()
        .map(str::trim)
        .filter(|line| !line.is_empty());
    let _ = non_empty.next();
    if let Some(second_line) = non_empty.next() {
        let excerpt: String = second_line.chars().take(46).collect();
        let suffix = if second_line.chars().count() > 46 {
            "…"
        } else {
            ""
        };
        format!("{kind} · {excerpt}{suffix} · {age}")
    } else {
        format!("{kind} · {age}")
    }
}

fn split_link(text: &str) -> Option<(&str, &str)> {
    let trimmed = text.trim();
    let without_scheme = trimmed
        .strip_prefix("https://")
        .or_else(|| trimmed.strip_prefix("http://"))?;
    let (domain, remainder) = without_scheme
        .split_once('/')
        .map(|(domain, path)| (domain, path))
        .unwrap_or((without_scheme, ""));
    Some((domain, remainder))
}

fn truncate(text: &str, limit: usize) -> String {
    if text.chars().count() > limit {
        format!("{}…", text.chars().take(limit).collect::<String>())
    } else {
        text.to_string()
    }
}

fn unix_now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|duration| duration.as_secs())
        .unwrap_or_default()
}

fn relative_age(seen_at: u64) -> String {
    if seen_at == 0 {
        return "Earlier".to_string();
    }
    let age = unix_now().saturating_sub(seen_at);
    match age {
        0..=59 => "Now".to_string(),
        60..=3_599 => format!("{} min", age / 60),
        3_600..=86_399 => format!("{} h", age / 3_600),
        86_400..=172_799 => "Yesterday".to_string(),
        _ => format!("{} d", age / 86_400),
    }
}

fn age_group(seen_at: u64) -> &'static str {
    if seen_at == 0 {
        return "EARLIER";
    }
    match unix_now().saturating_sub(seen_at) {
        0..=86_399 => "TODAY",
        86_400..=172_799 => "YESTERDAY",
        _ => "EARLIER",
    }
}

fn binary_image_metadata(preview: &str) -> String {
    let cleaned = preview.replace(['[', ']'], "");
    let parts: Vec<_> = cleaned.split_whitespace().collect();
    let extension = parts
        .iter()
        .rev()
        .find(|part| {
            matches!(
                part.to_ascii_lowercase().as_str(),
                "png" | "jpg" | "jpeg" | "gif" | "webp" | "bmp"
            )
        })
        .map(|part| part.to_ascii_uppercase());
    let dimensions = parts
        .iter()
        .find(|part| {
            let mut dimensions = part.split(['x', '×']);
            matches!(
                (dimensions.next(), dimensions.next(), dimensions.next()),
                (Some(width), Some(height), None)
                    if width.parse::<u32>().is_ok() && height.parse::<u32>().is_ok()
            )
        })
        .map(|part| part.replace('x', " × "));
    let size = parts.windows(2).find_map(|pair| {
        let unit = pair[1].trim_matches(|ch: char| !ch.is_ascii_alphabetic());
        matches!(
            unit.to_ascii_lowercase().as_str(),
            "b" | "kib" | "mib" | "gib"
        )
        .then(|| format!("{} {}", pair[0], unit))
    });

    let details: Vec<_> = [extension, dimensions, size]
        .into_iter()
        .flatten()
        .collect();
    if details.is_empty() {
        "Image".to_string()
    } else {
        details.join(" · ")
    }
}

fn clip_entry_icon(preview: &str, is_image: bool) -> &'static str {
    if is_image {
        return "image-x-generic-symbolic";
    }
    let trimmed = preview.trim();
    if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
        "globe-symbolic"
    } else if looks_like_existing_path(trimmed) {
        "folder-symbolic"
    } else if trimmed.starts_with('$')
        || trimmed.contains("sudo ")
        || trimmed.contains('|')
        || trimmed.starts_with("cd ")
        || trimmed.starts_with("git ")
    {
        "utilities-terminal-symbolic"
    } else if trimmed.starts_with('{') || trimmed.starts_with('[') {
        "text-x-script-symbolic"
    } else {
        "text-x-generic-symbolic"
    }
}
