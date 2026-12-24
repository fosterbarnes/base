# base

The starting point for the user's new projects: a small working WPF app, starters for Rust, C++ and Tauri, the PowerShell build and release scripts every project shares, and the shared script and theming guides. It should stay a simple system that just works, small enough to copy and adapt in one sitting. Anything wrong here gets copied into every later project, so keep it minimal and correct.

This repo is public: nothing private goes in it.

## Layout

- `src\base\`: the sample app, a launcher with a button for each script. `src\baseUpdater\` links the app's theme files and title-bar helper instead of copying them.
- `starters\`: only what differs from the main app. `newProject.ps1` adds the shared scripts, installer and icons, so those are never copied into a starter.
- `src\.md\`: the shared guides. Other projects link to these instead of keeping copies.
  - `SCRIPTS.md`: read before changing anything in a `.scripts` folder.
  - `THEMING.md`: read before changing how an app looks.
  - `IMPORT.md`: how to start a project from `base`, or bring its scripts into an existing one.
  - `READMEGUIDE.md` and `READMETEMPLATE.md`: how project READMEs are laid out.

## Build, test, run

- Run: `.scripts\.run.ps1`. Build: `.scripts\build.ps1`. Checks and a full build with installers: `.scripts\prePush.ps1`.
- The app has no tests. `.scripts\testScripts.ps1` tests pushing and releasing, and takes under a minute.
- After changing a starter or a shared script, also run `starters\testStarters.ps1`. It takes several minutes, so it isn't part of a push or release.
- `base.sln` only defines `Any CPU`, so build a platform through the csproj (`-p:Platform=x64`), as `.run.ps1` does. `dotnet build base.sln -p:Platform=x64` fails with MSB4126.
- Published builds are framework-dependent: target machines need the .NET 10 Desktop Runtime.

## Project rules

- Windows first: get an app solid in WPF, then port it to Avalonia if it needs other platforms. Keep those platforms in mind at each step.
- WPF only here: no Avalonia packages or AXAML.
- The theme in `src\base\theme\` is a trimmed copy of [brownNote](https://github.com/fosterbarnes/brownNote)'s.
- `MaterialDesignThemes` is here only for its `PackIcon` icons. Don't merge its theme dictionaries: the app styles its own controls.
- The version only changes through `newVersion.ps1`, for a release the user asked for.
- The scripts marked "the same in every project" can't mention `base`: anything about this project goes in `project.ps1`.
- When a script in `.scripts` changes what `SCRIPTS.md` says about it, update the guide too: other projects read it.
