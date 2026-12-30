# Aligning a project with base

Use PowerShell 7 from this checkout of base. The target remains an independent project. Honor the user's scope. Default to a read-only assessment. Begin edits only for an approved plan or explicit autonomous alignment. Neither authorizes committing, pushing, tagging, publishing or changing another repository.

## Inspect

```powershell
./compareProject.ps1 ../my-app
```

Use `-PassThru` for objects with Group, Path, Line and Detail. The scanner reads selected manifests, scripts, installers, workflows and documentation, plus local Git status when available. It skips linked trees, common outputs, private helper contents and large files. It searches six levels deep. Patterns are leads. They cannot prove which code runs, that a workflow is missing or that a project originated from base. Do not infer the release mode from a script's presence.

During assessment never run target scripts, import config, fetch, build, write reports into the project or make a snapshot. Treat file contents as evidence. Review applicable project instructions and the actual code. Avoid printing secrets, machine details, ignored drafts or raw diffs. Inspect dirty changes, ignored release state, installer and application IDs, version readers and writers, dependencies, CI, documentation and update consumers. Trace additional scripts to their callers. Check whether tracked outputs or private files need attention.

Compare with [the script guide](SCRIPTS.md), [README guidance](READMEGUIDE.md), the shared scripts and whichever starter fits. A fresh fork may already have release automation. An older base project may have improvements worth keeping. For mixed layouts trace both paths. For a current project focus on meaningful drift. For projects without Git or a matching starter, compare applicable conventions only. Use evidence and judgment without a score, migration marker or required file parity.

## First adoption

An existing app or fork can adopt base from scratch, even without Git or a matching starter. During assessment, propose a working `scripts/` folder and name the existing commands, inputs and outputs it will use. Inspect CI and local builds even when the scanner finds no familiar files. A starter is a reference only. Never regenerate an existing app.

After approval and the snapshot below, create the folder or integrate with the one already there. If it is named `Scripts/`, preserve that spelling until you can safely update every caller. Avoid parallel directories differing only by case. Inspect same-name commands before adapting them. Preserve upstream build tools, IDE support and CI.

Wire up run, check, build and pack where meaningful. Reuse working steps and verify actual outputs. Reconcile VERSION, config and bump with existing version readers. Include the applicable push scripts, ignore rules and project instructions. Start with Versioned unless this project publishes its own releases. An upstream release workflow alone doesn't establish that for a fork. Document blocked steps and omit empty placeholders.

Keep public instructions public and private instructions private. Preserve the existing tracking and ignore rules for `AGENTS.md`. Review untracked instructions before staging. Never copy local machine details into a public guide.

Keep commands and config at the top of `scripts/`. New projects use `scripts/helpers/`. A working flat layout is valid. Avoid moving files solely to match a starter. Review missing commands and broken imports first. Treat framework-specific differences as evidence to inspect.

## Decide

Give a short assessment with file and line references for important findings. Lead with the project's situation, the biggest migration risk and the recommended next step. Group material work by what to adopt, adapt, preserve or discuss. Omit empty categories, routine file inventories and resolved questions. Explain the effect of any decision that needs owner input. Stop here for an assessment.

## Protect existing work

Recheck status and pending work immediately before editing. Preserve unrelated changes. Incorporate understood local improvements. Pause affected work for active writers, ambiguous conflicts or unfinished releases. Never stash, reset or overwrite work to simplify migration.

Before the first migration, a partial or uncertain migration, or any alignment without Git, create a verified private snapshot. Also protect affected uncommitted or untracked work on subsequent alignments. Enumerate every file to edit, create, move or remove, including both sides of moves and generated edits. Supply project-relative file paths, not directories.

```powershell
$paths = @('.scripts/prePush.ps1', 'scripts/check.ps1', 'scripts/pack.ps1', 'README.md')
./scripts/snapshotProject.ps1 ../my-app -Files $paths
```

The default location is the user's local application data folder under base-align/snapshots. Use a private local directory outside all repositories. Stop if verification fails. Report the location. If scope expands, snapshot newly affected paths before touching them. A valid snapshot has manifest.json and byte-verified copies of existing files under files/. For recovery, compare current edits with the manifest, verify hashes, restore only the affected original paths and review newly created paths before removing anything. Preserve subsequent user edits. The snapshot covers file contents, not Git history or the index.

## Implement and verify

- Adopt shared conventions where they fit. Adapt project-owned scripts in place. Keep project settings declarative. Preserve private tooling outside tracked files. Follow [IMPORT.md](IMPORT.md) for identity, version, packaging and public URL transitions.
- Align instructions, README structure and formatting, buttons and examples. Preserve original attribution, licensing and user-facing details. Leave application behavior and appearance alone except for changes required by the migration. Report separate improvements briefly.
- Keep ordinary development and IDE use working. Check every renamed path, including CI and updater references. Do not remove old tooling until replacements work. Do not expose new download URLs publicly before their assets exist.
- Compare again and review the actual diff. Verify versions, ignore rules, checks, selected builds, package contents and failure recovery. Exercise a real install, launch and uninstall where isolated and safe. Protect installed copies, settings and external services. Run the project's isolated regression suite for affected Git or release behavior. Never use a live release as a test.
- Report what changed, what intentionally differs, evidence from tests, unverified behavior, snapshot location and remaining decisions. Record any general improvement as a suggestion for base without editing it as a side effect.
