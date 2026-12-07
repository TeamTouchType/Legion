"""L29 (owner feedback 2026-11-05): the macOS build in the export and release tools.

Covers tools/export_all.py (the Legion-process refusal parser and the macOS zip checks) and the macOS asset and
release notes of tools/publish_github.py. No Godot, no network, no gh: zips and pcks are built in memory.
"""
import contextlib
import io
import os
import struct
import sys
import tempfile
import unittest
import zipfile

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import export_all  # noqa: E402
import publish_github  # noqa: E402

UNIVERSAL = b"\xca\xfe\xba\xbe\x00\x00\x00\x02" + b"\0" * 16
THIN = b"\xcf\xfa\xed\xfe" + b"\0" * 20
VER = "1.2.3"
GOOD_PCK_PATHS = ["res://.godot/imported/a.webp-1.s3tc.ctex", "res://.godot/imported/a.webp-1.etc2.ctex",
                  "res://src/ui/main.gd.remap", "res://data/cards.json"]


def make_pck(paths):
    """A minimal Godot 4 pck (format 3) with an empty body: header, then the directory."""
    header = b"GDPC" + struct.pack("<5I", 3, 4, 6, 1, 2) + struct.pack("<QQ", 0, 40 + 64) + b"\0" * 64
    body = struct.pack("<I", len(paths))
    for p in paths:
        raw = p.encode() + b"\0"
        raw += b"\0" * (-len(raw) % 4)
        body += struct.pack("<I", len(raw)) + raw + struct.pack("<QQ", 0, 0) + b"\0" * 16 + struct.pack("<I", 0)
    return header + body


def make_zip(path, drop=(), binary=UNIVERSAL, pck_paths=GOOD_PCK_PATHS, app=export_all.PLAYTEST_APP, ver=VER):
    with zipfile.ZipFile(path, "w") as z:
        for name in export_all.macos_required(app, ver):
            if name in drop:
                continue
            if name.endswith("Contents/MacOS/" + app):
                z.writestr(name, binary)
            elif name.endswith("Contents/MacOS/" + app + export_all.LAUNCHER_SUFFIX):
                z.writestr(name, UNIVERSAL)
            elif name.endswith(".pck"):
                z.writestr(name, make_pck(pck_paths))
            else:
                z.writestr(name, b"x")


class ExportAllTest(unittest.TestCase):
    def test_macos_zip_without_the_overlay_launcher_is_refused(self):
        # Arrange (owner, 7 Dec 2026: the launcher adds the Steam overlay when Legion is opened from Finder)
        launcher = "Legion-playtest-%s.app/Contents/MacOS/Legion-playtest-launch" % VER
        make_zip(self.zip, drop=(launcher,))
        # Act
        problems = export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER)
        # Assert
        self.assertIn("missing " + launcher, problems)

    def test_the_overlay_launcher_source_adds_steams_overlay_and_execs_the_game(self):
        # Arrange
        with open(export_all.LAUNCHER_SRC, encoding="utf-8") as f:
            src = f.read()
        # Act / Assert: it inserts Steam's overlay library, keeps one already set (Steam launched us), then execs
        self.assertIn("gameoverlayrenderer.dylib", src)
        self.assertIn("DYLD_INSERT_LIBRARIES", src)
        self.assertIn("strstr(current, OVERLAY_NAME) == NULL", src)
        self.assertIn("execv(game, argv)", src)
        self.assertIn('#define SUFFIX "%s"' % export_all.LAUNCHER_SUFFIX, src)

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.zip = os.path.join(self.dir.name, "Legion-macos.zip")

    def test_running_legion_finds_game_and_dev_build_ignores_others(self):
        out = '"Legion.exe","123","Console","1","90,000 K"\n"legion-dev.exe","9","Console","1","1 K"\n' \
              '"Godot_v4.6.1-stable_win64.exe","7","Console","1","1 K"\n"svchost.exe","4","Services","0","1 K"\n'
        self.assertEqual(export_all.running_legion(out), ["Legion.exe", "legion-dev.exe"])

    def test_running_legion_also_finds_a_build_with_the_old_name(self):
        out = '"RLDB.exe","10","Console","1","100 K"\n"RLDB-dev.exe","11","Console","1","100 K"\n'
        self.assertEqual(export_all.running_legion(out), ["RLDB.exe", "RLDB-dev.exe"])

    def test_running_legion_empty_when_nothing_matches(self):
        self.assertEqual(export_all.running_legion('"svchost.exe","4","Services","0","1 K"\n'), [])

    def test_good_macos_zip_has_no_problems(self):
        make_zip(self.zip)
        self.assertEqual(export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER), [])

    def test_missing_signature_is_reported(self):
        sig = "Legion-playtest-1.2.3.app/Contents/_CodeSignature/CodeResources"
        make_zip(self.zip, drop=(sig,))
        self.assertIn("missing " + sig, export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER))

    def test_single_architecture_binary_is_reported(self):
        make_zip(self.zip, binary=THIN)
        self.assertTrue(any("universal" in p for p in export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER)))

    def test_excluded_paths_in_pck_are_reported(self):
        make_zip(self.zip, pck_paths=GOOD_PCK_PATHS + ["res://tests/unit/x_test.gd"])
        self.assertTrue(any("excluded paths" in p for p in export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER)))

    def test_s3tc_only_pck_is_reported(self):
        make_zip(self.zip, pck_paths=[GOOD_PCK_PATHS[0], GOOD_PCK_PATHS[3]])
        self.assertTrue(any("texture format" in p for p in export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER)))

    def test_a_zip_of_the_unversioned_app_is_reported(self):
        with zipfile.ZipFile(self.zip, "w") as z:
            z.writestr("Legion-playtest.app/Contents/MacOS/Legion-playtest", UNIVERSAL)
        self.assertIn("missing Legion-playtest-1.2.3.app/Contents/MacOS/Legion-playtest",
                      export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER))

    def test_garbage_file_is_reported_not_raised(self):
        with open(self.zip, "wb") as f:
            f.write(b"not a zip")
        self.assertTrue(export_all.check_macos_zip(self.zip, export_all.PLAYTEST_APP, VER))


class PublishMacosTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        os.makedirs(os.path.join(self.dir.name, "build", "release"))
        self.zip = os.path.join(self.dir.name, publish_github.macos_zip("1.2.3"))
        self._root = publish_github.ROOT
        publish_github.ROOT = self.dir.name
        self.addCleanup(setattr, publish_github, "ROOT", self._root)

    def run_asset(self):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            result = publish_github.macos_asset("1.2.3")
        return result, buf.getvalue()

    def test_missing_zip_warns_and_returns_none(self):
        result, out = self.run_asset()
        self.assertIsNone(result)
        self.assertIn("WITHOUT this macOS build", out)

    def test_invalid_zip_warns_and_returns_none(self):
        with open(self.zip, "wb") as f:
            f.write(b"junk")
        result, out = self.run_asset()
        self.assertIsNone(result)
        self.assertIn("unusable", out)

    def test_zip_without_the_app_warns_and_returns_none(self):
        with zipfile.ZipFile(self.zip, "w") as z:
            z.writestr("readme.txt", "x")
        result, out = self.run_asset()
        self.assertIsNone(result)
        self.assertIn("missing Legion-playtest-1.2.3.app/Contents/MacOS/Legion-playtest", out)

    def test_good_zip_is_returned_with_its_time(self):
        make_zip(self.zip)
        result, _ = self.run_asset()
        self.assertEqual(result[0], self.zip)
        self.assertEqual(os.path.basename(result[0]), "Legion-macos-playtest-1.2.3.zip")

    def test_release_notes_explain_macos_only_when_shipped(self):
        with_mac = publish_github.release_notes("1.2.3", "abc", "", "- fix", True)
        without = publish_github.release_notes("1.2.3", "abc", "", "- fix", False)
        self.assertIn("Legion-macos-playtest-1.2.3.zip", with_mac)
        self.assertIn("right-click", with_mac)
        self.assertIn("xattr -cr /Applications/Legion-playtest-1.2.3.app", with_mac)
        self.assertIn("move Legion-playtest-1.2.3.app to Applications", with_mac)
        self.assertNotIn("Legion-macos", without)
        self.assertIn("Legion-windows-playtest-1.2.3.zip", without)
        self.assertIn("Legion-windows-dev-1.2.3.zip", without)
        self.assertIn("Legion 1.2.3", with_mac)

    def test_release_notes_keep_extra_text_and_log(self):
        notes = publish_github.release_notes("1.2.3", "abc", "Owner text", "- a change", True)
        self.assertIn("Owner text", notes)
        self.assertIn("- a change", notes)
        self.assertIn("local commit abc", notes)

    def test_a_zip_of_another_version_is_not_used(self):
        make_zip(os.path.join(self.dir.name, publish_github.macos_zip("1.2.2")), ver="1.2.2")
        result, out = self.run_asset()
        self.assertIsNone(result)
        self.assertIn("Legion-macos-playtest-1.2.3.zip not found", out)


class VersionedNamesTest(unittest.TestCase):
    """Owner, 3 Dec 2026: build zips carry the version; only the newest of each is kept."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)

    def touch(self, *names):
        for n in names:
            with open(os.path.join(self.dir.name, n), "wb") as f:
                f.write(b"x")

    def test_asset_file_adds_the_version(self):
        self.assertEqual(publish_github.asset_file("Legion-windows-playtest", "0.8.5"), "Legion-windows-playtest-0.8.5.zip")
        self.assertEqual(publish_github.macos_zip("0.8.5"), "build/release/Legion-macos-playtest-0.8.5.zip")

    def test_drop_other_versions_removes_old_and_unversioned_zips_only(self):
        self.touch("Legion-friends.zip", "Legion-friends-0.8.3.zip", "Legion-friends-0.8.4.zip",
                   "Legion-dev-0.8.3.zip", "Legion-friends-notes.zip", "Legion-friends-0.8.3.zip.tmp")
        removed = publish_github.drop_other_versions(self.dir.name, "Legion-friends", "Legion-friends-0.8.4.zip")
        self.assertEqual(removed, ["Legion-friends-0.8.3.zip", "Legion-friends.zip"])
        self.assertEqual(sorted(os.listdir(self.dir.name)),
                         ["Legion-dev-0.8.3.zip", "Legion-friends-0.8.3.zip.tmp", "Legion-friends-0.8.4.zip",
                          "Legion-friends-notes.zip"])

    def test_drop_other_versions_on_a_missing_folder_is_a_no_op(self):
        self.assertEqual(publish_github.drop_other_versions(os.path.join(self.dir.name, "nope"), "Legion-dev", "x"), [])


if __name__ == "__main__":
    unittest.main()
