use crate::focus_guard::FocusLossGuard;
use crate::popup::{install_popup_dismiss, present_popup};
use crate::task::spawn_result;
use adw::prelude::*;
use costa_core::backends::apps::{
    clear_runner_history, evaluate_math, filter_app_indices, load_runner_history, recent_app_ids,
    remember_app_launch, remember_runner_command, should_list_app_id, AppSearchItem,
    RECENT_APP_LIMIT,
};
use costa_core::command;
use gtk4::{gdk, glib};
use std::cell::{Cell, RefCell};
use std::rc::Rc;

struct AppEntry {
    info: gio::AppInfo,
    desktop_id: String,
    name: String,
    search_text: String,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum ViewMode {
    Home,
    Results,
    Commands,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum HomeSection {
    Recent,
    All,
}

struct Inner {
    main: gtk4::Box,
    search: gtk4::SearchEntry,
    mode_label: gtk4::Label,
    footer_label: gtk4::Label,
    stack: gtk4::Stack,
    recent_section: gtk4::Box,
    recent_flow: gtk4::FlowBox,
    all_flow: gtk4::FlowBox,
    results_list: gtk4::ListBox,
    commands_list: gtk4::ListBox,
    live_box: gtk4::Box,
    live_title: gtk4::Label,
    live_value: gtk4::Label,
    live_icon: gtk4::Image,
    apps: RefCell<Vec<AppEntry>>,
    history: RefCell<Vec<String>>,
    filtered_history: RefCell<Vec<String>>,
    filtered_apps: RefCell<Vec<usize>>,
    recent_apps: RefCell<Vec<usize>>,
    all_apps: RefCell<Vec<usize>>,
    view_mode: Cell<ViewMode>,
    home_section: Cell<HomeSection>,
    live_action: RefCell<Option<Rc<dyn Fn()>>>,
    showing_output: Cell<bool>,
    window: adw::ApplicationWindow,
}

pub struct AppMenuWindow {
    window: adw::ApplicationWindow,
    focus_guard: Rc<RefCell<FocusLossGuard>>,
    inner: Rc<Inner>,
}

impl AppMenuWindow {
    pub fn new(app: &adw::Application) -> Self {
        let window = adw::ApplicationWindow::builder()
            .application(app)
            .title("AppMenu")
            .default_width(640)
            .default_height(500)
            .resizable(false)
            .build();
        crate::theme::style_window(&window);

        let main = gtk4::Box::new(gtk4::Orientation::Vertical, 12);
        main.add_css_class("app-menu-main");
        main.set_margin_top(20);
        main.set_margin_bottom(14);
        main.set_margin_start(20);
        main.set_margin_end(20);
        window.set_content(Some(&main));

        let search_shell = gtk4::Box::new(gtk4::Orientation::Horizontal, 10);
        search_shell.add_css_class("app-search-shell");
        let search = gtk4::SearchEntry::new();
        search.add_css_class("costa-search");
        search.add_css_class("app-menu-search");
        search.set_placeholder_text(Some("Search applications…"));
        search.set_hexpand(true);
        let mode_label = gtk4::Label::new(Some("APPS"));
        mode_label.add_css_class("app-mode-label");
        mode_label.set_valign(gtk4::Align::Center);
        search_shell.append(&search);
        search_shell.append(&mode_label);
        main.append(&search_shell);

        let live_box = gtk4::Box::new(gtk4::Orientation::Horizontal, 16);
        live_box.add_css_class("live-result");
        live_box.set_visible(false);
        let live_icon = gtk4::Image::new();
        live_icon.set_pixel_size(32);
        live_icon.set_valign(gtk4::Align::Start);
        let labels = gtk4::Box::new(gtk4::Orientation::Vertical, 2);
        labels.set_hexpand(true);
        let live_title = gtk4::Label::new(None);
        live_title.set_halign(gtk4::Align::Start);
        live_title.add_css_class("dim-label");
        let live_value = gtk4::Label::new(None);
        live_value.set_halign(gtk4::Align::Start);
        live_value.set_valign(gtk4::Align::Start);
        live_value.set_selectable(true);
        live_value.set_wrap(true);
        live_value.set_wrap_mode(gtk4::pango::WrapMode::WordChar);
        live_value.set_lines(10);
        live_value.set_ellipsize(gtk4::pango::EllipsizeMode::End);
        live_value.add_css_class("live-result-value");
        labels.append(&live_title);
        labels.append(&live_value);
        live_box.append(&live_icon);
        live_box.append(&labels);
        main.append(&live_box);

        let stack = gtk4::Stack::new();
        stack.add_css_class("app-results-stack");
        stack.set_transition_type(gtk4::StackTransitionType::Crossfade);
        stack.set_transition_duration(160);
        stack.set_vexpand(true);
        main.append(&stack);

        let home = gtk4::Box::new(gtk4::Orientation::Vertical, 10);
        home.add_css_class("app-home");
        let recent_section = gtk4::Box::new(gtk4::Orientation::Vertical, 6);
        let recent_heading = section_heading("Recent");
        recent_section.append(&recent_heading);
        let recent_flow = gtk4::FlowBox::new();
        recent_flow.set_valign(gtk4::Align::Start);
        recent_flow.set_selection_mode(gtk4::SelectionMode::Single);
        recent_flow.set_max_children_per_line(4);
        recent_flow.set_min_children_per_line(4);
        recent_flow.set_column_spacing(10);
        recent_flow.set_row_spacing(8);
        recent_flow.set_activate_on_single_click(true);
        recent_section.append(&recent_flow);
        home.append(&recent_section);

        let all_heading = section_heading("All Apps");
        home.append(&all_heading);
        let all_flow = gtk4::FlowBox::new();
        all_flow.set_valign(gtk4::Align::Start);
        all_flow.set_selection_mode(gtk4::SelectionMode::Single);
        all_flow.set_max_children_per_line(4);
        all_flow.set_min_children_per_line(4);
        all_flow.set_column_spacing(10);
        all_flow.set_row_spacing(8);
        all_flow.set_activate_on_single_click(true);
        home.append(&all_flow);
        let home_scrolled = gtk4::ScrolledWindow::new();
        home_scrolled.set_policy(gtk4::PolicyType::Never, gtk4::PolicyType::Automatic);
        home_scrolled.set_child(Some(&home));
        stack.add_named(&home_scrolled, Some("home"));

        let results_list = gtk4::ListBox::new();
        results_list.add_css_class("app-results-list");
        results_list.set_selection_mode(gtk4::SelectionMode::Single);
        results_list.set_activate_on_single_click(true);
        let results_scrolled = gtk4::ScrolledWindow::new();
        results_scrolled.set_policy(gtk4::PolicyType::Never, gtk4::PolicyType::Automatic);
        results_scrolled.set_child(Some(&results_list));
        stack.add_named(&results_scrolled, Some("results"));

        let commands_list = gtk4::ListBox::new();
        commands_list.add_css_class("app-command-list");
        commands_list.set_selection_mode(gtk4::SelectionMode::Single);
        commands_list.set_activate_on_single_click(true);
        let commands_scrolled = gtk4::ScrolledWindow::new();
        commands_scrolled.set_policy(gtk4::PolicyType::Never, gtk4::PolicyType::Automatic);
        commands_scrolled.set_child(Some(&commands_list));
        stack.add_named(&commands_scrolled, Some("commands"));

        stack.add_named(
            &adw::StatusPage::builder()
                .icon_name("system-search-symbolic")
                .title("No Results")
                .description("Try a different search query")
                .build(),
            Some("empty"),
        );
        stack.set_visible_child_name("home");

        let footer = gtk4::Box::new(gtk4::Orientation::Horizontal, 8);
        footer.add_css_class("app-menu-footer");
        let footer_label = gtk4::Label::new(Some("↑↓ Navigate  •  Enter Launch  •  Esc Close"));
        footer_label.set_halign(gtk4::Align::Start);
        footer.append(&footer_label);
        main.append(&footer);

        let inner = Rc::new(Inner {
            main: main.clone(),
            search: search.clone(),
            mode_label,
            footer_label,
            stack: stack.clone(),
            recent_section: recent_section.clone(),
            recent_flow: recent_flow.clone(),
            all_flow: all_flow.clone(),
            results_list: results_list.clone(),
            commands_list: commands_list.clone(),
            live_box: live_box.clone(),
            live_title,
            live_value,
            live_icon,
            apps: RefCell::new(load_apps()),
            history: RefCell::new(load_runner_history()),
            filtered_history: RefCell::new(Vec::new()),
            filtered_apps: RefCell::new(Vec::new()),
            recent_apps: RefCell::new(Vec::new()),
            all_apps: RefCell::new(Vec::new()),
            view_mode: Cell::new(ViewMode::Home),
            home_section: Cell::new(HomeSection::Recent),
            live_action: RefCell::new(None),
            showing_output: Cell::new(false),
            window: window.clone(),
        });

        {
            let inner = inner.clone();
            search.connect_search_changed(move |_| refresh_filter(&inner));
        }
        {
            let inner = inner.clone();
            search.connect_activate(move |_| activate_search(&inner));
        }
        {
            let inner = inner.clone();
            let click = gtk4::GestureClick::new();
            click.connect_released(move |_, _, _, _| {
                if let Some(action) = inner.live_action.borrow().clone() {
                    action();
                }
            });
            live_box.add_controller(click);
        }
        {
            let inner = inner.clone();
            recent_flow.connect_child_activated(move |flow, child| {
                launch_home_child(&inner, HomeSection::Recent, child.index() as usize);
                let _ = flow;
            });
        }
        {
            let inner = inner.clone();
            all_flow.connect_child_activated(move |flow, child| {
                launch_home_child(&inner, HomeSection::All, child.index() as usize);
                let _ = flow;
            });
        }
        {
            let inner = inner.clone();
            results_list.connect_row_activated(move |_, row| {
                launch_list_row(&inner, row.index() as usize);
            });
        }
        {
            let inner = inner.clone();
            commands_list.connect_row_activated(move |_, row| {
                let index = row.index() as usize;
                let cmd = inner.filtered_history.borrow().get(index).cloned();
                if let Some(cmd) = cmd {
                    run_command_line(&inner, &cmd);
                }
            });
        }

        let key = gtk4::EventControllerKey::new();
        key.set_propagation_phase(gtk4::PropagationPhase::Capture);
        {
            let inner = inner.clone();
            key.connect_key_pressed(move |_, keyval, _, state| {
                if keyval == gdk::Key::Escape {
                    if !inner.search.text().is_empty() {
                        inner.search.set_text("");
                        inner.search.grab_focus();
                        return glib::Propagation::Stop;
                    }
                    hide_window(&inner);
                    return glib::Propagation::Stop;
                }
                if state.contains(gdk::ModifierType::CONTROL_MASK)
                    && state.contains(gdk::ModifierType::SHIFT_MASK)
                    && (keyval == gdk::Key::Delete || keyval == gdk::Key::KP_Delete)
                {
                    clear_runner_history();
                    inner.history.borrow_mut().clear();
                    refresh_filter(&inner);
                    return glib::Propagation::Stop;
                }
                if keyval == gdk::Key::Return && state.contains(gdk::ModifierType::SHIFT_MASK) {
                    let mut cmd = command_query(&inner);
                    if cmd.is_empty() {
                        if let Some(row) = active_command_row(&inner) {
                            let index = row.index() as usize;
                            if let Some(c) = inner.filtered_history.borrow().get(index) {
                                cmd = c.clone();
                            }
                        }
                    }
                    if !cmd.is_empty() {
                        remember_runner_command(&mut inner.history.borrow_mut(), &cmd);
                        let _ =
                            command::spawn_scoped(&["kitty", "--hold", "sh", "-lc", cmd.trim()]);
                        hide_window(&inner);
                    }
                    return glib::Propagation::Stop;
                }
                if matches!(
                    keyval,
                    gdk::Key::Down | gdk::Key::Up | gdk::Key::Left | gdk::Key::Right
                ) {
                    navigate_result(&inner, keyval);
                    return glib::Propagation::Stop;
                }
                if keyval == gdk::Key::Tab && inner.view_mode.get() == ViewMode::Home {
                    cycle_home_section(&inner);
                    return glib::Propagation::Stop;
                }
                if (keyval == gdk::Key::Return || keyval == gdk::Key::KP_Enter)
                    && !inner.search.has_focus()
                {
                    if activate_selected_result(&inner) {
                        return glib::Propagation::Stop;
                    }
                }
                glib::Propagation::Proceed
            });
        }
        window.add_controller(key);

        let focus_guard = Rc::new(RefCell::new(FocusLossGuard::new()));
        install_popup_dismiss(&window, focus_guard.clone());

        let monitor = gio::AppInfoMonitor::get();
        let inner_c = inner.clone();
        monitor.connect_changed(move |_| {
            *inner_c.apps.borrow_mut() = load_apps();
            refresh_filter(&inner_c);
        });

        refresh_filter(&inner);

        Self {
            window,
            focus_guard,
            inner,
        }
    }

    pub fn present(&self) {
        self.inner.main.add_css_class("entering");
        present_popup(&self.window, &self.focus_guard);
        self.inner.search.set_text("");
        *self.inner.apps.borrow_mut() = load_apps();
        *self.inner.history.borrow_mut() = load_runner_history();
        refresh_filter(&self.inner);
        self.inner.search.grab_focus();
        let main = self.inner.main.clone();
        glib::timeout_add_local_once(std::time::Duration::from_millis(20), move || {
            main.remove_css_class("entering");
        });
    }
}

fn command_query(inner: &Inner) -> String {
    let raw = inner.search.text().to_string();
    raw.strip_prefix('>')
        .map(str::trim)
        .unwrap_or(raw.trim())
        .to_string()
}

fn active_command_row(inner: &Inner) -> Option<gtk4::ListBoxRow> {
    inner
        .commands_list
        .selected_row()
        .and_then(|row| row.downcast::<gtk4::ListBoxRow>().ok())
}

fn navigate_result(inner: &Inner, key: gdk::Key) {
    match inner.view_mode.get() {
        ViewMode::Home => navigate_home(inner, key),
        ViewMode::Results => {
            if key == gdk::Key::Up {
                move_listbox(&inner.results_list, -1);
            } else if key == gdk::Key::Down {
                move_listbox(&inner.results_list, 1);
            }
        }
        ViewMode::Commands => {
            if key == gdk::Key::Up {
                move_listbox(&inner.commands_list, -1);
            } else if key == gdk::Key::Down {
                move_listbox(&inner.commands_list, 1);
            }
        }
    }
}

fn navigate_home(inner: &Inner, key: gdk::Key) {
    let section = inner.home_section.get();
    let flow = match section {
        HomeSection::Recent => &inner.recent_flow,
        HomeSection::All => &inner.all_flow,
    };
    let current = flow
        .selected_children()
        .first()
        .map(|child| child.index() as i32)
        .unwrap_or(0);
    let delta = match key {
        gdk::Key::Left => -1,
        gdk::Key::Right => 1,
        gdk::Key::Up => -4,
        gdk::Key::Down => 4,
        _ => 0,
    };
    let next = current + delta;
    if section == HomeSection::Recent && key == gdk::Key::Down {
        if inner.all_flow.child_at_index(current.min(3)).is_some() {
            select_home_child(inner, HomeSection::All, current.min(3));
        }
        return;
    }
    if section == HomeSection::All && key == gdk::Key::Up && next < 0 {
        if !inner.recent_apps.borrow().is_empty() {
            select_home_child(inner, HomeSection::Recent, current.min(3));
        }
        return;
    }
    if flow.child_at_index(next).is_some() {
        select_home_child(inner, section, next);
    }
}

fn select_home_child(inner: &Inner, section: HomeSection, index: i32) {
    inner.recent_flow.unselect_all();
    inner.all_flow.unselect_all();
    let flow = match section {
        HomeSection::Recent => &inner.recent_flow,
        HomeSection::All => &inner.all_flow,
    };
    if let Some(child) = flow.child_at_index(index) {
        flow.select_child(&child);
        inner.home_section.set(section);
    }
}

fn cycle_home_section(inner: &Inner) {
    let target = match inner.home_section.get() {
        HomeSection::Recent if !inner.all_apps.borrow().is_empty() => HomeSection::All,
        HomeSection::All if !inner.recent_apps.borrow().is_empty() => HomeSection::Recent,
        section => section,
    };
    select_home_child(inner, target, 0);
}

fn move_listbox(list: &gtk4::ListBox, delta: i32) {
    let current = list
        .selected_row()
        .map(|row| row.index() as i32)
        .unwrap_or(-1);
    let next = if current < 0 { 0 } else { current + delta };
    if let Some(row) = list.row_at_index(next) {
        list.select_row(Some(&row));
    }
}

fn activate_selected_result(inner: &Rc<Inner>) -> bool {
    match inner.view_mode.get() {
        ViewMode::Home => {
            let section = inner.home_section.get();
            let flow = match section {
                HomeSection::Recent => &inner.recent_flow,
                HomeSection::All => &inner.all_flow,
            };
            if let Some(child) = flow.selected_children().first() {
                launch_home_child(inner, section, child.index() as usize);
                return true;
            }
            false
        }
        ViewMode::Results => {
            if let Some(row) = inner.results_list.selected_row() {
                launch_list_row(inner, row.index() as usize);
                return true;
            }
            false
        }
        ViewMode::Commands => {
            if let Some(row) = inner.commands_list.selected_row() {
                let index = row.index() as usize;
                if let Some(cmd) = inner.filtered_history.borrow().get(index).cloned() {
                    run_command_line(inner, &cmd);
                    return true;
                }
            }
            false
        }
    }
}

fn launch_home_child(inner: &Rc<Inner>, section: HomeSection, child_index: usize) {
    let apps = inner.apps.borrow();
    let indices = match section {
        HomeSection::Recent => inner.recent_apps.borrow(),
        HomeSection::All => inner.all_apps.borrow(),
    };
    if let Some(&app_idx) = indices.get(child_index) {
        if let Some(app) = apps.get(app_idx) {
            launch_app(app);
        }
    }
    hide_window(inner);
}

fn launch_list_row(inner: &Rc<Inner>, row_index: usize) {
    let apps = inner.apps.borrow();
    let filtered = inner.filtered_apps.borrow();
    if let Some(&app_idx) = filtered.get(row_index) {
        if let Some(app) = apps.get(app_idx) {
            launch_app(app);
        }
    }
    hide_window(inner);
}

fn hide_window(inner: &Rc<Inner>) {
    inner.window.set_visible(false);
    let inner = inner.clone();
    glib::idle_add_local_once(move || {
        inner.search.set_text("");
        hide_live(&inner);
    });
}

fn hide_live(inner: &Inner) {
    inner.live_box.set_visible(false);
    inner.live_box.set_vexpand(false);
    inner.live_box.remove_css_class("command-output");
    inner.stack.set_visible(true);
    *inner.live_action.borrow_mut() = None;
    inner.showing_output.set(false);
}

fn show_live(inner: &Inner, title: &str, value: &str, icon: &str, action: Option<Rc<dyn Fn()>>) {
    inner.live_box.remove_css_class("command-output");
    inner.live_box.set_vexpand(false);
    inner.stack.set_visible(true);
    inner.live_title.set_label(title);
    inner.live_value.set_label(value);
    inner.live_icon.set_icon_name(Some(icon));
    *inner.live_action.borrow_mut() = action;
    inner.live_box.set_visible(true);
}

fn activate_search(inner: &Rc<Inner>) {
    if let Some(action) = inner.live_action.borrow().clone() {
        action();
        return;
    }
    if inner.search.text().trim_start().starts_with('>') {
        let query = command_query(inner);
        if !query.is_empty() {
            run_command_line(inner, &query);
        }
        return;
    }
    if activate_selected_result(inner) {
        return;
    }
    match inner.view_mode.get() {
        ViewMode::Home => {
            let section = if inner.recent_apps.borrow().is_empty() {
                HomeSection::All
            } else {
                HomeSection::Recent
            };
            launch_home_child(inner, section, 0);
        }
        ViewMode::Results => {
            if let Some(row) = inner.results_list.row_at_index(0) {
                launch_list_row(inner, row.index() as usize);
            }
        }
        ViewMode::Commands => {
            let query = command_query(inner);
            if !query.is_empty() {
                run_command_line(inner, &query);
            }
        }
    }
}

fn run_command_line(inner: &Rc<Inner>, cmd: &str) {
    remember_runner_command(&mut inner.history.borrow_mut(), cmd);
    let _ = command::spawn_scoped(&["sh", "-lc", cmd.trim()]);
    hide_window(inner);
}

fn launch_app(app: &AppEntry) {
    if !app.desktop_id.is_empty() {
        remember_app_launch(&app.desktop_id);
    }
    if app.desktop_id.is_empty() {
        let _ = app.info.launch(&[], gio::AppLaunchContext::NONE);
    } else {
        let _ = command::spawn_scoped(&["gtk-launch", &app.desktop_id]);
    }
}

fn clear_listbox(list: &gtk4::ListBox) {
    while let Some(row) = list.row_at_index(0) {
        list.remove(&row);
    }
}

fn clear_flowbox(flow: &gtk4::FlowBox) {
    while let Some(child) = flow.child_at_index(0) {
        flow.remove(&child);
    }
}

fn section_heading(text: &str) -> gtk4::Label {
    let label = gtk4::Label::new(Some(text));
    label.add_css_class("app-section-heading");
    label.set_halign(gtk4::Align::Start);
    label
}

fn set_launcher_mode(inner: &Inner, command_mode: bool) {
    if command_mode {
        inner.search.add_css_class("command-mode");
        inner.mode_label.add_css_class("command-mode");
        inner.mode_label.set_text("COMMAND");
        inner.search.set_placeholder_text(Some("Run a command…"));
        inner
            .footer_label
            .set_text("↑↓ Navigate  •  Enter Run  •  Shift+Enter Terminal  •  Esc Back");
    } else {
        inner.search.remove_css_class("command-mode");
        inner.mode_label.remove_css_class("command-mode");
        inner.mode_label.set_text("APPS");
        inner
            .search
            .set_placeholder_text(Some("Search applications…"));
        inner
            .footer_label
            .set_text("↑↓ Navigate  •  Enter Launch  •  Tab Sections  •  Esc Close");
    }
}

fn animate_results(inner: &Inner) {
    inner.stack.add_css_class("refreshing");
    let stack = inner.stack.clone();
    glib::timeout_add_local_once(std::time::Duration::from_millis(20), move || {
        stack.remove_css_class("refreshing");
    });
}

fn refresh_filter(inner: &Rc<Inner>) {
    let raw = inner.search.text().to_string();
    let query = raw.trim().to_string();
    let mut has = false;

    if inner.showing_output.get() && !query.starts_with('>') {
        hide_live(inner);
    }
    if !inner.showing_output.get() {
        clear_flowbox(&inner.recent_flow);
        clear_flowbox(&inner.all_flow);
        clear_listbox(&inner.results_list);
        clear_listbox(&inner.commands_list);
        if !query.starts_with('>') {
            hide_live(inner);
        }
    }

    if let Some(result) = evaluate_math(&query) {
        let result_c = result.clone();
        let window = inner.window.clone();
        show_live(
            inner,
            "Calculator",
            &result,
            "accessories-calculator-symbolic",
            Some(Rc::new(move || {
                if let Some(display) = gdk::Display::default() {
                    display.clipboard().set_text(&result_c);
                }
                window.set_visible(false);
            })),
        );
        has = true;
        inner.showing_output.set(false);
    }

    if let Some(cmd) = query.strip_prefix('>').map(str::trim) {
        set_launcher_mode(inner, true);
        inner.view_mode.set(ViewMode::Commands);
        if !cmd.is_empty() {
            let cmd_for_label = cmd.to_string();
            let cmd_for_action = cmd.to_string();
            let inner_c = inner.clone();
            show_live(
                inner,
                "Run Command",
                &cmd_for_label,
                "utilities-terminal-symbolic",
                Some(Rc::new(move || {
                    run_terminal_preview(&inner_c, &cmd_for_action)
                })),
            );
            has = true;
        }
        let history = inner.history.borrow().clone();
        let filtered: Vec<_> = if cmd.is_empty() {
            history
        } else {
            history
                .into_iter()
                .filter(|h| h.to_ascii_lowercase().contains(&cmd.to_ascii_lowercase()))
                .collect()
        };
        *inner.filtered_history.borrow_mut() = filtered.clone();
        for command in filtered.into_iter().take(10) {
            inner.commands_list.append(&history_row(&command));
            has = true;
        }
        inner
            .stack
            .set_visible_child_name(if has { "commands" } else { "empty" });
        if let Some(row) = inner.commands_list.row_at_index(0) {
            inner.commands_list.select_row(Some(&row));
        }
        animate_results(inner);
        return;
    }

    set_launcher_mode(inner, false);
    let apps = inner.apps.borrow();
    let search_items: Vec<AppSearchItem> = apps
        .iter()
        .map(|app| AppSearchItem {
            id: app.desktop_id.clone(),
            search_text: app.search_text.clone(),
        })
        .collect();
    let recent = recent_app_ids(RECENT_APP_LIMIT);
    let idxs = filter_app_indices(&search_items, &query, &recent);
    *inner.filtered_apps.borrow_mut() = idxs.clone();

    if query.is_empty() {
        inner.view_mode.set(ViewMode::Home);
        let recent_idxs: Vec<_> = idxs.into_iter().take(4).collect();
        let all_idxs: Vec<_> = (0..apps.len())
            .filter(|idx| !recent_idxs.contains(idx))
            .collect();
        *inner.recent_apps.borrow_mut() = recent_idxs.clone();
        *inner.all_apps.borrow_mut() = all_idxs.clone();
        inner.recent_section.set_visible(!recent_idxs.is_empty());
        for idx in recent_idxs {
            inner.recent_flow.append(&app_card(&apps[idx]));
            has = true;
        }
        for idx in all_idxs {
            inner.all_flow.append(&app_card(&apps[idx]));
            has = true;
        }
        inner
            .stack
            .set_visible_child_name(if has { "home" } else { "empty" });
        let section = if inner.recent_apps.borrow().is_empty() {
            HomeSection::All
        } else {
            HomeSection::Recent
        };
        select_home_child(inner, section, 0);
        animate_results(inner);
        return;
    }

    inner.view_mode.set(ViewMode::Results);
    for idx in idxs {
        inner.results_list.append(&app_result_row(&apps[idx]));
        has = true;
    }
    inner
        .stack
        .set_visible_child_name(if has { "results" } else { "empty" });
    if let Some(row) = inner.results_list.row_at_index(0) {
        inner.results_list.select_row(Some(&row));
    }
    animate_results(inner);
}

fn run_terminal_preview(inner: &Inner, cmd: &str) {
    inner.showing_output.set(true);
    inner.live_box.add_css_class("command-output");
    inner.live_box.set_vexpand(true);
    inner.stack.set_visible(false);
    inner.live_title.set_label("Running...");
    inner.live_value.set_label(cmd);
    inner.live_icon.set_icon_name(Some("view-refresh-symbolic"));
    let cmd = cmd.to_string();
    let title = inner.live_title.clone();
    let value = inner.live_value.clone();
    let icon = inner.live_icon.clone();
    spawn_result(
        move || {
            let output = std::process::Command::new("sh")
                .args(["-lc", &cmd])
                .output()
                .map_err(|e| costa_core::Error::Message(e.to_string()))?;
            let text = String::from_utf8_lossy(&output.stdout);
            let err = String::from_utf8_lossy(&output.stderr);
            let combined = text.trim();
            let combined = if combined.is_empty() {
                err.trim()
            } else {
                combined
            };
            Ok(if combined.is_empty() {
                "Command finished (no output)".into()
            } else {
                combined.to_string()
            })
        },
        move |out| {
            title.set_label("Command Output");
            value.set_label(&out);
            icon.set_icon_name(Some("utilities-terminal-symbolic"));
        },
        {
            let title = inner.live_title.clone();
            let value = inner.live_value.clone();
            let icon = inner.live_icon.clone();
            move |err| {
                title.set_label("Error");
                value.set_label(&err.to_string());
                icon.set_icon_name(Some("dialog-error-symbolic"));
            }
        },
    );
}

fn load_apps() -> Vec<AppEntry> {
    let mut apps = Vec::new();
    for info in gio::AppInfo::all() {
        let id = info.id().unwrap_or_default().to_string();
        let categories = info
            .downcast_ref::<gio::DesktopAppInfo>()
            .and_then(|d| d.categories())
            .map(|s| s.to_string())
            .unwrap_or_default();
        if !info.should_show() || !should_list_app_id(&id, &categories) {
            continue;
        }
        let name = info.display_name().to_string();
        let desc = info
            .description()
            .map(|s| s.to_string())
            .unwrap_or_default();
        let search_text = format!("{name} {desc}").to_ascii_lowercase();
        apps.push(AppEntry {
            info,
            desktop_id: id,
            name,
            search_text,
        });
    }
    apps.sort_by(|a, b| {
        a.name
            .to_ascii_lowercase()
            .cmp(&b.name.to_ascii_lowercase())
    });
    apps
}

fn app_card(app: &AppEntry) -> gtk4::Box {
    let content = gtk4::Box::new(gtk4::Orientation::Vertical, 9);
    content.set_halign(gtk4::Align::Center);
    content.add_css_class("app-card");
    content.set_focusable(true);
    content.set_can_focus(true);
    let icon = if let Some(gicon) = app.info.icon() {
        gtk4::Image::from_gicon(&gicon)
    } else {
        gtk4::Image::from_icon_name("application-x-executable")
    };
    icon.set_pixel_size(48);
    icon.add_css_class("app-card-icon");
    content.append(&icon);
    let label = gtk4::Label::new(Some(&app.name));
    label.add_css_class("app-label");
    label.set_ellipsize(gtk4::pango::EllipsizeMode::End);
    label.set_max_width_chars(12);
    content.append(&label);
    content
}

fn app_result_row(app: &AppEntry) -> gtk4::ListBoxRow {
    let row = gtk4::ListBoxRow::new();
    row.add_css_class("app-result-row");
    let action = adw::ActionRow::builder()
        .title(&app.name)
        .subtitle(
            app.info
                .description()
                .map(|s| s.to_string())
                .unwrap_or_default(),
        )
        .build();
    let icon = if let Some(gicon) = app.info.icon() {
        gtk4::Image::from_gicon(&gicon)
    } else {
        gtk4::Image::from_icon_name("application-x-executable")
    };
    icon.set_pixel_size(32);
    icon.add_css_class("app-result-icon");
    action.add_prefix(&icon);
    row.set_child(Some(&action));
    row
}

fn history_row(cmd: &str) -> gtk4::ListBoxRow {
    let row = gtk4::ListBoxRow::new();
    row.add_css_class("app-command-row");
    let box_ = gtk4::Box::new(gtk4::Orientation::Horizontal, 12);
    box_.set_margin_start(12);
    box_.set_margin_end(12);
    box_.set_margin_top(8);
    box_.set_margin_bottom(8);
    let icon = gtk4::Image::from_icon_name("utilities-terminal-symbolic");
    icon.add_css_class("app-command-icon");
    box_.append(&icon);
    let labels = gtk4::Box::new(gtk4::Orientation::Vertical, 2);
    labels.set_hexpand(true);
    let label = gtk4::Label::new(Some(cmd));
    label.add_css_class("app-command-title");
    label.set_halign(gtk4::Align::Start);
    label.set_ellipsize(gtk4::pango::EllipsizeMode::End);
    let hint = gtk4::Label::new(Some("Command"));
    hint.add_css_class("app-command-meta");
    hint.set_halign(gtk4::Align::Start);
    labels.append(&label);
    labels.append(&hint);
    box_.append(&labels);
    row.set_child(Some(&box_));
    row
}
