# READMEGUIDE.md - README rules for `base` projects

How to write the root `README.md` of a project started from or imported into `base`. The layout follows [skeleton](https://github.com/fosterbarnes/skeleton). Start from [READMETEMPLATE.md](READMETEMPLATE.md). This does not describe `base`'s own README.

No em dashes. Use `-` or `:`.

---

# 1. Start a README

1. Copy `docs\READMETEMPLATE.md` to the repo root as `README.md`.
2. Replace every `{{...}}` placeholder:
   - `{{projectName}}`: exact repo name (`$projectName` in `config.ps1`).
   - `{{version}}`: line 1 of `VERSION`.
   - `{{oneLineDescription}}`: one sentence saying what the app is and what it is built with.
   - `{{shortParagraph}}`: one or two sentences on the main features.
   - `{{tabNName}}`: the app's real tab or page names, in UI order.
3. Delete sections and buttons for platforms or assets the project does not ship (see section 3).
4. Search for `{{` before finishing. No placeholder may remain.

For an imported project with an existing README, do not replace it. Offer to restructure it to this layout and wait for a yes.

---

# 2. Section order

Keep this order. Omit a section only when it has no content.

| Section | Content |
|---------|---------|
| `# {{projectName}}` | Title, left-aligned 160px icon, one-line description, short paragraph, then `<br><br><br>` so the next heading clears the icon |
| `## Downloads` | One `###` per platform: Windows, macOS, then each Linux family |
| `## Tabs` | One screenshot per tab or main view, inside `<details>` |
| `## App Themes` | One screenshot per built-in theme, inside `<details>` |
| `## Compatibility` | Platform and architecture table |

Optional sections go after Compatibility, in this order, only when the project needs them: `## Usage` (CLI or script projects), `## Build From Source`, `## License`.

Agent rules, script lists, and style docs do not belong in a project README. They live in `AGENTS.md` and `docs\`.

---

# 3. Downloads

## Managed downloads

- The download table sits between `<!-- Quick Reference -->` and `<!-- End Quick Reference -->`. Published release preparation and explicit refreshes rewrite everything between those markers from `$downloads`, which comes from `$targets` in `config.ps1`.
- Never hand-edit inside the markers. Change `config.ps1` instead, then run `check.ps1 all -RefreshReadme`.
- Never remove or rename the markers. The scripts stop when they are missing.
- Windows installers and portables occupy separate rows, followed by any macOS and Linux downloads. With more than one target, each platform starts with a row naming its columns.

## Additional installation instructions

- Keep additional instructions outside the markers. Update example commands and URLs by hand.
- Delete the macOS, Debian, or Fedora section when the project does not ship that asset.
- Linux sections go inside `<details><summary>[Click to Expand]</summary>`, with an "Install dependencies" step (skip it when the app has no runtime dependency, such as a self-contained or Rust build), then one install block per architecture.
- Keep the distro version range in the heading current with what the project tests.

## Asset names and buttons

- Asset URL: `https://github.com/fosterbarnes/<project>/releases/download/<tag>/<project>_v<version>_<platform>-<arch>.<ext>`. It must match `$downloads`.
- Platform labels: `windows`, `macOS`, `debian`, `fedora`. Architecture labels match the release assets (`x64`, `arm64`, `amd64`, `intel`, `arm`).
- Button images come from [fosterbarnes/res/btn](https://github.com/fosterbarnes/res/tree/main/btn) through `https://raw.githubusercontent.com/fosterbarnes/res/main/btn/<name>.svg`. Use only SVGs that exist there; do not copy buttons into the project's `res`.
- Every button is 180px wide (`width="180" height="auto"`) with an `alt` naming platform, architecture, and asset kind.
- Projects with no binary release (libraries, script collections) replace Downloads with `## Install` and the real install command.

---

# 4. Screenshots

- Store screenshots in `res\scr\` as numbered PNGs (`1.png`, `2.png`, ...), numbered in README order: tabs first, then themes.
- Link with relative paths: `./res/scr/N.png`.
- One screenshot per table, using the single-column `| <h3>Name</h3> |` header pattern from the template. The heading and alt text are the exact tab or theme name shown in the app.
- Capture at the app's default window size, same theme for every tab shot (the default theme), no personal data, no debug windows.
- Retake screenshots when the UI they show changes. A stale screenshot is a bug.
- Drop `## App Themes` when the app has one theme; drop `## Tabs` for an app with a single view and put one screenshot under the title paragraph instead.

---

# 5. Compatibility

- One row per OS family or version the project ships and has run on. Do not list a platform without a matching download.
- Architectures use the same labels as the downloads.

---

# 6. Writing

- Plain language for people using the app, not developers.
- The description says what the app does. No slogans, marketing adjectives, or feature claims the app does not back up.
- No file paths, class names, or implementation details in the title paragraph.
- Commands go in fenced `bash` or `powershell` blocks, one runnable command set per block.
- External references link to the official source (Microsoft Learn, distro docs).

---

# 7. Check before handoff

- No `{{` placeholders left.
- Quick Reference markers present and unchanged; Windows buttons match `$downloads`.
- Every hand-maintained URL uses the current version or tag.
- Every image path exists in `res\` or `fosterbarnes/res/btn`.
- Every section, button, and Compatibility row matches what the project actually ships.
- No em dashes.
