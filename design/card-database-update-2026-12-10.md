# Card database update, 10 Dec 2026

Source: the owner's "Legion - Master - Changes (7)" sheet (BEFORE / AFTER / NEW rows; its two blank headers are
Statuses and Tags) and the owner's notes of 10 Dec. Card wording is the sheet's, verbatim.

## Data

- **Card source.** `rules/sources/RLDB Master - Card Database (2026-12-10).csv` is the 9 Dec (b) source with:
  every Basic Unit's DEF 6 (was 8; the 30 rows); the AFTER rows of Instant Gratification (228), Obsessive
  Gratification (229) and Mark of Desire (149) applied cell for cell; the NEW rows Impale (251) and Crush (252).
  Adopted with `tools/import_cards.py --adopt` (pinned, 9 Dec (b) kept in `previous`).
- **Index.** Crush is index 112 and Impale 129 (owner); every other card keeps its relative order and the indexes
  stay contiguous (1-252): Street Venom 111, Crush 112, Instant Gratification 113 ... An Auspicious Premonition 128,
  Impale 129, A Great Heist 130.
- **"- 8" spacing.** The new rows read "loses - 8 ATK/DEF" / "loses - 4 ATK"; every other card writes a signed amount
  without the space. Like the earlier fix on 179 ("+ 4 ATK"), the importer closes the gap (`sign_spacing`, split-layout
  sheets only; the raw cell is kept in `source.raw`). The game reads "-8 ATK/DEF" and "-4 ATK".
- **Art.** Impale and Crush have no art yet (`ART_PENDING` in `tests/unit/ui/card_redesign_test.gd`).

## Behaviour (`legion/src/core/card_scripts.gd`)

| ID | Card | Behaviour |
|---|---|---|
| 251 | Impale | One of the opponent's Units (Protected ones too), chosen, loses 8 ATK and 8 DEF while it stays on the Field (no duration stated). Not castable without a target. |
| 252 | Crush | One of the opponent's Units with 20 ATK or more loses 4 ATK (same duration). Not castable without such a Unit. |
| 228 | Instant Gratification | +2 AP now; next turn -2 AP and no Battle Phase. On Leave: its controller takes 10 Damage when it leaves the Field (`leave_hp`, `GameCore.move_to_pile`). A Spell leaves the Field when it is used (cast from Hand, resolving, or activated from a set zone), negated, or destroyed while set, as Street Venom's On Leave, so the Damage now lands as it goes to Spent, not next turn. Discarding it from Hand is not leaving the Field. |
| 229 | Obsessive Gratification | Your cards cost -1 AP this turn; it transforms into Shameful Regret (232) in a free Power zone. Owner: with every Power zone taken, its controller must pick one of their Powers (mandatory, no Skip); it goes to Spent and Shameful Regret takes its zone (`SpecialOps.replacement_power_ops`). A replacement, not a Destroy: "cannot be Destroyed" effects (Tiger Mage) do not stop it, and Destroy triggers (Shared Fate) do not fire. A Shameful Regret already there cannot be picked (every Shameful Regret is a transformed Obsessive Gratification, so its card id is the test). With only Shameful Regrets in the zones there is no room: the Spell finishes as a Spell (its -1 AP still applies). |
| 149 | Mark of Desire | No activation condition. Base AP +1; its controller cannot play a card whose current cost (the one they would pay, cost changes included) is 0: summon, cast, set, play a Power, or put a Power into play by an effect (Counter Transmutation). An opponent is not bound. |

## Hand cards blocked by an effect

`GameCore.effect_block_reason(p, uid)`: why a Hand card cannot be played because of a card or effect (not AP, phase,
free zones or targets): Bahatia (141) and Domain Tesseract - Water for a Unit's Summon; Domain Tesseract - Mage /
Warrior / Dragon for Spells / Traps / Powers; Draw Virus for a Trap; The Old Way's own restriction; Mark of Desire's
0 Cost rule. `MatchView` lists them for their owner (`hand_blocked`); the hand draws each with a steady red border (the
blue "can act" glow's shape, in red, never pulsing), greyed like an unpayable card, its cost gem gold. Shown on either
player's turn.

## Cost colours

A changed cost reads in saturated green (cheaper) / red (dearer), `GiltCardFace.COST_UP_INK` / `COST_DOWN_INK`, on
a slightly thicker dark outline (was the pale stat green / red).

## Bot

The bot plays from the legal commands (`MatchView.actions_for` -> `validate`), so blocked cards are never tried; its
look-ahead answers the Shameful Regret pick. Deck building: Mark of Desire keeps half its worth in a deck with 0 Cost
cards (`BotDeckScore.NO_ZERO_KEEP`; it was worthless there); Crush counts as a mild answer to big Units.
