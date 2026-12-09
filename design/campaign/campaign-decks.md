# Campaign enemy decks (owner, 9 Dec 2026, batch 4)

75 decks for the campaign's enemies: 4 combat and 2 elite decks for each floor 1-12 (`tier` = floor), plus 3 bosses (`tier`
13). Game data: `legion/data/campaign_decks.json`. Review sheets: `design/campaign/campaign-decks-2026-12-09.csv` and `.xlsx`.
- The CSV has one row per card: deck, tier, kind, name, main card and id, theme, zone, card name and id, category, Type
  and Race, quantity, and a "Main card?" Yes column.
- The xlsx has a *Decks* sheet (one row per deck: size and count by category) and a *Cards* sheet (the CSV rows). Tier
  bands are coloured, main-card rows are bold gold, the header is frozen and filters are on.

Checker and exporter: `python3 -I legion/tools/campaign_decks.py [--export]`. Bot simulation:
`legion/src/dev/campaign_deck_arena.gd`. The starter decks are unchanged.

Every deck has a **main card**: a non-basic Unit in the deck, used as its star (map card, name and image). The campaign
bot favours it (`BotBrain.star_card`), so it is playable:
- a main-deck star has 2-3 copies;
- an Extra Deck star has 2-3 copies, with its materials and a Fusion effect (or its Spirit cost, or Rune sources) in
  the deck.

All 75 main cards are different.

## Steeper curve and bosses (owner's playtest, 9 Dec 2026)

Owner: "the boss decks still have basics and only 4 extra deck, they should have more extra deck options and no basics,
the power scaling should increase more dramatically throughout the run, it's very easy at the end".

**Tiers 1-4** are unchanged and easy. They keep the zero-cost limits set earlier today: none besides the main card in
tiers 1-2, at most 1 in tiers 3-4, at most 2 in tiers 5-6.

**Tiers 5-12** are rebuilt:
- Basic units step down to none: 3/2/1 in tiers 5-8's combat decks and fewer in elites, then none from tier 9.
- Removal arrives from tier 5 (Assassinate) and grows to Martyrdom, Energy Dispel and Equaliser by tier 10-12.
- Combat Traps double up: Venom Injection and Emergency Evade.
- Stars get 2-3 copies.
- Extra Decks grow from 2 to 8 cards with real materials.

| Tier | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | Boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Cards (mean) | 8 | 10 | 10 | 11 | 16 | 16 | 18 | 20 | 21 | 22 | 25 | 28 | 35 |
| Basic units | 4.3 | 4.3 | 4.5 | 5 | 2.7 | 1.7 | 0.7 | 0.7 | 0 | 0 | 0 | 0 | 0 |
| Extra Deck | 0 | 0 | 0.2 | 0.2 | 2.3 | 3.2 | 3.7 | 4.5 | 5.3 | 5.5 | 6.7 | 7.5 | 12.7 |

**Bosses** play no basic units and 12-13 Extra Deck cards, all summonable with what the deck holds. They were built on
the winners of a bot tournament: efficient 1-2 cost Units, triple copies, heavy removal.
- **The Dawn Crusade** (Sanctified Paladin x3). Light Warriors and two Radiant Prisms, which destroy the player's basic
  units. Extra Deck: Sanctified Paladins, Bastion Wyrms, Stone Guardians, Succubus Harpie, Mirrorflesh Construct, two
  Souls, Cliff and The Illusionist.
- **Gates of the Underworld** (Underworld Cerberus x3). Fire drakes and Burn mages with Equaliser, Martyrdom and Into
  the Void. Extra Deck: Cerberus, Trigonam, Ultimate Dragon, Mirrorflesh Construct, Yamata, Soul of Burning Revenge,
  Thunderclap Dragon and Flying Sandworm.
