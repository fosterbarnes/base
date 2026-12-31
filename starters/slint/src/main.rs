#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod helpers {
    pub mod app_settings;
    pub mod update_check;
}
mod windows {
    pub mod main_window;
}

fn main() -> Result<(), slint::PlatformError> {
    windows::main_window::run()
}
