#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod helpers {
    pub mod app_settings;
    pub mod update_check;
}
mod theme {
    pub mod colors;
    pub mod controls;
    pub mod fonts;
}
mod windows {
    pub mod main_window;
}

fn main() {
    if let Err(error) = windows::main_window::run() {
        // Without a window, a message is the only sign of life.
        rfd::MessageDialog::new()
            .set_level(rfd::MessageLevel::Error)
            .set_title(env!("CARGO_PKG_NAME"))
            .set_description(format!("The window could not be opened. {error}"))
            .show();
        std::process::exit(1);
    }
}
