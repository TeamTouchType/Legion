# Quick spec: rewards v2, card upgrades, draft bonus card (owner, 24 Nov 2026)

Owner request (24 Nov 2026), answers to the start-of-work questions:
- The old "Add a card" (choose a type, take 1 of 3) stays, renamed **Draft a card** (cost 1).
- Upgrade triggers are **once per game** (the stamp greys when used, active again next game).
- **Any card** in the deck can be upgraded (Main and Extra Deck, basics included). Innate is never
  rolled for an Extra Deck card. A copy can hold several different upgrades.
- **Empower**: every Unit you control at that moment permanently gains +4 ATK (the card itself too
  if it is a Unit on the Field).

UI rule (CLAUDE.md "show, don't tell") applies to everything below: no explanatory captions, costs and
points as gems/pips, not text.

## Rewards (after every game; 4 points per player per game, unchanged)

| Reward | Cost | What it does | Row colour |
|---|---|---|---|
| Draft a card (was Add a card) | 1 | choose a type, take 1 of 3 random cards (unchanged) | existing green |
| Add a card (NEW) | 4 (owner 3 Dec 2026, was 3) | any card from the full offerable list (search + filters) | yellowish gold |
| Duplicate a card (NEW) | 2 | one more copy of a card already in the deck, with the same upgrades (owner 7 Dec 2026, O29; was a plain copy) | blue |
| Upgrade a card (NEW) | 2 (owner 3 Dec 2026, was 3) | pick a copy in the deck, then 1 of 3 random upgrades it lacks | dark grey, light text |
| Remove a card | 1 | unchanged | existing red |
| Change basic units | 1 | unchanged | grey (shade A) |
| Add a basic unit | 1 | unchanged | grey (shade B) |

Costs live in `data/mode_config.json` `reward_costs`; a reward costing more than the points left is
refused ("Not enough reward points.") and shown disabled.

## Card upgrades

Data: `legion/data/card_upgrades.json` (keys, names, one-line effect text, amounts, `offer_count` 3).

