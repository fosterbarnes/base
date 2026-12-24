# Script guide

How the PowerShell scripts in `.scripts` fit together, for every project built on `base`. The scripts in [`base\.scripts`](https://github.com/fosterbarnes/base/tree/main/.scripts) are the reference: copy from them, and read them for details. This guide only covers what they don't show. Where a project's `AGENTS.md` differs, it wins.

**Older projects.** A project without `.scripts\project.ps1` hasn't been moved to these scripts yet. There, go by its own scripts and `AGENTS.md`: it may still use `buildNotes.txt`, `versionTag`, `agentPush.json` or `closeOut 0`. Don't mix the two or update one as a side effect of other work.

## The scripts

| Script | Job |
| --- | --- |
| `project.ps1` | What is different about this project: names, `AppId`, platforms, version files, and how it builds. |
| `.run.ps1` | Daily development: makes a debug build and runs it. `r` or Up rebuilds and restarts, `q` quits. |
| `build.ps1` | Release builds in `publish\build\<architecture>`. |
| `buildUpdater.ps1` | Adds the updater to those builds. Only where a project has one. |
| `prePush.ps1` | The checks a release has to pass, the README buttons, then the installers and ZIPs. `-ChecksOnly` stops after the README. |
| `buildInstaller.ps1` | Runs `build.ps1`, then makes an installer and a portable ZIP per architecture. |
| `newVersion.ps1` | Bumps the version everywhere it is written. |
| `push.ps1` | Commits everything and pushes, for the user. |
| `agentPush.ps1` | The same for an agent, with checks. `-Release` releases, `-DryRun` only shows what would happen. Run only through the `agent-push` skill. |
| `pushRelease.ps1` | Builds the pushed commit and publishes it as a GitHub release. |
| `scriptHelper.ps1`, `releaseHelper.ps1` | Shared functions. |
| `testScripts.ps1` | Tests pushing and releasing in a throwaway repo with a fake GitHub. |

The scripts from `buildInstaller.ps1` down are the same in every project. Don't change them in one project: change them in `base`, run `testScripts.ps1`, and copy them over. The ones above it are the project's own.

A project without releases only has `project.ps1`, `scriptHelper.ps1`, `push.ps1` and `agentPush.ps1`, and needs no version. A project without an app leaves out `.run.ps1` and the build scripts too. Leave a script out when it has nothing to do, instead of stubbing it.

## Releases

An agent runs `newVersion.ps1`, writes the two drafts, and runs `agentPush.ps1 -Release`. By hand it is `newVersion.ps1`, `prePush.ps1 -ChecksOnly`, `push.ps1`, then `pushRelease.ps1`.

Checks, README, commit, build, push, publish: in that order, so nothing is committed before the checks pass and the downloads come from the exact commit that is released. Set `$buildBeforeCommit = $true` in `project.ps1` to build before the commit instead.

- `commit.md` is the next commit message and `release.md` the public release notes. Both sit in the project root, are ignored by Git, and are deleted once used.
- `.scripts\releaseState.json` is an unfinished release. Run the same command again to continue it. Don't delete it to get past an error: it is how the scripts know which tag and draft are theirs.
- The files go up as a draft and are compared with the ones on this PC before it is published. A published release is never edited, and a tag is never moved.
- `$versionFiles` in `project.ps1` lists other files that hold the version, such as `Cargo.toml`. `.version\version` is the one that counts.
- `$downloads` lists the files in a release. Leave it out for an installer and a ZIP per architecture. To add more, such as a macOS build, use `@(getWindowsDownloads) + @{ File = ...; Button = ...; Label = ...; Row = 3 }`, and have `buildInstaller.ps1` make them. The images are in [res/btn](https://github.com/fosterbarnes/res/tree/main/btn).

## `.run.ps1`

`runApp` in `scriptHelper.ps1` does the work. A copy that was already open, such as the installed one, stays open until the build works, and is opened again after `q`. It is asked to close first, so an app can still save its work.

An app that has to run as administrator needs `.run.ps1` to start itself again with `Start-Process pwsh -Verb RunAs` before it calls `runApp`.

## Closing windows: `closeOut`

A window that was opened only for a script closes when it's done, however it was opened. A terminal that was already open never does, and neither does anything an agent runs.

- After loading `scriptHelper.ps1`: `trap { closeOut $_; break }`. An error stays on screen until Enter.
- Last line: `closeOut`, which counts down from 3. `closeOut -Seconds 0` closes right away.
- Not after help, which has to stay readable. Shortcuts use `pwsh -NoProfile -NoExit -File <script>` for that reason.

A script inside another script doesn't close anything, so no flag is needed for that.

## Conventions

- Keep the names above in every project. Only the tool inside changes: `dotnet`, `cargo`, `msbuild`, `npm`.
- One set of scripts for every OS. Branch on `$IsWindows`, `$IsMacOS` and `$IsLinux` instead of making a folder per OS.
- A function used by two or more scripts goes in `project.ps1`, or in `scriptHelper.ps1` when every project needs it. Scripts stay thin.
- Function names are `camelCase`. Paths are plain strings with forward slashes, `"$repoRoot/publish"`, which work everywhere.
- Run external tools through `runNativeCommand`, which stops on a non-zero exit code.
- Write files with `writeFileNoBom`: UTF-8 without a BOM.
- `newVersion.ps1` reads `$args` instead of `param()`, because PowerShell mangles flags like `-++`.
- Help (`-h`) ends with `return`, not `exit`, so the window stays open.

## Installer and icons

- `.installer\installer.iss` is shared too. Anything only one project needs goes in `.installer\project.iss`, which it includes. The Tauri starter has an example.
- It needs Inno Setup 6.7 or later, for `WizardBackColor`.
- `buildInstaller.ps1` stops if the app contains the path of the home folder, because that has the user's name in it.
- After changing `.res\icon\icon.png`, make the other icons and the installer images again. This needs ImageMagick:

```powershell
. .\.scripts\scriptHelper.ps1; makeIcons
```

- Windows projects can have a `run.lnk` in the root: target `pwsh.exe`, arguments `-NoProfile -NoExit -File .scripts\.run.ps1`, start in the repo root.
