#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod settings;
mod update;

use std::sync::Mutex;

use rfd::{AsyncFileDialog, AsyncMessageDialog, MessageButtons, MessageDialogResult};
use serde::Serialize;
use settings::Settings;
use tauri::{Manager, PhysicalPosition, State, WebviewWindow, WindowEvent};

type Saved<'a> = State<'a, Mutex<Settings>>;

#[derive(Serialize)]
struct About {
    version: &'static str,
    platform: &'static str,
    install: String,
    settings: String,
}

fn install_folder() -> String {
    let app = std::env::current_exe().unwrap_or_default();
    app.parent().unwrap_or(&app).display().to_string()
}

#[tauri::command]
fn about() -> About {
    About {
        version: env!("CARGO_PKG_VERSION"),
        platform: match std::env::consts::ARCH {
            "x86_64" => "x64",
            "aarch64" => "ARM64",
            other => other,
        },
        install: install_folder(),
        settings: settings::folder().display().to_string(),
    }
}

#[tauri::command]
fn load_settings(saved: Saved) -> Settings {
    saved.lock().unwrap().clone()
}

/// Saves what the page can change. The window position stays as it was.
#[tauri::command]
fn save_settings(
    saved: Saved,
    check_for_updates: bool,
    remember_window: bool,
    page: String,
) -> Result<(), String> {
    let mut settings = saved.lock().unwrap();
    settings.check_for_updates = check_for_updates;
    settings.remember_window = remember_window;
    settings.page = Some(page);
    settings.save()
}

fn file_dialog(window: &WebviewWindow) -> AsyncFileDialog {
    AsyncFileDialog::new()
        .set_parent(window)
        .add_filter("Settings", &["json"])
}

/// The message to show, or nothing when the dialog was cancelled.
#[tauri::command]
async fn import_settings(
    window: WebviewWindow,
    saved: Saved<'_>,
) -> Result<Option<String>, String> {
    let Some(file) = file_dialog(&window).pick_file().await else {
        return Ok(None);
    };
    let settings = Settings::read(file.path())?;
    settings.save()?;
    *saved.lock().unwrap() = settings;
    Ok(Some("Settings imported.".into()))
}

#[tauri::command]
async fn export_settings(
    window: WebviewWindow,
    saved: Saved<'_>,
) -> Result<Option<String>, String> {
    let Some(file) = file_dialog(&window)
        .set_file_name("starter-settings.json")
        .save_file()
        .await
    else {
        return Ok(None);
    };
    saved.lock().unwrap().write(file.path())?;
    Ok(Some("Settings exported.".into()))
}

#[tauri::command]
async fn reset_settings(window: WebviewWindow, saved: Saved<'_>) -> Result<Option<String>, String> {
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
    *saved.lock().unwrap() = settings;
    Ok(Some("Settings reset.".into()))
}

#[tauri::command]
async fn find_update() -> Result<Option<String>, String> {
    tauri::async_runtime::spawn_blocking(|| update::find_newer(env!("CARGO_PKG_VERSION")))
        .await
        .map_err(|error| error.to_string())?
}

/// The page can only open these.
#[tauri::command]
fn open_place(place: &str) -> Result<(), String> {
    let target = match place {
        "release" => update::RELEASE_PAGE.into(),
        "project" => "https://github.com/fosterbarnes/starter".into(),
        "author" => "https://github.com/fosterbarnes".into(),
        "install" => install_folder(),
        "settings" => {
            let folder = settings::folder();
            std::fs::create_dir_all(&folder).map_err(|error| error.to_string())?;
            folder.display().to_string()
        }
        _ => return Err(format!("Unknown place {place}.")),
    };
    open::that_detached(target).map_err(|error| error.to_string())
}

fn main() {
    tauri::Builder::default()
        .setup(|app| {
            let settings = Settings::load();
            let window = app
                .get_webview_window("main")
                .expect("the main window is in tauri.conf.json");
            let screens = window.available_monitors()?;
            let screens = screens.iter().map(|screen| {
                let (place, size) = (screen.position(), screen.size());
                ((place.x, place.y), (size.width, size.height))
            });
            if let Some((left, top)) = settings.position(screens) {
                window.set_position(PhysicalPosition::new(left, top))?;
            }
            app.manage(Mutex::new(settings));
            window.show()?;
            Ok(())
        })
        .on_window_event(|window, event| {
            if let WindowEvent::CloseRequested { .. } = event {
                let saved: Saved = window.state();
                let mut settings = saved.lock().unwrap();
                let normal = !window.is_minimized().unwrap_or(false)
                    && !window.is_maximized().unwrap_or(false);
                if !settings.remember_window {
                    (settings.left, settings.top) = (None, None);
                } else if let (true, Ok(place)) = (normal, window.outer_position()) {
                    (settings.left, settings.top) = (Some(place.x), Some(place.y));
                }
                let _ = settings.save();
            }
        })
        .invoke_handler(tauri::generate_handler![
            about,
            load_settings,
            save_settings,
            import_settings,
            export_settings,
            reset_settings,
            find_update,
            open_place
        ])
        .run(tauri::generate_context!())
        .expect("the app could not start");
}
