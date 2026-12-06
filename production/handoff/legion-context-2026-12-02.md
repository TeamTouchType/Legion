# Legion — handoff context for a new agent (2 Dec 2026)

Read this first, then `CLAUDE.md` (root). It replaces `legion-context-2026-11-04.md` as the current picture.
`production/session-state/active.md` is older (October) and partly stale.

## The game
- **Legion: Rise of the Order** (renamed from RLDB on 17 Nov; subtitle changed from "Rise of the Arcane" on
  19 Nov). A 2-player tactical card game: Units on a 2-row field, Spells/Traps/Powers, an Extra Deck of
  Fusion / Arcane (Rune summon, cost "nA") / Spirit (Spent-exhaust summon, cost "nS") units, statuses
  (Buffs/Debuffs/Runes), Type advantage, Transformations. Played as best-of series with a draft, rewards
  between games, bot, hot-seat, LAN and Steam online play, spectators, a tutorial.
- Mechanic names (owner, 17 Nov): Ritual -> **Arcane**, old Arcane -> **Spirit**, Evolution -> **Transformation**.
- Owner: Fergus (GitHub Fergmux). Talks in short messages with typos; wants speed ("hurry", "asap"), likes
  options to pick from (art, sounds), plays the builds and sends screenshot feedback in batches.

## Repo and tools
- Repo root `C:\Users\Fergus\Documents\code\RLDB`, branch `build/legion-game` (renamed from `build/rldb-game`
  on 2 Dec; the Windows checkout needs `git branch -m build/rldb-game build/legion-game` before its next
  publish); `tools/publish_github.py` publishes `main` + `build/legion-game` to the PUBLIC repo `TeamTouchType/Legion` (moved from Fergmux/Legion on 3 Dec 2026; old URLs redirect).
- macOS builds must be exported on a Mac (`tools/export_all.py --only macos`): it renames and signs the apps there,
  because Godot's built-in signer writes entitlements current macOS rejects. A Windows-exported macOS zip
  does not launch.
- Godot 4.7.2 project in `legion/` (GDScript). Code `legion/src/{core,ai,net,ui,tutorial,dev}`, tests
  `legion/tests` (gdUnit4), data `legion/data`, art `legion/assets/art`.
- An old untracked `rldb/` folder still sits at the repo root (leftover from the rename; safe for the owner
  to delete; never add it to git).
- Godot: `/c/Users/Fergus/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.
  Python: `/c/Users/Fergus/AppData/Local/Programs/Python/Python313/python.exe` (run with `-I`; no Pillow —
  use uv: `$(ls -d ~/AppData/Local/Microsoft/WinGet/Packages/astral-sh.uv*/ | head -1)uv.exe run --no-project --with pillow python -I x.py`).
- Full test suite (~6–13 min, run in the background with a log):
  `cd legion; $G --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode -c`
  Single suite: `-a res://tests/<file>`. Run `$G --headless --path . --import` after adding art.
- Export: `python -I -X utf8 tools/export_all.py` (Windows playtest + dev + macOS; `--only windows` is
  faster). It refuses while any `Legion*`/`RLDB*` process runs (never export while the game is open: the
  running game lazily loads textures from the pck). Build rules (owner, 3-4 Dec, every build; `tools/tests/test_build_rules.py`):
  each build in `build/<platform>-<channel>/Legion-<channel>.<exe|app>` (`windows-playtest/Legion-playtest.exe`,
  `windows-dev/Legion-dev.exe`, `macos-playtest/Legion-playtest.app`, `macos-dev/Legion-dev.app`); zips in
  `build/release/` as `Legion-<platform>-<channel>-<version>.zip` (the Windows playtest zip is the one friends get);
  the old `build/windows` and `build/macos` folders are removed by the next good export. Whole release in one go: skill `build-and-release` (3 Dec).
- Publish: skill `publish-release` / `tools/publish_github.py release --notes "..."` (needs gh at
  `C:\Program Files\GitHub CLI` and uv on PATH). Only when the owner asks.
