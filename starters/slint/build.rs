// Compiles the windows, and gives the exe its version and icon.
use slint_build::CompilerConfiguration;

fn main() {
    println!("cargo:rerun-if-changed=VERSION");
    println!("cargo:rerun-if-changed=res/icon/icon.ico");
    let version = std::fs::read_to_string("VERSION").expect("VERSION is missing");
    let version = version.trim();
    println!("cargo:rustc-env=APP_VERSION={version}");

    let style = CompilerConfiguration::new().with_style("fluent-dark".into());
    slint_build::compile_with_config("src/windows/main_window.slint", style).unwrap();

    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        let number = version.split('.').fold(0, |number, part| {
            (number << 16) | part.parse::<u64>().expect("VERSION should look like 1.2.3")
        }) << 16;
        winresource::WindowsResource::new()
            .set_icon("res/icon/icon.ico")
            .set("FileVersion", version)
            .set("ProductVersion", version)
            .set_version_info(winresource::VersionInfo::FILEVERSION, number)
            .set_version_info(winresource::VersionInfo::PRODUCTVERSION, number)
            .compile()
            .unwrap();
    }
}
