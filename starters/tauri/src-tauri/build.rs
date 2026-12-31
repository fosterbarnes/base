// Tauri wants the version in its own files. This gives it the one from VERSION.
fn main() {
    println!("cargo:rerun-if-changed=../VERSION");
    let version = std::fs::read_to_string("../VERSION").expect("VERSION is missing");
    let version = version.trim();
    let config = format!(r#"{{"version":"{version}"}}"#);
    println!("cargo:rustc-env=APP_VERSION={version}");
    println!("cargo:rustc-env=TAURI_CONFIG={config}");
    // Nothing else is running yet, which is what makes this safe.
    unsafe { std::env::set_var("TAURI_CONFIG", config) };
    tauri_build::build();
}
