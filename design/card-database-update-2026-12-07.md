# Card database update, 7 Dec 2026

Source: the owner's "Legion - Master - Card Database" export, adopted as
`rules/sources/RLDB Master - Card Database (2026-12-07).csv` with `tools/import_cards.py --adopt`. 235 cards, none
added or removed. Cards the owner listed: 168, 169, 213, 149, 212, 21, 135, 100, 72, 34, 24, 234, 233.

## Sheet layout

- The empty column between `def` and `transformation` is gone (the importer reads columns by name).
- The Arcane and Spirit costs moved from `cost` to `Tribute Materials`, written "2 Arcane", "3 Spirit", "? Arcane"
  (Roma). Owner: only the number is wanted. The importer (`TRIBUTE_COST`) turns the cell into the cost ("2A",
  "3S") and keeps the material as before (none for Arcane, the Spirit payment text for Spirit). No cost changed.

## Renames (names only)

| ID | Was | Now |
|---|---|---|
| 24 | Chidori, Monk of Speed | Chidori, Monk of Stealth |
| 34 | Dragon of the Cave | Cave Dragon |
| 72 | Myth Wukong | Wukong, Monk of Agility |
| 100 | Gaping Crevasse | Cragg Urchin |
| 149 | Marked by the Abyss | Mark of Desire |
| 212 | Through the Looking Glass World | Mirror of Metamorphosis |
| 213 | Faustian Pact with Roma | Faustian Pact |
| 233 | Bear Sized Murder Crab | Reaper Crab |
| 234 | The Pit | Bottomless Sinkhole |

## Behaviour changes

- **168 / 169 swapped names.** 168 is now **Options**, disabled (sheet `X`); its text ("You can draw a card, then
  discard a card", once per turn) and script are unchanged. 169 is now **Tactical Arrangements**: once per turn,
  "You can draw a card, then you can discard a card" (the discard is optional). The old Options start-of-turn draw
  is gone. The starter deck Bahatia Chaos played 168 and now plays 169; Paladin's Devotion already played 169.
  Card art stays by ID (the two pictures are near-identical variants).
- **21 Shen the World Dragon:** no On Summon Cleanse. Ongoing: "If this Unit is in Defence Stance: Units your
  opponent Summons lose -8 ATK" (was -10 permanently, any stance). No duration is stated, so the loss lasts while
  that unit is on the Field (owner ruling of 3 Dec). New engine condition `self_def`.
- **135 Dragon Rider:** the protecting Dragon gains +10 ATK/DEF (was +10 ATK).

## Sheet order

Card lists follow the sheet `index` (owner, 24 Nov). The new sheet moved three rows: Draw Virus (44) and Options
(168), both disabled, go to the end (234, 235), and Auric's Disciple (207) moves up among the Warriors (64, after
Courageous Soldier; it used to sit just before Auric). Every other card keeps its order (indices shift by one).
Two UI tests that pinned the old order were updated.

## Checks on the rest of the sheet

No other cell changed. A lint of the new export found no duplicate IDs or names, no quoted card name that is not a
card, no status used in a text but missing from `Statuses` (or the reverse), no broken Transform chain, and every
text ends with a full stop.

Tests: `tests/unit/cards/cards_db_update_2026_12_07_test.gd`, `tools/tests/test_import_cards.py` (TributeCostTest).
Evidence: `production/qa/evidence/2026-12-07-card-db/`.

## Second change list, 7 Dec 2026 (changes sheet)

The owner's "Changes" export (BEFORE / AFTER rows) was applied to the 2026-12-07 sheet (every BEFORE row matched it
exactly) and the result adopted as `rules/sources/RLDB Master - Card Database (2026-12-07b).csv`.

| ID | Was | Now |
|---|---|---|
| 164 | Secret Venom Pack | Venom Injection (name only) |
| 40 | Aleister the Inventor | Alasdair the Inventor, transforms into 15 (`T to` 15) |
| 15 | Da Mage | Alasdair the Invoker, transformation-only (`T from` 40); effects unchanged |

Alasdair the Inventor's Transform condition came from the owner in chat (the sheet cell was empty): "If you Fusion
Summon: you can Transform this Unit." It works like the Komodos: a Fusion Summon by its controller while it is on the
Field (its own ability or any other method) marks it, and it may then Transform in its controller's Setup or Recovery
Phase. An opponent's Fusion Summon or any other kind of summon does not count. Alasdair the Invoker is no longer
collectible (drafts, rewards, deck builder); a saved deck holding it plays Alasdair the Inventor instead, as for every
transformation-only form. No starter deck held 15.
