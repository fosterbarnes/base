use std::sync::mpsc::{Receiver, channel};

use eframe::egui::*;
use eframe::{CreationContext, Frame as Window, icon_data};
use winit::window::Theme as WindowTheme;

use crate::helpers::app_settings::{self, Settings};
use crate::helpers::update_check;
use crate::theme::colors::{self, BORDER_SUBTLE, SURFACE_LOWERED, TEXT_SECONDARY};
use crate::theme::controls::{check, folder_row, heading, link, push, status, tabs};
use crate::theme::fonts;

const NAME: &str = env!("CARGO_PKG_NAME");
const VERSION: &str = env!("APP_VERSION");
const ICON: &[u8] = include_bytes!("../../res/icon/icon256.png");

/// To add a page, add its name here and to `ui` below.
const PAGES: [&str; 3] = ["Main", "Settings", "About"];

pub fn run() -> eframe::Result {
    let icon = icon_data::from_png_bytes(ICON).expect("the icon is a PNG");
    let window = ViewportBuilder::default()
        .with_app_id(NAME)
        .with_icon(icon)
        .with_inner_size([505.0, 443.0])
        .with_min_inner_size([405.0, 383.0]);
    let options = eframe::NativeOptions {
        viewport: window,
        ..Default::default()
    };
    eframe::run_native(
        NAME,
        options,
        Box::new(|cc| Ok(Box::new(MainWindow::new(cc)))),
    )
}

struct MainWindow {
    settings: Settings,
    page: usize,
    icon: TextureHandle,
    /// Answers while GitHub is being asked.
    checking: Option<Receiver<Result<Option<String>, String>>>,
    /// The user pressed the button, so every answer is worth a message.
    asked: bool,
    update_available: bool,
    update_status: String,
    settings_status: String,
    confirm_reset: bool,
}

impl MainWindow {
    fn new(cc: &CreationContext) -> Self {
        colors::apply(&cc.egui_ctx);
        fonts::apply(&cc.egui_ctx);
        let settings = Settings::load();
        if let Some(window) = cc.winit_window() {
            // The title bar is dark like the app, whatever the system is set to.
            window.set_theme(Some(WindowTheme::Dark));
            let screens = window
                .available_monitors()
                .map(|screen| (screen.position().into(), screen.size().into()));
            if let Some((left, top)) = settings.position(screens) {
                window.set_outer_position(winit::dpi::PhysicalPosition::new(left, top));
            }
        }
        let icon = icon_data::from_png_bytes(ICON).expect("the icon is a PNG");
        let size = [icon.width as usize, icon.height as usize];
        let image = ColorImage::from_rgba_unmultiplied(size, &icon.rgba);
        let page = PAGES
            .iter()
            .position(|name| Some(*name) == settings.page.as_deref());
        let mut window = Self {
            page: page.unwrap_or(0),
            icon: cc
                .egui_ctx
                .load_texture("icon", image, TextureOptions::LINEAR),
            checking: None,
            asked: false,
            update_available: false,
            update_status: String::new(),
            settings_status: String::new(),
            confirm_reset: false,
            settings,
        };
        if window.settings.check_for_updates {
            window.find_update(&cc.egui_ctx, false);
        }
        window
    }

    fn find_update(&mut self, ctx: &Context, asked: bool) {
        let (sender, receiver) = channel();
        self.checking = Some(receiver);
        self.asked = asked;
        self.update_available = false;
        self.update_status = if asked { "Checking..." } else { "" }.into();
        let ctx = ctx.clone();
        std::thread::spawn(move || {
            let _ = sender.send(update_check::find_newer(VERSION));
            ctx.request_repaint();
        });
    }

    fn show_update(&mut self, ctx: &Context, found: Result<Option<String>, String>) {
        self.checking = None;
        self.update_available = matches!(found, Ok(Some(_)));
        self.update_status = match found {
            Ok(Some(newer)) => format!("Version {newer} is available."),
            Ok(None) if self.asked => "This is the latest version.".into(),
            Err(error) if self.asked => error,
            _ => String::new(),
        };
        if self.update_available {
            let title = format!("{NAME} (update available)");
            ctx.send_viewport_cmd(ViewportCommand::Title(title));
        }
    }

