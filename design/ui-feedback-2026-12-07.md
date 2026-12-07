# Owner feedback, 7 Dec 2026 (menus, decks, cards, field, rewards, rules bugs, card changes)

Owner feedback on 0.8.9. Recorded in meaning, numbered for reference; the owner's own wording where it
matters. Card changes: `~/Downloads/Legion - Master - Changes (2).csv`. New art (owner, 7 Dec):
`~/Pictures/legion/card-elements/card-parts/arcane-cost-gem.png` (grey stone rune cost background),
`card-parts/race-pennant.png` (grey pennant), `race-icons/god.png` (no shadow).

The owner's standard for all of it: high-end studio quality, consistent, with images, effects and animation
where they fit; not a cheap website look.

## Main menu
- **MM1** Top bar: the profile moves to the left; the coins stay where they are (right, by the cog).
- **MM2** The settings cog is in the top bar of every menu screen.
- **MM3** The rule under "LEGION / Rise of the Order" is symmetrical: it fades out to both ends (now solid on
  the left and fading on the right).
- **MM4** Main menu items: larger text.
- **MM5** Main menu card fan: no highlight on hover; hovering splays the fan out with an animation like the
  hand's.
- **MM6** The "Decks" main menu item is renamed "Collection".
- **MM7** Every button with the two glowing lines above and below (the Gilt line button): today's look
  becomes its hover state; at rest it has a more muted palette and less glow; hovering transitions to it.

## Deck list
- **DL1** Tabs read "Cards" and "Decks" (not "Collection" and "Decks").
- **DL2** Right panel composition: types, races and categories are bar charts like the cost chart, icons as
  the x-axis legend. Category icons are the filter icons without their card border. Race icons lose their
  pennant and type icons lose their background circle, both in the filters and in these charts.
- **DL3** Description: placeholder "Description"; behaves like the title (an edit button; while editing, a
  confirm and a cancel button).
- **DL4** The cards in the right panel splay out slightly on hover.
- **DL5** Deck boxes in the list are square (height = width) with more padding at the bottom.
- **DL6** The search box sits to the left of the My decks / Structure buttons.

## Deck screen (builder)
- **DS1** Title and description in the right panel behave as DL3.
- **DS2** Bug: leaving the deck screen asks about unsaved changes even when nothing changed.

## Collection
- **CO1** Hovering a card in the top row overflows the grid and is clipped.

## Cards
- **CA1** Card back: the title / basic info always sit at the top; the name always fits on one line (squeezed
  as on the card front).
- **CA2** Card front: the name moves slightly higher (the category stays) and spans almost the full width.
- **CA3** Card back is cramped on cards with many effects: less space between a trigger and its text, less
  padding between the name and the race / type line, a smaller margin around the whole back so the text
  has room.

## Host game modal
- **HG1** No line under the "Host game" title in the modal.
- **HG2** The host's button says "Start battle".

## Field
- **F1** The blue outline of a card with an available action glows more and is more obvious.
- **F2** Piles (Draw, Spent, Exhaust...) and the power zones have exactly the card aspect ratio so card backs
  fit.
- **F3** The opponent's hand shows at the top of the board like yours: only the tips of the face-down cards.
  Remove it from the opponent's HP box.
- **F4** A spent AP uses the owner's new empty-gem image, not a grey version of the gem.
- **F5** The trap prompt and Sacrifice unit buttons have their own unique effect; they look like the
  regular buttons.
- **F6** The field zones move slightly left; the hand stays centred on the field; the right section is a
  little wider.
- **F7** Game log and card details are two tabs of one panel.
- **F8** Clicking a summonable unit in hand shows two options, "Summon attack" and "Summon defence"; the same
  when viewing the Extra deck pile.
- **F9** Card icons (ATK, DEF, cost, type) slightly larger.
- **F10** Health bar: one number (current health), not "x / x"; bring back the earlier 3D shiny bar instead
  of the flat one.
- **F11** Escape skips an effect while its prompt shows; the Skip button is bigger.
- **F12** The trap zone is too thin: taller, to match the card aspect ratio.

## Draft
- **DR1** The final draft screen shows the deck composition bar charts on the right.

## Rewards
- **RW1** Draft a card: clicking a category selects it (no Select / Confirm at the bottom); the three options
  show in the same centre space instead of a new screen.
- **RW2** "Waiting for your opponent to ready up" was very tall for a moment.

## General
- **G1** Bot wins / losses are not tracked or shown anywhere; also removed from the backend statistics and
  per-player statistics.
- **G2** Bug: zero-cost cards are not highlighted / playable when you have no AP.
- **G3** A card that cannot be paid for has its cost gem greyed out more.
- **G4** Filters combine with AND (Fire + Warrior = Fire Warriors only), on the Add a card reward screen.
- **G5** Bug: Auric's Disciple could not attack anyone while it had Infiltrate.
- **G6** After a game together, joining the other player's lobby for a second game ... (sentence cut off).
- **G7** Right-click inspect outside a game does not show base attack.
- **G8** Big card lists (pile view, draft deck view and the like) give cards a minimum width so the back text
  stays readable; the Add a card screen's size is right.
