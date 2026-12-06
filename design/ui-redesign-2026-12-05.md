# UI redesign: Gilt (owner, 5 Dec 2026)

Owner request: rebuild the entire UI to the new designs, very close to the design screens, changing only what
is needed to keep existing functionality (mostly on the field). Reusable, modular pieces (gold rules, borders,
flourishes, panels, modals, buttons, cards). Final design of the game: no shortcuts; thin, clean, neat gilt.

## Sources (outside the repo)
`~/Pictures/legion/`
- `screens/png/*.png` (1600x1000, same as the game viewport) and `screens/html/*.html` (Pencil exports with
  exact values; images embedded as base64). `giltlib.js` = shared tokens and builders (colours, fonts, card
  geometry on a 764x1080 master, panel/modal/rule/button recipes). `fieldlib.js`, `graphlib.js`, `cardlib.js`.
- `card-elements/card-parts/` card parts (PNG), `race-icons/` (beast, dragon, god, mage, monster, warrior),
  `type-icons/` (dark, earth, fire, light, lightning, physical, water), `card-reference/` two finished cards.

Screens: main-menu, field, card-list, card-details, deck-builder, deck-list, deck-select, draft-rewards
(choose your spoils), reward-screen (series rewards / draft a card), basic-units, draw-pile, settings,
customisation, statistics, host-game.

## Owner answers (5 Dec 2026)
1. Fictional systems: no season line. Player rank, card collection and coins ARE shown, with placeholder
   values (systems built later). No gems.
2. Card part colours (border, name banner, category lines) by category, like the existing colours:
   Unit and Basic gold; Spell green; Trap red; Power light blue; Fusion dark blue; Arcane purple; Spirit white.
3. Rewards between games: full-screen Series Rewards page as designed.
4. Fonts Cormorant Garamond and EB Garamond downloaded (OFL) into `legion/assets/fonts`.
5. God race icon: provided (`race-icons/god.png`). A unit with no Race: the grey pennant with no icon.
   A unit with no Type: the empty type container (dark circle) with no icon (owner, 5 Dec, later message).
6. Navigation: Collection = card list; Decks = a new deck list page (`deck-list.png`); clicking a deck opens
   the deck builder. No Codex tab for now.
7. Settings / host options the designs show that do not exist yet (resolution, turn timer, card text size,
   confirm end turn with AP left, Best of 7, structure decks, rewards None / Double picks): NOT shown; only
   existing options, laid out in the design's style.
8. CLAUDE.md show-don't-tell wins over design captions that only explain; text that carries real data stays.
   No rarity.

## Owner notes from the request
- New taller card art (1000x1500) fills the card; old square art (768x768) is cover-scaled and centred.
- Cards are composed of modular parts; icons dynamic; border / name / category lines change colour by
  category; units stay gold.
- Everywhere except the game field, hovering a card flips it to its back, which lists the effects/details
  (as in the design). The card-details tooltip is removed as a concept: details live in the side panel or the
  flipped back.
- Cards with an available effect or summon glow pale blue, not yellow.
- The left interaction prompt is decluttered: no card name (image only), no card description, smaller fonts
  (especially the title).

## Defaults chosen (told to the owner, not objected to)
- Screens without a design (tutorial, join game, lobby list, local play setups, credits, pre-series draft,
  series result, coin flip, in-game menu, privacy screen, chat, confirm dialogs) are built from the same kit;
  the pre-series draft uses the Choose Your Spoils layout.
- Field follows `field.png`; statuses, upgrade stamps, buffed stats, targeting, sacrifice mode, chat and
  spectators are added in the same style.
- Card parts recoloured from the PNG parts (no SVG needed).

## Outcome (5 Dec 2026)
Every screen is rebuilt in the Gilt style. Full gdUnit4 suite: 2919 / 2919 passing. Evidence (1600x1000):
`production/qa/evidence/2026-12-05-redesign/{menus,collection,series,field,kit}/`. Nothing committed.

### Shared pieces
- Kit `legion/src/ui/gilt/` (tokens, fonts, drawing helpers, panel, modal, buttons, select, check, slider,
  search, tags, chips, pips, rules block, stat box, top bar, tabs, side nav, logo, backdrop, avatar, medallion,
  theme) plus builder additions (segments, seat, field, icon button).
- Card `legion/src/ui/card/gilt_card_face.gd` (+ CardWidget): 764:1080, tinted parts per category
  (`tools/card_parts/build_card_parts.py` -> `legion/assets/art/card_parts/`), hover flip to the rules back,
  no tooltip, pale blue ready glow, status chips, upgrade seals, Set Card, Gilt empty zones.
