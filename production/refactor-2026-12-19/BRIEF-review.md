# Review brief (19 Dec 2026)

Owner's request: "a comprehensive review of all the code and modules and logic ... identify all areas where code has been
shoddily patched together, not reused where it could have been, departs significantly from standard practices or we have
strange code smells corner cases etc ... make a list of everything that could/should be improved following all the standard
coding practices and specific godot project/file structure guidelines ... Do not touch functionality, I want it behaving
exactly the same as it currently does ... Also make sure to look for any bugs."

You are a REVIEWER. Read only. Read the frozen copy of version 0.8.26, never the live tree:
  /private/tmp/claude-501/s/284471744846/scratchpad/base_0826   (= the repo's legion/ folder)
Write exactly one file: production/refactor-2026-12-19/findings/<your-area>.md in the repo
/Users/fergusmullineux/Code/legion. No other writes, no git commands that change anything, no windowed Godot.
Headless Godot on the frozen copy is fine (/Applications/Godot.app/Contents/MacOS/Godot --headless --path <copy> ...).

Context: Godot 4.7.2, GDScript, UI built in code (one .tscn), 24k lines of logic, 90k of UI, 100k of tests. Read
docs/engine-reference/godot/ before judging a 4.4+ API, and .claude/rules/{gameplay-code,ui-code,network-code,ai-code,
engine-code}.md for the house rules. Building UI in code is a settled choice here: do not propose moving screens to scenes.

Actually READ the code of your area, file by file; do not judge by grep alone. Use grep and small scripts to measure
(duplicate blocks, unused functions and signals, untyped declarations, function length, magic numbers, cross-module reach).

Look for:
1. Real bugs: wrong logic, crashes on null or freed nodes, leaked signals, tweens, nodes, races after await, desync between
   host and guest, save and load gaps, off-by-one, state that survives when it should reset. Give a concrete trigger. Try to
   prove it (a headless script or a small test on the frozen copy). Mark PROVEN or SUSPECTED.
2. Duplication: the same logic, widget, constant, style or animation written more than once, when a shared one exists or should.
3. Patches on patches: flags that override flags, special cases stacked on one function, comments telling a history instead of
   the present, code kept for a removed feature, parameters that are always the same.
4. Dead code: unreachable functions, constants, signals, files, assets. PROVE it (no caller in src, tests, data, scenes,
   strings used with call()/get()/has_method, or by name). Test-only callers count as dead in the product: say so.
5. Structure: files doing several jobs, wrong-direction dependencies (core reaching into ui), god objects, private members
   (`_x`) used across files, cycles, statics holding state that should belong to an object.
6. GDScript practice: missing types on public APIs, untyped Dictionaries where a small class or constants would stop
   typo bugs, string keys repeated everywhere, signals vs calls, naming, class layout order, `is_instance_valid` papering
   over ownership, per-frame work that could be event driven.

Do NOT list: pure taste, renames for their own sake, moving code around with no gain, splitting a file only because it is
long, "add more comments". Every item must say what gets concretely better.

Format of the file:
- First: one paragraph on the overall health of the area, honest, with its best and worst parts.
- Then items, most valuable first, each with an id (<AREA>-01 ...):
  ### <id> <title>
  type: bug | duplication | patch | dead | structure | practice      status: PROVEN | SUSPECTED | n/a
  where: file:line, file:line
  problem: what is wrong, with the evidence
  change: the exact change proposed (names, target file, signature)
  gain: what gets better (lines removed, bug class prevented, one place to change)
  risk: low | medium | high, and which tests cover it
  behaviour: none | CHANGES (what the player would notice). Anything that changes behaviour and is not a plain bug must be
  marked CHANGES: the owner decides on those.
- Last: "Looked at and fine": patterns that look odd but should stay, with why, so nobody "fixes" them.

Your final message to me: the file path, counts by type, the five most valuable items, and every PROVEN bug in one line each.
