# Rules for anyone changing code (19 Dec 2026)

- Behaviour stays exactly the same: pixels, timing, sounds, text, saves, network messages, rules. If an item needs a
  behaviour change that is not a plain bug fix, do not do it: describe it in your report for the owner's list.
- Edit only the files your task owns. Re-read a file right before editing it. Someone else is working in other files of the
  same checkout: never revert, reformat or "clean up" hunks that are not yours.
- Never git commit, stash, reset, checkout, switch or push. Never touch legion/private/. No `rm -rf`. Delete a file only when
  your task says so and you proved nothing uses it (src, tests, data, scenes, dynamic names); delete its .uid with it.
- Card wording is verbatim data. Follow CLAUDE.md "show, don't tell". Never change the owner's settings or saves: use the
  test isolation the existing tests use (SeriesStore.DIR, PlayerProgress.persist, settings overrides).
- Tests: every bug fix gets a regression test that you saw fail first. Refactors keep the existing tests green; change a test
  only when it names something you moved or renamed, never its expectation. Run targeted suites while working:
    python3 -I tools/run_tests_parallel.py --shards 3 --out <new dir in /private/tmp/claude-501/s/284471744846/scratchpad> <paths relative to legion/>
  Not the full suite; the lead runs it. After adding a class_name run: Godot --headless --path legion --import
- Windowed Godot only through tools/godot_bg.sh (it gives the owner's app its focus back), and only when you need to look.
- Style: typed GDScript, doc comments on public APIs that state what is true now, no history in comments ("owner, 9 Dec ..."
  belongs in design/). When you touch a function, leave its comments saying the present.
- Final report: what changed per item id, files, tests run with counts, what you skipped and why, anything that would change
  behaviour, bugs found on the way.

## Added when the refactor started

- `production/refactor-2026-12-19/MASTER-LIST.md` decides. Items in its sections 3 (cut) and 4 (owner) are not done. Read your items
  in full in `findings/*.md`; check each claim against today's code first, because reviewers made mistakes and LAN work moved lines.
  Skip an item that turns out wrong or not worth it, and say why.
- Structure first, then bug fixes, in separate passes. Keep a list of which edits belong to which.
- Proof of unchanged rules: /private/tmp/claude-501/s/284471744846/scratchpad/fingerprint.sh /Users/fergusmullineux/Code/legion/legion <out file>,
  compared with /private/tmp/claude-501/s/284471744846/scratchpad/fp_base_0826.txt (both sorted; 8 minutes, 5 processes). Quick version while working: the script
  in tests/perf/behaviour_fingerprint.gd with --games=12 --bots=2 --series=2 --out=..., compared with the same lines of the base.
- Proof of unchanged looks (UI work): GODOT_BG_HOME=<new empty dir> tools/godot_bg.sh --path legion -s res://tests/visual/screen_baseline.gd
  -- <out dir> --baseline-shots --no-steam, then uv run --no-project --with numpy --with pillow python -I
  /private/tmp/claude-501/s/284471744846/scratchpad/shots_compare.py <scratchpad>/ui_a <scratchpad>/ui_b <out dir>. Only the HP bar's glint and the turn
  clock differ between two runs of the same code. One such run at a time: check `pgrep -f screen_baseline` first.
- Old saves: tests/unit/series/save_compat_test.gd and tests/unit/progress/save_compat_player_files_test.gd stay green, unedited.
- Every script loads: the load-all check in tests/tools.
- tools/run_tests_parallel.py now defaults to 10 shards: pass --shards 3, others are working.
- If a safety check stops one of your commands, do not work around it: leave that step, and name it in your report.
- Wide renames across files you do not own: list them in your report instead of doing them.

## Working in your own copy (when your task says so)

- Make it once: cp -cR /Users/fergusmullineux/Code/legion /private/tmp/claude-501/s/284471744846/scratchpad/work_<your package>   (an instant copy on this disk). Edit and test there;
  its tools/run_tests_parallel.py runs on the copy. Use HOME isolation as the runner does; never run git there or in the live tree.
- Bring back only when your package, or a finished step of it, is green in the copy: for each file you changed, check that the live
  file still equals the version you started from (keep a pristine second copy to compare with); if it does, copy yours over; if it
  does not, merge by hand. New files: copy with their .uid. Deleted files: delete in the live tree, with their .uid.
- Then run Godot --headless --path legion --import and your suites once in the live tree, and report any failure that is not yours.

- Since the rules bug fixes the fingerprint to compare with is /private/tmp/claude-501/s/284471744846/scratchpad/fp_after_B.txt (sort -V both sides), not fp_base_0826.txt.

- Since the series package the references are /private/tmp/claude-501/s/284471744846/scratchpad/fp_ref.txt (rules) and saves_ref.txt (saves) in the same folder.
