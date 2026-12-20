---
name: build-and-release
description: "One command from finished work to a public GitHub release: bump the version, run the tests, commit, export the builds this computer can make (the Windows playtest and dev zips everywhere; on a Mac also the macOS playtest and dev zips and playable Legion-playtest-<version>.app and Legion-dev-<version>.app; each build in build/<platform>-<channel>/, all zips in build/release/), push the filtered source and publish v<version> on github.com/TeamTouchType/Legion. Use when the owner says build and publish, ship it, release it, or commit build and publish."
argument-hint: "[next | <MAJOR.MINOR.PATCH> | same] [--skip-tests] [--notes \"text\"]"
user-invocable: true
allowed-tools: Read, Glob, Grep, Bash, PowerShell, AskUserQuestion
---

# Build and release

Running this skill **is** the owner's approval for the version bump, the commit, the push and the release
(owner, 3 Dec 2026), and for nothing else: ask before writing any other file ("May I write ...?"), before
closing a running game and before downloading anything. The repo
**github.com/TeamTouchType/Legion is PUBLIC** (moved from Fergmux/Legion on 3 Dec 2026). Every step is
checked; a failed step stops the run and nothing after it happens. `tools/publish_github.py`,
`tools/export_all.py` and `tools/bump_version.py` do the work; `/publish-release` documents their details.

Arguments: `next` (default) bumps the patch version (0.8.4 -> 0.8.5); `0.9.0` sets an exact version; `same`
keeps the version and replaces the files of the existing release (`--clobber`). `--skip-tests` skips step 2
only when the owner asked for it. `--notes` is the owner's release text; without it, write it (step 6).

## Build rules (owner, 3-6 Dec 2026): every build follows them

`tools/tests/test_build_rules.py` fails if a script change breaks one; run it with the other tool tests.

1. Every build has its own folder, named like its zip, and its program carries the version like the zip (6 Dec):
   `build/<platform>-<channel>/Legion-<channel>-<version>.<exe|app>`, channel `playtest` or `dev`:
   `build/windows-playtest/Legion-playtest-X.Y.Z.exe` (+ `Legion-playtest-X.Y.Z.pck`),
   `build/windows-dev/Legion-dev-X.Y.Z.exe` (+ `.pck`), `build/macos-playtest/Legion-playtest-X.Y.Z.app`,
   `build/macos-dev/Legion-dev-X.Y.Z.app`. Folders have no version. Non-dev builds always say `playtest`.
   A good export removes the older programs in each folder (other versions, unversioned names).
2. Every release zip lives in `build/release/` as `Legion-<platform>-<channel>-<version>.zip`:
   `Legion-windows-playtest-X.Y.Z.zip`, `Legion-windows-dev-X.Y.Z.zip`, `Legion-macos-playtest-X.Y.Z.zip`,
   `Legion-macos-dev-X.Y.Z.zip`, holding the versioned names. No zip sits loose in `build/` or a build folder.
3. Writing a zip removes its older versions and every zip of the old names (`Legion-friends*`, `Legion-dev-*`,
   `Legion-macos-*`); a good export removes the old folders `build/windows` and `build/macos`.
