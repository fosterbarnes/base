# base

A public project generator. Keep private settings, machine details and local overrides out of this repository and generated projects.

## Layout

- `scripts/` manages base itself. The generator copies agentPush, bump, push and scriptHelper by name. Keep config.ps1 declarative. Keep commands directly in scripts/ and implementation files in scripts/helpers/. Put project behavior in run, check, build and pack, with shared compiler functions in buildHelper.ps1.
- `starters/common/` contains app-only shared scripts, resources and the installer. WPF, C++, Rust and Tauri supply their own files. The generator combines framework build helpers with common/buildSupport.ps1. Keep the explicit inputs in newProject.ps1 current.
- The starters share one design: the same tabs, settings file format and update check. Change all four together. Rust and Tauri share `starters/common/rust/`, which the generator copies into both.
- `docs/` contains the shared guides. Read [SCRIPTS.md](docs/SCRIPTS.md) before changing scripts and [THEMING.md](docs/THEMING.md) before UI changes. Keep the guides current and retain the old src/.md links for existing projects.
- [IMPORT.md](docs/IMPORT.md) covers setup and migration. [READMEGUIDE.md](docs/READMEGUIDE.md) and [READMETEMPLATE.md](docs/READMETEMPLATE.md) cover project documentation.
- For alignment work, follow [MIGRATION.md](docs/MIGRATION.md) and run ./starters/testAlignment.ps1. Keep compareProject.ps1 read-only. Do not copy snapshotProject.ps1 into apps.

## Build, test, run

- Generate a disposable app with `./starters/newProject.ps1 wpf ../my-app` and run `./scripts/run.ps1` inside it. The template directories are inputs, not standalone projects.
- Run `./starters/testStarters.ps1 -FoundationOnly` for quick checks. After a starter or shared script change run the full `./starters/testStarters.ps1` suite. The separate `./scripts/testScripts.ps1` in a generated app tests Git workflows with a local remote and fake GitHub.
- WPF builds use the csproj with `-p:Platform=x64` or arm64. The solution only defines Any CPU. The empty updater prototype is excluded from generated apps. Use MaterialDesignThemes only for PackIcon. Keep this starter WPF-only.

## Project rules

- Change the root VERSION only for a requested version change. Use scripts/bump.ps1. Never publish base as an application.
- Keep changes to generated applications independent of their source templates. Review existing project differences before migrating any scripts.
- **TODO - Light mode.** Keep starters dark only until a light palette is defined in [the theming guide](docs/THEMING.md) and tested.
