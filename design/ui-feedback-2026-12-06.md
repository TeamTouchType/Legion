# UI feedback, 6 Dec 2026 (menus, play screens, decks, collection, card)

Owner feedback on the Gilt redesign (`design/ui-redesign-2026-12-05.md`) as released in 0.8.6. Recorded
verbatim in meaning, numbered for reference. New designs (owner, 6 Dec): `~/Pictures/legion/screens/png/`
`play.png`, `online.png`, `host-game.png`, `play-online.png` (host game, second variant), `join-game.png`
(HTML with exact values in `screens/html/`).

## Menu
- **M1** The tagline "A roguelike card series" becomes "Rise of the Order", set below LEGION and stretched to
  the same width as the title.
- **M2** Options leaves the main menu list.
- **M3** No sub lines under Play / Collection / Decks.
- **M4** Decks and Collection merge into one item, Decks, which opens the Decks tab.
- **M5** The top-right cog opens a menu that also holds Statistics (with the former Options items).
- **M6** Host: the Open Seat box is clickable and opens the invite menu. A hosted lobby is visible to friends
  even when "List my lobby publicly" is off.
- **M7** Host pane: no Cancel button at the bottom (the close button at the top is enough).
- **M8** Play is the new card-banner screen (`play.png`): Tutorial, Versus Bot, Online. Local options other
  than the bot are removed.
- **M9** Online (`online.png`) leads to Host Game (`host-game.png`) and Join Game (`join-game.png`) screens,
  replacing the Play sub menu. Host LAN, Join LAN and Hot-seat leave the menus.

## Deck builder / collection
- **D1** Card list in the deck builder: no owned dots under a card, only the "3 owned" text.
- **D2** New Deck is the first tile of the deck list.
- **D3** Transformed cards lose their dark overlay.
- **D4** Filters sit behind a Filters button that opens a small popup with every filter and a Clear filters
  button; every filter is graphical (icons, gems, pennants), not text.
- **D5** Collection: no right preview pane; bigger cards, five per row, rounded, no selected glow.
- **D6** Scrolling: the top row of cards must not vanish before it has fully left the view.
- **D7** Deck builder cards: no selected glow (they cannot be selected), rounded.
- **D8** Deck builder: the right panel is thinner and shows small cards instead of a list; the card grid grows
  into the freed space and still shows 8 cards at a time.
- **D9** The deck's cards on the right are small card fronts in a tight grid; hovering one shows its card back
  as the hover preview (as the card front is shown now); copies are not stacked (one tile per copy).
- **D10** Deck composition (costs, types) adds races (icons) and categories (Spell, Trap, Unit, Power,
  Fusion, Arcane, Spirit). The section is hidden by default behind a button, to leave room for the cards.
- **D11** Deck tiles on the deck list are smaller (less dead space), without type tags, race pennant or
  "Played x ago".
- **D12** Selected deck panel: no type tags at the top; an editable description box under the title (also in
  the deck builder); no Avg Cost box; Recent Games is replaced by the deck information panel of the deck
  builder (type / race / category / cost charts) with the average cost next to the cost chart.

## Card
- **C1** Coloured borders slightly thicker.
- **C2** The selected glow is bright but thinner (less wide). Cards are rounded everywhere.
- **C3** Card backs: no ATK / DEF; the text scales up to fill the back.
- **C4** No hover flip on the main menu, the deck list, or the card details (right-click) modal.
- **C5** Card details modal: no View Art button; clicking the image does what it did.

## Tests
- **T1** Fix the flaky network test `qa_net_trap_chain_test` (Plan B case): it read the client's view before
  the client had received the host's update.

## Draft (owner, 6 Dec 2026, second list)
The pre-series draft screens (`production/qa/evidence/2026-12-05-redesign/series/30-36_*.png`,
`.../2026-12-06-feedback/card/draft-*.png`).
- **P1** Top bar title without "Series" ("DRAFT").
- **P2** No "Series draft" eyebrow above "Choose a unit" (and the other draft titles).
- **P3** Draft categories list: "X remaining" instead of the yellow dots.
- **P4** The Drafted panel at the bottom of that list: its gems fill the container's width.
- **P5** "Your draft" (right panel): small card images in a grid with the hover card-back preview, as in the
  deck builder, instead of a list of names.
- **P6** Right panel name boxes: no big score number on the first draft screen (keep it on rewards).
- **P7** Card options: no category / race text under them.
- **P8** No separate Claim button: clicking a card claims it; no selected glow; cards rounded.
- **P9** Change basic units leaves the left list; it is only on the draft complete (Your Deck) screen.
- **P10** The bonus card offer is not shown automatically; it opens from the Your Deck screen; its Skip
  becomes Back, like the change basics screen.
