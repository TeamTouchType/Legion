# Card database and status update, 9 Dec 2026

Sources: the owner's "Legion - Master - Changes (4)" sheet (BEFORE / AFTER rows for 18 cards) and "Legion - Master -
Status" sheet. Card wording is the sheet's, verbatim.

## Data

- **Card source.** `rules/sources/RLDB Master - Card Database (2026-12-09).csv` is the 8 Dec source with the 18 AFTER
  rows applied cell for cell (the changes sheet's columns map one to one onto the source layout; its two blank headers
  are Statuses and Tags; the trailing columns after `id` were ignored). It was adopted with
  `tools/import_cards.py --adopt` (pinned, 8 Dec kept in `previous`). Only those 18 lines differ from 8 Dec.
- **BEFORE check.** Every BEFORE row matches the 8 Dec source except the rename: 93 Bastion Wyrm and 204 Soul of Just
  Balance say "Shield" (source: "Eternal"), and Bastion Wyrm's Statuses cell is empty in the sheet (source: "Eternal").
  The AFTER row was applied in full, so Bastion Wyrm's Statuses cell is now empty (stored, never shown).
- **Status source.** `rules/sources/RLDB Master - status.csv` is the new sheet (the `godot` column is the owner's note,
  not imported). `build_statuses` re-words only an old sheet that still says "Ritual", so the new text is imported
  verbatim to `legion/data/status_source.json`, with `key` (the internal status key: `shield` -> `eternal`).
- **In-game status text.** `CardDB.STATUS_HELP` / `STATUS_NAMES` are read from `status_source.json` (no hard-coded
  copy). Every surface (details panel, card info, tooltips, appendix, prompt status buttons, badges, fx, logs) shows
  the name and the description exactly; the old "Name: text" prefix, its stripping helper and the "you / your
  opponent" re-wording are gone.

## Eternal -> Shield

The internal key stays `eternal`: it is in saved series and campaign state, match snapshots sent over the network, the
badge art (`assets/icons/status/eternal.svg`), the sound (`status_eternal.wav`) and about 60 test files. Renaming it
would break saves and mixed-version play for no player-visible gain. Everything the player reads says Shield:

- Card texts: the importer's `STATUS_RENAMES` re-words "Eternal" in every text and Statuses cell (raw cell kept in
  `source.raw`), so an export that still says Eternal also reads Shield. 64 texts changed.
- Names: `CardDB.status_name()` everywhere a status name was `key.capitalize()`; keyword highlighting and the prompt's
  status buttons match "Shield".
- Hard-coded strings: prompts ("Apply 1 Shield ..."), "1 Shield" in Spirit, the Virtuous's choice, Neva's ability
  ("... x Shield", short label "Shield Strike"), Man's Best Friend's prompt, the destroy / battle log lines, the
  tutorial (Bastion Wyrm "gained Shield"), the bot's text patterns.
- Not changed: the badge icon art (still the old Eternal glyph; the owner may want a shield icon).

## Card changes (`legion/src/core/card_scripts.gd`)

