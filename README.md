# base

Create an independent Windows desktop project from a WPF, C++, Rust or Tauri starter. Each project keeps its own scripts and can build without this repository. Commands and config stay in `scripts/`, with supporting code in `scripts/helpers/`. Customize the generated `AGENTS.md` for the project.

## Create a project

From the root of base, run PowerShell 7 with a starter and a new folder.

```powershell
./starters/newProject.ps1 wpf ../my-app
Set-Location ../my-app
./scripts/run.ps1
```

Use `cpp`, `rust` or `tauri` in place of `wpf` for the other frameworks. The folder name becomes the project name. See [project setup](docs/IMPORT.md) for the next steps.

Every starter opens with the same three tabs in the shared dark theme:

- **Home** is where the app goes. In WPF it is **Scripts**, a list of buttons that run the project's scripts.
- **Settings** has an update check, which stays off until it is turned on, and Import, Export and Reset for the settings file.
- **About** shows the version, the links and the install and settings folders.

For a fresh local install, run `./scripts/pack.ps1` and open `publish/`. See [build targets](docs/SCRIPTS.md#local-builds) for more options.

## Requirements

- WPF uses the .NET 10 SDK. The generated app needs the .NET 10 Desktop Runtime.
- C++ uses Visual Studio 2026 with C++ tools.
- Rust uses Cargo and the Windows MSVC toolchain. Tauri also needs Node.js and npm.
- For both Windows targets, install the x64 and arm64 tools for your framework.
- Packaging requires Inno Setup 6.7 or newer. GitHub publication also needs Git and the GitHub CLI.

## Compare an existing project

For first-time adoption on an existing app or fork, or to update an earlier setup, run `./compareProject.ps1 ../my-app` from this checkout for a read-only assessment. Use `-PassThru` for complete, structured findings. Follow the [migration guide](docs/MIGRATION.md) to preserve custom behavior, snapshot affected files and verify changes.

## Work on base

The root [scripts](scripts) manage this repository. [Common files](starters/common) and the chosen framework supply the remaining app files. Generate a project before running its scripts.

```powershell
./starters/testAlignment.ps1
./starters/testStarters.ps1 -FoundationOnly
./starters/testStarters.ps1 -Starter wpf
./starters/testStarters.ps1
```

The quick test covers layout, version changes, target selection, filenames and package rollback without compilers. The full suite checks and packages generated applications. Run `./scripts/testScripts.ps1` separately inside a generated app for the isolated Git regression suite.

See the [script guide](docs/SCRIPTS.md), [theme](docs/THEMING.md), [README guide](docs/READMEGUIDE.md) and [template](docs/READMETEMPLATE.md).