    fn settings_page(&mut self, ui: &mut Ui, window: &Window) {
        let settings = &mut self.settings;
        heading(ui, "General");
        ui.add_space(6.0);
        let mut changed = check(
            ui,
            "Remember the window position",
            &mut settings.remember_window,
        );
        ui.add_space(14.0);

        heading(ui, "Updates");
        ui.add_space(6.0);
        changed |= check(
            ui,
            "Check for updates at startup",
            &mut settings.check_for_updates,
        );
        if changed {
            self.settings_status = settings.save().err().unwrap_or_default();
        }
        ui.add_space(6.0);
        ui.horizontal(|ui| {
            let ready = self.checking.is_none();
            if ui
                .add_enabled_ui(ready, |ui| push(ui, "Check now", false))
                .inner
            {
                self.find_update(ui.ctx(), true);
            }
            if self.update_available && push(ui, "Open release page", true) {
                self.open(update_check::RELEASE_PAGE.into());
            }
        });
        status(ui, &self.update_status);
        ui.add_space(14.0);

        heading(ui, "Settings file");
        ui.add_space(6.0);
        ui.horizontal(|ui| {
            if push(ui, "Import", false) {
                let done = self.import(window);
                self.show_result(done);
            }
            if push(ui, "Export", false) {
                let done = self.export(window);
                self.show_result(done);
            }
            self.confirm_reset |= push(ui, "Reset", false);
        });
        status(ui, &self.settings_status);
    }

    /// A cancelled dialog has no message.
    fn show_result(&mut self, done: Result<Option<&str>, String>) {
        match done {
            Ok(None) => {}
            Ok(Some(message)) => self.settings_status = message.into(),
            Err(error) => self.settings_status = error,
        }
    }

    fn import(&mut self, window: &Window) -> Result<Option<&'static str>, String> {
        let Some(file) = file_dialog(window).pick_file() else {
            return Ok(None);
        };
        let settings = Settings::read(&file)?;
        settings.save()?;
        self.settings = settings;
        Ok(Some("Settings imported."))
    }

    fn export(&self, window: &Window) -> Result<Option<&'static str>, String> {
        let dialog = file_dialog(window).set_file_name(format!("{NAME}-settings.json"));
        let Some(file) = dialog.save_file() else {
            return Ok(None);
        };
        self.settings.write(&file)?;
        Ok(Some("Settings exported."))
    }

    fn reset_question(&mut self, ctx: &Context) {
        let answer = Modal::new(Id::unique("reset")).show(ctx, |ui| {
            ui.set_width(270.0);
            ui.label("Set everything back to how it was at first?");
            ui.add_space(12.0);
            ui.horizontal(|ui| (push(ui, "Reset", true), push(ui, "Cancel", false)))
                .inner
        });
        let (reset, cancel) = answer.inner;
        if reset {
            self.settings = Settings::default();
            let saved = self.settings.save().map(|()| Some("Settings reset."));
            self.show_result(saved);
        }
        if reset || cancel || answer.should_close() {
            self.confirm_reset = false;
        }
    }

    /// The picture and the text beside it, in the middle of the page. It scrolls when the text is taller.
    fn about_page(&mut self, ui: &mut Ui) {
        let id = Id::unique("about text height");
        let text: f32 = ui.data(|data| data.get_temp(id)).unwrap_or(0.0);
        let size = vec2(ui.available_width(), ui.available_height().max(text));
        // The picture gets smaller when the text beside it needs the room.
        let picture = (size.x - 252.0).clamp(64.0, 128.0);
        let scroll = ScrollArea::vertical().auto_shrink(false);
        scroll.show(ui, |ui| {
            ui.allocate_ui_with_layout(size, Layout::left_to_right(Align::Center), |ui| {
                ui.image((self.icon.id(), Vec2::splat(picture)));
                ui.add_space(16.0);
                ui.vertical(|ui| {
                    ui.add_space((size.y - text) / 2.0);
                    let used = ui.scope(|ui| self.about_text(ui)).response.rect.height();
                    if (used - text).abs() > 0.5 {
                        ui.data_mut(|data| data.insert_temp(id, used));
                        ui.ctx()
                            .request_discard("the height of the content changed");
                    }
                });
            });
        });
    }

    fn about_text(&mut self, ui: &mut Ui) {
        ui.spacing_mut().item_spacing.y = 6.0;
        ui.heading(format!("{NAME} ({})", platform()));
        ui.label(RichText::new(format!("v{VERSION}")).color(TEXT_SECONDARY));
        let project = format!("github.com/fosterbarnes/{NAME}");
        if link(ui, &project, fonts::normal(12.0)) {
            self.open(format!("https://{project}"));
        }
        let folders = [
            ("Install", install_folder()),
            ("Settings", settings_folder()),
        ];
        for (name, folder) in folders {
            if folder_row(ui, name, &folder) {
                self.open(folder);
            }
        }
        ui.horizontal(|ui| {
            ui.spacing_mut().item_spacing.x = 0.0;
            let text = RichText::new("made with <3 by ").font(fonts::code(14.0));
            ui.label(text.color(TEXT_SECONDARY));
            if link(ui, "fosterbarnes", fonts::code(14.0)) {
                self.open("https://github.com/fosterbarnes".into());
            }
        });
    }

    fn open(&mut self, place: String) {
        if let Err(error) = open::that_detached(place) {
            self.settings_status = error.to_string();
        }
    }
}

