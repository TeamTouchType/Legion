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

| Key | Name | Effect |
|---|---|---|
| innate | Innate | when the game starts this card is put on top of the Draw pile (before the opening hand is drawn); several Innate cards keep deck order |
| economy | Economy | the first time this card is played this game: gain +1 AP |
| vitality | Vitality | the first time this card is played this game: Heal 10 HP |
| empower | Empower | the first time this card is played this game: every Unit you control permanently gains +4 ATK |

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
- Empower's +4 ATK is a lasting modifier like other permanent stat changes: it stays while the Unit is on
  the Field (a Unit that leaves the Field loses it, as with every other buff).
- `reward_remove` with the old `card_id` removes a copy without upgrades when there is one.
- Draft view `bonus` is the bonus card id (or -1); the bonus copy is not listed in `picked`.

## Deviations

None.
