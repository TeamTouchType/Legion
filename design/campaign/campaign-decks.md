# Campaign enemy decks (owner, 9 Dec 2026, batch 4)

75 decks for the campaign's enemies: 4 combat and 2 elite decks for each floor 1-12 (`tier` = floor), plus 3 bosses
(`tier` 13). Game data: `legion/data/campaign_decks.json`. Review sheet: `design/campaign/campaign-decks-2026-12-09.csv`
(one row per card: deck, tier, kind, name, main card and id, theme, zone, card name and id, category, Type and Race,
quantity, main card Yes), and `.xlsx` (sheet *Decks*: one row per deck with its size and count by category; sheet *Cards*:
the CSV rows; tier bands coloured, main-card rows bold gold, header frozen, filters on). Checker and exporter:
`python3 -I legion/tools/campaign_decks.py [--export]`. Simulation: `legion/src/dev/campaign_deck_arena.gd`.
The starter decks (`data/starter_decks.json`) are unchanged.

Every deck has a **main card**: a non-basic Unit in the deck, its centrepiece, used for its map card, name and image.
All 75 main cards are different, so the map never shows the same card twice in a run's encounters.

## The player's deck at each floor (the model)

From `data/mode_config.json` "campaign": the run starts with 4 copies of one basic unit and 1 Unit, 1 Spell, 1 Trap and
1 Power (8 cards). After a fight the player takes 1 of 3 cards of the beaten deck free, then spends the gold (combat
200, elite 400, ? room 200) on Draft a card (100) or Remove (100). Rests offer Duplicate and Upgrade (200) and Heal (300).
That is about 2.5 to 3 cards more per floor. The arena's player model (16 decks per floor, picks chosen by the bot's
`BotDeckScore`) gives, on arriving at each floor:

| Floor | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | Boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Cards | 8 | 11 | 14 | 17 | 18 | 19 | 21 | 24 | 26 | 28 | 31 | 35 | 38 |
| Basic units | 4 | 4 | 4 | 4 | 3 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Extra Deck | 0 | 0.4 | 0.7 | 1.4 | 2 | 1.5 | 1.8 | 2.8 | 3.9 | 4.8 | 4.5 | 5.6 | 5.8 |

The model spends all its gold on drafts and removes a basic unit each fight from floor 4. It takes no upgrades or heals,
and starts every fight at 60 HP. A real player is lower on HP but has upgrades.

## The difficulty curve

| Tier | Combat deck | Elite deck |
|---|---|---|
| 1 | 4 basics + 4 simple cards (8) | 4 basics + 5 (9) |
| 2-3 | 4 basics + 5-6 (9-10) | +1 card, one stronger card |
| 4 | 4 basics + 7 (11), first Extra Deck cards in elites | 12 |
| 5-6 | 3 basics + 8-10 (11-13), Extra Deck appears | 13-15, 1-2 Extra Deck |
| 7-8 | 3 basics + 11-12 (14-15), 2 Extra Deck, 3-cost units | 15-17 |
| 9-10 | 3 basics + 13-14 (16-17), removal (Assassinate) | 17-19 |
| 11-12 | 3 basics + 15-17 (18-20), 3-4 Extra Deck, duplicates of key cards | 19-21, Martyrdom and Energy Dispel |
| Boss | 22-26 cards, doubled best cards, heavy removal | |

Early decks use the weakest, most literal cards: low-stat 0-1 cost units and Wings of Aurenthor, Fog of War, Get Well
Soon and Defensive Rally. The strong tricks (Venom Injection, Emergency Evade, Courageous Soldier, Assassinate,
Martyrdom, Equaliser) arrive gradually from tier 5-7.

## Themes

Each deck is built on one basic unit's Type and Race, a faction from the card text, and its main card.
- **Factions:** Ocean Tribe, Marked Claw, The Order, the Monks, the Tag Teams and the Divine Serpent.
- **Mechanics:** Burn, Runes and Arcane, Fusion, Spirits, Power of Normal and the Gods' Souls.

