# Card database update, 8 Dec 2026

Source: the owner's "Legion - Master - Card Database (1)" export, adopted as
`rules/sources/RLDB Master - Card Database (2026-12-08).csv` with `tools/import_cards.py --adopt` (pinned in
`active-card-source.json`; `--check` passes). 235 cards, none added or removed. The owner's "Changes (3)" export
(BEFORE / AFTER rows) was read alongside it; where the two differ the full sheet wins (it also changes Statuses and
Tags cells, Solomon's ATK, Akiramari's wording and Tyde, which the change list does not show). Card wording is the
sheet's, verbatim.

## Sheet layout

- **Tribute Materials** of every Arcane and Spirit Unit now holds the bare number ("2", "?" for Roma 96) instead of
  "2 Arcane" / "2 Spirit". The importer's `TRIBUTE_COST` accepts both spellings; the card's category says whether the
  cost is Arcane (nA) or Spirit (nS). No cost changed.
- **Sheet order:** Alasdair the Invoker (15) moved to directly after Alasdair the Inventor (40). Card lists follow the
  sheet `index` (owner, 24 Nov); every other card keeps its order.
- **Descriptions (art prompts)** emptied for 25, 64, 152, 211, 213, 214, 216-222, 224, 228-230, 232. The importer kept
  them only as `source.art_note`, which nothing reads; the card text (`description` in `cards.json`) is rebuilt from the
  rules texts and is unaffected, as are the credits and the art studio.

## Behaviour changes (`legion/src/core/card_scripts.gd`)

| ID | Card | Change | Behaviour |
|---|---|---|---|
| 9 | Tag Team - F | Once per turn 1 Paralyse (was Debilitate) in this Column | as before, new status |
| 11 | Tag Team - J | Once per turn 1 Curse (was Debilitate) in this Column | as before, new status (W, 10, keeps Debilitate) |
| 19 | Shapeshifter Loak | On Summon 1 Curse (was Debilitate), then copies ATK/DEF | Curse first; the copy is unchanged |
| 40 | Alasdair the Inventor | Transform text "this unit" (case only) | none |
| 57 | Geolock Colossus | "You can change the Stance of your opponent's Unprotected Units." moves from Once per turn to On Summon | On Summon: optional, asked only while the opponent has an unprotected unit; once per turn only 1 Infiltrate and 1 Nimble |
| 67 | Void Basilisk | On Summon 1 Debilitate (was 2) | |
| 70 | Krakeshin | Once per turn 1 Curse and 1 Blind to a Unit in this Column (was 1 Debilitate) | Curse, then Blind, on one chosen unit |
| 79 | Akakaijū | On Summon "You can apply 1 Infiltrate to a Unit." (was a Stance change in this Column) | optional, any unit on the Field |
| 104 | Earthquake | "Change one of your opponent's Units to Defence Stance." | the caster picks one opposing unit in Attack Stance (protected ones too); not castable without one |
| 146 | Akiramari | "Destroy one of your Adjacent Basic Units" (wording) | the script already targeted only your own units; unchanged |
| 172 | Tyde | Once per turn "You can Destroy a Spell or Trap." (was 1 Debilitate) | any Set or face-up Spell or Trap, either side |
| 175 | Boom | On Summon "You can Destroy a Unit with a Rune."; once per turn "You can remove 1 Rune from a Unit, then apply 1 Rune to a Unit." The Stance change is gone | On Summon optional choice of a unit with a Rune; the ability is Pickpocket's (17) Rune move without the Damage |
| 181 | Solomon, the Tyrannical | ATK 26 (was 24); "Exhaust one of your Adjacent Units to make this Unit gain +4 ATK" (was a unit in this Column, "permanently") | any of your adjacent units (own side, diagonals included); +4 ATK while Solomon is on the Field |
| 198 | Muscle of the Marked Claw | Once-per-turn ATK/DEF switch removed; Ongoing "If this Unit's Attack does not Destroy the Attacked Unit: this Unit gains +4 ATK." | new engine event `attack_not_destroyed` (BattleOps._op_battle); each such attack adds +4, lasting while it is on the Field |
| 201 | Heretic of Divine Pantheon | "Destroy a Power; apply 1 Retain to a card in Hand." (no permanent -1 AP) | the Retain choice no longer lowers the cost |
| 211 | Prophecy of FATE | "1 Curse, Reveal, 1 Infiltrate or 1 Pierce" (Reveal replaces Debilitate) | Reveal applied to the chosen unit (see below) |