- **P11** Card options bigger, less space between them.
- **P12** Change basic units: no "current" text on the type / race buttons.
- **P13** No selected glow around the new card.
- **P14** No before / after text under the cards.
- **P15** No Back button; the Change button centred.
- **P16** "Best of 5" (top right) becomes a settings cog that opens the in-game menu (leave, lobby... as
  Escape does).
- **P17** Your Deck (draft complete): Main and Extra deck separated by small sub headers.
- **P18** After confirming the deck, while waiting for the other player, the deck list fills the screen.
- **P19** No Unit / Spell / ... tags at the bottom of the draft complete screen.

## Plan
Work in parallel by area, each by its own agent, with no two agents on the same files:
1. Card face and widget (C1-C4 glow/round/back/flip API) - `src/ui/card/*`, `card_widget.gd`. First, since
   the others use its flip and glow settings.
2. Menus and play screens (M1-M9) - `src/ui/menu/*`, `main_menu.gd`, net session lobby/friends hooks.
3. Collection and card details (D3-D6, C5) - `card_browser`, `card_list_screen`, `card_inspector`, filters.
4. Deck builder and deck list (D1, D2, D7-D12) - `deck_builder`, `deck_list_screen`, `deck_facts`, deck data.
5. Flaky test (T1) - `tests/integration/qa/`.
Then the full suite, screenshots of every touched screen in `production/qa/evidence/2026-12-06-feedback/`,
and a design review against the designs and this list.

## Owner answers (6 Dec 2026)
- **Q1 Best of**: add Best of 9 and 11 (host offers 1, 3, 5, 7, 9, 11). Also remove the "List my lobby
  publicly" toggle: lobbies are for friends only for now (Steam friends-only lobby).
- **Q2 Join Game**: friends with live status through Steam rich presence (Hosting · Best of n, In a series ·
  Game n, Building a deck, Online); a hosting friend's row has Join. No public lobby list (Q1).
- **Q3 Captions**: the design wins on the Play, Online and Host screens: descriptions, eyebrows and footers
  are built as designed (data footers use real data: record vs bot, friends online, friends hosting).
- **Q4 Collection click**: left click does nothing (hover flips to the back; right click opens details).

## Defaults taken (no question needed)
- Hot-seat, Host LAN and Join LAN leave the menus only; their code stays (tests and dev drivers use it).
- Clicking the Open Seat box hosts the lobby with the chosen settings (if not hosted yet) and opens Steam's
  invite dialog; once hosted it reopens the dialog.
- The menus' footer follows the designs ("Logged in as <name> · v<version>").
- Deck descriptions are saved with the deck (empty by default), multi-line, up to 280 characters.

## Owner answers on the draft list (6 Dec 2026)
- **P15 dropped** ("an old request"): Change Basic Units keeps its Back button.
- **P16**: the "< Leave series" crumb goes; Leave series lives in the cog's in-game menu.
- **Rewards too**: P7, P8, P11 and P12-P14 also apply to the between-game Rewards screens (Draft a card,
  Choose your spoils, Change basics). P6's score number stays on Rewards.

## Outcome (6 Dec 2026)
Every item above is done (P15 dropped by the owner). Full gdUnit4 suite: 3088 / 3088 passing. Evidence:
`production/qa/evidence/2026-12-06-feedback/{card,menus,net,collection,decks,draft}/`. Nothing committed.

Decisions taken while building (review):
- Cards: corner 40/764 everywhere (`GiltCardFace.radius_for`); hover / selected / ready share one thin halo;
  selected keeps its small corner brackets; card backs set text up to 1.6x larger.
- Menus: new players still see Tutorial first in the main list; the cog's panels open centred; Versus Bot
  says "with your own deck or a draft" (no difficulty exists); Join Game drops "or enter a lobby code" (no
  codes); missing icons (bot, door-open) replaced by swords / users / play.
- Steam: rich presence keys need `docs/steam/rich_presence_localization.vdf` uploaded for the real App ID
  before Steam's own friends list shows the status text (the game reads its own keys already).
- Decks: stat chips name themselves on hover ("Fire", "Spell"); the builder's stats open over the deck
  cards; structure decks show their theme read-only in the description box.
- Collection: Clear filters keeps the search text and sort; Enter still opens details of the hovered card.
- Draft: "Your draft" hides while Your Deck shows the same cards; the starter deck-choice page keeps its
  0-0 scores (P6 names only the draft); confirm buttons stay where a choice is not a single offered card
  (Draft a card's category, Add a card's search list, Change basics, Remove).
- Fixed: the friends work made the game crash on quit (Steam signal lambdas outlived the script);
  `SteamBridge.shutdown()` runs from `main.gd` `_exit_tree`. Godot still logs a few leaked textures at exit
  (as in 0.8.6): harmless.