| Tier | Decks (main card) |
|---|---|
| 1 | Ember Hatchlings (Fledgling Drake); Tidepool Fishers (Anduras); Burrow Pack (Diggie); Spark Apprentices (Sparky); elites Komodo Brood (Battle Komodo), Narzyl's Shade (Corrupted Narzyl) |
| 2 | Cavern Wardens (Cave Dragon); Glade Sprites (Faerie Flight); Cinder Cubs (Tag Team - L); Outcast Coven (Draconic Outcast); elites Monks of the Pass (Gord), Serpent's Wake (Divine Serpent - Head) |
| 3 | Hermit's Grove (Accio); Wayward Wardens (Travelwarden); Kiln Golems (Phoenix Golem); Marked Claw Cutpurses (Pickpocket); elites Stormstep Monks (Chidori), Initiates of the Order (Edwin) |
| 4 | Hydra's Nest (Hydra); Reefclaw Scavengers (Reaper Crab); Dawnguard Acolytes (Auric's Disciple); Gutter Tag-Team (Tag Team - W); elites Rime Wyverns (Frost Wyvern), Thunderhide Herd (Magentric) |
| 5 | Elementbenders (Waang); Shieldwall Vanguard (Courageous Soldier); Back-Alley Bruisers (Muscle); Sinkhole Mire (Bottomless Sinkhole); elites Wildwood Keepers (Guardian of the Forest), Mirrormask Coven (Shapeshifter Loak) |
| 6 | Fencing Den (Fence); Thunder Tag-Team (Tag Team - F); Runebound Scholars (Radablast); Twin Fang Pack (Tag Team - J); elites Krakeshin's Deep (Krakeshin), Monastery of the Agile Fist (Wukong) |
| 7 | Heirs of the Ocean Tribe (Tritu); Venomscale Roost (Abraxus Terrormane); Devourer's Hollow (Runic Devourer); Captain's Muster (Solomon, the Captain); elites Witches of the Shifting Hue (Chaos Witch), The Marked Claw (Kingpin) |
| 8 | The Tag-Team Circus (Tag Team - X); Carnivorous Thicket (Parasitic Carnivore Plant); Starfall Aerie (Silver Cosmic Dragon); Storm Kaiju (Akakaijū); elites Dante's Pyre (Dante), Tidewise Council (Tyde) |
| 9 | Court of the Underworld King (Underworld King); Eye of the Typhoon (Typhoon Simorgh); Thornwall Colossus (Geolock Colossus); Bahatia's Claim (Bahatia); elites Gojirun's Thunderhead (Gojirun), Drako's Ledger (Drako) |
| 10 | Owlbear Glade (Owlbear Druid); Necro's Plague (Necro); Sanctum of Light (Snow Tiger Paladin); Eye of the Storm (Razeon Storm); elites Cryptid Wilds (Naturewrath), Yamata's Coil (Yamata) |
| 11 | Hounds of the Underworld (Soul of Burning Revenge); Stone Guardians' Vigil (Stone Guardian); Harpie's Roost (Succubus Harpie); Null's Tempest (Null); elites Boom's Workshop (Boom), Leviathan's Rising (Soul of Crashing Ocean) |
| 12 | Legion of the Common Blade (Akiramari); Shen's Dimension (Soul of Thundering Storm); Neva's Bulwark (Soul of Benevolent Protection); Wyrmguard Bastion (Bastion Wyrm); elites Zorath's Hoard (Soul of Malevolent Destruction), Auric's Choir (Soul of Pure Creation) |
| Boss | The Dawn Crusade (Sanctified Paladin); Gates of the Underworld (Underworld Cerberus); Dragonlord's Convergence (Ultimate Dragon) |

## Elites and bosses

