"""Publish Legion to GitHub (github.com/TeamTouchType/Legion, PUBLIC).

    python -I tools/publish_github.py sync               # upload the source (history without QA evidence)
    python -I tools/publish_github.py release            # sync, then release the current builds as v<version>
    python -I tools/publish_github.py release --clobber  # replace the assets of an existing v<version>

sync: makes a throwaway hardlinked bare clone of this repo with only `main` and `build/legion-game`,
strips `production/qa/evidence/` from all history with git-filter-repo (5.9 GB of screenshots; GitHub
takes at most 2 GB per push), and pushes both branches. The filter is deterministic, so every sync
re-creates the same commits and the push is a fast-forward; it is never forced. Commit hashes on
GitHub therefore differ from local ones.

release: zips the Windows playtest build (build/windows-playtest -> build/release/Legion-windows-playtest-<version>.zip)
and dev build (build/windows-dev -> build/release/Legion-windows-dev-<version>.zip), adds the macOS playtest and
dev builds (build/release/Legion-macos-playtest-<version>.zip and Legion-macos-dev-<version>.zip, already
zips, exported by tools/export_all.py on a Mac), and
creates the GitHub release v<config/version> at the tip of build/legion-game. Builds must have been exported
first; this never exports. A missing or unreadable macOS zip of this version is a warning (the release goes
out without it); a missing Windows build is an error.

Build layout (owner, 4-6 Dec 2026), one rule for every build:
build/<platform>-<channel>/Legion-<channel>-<version>.<exe|app>, channel playtest or dev
(build/windows-playtest/Legion-playtest-0.8.7.exe + Legion-playtest-0.8.7.pck, build/macos-dev/Legion-dev-0.8.7.app,
...), and its zip build/release/Legion-<platform>-<channel>-<version>.zip holding those versioned names. Folders are
not versioned. Inside a macOS bundle the executable and pck keep the plain name
(Legion-dev-0.8.7.app/Contents/MacOS/Legion-dev, Contents/Resources/Legion-dev.pck). Writing a zip removes the other versions of the same zip and the zips of the
old names (Legion-friends, Legion-dev in build/, Legion-macos in build/macos/), so only the newest of each is kept.

Needs: git, gh (logged in), uv (runs git-filter-repo as a Python module). Credentials stay in gh's keyring.
"""
import argparse
import datetime
import os
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "TeamTouchType/Legion"
REMOTE = "https://github.com/%s.git" % REPO
BRANCHES = ["main", "build/legion-game"]
RELEASE_BRANCH = "build/legion-game"
STRIP_PATHS = ["production/qa/evidence/"]
MIRROR = os.path.join(os.path.dirname(ROOT), ".legion-github-mirror")
GH_CANDIDATES = [shutil.which("gh") or "", r"C:\Program Files\GitHub CLI\gh.exe"]
SHARED_FILES = ["libgodotsteam.windows.template_release.x86_64.dll", "steam_api64.dll", "steam_appid.txt"]
# Build layout (owner, 4-6 Dec 2026): build/<platform>-<channel>/Legion-<channel>-<version>.<exe|app>, zipped as
# build/release/Legion-<platform>-<channel>-<version>.zip. The game labels telemetry `dev` from an executable
# named "<name>-dev" or "<name>-dev-<version>" (TelemetryConfig.is_dev_executable); "-playtest" records `playtest`.
CHANNELS = ["playtest", "dev"]


def build_name(platform, channel):
    """build_name("macos", "dev") == "Legion-macos-dev": the zip's base name."""
    return "Legion-%s-%s" % (platform, channel)


def build_folder(base):
    """The build/ subfolder of a build: build_folder("Legion-macos-dev") == "macos-dev"."""
    return base[len("Legion-"):]


def program_name(base):
    """The unversioned program name of a build: program_name("Legion-windows-playtest") == "Legion-playtest". It is
    also the executable and pck name inside a macOS bundle (Legion-dev-0.8.7.app/Contents/MacOS/Legion-dev)."""
    return "Legion-" + base.rsplit("-", 1)[1]


