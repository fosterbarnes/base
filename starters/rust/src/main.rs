#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod settings;
mod update;

use std::cell::RefCell;
use std::rc::Rc;

use rfd::{AsyncFileDialog, AsyncMessageDialog, MessageButtons, MessageDialogResult};
use settings::Settings;
use slint::winit_030::{WinitWindowAccessor, winit::window::Theme};
use slint::{CloseRequestResponse, ComponentHandle, PhysicalPosition};

slint::include_modules!();

const PAGES: [&str; 3] = ["Home", "Settings", "About"];

type Saved = Rc<RefCell<Settings>>;

fn main() -> Result<(), slint::PlatformError> {
    // The title bar is dark like the app, whatever Windows is set to.
    slint::BackendSelector::new()
        .with_winit_window_attributes_hook(|window| window.with_theme(Some(Theme::Dark)))
        .select()?;
    let window = MainWindow::new()?;
    let saved: Saved = Rc::new(RefCell::new(Settings::load()));
    window.set_version(env!("CARGO_PKG_VERSION").into());
    window.set_platform(
        match std::env::consts::ARCH {
            "x86_64" => "x64",
            "aarch64" => "ARM64",
            other => other,
        }
        .into(),
    );
    window.set_install_folder(install_folder().into());
    window.set_settings_folder(settings::folder().display().to_string().into());
    if let Some(page) = saved
        .borrow()
        .page
        .as_deref()
        .filter(|page| PAGES.contains(page))
    {
        window.set_page(page.into());
    }
    show_settings(&window, &saved.borrow());
    connect(&window, &saved);

    restore_position(&window, &saved.borrow());
    window.show()?;
    if saved.borrow().check_for_updates {
        find_update(&window, false);
    }
    slint::run_event_loop()?;
    window.hide()
}

fn install_folder() -> String {
    let app = std::env::current_exe().unwrap_or_default();
    app.parent().unwrap_or(&app).display().to_string()
}

fn connect(window: &MainWindow, saved: &Saved) {
    window.on_toggle_check_for_updates(change(window, saved, |settings| {
        settings.check_for_updates = !settings.check_for_updates;
    }));
    window.on_toggle_remember_window(change(window, saved, |settings| {
        settings.remember_window = !settings.remember_window;
    }));

    let weak = window.as_weak();
    window.on_check_now(move || find_update(&weak.unwrap(), true));
    window.on_import(file_action(window, saved, import));
    window.on_export(file_action(window, saved, export));
    window.on_reset(file_action(window, saved, reset));

    let weak = window.as_weak();
    window.on_open(move |place| {
        if let Err(error) = open_place(&place) {
            weak.unwrap().set_settings_status(error.into());
        }
    });

    let (weak, saved) = (window.as_weak(), saved.clone());
    window.window().on_close_requested(move || {
        let window = weak.unwrap();
        let mut settings = saved.borrow_mut();
        settings.page = Some(window.get_page().into());
        if !settings.remember_window {
            (settings.left, settings.top) = (None, None);
        } else if !window.window().is_minimized() && !window.window().is_maximized() {
            let place = window.window().position();
            (settings.left, settings.top) = (Some(place.x), Some(place.y));
        }
        let _ = settings.save();
        CloseRequestResponse::HideWindow
    });
}

fn show_settings(window: &MainWindow, settings: &Settings) {
    window.set_check_for_updates(settings.check_for_updates);
    window.set_remember_window(settings.remember_window);
}

fn change(window: &MainWindow, saved: &Saved, edit: fn(&mut Settings)) -> impl FnMut() + 'static {
    let (weak, saved) = (window.as_weak(), saved.clone());
    move || {
        let window = weak.unwrap();
        let mut settings = saved.borrow_mut();
        edit(&mut settings);
        show_settings(&window, &settings);
        window.set_settings_status(settings.save().err().unwrap_or_default().into());
    }
}