- Bash heredocs mangle `\n`/`\\` in GDScript strings: write Python patch scripts to files, or use the Edit tool.
- Windows **Smart App Control** was in enforce mode and blocked the unsigned GodotSteam DLL ("Bad Image
  0xc0e90002"); the owner chose to turn it off. Without Steam the game still runs (bot/hot-seat/LAN).

## Card data pipeline
- The owner's master sheet is the source of truth. Current pinned source:
  `rules/sources/RLDB Master - Card Database (2026-11-24).csv` (owner's full sheet + typo fixes;
  the owner's original is saved beside it). `rules/sources/active-card-source.json` pins file + sha256.
  A corrected copy is written to `Downloads\Legion - Master - Card Database (updated 24 Nov).csv`.
- Layout (since 24 Nov): `index, disabled, sheet, name, category, race, type, cost, atk, def,
  transformation, T from, T to, condition, On Summon/Play, On Field, On Destruction, description, id`.
  - `index` orders every card list (deck builder, card list, deck viewer, Add a card reward) — owner rule.
  - `disabled` = Y or X switches a card off (Draw Virus 44).
  - `transformation` = the Transform condition; `T from`/`T to` = chain ids (the owner sometimes puts an
    index there by mistake — check). Transform targets are transformation-only (not collectible).
  - `description` = art notes for image generation; never shown in the game.
- Import: `python -I -X utf8 tools/import_cards.py` -> `legion/data/cards.json` (232 cards). After editing
  the CSV, re-pin the sha256 in active-card-source.json, then import.
- Rules code: `legion/src/core/card_scripts.gd` (declarative `t[id] = {...}`), ops in
  effect_ops/summon_ops/special_ops/fusion_ops/battle_ops/match_engine/game_core/effect_engine.
  Tests per card: `test_cNNN_...` with `# @cards NNN`; manifest `tools/card_test_manifest.py` ->
  `legion/tests/cards/manifest.json` (+ `pending.json`).
- When the owner sends a change sheet (BEFORE/AFTER/NEW rows): diff it against the master, flag
  discrepancies (stale BEFORE rows, typos, wrong ids, odd wording), ask about real ambiguities, keep
  wording verbatim except agreed typo fixes, then implement + tests.

## Standing owner rules and preferences
- **UI text rule (CLAUDE.md): show, don't tell** — no hint captions, graphics over text, no duplicated info,
  short labels. When unsure, leave text out and mention it.
- Card wording verbatim (typo fixes only). No keyboard-shortcut hints in the UI.
- Art: generated with OpenAI (`gpt-image-2.5-sunburst`) via the scratchpad script `openai_image.py`
  (key read from env/registry, never printed). Present 3 options per card in labelled contact sheets; the
  owner picks numbers ("209 - 3"). Owner style feedback: calm, uncluttered, one clear subject, minimal
  effects; Souls are simple ghost forms of their God. Import picks as 768x768 WebP into
  `legion/assets/art/cards/<id>.webp`; credit in `legion/assets/CREDITS.md` + `legion/data/credits.json`.
  The OpenAI account can run out of credit (ask the owner to top up).
- Never put secrets in files/logs. Never `git stash`. No commits/publishes without the owner's instruction.
- Every player-visible change gets a retained screenshot in `production/qa/evidence/<date>-<topic>/`.
- Bump `config/version` in `legion/project.godot` + `application/short_version`/`version` in
  `legion/export_presets.cfg` + `tests/unit/ui/main_menu_identity_test.gd` for each build.
- Firebase project id `rldb-b5593` and the "RLDB Master" sheet file names stay as they are.

## Working style that worked
- Plan, ask the owner real ambiguities up front (AskUserQuestion), then run 2–3 background subagents in
  parallel with disjoint files (rules: src/core + src/ai + tests; UI: src/ui + src/dev + UI tests; art in
  the scratchpad). Give each a precise brief with owner rulings. Review their screenshots before reporting.
- After agents finish: full suite -> version bump -> export -> tell the owner where the build is.

## History since the last commit (v0.7.3, 18 Nov) — ALL UNCOMMITTED (~220 changed files)
- **0.8.0 (19 Nov)** 18 Nov card sheet: Gods (Shen 21, Heretic of Divine Pantheon 201, Zorath 22,
  Auric 23, Neva 161) became transformation-only 3-cost Units reached from new Souls (209, 204, 205, 206,
  208; Auric's Disciple 207); "cannot be Tributed or Sacrificed" (`no_tribute`); Mithral Dome a Trap;
  many card changes; starter decks play the Souls; tutorial Lesson 7 uses Soul of Benevolent Protection;
  title "Rise of the Order"; new card art.
- **0.8.1 (24 Nov)** Rewards v2 (spec `design/quick-specs/rewards-v2-upgrades.md`): 4 points per game;
  Draft a card 1, Add a card 3 (searchable list), Duplicate 2, Upgrade 3, Remove 1, Change basics 1,
  Add basic 1; colour-coded list layout. Card upgrades Innate / Economy / Vitality / Empower as wax-seal
  stamps (`legion/assets/art/upgrades/`), greyed when used (once per game). Draft bonus card (Fusion
  Configuration 82 or Rune Stone 83). The 18 Nov "sort by cost" was replaced by index order on 24 Nov.
- **0.8.2 (24 Nov)** 24 Nov sheet: ~60 changed cards, 22 new cards 210–231, Obsessive Gratification 229
  (Spell) transforms into Shameful Regret 232 (Power); importer supports the new columns; art for 25 cards.
- **0.8.3 (2 Dec, current build in `build/windows`, friends zip rebuilt, macOS not built)** playtest fixes:
  229 makes all your cards cost -1 AP this turn; Parasitic Carnivore Plant 220's Earth change is On Summon;
  a choice with one available option is not asked (Heretic goes straight to the card pick; effect + target
  are chosen before the cost); log privacy review (hidden cards named only to their owner); card list shows
  transform-only cards with a violet badge and a "Transforms from" link; rewards modal centred on the field
  with the sidebar usable; much faster card search/filtering. Full suite: 2740/2740.
- Nothing above is published (last public release: v0.7.3). The owner was about to be asked to commit.

## UI redesign "Gilt" (5 Dec 2026, uncommitted)
The whole UI was rebuilt to the owner's designs in `~/Pictures/legion` (screens/png + html, card-elements).
Read `design/ui-redesign-2026-12-05.md` (owner answers, rulings, every decision, follow-ups). Kit:
`legion/src/ui/gilt/`; card: `legion/src/ui/card/gilt_card_face.gd` + CardWidget (764:1080, tinted parts from
`tools/card_parts/build_card_parts.py`, hover flip off the field, no card tooltip, pale blue ready glow);
screens: `src/ui/menu`, `src/ui/collection`, `src/ui/series`, `src/ui/field` + the rebuilt game files.
Evidence `production/qa/evidence/2026-12-05-redesign/`. Fonts: EB Garamond body, Cormorant Garamond labels,
Cinzel headings.

## Open items / follow-ups
- Commit everything since 0.7.3 (owner to confirm); build macOS when publishing.
- Owner hasn't answered: should Shameful Regret revert to Obsessive Gratification when it leaves the Field
  (currently it stays Regret).
- Ask the owner to mirror the 2 Dec text changes (229, 220) in their sheet.
- Possible follow-ups mentioned: a visual effect when an upgrade fires; upgrades in tooltips/details;
  Akiramari / Demented Apparition text fit on small cards; Instant Gratification's skipped Battle Phase
  has no on-screen reason; `.claude/rules` path globs assume `src/` at the repo root (code is in
  `legion/src`), so most never load; the leftover `rldb/` folder.
- Interpretations the agents made that the owner may still want to confirm are in their reports: e.g.
  Snow Tiger Paladin (summoned unit's On Summon first), Flame Arbrin can burn itself, Taunt equal values do
  nothing, The Old Way affects only Units in Hand, ability costs ("Lose 1 AP: ...") are not reduced by 229.

## Useful references
- `design/owner-feedback-2026-11-18.md` (P batch list + progress), `design/quick-specs/rewards-v2-upgrades.md`.
- Evidence folders: `production/qa/evidence/2026-11-24-rewards-v2/`, `.../2026-12-02-playtest/`.
- Memory (outside the repo): `C:\Users\Fergus\.claude\projects\C--Users-Fergus-Documents-code-RLDB\memory\`
  (rename note, friends-zip rule, art/sound option workflow).