def program_file(base, ver):
    """The local exe/pck/app name of a build, without extension (owner, 6 Dec 2026: it carries the version, like the
    zip): program_file("Legion-windows-dev", "0.8.7") == "Legion-dev-0.8.7"."""
    return "%s-%s" % (program_name(base), ver)


def app_bundle(base, ver):
    """The .app folder of a macOS build: app_bundle("Legion-macos-dev", "0.8.7") == "Legion-dev-0.8.7.app"."""
    return program_file(base, ver) + ".app"


WINDOWS_BASES = [build_name("windows", c) for c in CHANNELS]


def windows_builds(ver):
    """Windows zip base name -> (folder, exe, pck) of version `ver`:
    {"Legion-windows-playtest": ("build/windows-playtest", "Legion-playtest-0.8.7.exe", "Legion-playtest-0.8.7.pck"),
    ...}. Godot loads the pck named like the exe, so both carry the version."""
    return {b: ("build/" + build_folder(b), program_file(b, ver) + ".exe", program_file(b, ver) + ".pck")
            for b in WINDOWS_BASES}


MACOS_BASE = build_name("macos", "playtest")    # Legion-playtest-<v>.app, written by tools/export_all.py (a Mac only)
MACOS_DEV_BASE = build_name("macos", "dev")     # Legion-dev-<v>.app: telemetry records `dev`
MACOS_APPS = {b: program_name(b) for b in (MACOS_BASE, MACOS_DEV_BASE)}   # base -> executable name in the bundle
RELEASE_DIR = "release"   # under build/: every release zip (owner, 4 Dec 2026)
# Zips written before 4 Dec 2026, as (folder under build/, base name): removed whenever a new zip is written.
LEGACY_ZIPS = [("", "Legion-friends"), ("", "Legion-dev"), ("macos", "Legion-macos")]
# Build folders used before 4 Dec 2026 (build/windows/Legion.exe, build/macos/Legion.app): an export removes them.
LEGACY_FOLDERS = {"windows": "windows", "macos": "macos"}   # platform -> old folder under build/
MACOS_NOTE = (   # formatted with zip= and app= (the versioned .app name, e.g. Legion-playtest-0.8.7.app)
    "- **%(zip)s**: the macOS playtest build (%(app)s, universal: runs on Apple Silicon and Intel Macs; a recent "
    "macOS is recommended). It is ad-hoc signed but **not notarized** (there is no Apple developer "
    "account), so macOS blocks the first launch. Unzip it, move %(app)s to Applications, then **right-click "
    "it and choose Open, then Open again**. If macOS says the app is damaged (the download quarantine flag), run "
    "`xattr -cr /Applications/%(app)s` in Terminal and open it again. Steam must be running for online play.\n")


def gh_exe():
    for c in GH_CANDIDATES:
        if c and os.path.exists(c):
            return c
    sys.exit("gh (GitHub CLI) not found. Install: winget install --id GitHub.cli, then gh auth login.")


def run(cmd, cwd=ROOT, capture=False, check=True):
    print("+ " + " ".join(cmd), flush=True)
    r = subprocess.run(cmd, cwd=cwd, text=True, capture_output=capture)
    if check and r.returncode != 0:
        if capture:
            sys.stderr.write((r.stdout or "") + (r.stderr or ""))
        sys.exit("Command failed (exit %d): %s" % (r.returncode, " ".join(cmd)))
    return r


def git(*args, cwd=ROOT, capture=True, check=True):
    return run(["git", *args], cwd=cwd, capture=capture, check=check)


def version():
    with open(os.path.join(ROOT, "legion", "project.godot"), encoding="utf-8") as f:
        m = re.search(r'^config/version="([^"]+)"', f.read(), re.M)
    if not m:
        sys.exit("No config/version in legion/project.godot.")
    return m.group(1)


