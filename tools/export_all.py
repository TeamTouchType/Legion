"""Export every Legion build in one go: Windows playtest + dev, and macOS.

    python -I -X utf8 tools/export_all.py                 # import, then Windows (playtest + dev) and macOS
    python -I -X utf8 tools/export_all.py --only macos    # or: --only windows
    python -I -X utf8 tools/export_all.py --check          # only report whether an export would be allowed
    python -I -X utf8 tools/export_all.py --build-dir D:/somewhere/build   # default: <repo>/build

Outputs (what tools/publish_github.py uploads):
    build/windows-playtest/Legion-playtest.exe + Legion-playtest.pck (+ the GodotSteam dll, steam_api64.dll,
    steam_appid.txt)
    build/windows-dev/Legion-dev.exe + Legion-dev.pck (written by the legion_export editor plugin)
    build/macos-playtest/Legion-playtest.app, build/macos-dev/Legion-dev.app (a Mac only; ready to play locally,
    unpacked from the zips below)
    build/release/Legion-<windows|macos>-<playtest|dev>-<version>.zip (the four release zips)

Build rules (owner, 3-4 Dec 2026; every build must follow them, tools/tests/test_build_rules.py checks):
    every build is build/<platform>-<channel>/Legion-<channel>.<exe|app> (channel playtest or dev); every
    release zip is build/release/Legion-<platform>-<channel>-<version>.zip; older versions, the old zip names
    (Legion-friends, Legion-dev, Legion-macos) and the old folders build/windows and build/macos are removed.

macOS signing (2 Dec 2026): Godot 4.7.2's built-in signer writes the entitlements' DER blob in a layout current
macOS rejects ("codesign: could not validate entitlement data"), so the app is killed at launch. On a Mac this
script renames the exported Legion.app into the playtest and dev apps and signs each with Apple's codesign (same
entitlements as the preset). Other systems have no codesign: there the macOS export is NOT RUN (a Mac makes it).

Safety:
- After a Windows export, rebuilds build/release/Legion-windows-playtest-<version>.zip and
  Legion-windows-dev-<version>.zip
  (owner, 17 Nov). Zip names carry config/version (owner, 3 Dec); older versions of each zip are removed.
- Refuses to run while any process named Legion* is running (the game or the dev build): overwriting the
  pck under a live game breaks its art loading. It never kills anything.
- The macOS zips are made in a scratch folder, checked, and only then moved into build/release, so a failed
  export never replaces a good zip with a half-written one.
- Every step is verified (exit code, fresh files, contents) and a failed step makes the whole run exit 1
  with FAILED in the summary. Nothing is reported as exported unless it was checked.
- Run it from the repo that holds the commit you want to ship. In a git worktree, pass --build-dir if the
  builds belong in the main tree's build/ folder.

The Godot executable comes from --godot, then the GODOT environment variable, then the default path below.
"""
import argparse
import os
import shutil
import subprocess
import sys
import time
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import publish_github  # noqa: E402  (zip names, the version, the Windows zips)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT = os.path.join(ROOT, "legion")
DEFAULT_GODOT = os.path.join(os.path.expanduser("~"), "Downloads", "Godot_v4.7.2-stable_win64.exe", "Godot_v4.7.2-stable_win64_console.exe")
WINDOWS_PRESET = "Windows Desktop"
MACOS_PRESET = "macOS"
PLAYTEST_APP = publish_github.MACOS_APPS[publish_github.MACOS_BASE]   # "Legion-playtest" (owner, 4 Dec 2026)
DEV_APP = publish_github.MACOS_APPS[publish_github.MACOS_DEV_BASE]    # "Legion-dev"
GODOT_APP = "Legion"   # the .app and executable name Godot's macOS export writes (config/name)


def macos_required(app=PLAYTEST_APP):
    """Members an exported macOS zip of `app` ("Legion-playtest" or "Legion-dev") must hold."""
    return ["%s.app/Contents/MacOS/%s" % (app, app), "%s.app/Contents/Info.plist" % app,
            "%s.app/Contents/Resources/%s.pck" % (app, app), "%s.app/Contents/_CodeSignature/CodeResources" % app,
            "%s.app/Contents/Frameworks/libgodotsteam.macos.template_release.universal.dylib" % app,
            "%s.app/Contents/Frameworks/libsteam_api.dylib" % app]


