# tools

Every tool prints its help with `--help` (`python3 -I tools/<tool>.py --help`, `tools/godot_bg.sh --help`) and does nothing else then.

| Tool | What it does |
|---|---|
| `godot_path.py` | The one place that finds Godot (`GODOT` variable, else the usual place). Every other tool asks it. |
| `run_tests_parallel.py` | The gdUnit suite over several headless Godot processes. Reports go to each shard's `user://reports`, never into the project. |
| `check_scripts.py` | Every script compiles; `--warnings` counts the engine's warnings per kind and folder. |
| `godot_bg.sh` | Windowed Godot runs (screenshot drivers) that leave the owner's focus alone. |
| `export_all.py`, `publish_github.py`, `bump_version.py`, `macos_launcher/` | Builds, release zips, version number. `FORBIDDEN_IN_PCK` in `export_all.py` fails an export that ships anything but the game, and `app_checks/load_every_script.gd` one whose app can not load all its scripts. |
| `project_files.py` | Shared by the card tools: the project's folders, reading a card sheet or `cards.json`, writing a file safely. |
| `fit_bot_lessons.py` | Turns the bot's lesson games (`legion/tests/perf/bot_lessons.gd`) into `legion/data/bot_lessons.json`. Run it again after a card update: [design/bot-v4.md](../design/bot-v4.md). |
| `fit_bot_tuning.py` | Reads the games of `legion/tests/perf/bot_tuner.gd` and says which way each weight of the bot's score should move. |
| `campaign_decks.py` | Checks the campaign decks and writes the review sheet. |
| `card_ledger.py`, `card_test_manifest.py`, `import_cards.py` | Card data, tests manifest and support ledger. |
| `sfx_master.py` | Chooses and masters the sound set in `legion/assets/audio/sfx`. |
| `gen_*.py`, `bake_category_icons.py`, `cutout_characters.py` | One-off art generators. |

The art generators read source images that are not in the repository (the owner's `~/Pictures/legion/...` folders), apart
from `art_sources/` (inputs kept here for a generator). Without those images a generator cannot be re-run; the files they
wrote under `legion/assets` are the result.

## Tests

All tests of the tools, one command, from the repo root (seconds):

`python3 -I -X utf8 -m unittest discover -s tools/tests`

It is not part of the game's suite: run it after changing a tool, a sound or the card sheet. `/build-and-release` runs it
before every release. It needs git and Python's standard library only. A test that needs more says so with
`unittest.skipUnless(...)` and a reason; add `-v` to see the reasons.

- Name a new file `test_<what>.py`, or the command does not find it.
- Check dated card texts and numbers against that day's sheet in `rules/sources` (kept, never edited) or a few made-up
  cards, never against the sheet in use: it changes with every delivery.
