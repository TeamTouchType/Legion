---
name: publish-release
description: "Upload Legion to GitHub (github.com/TeamTouchType/Legion, public): sync the source, then release the four builds in build/release/ (Windows and macOS, playtest and dev) as v<version>. Use when the owner asks to upload, publish or release a build."
argument-hint: "[sync | release | release --clobber] [--notes \"text\"]"
user-invocable: true
allowed-tools: Read, Bash, PowerShell
---

# Publish to GitHub

> For the whole run (version bump, tests, commit, export, publish) use **`/build-and-release`**. This
> skill covers only the publish script and the export details it relies on.

The owner authorised (2026-11-04) uploading the project and its builds to
**github.com/TeamTouchType/Legion**. That repo is **PUBLIC**: anyone can read the source and download the
releases. All the work is in `tools/publish_github.py`; this skill only adds the checks around it.

## 1. Before anything goes up

1. `gh` must be logged in: `gh auth status` (Windows: `"C:\Program Files\GitHub CLI\gh.exe" auth status`). If not, ask the owner to
   run `gh auth login -h github.com -p https -w` in their own terminal. Never ask for or store a token.
2. Commit what should be public first. `sync` uploads only **committed** history of `main` and
   `build/legion-game`; it never pushes the working tree or the `worktree-agent-*` branches.
3. Scan the commits being added for secrets (service-account JSON, private keys, refresh tokens, API keys
   other than the Firebase web key in `legion/data/telemetry_config.json`, which ships in every build).
   On any hit: stop and tell the owner. Standing rule: no credentials in checked-in files.