**Elites** are one or two cards larger than their tier's combat decks and play about one tier stronger. They get the
next tier's tricks early: from tier 8 that means removal (Assassinate, Martyrdom, Energy Dispel) in place of Rune
filler.

**Bosses** were chosen by tournament (below), not by eye.
- **The Dawn Crusade** plays no basic units at all. Two Radiant Prisms destroy every unprotected basic unit, and efficient
  1-2 cost Warriors fuse into Sanctified Paladins, backed by Martyrdom, Equaliser, Assassinate and Energy Dispel.
- **Gates of the Underworld** plays Fire drakes and Burn mages with Equaliser, Martyrdom and Into the Void. Underworld
  Cerberus is its Fusion finisher.
- **Dragonlord's Convergence** is a Dragon host with removal that fuses three Dragons into the Ultimate Dragon.

## Validation and simulation

`legion/tools/campaign_decks.py` checks the following, and all 75 decks pass:
- the file's shape, with 4 combat + 2 elite decks per floor and 3 bosses;
- every id known, collectible (no transformation-only forms) and not disabled;
- Main Deck and Extra Deck ids in the right list;
- DeckStore's caps (99 cards, 15 Extra Deck);
- the main card is a non-basic Unit in the deck;
- Fusion decks hold a Fusion effect, and Arcane decks hold a Rune source.

The CSV was checked card for card against the JSON. The campaign tests (`tests/unit/campaign`,
`tests/integration/campaign`, 78 cases, including `campaign_decks_test.gd`) pass.

Arena: bot-vs-bot, the one-move bot (planner off, about 100x faster) on both sides, 60 HP each.

| Run | Games | What changed before it |
|---|---|---|
| 1 | 1,275 | first build |
| 2 | 1,601 | tiers 1-6 weakened, 8-12 strengthened, bosses rebuilt |
| 3 | 1,757 | easy low-tier Fusions removed, bosses re-centred |
| 4 | 2,296 | weak Rune decks fixed; 16 player decks per floor, 4 games per fixed-deck pairing |

Then two boss tournaments: 9 and 7 candidates, each against all six tier-12 decks, 48 games each.

Run 4 results:
- **Ladder:** a tier N+2 combat deck beats a tier N one 75, 78, 66, 53, 77, 66, 78, 61, 53 and 67% (N = 1..10; 64
  games each). The absolute difficulty rises at every step.
- **Model player against its own floor:** the player wins 62/55/83/64/52/56/59/67/44/59/55/44% against tiers 1-12
  (64 games each) and 50% against the bosses of that run (48 games). The enemies keep pace with the player's growth,
  and the player's edge narrows at the end of the run.
- **Elites against their tier's combat decks:** 81, 47, 56, 81, 56, 50 and 53% for tiers 1-7 (32 games each). Tiers
  8-12 were 28-56% in run 4, so those elites were strengthened afterwards, untested.
- **Bosses against tier 12:** the final picks scored 67% (Dawn Crusade) and 58% (Dragonlord's) in tournament 2. The
  Underworld boss is a variant of the 52% candidate. The bosses of run 4 had scored only 28%.

Not re-measured: the late elite edits and the final three bosses against the model player. A fifth run that would have
measured them failed at engine start-up.

## Choices made without the owner (to confirm)

- The Legendary Swordsman and Leah need 4 Runes, which the bot almost never assembles. Boss decks built around them
  won 8-17% in tests, so the bosses are centred on Sanctified Paladin, Underworld Cerberus and the Ultimate Dragon.
- The Dawn Crusade has no basic units.
- Six tier 11-12 decks use a God's Soul as their main card, because the God itself is transformation-only and cannot be
  in a deck.
- Rune and Arcane decks are kept but lean on real Units, because the bot plays them poorly.
- Bot-vs-bot is only a proxy: a human will beat these decks more often than the model does. If the run proves too
  hard, the simplest dial is the HP the enemy starts with, not the decks.