- **Dragonlord's Convergence** (Ultimate Dragon x3). A Dragon host with removal. Extra Deck: Ultimate Dragon, Bastion
  Wyrm, Cerberus, Typhoon Simorgh, Demented Apparition, Bahatia, Mirrorflesh Construct, Thunderclap Dragon and Flying
  Sandworm.

**Four decks have new stars.** Their old ones needed 3 Runes, which the campaign bot rarely assembles, or needed basic
units:

| Deck | New name | New star |
|---|---|---|
| t09-e2 | The Inventors' Guild | Alasdair the Inventor x3 |
| t11-c4 | Thunderclap Skies | Thunderclap Dragon |
| t11-e1 | The Illusionist's Hall | The Illusionist |
| t12-c1 | The Heretic's Tribunal | Soul of Just Balance (becomes the Heretic of Divine Pantheon) |

Akiramari's basic-unit deck could not exist without basics. Tyde and Naturewrath (2 Runes) keep their decks, with
Arcane Sanct x2.

### Measured (bot vs bot)

All runs were headless, with the one-move bot on both sides and the enemy bot favouring its star.
- **Run 8:** 618 games, all suites.
- **Run 9:** 570 games: tiers 5-13 and bosses after small fixes.
- **Runs 10-11:** elite checks, 192 and 128 games.

The modelled player at each floor uses 6 decks per floor in runs 8 and 9. It is drafted as in the campaign (see below).

| Floor | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | Boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Player wins vs combat, run 8 (n24) | 58% | 71% | 62% | 54% | 33% | 42% | 54% | 29% | 46% | 38% | 17% | 42% | 11% (n18) |
| Player wins vs combat, run 9 (n24) | | | | | 29% | 67% | 62% | 25% | 25% | 58% | 38% | 54% | 17% (n18) |
| Player wins vs elite, runs 8+9 (n24) | 17%* | 75%* | 42%* | 17%* | 54% | 21% | 58% | 38% | 38% | 67% | 29% | 33% | |

\* run 8 only (n12).

- **Player curve:** from roughly 60-70% on floors 1-3 to about 30-45% from floor 8 on. Bosses win about 86% (n36).
  The earlier decks let the player win about 55% at the end.
- **Bosses against tier-12 decks:** 78% (run 8, n72) and 79% (run 9, n72). Per boss: Dawn Crusade 79/83%, Gates of the
  Underworld 62/75%, Dragonlord's Convergence 92/79%. The bosses are clearly the hardest decks; before this rework they
  won 28%.
- **Elites against their own tier's combat decks** (run 11, final decks, n16 per tier for tiers 5-12; run 10 for tiers
  1-4): tier 1 75%, 2 62%, 3 62%, 4 88%, 5 44%, 6 69%, 7 50%, 8 38%, 9 31%, 10 19%, 11 50%, 12 56%.
  - Elites clearly win in the early tiers and at tier 6.
  - From tier 7 to tier 10 they only match the strengthened combat decks. Three elite passes did not move this beyond
    noise, with n8 per deck.
  - This is the open gap. Options: give elites a small HP edge in the campaign rules, or take one removal card out of
    each tier 7-10 combat deck.

Run setup:
- **Watchdog:** the arena runs under a watchdog (scratch script, not in the repo). It relaunches a process that shows no
  progress 40 s after start, and stops one whose output stops growing.
- **Why:** GodotSteam initialises at engine start-up (`initialize_on_startup`). When the Steam client accepts the
  connection, a `-s` arena script never starts its work: the engine keeps ticking, idle. This is what stalled runs 5-7.
  The campaign test suites are not affected.

## The player's deck at each floor (the model)

The run starts with 4 copies of one basic unit and 1 Unit, 1 Spell, 1 Trap and 1 Power. After each fight the player gets:
- Claim: 1 of 3 cards of the beaten deck, the main card among them;
- Draft a card or Remove, with the fight's gold (200 for a combat, 400 for an elite, 200 for a ? room).