4. For `release`, the builds must already be exported (`build/windows-playtest`, `build/windows-dev`,
   `build/release/Legion-macos-playtest-<version>.zip` and `Legion-macos-dev-<version>.zip`), and `config/version` in `legion/project.godot` bumped if this is a new
   release (also bump `application/short_version` and `application/version` of the "macOS" preset in
   `legion/export_presets.cfg`, which show in the .app's Info.plist): `tools/bump_version.py` does all
   three files. The publish script never exports.
   To export everything, run `python -I -X utf8 tools/export_all.py` (see "Exporting" below).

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

## Exporting (all four builds)

`tools/export_all.py` imports, then exports Windows playtest + dev (`Windows Desktop` preset, the
`legion_export` plugin writes `build/windows-dev`) and macOS (`macOS` preset), in one command:

```
python -I -X utf8 tools/export_all.py                  # everything
python -I -X utf8 tools/export_all.py --only macos     # or --only windows
python -I -X utf8 tools/export_all.py --check          # just test whether an export is allowed
python -I -X utf8 tools/export_all.py --godot <path-to-console-exe> --build-dir <dir>
```

- It **refuses to run** (exit 1, nothing written) while any `Legion*` process is running, or if the process
  list cannot be read. It never kills a process. Close the game yourself.
- Godot comes from `--godot`, then `$GODOT`, then the Downloads path in the script. It needs Godot 4.7.2 and
  the 4.7.2 export templates including `macos.zip` (`%APPDATA%\Godot\export_templates\4.7.2.stable`).
- macOS is exported once to a scratch folder; Godot's `Legion.app` is copied into `Legion-playtest-<version>.app`
  and `Legion-dev-<version>.app` (executable, pck and bundle name renamed to `Legion-playtest` / `Legion-dev`), each
  signed with codesign, zipped and checked, then moved to `build/release/Legion-macos-playtest-<version>.zip` and
  `Legion-macos-dev-<version>.zip` and unpacked to playable `build/macos-playtest/Legion-playtest-<version>.app` and
  `build/macos-dev/Legion-dev-<version>.app`; older apps in those folders are then removed. A Mac only; elsewhere the
  macOS step is `NOT RUN`. A bad
  export never replaces a good zip. Checks: all `.app` members and the signature present, a universal
  (2-architecture) binary, no `tests/`, `gdUnit4`, `legion_export` or `reports/` in the pck, and both S3TC
  and ASTC textures packed. The Windows step checks both folders were rewritten (`Legion-playtest-<version>.exe`/`.pck`,
  `Legion-dev-<version>.exe`/`.pck`), then removes the older programs in them.
- After a Windows export it always rebuilds `build/release/Legion-windows-playtest-<version>.zip` and
  `Legion-windows-dev-<version>.zip` (owner, 17 Nov: the playtest zip must never be older than the build) and prints each zip's size and pck time.
- The summary prints `OK`, `FAILED` or `NOT RUN` for every platform; any failure exits 1. Do not release
  after a FAILED line.
- In a git worktree the default `--build-dir` is that worktree's `build/`; pass the main tree's
  `build/` if the release is published from there.
- The first export after changing `textures/vram_compression/*` or pulling new art reimports textures
  (minutes). Run the import before the export, as the script does.

## 2. Run it

From the repo root:

```
python -I -X utf8 tools/publish_github.py sync                # source only
python -I -X utf8 tools/publish_github.py release             # sync + new release v<version>
python -I -X utf8 tools/publish_github.py release --clobber   # same version: replace its zips and notes
python -I -X utf8 tools/publish_github.py release --notes "What changed for testers"
```

Run it in the background (the filter and upload take a few minutes). What it does:
- `sync`:
  - takes a throwaway hardlinked clone in `..\.legion-github-mirror`;
  - strips `production/qa/evidence/` from all history (5.9 GB of screenshots that would break GitHub's
    limits) and pushes `main` + `build/legion-game`;
  - never force-pushes. A refused push means GitHub has commits this PC lacks: stop and ask.
  - Hashes on GitHub differ from the local ones.
- `release`:
  - zips `build/windows-playtest` -> `build/release/Legion-windows-playtest-<version>.zip` and `build/windows-dev` ->
    `build/release/Legion-windows-dev-<version>.zip`, and uploads `Legion-macos-playtest-<version>.zip` and
    `Legion-macos-dev-<version>.zip` from `build/release/` (already zips). Writing a zip removes its older
    versions and the old-named zips; a macOS zip of another version is never uploaded;
  - warns if a build (including the macOS zip) is older than the last commit to `legion/`;
  - a missing, corrupt or incomplete macOS zip prints `WARNING ... WITHOUT this macOS build` and the
    release goes out without that asset; a missing Windows build stops the release;
  - the release notes describe each asset, including how to open the macOS app (below);
  - syncs, then creates release `v<version>` at the tip of `build/legion-game`, marked latest.

## 3. Report

Give the owner the release URL from the last line, the asset sizes (four, or say which is missing), and
any WARNING lines (stale build, uncommitted changes, missing macOS zip). Mention that the release is public.

## 4. The macOS build (what testers need to know)

- `Legion-macos-playtest-<version>.zip` holds `Legion-playtest-<version>.app` (`Legion-macos-dev-<version>.zip` holds `Legion-dev-<version>.app`, the same build with dev telemetry): a universal binary (Apple Silicon and Intel; Info.plist minimums macOS 11 on
  Apple Silicon and 10.12 on Intel, but the Metal renderer likely needs a newer macOS; untested). It is **ad-hoc signed and not notarized** (no
  Apple developer account), so Gatekeeper blocks the first launch.
- To open it: unzip, drag `Legion-playtest-<version>.app` to Applications, **right-click it, choose Open, then Open** in the
  dialog (needed once). If macOS says the app "is damaged and can't be opened", remove the download
  quarantine flag with `xattr -cr /Applications/Legion-playtest-<version>.app`, then open it. On recent macOS (Sequoia and
  later) the right-click route can be hidden: use System Settings > Privacy & Security > "Open Anyway".
- Steam works as on Windows: the Steam client must be running (AppID 480, the dev ID; the app ID is set in
  `project.godot` and passed to `steamInitEx`, so no `steam_appid.txt` is needed in the bundle). Without
  Steam and bot play still work (hot-seat was removed on 10 Dec 2026; LAN is switched off by NetSession.lan_enabled).
- Not verifiable without a Mac: that the app launches, that Steam initialises and its overlay hooks Metal,
  that the ad-hoc signature validates (`codesign --verify --deep --strict Legion-playtest-<version>.app`), and the render result.
  The first tester on a Mac should report back; run the checks above.