- **G9** Fusion cards become purple and Arcane cards blue: swap the two colours everywhere (frames, icons,
  anything colour coded).

## Other
- **O1** Piles show a stack as tall as their card count (now always one card); Spent never shows cards even
  when its count is high.
- **O2** Victory / defeat / series victory / defeat overlays are centred on the whole screen, not the field.
- **O3** The Setup / Battle / Recovery phase marks look like buttons; they look like indicators.
- **O4** Bug: summoning Void Basilisk (optional On Summon: apply Debilitate) against Energy Dispel, the trap
  prompt appeared before the summoner chose whether to use the effect. For optional On Summon effects the
  negate prompt comes after the choice to use it, before it applies.
- **O5** Your decision prompt: no tooltips on its buttons; the button says "Activate" (one line) and the
  effect text shows elsewhere.
- **O6** "Skip for the rest of this turn" is cramped: buttons on their own lines.
- **O7** Bug: Void Basilisk cannot be used as Fusion material; it should be.
- **O8** The fusion animation is slower, to match the others (if a sound is the wrong length, tell the owner
  first; they will regenerate it).
- **O9** Bug: the effect buttons next to a card sometimes do not activate, especially after a few quick
  actions; it takes several presses or reselecting the card.
- **O10** Card details modal (right click): statuses overlap the card name on the card image.
- **O11** Bug: Energy Dispel does not offer negate or destroy; it picked destroy by itself.
- **O12** Rewards' view deck screen: no row of dots under a card for how many you have; it should ... (cut
  off).
- **O13** Face-down traps show the card name on the back (to their owner).
- **O14** Pile counts show only on hover.
- **O15** Effects that trigger on being Tributed fire from Spent (e.g. Mumen).
- **O16** Arcane material confirmation prompt: the Confirm button is too small.
- **O17** "The opponent is choosing" overflows the left edge of the screen.
- **O18** The buttons under the player HP box are a little wider than the box: same width.
- **O19** Declaring a card (Auspicious Premonition) or choosing summon material opens a separate box; it goes
  into the left-hand prompt pane, with a scroll for long lists.
- **O20** Arcane units do not use the gold gem for cost: the grey stone rune (`arcane-cost-gem.png`) with a
  blue cost number on it.
- **O21** The Warrior icon is off centre in places.
- **O22** The race pennant on cards is grey, not red (`card-parts/race-pennant.png`).
- **O23** New God race icon without its shadow (`race-icons/god.png`).
- **O24** Once drafting is done, Change basic and Add bonus card go into the left panel, so the cards get more
  room.
- **O25** Rewards' view deck screen: a header, and the cards split into Main and Extra deck.
- **O26** The attack indicator (green / red / purple on the arrow) shows the Eternal symbol instead of "="
  when the defender has Eternal.
- **O27** "Waiting for opponent to pick rewards": no tags under the waiting text (the rewards already show
  elsewhere).
- **O28** The right panel's "Chosen" section shows the card added / upgraded / removed with a clear
  indicator of the change, not tags.
- **O29** Duplicating a card that has an upgrade copies the upgrade.
- **O30** The top-right menu buttons lose their hover glow / cursor while the menu popup is open.
- **O31** Rewards screen: the chat icon has a border background, the cog has none: remove the chat icon's.
- **O32** Hand cards are smaller at rest and grow on hover to today's grown size; the field then grows, with
  thin margins to the side panels and the hand, using its space fully.
- **O33** The background art is centred on and fills the field area (not the whole screen); now it stretches
  past the screen.

## Card changes (Changes (2) CSV)
- **K1** Arcane Sanct (91): "You can apply 1 Rune to a Unit." moves from Once per turn to Start of turn.
- **K2** Fusion Laboratory (89): cost 2 (was 1); "You can Fusion Summon using your Units as Tribute." (no
  longer loses 1 AP).
- **K3** Venom Injection (164): no change (the rename is already in).
- **K4** Solomon, the Tyrannical (181): Once per turn: Exhaust one of your units in this column to make this
  unit permanently gain +4 ATK (no Eternal; was +6).
- **K5** Akiramari (146): Once per turn adds "You can Destroy an Adjacent Basic Unit to make this Unit gain
  +4 ATK/DEF"; the Ongoing +8 ATK/DEF per adjacent Basic Unit is gone.
- **K6** Earthquake (104): "Change the Stance of an opponent's Unit." (one unit, was every Unprotected one).

## Owner answers (7 Dec 2026)
- **G6**: the other player could not see the host's lobby for the second game.
- **O12**: one tile per copy, as in the deck builder (no dots, no count).
- **F4**: the empty gem is `card-parts/empty-cost-gem.png`.
- **G1**: exclude bot games from every statistic and stop sending them; keep stored data; deploy nothing.