- Fonts: EB Garamond is the body face everywhere (the house FontVariations), Cormorant Garamond italic for
  labels, Cinzel for headings. `tools/fonts/fit_symbol_metrics.py` keeps the symbol fallback from making
  lines taller.

### Decisions taken while the owner was away (please review)
Menus
- Top level: Continue series (when a save exists) / Play / Decks / Collection / Options / Quit; sub-levels
  PLAY (Tutorial, Host game, Join game, Play vs Bot, Hot-seat, Host LAN, Join LAN), DECKS (Deck builder ->
  the new Decks page, Card list, Statistics), OPTIONS (Settings, Customisation, Credits).
- Sub lines only where they carry data ("Best of 3 · Custom decks", "N saved decks", "148 / N cards").
- Best of 7 stays (the game supports 1/3/5/7). No rewards option on Host (it does not exist).
- Defaults in Settings resets everything except the statistics-sharing consent.
- Captions dropped (show, don't tell): host sub line, "First to win the majority", "Which decks players may
  bring", "Invite after hosting", the table explanation line, the lobby counts.
Collection
- First click selects, a second click (or double-click / Enter) opens details or the builder.
- One filter dropdown holds category, race and the transformed / disabled filters.
- Left out (no such thing in the game): "/ 30" deck size, ACTIVE badge, Play button, Auto-fill, "Edited"
  dates, deck-slot footer. Record / last played / recent games come from the player's statistics.
- Main and Extra deck are two sections of the deck panel. The deck builder pages its grid (2 x 4).
Series
- Deck select: Choose deck selects; READY sends it.
- Rewards are a full-screen page; the spoils page shows the offer of three. No rarity, no descriptor text on
  the category banners, no explanation sub lines; rules list shows only real rules.
- The opponent's picks left are not in the view: their status reads "Picking rewards" / "Done".
- The Remove / Change basic shortcuts beside the spoils are not built (the server accepts only the pick
  while an offer is pending).
- Reward rows are dark and gold as designed; the per-reward colours of 24 Nov tint the row icons.
Field
- "2 / 2 AP" text dropped (the gems show it). Opponent's turn reads "OPPONENT'S TURN"; the action area
  "Waiting…".
- Left decision prompt: "YOUR DECISION", the source card as an image only, short 15 px title (the card name
  and its joining word removed: "Choose a stance for X" -> "Choose a stance"; no closing full stop), answers
  as Gilt buttons / Type tiles, Skip as a quiet text button; hint lines removed.
- Pile browser lists Draw by cost (its order stays hidden); its "Order is hidden" caption is dropped.
- Trap prompts toggle reads "Trap Prompts · Usable / Always / Off" (the game's three states).
Card
- Fusion cost: the swirl gem without text; Spirit: the silver gem with the number; Arcane: gold gem "nA".
- Field tokens (compact): owner, 5 Dec 2026 (later message): "The cards on the field should have the name as
  well" -> a wide name banner above the badges (about 10 px on the board, shrinking then condensing for long
  names); no category line or pennant (as field.png). Defence units lie turned, numbers kept upright.
- Own face-down cards in the trap rows are the design's back-only Set Card (hover shows them in the panel).
- Old square art is cover-cropped from the centre; the new tall art fills the card.

### Known follow-ups
- Placeholders by owner ruling: coins (2,480), rank (Rank IV · Gilded), collection (148 owned; every card
  counts 3 owned), the avatar (card 20's art). Change them in `src/ui/gilt/player_profile.gd`.
- The old procedural card painters (CardLayouts tall/square layouts, CardFaceParts, CardStatBadge,
  CardJewel, CardTextLayout) are no longer used by the card face; a few tests and preview_facts still use
  parts of them. They can be removed in a later clean-up.
- The details panel's "Scroll for <sections>" cue (owner request L23, 5 Nov) is kept, restyled in Gilt; it
  is the one caption that may clash with the show-don't-tell rule: remove it if unwanted.
- Performance (Mac M3 Max, 1600x1000, Gilt UI): `perf_run.gd` avg 8.5 ms (117 fps), p95 9.4 ms, p99 21.3 ms;
  `qa_perf_soak.gd` avg 7.5 ms, p95 10.7 ms, p99 23.5 ms, "QA PERF OK" (no node growth). The probe used to
  stall between games (it only acted for the host's acting seat while the other seat still had to ready up);
  fixed in `tests/perf/perf_run.gd`.