/// Runs a file action without freezing the window, then shows its message. A cancelled dialog has none.
fn file_action<F>(
    window: &MainWindow,
    saved: &Saved,
    action: fn(slint::WindowHandle, Saved) -> F,
) -> impl FnMut() + 'static
where
    F: Future<Output = Result<Option<&'static str>, String>> + 'static,
{
    let (weak, saved) = (window.as_weak(), saved.clone());
    move || {
        let (window, saved) = (weak.unwrap(), saved.clone());
        let task = async move {
            let handle = window.window().window_handle();
            match action(handle, saved.clone()).await {
                Ok(None) => return,
                Ok(Some(message)) => window.set_settings_status(message.into()),
                Err(error) => window.set_settings_status(error.into()),
            }
            show_settings(&window, &saved.borrow());
        };
        slint::spawn_local(task).expect("the window is open, so the event loop runs");
    }
}

fn file_dialog(window: &slint::WindowHandle) -> AsyncFileDialog {
    AsyncFileDialog::new()
        .set_parent(window)
        .add_filter("Settings", &["json"])
}

async fn import(window: slint::WindowHandle, saved: Saved) -> Result<Option<&'static str>, String> {
    let Some(file) = file_dialog(&window).pick_file().await else {
        return Ok(None);
    };
    let settings = Settings::read(file.path())?;
    settings.save()?;
    saved.replace(settings);
    Ok(Some("Settings imported."))
}

async fn export(window: slint::WindowHandle, saved: Saved) -> Result<Option<&'static str>, String> {
    let Some(file) = file_dialog(&window)
        .set_file_name("starter-settings.json")
        .save_file()
        .await
    else {
        return Ok(None);
    };
    saved.borrow().write(file.path())?;
    Ok(Some("Settings exported."))
}

async fn reset(window: slint::WindowHandle, saved: Saved) -> Result<Option<&'static str>, String> {
    let question = AsyncMessageDialog::new()
        .set_parent(&window)
        .set_title("starter")
        .set_description("Set everything back to how it was at first?")
        .set_buttons(MessageButtons::OkCancel);
    if question.show().await != MessageDialogResult::Ok {
        return Ok(None);
    }
    let settings = Settings::default();
    settings.save()?;
    saved.replace(settings);
    Ok(Some("Settings reset."))
}

/// At startup only a new version is worth a message.
fn find_update(window: &MainWindow, asked: bool) {
    window.set_checking(true);
    window.set_update_available(false);
    window.set_update_status(if asked { "Checking..." } else { "" }.into());
    let weak = window.as_weak();
    std::thread::spawn(move || {
        let found = update::find_newer(env!("CARGO_PKG_VERSION"));
        let _ = weak.upgrade_in_event_loop(move |window| {
            window.set_checking(false);
            window.set_update_available(matches!(found, Ok(Some(_))));
            let message = match found {
                Ok(Some(newer)) => format!("Version {newer} is available."),
                Ok(None) if asked => "This is the latest version.".into(),
                Err(error) if asked => error,
                _ => String::new(),
            };
            window.set_update_status(message.into());
        });
    });
}

/// The window doesn't exist until the event loop runs, and only then are the screens known.
fn restore_position(window: &MainWindow, settings: &Settings) {
    let (true, Some(left), Some(top)) = (settings.remember_window, settings.left, settings.top)
    else {
        return;
    };
    window
        .window()
        .set_position(PhysicalPosition::new(left, top));
    let (weak, settings) = (window.as_weak(), settings.clone());
    let task = async move {
        let Some(window) = weak.upgrade() else { return };
        let Ok(native) = window.window().winit_window().await else {
            return;
        };
        let screens: Vec<_> = native
            .available_monitors()
            .map(|screen| (screen.position().into(), screen.size().into()))
            .collect();
        // The screen it was on may be gone.
        if settings.position(screens.iter().copied()).is_none()
            && let Some(((x, y), _)) = screens.first()
        {
            window
                .window()
                .set_position(PhysicalPosition::new(x + 100, y + 100));
        }
    };
    slint::spawn_local(task).expect("the app runs on the main thread");
}

fn open_place(place: &str) -> Result<(), String> {
    let target = match place {
        "release" => update::RELEASE_PAGE.into(),
        "project" => "https://github.com/fosterbarnes/starter".into(),
        "author" => "https://github.com/fosterbarnes".into(),
        "install" => install_folder(),
        _ => {
            let folder = settings::folder();
            std::fs::create_dir_all(&folder).map_err(|error| error.to_string())?;
            folder.display().to_string()
        }
    };
    open::that_detached(target).map_err(|error| error.to_string())
}