MACOS_REQUIRED = macos_required()
FORBIDDEN_IN_PCK = ("tests/", "addons/gdUnit4", "addons/legion_export", "reports/")
# The macOS preset's codesign/entitlements/* switches that are on, as Apple entitlement keys.
MACOS_ENTITLEMENTS = ["com.apple.security.cs.allow-jit", "com.apple.security.cs.allow-unsigned-executable-memory",
                      "com.apple.security.cs.allow-dyld-environment-variables",
                      "com.apple.security.cs.disable-library-validation"]


def running_legion(tasklist_csv):
    """Names of the Legion* processes in `tasklist /FO CSV /NH` output (one quoted image name per line)."""
    found = []
    for line in tasklist_csv.splitlines():
        line = line.strip()
        if not line.startswith('"'):
            continue
        name = line.split('","')[0].strip('"')
        # 2026-11-17: also the game's old name (RLDB.exe, RLDB-dev.exe): a build exported before the rename
        # still runs from these build folders, and the export rewrites or removes files it reads lazily.
        if name.lower().startswith(("legion", "rldb")):
            found.append(name)
    return found


def legion_processes():
    """The running Legion* processes. Raises RuntimeError if the process list cannot be read: an export must
    not go ahead on a guess."""
    if os.name == "nt":
        r = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], capture_output=True, text=True)
        if r.returncode != 0:
            raise RuntimeError("tasklist failed: " + (r.stderr or r.stdout).strip())
        return running_legion(r.stdout)
    r = subprocess.run(["ps", "-A", "-o", "comm="], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("ps failed: " + (r.stderr or r.stdout).strip())
    return [os.path.basename(n) for n in r.stdout.split("\n") if os.path.basename(n).lower().startswith("legion")]


def pck_paths(data):
    """File paths in a Godot 4 .pck (format 3) held in memory."""
    import struct
    if data[:4] != b"GDPC":
        raise ValueError("not a Godot pck")
    dir_off = struct.unpack("<Q", data[32:40])[0]
    count = struct.unpack("<I", data[dir_off:dir_off + 4])[0]
    p, out = dir_off + 4, []
    for _ in range(count):
        n = struct.unpack("<I", data[p:p + 4])[0]
        out.append(data[p + 4:p + 4 + n].rstrip(b"\0").decode("utf-8"))
        p += 4 + n + 8 + 8 + 16 + 4
    return out


def check_macos_zip(path, app=PLAYTEST_APP):
    """Problems with an exported macOS zip of `app`, as a list of strings (empty = good)."""
    problems = []
    try:
        with zipfile.ZipFile(path) as z:
            names = set(z.namelist())
            bad = z.testzip()
            if bad:
                problems.append("corrupt member " + bad)
            for n in macos_required(app):
                if n not in names:
                    problems.append("missing " + n)
            if not problems:
                exe = "%s.app/Contents/MacOS/%s" % (app, app)
                head = z.read(exe)[:8]
                if head[:4] != b"\xca\xfe\xba\xbe" or head[4:8] != b"\x00\x00\x00\x02":
                    problems.append(exe + " is not a 2-architecture universal binary")
                pck = pck_paths(z.read("%s.app/Contents/Resources/%s.pck" % (app, app)))
                leaked = [n for n in pck if any(f in n for f in FORBIDDEN_IN_PCK)]
                if leaked:
                    problems.append("pck holds excluded paths, e.g. " + leaked[0])
                kinds = {k for k in ("s3tc", "etc2") if any(n.endswith(k + ".ctex") for n in pck)}
                if kinds != {"s3tc", "etc2"}:
                    problems.append("pck lacks a texture format (has %s; needs s3tc and etc2)" % sorted(kinds))
    except (zipfile.BadZipFile, OSError, ValueError) as e:
        problems.append("unreadable: %s" % e)
    return problems


def check_windows(build_dir, since):
    """Problems with the Windows playtest and dev folders after an export that started at `since`."""
    problems = []
    for folder, exe, pck in publish_github.BUILDS.values():
        folder = os.path.basename(folder)
        for f in [exe, pck] + publish_github.SHARED_FILES:
            p = os.path.join(build_dir, folder, f)
            if not os.path.exists(p):
                problems.append("missing %s/%s" % (folder, f))
            elif f.endswith((".exe", ".pck")) and os.path.getmtime(p) < since:
                problems.append("%s/%s was not rewritten by this export" % (folder, f))
    return problems


def remove_legacy_folder(build_dir, platform):
    """Owner, 4 Dec 2026: after a good export of `platform`, removes its pre-4-Dec build folder (build/windows or
    build/macos), which the new per-channel folders replace. Returns the removed path or None."""
    old = os.path.join(build_dir, publish_github.LEGACY_FOLDERS[platform])
    if not os.path.isdir(old):
        return None
    shutil.rmtree(old)
    print("Removed the old build folder " + old, flush=True)
    return old


def godot(godot_exe, *args):
    """Runs Godot in legion/. Returns (exit code, output)."""
    print("+ godot " + " ".join(args), flush=True)
    r = subprocess.run([godot_exe, "--headless", "--path", PROJECT, *args], capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    return r.returncode, (r.stdout or "") + (r.stderr or "")


def tail(text, n=25):
    return "\n".join(text.strip().splitlines()[-n:])


def export_windows(godot_exe, build_dir):
    since = time.time() - 2
    folder, exe, pck = publish_github.BUILDS[publish_github.build_name("windows", "playtest")]
    out = os.path.join(build_dir, os.path.basename(folder), exe)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    appid = os.path.join(os.path.dirname(out), "steam_appid.txt")
    if not os.path.exists(appid):   # the exporter does not create it; the dev copy takes it from here
        with open(appid, "w", encoding="ascii", newline="") as f:
            f.write("480")          # Spacewar, the Steam dev App ID (project.godot [steam] app_id)
        print("Wrote %s (App ID 480)." % appid)
    code, text = godot(godot_exe, "--export-release", WINDOWS_PRESET, out)
    if code != 0:
        return ["godot exited %d:\n%s" % (code, tail(text))]
    # The legion_export plugin writes the dev copy; if its pck is older, copy it (as the handoff says).
    dev_folder, _, dev_pck_name = publish_github.BUILDS[publish_github.build_name("windows", "dev")]
    dev_pck = os.path.join(build_dir, os.path.basename(dev_folder), dev_pck_name)
    play_pck = os.path.join(os.path.dirname(out), pck)
    if os.path.exists(dev_pck) and os.path.getmtime(dev_pck) < os.path.getmtime(play_pck):
        shutil.copyfile(play_pck, dev_pck)
    problems = check_windows(build_dir, since)
    if not problems:
        remove_legacy_folder(build_dir, "windows")
    return problems


def run(*cmd):
    """Runs a command. Returns (exit code, output)."""
    r = subprocess.run(list(cmd), capture_output=True, text=True, encoding="utf-8", errors="replace")
    return r.returncode, (r.stdout or "") + (r.stderr or "")


def sign_app(app, scratch):
    """Signs the .app at `app` with Apple's codesign (ad-hoc, hardened runtime, the preset's entitlements),
    libraries first, then verifies it. macOS only. Returns problems as a list of strings (empty = good)."""
    plist = os.path.join(scratch, "entitlements.plist")
    with open(plist, "w", encoding="utf-8", newline="\n") as f:
        f.write('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" '
                '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n')
        for key in MACOS_ENTITLEMENTS:
            f.write("\t<key>%s</key><true/>\n" % key)
        f.write("</dict>\n</plist>\n")
    steps = []
    frameworks = os.path.join(app, "Contents", "Frameworks")
    if os.path.isdir(frameworks):   # sign the libraries first: signing the app seals their signatures
        for name in sorted(os.listdir(frameworks)):
            if name.endswith(".dylib"):
                steps.append(["codesign", "-f", "-s", "-", "--options", "runtime", os.path.join(frameworks, name)])
    steps += [["codesign", "-f", "-s", "-", "--options", "runtime", "--entitlements", plist, app],
              ["codesign", "-v", "--deep", "--strict", app]]
    for cmd in steps:
        code, text = run(*cmd)
        if code != 0:
            return ["%s exited %d:\n%s" % (" ".join(cmd[:2]), code, tail(text))]
    code, text = run("codesign", "-d", "--entitlements", "-", app)
    if code != 0 or "could not validate" in text or any(k not in text for k in MACOS_ENTITLEMENTS):
        return ["re-signed entitlements do not validate:\n" + tail(text)]
    return []


def zip_app(app, zip_path):
    """Zips the .app at `app` into zip_path (replacing it) the way macOS expects. Returns problems."""
    if os.path.exists(zip_path):
        os.remove(zip_path)
    code, text = run("ditto", "-c", "-k", "--norsrc", "--keepParent", app, zip_path)
    if code != 0:
        return ["ditto (zip) exited %d:\n%s" % (code, tail(text))]
    return []


def unpack_export(zip_path, scratch):
    """Unpacks the Godot export zip into <scratch>/unpacked. Returns (path of its Legion.app, problems)."""
    unpacked = os.path.join(scratch, "unpacked")
    app = os.path.join(unpacked, GODOT_APP + ".app")
    code, text = run("ditto", "-x", "-k", zip_path, unpacked)
    if code != 0:
        return app, ["ditto (unzip) exited %d:\n%s" % (code, tail(text))]
    if not os.path.isdir(app):
        return app, ["the export zip holds no %s.app" % GODOT_APP]
    return app, []


def make_channel_app(src_app, scratch, name, id_suffix=""):
    """Owner, 4 Dec 2026: build/<platform>-<channel>/Legion-<channel>. Copies Godot's Legion.app at `src_app` to
    <scratch>/<name>/<name>.app with its executable and pack renamed `name` (Godot loads <executable>.pck from
    Resources; the game labels telemetry `dev` from an executable whose name ends in "-dev",
    TelemetryConfig.is_dev_executable), its bundle name `name` and `id_suffix` added to the bundle id, then signs
    it (sign_app). Returns (path, problems)."""
    app = os.path.join(scratch, name, name + ".app")
    shutil.rmtree(os.path.dirname(app), ignore_errors=True)
    os.makedirs(os.path.dirname(app))
    code, text = run("ditto", src_app, app)
    if code != 0:
        return app, ["ditto (copy) exited %d:\n%s" % (code, tail(text))]
    contents = os.path.join(app, "Contents")
    os.replace(os.path.join(contents, "MacOS", GODOT_APP), os.path.join(contents, "MacOS", name))
    os.replace(os.path.join(contents, "Resources", GODOT_APP + ".pck"), os.path.join(contents, "Resources", name + ".pck"))
    plist = os.path.join(contents, "Info.plist")
    code, text = run("plutil", "-extract", "CFBundleIdentifier", "raw", "-o", "-", plist)
    if code != 0:
        return app, ["Info.plist has no CFBundleIdentifier:\n" + tail(text)]
    for key, value in (("CFBundleExecutable", name), ("CFBundleIdentifier", text.strip() + id_suffix),
                       ("CFBundleName", name), ("CFBundleDisplayName", name)):
        code, text2 = run("plutil", "-replace", key, "-string", value, plist)
        if code != 0:
            return app, ["plutil %s exited %d:\n%s" % (key, code, tail(text2))]
    return app, sign_app(app, scratch)


def install_local_app(zip_path, build_dir, scratch, base):
    """Owner, 3-4 Dec 2026: every macOS export also leaves a playable build/<macos-channel>/<app>.app, unpacked from
    the exact zip that gets published. The new app is unpacked and verified first, then swapped in, so a failure
    keeps the old app. Returns problems as a list of strings (empty = good)."""
    app_name = publish_github.MACOS_APPS[base]
    staged = os.path.join(scratch, "local-" + app_name)
    code, text = run("ditto", "-x", "-k", zip_path, staged)
    if code != 0:
        return ["unpacking the local %s.app: ditto exited %d:\n%s" % (app_name, code, tail(text))]
    new_app = os.path.join(staged, app_name + ".app")
    code, text = run("codesign", "-v", "--deep", "--strict", new_app)
    if code != 0:
        return ["the local %s.app does not verify:\n%s" % (app_name, tail(text))]
    folder = os.path.join(build_dir, publish_github.build_folder(base))
    os.makedirs(folder, exist_ok=True)
    app = os.path.join(folder, app_name + ".app")
    shutil.rmtree(app, ignore_errors=True)
    os.replace(new_app, app)
    print("Local build ready to play: " + app, flush=True)
    return []


def export_macos(godot_exe, build_dir):
    """Exports macOS once, makes the playtest app (Legion-playtest.app) and the dev app (Legion-dev.app) from it,
    signs, zips and checks both, moves the zips to build/release/ and unpacks each app into its own folder
    (build/macos-playtest, build/macos-dev) to play locally. A Mac only (codesign, ditto, plutil)."""
    if sys.platform != "darwin":
        return ["macOS builds are made on a Mac only (codesign); run with --only windows here"]
    scratch = os.path.join(build_dir, ".export-tmp-macos")
    shutil.rmtree(scratch, ignore_errors=True)
    os.makedirs(scratch)
    try:
        tmp_zip = os.path.join(scratch, "godot-export.zip")
        code, text = godot(godot_exe, "--export-release", MACOS_PRESET, tmp_zip)
        if code != 0:
            return ["godot exited %d:\n%s" % (code, tail(text))]
        if not os.path.exists(tmp_zip):
            return ["godot reported success but wrote no zip:\n" + tail(text)]
        src_app, problems = unpack_export(tmp_zip, scratch)
        if problems:
            return problems
        zips = []
        for base, id_suffix in ((publish_github.MACOS_BASE, ""), (publish_github.MACOS_DEV_BASE, ".dev")):
            name = publish_github.MACOS_APPS[base]
            app, problems = make_channel_app(src_app, scratch, name, id_suffix)
            z = os.path.join(scratch, base + ".zip")
            problems = problems or zip_app(app, z)
            problems = problems or check_macos_zip(z, name)
            if problems:
                return ["%s: %s" % (base, p) for p in problems]
            print("Built, signed and checked %s.app." % name, flush=True)
            zips.append((base, z))
        ver = publish_github.version()
        release_dir = os.path.join(build_dir, publish_github.RELEASE_DIR)   # owner, 4 Dec 2026
        os.makedirs(release_dir, exist_ok=True)
        for base, z in zips:
            name = publish_github.asset_file(base, ver)
            final_zip = os.path.join(release_dir, name)
            os.replace(z, final_zip)
            publish_github.tidy_zips(build_dir, base, name)
            print("macOS zip: " + final_zip, flush=True)
            problems += install_local_app(final_zip, build_dir, scratch, base)
        if not problems:
            remove_legacy_folder(build_dir, "macos")
        return problems
    finally:
        shutil.rmtree(scratch, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--only", choices=["windows", "macos"], help="export just one platform")
    ap.add_argument("--godot", default=os.environ.get("GODOT", DEFAULT_GODOT), help="Godot 4.7.2 console exe")
    ap.add_argument("--build-dir", default=os.path.join(ROOT, "build"))
    ap.add_argument("--skip-import", action="store_true", help="skip the `--import` pass (the .godot cache is fresh)")
    ap.add_argument("--check", action="store_true", help="only check that an export is allowed, then stop")
    a = ap.parse_args()

    try:
        busy = legion_processes()
    except RuntimeError as e:
        sys.exit("REFUSED: cannot tell whether Legion is running (%s). Not exporting." % e)
    if busy:
        sys.exit("REFUSED: %s is running. Close it first (overwriting the pck under a live game breaks its art). "
                 "Nothing was exported." % ", ".join(sorted(set(busy))))
    if not os.path.exists(a.godot):
        sys.exit("Godot not found at %s. Pass --godot or set GODOT." % a.godot)
    print("No Legion process is running; export allowed.")
    if a.check:
        return
    build_dir = os.path.abspath(a.build_dir)
    print("Build folder: " + build_dir)

    if not a.skip_import:
        code, text = godot(a.godot, "--import")
        if code != 0:
            sys.exit("FAILED: godot --import exited %d:\n%s" % (code, tail(text)))
    steps = []
    if a.only in (None, "windows"):
        steps.append(("Windows playtest + dev", export_windows))
    mac_here = sys.platform == "darwin" or a.only == "macos"   # --only macos off a Mac fails loudly in export_macos
    if a.only in (None, "macos") and mac_here:
        steps.append(("macOS", export_macos))
    elif a.only is None:
        print("NOT RUN macOS playtest + dev: macOS builds are made on a Mac only.")
    failed = False
    for label, fn in steps:
        problems = fn(a.godot, build_dir)
        if problems:
            failed = True
            print("FAILED %s:\n  - %s" % (label, "\n  - ".join(problems)))
        else:
            print("OK     %s (checked)" % label)
    for label, ran in (("Windows playtest + dev", a.only in (None, "windows")), ("macOS", a.only in (None, "macos"))):
        if not ran:
            print("NOT RUN %s (--only %s)" % (label, a.only))
    if failed:
        sys.exit(1)
    # Owner, 17 Nov: the Windows playtest zip (and the dev zip) are rebuilt on every Windows export, so the file to
    # send to testers is never older than the build. Same packaging as tools/publish_github.py (its zip_build).
    if a.only in (None, "windows") and os.path.normcase(build_dir) == os.path.normcase(os.path.join(ROOT, "build")):
        for asset, spec in publish_github.BUILDS.items():
            publish_github.zip_build(asset, *spec)
    elif a.only in (None, "windows"):
        print("NOT RUN zips: --build-dir is not the repo's build/, so the Windows playtest and dev zips were NOT rebuilt.")
    print("All requested exports done. Next: python -I -X utf8 tools/publish_github.py release")


if __name__ == "__main__":
    main()
