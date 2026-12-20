"""Nothing but the game ships (refactor 2026-12-19, SERV-01, TESTS-16): the export presets, FORBIDDEN_IN_PCK, the
folders Godot must not import, the test runner's report folder, and the one place that finds Godot.

No Godot is started: the presets and tool sources are read as text.

Run: python -I -X utf8 -m unittest discover -s tools/tests -p "test_export_rules.py"
"""
import inspect
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(TOOLS)
GAME = os.path.join(ROOT, "legion")
sys.path.insert(0, TOOLS)
import export_all  # noqa: E402
import godot_path  # noqa: E402
import run_tests_parallel  # noqa: E402

# Paths the game itself never needs at run time: each must be left out of both presets.
NOT_THE_GAME = ["tests/x.gd", "addons/gdUnit4/x.gd", "addons/legion_export/x.gd", "addons/godotsteam/editor/x.gd",
                "reports/x.xml", "private/tmp/x.png", "src/dev/x.gd", "assets/icon/legion_icon_macos_1024.png"]


def preset_filters():
    """The exclude_filter of each export preset as a list of patterns."""
    with open(os.path.join(GAME, "export_presets.cfg"), encoding="utf-8") as f:
        text = f.read()
    out = re.findall(r'(?m)^exclude_filter="([^"]*)"$', text)
    return [[p.strip() for p in v.split(",") if p.strip()] for v in out]


def excluded(path, patterns):
    """Godot's exclude_filter: a glob over the path inside res://, `*` also crossing folders."""
    import fnmatch
    return any(fnmatch.fnmatchcase(path, p) for p in patterns)


class PresetFilterTest(unittest.TestCase):
    def test_both_presets_have_the_same_filter(self):
        filters = preset_filters()
        self.assertEqual(len(filters), 2, "the Windows and the macOS preset")
        self.assertEqual(filters[0], filters[1])

    def test_every_non_game_path_is_excluded_by_both_presets(self):
        for patterns in preset_filters():
            for path in NOT_THE_GAME:
                self.assertTrue(excluded(path, patterns), "%s is not excluded" % path)

    def test_game_paths_are_not_excluded(self):
        for patterns in preset_filters():
            for path in ["src/ui/main.gd", "data/cards.json", "assets/icon/legion_icon_256.png", "main.tscn",
                         "addons/godotsteam/godotsteam.gdextension", "src/core/dev_commands.gd"]:
                self.assertFalse(excluded(path, patterns), "%s must ship" % path)

    def test_every_forbidden_name_is_one_the_presets_exclude(self):
        """A name the export check rejects must also be one the presets keep out, or the check fails every export."""
        text = " ".join(export_all.FORBIDDEN_IN_PCK)
        for needle in ("tests/", "gdUnit4", "legion_export", "godotsteam/editor", "reports/", "private/", "src/dev/",
                       "legion_icon_macos_1024"):
            self.assertIn(needle, text)

    def test_the_pck_check_names_a_leak(self):
        leaked = ["res://private/tmp/claude-501/x/logo.png.import", "res://src/dev/f02_driver.gdc",
                  "res://addons/godotsteam/editor/steamworks_panel.gdc"]
        for n in leaked:
            self.assertTrue(any(f in n for f in export_all.FORBIDDEN_IN_PCK), n)
        for n in ["res://src/ui/main.gdc", "res://data/cards.json", "res://src/core/dev_commands.gdc"]:
            self.assertFalse(any(f in n for f in export_all.FORBIDDEN_IN_PCK), n)


class ScratchFolderTest(unittest.TestCase):
    def test_godot_never_imports_private_or_reports(self):
        for folder in ("private", "reports"):
            if os.path.isdir(os.path.join(GAME, folder)):
                self.assertTrue(os.path.isfile(os.path.join(GAME, folder, ".gdignore")), folder + "/.gdignore")

    def test_git_ignores_private_and_reports(self):
        with open(os.path.join(ROOT, ".gitignore"), encoding="utf-8") as f:
            lines = [ln.strip() for ln in f]
        self.assertIn("/legion/private/", lines)
        self.assertTrue("/legion/reports/" in lines or "reports/" in lines)

    def test_the_runner_writes_reports_under_user_not_an_absolute_path(self):
        """gdUnit reads an absolute -rd path as relative to res://, which once put reports in legion/private/tmp."""
        self.assertTrue(run_tests_parallel.REPORT_DIR.startswith("user://"))
        cmd = run_tests_parallel.shard_command("godot", [os.path.join(GAME, "tests", "unit", "a_test.gd")])
        self.assertEqual(cmd[cmd.index("-rd") + 1], run_tests_parallel.REPORT_DIR)
        self.assertEqual(cmd.count("-rd"), 1)
        self.assertIn("res://tests/unit/a_test.gd", cmd)

    def test_the_runner_takes_no_report_folder_from_the_caller(self):
        with open(os.path.join(TOOLS, "run_tests_parallel.py"), encoding="utf-8") as f:
            src = f.read()
        self.assertNotIn('"--rd"', src)
        self.assertNotRegex(src, r'add_argument\("--(report|rd)')


