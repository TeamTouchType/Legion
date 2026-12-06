# UI feedback of 6 Dec 2026: shared brief for the agents

Read first: `design/ui-feedback-2026-12-06.md` (the owner's list M1-M9, D1-D12, C1-C5, T1, the owner's answers
and the defaults), then `design/ui-redesign-2026-12-05-agent-brief.md` (the kit, the card, the rules, tests and
screenshot procedure: everything there still applies EXCEPT what this file changes), then the root `CLAUDE.md`.
The owner wants this done fully and well: work to completion without questions, decide sensibly, note every
decision in your report.

## Changes to the old brief
- Evidence goes to `production/qa/evidence/2026-12-06-feedback/<your area>/` (1600x1000 PNG).
- New designs (6 Dec): `~/Pictures/legion/screens/png/{play,online,host-game,play-online,join-game}.png`;
  image-stripped HTML with exact values: `/private/tmp/claude-501/s/284471744846/scratchpad/html/
  {play,online,host-game,join-game}.html`. The originals in `~/Pictures/legion/screens/html/` embed the art as
  base64 (do not cat them; extract images with a short Python script into your own scratch folder if needed).
- Owner answer Q3: on the Play, Online and Host screens the DESIGN WINS over the show-don't-tell rule: build
  their descriptions, eyebrows and footers as designed (footers with real data). Elsewhere the rule holds.
- Adding a script with a new `class_name`: run `/Applications/Godot.app/Contents/MacOS/Godot --headless
  --path legion --import` afterwards so the class cache knows it (another agent may run it at the same time:
  if you then see a parse error about an unknown class that exists, run the import again).
- You MAY edit the kit (`src/ui/gilt/`) only where your section below says so.

## Who owns what (edit only your files, plus new files you create and the tests of your area)
1. **card**: `src/ui/card/*`, `src/ui/card_widget.gd`, `src/ui/ui_style.gd` (glow colours), the card tests
   (`tests/unit/ui/gilt_card_test.gd`, `card_*_test.gd`, `ui_final_card_text_fit_test.gd`, ...),
   `tools/card_parts/` and `legion/assets/art/card_parts/` (rebuild with the script if border art changes).
   Items C1, C2, C3. Make rounding and the thin bright glow the CardWidget default, so every screen gets it.
2. **menus**: `src/ui/main.gd`, `src/ui/menu/*` EXCEPT `card_list_screen.gd`, `src/ui/gilt/*` (new pieces
   and fixes), `src/ui/game/deck_select_view.gd` only for the host/invite flow if needed. Items M1-M9, Q1 host
   options (Best of 1/3/5/7/9/11 in `session_options.gd`; no public toggle), Q2 Join Game screen, C4 for the
   main menu fan (`menu_card_fan.gd`). Calls `SteamBridge.set_presence("online")` when the main menu shows.
3. **net**: `src/net/*` (incl. `steam_bridge.gd`, `net_session.gd`), `src/series/*` / `src/core/*` only for
   series length limits, `src/ui/widgets/series_*.gd` (scoreboard, medallion, results pips refit for 9 and 11
   games), `tests/integration/qa/*`, net and series tests. Items Q1 (friends-only lobbies, Best of 9 and 11
   valid everywhere), Q2 (rich presence + friends API below), T1 (the flaky test).
4. **collection**: `src/ui/widgets/card_browser.gd`, `src/ui/collection/card_filter_menu.gd`,
   `src/ui/menu/card_list_screen.gd`, `src/ui/inspect/card_inspector.gd`, `src/ui/collection/art_viewer.gd`,
   `card_info.gd`, `card_pips.gd`, `card_stat_box.gd`, `collection_ui.gd`. Items D1, D3, D4, D5, D6, D7, C5,
   C4 for the card details modal, and the grid side of D8 (in the deck builder the browser's cells grow to fill
   the wider space it is given, still 2 x 4 = 8 cards per page).
5. **decks**: `src/ui/deck_builder.gd`, `src/ui/collection/deck_list_screen.gd`, `deck_facts.gd`, the deck
   save data (wherever decks are stored, plus a `description` field that loads empty for old decks). Items D2,
   D8 (right panel), D9, D10, D11, D12, C4 for the deck list fan. Calls
   `SteamBridge.set_presence("deck_building")` when the builder opens.

## Friends and presence contract (net implements it; menus and decks use it)
In `SteamBridge` (src/net/steam_bridge.gd), all static, safe without Steam (then no friends, presence a no-op):
- `set_presence(state: String, data: Dictionary = {}) -> void`: state one of `"online"`, `"deck_building"`,
  `"hosting"` (data `best_of`, `lobby_id`), `"in_series"` (data `game`, `best_of`). Sets Steam rich presence
  keys so friends can read them (also `steam_display` / `connect` where Steam wants them).
- `friends() -> Array` of Dictionary, online friends first then by name:
  `{"id": int, "name": String, "online": bool, "state": String (as above, or "offline" / "other_game"),
  "best_of": int, "game": int, "lobby_id": int (non-zero when hosting a lobby we can join), "avatar": Texture2D
  or null}`.
- `friends_status_text(f: Dictionary) -> String`: "Hosting · Best of 3", "In a series · Game 2",
  "Building a deck", "Online", "Offline".
- `static var fake_friends: Array = []`: when non-empty, `friends()` returns it (dev drivers and tests).
- `join_friend(f: Dictionary)`: join the friend's lobby (through the existing NetSession join path).
- Lobbies are always Steam friends-only (owner Q1); the "public_lobby" option is gone.

## Done means
Every item of your area works, looks right next to the design (where there is one) and in the screenshots,
the tests of your area pass (updated where the look changed, behaviour checks kept, new tests for new
behaviour), screenshots of every touched screen/state are retained, and your report lists files changed,
decisions, test results and anything left.

## Round 2: draft screens (items P1-P19 in the feedback note, with the owner's answers at its end)
Evidence: `production/qa/evidence/2026-12-06-feedback/draft/`. Drivers: `src/dev/series_gilt_shots.gd`
(`-- <dir> draft` runs the draft series; `starter` the rewards between games) or a new one. NOTE: that driver
takes ~70 s alone and much longer while another Godot process is busy; its "crash with signal 11" AFTER
"SERIES GILT SHOTS DONE" is a known shutdown issue, not your bug.
Owners:
6. **draft**: `src/ui/game/deck_select_view.gd`, `src/ui/game/game_series_overlay.gd`, `src/ui/series/*` except
   `spoils_offer.gd`, `src/ui/widgets/draft_slots.gd`, `src/ui/game/game_details.gd` (only if it shows the
   draft), and `src/ui/deck_builder.gd` ONLY to move its deck card tile grid into a shared widget both use.
   Items P1-P6, P8 (draft side: no Claim button, claim on the offer's click signal), P9, P10, P16-P19.
7. **offers**: `src/ui/series/spoils_offer.gd`, `src/ui/widgets/basic_unit_picker.gd`,
   `src/ui/game/game_reward_panels.gd`. Items P7, P8 (offer side, and the rewards' own claim flow), P11,
   P12-P14, on both the draft and the Rewards screens.
Contract between them: `SpoilsOffer` gets `signal card_claimed(index: int)`, emitted when an offered card is
left-clicked (the draft and the rewards claim through it; no selection state, no selected glow); hover keeps
the thin hover halo and the flip to the rules back.
