# Card database and rules update, 10 Dec 2026 (b)

Sources: the owner's "Legion - Master - Changes (8)" sheet (BEFORE / AFTER / DELETE rows; its two blank headers are
Statuses and Tags) and the owner's notes of 10 Dec (b), ledger rows #9, #12, #42 and #55
(`design/owner-feedback-2026-12-10b.md`). Card wording is the sheet's, verbatim.

## Data (#55)

- **Card source.** `rules/sources/RLDB Master - Card Database (2026-12-10b).csv` is the 10 Dec source (Ambush's
  `CELL_CORRECTIONS` entry kept) with the AFTER rows of Domain Tesseract - Type (236) and - Race (244) applied cell for
  cell and the 13 DELETE rows (237-243, 245-250) removed. Pinned in `active-card-source.json` (10 Dec kept in
  `previous`). 239 cards.
- **BEFORE check.** Every BEFORE row matches the 10 Dec source after the importer's earlier corrections (the sheet now
  carries the removed 236 / 244 conditions and the 238 / 241 timing moves itself).
- **Index.** With 13 rows gone the sheet's indexes were renumbered so they stay contiguous (1-239), order unchanged:
  236 is 179, 244 is 180 (the AFTER row said 187), every later card 13 lower. Crush 112 and Impale 129 are unchanged.
- **Deleted ids.** `tools/import_cards.py RETIRED_IDS` lists the 13 ids and the card each became (236 or 244);
  `--adopt` reports them as RETIRED instead of refusing them. The ids are never reused. They were transformation-only
  forms (never in a deck, draft, reward, starter, campaign deck or a between-game save), so nothing saved holds one;
  `CardDB.RETIRED` / `CardDB.current_id` still map an old record to its base (`sanitize_deck`, stats card names).
  The transformation graph, collection, card lists, draft pools, bot and tests no longer name them.
- **Newlines.** The sheet writes a line break as a literal `\n`, usually followed by a real line break in the cell.
  The importer (`newline_cell`) turns either, or both together, into one newline, trims line ends and trailing blank
  lines, and keeps the raw cell in `source.raw`. Every text in `cards.json` that has lines now has real newlines; none
  has a literal `\n`. The game keeps them: the Card details pane, the Card Details modal, the collection's card info
  and the hover tooltip show one "●" line each (`CardDetailsPanel.split_timings` keeps a text in lines whole instead
  of re-joining its sentences; RichTextLabel / TextParagraph break on "\n"). The card fronts carry no rules text.
- **Spacing.** "take - 6 HP Damage", "Heal + 6 HP" (sign_spacing, as before) and "-10HP Damage" (new `unit_spacing`)
  read "-6 HP Damage", "+6 HP", "-10 HP Damage" in the game (raw kept).
- **Art.** 236 and 244 still have none (`ART_PENDING`).

## Domain Tesseract - Type (236) and - Race (244)

Each is a 1 AP Power with one Ongoing text: "If you have 2 or more Units of the following Types [Races] and only Units
of that Type [Race], then the following Effect becomes active:" and one "●" line per Type [Race]. No Transform any
more. In `legion/src/core/card_scripts.gd` each line is a sub-effect (`domains`: `domain_sub(KEY, "type"/"race", X)`),
active while its condition holds for the Power's controller, read live (`GameCore.domain_active_subs`): nothing
transforms, nothing reverts. A Debilitated Tesseract does nothing. Several Tesseracts each apply. The effects are the
deleted versions' scripts, unchanged:

| Line | Behaviour |
|---|---|
| WATER | The opponent with 3 or more Units cannot Summon (every Summon, a Unit's Transform included). |
| FIRE | Ability, once per turn: the opponent takes 6 Damage, then you Heal 6. Offered only while active. |
| EARTH | +1 AP per Earth Unit you Tribute (read as the Tribute starts; a Sacrifice is not a Tribute). |
| LIGHTNING | The opponent takes 6 Damage when they activate a Spell, Trap or Power (a Power's ability too). |
| LIGHT | Ability, once per turn: Reveal all Spells and Traps (offered while one is not Revealed). |
| DARK | A card leaving the Field costs its controller 3 HP (read before it leaves). |
| PHYSICAL | Ability, once per turn: move a card from Draw or Spent to the top of Draw. |
| MAGE / WARRIOR | Both players cannot set or activate Spells / Traps. |
| DRAGON | Both players cannot activate (play) Powers. Kept as the old version: playing a Power is refused; a Power's ability is not. |
| BEAST | Both players cannot activate Unit Effects (abilities and triggered effects). |
| MONSTER | Both players cannot Tribute (Fusion, Arcane, Spirit summons). |
| GOD | Ability, once per turn: take 10 Damage, a Unit gains +10 ATK while on the Field. |

A refused action names the card and its line ("Domain Tesseract - Race: Both players cannot set or activate Spells").
Abilities are labelled by line ("Fire: deal 6 Damage, heal 6 HP"; short labels Fire Drain, Reveal All, Top of Draw,
Empower (10 HP)).

**Bot.** The old transform logic is gone. In a match the planner weighs the lines' abilities like any other (it takes
Fire for lethal, see the tests). In deck building (`BotSynergy`) a Tesseract is worth its best line, every turn, scaled
by how one-Type (one-Race) the deck is (`BotDeckScore.MONO_SYN`, wants `mono_type` / `mono_race`).

## Reveal is not a status (#9)

The behaviour is the same: an effect's Reveal turns a set Spell/Trap face up for both players; it stays set and can
still be activated, until it leaves the Field; Do Not Open Box and Counter Transmutation still answer it. It is now a
state of the card (`GameCore.reveal_card` / `is_revealed`, the `reveal` effect op), not a status. So: no badge or icon,
no stacks, not a Debuff (Cleanse no longer removes it, it is not counted), no tooltip, not in the status table
(`status_source.json`; the importer's `STATUS_REMOVED`, the owner's sheet row is kept), the appendix or
`gen_status_badges.py`; its badge and icon files are deleted. Revealing logs "X is revealed." and plays the old Reveal
sound. Prompts read "Reveal a Spell or Trap?" (the card texts are the sheet's).

## Health never above the maximum (#12)

`GameCore.change_hp` is the one path every Heal takes (card effects, Medic, Vitality, Plan B...). A Heal adds only what
is missing up to the player's `max_hp` (nothing at full HP, logged "X is at full HP"). `max_hp` is 60 (or the series'
start HP); in a campaign fight it is the run's max HP for the player and the enemy's starting HP (elite 80, boss 120);
the player's HP in a fight starts at most at that. Between rooms the campaign already clamped (fight end, rest heal);
a loaded run's HP is clamped too. The player plate reads the seat's `max_hp` from the view.

## Cost reductions do not trigger Hot Stove (#42)

Since 16 Nov 2026 paying a cost lowered by a Power (Reinforcements, Magical Council, Saboteurs' Guild, The Old Way)
opened an "activate" window for that Power, so Hot Stove could answer it. Owner: that is a regular Ongoing effect.
The window and `GameCore.discount_powers` are removed for all four (they are the same mechanism; Magical Council was
the case the owner asked for on 16 Nov). Tests: no Hot Stove offer for a Reinforcements-discounted summon or a Magical
Council-discounted Spell.

## For the owner to confirm

- The removal covers every cost-reduction Power, Magical Council included (your 16 Nov request is reversed by this one).
- Dragon line: "cannot activate Powers" stops playing Powers, as the old version did; say if it should also stop Power
  abilities (your 9 Dec Lightning ruling counts an ability as activating a Power).