class GodotPathTest(unittest.TestCase):
    def setUp(self):
        self.saved = os.environ.get("GODOT")

    def tearDown(self):
        if self.saved is None:
            os.environ.pop("GODOT", None)
        else:
            os.environ["GODOT"] = self.saved

    def test_an_argument_beats_the_variable_beats_the_default(self):
        os.environ["GODOT"] = "/from/env/godot"
        self.assertEqual(godot_path.find("/from/arg/godot"), "/from/arg/godot")
        self.assertEqual(godot_path.find(), "/from/env/godot")
        os.environ.pop("GODOT")
        self.assertTrue(godot_path.find())

    def test_the_app_bundle_is_found_from_the_program(self):
        self.assertEqual(godot_path.app_bundle("/Applications/Godot.app/Contents/MacOS/Godot"), "/Applications/Godot.app")
        self.assertIsNone(godot_path.app_bundle("/usr/local/bin/godot"))

    def test_no_tool_keeps_its_own_godot_path(self):
        for name in ("run_tests_parallel.py", "check_scripts.py", "export_all.py", "godot_bg.sh", "card_test_manifest.py"):
            with open(os.path.join(TOOLS, name), encoding="utf-8") as f:
                text = f.read()
            self.assertNotRegex(text, r'"/Applications/Godot\.app', name)
            self.assertNotIn("Godot_v4", text.replace("Godot_v4.7.2 console", ""), name)


class AppScriptsTest(unittest.TestCase):
    """An export stops when a script does not load inside the exported app (19 Dec 2026: a build that could not start
    passed every other check)."""

    def test_every_script_loads(self):
        self.assertEqual(export_all.script_problems("Godot Engine\nDONE 391 of 391 scripts\n"), [])

    def test_a_script_that_does_not_load_is_named(self):
        text = ('SCRIPT ERROR: Parse Error: Function "free()" not found in base self.\n'
                "          at: GDScript::reload (res://src/ui/inspect/pile_browser.gd:79)\n"
                "LOAD FAILED res://src/ui/inspect/pile_browser.gd\nDONE 390 of 391 scripts\n")
        problems = export_all.script_problems(text)
        self.assertIn("pile_browser.gd:79", problems[0])

    def test_an_app_that_stops_early_or_holds_no_script_is_a_problem(self):
        self.assertTrue(export_all.script_problems("Killed: 9"))
        self.assertTrue(export_all.script_problems("DONE 0 of 0 scripts"))

    def test_an_error_while_the_main_scene_loads_is_a_problem(self):
        self.assertTrue(export_all.script_problems("SCRIPT ERROR: Compile Error\nDONE 391 of 391 scripts"))

    def test_the_mac_export_asks(self):
        self.assertIn("check_app_scripts(app, scratch)", inspect.getsource(export_all.export_macos))


class ToolsStartTest(unittest.TestCase):
    """Every tool prints its help and exits 0, without doing its work (and without its optional packages)."""

    def check_help(self, interpreter, suffix):
        for name in sorted(os.listdir(TOOLS)):
            path = os.path.join(TOOLS, name)
            if not name.endswith(suffix) or not os.path.isfile(path):
                continue
            with self.subTest(tool=name), tempfile.TemporaryDirectory() as cwd:
                r = subprocess.run([*interpreter, path, "--help"], cwd=cwd, capture_output=True, text=True, timeout=60)
                self.assertEqual(r.returncode, 0, (r.stderr or r.stdout)[-300:])
                self.assertGreater(len(r.stdout.strip()), 20, "printed no help")

    def test_each_python_tool_prints_help(self):
        self.check_help([sys.executable, "-I", "-X", "utf8"], ".py")

    @unittest.skipUnless(shutil.which("zsh"), "the shell tools need zsh (not on this computer)")
    def test_each_shell_tool_prints_help(self):
        self.check_help(["zsh"], ".sh")


class ToolTestsAreRunTest(unittest.TestCase):
    """The release runs this whole folder with one command, so no tool test can fail unseen."""

    COMMAND = "-m unittest discover -s tools/tests"

    def test_the_release_steps_and_the_readme_name_the_command(self):
        for path in (os.path.join(ROOT, ".claude", "skills", "build-and-release", "SKILL.md"), os.path.join(TOOLS, "README.md")):
            with open(path, encoding="utf-8") as f:
                self.assertRegex(f.read(), re.escape(self.COMMAND) + r"`", path)

    def test_every_test_file_is_found_by_it(self):
        for name in os.listdir(os.path.join(TOOLS, "tests")):
            if name.endswith(".py"):
                self.assertTrue(name.startswith("test"), name + " is not named test*.py: discover skips it")


class SecondToolsFolderTest(unittest.TestCase):
    def test_the_game_folder_has_no_tools_folder(self):
        self.assertFalse(os.path.exists(os.path.join(GAME, "tools")), "tools live in <repo>/tools")


if __name__ == "__main__":
    unittest.main()
