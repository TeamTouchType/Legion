# Owner feedback, 7 Dec 2026, second list (after 0.8.10)

Recorded in meaning, numbered for reference. Same standard as the first list
(`design/ui-feedback-2026-12-07.md`): high-end studio quality, consistent, animated where it fits.

## Collection and decks
- **B1** Cost filter: remove the "4+" option.
- **B2** A deck's description shows on its deck box in the deck list.
- **B3** Cards screen: six cards per row (not five).
- **B4** Save deck returns to the deck list.
- **B5** Deck composition cost chart: only costs that appear in the deck (like the type, race and category charts).
- **B6** Clicking the deck title or description enters edit mode, the same as the edit button.
- **B7** Filters: every option un-greyed by default (without the gold underline); clicking one greys out the
  other options of that section; clicking it again un-greys them all.
- **B8** Deck sort: a "Recently created" option; the chosen sort persists, also across restarts.

## Menus
- **B9** Play screen pennants: on hover the coloured cloth lengthens (the gold bar at the top stays still), like
  the banner unfurling a little further; the banner colours a little brighter.
- **B10** Gilt line buttons (two glowing lines): the label at rest is today's hover colour; on hover the label
  goes almost white.
- **B11** The settings cog (top right) looks the same size but has a larger click area; the same for the back
  button top left (about the full height of the top bar) and the top tabs in Collection.
- **B12** Main menu "Logged in as" and version text a bit bigger.
- **B13** Main menu item hover: the gradient background starts at width 0 and grows to full width in ~0.3 s
  from the left border.
- **B14** Mouse cursor: on click it rotates a little about its tip; held, it stays rotated until release.

## Match
- **B15** The side panel: the Card details tab is on the left and selected by default.
- **B16** Hand: a hovered card grows bigger, and the other cards move sideways away from it to make room; the
  return when the hover ends is slower.
- **B17** Go to next phase button: no box around it; instead its lines above and below pulse in glow /
  brightness, quite noticeably.
- **B18** Hovering a card in the left prompt pane shows its details in the right pane.
- **B19** Card backs in the trap zone are rotated 90 degrees.
- **B20** The Game log tab has no notification dot.
- **B21** Prompt pane card list: selecting a card does not highlight it yellow.
- **B22** Prompt pane card list: a header per source (e.g. Spent, Draw) when an effect picks from several; the
  list is never more than one card wide.
- **B23** Trap prompt: the top section shows both cards side by side, triggering card left, trap right, a small
  chevron arrow between, filling the width; each card has its role ("Attacker"... / "Your response") and its
  name under it. Below: only the effect text, without the "On Activation" prefix.
- **B24** Trap prompt: Activate is not in the dark section; it sits directly above Skip; "Skip for the rest of
  this turn" has the same text colour as Skip.
- **B25** The greyed cost gem of an unaffordable card is a lighter grey.
- **B26** The timer box (bottom right): less vertical padding; bigger "Turn n" text, timer and hourglass; the
  hourglass is animated (sand falls, it turns over, on a loop; the opponent-choosing timer may be reused).
- **B27** Extra deck pile view: the Fusion Summon button has a glowing blue border.
- **B28** Selecting a card on the field or in hand does not change its border: only the pulsing corners show.
- **B29** Hovering a card does not change its border either: the grow is enough.

## Rewards and draft
- **B30** The view deck modal (rewards screen and anywhere else) takes almost the whole screen.
- **B31** Draft a card categories: the hover also gives them a glow.

## Deck select (before a game)
- **B32** Bug: a custom deck of 8 Basic Mages and nothing else shows no preview.
- **B33** The deck options look exactly like the deck list tiles in Collection, plus the View full list button.

## Owner answers
(filled in after the questions)
- **B1**: keep a plain "4" (no "4+"). Also: Arcane and Spirit units did not seem to show when a cost filter was set:
  fix it (their Arcane / Spirit cost number counts as the cost). Add a Fusion cost option (Fusion units, which have
  no number cost).
