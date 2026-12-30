# Script guide

How the PowerShell scripts in `scripts` fit together, for every project built on `base`. Use [the generator](../starters/newProject.ps1) to get a complete reference project with its framework-specific scripts. This guide only covers what they don't show. Where a project's `AGENTS.md` differs, it wins.

**Older projects.** A project without `scripts\config.ps1` hasn't been moved to these scripts yet. There, go by its own scripts and `AGENTS.md`: it may still use `buildNotes.txt`, `versionTag`, `agentPush.json` or `closeOut 0`. Don't mix the two or update one as a side effect of other work.

## The scripts

| Script | Job |
| --- | --- |
| `config.ps1` | Project identity, targets, package choices and version file mappings. |
| `run.ps1` | Daily development: makes a debug build and runs it. `r` or Up rebuilds and restarts, `q` quits. |
| `check.ps1` | Run application checks. Only `-RefreshReadme` updates Published download links. |
| `build.ps1` | Build release binaries in `publish/build/<platform>-<architecture>/`. |
| `pack.ps1` | Build and package for local installation in `publish/`. |
| `bump.ps1` | Bumps the version everywhere it is written. |
| `push.ps1` | Commits everything and pushes, for the user. |
| `agentPush.ps1` | The same for an agent, with checks. `-Release` releases, `-DryRun` only shows what would happen. Run only through the `agent-push` skill. |
| `pushRelease.ps1` | Builds the pushed commit and publishes it as a GitHub release. |
| `helpers/` | Build, package, release and shared functions. |
| `testScripts.ps1` | Tests pushing and releasing in a throwaway repo with a fake GitHub. |

## Configuration and versioning

The root scripts belong to base, a Versioned repository. Each generated desktop project has local copies of agentPush, bump, push and scriptHelper plus the app scripts from starters/common and its framework. Run testScripts separately from application checks.

Set `$projectType` to `Versioned` or `Published` in scripts/config.ps1. The current Windows starters use `$targets = @{ Windows = 'x64', 'arm64' }`. Local packaging works in either mode.

VERSION holds one x.y.z number. Run scripts/bump.ps1 with patch (default), minor or major. Rust and Tauri synchronize their package version in Cargo.toml and Cargo.lock. Ordinary build and run scripts also synchronize after a manual edit and report changed files. WPF and C++ read VERSION directly. Checks report mismatches without editing version files.

List other files that hold the version in `$versionFiles`, each with a pattern that matches only the number. When a file has it more than once, put the expected count first: `'file' = 3, 'pattern'`. Any other count stops the script. Set `$codenames = $false` when release commits have no codename, so a subject is `v1.2.3 [label > summary]`. A project whose versions aren't `x.y.z` sets `$versionPattern`, and one that can't have `VERSION` in its root sets `$versionFile`.

## Local builds

For a fresh install after editing the app, run `./scripts/pack.ps1` alone. Install or unpack the result from `publish/`. Run `check.ps1` first if you want validation. Run `build.ps1` alone for just the binaries.

All three commands take the same space-separated targets. Names ignore case. Overlapping selections run once.

| Example | Selection |
| --- | --- |
| `./scripts/check.ps1` | Native architecture on this OS |
| `./scripts/build.ps1 x64 arm64` | Two architectures on this OS |
| `./scripts/pack.ps1 Windows` | All configured Windows targets |
| `./scripts/build.ps1 -Target macOS-universal` | One exact target |
| `./scripts/check.ps1 Windows Linux-x64` | Combined selection |
| `./scripts/pack.ps1 all` | Everything configured |

Without arguments, prefer the native target, then macOS universal on a Mac, then the only configured target for the current OS. Otherwise choose explicitly. A missing toolchain or failed compilation stops the run. Releases require every configured target.

WPF and Win32 support Windows x64 and arm64. Rust and Tauri start with the generation host's platform. Windows defaults to x64 and arm64 with optional x86. The standard output is an Inno Setup installer and portable ZIP. Mac and Linux packaging still need native verification. Mac defaults to universal and arm64 with optional x64, using an ad hoc signed app in a DMG and a ZIP. Linux defaults to x64 with optional arm64 and a tar.gz archive. Install the toolchains for each target, including both Mac architectures for universal.

Set `$targets` in config.ps1, for example `@{ Windows = 'x64', 'arm64'; macOS = 'universal', 'arm64'; Linux = 'x64' }`. Targets on this OS build locally, even for another architecture. Other operating systems require a private, ignored `scripts/remoteHelper.ps1`. The generator never copies it. The helper receives `-Targets` with exact target names and `-Action` with plan, planPack, check, build or pack. Plans check availability without changing files. Run the requested scripts against the same source on the other OS, return packages to the supplied `-Destination` staging directory and throw on failure. Keep connection details outside the project.

## Distribution

Keep config.ps1 declarative. The application owns its check, build and pack steps. Commands and config stay directly in `scripts/`. Generated projects keep compiler functions, prerequisites, target routing and the debug launcher in `scripts/helpers/buildHelper.ps1`. The generator appends `starters/common/buildSupport.ps1` to the framework's build helper. The package helper owns icon generation and protects the last successful packages. Existing flat layouts can stay in place.

Report compilation, test execution and package inspection separately for each target. Cross-compiling a target does not run its tests. Window and display tests may require an interactive desktop even when a remote shell can build the app. Verify all configured packages before publication.

```powershell
$targets = @{ Windows = 'x64', 'arm64' }
$packages = @{ Windows = 'installer', 'zip' }
```

Each enabled platform needs a package list. Windows accepts installer, zip and exe. The installer and ZIP include the build folder. A portable EXE copies only `$exeName`, so the installer can include additional files. macOS supports dmg and zip. Linux currently supports tar.gz.