4. The dev builds' executables are `<name>-dev` or `<name>-dev-<version>`: the game labels their telemetry `dev`
   from that name. Both macOS apps are Godot's exported `Legion.app` renamed and signed with codesign; the dev app's
   bundle id adds `.dev`. Only the bundle folder carries the version: inside it the executable and pck stay
   `Contents/MacOS/Legion-<channel>` and `Contents/Resources/Legion-<channel>.pck` (Godot finds the pck by the
   executable's name).
5. A Mac export leaves both macOS apps playable locally, unpacked from the exact zips that get published.

## 0. Which computer

Run `uname -s` (Bash) or check `$IsWindows` (PowerShell). Use the matching column for every command below.

| | macOS (Darwin) | Windows |
|---|---|---|
| Python | `python3 -I -X utf8` | `python -I -X utf8` (Python 3.13, see handoff) |
| Godot | `/Applications/Godot.app/Contents/MacOS/Godot` | `~/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe` |
| Builds made | all four builds and zips | the two Windows builds and zips only |
| gh / uv | Homebrew (`/opt/homebrew/bin`) | `C:\Program Files\GitHub CLI\gh.exe`, uv via WinGet |

- A Mac makes all four builds. Its Windows export needs the 4.7.2 Windows templates in
  `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` (installed 3 Dec 2026). If
  `windows_release_x86_64.exe` is missing there, stop and ask the owner before downloading the ~1.2 GB templates.
- **Windows cannot make a launchable macOS build** (Godot's signer writes entitlements macOS rejects; only a Mac
  re-signs). On Windows export `--only windows`; the release then goes out **without the macOS zip** and the
  report must say so by name. Recommend releasing from the Mac when the macOS build matters.
- Check `gh auth status` and `uv --version` first. Not logged in: ask the owner to run
  `gh auth login -h github.com -p https -w` themselves. Never ask for or store a token.

## 1. Version

- `next` / exact version: `<py> tools/bump_version.py [version]`. It rewrites `legion/project.godot`,
  the macOS preset's versions in `legion/export_presets.cfg` and `legion/tests/unit/ui/main_menu_identity_test.gd`,
  or writes nothing and fails. Then run that one suite:
  `cd legion && <godot> --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/unit/ui/main_menu_identity_test.gd --ignoreHeadlessMode -c`.
- `same`: no bump; step 6 adds `--clobber`. Without `same`, an existing release `v<version>` makes the
  publish fail: bump instead.

## 2. Tests (gate)

- Full Godot suite in the background with a log (6–13 min):
  `cd legion && <godot> --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode -c > <scratch>/suite.log 2>&1`.
  Strip ANSI codes and read the "Overall Summary" line. Any failure: stop and report the failing tests.
  Never skip or disable a test to get green.
- All tool tests, from the repo root (seconds; no network, no packages): `<py> -m unittest discover -s tools/tests`.
  It must end with `OK`. Any failure: stop and report it, whichever tool it is. Name any skipped test in the report.
- `--skip-tests`: say in the report, by name, "Tests: NOT RUN (owner asked to skip)".

## 3. Commit

- `git status`. Stage everything except `.DS_Store` files and the old untracked `rldb/` folder:
  `git add -A -- . ":(exclude,glob)**/.DS_Store" ":(exclude)rldb"`. Never `git stash`.
- **Secret scan** of `git diff --cached` added lines: OpenAI/Anthropic keys (`sk-`), GitHub tokens (`gho_`,
  `ghp_`), private keys, service-account JSON, refresh tokens, passwords, the owner's email address. The
  Firebase web key in `legion/data/telemetry_config.json` is allowed (it ships in every build). The OpenAI
  key lives in `~/.config/legion/openai.env`, outside the repo; it must never appear. Any hit: unstage it,
  stop, tell the owner.
- Commit on `build/legion-game` (the trunk). Conventional Commits subject naming the release content and
  `version X.Y.Z`; body lists the main changes and references the design doc or story ID; end with the
  attribution line from the session's system reminder. Nothing to commit (only `same`): carry on.
- Expect `git status` to say "ahead N, behind M" against GitHub afterwards: GitHub holds filtered copies of
  the commits (no QA evidence). **Never pull, rebase or merge GitHub's history into the local branch.**

## 4. Export

- The export refuses while any Legion process runs. If one does, ask the owner before closing it (on a Mac
  `osascript -e 'quit app "Legion"'`); never kill it unasked.
- Mac: `<py> tools/export_all.py --godot <godot>`. Windows: `<py> tools/export_all.py --only windows`.
  Run it in the background; it imports first, then exports and checks every build.
- Outputs (the build rules above):
  - `build/release/Legion-windows-playtest-X.Y.Z.zip` (the file the owner sends to friends)
  - `build/release/Legion-windows-dev-X.Y.Z.zip`
  - `build/release/Legion-macos-playtest-X.Y.Z.zip` and `build/release/Legion-macos-dev-X.Y.Z.zip` (Mac only)
  - `build/macos-playtest/Legion-playtest-X.Y.Z.app` and `build/macos-dev/Legion-dev-X.Y.Z.app`: playable locally,
    unpacked from those zips (Mac only)
  - `build/windows-playtest/Legion-playtest-X.Y.Z.exe` and `build/windows-dev/Legion-dev-X.Y.Z.exe` (each with its
    `.pck` of the same name)
- Any `FAILED` line in the summary: stop; do not publish.

## 5. Check the builds

- Mac, local apps: for `build/macos-playtest/Legion-playtest-X.Y.Z.app` and `build/macos-dev/Legion-dev-X.Y.Z.app`,
  `codesign -v --deep --strict <app>` passes and
  `plutil -extract CFBundleShortVersionString raw -o - <app>/Contents/Info.plist` prints X.Y.Z.
- `ls build` shows `macos-dev`, `macos-playtest`, `release`, `windows-dev`, `windows-playtest` (no `windows` or
  `macos`), each build folder holds only X.Y.Z programs, and `ls build/release` exactly the four zips of X.Y.Z
  (two on Windows).
- Windows pck from a Mac (cannot run the exe): from `legion/`,
  `<godot> --headless --main-pack ../build/windows-playtest/Legion-playtest-X.Y.Z.pck --quit-after 300` prints no `ERROR`/`SCRIPT ERROR`.
- **Do not run the Windows exe** (owner, 3 Dec: a friend tests it). Do not launch the game unless the owner
  asks. In the report, what was not run is "NOT RUN", never "works".

## 6. Publish

- Notes: 1–3 player-facing sentences on what changed since the last release (from the commits and design
  docs: new cards, rule changes, UI), no internal jargon or test counts. Use the owner's `--notes` text if given.
- `<py> tools/publish_github.py release --notes "<notes>"` (add `--clobber` for `same`), in the background.
  It zips the Windows builds, checks the macOS zip of **this** version, syncs (filtered clone, strips
  `production/qa/evidence/`, pushes `main` + `build/legion-game`, never forced), then creates `vX.Y.Z` marked latest.
- "Push refused (not forced)": GitHub has commits this computer lacks (published from the other computer).
  Stop and tell the owner; never force-push.
- Confirm: `gh release view vX.Y.Z --repo TeamTouchType/Legion --json url,assets`.

## 7. Report

Start with one verdict: **COMPLETE** (released, every step ran), **COMPLETE WITH GAPS** (released, but
something is NOT RUN or NOT BUILT, each named) or **BLOCKED at step N: <reason>** (nothing after step N ran;
say whether a commit or push already happened). Then, short, in this order: the release URL; the commit; each asset's name and size, or which is missing and why
(e.g. "macOS: NOT BUILT, released from Windows"); the local build to play (`build/macos-playtest/Legion-playtest-X.Y.Z.app`, `build/macos-dev/Legion-dev-X.Y.Z.app` or
`build/windows-playtest/Legion-playtest-X.Y.Z.exe`) and the `build/release/` zip paths; tests result or NOT RUN; any `WARNING` lines the
scripts printed. Remind the owner the release is public.

## Next step

Send the owner's testers `build/release/Legion-windows-playtest-X.Y.Z.zip` (Mac: `Legion-macos-playtest-X.Y.Z.zip`) (or the release link). When they report problems,
use `/bug-report` for each, then fix and run `/build-and-release` again for the next version.
