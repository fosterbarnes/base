# {{projectName}}

This {{framework}} project owns its scripts. Use PowerShell 7 from the repository root.

- `./scripts/run.ps1` builds and launches a debug copy. Ask before replacing a running instance.
- `./scripts/check.ps1` runs project checks. Inspect the output and report which targets actually ran tests.
- `./scripts/build.ps1` builds native release binaries. `./scripts/pack.ps1` builds and packages them in `publish/`. Use `all` for every configured target.
- `./scripts/testScripts.ps1` exercises Git and release recovery with disposable repositories and simulated builds and GitHub responses. Run it after workflow changes.

The app keeps everything it remembers in one `settings.json`, in the user's local app data folder. Set `APP_DATA_DIR` to a disposable folder when testing. Debug builds also read `APP_UPDATE_URL`, which stands in for GitHub in the update check.

Keep project settings in `scripts/config.ps1` and implementation details in `scripts/helpers/`. VERSION is authoritative. Only bump it when requested.
Check the configured project type before release work. Versioned projects do not publish GitHub releases. Preserve pending release state and keep public notes separate from commit messages.