Since 11 Dec 2026 the 13 upgrades of the owner's CSV (`design/data/upgrades-2026-12-11.csv`, ledger
`design/owner-feedback-2026-12-11.md` #31). Effect text is the CSV's, verbatim; the seal art is
`legion/assets/art/upgrades/stamp_<key>.png` (the data's `colours` drive the fallback drawing).

| Key | Name | Effect (CSV) | Restriction |
|---|---|---|---|
| innate | Innate | This card is placed on top of your deck when the duel starts. | not on Extra Deck cards |
| economy | Economy | First time this card is played, gain +1 AP. | not on Traps |
| vitality | Vitality | First time this card is played, you Heal +10 HP. | |
| empower | Empower | First time this card is played, your Unit's on the Field permanently gain +4 ATK. | |
| tag_team | Tag Team | First time this card is played, add a card in it's category from Draw to Hand | |
| supplies | Supplies | First time this card is played, draw 2 cards and discard 1 card. | |
| elemental | Elemental | First time this Unit is used for a Fusion, it counts as any Type. | Units only |
| cursed_idol | Cursed Idol | First time this Unit is Tributed, you can apply 6 Poison to a Unit. | Units only |
| dead_mans_switch | Dead Mans Switch | First time this Unit is Destroyed, Destroy the Attacking Unit. | Units only |
| magic_shield | Magic Shield | First time this card would be Destroyed, it is not. | |
| dimension_traveller | Dimension Traveller | First time this card is Exhausted, move it to the bottom of Spent. | |
| gold_stash | Gold Stash | First time this card is played, gain 25 Gold. | campaign only |
| replay | Replay | First time this cards effect is activated, replay that effect (excludes Ongoing Effects) | campaign only; cards with an activatable effect |

Rulings (11 Dec 2026, logged in the ledger): Tag Team is the player's pick from the Draw pile (shown), a Unit
taking any Unit card, a Spell a Spell, a Trap a Trap, a Power a Power; Supplies discards the player's pick;
Elemental counts as any Type (`type`, `type_in`, `has_type`, `same_type_as`) in a Fusion's material check and is
spent by the first Fusion it is a material of; Cursed Idol fires on a Tribute (Fusion, Arcane, Spirit), not a
Sacrifice, its 6 Poison optional on any Unit; Dead Mans Switch fires only when the Unit is destroyed by an attack on
it, destroying the attacker (if the attacker is already gone it stays unused); Magic Shield saves the card the first
time it would be destroyed after every other save (immunity, Shield, Man's Best Friend) and never against its own
effect; Dimension Traveller puts the card at the bottom of Spent instead of Exhaust; Gold Stash adds 25 to the
campaign's Gold when the fight ends (`players[p]["gold_gain"]`); Replay resolves the Spell's, Trap's, ability's or
triggered effect once more right after it, in its own frame (choices asked again, no cost, no response window); a
declined or negated effect leaves it unused. Upgrades are not card effects: they open no response window and fire
even when the Unit is Debilitated. Empower is now duel-long ("permanently", the 3 Dec 2026 rule).
Campaign-only upgrades are only offered in campaign rooms (`CardUpgrades.available(id, have, campaign)`); a copy
keeps them. The Series view's deck entries carry `upgradable` (whether Upgrade a card can take that copy here).

"Played" = a Unit is Summoned (any summon, Extra Deck included), a Spell or Trap is activated (resolves),
a Power is placed. The upgrade fires after the card's own effect, once per game; then that stamp is
"used" (grey) until the next game. Innate is marked used once applied.

## Data contract (rules <-> UI)

**Series state** (`src/core/series.gd`): `decks[p]` stays `Array[int]`. New `deck_upgrades[p]`: an Array
parallel to `decks[p]` (`deck_upgrades[p][i]` = Array of upgrade keys of the copy `decks[p][i]`), kept in
lockstep by every deck mutation (append -> append [], erase -> remove_at, change basics keeps the index),
normalised (padded/truncated) whenever a deck is set, saved and loaded (old saves: all empty).

**Reward commands** (stage rewards):
- `{"t": "reward_type", "category"}` + `{"t": "reward_add", "index"}`: Draft a card (unchanged).
- `{"t": "reward_choose", "card_id"}`: Add a card; `card_id` must be in the choose pool (every offerable
  non-basic card, Extra Deck included).
- `{"t": "reward_duplicate", "deck_index"}`.
- `{"t": "reward_upgrade", "deck_index"}` spends its cost (2) at once and rolls the offer (pending, like Draft a
  card); then `{"t": "reward_upgrade_pick", "index"}` applies one. Refused if the copy has no upgrade left
  to gain.
- `{"t": "reward_remove", "deck_index"}` (the old `card_id` form still accepted).
- `reward_basic`, `reward_extra_basic`, `reward_finish` unchanged.
While an offer is pending only its pick command is accepted.

**Reward view** (`view["rewards"]`), new fields: `costs` {draft, add, duplicate, upgrade, remove, basic,
extra_basic}, `choose_ids` (ids only; the client has CardDB), `pending_kind` ("draft" | "upgrade" | ""),
`upgrade_offer` [{key, name, text}], `upgrade_index`. `view["deck"]` entries gain `deck_index` and
`upgrades` [keys].

**Draft bonus card** (stage decks, draft complete and not yet confirmed): `{"t": "draft_bonus",
"card_id": 82 | 83}` adds Fusion Configuration (82) or Rune Stone (83) to the drafted Main Deck;
`card_id: -1` removes the bonus copy (a drafted copy is never removed). Config `draft_bonus_cards`
[82, 83]. Draft view: `bonus` (id or -1), `bonus_options` [82, 83].

**Match**: `MatchEngine.setup` cfg `upgrades` = [deck_upgrades[0], deck_upgrades[1]] parallel to the
decks. Each instance carries `upgrades` (keys) and `upgrades_used`. `MatchView.card_view` adds
`upgrades`: [{key, used}] for any card whose face the viewer may see.

**Stamps** (UI): drawn on the card widget wherever a card view has `upgrades` (hand, deck lists, pile
lists, reward lists, field). Art: `legion/assets/art/upgrades/stamp_<key>.png` (transparent PNG); a used
stamp is desaturated and dimmed. Separate from (and more elaborate than) the round status badges; its
tooltip is the upgrade's name and one-line effect.

## Implementation notes (rules side, 24 Nov 2026)

Additions the contract above leaves open, as implemented in `src/core` (no field or command was renamed):
- **`taken` lines** (`view["rewards"]["taken"]`): `Drafted <card>` (Draft a card; was `Added <card>`),
  `Added <card>` (Add a card), `Duplicated <card>`, `Upgraded <card>: <Upgrade name>`, `Removed <card>`,
  `Added another <basic>`, `Changed N basic units to <basic>` (the last two unchanged).
- `view["rewards"]["pending"]` stays `true` while either kind of offer is pending; `pending_kind` tells which.
- Refusal text is `Series.NOT_ENOUGH_POINTS` ("Not enough reward points.").
- `card_view["upgrades"]` is always present on a card the viewer may see (`[]` when it has none) and absent
  on a hidden card.
- `data/card_upgrades.json`: `{"offer_count": 3, "upgrades": [{"key", "name", "text", "amount", "extra_deck"?}]}`
  in display order; `CardUpgrades.info(key)` returns `{key, name, text}` (the same shape as `upgrade_offer`
  entries) for stamp tooltips.
- Firing logs "`<card>`'s `<Name>` upgrade fires." with fx `{"k": "upgrade", "key", "p", "id", "at"}`, then the
  effect's own log line and fx (`ap`, `hp`, `stat`). Innate logs privately to its owner only.
- "Played" timing: a Unit's upgrades fire after its On Summon effects and before the summon-response window;
  a Spell's / Trap's after its effect, before it goes to Spent; a Power's after its play window. A negated
  Spell or Power fires nothing. A Power put on the Field by an effect counts as placed.
- Empower's +4 ATK is a lasting modifier (11 Dec 2026: duel-long, `until: "game"`, kept off the Field; it was
  field-only before).
- `reward_remove` with the old `card_id` removes a copy without upgrades when there is one.
- Draft view `bonus` is the bonus card id (or -1); the bonus copy is not listed in `picked`.

## Deviations

None.