The model spends all its gold on drafts, removes a basic unit each fight from floor 4, and picks with `BotDeckScore`. It
takes no upgrades or heals and starts each fight at 60 HP. Its deck on arriving at a floor:

| Floor | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | Boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Cards | 8 | 11 | 14 | 17 | 18 | 19 | 21 | 24 | 26 | 28 | 31 | 35 | 38 |
| Basic units | 4 | 4 | 4 | 4 | 3 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Extra Deck | 0 | 0.4 | 0.7 | 1.4 | 2 | 1.5 | 1.8 | 2.8 | 3.9 | 4.8 | 4.5 | 5.6 | 5.8 |

Bot-vs-bot is a proxy: a human plays better than the model, so these percentages overstate how hard it feels.

## Themes

Each deck has a basic unit's Type and Race (until basics run out), a faction from the card text and its star.
- **Factions:** Ocean Tribe, Marked Claw, The Order, the Monks, the Tag Teams and the Divine Serpent.
- **Mechanics:** Burn, Runes, Fusion, Spirits and the Gods' Souls.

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
| 9 | Court of the Underworld King (Underworld King); Eye of the Typhoon (Typhoon Simorgh); Thornwall Colossus (Geolock Colossus); Bahatia's Claim (Bahatia); elites Gojirun's Thunderhead (Gojirun), The Inventors' Guild (Alasdair the Inventor) |
| 10 | Owlbear Glade (Owlbear Druid); Necro's Plague (Necro); Sanctum of Light (Snow Tiger Paladin); Eye of the Storm (Razeon Storm); elites Cryptid Wilds (Naturewrath), Yamata's Coil (Yamata) |
| 11 | Hounds of the Underworld (Soul of Burning Revenge); Stone Guardians' Vigil (Stone Guardian); Harpie's Roost (Succubus Harpie); Thunderclap Skies (Thunderclap Dragon); elites The Illusionist's Hall (The Illusionist), Leviathan's Rising (Soul of Crashing Ocean) |
| 12 | The Heretic's Tribunal (Soul of Just Balance); Shen's Dimension (Soul of Thundering Storm); Neva's Bulwark (Soul of Benevolent Protection); Wyrmguard Bastion (Bastion Wyrm); elites Zorath's Hoard (Soul of Malevolent Destruction), Auric's Choir (Soul of Pure Creation) |
| Boss | The Dawn Crusade (Sanctified Paladin); Gates of the Underworld (Underworld Cerberus); Dragonlord's Convergence (Ultimate Dragon) |

## Validation

`legion/tools/campaign_decks.py` checks:
- the shape: 4 combat + 2 elite decks per floor and 3 bosses;
- every id known, collectible and not disabled;
- Main and Extra Deck lists correct, and DeckStore's caps (99 cards, 15 Extra Deck);
- the main card is a non-basic Unit in the deck;
- the zero-cost caps for tiers 1-6;
- at least 3 different non-basic cards per deck;
- no basic units in a boss;
- observations: Fusion and Arcane routes have an enabler, bosses have about 10-15 Extra Deck cards.

All 75 decks pass. The CSV matches the JSON card for card. `tests/unit/campaign` and `tests/integration/campaign` pass:
84 cases, including `campaign_decks_test.gd`.

## Earlier history (first build, same day)

Four tuning runs (about 6,900 games) built the first curve. Tier N+2 decks beat tier N decks 53-78% at every step. The
modelled player won about 55-60% at every floor. That flat curve is what the owner found "very easy at the end".

The Legendary Swordsman and Leah were dropped as boss stars: they need 4 Runes, and boss decks built around them won
8-17%.

## Choices made without the owner (to confirm)

- Four decks changed star and name (table above).
- Six tier 11-12 decks show a God's Soul as their main card, because the Gods themselves are transformation-only.
- The Dawn Crusade's Radiant Prisms destroy the player's unprotected basic units.
- Tier 7-10 elites do not yet clearly beat their tier's combat decks (see Measured).
