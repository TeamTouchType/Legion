# Card database update, 3 Dec 2026 (split columns)

Source: the "Card Database" tab of the owner's Legion sheet, adopted as
`rules/sources/RLDB Master - Card Database (2026-12-03).csv` (sha256 830f28af…). 235 cards (3 new, none removed).
Full word diff of every changed card: produced by `tools/import_cards.py --adopt` (172 cards changed text).

## New sheet layout

The old `On Summon/Play`, `On Field` and `On Destruction` cells are split into separate columns:

| Sheet column | Card data | Rules caption |
|---|---|---|
| condition | `condition` | Condition (replaces "Activates" on Traps) |
| Tribute Materials (Fusion) | `material` | Tribute Materials |
| On Activation (Spell, Trap, Power) | `on_summon` | On Activation |
| [On Field] On Summon (Units) | `on_summon` | On Summon |
| [On Field] Start of turn | `start_turn` | Start of Turn |
| [On Field] Once per turn | `once_per_turn` | Once Per Turn |
| [On Field] Ongoing | `ongoing` | Ongoing (no caption on the card face) |
| On Leave (was On Destruction) | `on_destruction` | On Leave |
| Statuses, Tags | `statuses`, `tags` | stored only (owner, 3 Dec) |

The rules panel shows one block per column, in this order, then Transform. A once-per-turn ability is never repeated
as an extra block when the card has a Once Per Turn section (the Bahatia duplicate).

## Owner rulings (3 Dec)

1. Durations: "until the end of this turn" = this turn; no duration stated = while the card is on the Field;
   "permanently" = the rest of the Duel (survives leaving the Field: Shen 21, Solomon the Tyrannical 181).
2. Negate cancels the effect only: a card that would have gone to Spent still does; a Unit or Power stays; no AP
   refund (Spell Nullification 226, Energy Dispel 140).
3. Dragon Rider (135) unchanged; Gojirun stays a Beast.
4. Statuses / Tags: stored, not shown.

## Stat and name changes

96 Roma ATK/DEF ? -> 0 (Ongoing +8 per Rune used); 173 Thunderclap Dragon ATK 18; 175 Boom 30/16; 211 Prophecy of
FATE cost 2; 214 Demolitions Gremlin race Monster; 224 Leah ATK 32; 227 The Ol' Switcheroo renamed Localised
Fissure, cost 2; 203 "Zadus the Disavowed".

## Behaviour changes

Tests: `legion/tests/unit/cards/cards_db_update_2026_12_03_test.gd`.

- 12, 31, 40, 67, 68, 69: their abilities are now once per turn (they sit in the Once per turn column).
- 91 Arcane Sanct: a once-per-turn "Apply 1 Rune to a Unit" (was a start-of-turn prompt).
- 21 Shen, 181 Solomon the Tyrannical: their "permanently" stat changes survive leaving the Field.
- 26 Tag Team C: the search is optional. 56 Razeon Storm: Reveal is mandatory.
- 45 / 47 Dimensional Redirect / Conversion: the opponent must have 3+ Units; no longer cost +1 each use.
- 46 Sorcerer's Forcefield: opponent has 3+ Units (was 4+ cards).
- 48 Overextend: one chosen opposing Unit loses -4 ATK per opposing Unit.
- 84 Assassinate 14 DEF or less; 136 Equaliser 20 ATK or more.
- 58 Infernogate: draw, then discard. 63 The Last Foundation: Eternal at the start of your turn.
- 64 Gatekeeper: counts both players' Exhaust.
- 140 Energy Dispel: choose Negate or Destroy; Exhausted when it leaves the Field (no cost increase).
- 226 Spell Nullification: Negate only (no Exhaust, no AP for the opponent).
- 146 Akiramari: the On Summon search is gone.
- 160 / 205 / 206: Soul Transform conditions per the new text (205: opponent has 30+ HP more than you).
- 172 Tyde: -1 AP until the end of this turn (was permanent). 178 Reinforcements: when you have no Units.
- 182 Street Venom: +1 AP permanently whenever it leaves the Field.
- 184 Counter Transmutation: only your own Spell or Trap. 197 Leviathan: Eternal + Cleanse before the destroy.
- 198 Muscle: switches ATK/DEF of an opposing Unit in its Column until the end of this turn.
- 210 The Old Way: needs an empty Extra Deck; your 2- and 3-cost Units cost -1 AP.
- 213 Faustian Pact: also draws a card. 227 Localised Fissure: only an attacker in its Column; a Unit in this Column.
- 232 Shameful Regret: cannot be Destroyed.
- New: 233 Bear Sized Murder Crab, 234 The Pit, 235 An Auspicious Premonition (declare a name from your own deck).
  Art: GPT Image 2.5, owner picks 233-2, 234-3, 235-3.

The tutorial's Spells and Traps lesson gives the Rival two back-row Units so Dimensional Redirect still springs.

## Owner rulings (3 Dec, second round)

5. Negate responses come before the effect: "Unit summon started; Summon effect attempted; effect negate trap
   responses checked; Summon effect negated/allowed; regular trap responses checked." Only Traps that negate
   (Energy Dispel) answer in that early window; every other Trap keeps the 18 Oct timing (after the effect).
6. Through the Looking Glass World (212) is continuous: while the Power is on the Field every Unit on the Field,
   including ones summoned later, has the declared Race; Races revert when it leaves.
