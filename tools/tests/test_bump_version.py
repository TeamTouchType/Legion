"""tools/bump_version.py (owner, 3 Dec 2026): one command sets the build version in every file."""
import os
import sys
import tempfile
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import bump_version  # noqa: E402

FILES = {
    bump_version.PROJECT: '[application]\n\nconfig/name="Legion"\nconfig/version="1.2.3"\n',
    bump_version.PRESETS: '[preset.1.options]\n\napplication/short_version="1.2.3"\napplication/version="1.2.3"\n',
    bump_version.IDENTITY_TEST: ('\tassert_str(SteamBridge.build_version()).is_equal("1.2.3")\n'
                                 '\tassert_str(String(x)).is_equal("1.2.3")\n'
                                 '\tassert_array(texts).contains(["Build version 1.2.3"])\n'),
}


class BumpVersionTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        for rel, text in FILES.items():
            path = os.path.join(self.dir.name, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)

    def read(self, rel):
        with open(os.path.join(self.dir.name, rel), encoding="utf-8") as f:
            return f.read()

    def test_next_patch(self):
        self.assertEqual(bump_version.next_patch("0.8.4"), "0.8.5")
        self.assertEqual(bump_version.next_patch("0.8.9"), "0.8.10")

    def test_bump_writes_every_file(self):
        self.assertEqual(bump_version.bump("1.2.4", self.dir.name), "1.2.3")
        self.assertEqual(bump_version.current(self.dir.name), "1.2.4")
        self.assertNotIn("1.2.3", self.read(bump_version.PRESETS))
        test = self.read(bump_version.IDENTITY_TEST)
        self.assertNotIn("1.2.3", test)
        self.assertIn("Build version 1.2.4", test)

    def test_a_mismatch_writes_nothing(self):
        with open(os.path.join(self.dir.name, bump_version.PRESETS), "w", encoding="utf-8") as f:
            f.write('application/short_version="1.2.2"\napplication/version="1.2.3"\n')
        with self.assertRaises(ValueError):
            bump_version.bump("1.2.4", self.dir.name)
        self.assertEqual(bump_version.current(self.dir.name), "1.2.3")
        self.assertIn('"1.2.3"', self.read(bump_version.IDENTITY_TEST))

    def test_bad_or_same_version_is_refused(self):
        for bad in ("1.2", "v1.2.4", "1.2.3"):
            with self.assertRaises(ValueError):
                bump_version.bump(bad, self.dir.name)


if __name__ == "__main__":
    unittest.main()
