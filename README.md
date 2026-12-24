# base

Base starting state for a few different types of apps:
- C# WPF .NET 10 (default; the sample app)
- Rust, C++ and Tauri (`starters/`: a small app each, on the same scripts)
- Anything else, by copying the scripts

This project relies on simple pwsh scripts in `.scripts/` to perform various repo actions:
- `project.ps1`: what is different about this project
- `.run.ps1`: build and launch the app
- `build.ps1`, `buildInstaller.ps1`, `buildUpdater.ps1`: build the app, installer, and updater
- `newVersion.ps1`: bump `.version/version`
- `prePush.ps1`: checks, the download buttons below, and a full build
- `push.ps1`: commit and push
- `agentPush.ps1`: the same for an agent, with checks
- `pushRelease.ps1`: build, verify and publish a GitHub release
- `testScripts.ps1`: test pushing and releasing without touching GitHub

Includes theming, scripting, and agent guidelines.

## Start a project

```powershell
.\starters\newProject.ps1 rust ..\my-app
```

Also `cpp` and `tauri`. For a WPF app, see [IMPORT.md](src/.md/IMPORT.md).

## Requirements

- .NET 10 SDK
- PowerShell 7
- Inno Setup 6 for installers
- GitHub CLI for release scripts
- ImageMagick (`magick`) for installer icon helpers
- For the starters: Rust, Visual Studio 2026 with C++, or Rust and Node.js for Tauri

## Versioning

- Semantic version: `.version/version`
- Next commit message: `commit.md` (local, not committed)
- Next release notes: `release.md` (local, not committed)

## Agent Docs

- [AGENTS.md](AGENTS.md): agent rules and stack guidelines
- [SCRIPTS.md](src/.md/SCRIPTS.md): PowerShell script guide
- [THEMING.md](src/.md/THEMING.md): colors and theming
- [IMPORT.md](src/.md/IMPORT.md): start a project from `base`, or import it into an existing one
- [READMEGUIDE.md](src/.md/READMEGUIDE.md): README rules for new projects
- [READMETEMPLATE.md](src/.md/READMETEMPLATE.md): starting README for new projects

## Downloads

<!-- Quick Reference -->
<table border="0">
<tbody>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/base/releases/download/v0.1.0/base_v0.1.0_windows-x64.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/x64Installer.svg" width="180" height="auto" alt="Windows x64 installer"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/base/releases/download/v0.1.0/base_v0.1.0_windows-arm64.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/arm64.svg" width="180" height="auto" alt="Windows arm64 installer"/></a></td>
</tr>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/base/releases/download/v0.1.0/base_v0.1.0_windows-x64.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/x64Portable.svg" width="180" height="auto" alt="Windows x64 portable ZIP"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/base/releases/download/v0.1.0/base_v0.1.0_windows-arm64.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/arm64Portable.svg" width="180" height="auto" alt="Windows arm64 portable ZIP"/></a></td>
</tr>
</tbody>
</table>
<!-- End Quick Reference -->

## Screenshots

![1](./.res/scr/1.png)

![2](./.res/scr/2.png)
