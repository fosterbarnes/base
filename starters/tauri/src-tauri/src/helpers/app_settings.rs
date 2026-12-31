//! Everything the app remembers. It is one file, so Import and Export are copies of it.
use std::path::{Path, PathBuf};
use std::{env, fs, io};

use serde::{Deserialize, Serialize};

const APP: &str = "starter";
const FORMAT: u32 = 1;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Settings {
    // Both are required, so a file from another app isn't taken for this one's.
    app: String,
    format: u32,
    #[serde(default)]
    pub check_for_updates: bool,
    #[serde(default = "yes")]
    pub remember_window: bool,
    pub page: Option<String>,
    pub left: Option<i32>,
    pub top: Option<i32>,
}

fn yes() -> bool {
    true
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            app: APP.into(),
            format: FORMAT,
            check_for_updates: false,
            remember_window: true,
            page: None,
            left: None,
            top: None,
        }
    }
}

/// `APP_DATA_DIR` keeps tests away from the real settings.
pub fn folder() -> PathBuf {
    match env::var_os("APP_DATA_DIR").filter(|folder| !folder.is_empty()) {
        Some(folder) => folder.into(),
        None => dirs::data_local_dir().unwrap_or_default().join(APP),
    }
}

impl Settings {
    pub fn load() -> Self {
        Self::load_from(&folder().join("settings.json"))
    }

    fn load_from(path: &Path) -> Self {
        if !path.exists() {
            return Self::default();
        }
        Self::read(path).unwrap_or_else(|_| {
            // Keep a file that can't be read, so the next save doesn't erase it.
            let _ = fs::rename(path, path.with_extension("json.bad"));
            Self::default()
        })
    }

    /// Reads a settings file. The error is a message for the user.
    pub fn read(path: &Path) -> Result<Self, String> {
        let text = fs::read_to_string(path).map_err(|error| match error.kind() {
            io::ErrorKind::InvalidData => "That file is not a settings file.".into(),
            _ => format!("Can't read the file. {error}"),
        })?;
        let value: serde_json::Value =
            serde_json::from_str(&text).map_err(|_| "That file is not a settings file.")?;
        if value["app"] != APP {
            return Err(format!("That file has no {APP} settings."));
        }
        if value["format"]
            .as_u64()
            .is_none_or(|format| !(1..=u64::from(FORMAT)).contains(&format))
        {
            return Err(format!("That file is from a newer version of {APP}."));
        }
        serde_json::from_value(value).map_err(|_| "That file is not a settings file.".into())
    }

    pub fn save(&self) -> Result<(), String> {
        self.write(&folder().join("settings.json"))
    }

    /// Writes a new file and swaps it in, so a crash never leaves half a file.
    pub fn write(&self, path: &Path) -> Result<(), String> {
        let write = || {
            fs::create_dir_all(path.parent().unwrap_or(Path::new("")))?;
            let draft = path.with_extension("json.new");
            fs::write(&draft, serde_json::to_string_pretty(self)?)?;
            fs::rename(&draft, path)
        };
        write().map_err(|error: io::Error| format!("Can't save the settings. {error}"))
    }

    /// The saved position, when it is on one of the screens. The one it was on may be gone.
    pub fn position(
        &self,
        screens: impl IntoIterator<Item = ((i32, i32), (u32, u32))>,
    ) -> Option<(i32, i32)> {
        let (left, top) = (self.left?, self.top?);
        let on_screen = screens.into_iter().any(|((x, y), (width, height))| {
            let (x, y) = (i64::from(x), i64::from(y));
            // Enough of the title bar has to be reachable to drag it.
            (x - 100..x + i64::from(width) - 100).contains(&i64::from(left))
                && (y..y + i64::from(height) - 40).contains(&i64::from(top))
        });
        (self.remember_window && on_screen).then_some((left, top))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn file(name: &str) -> PathBuf {
        let folder = env::temp_dir().join(format!("{APP}-settings-{}-{name}", std::process::id()));
        let _ = fs::remove_dir_all(&folder);
        folder.join("settings.json")
    }

    #[test]
    fn saves_and_loads() {
        let path = file("saves");
        assert_eq!(Settings::load_from(&path), Settings::default());
        let settings = Settings {
            check_for_updates: true,
            left: Some(-5),
            ..Settings::default()
        };
        settings.write(&path).unwrap();
        settings.write(&path).unwrap();
        assert_eq!(Settings::load_from(&path), settings);
    }

    #[test]
    fn keeps_a_damaged_file() {
        let path = file("damaged");
        Settings::default().write(&path).unwrap();
        fs::write(&path, "{broken").unwrap();
        assert_eq!(Settings::load_from(&path), Settings::default());
        assert_eq!(
            fs::read_to_string(path.with_extension("json.bad")).unwrap(),
            "{broken"
        );
    }

    #[test]
    fn refuses_other_files() {
        let path = file("other");
        Settings::default().write(&path).unwrap();
        for (text, message) in [
            ("hello", "not a settings file"),
            (r#"{"app":"other","format":1}"#, "has no"),
            (&format!(r#"{{"app":"{APP}","format":2}}"#), "newer version"),
        ] {
            fs::write(&path, text).unwrap();
            assert!(
                Settings::read(&path).unwrap_err().contains(message),
                "{text}"
            );
        }
    }

    #[test]
    fn ignores_a_missing_screen() {
        let screen = [((0, 0), (1920, 1080))];
        let at = |left, top| Settings {
            left: Some(left),
            top: Some(top),
            ..Settings::default()
        };
        assert_eq!(at(100, 100).position(screen), Some((100, 100)));
        assert_eq!(at(2500, 100).position(screen), None);
        assert_eq!(
            Settings {
                remember_window: false,
                ..at(100, 100)
            }
            .position(screen),
            None
        );
    }
}