- **B7**: a second click in a section with one option lit adds it (both lit; e.g. Fire + Water = either).
- **B16**: a hovered hand card grows to about 30% bigger than today's hover size.

## Plan and owners (agents; practicalities as in `design/ui-feedback-2026-12-07-agent-brief.md`, evidence in
`production/qa/evidence/2026-12-07b-feedback/<area>/`)
1. **collection**: B1, B3, B7. `src/ui/widgets/card_browser.gd`, `src/ui/collection/card_filter_menu.gd`,
   `src/ui/menu/card_list_screen.gd`, `src/ui/collection/collection_ui.gd` (only B11's tab hit area if menus asks).
2. **decks**: B2, B4, B5, B6, B8, B32, B33. `src/ui/deck_builder.gd`, `src/ui/collection/deck_list_screen.gd`,
   `deck_composition_charts.gd`, `deck_inline_edit.gd`, `deck_description.gd`, `deck_facts.gd`, the deck store,
   `src/ui/game/deck_select_view.gd`, `src/ui/game/deck_tile.gd`, `src/ui/game/deck_crest.gd`.
3. **menus**: B9, B10, B11, B12, B13, B14. `src/ui/main.gd`, `src/ui/menu/*` (not card_list_screen), `src/ui/gilt/*`,
   `src/ui/cursor/*`, `src/ui/collection/collection_ui.gd` (B11 tabs).
4. **hud**: B15, B17, B20, B26, B27. `src/ui/board/*` (not pile_stack), `src/ui/game/game_sidebar.gd`, `side_tabs.gd`,
   `game_log.gd`, `game_details.gd`, `phase_pips.gd`, `duel_clock*.gd`, `src/ui/field/field_button.gd` (B17 only).
5. **prompts**: B18, B21, B22, B23, B24. `src/ui/game/game_prompt_banner.gd`, `prompt_plate.gd`, `game_selection.gd`,
   `game_targeting.gd`, `game_action_row.gd`, `wait_notice.gd`.
6. **cards/board**: B16, B19, B25, B28, B29. `src/ui/card/*`, `src/ui/card_widget.gd`, `src/ui/game/game_hand_view.gd`,
   `game_hover_controller.gd`, `game_board_view.gd`, `src/ui/field/*` (not field_button), `src/ui/board/pile_stack.gd`.
7. **draft**: B30, B31. `src/ui/game/game_series_overlay.gd`, `game_reward_panels.gd`, `src/ui/series/*`,
   `src/ui/widgets/series_*.gd`, `draft_slots.gd`.

## Outcome (7 Dec 2026)
All 33 items are built. Full gdUnit4 suite: 3501 / 3501, 0 orphans. Evidence:
`production/qa/evidence/2026-12-07b-feedback/{collection,decks,menus,hud,prompts,board,draft}/`. Nothing committed.

Found while building:
- **B1 bug**: the cost filter only matched AP costs, so every Arcane and Spirit card vanished when a cost gem was lit.
- **B32 bug**: the deck select preview skipped every Basic unit, so a Basic-only deck had no preview.
- A trap prompt leaked two caption labels per card (fixed before the final run).

Decisions:
- Filters: lighting every option of a section counts as no filter (the section returns to rest); the Disabled mark
  stays off by default.
- Recently created: old decks get the deck file's time, in their saved order, written once.
- Trap prompt shows the attacker (not the target) beside the trap; the title names the target. No Condition line.
- Prompt list cards do not flip on hover (the right pane shows them).
- The Go to next phase pulse shows when the old box did (nothing else left to do).
- Hourglass loops every ~5.5 s, silent except at a new turn.
- Cursor tilts 12 degrees anticlockwise on left press (not with the system cursor).
- Own set trap: its name banner stays level; only the back turns.
- Unused now (left in place): `cta_cue.gd`, `deck_crest.gd`, `FieldGeo.TURN_H`, `GameSeriesOverlay._key_cards` and
  `_dominant_race` / `_dominant_types`.

## Later notes (7 Dec 2026, after the 0.8.10 local build)
Owner notes sent one by one while the build was checked. Evidence: `production/qa/evidence/2026-12-07c-menus/`.

| # | Note | Done |
|---|---|---|
| C1 | Main menu fan: hovering the right card flashed it in front of the centre card, then it moved away; the card's own lift should come ~0.1 s after the splay | `MenuCardFan.LIFT_DELAY` 0.1 s: no card lifts until then, then the card under the pointer (after the cards moved) lifts. Instant with Reduce motion |
| C2 | Main menu items' gradient growing from the left: a bit slower | `GiltNavItem.WASH_GROW` 0.3 -> 0.45 s (same ease) |
| C3 | Deck name / description editor: clicking off it anywhere saves it | `DeckInlineEdit`: a mouse press outside the editor and its buttons confirms (a taken name keeps it open); the click still reaches what it hit |
| C4 | Category word under the card name (UNIT, TRAP...) a bit bigger | 27 -> 32 face px; its two lines stop 14 px clear of the word (they keep their outer ends) |
| C5 | Play banners (Tutorial / Solo / Online, Host / Join) brighter at rest | `GiltBanner.REST_ALPHA` 0.78 -> 0.9, rest tint 0.188 / 0.031 -> 0.27 / 0.05; hovered stays brighter |
| C6 | Drafting: the deck view's chart button for the composition | Chart button by "Your draft"; the composition (cards drafted so far) shows over the cards in an opaque panel that scrolls; stays up across picks |
| C7 | Rules back: highlight status names, card categories, AP costs and races (bold, colour coded) | `CardKeywords`: bold EB Garamond 700, statuses in their accent, categories in their category colour ("Spirit Unit" one word), AP costs in the AP gold, races in new race colours (`CardKeywords.RACE_COLORS`). Types (Fire...) not highlighted |
| C8 | In-game pile list: a popup of the card back (as the draft pane) instead of the old text tooltip | Hovering a pile / draft row floats its rules back left of the side panel, level with the row; the text tooltip is gone |
| C9 | Timer: the big time smaller, the "turn" caption and game time under it bigger | `DuelClockView.TIME_PX` 24 -> 21, `CAP_PX` 12 -> 14, clock icon 10 -> 12 |
| C10 | Sacrifice Unit / Trap Prompts under the plate: bigger text | 14 px (they showed at 11 px) in Cinzel with 1 px tracking (`ActionButton.plain_label_font`), still fitting the plate |
| C11 | Field zone lines: a slight colour; Power zones blue, Trap zones red | `CardLayouts.ZONE_RIM_BY_ROLE`: Trap / Spell zones red, Power zones blue (the category colours), unit zones the gold line |
| C12 | Effect button tooltips (Sweeper's Break Spell / Trap) showed a Reveal description box under the text | `JuicyButton.status_sections`, off on the card effect buttons (`GameActionRow.ActionButton`): their tooltip is the effect text only; other buttons keep the status box |
| C13 | The forfeit and leave dialog mid-game: too much text, just "are you sure" | Mid-duel the dialog is "Leave game / Are you sure?" with Keep playing / Forfeit and leave; no body text (`ConfirmDialog` hides an empty message). The between-duels Save / Forfeit dialog is unchanged |
| C14 | The blue Arcane cost number: no outline | The navy outline and its glow are gone (`ARCANE_EDGE` removed): the bright blue number alone |
| C15 | Types (Physical, Fire...) highlighted on the card text too | `CardKeywords` also marks the seven Types, bold in their Type colours (`Gilt.TYPE_COLORS`); "Lightning" is never read as "Light" |

Race colours chosen (no colour existed for races): Warrior bronze, Mage teal, Beast moss, Dragon ember, Monster rose,
God pale gold.
