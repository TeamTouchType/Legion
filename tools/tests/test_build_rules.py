"""The owner's build rules (3-6 Dec 2026). Every future build must follow them; this suite fails if a change breaks one.

1. Every release zip lives in build/release/.
2. Names are Legion-<windows|macos>-<playtest|dev>-<version>.zip: four builds, and the non-dev ones say "playtest".
3. Writing a zip removes its older versions and every zip of the old names (Legion-friends, Legion-dev, Legion-macos).
4. Every build has its own folder, named like its zip, and its program carries the version like the zip (6 Dec):
   build/<platform>-<channel>/Legion-<channel>-<version>.<exe|app> (build/windows-playtest/Legion-playtest-0.8.7.exe
   + Legion-playtest-0.8.7.pck, build/windows-dev/Legion-dev-0.8.7.exe + .pck, build/macos-playtest/Legion-playtest-0.8.7.app,
   build/macos-dev/Legion-dev-0.8.7.app). Folders have no version. Inside a .app the executable and pck keep the
   plain name (Legion-dev-0.8.7.app/Contents/MacOS/Legion-dev). A dev build's executable is "<name>-dev" or
   "<name>-dev-<version>", which is how the game labels its telemetry `dev`. The zips hold the versioned names.
5. A good export removes the old folders build/windows and build/macos and the older programs in each build folder
   (other versions and the unversioned names), so each folder holds only the current version; a macOS export leaves
   both apps playable.

Run from the repo root:  python3 -I -m unittest discover -s tools/tests -p test_build_rules.py
"""
import contextlib
import io
import os
import re
import sys
import tempfile
import unittest
import zipfile

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import export_all  # noqa: E402
import publish_github as pg  # noqa: E402

NAME_RULE = re.compile(r"Legion-(windows|macos)-(playtest|dev)-\d+\.\d+\.\d+\.zip")
PROGRAM_RULE = re.compile(r"Legion-(playtest|dev)-\d+\.\d+\.\d+\.(exe|pck|app)")
# TelemetryConfig.is_dev_executable (legion/src/telemetry/telemetry_config.gd), on the lowercased basename.
DEV_EXECUTABLE = re.compile(r"-dev(-\d+(\.\d+)*)?$")


class BuildRulesTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.build = os.path.join(self.dir.name, "build")

    def touch(self, rel):
        path = os.path.join(self.build, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(b"x")

    def listing(self):
        out = []
        for folder, _, files in os.walk(self.build):
            out += [os.path.relpath(os.path.join(folder, f), self.build) for f in files]
        return sorted(out)

    def test_the_four_builds_are_named_by_platform_and_channel(self):
        bases = pg.WINDOWS_BASES + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]
        self.assertEqual(sorted(bases), ["Legion-macos-dev", "Legion-macos-playtest",
                                         "Legion-windows-dev", "Legion-windows-playtest"])
        for base in bases:
            self.assertRegex(pg.asset_file(base, "0.8.5"), NAME_RULE)

    def test_every_release_zip_is_in_build_release(self):
        for base in pg.WINDOWS_BASES + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]:
            self.assertEqual(pg.release_zip(base, "0.8.5"), "build/release/%s-0.8.5.zip" % base)

    def test_every_build_has_its_own_folder_and_a_versioned_program(self):
        self.assertEqual(pg.windows_builds("0.8.7"), {
            "Legion-windows-playtest": ("build/windows-playtest", "Legion-playtest-0.8.7.exe", "Legion-playtest-0.8.7.pck"),
            "Legion-windows-dev": ("build/windows-dev", "Legion-dev-0.8.7.exe", "Legion-dev-0.8.7.pck")})
        self.assertEqual(pg.MACOS_APPS, {"Legion-macos-playtest": "Legion-playtest", "Legion-macos-dev": "Legion-dev"})
        self.assertEqual([pg.build_folder(b) for b in (pg.MACOS_BASE, pg.MACOS_DEV_BASE)], ["macos-playtest", "macos-dev"])
        self.assertEqual([pg.app_bundle(b, "0.8.7") for b in (pg.MACOS_BASE, pg.MACOS_DEV_BASE)],
                         ["Legion-playtest-0.8.7.app", "Legion-dev-0.8.7.app"])
        for base in pg.WINDOWS_BASES + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]:
            self.assertRegex(pg.program_file(base, "0.8.7") + ".exe", PROGRAM_RULE)
            self.assertNotIn("0.8.7", pg.build_folder(base))
        self.assertEqual(export_all.PLAYTEST_APP, "Legion-playtest")

    def test_inside_a_macos_bundle_the_executable_and_pck_keep_the_plain_name(self):
        for app, need in ((export_all.PLAYTEST_APP, pg.macos_required("Legion-playtest", "0.8.7")),
                          (export_all.DEV_APP, pg.macos_required("Legion-dev", "0.8.7"))):
            full = export_all.macos_required(app, "0.8.7")
            self.assertIn("%s-0.8.7.app/Contents/MacOS/%s" % (app, app), full)
            self.assertIn("%s-0.8.7.app/Contents/Resources/%s.pck" % (app, app), full)
            self.assertTrue(set(need) <= set(full))

    def test_a_good_export_removes_the_old_build_folders_only(self):
        for rel in ["windows/Legion.exe", "macos/Legion.app/Contents/Info.plist",
                    "windows-playtest/Legion-playtest-0.8.7.exe", "windows-dev/Legion-dev-0.8.7.exe",
                    "macos-dev/Legion-dev-0.8.7.app/Contents/Info.plist", "release/a.zip"]:
            self.touch(rel)
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertTrue(export_all.remove_legacy_folder(self.build, "windows"))
            self.assertTrue(export_all.remove_legacy_folder(self.build, "macos"))
            self.assertIsNone(export_all.remove_legacy_folder(self.build, "macos"))
        self.assertEqual(self.listing(), ["macos-dev/Legion-dev-0.8.7.app/Contents/Info.plist", "release/a.zip",
                                          "windows-dev/Legion-dev-0.8.7.exe", "windows-playtest/Legion-playtest-0.8.7.exe"])

    def test_a_good_export_leaves_only_the_current_version_in_each_build_folder(self):
        keep = ["windows-playtest/Legion-playtest-0.8.7.exe", "windows-playtest/Legion-playtest-0.8.7.pck",
                "windows-playtest/steam_api64.dll", "windows-playtest/steam_appid.txt",
                "windows-playtest/libgodotsteam.windows.template_release.x86_64.dll",
                "windows-playtest/Legion-playtest-notes.txt", "windows-dev/Legion-dev-0.8.7.exe",
                "windows-dev/Legion-dev-0.8.7.pck", "macos-dev/Legion-dev-0.8.7.app/Contents/MacOS/Legion-dev",
                "macos-playtest/Legion-playtest-0.8.7.app/Contents/Info.plist"]
        old = ["windows-playtest/Legion-playtest.exe", "windows-playtest/Legion-playtest.pck",
               "windows-playtest/Legion-playtest-0.8.6.exe", "windows-playtest/Legion-playtest-0.8.6.pck",
               "windows-dev/Legion-dev.exe", "windows-dev/Legion-dev.pck", "windows-dev/Legion-dev-0.8.10.exe",
               "macos-dev/Legion-dev.app/Contents/MacOS/Legion-dev",
               "macos-dev/Legion-dev-0.8.6.app/Contents/MacOS/Legion-dev",
               "macos-playtest/Legion-playtest.app/Contents/Info.plist"]
        for rel in keep + old:
            self.touch(rel)
        with contextlib.redirect_stdout(io.StringIO()):
            removed = [export_all.remove_old_programs(self.build, b, "0.8.7")
                       for b in pg.WINDOWS_BASES + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]]
        self.assertEqual(removed, [
            ["Legion-playtest-0.8.6.exe", "Legion-playtest-0.8.6.pck", "Legion-playtest.exe", "Legion-playtest.pck"],
            ["Legion-dev-0.8.10.exe", "Legion-dev.exe", "Legion-dev.pck"],
            ["Legion-playtest.app"], ["Legion-dev-0.8.6.app", "Legion-dev.app"]])
        self.assertEqual(self.listing(), sorted(keep))

    def test_removing_old_programs_in_a_missing_folder_is_a_no_op(self):
        self.assertEqual(export_all.remove_old_programs(self.build, pg.MACOS_DEV_BASE, "0.8.7"), [])

    def test_a_windows_zip_holds_the_versioned_program(self):
        folder, exe, pck = pg.windows_builds("0.8.7")["Legion-windows-playtest"]
        for f in [exe, pck] + pg.SHARED_FILES:
            self.touch(os.path.join(os.path.basename(folder), f))
        self.touch("release/Legion-windows-playtest-0.8.6.zip")
        with contextlib.redirect_stdout(io.StringIO()):
            out, _ = pg.zip_build("Legion-windows-playtest", folder, exe, pck, ver="0.8.7", build_dir=self.build)
        self.assertEqual(out, os.path.join(self.build, "release", "Legion-windows-playtest-0.8.7.zip"))
        with zipfile.ZipFile(out) as z:
            self.assertEqual(sorted(z.namelist()), sorted(["Legion-playtest-0.8.7.exe", "Legion-playtest-0.8.7.pck"]
                                                          + pg.SHARED_FILES))
        self.assertEqual(os.listdir(os.path.join(self.build, "release")), ["Legion-windows-playtest-0.8.7.zip"])

    def test_dev_builds_have_a_dev_executable(self):
        dev_exe = pg.windows_builds("0.8.7")["Legion-windows-dev"][1]
        play_exe = pg.windows_builds("0.8.7")["Legion-windows-playtest"][1]
        self.assertEqual(dev_exe, "Legion-dev-0.8.7.exe")
        self.assertRegex(dev_exe[:-4].lower(), DEV_EXECUTABLE)
        self.assertNotRegex(play_exe[:-4].lower(), DEV_EXECUTABLE)
        self.assertRegex(pg.MACOS_APPS[pg.MACOS_DEV_BASE].lower(), DEV_EXECUTABLE)
        self.assertNotRegex(pg.MACOS_APPS[pg.MACOS_BASE].lower(), DEV_EXECUTABLE)
        self.assertEqual(export_all.DEV_APP, pg.MACOS_APPS[pg.MACOS_DEV_BASE])
        self.assertIn("Legion-dev-0.8.7.app/Contents/MacOS/Legion-dev", export_all.macos_required(export_all.DEV_APP, "0.8.7"))

    def test_the_game_reads_dev_from_a_versioned_executable(self):
        """Keeps this file's DEV_EXECUTABLE in step with the game's check."""
        src = os.path.join(os.path.dirname(TOOLS), "legion", "src", "telemetry", "telemetry_config.gd")
        with open(src, encoding="utf-8") as f:
            self.assertIn('RegEx.create_from_string("-dev(-\\\\d+(\\\\.\\\\d+)*)?$")', f.read())

    def test_writing_a_zip_removes_old_versions_and_old_names_only(self):
        for rel in ["Legion-friends.zip", "Legion-friends-0.8.4.zip", "Legion-dev-0.8.4.zip",
                    "macos/Legion-macos-0.8.4.zip", "release/Legion-macos-playtest-0.8.4.zip",
                    "release/Legion-macos-playtest-0.8.5.zip", "release/Legion-macos-dev-0.8.4.zip",
                    "release/Legion-windows-dev-0.8.5.zip", "macos/Legion.app/Contents/Info.plist",
                    "windows-dev/Legion-dev.exe", "notes.txt"]:
            self.touch(rel)
        pg.tidy_zips(self.build, pg.MACOS_BASE, "Legion-macos-playtest-0.8.5.zip")
        self.assertEqual(self.listing(), sorted([
            "macos/Legion.app/Contents/Info.plist", "notes.txt", "release/Legion-macos-dev-0.8.4.zip",
            "release/Legion-macos-playtest-0.8.5.zip", "release/Legion-windows-dev-0.8.5.zip",
            "windows-dev/Legion-dev.exe"]))

    def test_release_notes_describe_all_four_zips(self):
        notes = pg.release_notes("0.8.5", "abc", "", "- x", True, True)
        for base in pg.WINDOWS_BASES + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]:
            self.assertIn(pg.asset_file(base, "0.8.5"), notes)

    def test_release_notes_name_the_versioned_programs(self):
        notes = pg.release_notes("0.8.7", "abc", "", "- x", True, True)
        for name in ["Legion-playtest-0.8.7.exe", "Legion-dev-0.8.7.exe", "Legion-playtest-0.8.7.app",
                     "Legion-dev-0.8.7.app", "xattr -cr /Applications/Legion-playtest-0.8.7.app"]:
            self.assertIn(name, notes)
        self.assertNotRegex(notes, r"Legion-(playtest|dev)\.(exe|app)")

    def test_a_missing_macos_dev_zip_is_named_in_a_warning(self):
        old = pg.ROOT
        pg.ROOT = self.dir.name
        self.addCleanup(setattr, pg, "ROOT", old)
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            self.assertIsNone(pg.macos_asset("0.8.5", pg.MACOS_DEV_BASE))
        self.assertIn("Legion-macos-dev-0.8.5.zip not found", buf.getvalue())


if __name__ == "__main__":
    unittest.main()