def macos_required(app, ver):
    """The members a macOS zip of `app` ("Legion-playtest" or "Legion-dev") version `ver` must hold: the bundle
    carries the version, its executable and pck do not (Legion-dev-0.8.7.app/Contents/MacOS/Legion-dev)."""
    bundle = "%s-%s.app" % (app, ver)
    return ["%s/Contents/MacOS/%s" % (bundle, app), "%s/Contents/MacOS/%s-launch" % (bundle, app),
            "%s/Contents/Info.plist" % bundle, "%s/Contents/Resources/%s.pck" % (bundle, app)]


def asset_file(base, ver):
    """The versioned zip name: asset_file("Legion-windows-dev", "0.8.5") == "Legion-windows-dev-0.8.5.zip"."""
    return "%s-%s.zip" % (base, ver)


def release_zip(base, ver):
    """Repo-relative path of a release zip:
    release_zip("Legion-windows-dev", "0.8.5") == "build/release/Legion-windows-dev-0.8.5.zip"."""
    return "build/%s/%s" % (RELEASE_DIR, asset_file(base, ver))


def macos_zip(ver, base=MACOS_BASE):
    """Repo-relative path of a macOS zip (playtest by default) of version `ver`."""
    return release_zip(base, ver)


def tidy_zips(build_dir, base, keep):
    """After writing `keep` (a file name) in <build_dir>/release: removes the other versions of that zip there
    and every zip of the names used before 4 Dec 2026. Returns the removed names."""
    removed = drop_other_versions(os.path.join(build_dir, RELEASE_DIR), base, keep)
    for folder, old in LEGACY_ZIPS:
        removed += drop_other_versions(os.path.join(build_dir, folder), old, "")
    return removed


def drop_other_versions(folder, base, keep):
    """Removes <base>.zip and every <base>-<version>.zip in `folder` except `keep` (a file name). These are
    generated build zips; only the newest of each is kept. Returns the removed names."""
    pattern = re.compile(re.escape(base) + r"(-\d+(\.\d+)*)?\.zip")
    removed = []
    for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if name != keep and pattern.fullmatch(name):
            os.remove(os.path.join(folder, name))
            removed.append(name)
    return removed


def missing_branches(root=None):
    """The BRANCHES that have no local ref in the repo at `root` (default ROOT)."""
    return [b for b in BRANCHES
            if git("rev-parse", "--verify", "--quiet", "refs/heads/" + b, cwd=root or ROOT, check=False).returncode != 0]


def sync():
    gh = gh_exe()
    run([gh, "auth", "status"], capture=True)
    run([gh, "auth", "setup-git"], capture=True)   # git uses gh's keyring token for github.com
    # 2026-11-18: the Legion rename once turned build/rldb-game into a branch that does not exist, and
    # the mirror kept only `main`. Stop before cloning when a published branch is missing.
    missing = missing_branches()
    if missing:
        sys.exit("No local branch %s: fix BRANCHES in tools/publish_github.py." % ", ".join(missing))
    if os.path.exists(MIRROR):
        shutil.rmtree(MIRROR, onerror=lambda f, p, e: (os.chmod(p, 0o700), f(p)))
    # Local clone = hardlinked objects: fast and no extra disk until the filter repacks.
    git("clone", "--bare", "--no-tags", ROOT, MIRROR, capture=False)
    keep = {"refs/heads/" + b for b in BRANCHES}
    for ref in git("for-each-ref", "--format=%(refname)", "refs/heads", cwd=MIRROR).stdout.split():
        if ref not in keep:
            git("update-ref", "-d", ref, cwd=MIRROR)
    # Run as a Python module under this interpreter (2026-11-17): Windows Smart App Control blocks the
    # unsigned git-filter-repo.exe launcher that `uvx git-filter-repo` creates.
    filt = ["uv", "run", "--no-project", "--python", sys.executable, "--with", "git-filter-repo",
            "python", "-m", "git_filter_repo", "--force", "--invert-paths"]
    for p in STRIP_PATHS:
        filt += ["--path", p]
    run(filt, cwd=MIRROR)
    big = git("rev-list", "--objects", "--all", cwd=MIRROR).stdout
    pack_mb = sum(os.path.getsize(os.path.join(MIRROR, "objects", "pack", f))
                  for f in os.listdir(os.path.join(MIRROR, "objects", "pack"))) / 1048576
    print("Filtered repository: %.0f MB packed, %d objects." % (pack_mb, len(big.splitlines())))
    if pack_mb > 1800:
        sys.exit("Filtered history is still over 1.8 GB; GitHub would refuse the push. Not pushed.")
    r = git("push", REMOTE, *["refs/heads/%s:refs/heads/%s" % (b, b) for b in BRANCHES], cwd=MIRROR,
            capture=True, check=False)
    sys.stdout.write((r.stdout or "") + (r.stderr or ""))
    if r.returncode != 0:
        sys.exit("Push refused (not forced). If GitHub has commits this PC does not, sort that out by hand.")
    tip = git("rev-parse", "refs/heads/" + RELEASE_BRANCH, cwd=MIRROR).stdout.strip()
    print("Synced. GitHub %s is at %s." % (RELEASE_BRANCH, tip[:10]))
    return tip