For example, `pack.ps1 Windows-x64` builds into `publish/build/windows-x64/` and stages `myApp_v1.2.3_windows-x64_installer.exe` and `myApp_v1.2.3_windows-x64_portable.zip`. It validates the complete target set before replacing previous packages in publish/. A failed move rolls back the replacement. Names matching the project's versioned package convention for that target are reserved. Other targets and unrelated files stay in place. A release requires every target and verifies hashes on retry.

## Git and releases

An ordinary agent push leaves VERSION alone. Only invoke agentPush.ps1 through the shared agent-push skill. The agent runs testScripts.ps1 automatically when changes affect the Git, versioning or release workflows or the suite itself. A known pass with unchanged relevant inputs can be reused. The prompt modifiers `test` and `skip` override this default for the optional suite in either mode. The agent handles these words directly. Required app checks still run. Run testStarters.ps1 separately when working on base.

### Versioned

A versioned push checks the application even when the current version was already committed locally. A new commit uses the prepared VERSION and ignored commit.md. The agent verifies the versioned commit on the remote branch and stops. There is no tag, public note, README update or GitHub release. The presence of publishing scripts never enables publication.

### Published

1. For a fresh release run `./scripts/pushRelease.ps1 -Plan` before bumping. It checks the repository, branch, configured targets and build prerequisites, and reports the previous release. Push a new repository's branch once before its first release. Ask whether to keep, bump or choose a version for the first public release unless the user has already chosen or prepared one.
2. Prepare VERSION with bump.ps1 if needed. Use the same version and codename on retries. Write commit.md and release.md independently in the project root. Include cumulative changes since PreviousTag in the public notes. The script adds the comparison link.
3. The agent runs `./scripts/agentPush.ps1 -Release`. Add `-DryRun` for a read-only preview once the drafts are prepared. The workflow checks the app, refreshes download links once, commits, builds from the exact commit, verifies all targets, pushes, verifies the remote branch and tag, then verifies the draft assets before publishing.
4. For manual use, run `./scripts/check.ps1 all -RefreshReadme` before committing, then use push.ps1 followed by pushRelease.ps1. Publication checks the pushed checkout. The old buildBeforeCommit option has been retired.

getDownloads in scriptHelper.ps1 supplies package names, README links and release metadata. Add new formats there and implement their creation in pack.ps1. Keep [button images](https://github.com/fosterbarnes/res/tree/main/btn) in res.

### Recovery

- Keep the ignored scripts/releaseState.json and release.md after an interruption. Resume with the same release command. A new plan is for fresh releases only. The script verifies the repository, mode, version, branch, commit, codename and draft identity. Stop and investigate any mismatch.
- A target counts as complete only after every expected package has a recorded SHA-256 digest. Retry rebuilds just incomplete or changed targets. Unrelated files in publish are left alone. No partial releases.
- When a build fails on an unpushed release commit and the approved fix requires an amendment, supply its exact hash with `-AmendCommit`. The amended commit invalidates all packages. Never amend a pushed commit or move a tag.
- Commit success consumes commit.md. Publication and verification consume release.md and releaseState.json. If a publication response is lost, retry verifies the public release without editing it.

## `run.ps1`

`runApp` in `helpers/buildHelper.ps1` does the work. A copy that was already open, such as the installed one, stays open until the build works, and is opened again after `q`. It is asked to close first, so an app can still save its work.

An app that has to run as administrator needs `run.ps1` to start itself again with `Start-Process pwsh -Verb RunAs` before it calls `runApp`.

## Closing windows: `closeOut`

A window that was opened only for a script closes when it's done, however it was opened. A terminal that was already open never does, and neither does anything an agent runs.

- After loading `scriptHelper.ps1`: `trap { closeOut $_; break }`. An error stays on screen until Enter.
- Last line: `closeOut`, which counts down from 3. `closeOut -Seconds 0` closes right away.
- Not after help, which has to stay readable. Shortcuts use `pwsh -NoProfile -NoExit -File <script>` for that reason.

A script inside another script doesn't close anything, so no flag is needed for that.

## Conventions

- Keep the names above in every project. Only the tool inside changes: `dotnet`, `cargo`, `msbuild`, `npm`.
- One set of scripts for every OS. Branch on `$IsWindows`, `$IsMacOS` and `$IsLinux` instead of making a folder per OS.
- Keep project values in `config.ps1`. Share functions in the relevant file under `helpers/` only when useful.
- Function names are `camelCase`. Paths are plain strings with forward slashes, `"$repoRoot/publish"`, which work everywhere.
- Run external tools through `runNativeCommand`, which stops on a non-zero exit code.
- Write files with `writeFileNoBom`: UTF-8 without a BOM.
- `bump.ps1` reads `$args` instead of `param()`, because PowerShell mangles flags like `-++`.
- Help (`-h`) ends with `return`, not `exit`, so the window stays open.

## Installer and icons

- `installer\installer.iss` is shared too. Anything only one project needs goes in `installer\project.iss`, which it includes. The Tauri starter has an example.
- It needs Inno Setup 6.7 or later, for `WizardBackColor`.
- `pack.ps1` stops if the app contains the path of the home folder, because that has the user's name in it.
- After changing `res\icon\icon.png`, make the other icons and the installer images again. This needs ImageMagick:

```powershell
. .\scripts\helpers\scriptHelper.ps1
. .\scripts\helpers\packageHelper.ps1
makeIcons
```

- Windows projects can have a `run.lnk` in the root: target `pwsh.exe`, arguments `-NoProfile -NoExit -File scripts\run.ps1`, start in the repo root.