impl eframe::App for MainWindow {
    fn logic(&mut self, ctx: &Context, window: &mut Window) {
        if let Some(found) = self
            .checking
            .as_ref()
            .and_then(|answer| answer.try_recv().ok())
        {
            self.show_update(ctx, found);
        }
        // Remembered here, because the window is gone by the time the app closes.
        self.settings.page = Some(PAGES[self.page].into());
        if !self.settings.remember_window {
            (self.settings.left, self.settings.top) = (None, None);
        } else if let Some(window) = window.winit_window()
            && window.is_minimized() != Some(true)
            && !window.is_maximized()
            && let Ok(place) = window.outer_position()
        {
            (self.settings.left, self.settings.top) = (Some(place.x), Some(place.y));
        }
    }

    fn ui(&mut self, ui: &mut Ui, window: &mut Window) {
        let background = Frame::new().fill(colors::APP_BACKGROUND).inner_margin(12);
        CentralPanel::default().frame(background).show(ui, |ui| {
            ui.spacing_mut().item_spacing = vec2(8.0, 0.0);
            tabs(ui, &PAGES, &mut self.page);
            ui.add_space(10.0);
            let page = Frame::new()
                .fill(SURFACE_LOWERED)
                .stroke(Stroke::new(1.0, BORDER_SUBTLE))
                .corner_radius(4)
                .inner_margin(16);
            page.show(ui, |ui| {
                ui.set_min_size(ui.available_size());
                // Each page fades in when its tab is chosen.
                for (index, name) in PAGES.into_iter().enumerate() {
                    let id = Id::unique(name);
                    let shown = index == self.page;
                    let opacity = ui.ctx().animate_bool_with_time(id, shown, 0.18);
                    if !shown {
                        continue;
                    }
                    ui.set_opacity(opacity);
                    match name {
                        "Settings" => {
                            let scroll = ScrollArea::vertical().auto_shrink(false);
                            scroll.show(ui, |ui| self.settings_page(ui, window));
                        }
                        "About" => self.about_page(ui),
                        _ => {}
                    }
                }
            });
        });
        if self.confirm_reset {
            self.reset_question(ui.ctx());
        }
    }

    fn on_exit(&mut self, _gl: Option<&eframe::glow::Context>) {
        let _ = self.settings.save();
    }
}

fn file_dialog(window: &Window) -> rfd::FileDialog {
    rfd::FileDialog::new()
        .set_parent(window)
        .add_filter("Settings", &["json"])
}

fn platform() -> &'static str {
    match (std::env::consts::OS, std::env::consts::ARCH) {
        ("macos", "aarch64") => "Apple silicon",
        ("macos", _) => "Intel",
        (_, "x86_64") => "x64",
        (_, "aarch64") => "ARM64",
        (_, other) => other,
    }
}

fn install_folder() -> String {
    let app = std::env::current_exe().unwrap_or_default();
    app.parent().unwrap_or(&app).display().to_string()
}

fn settings_folder() -> String {
    let folder = app_settings::folder();
    // It has to exist before it can be opened.
    let _ = std::fs::create_dir_all(&folder);
    folder.display().to_string()
}
