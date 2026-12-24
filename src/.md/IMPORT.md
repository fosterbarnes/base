# Starting a project from `base`

For a new project, or for bringing the shared scripts into an existing one. Use a local clone of `base`, or https://github.com/fosterbarnes/base.

## A new Rust, C++ or Tauri app

```powershell
.\starters\newProject.ps1 rust ..\my-app
```

This makes a small app that already builds, runs, installs and releases, named after its folder. Each starter is one plain window, without a theme or anything else to take out. Next:

1. `git init`, and add `https://github.com/fosterbarnes/<name>` as `origin`. If the repo has another name than the app, set `$repoName` in `.scripts\project.ps1`.
2. Replace `.res\icon\icon.png` and make the other icons again: see "Installer and icons" in `SCRIPTS.md`.
3. Finish `README.md`, following `READMEGUIDE.md`.
4. Write `AGENTS.md`, as below.

## A new WPF app

Copy `.scripts\`, `.installer\`, `.res\icon\`, `.version\`, `.gitignore`, `LICENSE`, `base.sln`, `src\Directory.Build.props` and `src\base\`, and rename `base` everywhere. Copy `src\baseUpdater\` too if it will have an updater. If not, take it out of the solution, `project.ps1`, `build.ps1` and `prePush.ps1`, and delete `buildUpdater.ps1`.

Give `project.ps1` a new `$appId` from `New-Guid`: with a reused one, Windows treats the two apps as the same program. The README starts from `READMETEMPLATE.md`. Then follow the steps above.

## An existing project

It keeps its own source, README and version history.

1. Copy the shared scripts, listed in `SCRIPTS.md`, and `.installer\installer.iss` if it ships an installer. Without releases, `scriptHelper.ps1`, `push.ps1` and `agentPush.ps1` are enough.
2. Write `project.ps1`, `.run.ps1`, `build.ps1` and `prePush.ps1` for the tool it uses, starting from `base` or the closest starter. Keep the `AppId` its installer already has.
3. Put the current version in `.version\version`, and list any other file that holds it in `$versionFiles`.
4. Copy the last part of `.gitignore`, with `commit.md`, `release.md` and `releaseState.json`. The scripts refuse to run without it. In a public repo, also ignore agent docs that shouldn't be public.
5. Remove what this replaces: `agentPush.json`, `updateReadme.ps1`, `versionTag`, `versionBuild` and any use of `buildNotes.txt`.
6. Run `testScripts.ps1`, then `prePush.ps1`.

Ask before restructuring its README.

## All of them

- Don't copy `AGENTS.md`, `starters\` or anything in `src\.md\`. Projects link to the guides here, so there is one copy to keep right.
- A new project starts at `v0.1.0`. Push once before the first release. That release can keep the version it has.
- Windows builds are x64 and arm64. Set `$architectures` in `project.ps1` for anything else.
- Another stack works the same way: C# without UI (`net10.0`), Avalonia for a WPF app that needs other platforms, or a PowerShell project whose `.run.ps1` starts the main script.

## Write `AGENTS.md`

Write only what an agent with the user's shared rules couldn't work out from the code. Leave out any section or line with nothing to say.

```markdown
# <project>

<What it is, and what the user wants it to be. Ask the user for the second part.>

## Layout

- <What the file tree doesn't make obvious.>
- Script guide: `..\base\src\.md\SCRIPTS.md` (or https://github.com/fosterbarnes/base/blob/main/src/.md/SCRIPTS.md)
- Theming guide: `..\base\src\.md\THEMING.md` (or https://github.com/fosterbarnes/base/blob/main/src/.md/THEMING.md)

## Build, test, run

- <Commands, and what isn't obvious about them.>

## Project rules

- <What must not change, the user's decisions, and exceptions to the shared rules, each with its reason.>

## Notes

- <Traps and facts that cost someone time to learn.>
```
