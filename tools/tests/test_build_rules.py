"""The owner's build rules (3-4 Dec 2026). Every future build must follow them; this suite fails if a change breaks one.

1. Every release zip lives in build/release/.
2. Names are Legion-<windows|macos>-<playtest|dev>-<version>.zip: four builds, and the non-dev ones say "playtest".
3. Writing a zip removes its older versions and every zip of the old names (Legion-friends, Legion-dev, Legion-macos).
4. There is a macOS dev build (Legion-dev.app) next to the playtest one (Legion.app); a dev build's executable
   ends in "-dev", which is how the game labels its telemetry `dev`.
5. A macOS export also leaves both apps playable in build/macos/.

Run from the repo root:  python3 -I -m unittest discover -s tools/tests -p test_build_rules.py
"""
import contextlib
import io
import os
import re
import sys
import tempfile
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import export_all  # noqa: E402
import publish_github as pg  # noqa: E402

NAME_RULE = re.compile(r"Legion-(windows|macos)-(playtest|dev)-\d+\.\d+\.\d+\.zip")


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
        bases = list(pg.BUILDS) + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]
        self.assertEqual(sorted(bases), ["Legion-macos-dev", "Legion-macos-playtest",
                                         "Legion-windows-dev", "Legion-windows-playtest"])
        for base in bases:
            self.assertRegex(pg.asset_file(base, "0.8.5"), NAME_RULE)

    def test_every_release_zip_is_in_build_release(self):
        for base in list(pg.BUILDS) + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]:
            self.assertEqual(pg.release_zip(base, "0.8.5"), "build/release/%s-0.8.5.zip" % base)

    def test_dev_builds_have_a_dev_executable(self):
        self.assertTrue(pg.BUILDS["Legion-windows-dev"][1].endswith("-dev.exe"))
        self.assertTrue(pg.MACOS_APPS[pg.MACOS_DEV_BASE].endswith("-dev"))
        self.assertEqual(export_all.DEV_APP, pg.MACOS_APPS[pg.MACOS_DEV_BASE])
        self.assertIn("Legion-dev.app/Contents/MacOS/Legion-dev", export_all.macos_required(export_all.DEV_APP))
        self.assertIn("Legion-dev.app/Contents/Resources/Legion-dev.pck", export_all.macos_required(export_all.DEV_APP))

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
        for base in list(pg.BUILDS) + [pg.MACOS_BASE, pg.MACOS_DEV_BASE]:
            self.assertIn(pg.asset_file(base, "0.8.5"), notes)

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
