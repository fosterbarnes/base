# base

The projects I start my apps from: WPF for Windows apps in C#, Slint for small Rust tools, egui for Rust apps on Windows, Mac and Linux, and Tauri for Rust apps with rich content. Each one opens as a small dark app with three tabs, and comes with scripts to build, package and release it.

## Start a project

Use PowerShell 7. The new folder's name becomes the app's name.

```powershell
./starters/newProject.ps1 wpf ../my-app
cd ../my-app
./scripts/_run.ps1
```

Use `slint`, `egui` or `tauri` instead of `wpf` for the others. Every script explains itself with `-Help`.

## What you need

- **WPF:** the .NET 10 SDK
- **Slint:** Rust and the Visual Studio C++ tools
- **egui:** the same as Slint. Its Mac and Linux downloads are built over SSH on a Mac and on a Linux computer with podman. `scripts/core/remoteHelper.ps1` shows how to set those up.
- **Tauri:** the same as Slint, plus Node.js
- **To make installers:** Inno Setup 6.7 or newer
- **To make GitHub releases:** the GitHub CLI

The look these apps share is in the [theming guide](docs/THEMING.md).
