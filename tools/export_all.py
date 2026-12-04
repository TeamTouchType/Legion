"""Export every Legion build in one go: Windows playtest + dev, and macOS.

    python -I -X utf8 tools/export_all.py                 # import, then Windows (playtest + dev) and macOS
    python -I -X utf8 tools/export_all.py --only macos    # or: --only windows
    python -I -X utf8 tools/export_all.py --check          # only report whether an export would be allowed
    python -I -X utf8 tools/export_all.py --build-dir D:/somewhere/build   # default: <repo>/build

Outputs (what tools/publish_github.py uploads):
    build/windows/Legion.exe + Legion.pck (+ the GodotSteam dll, steam_api64.dll, steam_appid.txt)
    build/windows-dev/Legion-dev.exe + Legion-dev.pck (written by the legion_export editor plugin)
    build/release/Legion-macos-playtest-<version>.zip (Legion.app, universal, ad-hoc signed)
    build/release/Legion-macos-dev-<version>.zip (Legion-dev.app: the same build, telemetry `dev`; a Mac only)
    build/macos/Legion.app, build/macos/Legion-dev.app (on a Mac: unpacked from those zips, ready to play
    locally; not uploaded)

Build rules (owner, 3-4 Dec 2026; every build must follow them, tools/tests/test_build_rules.py checks):
    every release zip is build/release/Legion-<windows|macos>-<playtest|dev>-<version>.zip; older versions
    and the old names (Legion-friends, Legion-dev, Legion-macos) are removed; a macOS export also leaves
    playable apps in build/macos/.

macOS signing (2 Dec 2026): Godot 4.7.2's built-in signer writes the entitlements' DER blob in a layout current
macOS rejects ("codesign: could not validate entitlement data"), so the app is killed at launch. On a Mac this
script re-signs Legion.app with Apple's codesign (same entitlements as the preset) before checking the zip. On
other systems codesign is unavailable: the zip is exported as before and a WARNING says it will not launch.

Safety:
- After a Windows export, rebuilds build/release/Legion-windows-playtest-<version>.zip and
  Legion-windows-dev-<version>.zip
  (owner, 17 Nov). Zip names carry config/version (owner, 3 Dec); older versions of each zip are removed.
- Refuses to run while any process named Legion* is running (the game or the dev build): overwriting the
  pck under a live game breaks its art loading. It never kills anything.
- The macOS zip is exported to a scratch folder, checked, and only then moved into build/macos, so a failed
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
WINDOWS_FILES = ["Legion.exe", "Legion.pck", "libgodotsteam.windows.template_release.x86_64.dll", "steam_api64.dll",
                 "steam_appid.txt"]
DEV_FILES = ["Legion-dev.exe", "Legion-dev.pck"]
def macos_required(app="Legion"):
    """Members an exported macOS zip of `app` ("Legion" or the dev copy "Legion-dev") must hold."""
    return ["%s.app/Contents/MacOS/%s" % (app, app), "%s.app/Contents/Info.plist" % app,
            "%s.app/Contents/Resources/%s.pck" % (app, app), "%s.app/Contents/_CodeSignature/CodeResources" % app,
            "%s.app/Contents/Frameworks/libgodotsteam.macos.template_release.universal.dylib" % app,
            "%s.app/Contents/Frameworks/libsteam_api.dylib" % app]


MACOS_REQUIRED = macos_required()
DEV_APP = "Legion-dev"   # owner, 4 Dec 2026: a macOS dev build, like build/windows-dev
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


def check_macos_zip(path, app="Legion"):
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
    for folder, files in (("windows", WINDOWS_FILES), ("windows-dev", DEV_FILES)):
        for f in files:
            p = os.path.join(build_dir, folder, f)
            if not os.path.exists(p):
                problems.append("missing %s/%s" % (folder, f))
            elif f.endswith((".exe", ".pck")) and os.path.getmtime(p) < since:
                problems.append("%s/%s was not rewritten by this export" % (folder, f))
    return problems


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
    out = os.path.join(build_dir, "windows", "Legion.exe")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    appid = os.path.join(os.path.dirname(out), "steam_appid.txt")
    if not os.path.exists(appid):   # hand-placed once in build/windows; the exporter does not create it
        with open(appid, "w", encoding="ascii", newline="") as f:
            f.write("480")          # Spacewar, the Steam dev App ID (project.godot [steam] app_id)
        print("Wrote %s (App ID 480)." % appid)
    code, text = godot(godot_exe, "--export-release", WINDOWS_PRESET, out)
    if code != 0:
        return ["godot exited %d:\n%s" % (code, tail(text))]
    # The legion_export plugin writes the dev copy; if its pck is older, copy it (as the handoff says).
    dev_pck = os.path.join(build_dir, "windows-dev", "Legion-dev.pck")
    if os.path.exists(dev_pck) and os.path.getmtime(dev_pck) < os.path.getmtime(out.replace(".exe", ".pck")):
        shutil.copyfile(out.replace(".exe", ".pck"), dev_pck)
    return check_windows(build_dir, since)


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


def resign_macos_zip(zip_path, scratch):
    """Re-signs Legion.app inside zip_path (see sign_app) and rezips it in place, leaving the signed app in
    <scratch>/unpacked/Legion.app. macOS only. Returns problems as a list of strings (empty = good)."""
    unpacked = os.path.join(scratch, "unpacked")
    app = os.path.join(unpacked, "Legion.app")
    code, text = run("ditto", "-x", "-k", zip_path, unpacked)
    if code != 0:
        return ["ditto (unzip) exited %d:\n%s" % (code, tail(text))]
    if not os.path.isdir(app):
        return ["the zip holds no Legion.app to re-sign"]
    problems = sign_app(app, scratch)
    if problems:
        return problems
    os.remove(zip_path)
    code, text = run("ditto", "-c", "-k", "--norsrc", "--keepParent", app, zip_path)
    if code != 0:
        return ["ditto (rezip) exited %d:\n%s" % (code, tail(text))]
    return []


def make_dev_app(app, scratch):
    """Owner, 4 Dec 2026: the macOS dev build. Copies the signed Legion.app at `app` to <scratch>/dev/Legion-dev.app
    with its executable and pack renamed "Legion-dev" (the game labels telemetry from an executable whose name
    ends in "-dev" as `dev`, TelemetryConfig.is_dev_executable; Godot loads <executable>.pck from Resources),
    a ".dev" bundle id, then signs it again. Returns (path, problems)."""
    dev = os.path.join(scratch, "dev", DEV_APP + ".app")
    shutil.rmtree(os.path.dirname(dev), ignore_errors=True)
    os.makedirs(os.path.dirname(dev))
    code, text = run("ditto", app, dev)
    if code != 0:
        return dev, ["ditto (copy) exited %d:\n%s" % (code, tail(text))]
    contents = os.path.join(dev, "Contents")
    os.replace(os.path.join(contents, "MacOS", "Legion"), os.path.join(contents, "MacOS", DEV_APP))
    os.replace(os.path.join(contents, "Resources", "Legion.pck"), os.path.join(contents, "Resources", DEV_APP + ".pck"))
    plist = os.path.join(contents, "Info.plist")
    code, text = run("plutil", "-extract", "CFBundleIdentifier", "raw", "-o", "-", plist)
    if code != 0:
        return dev, ["Info.plist has no CFBundleIdentifier:\n" + tail(text)]
    for key, value in (("CFBundleExecutable", DEV_APP), ("CFBundleIdentifier", text.strip() + ".dev"),
                       ("CFBundleName", DEV_APP), ("CFBundleDisplayName", DEV_APP)):
        code, text2 = run("plutil", "-replace", key, "-string", value, plist)
        if code != 0:
            return dev, ["plutil %s exited %d:\n%s" % (key, code, tail(text2))]
    return dev, sign_app(dev, scratch)


def install_local_app(zip_path, build_dir, scratch, app_name="Legion"):
    """Owner, 3 Dec 2026: every macOS export also leaves a playable build/macos/<app_name>.app, unpacked from the
    exact zip that gets published. The new app is unpacked and verified first, then swapped in, so a failure
    keeps the old app. Returns problems as a list of strings (empty = good)."""
    staged = os.path.join(scratch, "local-" + app_name)
    code, text = run("ditto", "-x", "-k", zip_path, staged)
    if code != 0:
        return ["unpacking the local %s.app: ditto exited %d:\n%s" % (app_name, code, tail(text))]
    new_app = os.path.join(staged, app_name + ".app")
    code, text = run("codesign", "-v", "--deep", "--strict", new_app)
    if code != 0:
        return ["the local %s.app does not verify:\n%s" % (app_name, tail(text))]
    app = os.path.join(build_dir, "macos", app_name + ".app")
    shutil.rmtree(app, ignore_errors=True)
    os.replace(new_app, app)
    print("Local build ready to play: " + app, flush=True)
    return []


def export_macos(godot_exe, build_dir):
    """Exports the macOS playtest zip (Legion.app) and, on a Mac, the dev zip (Legion-dev.app), checks both,
    moves them to build/release/ and unpacks both apps into build/macos/ to play locally."""
    scratch = os.path.join(build_dir, "macos", ".export-tmp")
    shutil.rmtree(scratch, ignore_errors=True)
    os.makedirs(scratch)
    tmp_zip = os.path.join(scratch, "Legion-macos.zip")
    code, text = godot(godot_exe, "--export-release", MACOS_PRESET, tmp_zip)
    if code != 0:
        shutil.rmtree(scratch, ignore_errors=True)
        return ["godot exited %d:\n%s" % (code, tail(text))]
    if not os.path.exists(tmp_zip):
        shutil.rmtree(scratch, ignore_errors=True)
        return ["godot reported success but wrote no zip:\n" + tail(text)]
    zips = [(publish_github.MACOS_BASE, "Legion", tmp_zip)]
    if sys.platform == "darwin":
        problems = resign_macos_zip(tmp_zip, scratch)
        if problems:
            shutil.rmtree(scratch, ignore_errors=True)
            return ["re-signing failed: " + p for p in problems]
        print("Re-signed Legion.app with codesign (entitlements validate).", flush=True)
        dev_app, problems = make_dev_app(os.path.join(scratch, "unpacked", "Legion.app"), scratch)
        dev_zip = os.path.join(scratch, "Legion-macos-dev.zip")
        problems = problems or zip_app(dev_app, dev_zip)
        if problems:
            shutil.rmtree(scratch, ignore_errors=True)
            return ["macOS dev build failed: " + p for p in problems]
        print("Built and signed Legion-dev.app.", flush=True)
        zips.append((publish_github.MACOS_DEV_BASE, DEV_APP, dev_zip))
    else:
        print("WARNING macOS: exported on %s, where codesign is unavailable. Godot's built-in signature has "
              "entitlements current macOS rejects, so this Legion.app is killed at launch, and no macOS dev "
              "build is made. Re-export on a Mac (this script re-signs it there)." % sys.platform, flush=True)
    problems = []
    for base, app, z in zips:
        problems += ["%s: %s" % (base, p) for p in check_macos_zip(z, app)]
    if not problems:
        ver = publish_github.version()
        release_dir = os.path.join(build_dir, publish_github.RELEASE_DIR)   # owner, 4 Dec 2026
        os.makedirs(release_dir, exist_ok=True)
        for base, app, z in zips:
            name = publish_github.asset_file(base, ver)
            final_zip = os.path.join(release_dir, name)
            os.replace(z, final_zip)
            publish_github.tidy_zips(build_dir, base, name)
            print("macOS zip: " + final_zip, flush=True)
            if sys.platform == "darwin":
                problems += install_local_app(final_zip, build_dir, scratch, app)
    shutil.rmtree(scratch, ignore_errors=True)
    return problems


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
    if a.only in (None, "macos"):
        steps.append(("macOS", export_macos))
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
    # Owner, 17 Nov: the friends zip (and the dev zip) are rebuilt on every Windows export, so the file to send
    # to testers is never older than the build. Same packaging as tools/publish_github.py (its zip_build).
    if a.only in (None, "windows") and os.path.normcase(build_dir) == os.path.normcase(os.path.join(ROOT, "build")):
        for asset, spec in publish_github.BUILDS.items():
            publish_github.zip_build(asset, *spec)
    elif a.only in (None, "windows"):
        print("NOT RUN zips: --build-dir is not the repo's build/, so the friends and dev zips were NOT rebuilt.")
    print("All requested exports done. Next: python -I -X utf8 tools/publish_github.py release")


if __name__ == "__main__":
    main()