def zip_build(base, folder, exe, pck, ver=None, build_dir=None):
    """Zips a Windows build folder into <build_dir>/release/<base>-<version>.zip (build_dir: the repo's build/ by
    default) and removes the older versions. The zip holds the versioned exe and pck (windows_builds)."""
    ver = ver or version()
    build_dir = build_dir or os.path.join(ROOT, "build")
    src = os.path.join(build_dir, os.path.basename(folder))
    files = [exe, pck] + SHARED_FILES
    missing = [f for f in files if not os.path.exists(os.path.join(src, f))]
    if missing:
        sys.exit("%s is missing %s. Export the builds first." % (folder, ", ".join(missing)))
    name = asset_file(base, ver)
    out = os.path.join(build_dir, RELEASE_DIR, name)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    tmp = out + ".tmp"
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for f in files:
            z.write(os.path.join(src, f), f)
    os.replace(tmp, out)
    tidy_zips(build_dir, base, name)
    built = datetime.datetime.fromtimestamp(os.path.getmtime(os.path.join(src, pck)))
    print("%s: %.0f MB (pck exported %s)" % (name, os.path.getsize(out) / 1048576, built.strftime("%Y-%m-%d %H:%M")))
    return out, built


def macos_asset(ver=None, base=MACOS_BASE):
    """Checks build/release/<base>-<version>.zip (the macOS playtest zip by default, or MACOS_DEV_BASE).
    Returns (path, exported-time), or None after printing why not.

    Missing, not a valid zip, or without the .app files is a warning, never an error: the Windows
    release can still go out. The result is always printed, so a skipped asset is not silent. A zip of
    another version is never used (a Windows PC cannot build macOS, so its old zip must not ship)."""
    rel = macos_zip(ver or version(), base)
    path = os.path.join(ROOT, rel)
    if not os.path.exists(path):
        print("WARNING: %s not found; the release goes out WITHOUT this macOS build. Export it on a Mac first "
              "(python3 -I tools/export_all.py)." % rel)
        return None
    try:
        with zipfile.ZipFile(path) as z:
            names = set(z.namelist())
            bad = z.testzip()
    except zipfile.BadZipFile:
        names, bad = set(), "not a zip file"
    missing = [n for n in macos_required(MACOS_APPS[base], ver or version()) if n not in names]
    if bad or missing:
        print("WARNING: %s is unusable (%s); the release goes out WITHOUT this macOS build."
              % (rel, ("bad member: %s" % bad) if bad else "missing " + ", ".join(missing)))
        return None
    built = datetime.datetime.fromtimestamp(os.path.getmtime(path))
    print("%s: %.0f MB (exported %s)" % (os.path.basename(rel), os.path.getsize(path) / 1048576, built.strftime("%Y-%m-%d %H:%M")))
    return path, built