## Defaults taken (no question needed)
- **K5** Akiramari's two Once-per-turn sentences are two abilities, each once per turn; the +4 ATK/DEF has no
  stated duration, so it lasts while Akiramari stays on the Field (decision register: no "this turn" =
  permanent).
- **K6** Earthquake targets any one opponent unit (the text no longer says Unprotected).

## Plan
Ten agents in parallel, each owning its own files (`design/ui-feedback-2026-12-07-agent-brief.md`): card,
board, hud, prompts, rules, menus, decks, collection, draft, net. Then the lead joins the loose ends (DR1 and
any cross-area change), runs the full suite, reviews every screenshot in
`production/qa/evidence/2026-12-07-feedback/` and fixes what looks wrong.

## Outcome (7 Dec 2026)
Every item is built. Full gdUnit4 suite: 3355 / 3355 passing. Evidence:
`production/qa/evidence/2026-12-07-feedback/<area>/` (card, board, hud, prompts, rules, menus, decks, collection,
draft, net) and `final/` (match screens retaken with every area's changes together). Nothing committed; version
not bumped.

Root causes found:
- **O9** Godot's tooltip window opened under the pointer (our tooltip shadow grew it onto the pointer) and ate the
  next click. Fixed globally: tooltip offset 16 x 20 in `project.godot` plus `TooltipGuard`.
- **O1** only Draw / Extra ever drew card backs (3 at most), Spent and Exhaust none.
- **DS2** the builder's "dirty" flag never reset; unsaved now means "differs from what was loaded or saved".
- **O4 / O11** the trap window opened before an optional effect was chosen, and the window after it only offered
  Destroy. **O15** units Tributed from Spent / Hand never fired "If Tributed".
- **G6** (four defects, each enough): Join Game read Steam's stale game info before the published lobby id; menus
  overwrote "hosting" presence; the friends list only refreshed on callbacks; orphan lobbies were never left.
- **RW2** wrapping labels had no width on the first frame, so the panel measured ~1600 px tall.

Not reproduced (tests added that pin today's behaviour):
- **O7** Void Basilisk is offered as material in the engine and in the real screen; likely cause in 0.8.9 was the
  pop-up material tray covering the field (replaced by the prompt-pane grid, O19).
- **G5** Auric's Disciple with Infiltrate attacks in the engine and the real screen; likely the O9 tooltip.
- **G2** 0-cost cards are legal and highlighted at 0 AP. **G4** filters already combine with AND across groups
  (two values of one group, e.g. Fire + Water, combine with OR).

Decisions taken while building:
- **F8** labels "Summon Attack" / "Summon Defense" (the game's spelling); the engine now accepts a Defense summon
  from Hand and Extra deck (Arcane, Spirit); units that cannot be in Defense show only Summon Attack; the tutorial
  offers Attack only. Fusion summons made by a card's ability or spell still enter in Attack (owner, 7 Dec: keep it).
- **G7** the "Base" line shows only in a game, and only when the live stat differs from its base.
- **G9** the Extra deck count colour stays blue (it is neither Fusion nor Arcane). New Fusion summon accent orchid.
- **MM6** Collection opens the deck list page as Decks did. **G1** the Versus Bot footer is left blank.
- **O8** the Fusion summon now runs 2.97 s (as Arcane); `fusion_vortex.wav` (0.97 s) starts 0.67 s in to keep its
  peak on the impact. The owner will regenerate it at ~1.6 s with the peak at 1.45 s.
- **O1** piles rise 0.3 px per card up to the 8 px row gap. **O14** pile name plates stay; only the count hides.
- **O24 / O12** one tile per copy also on the final draft deck and the locked-in wait; **G8** minimum width also on
  the Duplicate / Upgrade / Remove grids.
- **G1** Firebase: nothing deployed; stored bot submissions kept; the admin tool's next `--write` drops the
  rebuilt canonical bot games. Released builds may still send bot mode, so the rules still accept it.

Open:
- **G6** needs a real two-account Steam check.
- ~~**O8** the new vortex sound~~: done 7 Dec. The owner picked new takes for fusion_vortex, charge, transform_burst,
  turn, victory_big, coin_flip, spell_cast and summon, now installed and timed to their hits
  (`design/audio/sfx-timing-2026-12-07.md`).

## Owner answers after the outcome (7 Dec 2026)
- **G7 side panel**: the in-battle side panel keeps its Base line on every unit (only right-click inspect follows
  the G7 rule).
- **Steam-off notice**: shortened to "Steam is off" (`SteamBridge.OFF_NOTICE`); the reason goes to the log only.
- **Versus Bot footer**: blank is fine.
- **O1 pile height**: the stack rises 0.3 px per card up to 8 px at board scale 1 (about 8.2 px at 1600 x 1000),
  reached at about 27 cards, capped by the 8 px gap between zone rows.
- **Hypnotise / control move**: later effects wait for it (1.61 s).
- **Card play / set**: their sounds are timed to the card landing, like summon.
- **Summon**: the 0.18 s peak (the thump) lands on the card, not the 0.07 s slap.