| ID | Card | Change | Behaviour |
|---|---|---|---|
| 211 | Prophecy of FATE | Start of turn: you can add a Power from Draw to Hand; once per turn 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse (Reveal gone) | optional search at the start of its controller's turn; unit first, then the status |
| 135 | Dragon Rider | Once per turn: 1 Nimble to your Units in this Column | every unit of yours in its column, itself included |
| 24 | Chidori | On Summon gone; once per turn 1 Nimble to itself, then Front Row: Reveal one of the opponent's set Spells/Traps, Back Row: 1 Infiltrate to itself | the row is read after the Nimble (it does not move) |
| 221 | Succubus Harpie | ATK 28; once per turn 1 Nimble to itself; On Leave: lose 1 AP at the start of your next turn | |
| 58 | Underworld Cerberus | rename (was Infernogate the Three-Fanged) | none |
| 145 | Trigonam | ATK 30; On Summon 8 Burn to your Units; once per turn 6 Burn to your Units to Heal 10 | the Burn is the price: the Heal follows even if Cleanse stops some of it |
| 204 | Soul of Just Balance | Transform costs 3 AP | needs 3 AP |
| 62 | Naturewrath | On Summon 1 Curse and 5 Poison on itself | |
| 93 | Bastion Wyrm | ATK 34 | tutorial texts updated (34 ATK, 26 Damage) |
| 56 | Razeon Storm | ATK 38; On Leave: Reveal your own Spells and Traps (mandatory) | |
| 65 | Null | ATK 32; once per turn 1 Rune and 1 Paralyse to a Unit | one chosen unit gets both; tutorial texts updated (32 ATK, 24 Damage) |
| 198 | Muscle | On Summon and start of turn: 1 Blind and 1 Infiltrate on itself | |
| 27 | Hydra | On Summon 1 Infiltrate on itself | |
| 218 | Kingpin | Start of turn: you can apply 1 Infiltrate to an Adjacent Unit | your own adjacent units (house rule for "Adjacent") |
| 173 | Thunderclap Dragon | ATK 16; both players take 4 Damage per own Unit | opponent's Damage first; if both would reach 0 HP the Thunderclap's controller wins (no draws in the engine) |
| 55 | Spy | take 2 Damage to choose one: Reveal a Spell/Trap; 1 Infiltrate to your Unit | only options with a target are offered; one option is taken without asking |
| 191 | Do Not Open Box | If your opponent Reveals or Destroys this Trap | new `st_revealed` window |
| 184 | Counter Transmutation | If your Spell or Trap is Revealed or Destroyed | new `st_revealed` window |

**The Reveal trigger.** When an effect's Reveal turns a set Spell/Trap face up, `EffectOps._queue_revealed` opens an
`st_revealed` response window (one per card, like `st_destroyed`; the card is public, so the prompt shows it as
"Revealed"). Do Not Open Box answers its own Reveal by the opponent (`self_revealed`, `by_opponent`) and summons into
its column. Counter Transmutation answers any of its controller's Spells/Traps revealed, itself included.

## Status rules (2026-12-09 sheet)

| Status | Change |
|---|---|
| Retain | Now decays at the start of its owner's turn (was: a stack used per prevented discard). One stack still keeps a card through one end of turn. |
| Paralyse | Blocks Stance changes forced by Effects (Earthquake, Geolock, Localised Fissure...) and the Dragon Rider lock; the Rider goes to Defence once its Paralyse is gone. |
| Cleanse / Curse | Already as written: Cleanse gained on a unit with Debuffs removes them at once; a Cleanse already on a unit stops a Curse; a Curse already on a unit stops a Cleanse. Pinned by tests. |
| Nimble, Debilitate, Reveal, Shield, Medic, Poison, Infiltrate, Blind, Rune | Already match. |
| Burn, Pierce | Unchanged, see below. |

## For the owner to confirm

- **Burn** now reads "If this Unit declares an Attack: take Damage ...". Your earlier ruling (P-13) applies Burn after
  the battle, not on declaring (a negated attack takes no Burn). Kept. Say if declaring should now trigger it.
- **Pierce** reads "... then reduce Pierce by 1". Your earlier ruling (P-12) keeps Pierce when there is no excess
  Damage. Kept.
- **Rune** is listed as a buff. The rules keep Rune a counter that Curse does not remove (rules/01, rules/02). Kept.
- **Prophecy of FATE and Dragon Rider.** The brief said "On Summon" for Prophecy and "start of turn" for Dragon Rider.
  The sheet puts Prophecy's search in Start of turn and Dragon Rider's Nimble in Once per turn. The sheet was followed.
- **Counter Transmutation answering its own Reveal.** "your Spell or Trap" includes itself, so it can respond when it is
  revealed.
- **Status text for the opponent's cards.** Shown verbatim ("At the end of your turn ...") whoever controls the unit.

## Tests

- `legion/tests/unit/cards/cards_db_update_2026_12_09_test.gd`: every changed card (21 tests).
- `legion/tests/unit/rules/rules_status_sheet_2026_12_09_test.gd`: the descriptions and names match the status CSV
  exactly, Shield naming, Retain, Paralyse (forced change, Dragon Rider), Cleanse / Curse precedence (10 tests).
- `tools/tests/test_import_status_sheet.py`: verbatim status import, Shield rewording with the raw cell kept.
- Older tests updated where they pinned the replaced text or behaviour: Paralyse forced stance, status help wording,
  Reveal help, tutorial HP, Shield labels.