def release_notes(ver, local, notes_extra, log, with_macos, with_macos_dev=False):
    """The release body: what each asset is, then the owner's extra text and the recent commits."""
    play, dev = (build_name("windows", c) for c in CHANNELS)
    notes = ("Legion %s\n\n- **%s**: the Windows playtest build (%s.exe). Unzip and run %s.exe; "
             "Steam must be running for online play.\n"
             "- **%s**: the Windows dev build (%s.exe); records telemetry as `dev`.\n"
             % (ver, asset_file(play, ver), program_file(play, ver), program_file(play, ver),
                asset_file(dev, ver), program_file(dev, ver)))
    if with_macos:
        notes += MACOS_NOTE % {"zip": asset_file(MACOS_BASE, ver), "app": app_bundle(MACOS_BASE, ver)}
    if with_macos_dev:
        notes += ("- **%s**: the macOS dev build (%s); opens the same way as the playtest app and "
                  "records telemetry as `dev`.\n" % (asset_file(MACOS_DEV_BASE, ver), app_bundle(MACOS_DEV_BASE, ver)))
    return notes + "\nBuilt from local commit %s.\n\n%sRecent changes:\n%s" % (
        local, (notes_extra + "\n\n") if notes_extra else "", log)


def release(clobber, notes_extra):
    gh = gh_exe()
    ver = version()
    tag = "v" + ver
    if git("status", "--porcelain", "--untracked-files=no", "--", "legion").stdout.strip():
        print("WARNING: legion/ has uncommitted changes; the builds may not match the uploaded source.")
    assets = [zip_build(base, *spec, ver=ver) for base, spec in windows_builds(ver).items()]
    mac = macos_asset(ver)
    mac_dev = macos_asset(ver, MACOS_DEV_BASE)
    assets += [a for a in (mac, mac_dev) if a]
    head_time = datetime.datetime.fromtimestamp(int(git("log", "-1", "--format=%ct", "--", "legion", ":!*.uid").stdout.strip()))
    for path, built in assets:
        if built < head_time:
            print("WARNING: %s was exported before the last commit to legion/ (%s); it may be stale."
                  % (os.path.basename(path), head_time.strftime("%Y-%m-%d %H:%M")))
    sync()
    local = git("rev-parse", "--short", "HEAD").stdout.strip()
    log = git("log", "-15", "--format=- %s", RELEASE_BRANCH).stdout
    notes = release_notes(ver, local, notes_extra, log, mac is not None, mac_dev is not None)
    exists = run([gh, "release", "view", tag, "--repo", REPO], capture=True, check=False).returncode == 0
    files = [p for p, _ in assets]
    if exists:
        if not clobber:
            sys.exit("Release %s already exists. Bump config/version for a new release, or pass --clobber to replace its files." % tag)
        run([gh, "release", "upload", tag, *files, "--repo", REPO, "--clobber"])
        run([gh, "release", "edit", tag, "--repo", REPO, "--notes", notes])
    else:
        run([gh, "release", "create", tag, *files, "--repo", REPO, "--target", RELEASE_BRANCH,
             "--title", "Legion " + ver, "--notes", notes, "--latest"])
    url = run([gh, "release", "view", tag, "--repo", REPO, "--json", "url", "-q", ".url"], capture=True).stdout.strip()
    print("Released: " + url)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("sync")
    r = sub.add_parser("release")
    r.add_argument("--clobber", action="store_true", help="replace the files of an existing release")
    r.add_argument("--notes", default="", help="extra text at the top of the release notes")
    a = ap.parse_args()
    if a.cmd == "sync":
        sync()
    else:
        release(a.clobber, a.notes)


if __name__ == "__main__":
    main()
