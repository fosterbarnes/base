# Starting a project from base

## New projects

Use PowerShell 7 from the base checkout. Replace wpf with cpp, rust or tauri as needed.

```powershell
./starters/newProject.ps1 wpf ../my-app
Set-Location ../my-app
./scripts/run.ps1
```

Choose a new folder. The generator uses its name, creates an installer identity, and starts the project at 0.1.0 in Versioned mode. Git and remote setup are separate.

1. Review scripts/config.ps1. Keep the generated installer identity stable. Windows targets default to x64 and arm64.
2. Replace res/icon/icon.png and regenerate the icon set using [the script guide](SCRIPTS.md).
3. Finish the README and write project-specific agent instructions. Keep machine details private.
4. To distribute through GitHub, configure the repository and switch projectType to Published. Changing the setting does not publish anything.

## Existing projects

Begin with the [read-only comparison and migration workflow](MIGRATION.md). After approval, protect local edits before modifying the project.

When a matching starter exists, use a separate reference project if needed. Review local scripts, version sources, installers, workflows and custom steps before editing. Keep installer identities, stored settings, private tooling, source and history. Preserve README content and ask before changing its structure. Check the actual installer payload and the portable payload separately. Keep installer IDs, runtime checks, shortcuts and command helpers. Use the standard versioned filenames. Update links, examples and tests together when publishing the first migrated version, since an older release may only have static assets. Check the new links against the files that pack produced.

Move the authoritative version to VERSION. Map project-specific values to scripts/config.ps1. Update references to renamed files in build scripts, native project files, workflows and documentation. Verify ignore rules for drafts and release state. Test local builds and packaging before retiring superseded scripts.

## Project instructions

New projects include a repository-ready `AGENTS.md`. Customize it for the application. Leave personal preferences and machine details in private instructions. On existing projects preserve tracked or ignored status, including any local-only rules.

Write only what an agent with the user's shared rules couldn't work out from the code. Leave out any section or line with nothing to say.

```markdown
# <project>

<What it is, and what the user wants it to be. Ask the user for the second part.>

## Layout

- <What the file tree doesn't make obvious.>
- Script guide: `..\base\docs\SCRIPTS.md` (or https://github.com/fosterbarnes/base/blob/main/docs/SCRIPTS.md)
- Theming guide: `..\base\docs\THEMING.md` (or https://github.com/fosterbarnes/base/blob/main/docs/THEMING.md)

## Build, test, run

- <Commands, and what isn't obvious about them.>

## Project rules

- <What must not change, the user's decisions, and exceptions to the shared rules, each with its reason.>

## Notes

- <Traps and facts that cost someone time to learn.>
```