## Rulings applied

- **No stated duration** (owner, 3 Dec): Solomon's and Muscle's gains last while the unit is on the Field (were
  "permanently" for Solomon).
- **Muscle's trigger** fires after a battle it fought as the attacker when the attacked unit is still on the Field:
  the attack lost, tied without destruction (an Attack-stance tie destroys both), or the target was saved (Eternal,
  Man's Best Friend). It does not fire on a direct attack, on an attack that did not resolve (target left the Field or
  became protected before the battle), or when Muscle itself left the Field in that battle.
- **Earthquake** offers only Attack-stance opposing units: a unit already in Defence cannot be "changed to Defence".

## Ambiguities

- **Reveal on a Unit (211).** In this engine Units are always face up; Reveal's own text is "this card is face up",
  so on a Unit it has no visibility effect. It is still meaningful: Reveal is a Debuff (Cleanse prevents it, it counts
  for "has a Debuff" checks, Debuff copying and doubling), and the unit becomes "a card with Reveal" for effects such
  as The Lone Warrior's (38) "Destroy a card with Reveal". Implemented as written: the option is always offered on the
  chosen unit. If the owner meant Reveal to target a Set Spell/Trap, the card text needs a separate target.
- **Earthquake on an Attack-stance unit that cannot be in Defence** (a "no Defence" flag): it is a legal target and
  stays in Attack (logged), as for every other Stance change.
- **Boom's rune move** may put the Rune back on the same unit ("a Unit" both times); nothing in the text forbids it.

## Bug: An Auspicious Premonition (235) declared Water Basics

Owner: "it's defaulting to water instead of the correct type in your deck." The five Basic Units of each Race share
one name across seven Types, and the prompt's card art was looked up by name, which always found the Water one. The
engine already matched the drawn card by name (any "Basic Mage" counts, as the card text declares a name).

Fix (core): each declarable name now carries the card of that name in the player's own deck
(`SpecialOps.declarable_cards`: the one with the most copies, ties in catalogue order) as `def_id` on the option, and
`MatchView` sends it to the client as the option's `card` (a def view, so the right Type, art and label). **UI follow-up
(not done here, `src/ui` was out of scope):** `GamePromptBanner.declare_cards` still resolves the label by name; it
should use the option's `card` when present (one line). Until then the screen still shows the Water card.

## Checks on the rest of the sheet

No other cell changed beyond the Statuses / Tags cells of the changed cards and Fusion Laboratory's Tags. A lint of the
new export found no duplicate IDs or non-Basic names, no quoted card name that is not a card, no status used in a text
but missing from `Statuses` (or the reverse; the 7 Dec c sheet's stray Eternal on Solomon is gone), no broken Transform
chain, every Arcane / Spirit Tribute Materials cell a bare number, and every text ending with a full stop or colon.

Starter decks hold several changed cards (Moving Ocean 11, 70; The Small and Mighty 146, 175; Hoard of the End 19, 67;
Divine Serpent's Rising 172; Trial of the Warrior 79; Divine Creators 19; Alasdair 40 in three decks); none relied on
removed behaviour, so no deck changed. The bot rates cards from their data and plays by look-ahead; it needs no
card-specific change.

Tests: `legion/tests/unit/cards/cards_db_update_2026_12_08_test.gd` (each behaviour test seen failing against the old
scripts first), `tools/tests/test_import_cards.py` (TributeCostTest). Older tests that pinned the replaced texts or
behaviour were updated to the new sheet (Tag Teams, Loak, Geolock, Basilisk, Akakaijū, Earthquake, Tyde, Boom,
Solomon, Muscle, Heretic, Prophecy, Alasdair's text); four UI tests that used Tyde's old Debilitate as a generic
targeted ability now use Faerie Flight's (71) Nimble, and Geolock was replaced by Akiramari in the two-blocks list.
No screenshot evidence was taken in this pass (the game was not launched).
