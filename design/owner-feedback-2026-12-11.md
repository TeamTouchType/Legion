# Owner feedback, 11 Dec 2026

The owner's items verbatim, numbered, with the group that owns each (specialists A–E, see the brief). Status is filled
in as items land.

| # | Owner's words | Group | Status |
|---|---|---|---|
| 1 | You should be able to access the gem purchase screen from any menu that has the gems in the top bar, not just the main menu | C | Done (C): every GiltTopBar with gems (Decks, Cards, deck builder, Customise card, history, lobby builder) opens the shop over its screen, crumb names that screen, closes back to it; counts follow purchases |
| 2 | In the card list clicking on a locked card should bring up a modal confirming that you want to "buy this card" with the gem price, the gem price underneath a card should not be a button and not have the border/background, just the number and text icon, clicking on a card you own should open the customisation screen directly, unlock behaviour should be the same on deck builder, but customisation should not be available there. Buy a copy and customisation buttons should not be in the right click inspect modal at all. Do not allow buying additional copies from the main card list. | A | Done (A): locked click -> "Buy this card" modal (card, gem price, Cancel / Buy) in the card list and deck builder; plain price under locked cards; owned click -> Customise Card; no Buy a copy / Customise in the Card Details; no extra copies from the card list |
| 3 | We should have more of a wind up to the spin animation with a wind up sound, not just immediately start the spin after the button is clicked, also the spin should take longer and slow down slower. the spin again button should have the gem value below it not in it, and the 'done' should be on the left not the right | B | Done (B): 0.9 s wind-up with the owner's spin_windup, 7.06 s run with a long crawl, Claim/Done left, Spin again right with the gem price under it |
| 4 | The menu button top right of the menu screens should always have the quit to desktop option in it | C | Done (C): Settings, Credits, Quit to desktop on every menu screen's menu (main menu's "Quit" renamed); the deck builder asks about unsaved changes first |
| 5 | Do not unlock the basics by default | A | Done (A): Basic Units lock and are bought like any card (data free_categories empty); Structure / campaign / draft decks unaffected |
| 6 | Allow adding a new deck in the pre-game lobby deck select screen | C | Done (C): New Deck tile leads the Custom tab; the builder opens over the series (LobbyDeckBuilder), the session untouched; a saved deck comes back chosen |
| 7 | The timer stopwatch cursor should only be visible while the 'your opponent is choosing' prompt is active not it shold never appear on your opponent's turn | D | Done (D): the stopwatch shows only while the "X is choosing/responding" notice is on screen (after its 0.25 s appear delay, gone as it leaves); the opponent's turn alone keeps the plain arrow |
| 8 | The settings cog during a game should be replaced with a burger menu icon and update the close and chat buttons to the new style | D | Done (D): burger Menu button (field.png); the Chat button's unread badge and new-message bubble in the Gilt style; every in-game close button was already the Gilt round x (chat and lobby popovers restyled by the coordinator, kept) |
| 9 | on the rewards screen we can add a bit more space between the elements on the right so that the content takes up the full height of the pane | E | Done (E): the right panel's gaps grow into its free height (by weight, each capped), the chosen cards keep their size; full height once two rows are chosen |
| 10 | I've added art for the new cards, please add them to the game (legion/assets/art/cards/236, 244, 251, 252 .webp) | E | Done (E): 236, 244, 251, 252 imported (VRAM + mipmaps like the rest); on faces, details, card list |
| 11 | Like with atk/def modifications we list the source in the details pane, we should do the same for cost modifcations | E | Done (E): cost changes listed by source under the Cost box (pane and Card Details modal), e.g. "Magical Council -1 AP" |
| 12 | Shen the world dragon makes the little bounce and sound like his defense position effect procs even when he's in attack mode | D | Done (D): the effect no longer triggers at all in Attack Stance (no bounce, cue or log line); Defence Stance unchanged |
| 13 | The timer sound effect should only play after 30s of inactivity (not clicking a button) the first time or if they haven't moved their mouse in 15s, and then every 15s after that if the inactivity continues | D | Done (D): first tick at 30 s without a click or 15 s without a mouse move (whichever first), then every 15 s while idle; a click resets both, a move resets the mouse count |
| 14 | the art preview on the right panel details we should align units with the top of the frame to see their head, spells/traps/powers should remain centered | E | Done (E): units' art strip starts at the art's top; Spells/Traps/Powers keep the upper-middle crop |
| 15 | In the saved series modal from the min menu, when you delete a series/campaign it shouldn't say delete series in that modal it should say abandon | C | Done (C): Abandon button (flag icon, tooltip) and "Abandon series?" / "Abandon campaign?" with Abandon; the list stays open |
| 16 | We're still getting the bug where sometimes after leaving an online lobby, ... (owner, when asked: "Next join hangs") | coordinator | Done, needs a Steam test: the host closes a departing member's Steam connection as soon as Steam's lobby reports them gone (a stale connection from the same player blocked their rejoin to the same lobby); with the earlier per-lobby port and immediate close. ENet: 13 leave/rejoin orders connect |
| 17 | we need a close button on the gems purchse screen | C | Done (C): round x last in the shop's bar |
| 18 | a selected hand card should not stay large in your hand, it should only be the hovered card that is large, and the selected one just keeps the pulsing corners | D | Reverted by owner (11 Dec 2026: "selected cards in the hand should remain large with the buttons available to be clicked"): a selected hand card stays lifted with the hand spread round it and its action row shown |
| 19 | The on leave hedcer background is a different colour to the designs, it seems more red than dark brown? | E | Done (E): On Leave now the design's dark brown; the other four design ribbons re-sampled to the design too |
| 20 | The number by extra deck on the your deck screen after a draft should not be blue | E | Done (E): Extra deck count in the same light gold as Main deck (modal, wait page, draft panel) |
| 21 | Also on that screen the spread button is too close to the close button | E | Done (E): 14 px between the chart button and the close button |
| 22 | also the draft icon in the campaign menu is a bit small it should be bigger ("when you start the draft then go to the menu") | coordinator | Done: the three-card fan is drawn larger in the map's top bar (27 px, was 20) and on the Draft room badge and legend (0.66 of the badge, was 0.5) |
| 23 | (Go to Recovery button) This button should not have the red border but instead the top and bottom glow should be red when it's a warning | coordinator | Done: no rim; FieldButton.set_warning tints the line art and its pulse red |
| 24 | for those icons can we make sure each one in the top bar has a round container with the dark background and light border like we use elsewhere | C (menu bars), D (game strip) | D (game strip) done: Chat, Appendix and the burger Menu are round (GiltRoundButton's circle via FieldButton.round_tool), lit while their popup is open, badges kept |
| 25 | when you complete a room in the campaign we use the destroy sound effect, we should instead use more of a whooshing crackly burn sound | coordinator | Done: room_burn (owner's take 4) plays as a completed room burns |
| 26 | (#18 follow-up: the selected card's action row while it is not hovered) it should hide until you hover it | D | Reverted by owner (11 Dec 2026: "selected cards in the hand should remain large with the buttons available to be clicked"): a selected hand card stays lifted with the hand spread round it and its action row shown |
| 27 | If you hover a card in your hand and then quickly hover a card on the field, the hand cards don't return to their resting state | D | Done (D): a hover that jumps straight from a hand card to a field card now closes the hand (it was never told: the hand card dropped while it was still the hover); and every frame the hand settles any card left grown and closes the spread whenever no hand card is hovered |
| 28 | (Quit from a menu screen without asking?) yes you should always as to quit | coordinator | Done: every Quit to desktop (menu screens, main menu, campaign map, window close, in-game with nothing to forfeit) asks "Quit to desktop?" Quit / Cancel; a live series keeps its own save/forfeit question; a second window close while it is up quits |
| 29 | when selecting multiple cards for a card like plan b, we should not highlight them with the corners we should highlight them with the blue glow | coordinator | Done: CardWidget.picked draws the steady blue glow (no corners, no target frame) in the hand, on the field and in the card list |
| 30 | after the coin flip when the duel actually starts there is a smash sound effect, I don't like it, we should replace it with a better sound | coordinator | Done: coin_land (a short ding, owner's take 3 of the second set) plays as the coin lands, replacing the impact thud |
| 31 | We also want to add more upgrade options, the csv of them is here (design/data/upgrades-2026-12-11.csv), can you add them and add new seal art for each of them | F (rules), G (art) | Rules done (F): the 13 CSV upgrades in data/card_upgrades.json (names, Effect text verbatim, icon, colours, restrictions) and in the engine, each once per game with its seal dimming; restrictions applied to every offer (series rewards, rest site, bot), campaign-only ones only in campaign rooms; Empower now duel-long. Art done (G): 13 new round wax seals (assets/art/upgrades/stamp_<key>.png, tools/gen_upgrade_seals.py), each in its CSV colour with its icon; mipmapped for the ~21 px card size |
| 32 | on the seals we should remove the flag bits that hang off them, they should just be a circle wax seal style | G | Done (G): no ribbons in the art or the drawn fallback; seals sit and stack where they did (card faces, hover, rules back, rewards / rest roll) |
| 33 | i got a holographic and in the customisation screen it had a little rainbow circle on the card, I don't like that let's remove it, same if it is on gilded/foil | H | Done (H): no finish dot on any card for any finish (it was the deck builder deck copies' badge); the card's own finish shows the variant; dots stay beside variant names (customise tile captions, variant picker) (finish_no_card_dot_2026_12_11b.png, finish_no_card_dot_deck_builder_2026_12_11b.png) |
| 34 | playing a bot when you choose there deck should not count towards card progress or gems, make sure the tooltip thing says so | H | Done (H): a Versus Bot series with "Choose the bot's deck" on counts no card mastery (plays, wins) and pays no gems (no post-game gem screen); the warning reads "You will not earn gems or card progress from this duel"; a bot-picked deck, campaign and online unchanged (bot_chosen_deck_tooltip_2026_12_11b.png) |
| 35 | the little tick sound that plays when you collect gems should be louder | coordinator | Done: the gem count's tick on the post-game screen plays at -2 dB (was -9) |
| 36 | given everything you know about the game can you come up with a few logos we can use as the desktop icon any way you like | coordinator | Done: the owner chose Gilded monogram 2. legion/assets/icon/ holds the macOS icon (1024, Apple grid, transparent corners), the Windows .ico (16-256) and the 256 px window icon; set in project.godot and both export presets |
| 37 | the music in the game is quite loud, having the setting on about 15 is comfortable, can we make whatever that volume is be the max volume | coordinator | Done: the music slider's 100 now plays at the old 15 (Music.MAX_GAIN 0.15, about -16.5 dB); default 80; a saved volume is converted once so it sounds the same |
| 38 | also I run the sfx about about 50, can we make whatever that volume is the default at 80 as well | coordinator | Done: Sfx.MAX_GAIN 0.625, default 80 = the old 50; saved settings converted once (same loudness) |
| 39 | (Buy this card modal) Why does it feel like these buttons are not centered correctly | coordinator | Done: a two-button confirm's pair is centred and both buttons share one width (the footer was right-aligned) |
| 40 | the progress bar for a tier when it's empty blends into the background too much, it should be a darker grey | coordinator | Done: CustomiseParts.Bar track is a neutral grey #47433E (was #2A221A) |
| 41 | Removing a card from your deck should animate it fading and growing to the left similar to the add to deck animation | J | Done (J): the removed copy (wearing its variant and lock) grows to 1.5x, drifts 110 px left towards the card list and fades over the add's 0.34 s (FLY_TIME, same eases), then frees itself; the deck drops the copy at once, so the count, quick removals and Undo stay exact; deck_remove sound kept; reduced motion removes instantly (deck_remove_anim_*_2026_12_11b.png) |
| 42 | the price of a unit should go up by 50 for every copy you have | I | Done (I): CardCollection.buy_price(id) = base price + 50 (data prices.buy_unit_step) per copy owned for every unit category (Basic Units, Units, Fusions, Arcanes, Spirits); Spells/Traps/Powers stay at their base. Every price shown and charged uses it: price under a locked card, Buy another copy modal, Customise Card BUY A COPY (refreshes with a gold pop after each buy), Buy missing total (each missing copy at its own rising price, and the loop charges exactly that) (buy_modal_unit_owned_one_, buy_modal_centred_price_, customise_buy_price_owned_two_, customise_buy_price_after_buy_, deck_list_buy_missing_only_*2026_12_11b.png) |
| 43 | basics should cost 50, 1 costs should cost 100, 2 costs should cost 200 three costs should cost 300, 0 costs should cost 150, 1 rune should cost 150 2 rune 200 3 rune 300 4 rune 350 fusions that have the 20 atk material should cost 350 and regular fusions should cost 250 spirits should cost their cost * 100 | I | Done (I): CardCollection.base_price(id) from data prices.base (rule named by base_price_rule): Basic 50; Units/Spells/Traps/Powers by AP 0=150, 1=100, 2=200, 3=300; Arcanes by runes 1=150, 2=200, 3=300, 4=350; Fusions 250, 350 with a "Unit with 20 or more ATK or DEF" material (7 cards); Spirits cost x 100. Every collectible card is priced by a rule (test), none by the fallback |
| 44 | on the deck list right pane, any missing cards for a deck should not be individually purchasable in that right pane, just have the buy missing option, and let them purchase individually in the deck view | I | Done (I): the Decks page preview lists each missing card with its count only, Buy missing (rising total) stays; per-card chips removed (MissingStrip.buy_one, DeckListScreen.buy_one, OwnershipUi.BuyChip); single copies are bought in the deck builder (deck_list_buy_missing_only_*2026_12_11b.png) |
| 45 | on the card list (including deck view) when a card flips to show the effect, the locked icon and dark overlay should flip with it so they can see the effects clearly | I | Done (I): the lock seal narrows with the face as the card turns and the dim eases off, gone by edge on; the rules back is clear and undimmed; both return with the front (CardWidget.flip_changed, OwnershipUi.LockBadge.follow_flip); card list and deck builder grid (locked_card_flipped_clear_*2026_12_11b.png) |
| 46 | we don't need the confirmation dialog for unlocking a card, just unlock it with one click | I | Done (I): a click or Enter on a locked card in the card list or the deck builder buys its first copy at once (card_buy, gems flying, the count rolling down, the lock popping off); short of gems: deny, the card and the top bar's gem count shake, price already ember (deck builder: the reason in its status line). The deck builder's Buy another copy (an extra copy, price rising) keeps its confirm: coordinator's call, to ask the owner (one_click_unlock_*2026_12_11b.png) |
| 47 | in the dev build in the card list/deck builder if you hold backtick and click on a card it should remove all copies of it and reset all unlock progress (make sure this is not exported in the playtest and live builds) | K | Done (K): dev build only (DevMode, the dev window's gate: editor or a "-dev" executable; the handler returns before reading the key in playtest/live): backtick + click on a card in the card list, the deck builder's card list or its deck cards runs CardCollection.dev_reset (every copy, plays, wins, tier, so its borders and icon, chosen border back to Standard, its variant choices in saved decks) instead of the click (no buy, customise, add or remove); a DEV toast names the card and what went; the reset survives the cloud merge (per-card reset count) (dev_card_reset_2026_12_11b.png, dev_card_reset_deck_builder_2026_12_11b.png) |
| 48 | playing a card in draft you have not unlocked should not get you progress on that cards tier upgrades | K | Done (K): plays and wins count only for cards with a copy owned (CardCollection.earns_mastery inside record_play / record_plays / record_win), in every mode: draft, and also Structure and campaign decks (coordinator's reading, to confirm with the owner); the tier-up notice never announces an unowned card; progress already earned stays |
| 49 | add two skippable splash screens, the legion logo nice and big on a dark textured background, then one for the team touch type logo, and if you can animate it so that the keys click one by one in quick succession with a key clicking sound effect, make clicking on the screen or slicking escape progress to the next screen | L | Done (L): SplashScreens at a normal launch before the main menu: LEGION (GiltLogo block at 176 px, tagline and rule) on the leather backdrop, fade in, a warm shimmer across the gilding, ~1.8 s hold, fade out; then the three TTT keycaps press one after another 0.15 s apart, each with key_click at its own pitch, and TEAM TOUCH TYPE (Space Grotesk, light grey) fades in under them; hold, fade to black, the menu fades in. Click, Esc, Space, Enter or a gamepad button moves on at once. Scripted runs, tests, driver args, --bot/--host/--join and a Steam invite at launch skip them (splash_*_2026_12_11b.png) |
| 50 | on this final screen you should be able to close the modal so that you can view the final game board/log etc but shouldn't be able to activate any cards or anything, just read the log/inspect cards/piles etc, then they can use the menu to return to game (make sure the options are white not red if the game is over) | M | Done (M): the series result has the Gilt round x (top right, as GiltModal) and Esc closes it (panel_close, a short fade; nothing sent, so an online opponent sees no change); behind it the last game's final board, read-only (GameScreen.reviewing): hover, right-click inspect, the pile browser and pile list, the log and both right-pane tabs work; no ready glows, action row, phase / End Turn, duel controls (Sacrifice, Trap prompts), turn clock, idle tick or prompt, and keys act on nothing; the engine already refuses every command after the series ("The series is over.", now tested). The game menu after the series: Results (trophy, reopens the result with Save deck / Main menu), Settings, Main menu, Quit to desktop, all plain ivory, no Concede or red group (Quit keeps its standing confirm). Bot, online and spectators alike; campaign fights never show this modal (their own flow, unchanged) (series_end_modal_close_, series_end_board_after_close_, series_end_board_card_details_, series_end_board_pile_browser_, series_end_menu_, series_end_results_reopened_*2026_12_11b.png) |
| 51 | in the menu popover we have on the main menus, instead of credits we should have a return to menu button, and the credits button should be added to the bottom of the settings modal | N | Done (N): every menu screen's menu reads Settings, Main menu, Quit to desktop (Main menu hidden on the main menu's front page); Main menu goes to the front page the way the screen's own way back does (Main.return_to_menu), after the deck builder's unsaved-changes question; Settings' foot has Defaults and Credits (centred pair), Credits opens in Settings' place and closes back to it (menu_popover_sub_screen_, settings_credits_button_, credits_from_settings_*2026_12_11b.png) |
| 52 | we also need to add a more fancy unlock sound when you unlock a card for the first time, we play the gem sound but we need a sparkle clink sound too and a little unlock icon animation | O | Done (O): a card's first copy (card list and deck builder, one click) plays the gem sound at the click and the owner's card_unlock clink (Sfx "card_unlock", legion/assets/audio/sfx/card_unlock.wav; fallback mastery_tier) as the lock opens, when the gems land. OwnershipUi.UnlockFx (0.8 s): the seal tenses, the shackle springs open about its hinge (the Gilt lock icon split and swung, no new icon) with a bounce, a gold bloom and a star glint on the rim, the clink's strike landing on the snap; the dim lifts with a soft fade and a light flash; seven gold glints (the spin's CardSpinFx.sparkle) burst over the card and twinkle out; the open seal floats up and fades. Later copies: the gem sound only. Reduce motion: the clink, the lock shown open and the dim fading over 0.2 s, no movement or glints. The deny shake is unchanged After 0.8.23 (owner: "when the card is hovered and they click it the darkening effect and lock should quickly fade in then unlock then fade out"): a hovered card (turned to its rules back, no dim or seal) first turns to its front over 0.2 s (0.12 s if only part turned) with the dim and the shut seal fading back in, then the same unlock with the clink moved later by that lead-in, then the fade-out; if the pointer is still on it the card turns back to its rules (hover kept). Reduce motion: the card turns at once, the seal and dim fade in, then out, no movement (card_unlock_anim_hovered_before_, _fade_in_, _lock_back_, _lock_opening_, _sparkles_, _after_ (+ _zoom) *2026_12_11b.png). (card_unlock_anim_before_, _lock_opening_, _lock_open_, _sparkles_, _float_, _after_, _deck_builder_, _reduce_motion_ (+ _zoom / _seal close-ups) *2026_12_11b.png) |

Also in this build (coordinator, 11 Dec 2026, before this batch): lobby and chat popups in the Gilt design, agent runs
start silent, Steam leave-then-join fix (per-lobby virtual port, sessions close at once), crash hardening (CardInfo
clears children safely), the variant picker's hovered card no longer slides.

## Decisions log
- 2026-12-11 (G, #31/#32): the seals are rendered, not AI-generated: this session had no image-generation tool
  loaded (no ToolSearch), so tools/gen_upgrade_seals.py builds each one from a height field (pooled wax rim with an
  irregular edge, pressed face with squeezed-up lip, border ring, bead border, embossed glyph) under one light, one
  set and one size: the "consistent style, set and lighting" is exact, and it can be re-run for a new upgrade. Glyph
  reads: Innate "Support" = a classical column (the card that holds the deck up from the first draw; the old dawn sun
  dropped), Economy a cut gem, Vitality a heart, Empower a sword, Tag Team two companions, Supplies a braced crate,
  Elemental a rainbow on rainbow-marbled wax, Cursed Idol a skull on dark purple, Dead Mans Switch a lit bomb on
  fire-gradient wax, Magic Shield a shield with a sparkle on pale blue, Dimension Traveller a portal swirl on two
  marbled purples, Gold Stash a coin pile on shiny metallic gold, Replay two chasing arrows on grey. Innate's gold is
  a deeper honey than Gold Stash's bright metal so the two golds stay apart. The art's colours were tuned by eye; the
  data `colours` (F) drive only the drawn fallback.
- 2026-12-11 (G, #32): a used seal is now darker grey (lightness x0.62, was x0.85) so a spent seal never reads like
  the grey Replay or pale Magic Shield seals. The rules back's upgrade ribbons now carry the upgrade's own seal in
  place of the generic up-arrow (graphics over text, ties each ribbon to its seal on the face). The upgrade roll's
  choices keep their 148 px columns: a long name (Dead Mans Switch, Dimension Traveller) wraps to two lines and the
  other two titles keep the same height so the effects stay level; the roll's gaps were trimmed (48/46 -> 36/40) as
  the third choice touched the right panel at 1600 px wide.
- 2026-12-11 (F, #31): upgrade keys (stable, lowercase; seal art at legion/assets/art/upgrades/stamp_<key>.png): innate, economy, vitality, empower, tag_team, supplies, elemental, cursed_idol, dead_mans_switch, magic_shield, dimension_traveller, gold_stash, replay. Each entry in legion/data/card_upgrades.json carries the CSV's `icon` (e.g. "Friendship seal") and `colour` (CSV word) plus `colours` (hex list, 1 colour or 2+ for Rainbow / Explosion / Nether / Coin) for the fallback drawing.
- 2026-12-11 (F, #31): Effect text is the CSV's verbatim, including "your Unit's on the Field", "it's category" and
  "this cards effect" (question for the owner: fix to "Units", "its", "card's"?). Keyword highlighting is the game's
  automatic one (+1 AP, +10 HP, +4 ATK, 6 Poison, Unit, Fusion, Type on the card back).
- 2026-12-11 (F, #31): Tag Team is the player's pick from the Draw pile (shown, as the Tag Team Units' searches), never
  random: a Unit (Basic, Main or Extra Deck) takes any Unit card, a Spell a Spell, a Trap a Trap, a Power a Power.
  Nothing of that category in Draw: the usual "Tag Team: no legal target." notice. Supplies discards the player's pick
  after drawing (the "Draw a card, then discard a card" cards' prompt).
- 2026-12-11 (F, #31): Elemental counts as any Type for a Fusion's material check (Type, "X or Y" Types, "with a Type",
  "of the same Type"); it is spent by the first Fusion it is a material of, whether or not its Type was needed (the
  wording: "the first time this Unit is used for a Fusion"). Race requirements are unchanged.
- 2026-12-11 (F, #31): Cursed Idol fires on a Tribute (Fusion, Arcane, Spirit; from the Field, Hand or Spent), not on a
  Sacrifice; the 6 Poison is optional (Skip) on any Unit on the Field, chosen by the Idol's controller; skipped, the
  upgrade is still spent (it was Tributed).
- 2026-12-11 (F, #31): Dead Mans Switch fires only when the Unit is destroyed by an attack on it, and destroys the
  attacker (an effect destruction, so Magic Shield or Shield can still save the attacker). Destroyed by an effect, or
  in a tie that already destroyed the attacker, it stays unused for a later time.
- 2026-12-11 (F, #31): Magic Shield: "would be Destroyed, it is not": checked after every other save (an immunity,
  Shield, a Man's Best Friend), so it is only spent when it is the save; never against the card's own effect ("Destroy
  this Unit: ..." costs would otherwise eat it and cancel the effect). Any card (set Traps too, named only to their
  owner). The battle preview and the bot's forecast count it as a save.
- 2026-12-11 (F, #31): Dimension Traveller: Exhausted -> the bottom of Spent instead (any route: an effect, a Spirit or
  Hand material, a used card), named only to its owner when it came from a hidden pile.
- 2026-12-11 (F, #31): Gold Stash: +25 campaign Gold, paid with the fight's result (`gold_gain` in the match; lost if
  the fight is lost, as the run ends). Replay: the activated effect (a Spell's, Trap's, ability's or triggered effect)
  resolves once more right after it, choices asked again, no cost and no response window; a declined or negated effect
  leaves it unused; offered only on cards that have such an effect (a vanilla card would hold a dead seal).
- 2026-12-11 (F, #31): upgrades are not card effects: they open no response window (nothing negates them) and fire
  even when the Unit is Debilitated or Unit Effects are locked. Empower's "permanently" now lasts the whole duel (the 3
  Dec 2026 rule for "permanently"); it used to end when the Unit left the Field.
- 2026-12-11 (F, #31): restrictions live in the data (`extra_deck`, `not_on`, `units_only`, `campaign_only`,
  `needs_effect`); campaign-only is about where an upgrade is offered, so a campaign copy keeps Gold Stash / Replay when
  duplicated. The Series view marks each deck copy `upgradable` for the pickers (the rest site's Upgrade medallion
  greys when nothing can take one). The bot values each new upgrade in its deck score.
- 2026-12-11 (B, #3): wind-up is 0.9 s (strip eased back 0.34 of a card and trembling, pointer drawn in with a climbing
  gold shimmer); the owner's 0.6 s spin_windup starts 0.3 s in so its peak lands on the release (spin_start); a longer
  cue would start further in. SKIP from the wind-up cuts the cue (new `Sfx.stop`). Run 6.4 s on a drag/friction curve
  + 0.5 s settle (7.06 s total, was 4.86 s); landing moved to 50..56 cards so the release is as fast as before. The
  final card can take ~1 s to crawl past when the strip stops just short of centre: kept, it is the "slow down slower"
  the owner asked for. The price under SPIN AGAIN turns red only when gems are short (the other block reason, a
  non-collectible card, can't reach this screen).
- 2026-12-11 (A, #2): the confirm is the game's ConfirmDialog (BuyCardDialog): eyebrow "Collection" / "Deck builder",
  title "Buy this card", the card (208 x 312, rises in), the gem price under it, Cancel / Buy. Cancel holds the keyboard
  focus so a stray Enter never spends gems. Short of gems: Buy disabled with "Not enough gems." as its tooltip and the
  price in ember (no extra caption, show-don't-tell); a "get gems" shortcut was left out (group C's gem shop work).
- 2026-12-11 (A, #2): deck builder, extra copies: an add refused because every owned copy is already in the deck opens
  the same modal titled "Buy another copy" (the owner barred extra copies only from the main card list; a deck needs a
  way to get the copy it lacks). Buying never adds the card by itself; the next click adds it. "Buy missing" for an
  incomplete deck stays. The Customise Card screen keeps its own BUY A COPY (the screen the owner asked to sell copies).
- 2026-12-11 (A, #2): in the card list Enter now does what a click does (buy / customise), so keyboard inspect moved to
  I (both grids); right-click unchanged. Transformation-only forms: a click does nothing (plain pointer).
- 2026-12-11 (A, #5): existing players' custom decks holding Basic Units they never bought now show as incomplete
  ("Buy missing" fixes them); a copied Structure deck needs its basics bought too. The Basic filter is still off by
  default in the card list and deck builder (owner D1, 7 Dec), so a new player has to light Basic to find and buy them:
  question for the owner whether Basic should now show by default.
- 2026-12-11 (D, #7): "the prompt is active" read as the wait notice being on screen (WaitNotice.shown: after its
  0.25 s appear delay, not while it leaves), so cursor and notice come and go together; it covers "X is responding"
  (an opponent's Trap response) too, the same notice. Spectators still never get the stopwatch.
- 2026-12-11 (D, #8): the strip's Chat, rules book and Menu were already the field.png Gilt tools; "chat button" read as
  its old glossy gold unread coin and the old house-style new-message bubble, both now Gilt (dark disc / plate, thin
  gold line, pale gold count, Lucide chat icon). The bubble's "NEW MESSAGE" tag is gone (show, don't tell); "+n MORE"
  and "SPECTATOR" stay. No old-style close button was left in the game's popovers (all GiltRoundButton x).
- 2026-12-11 (D, #13): a key press counts as a click (keyboard players); pointer moves under 1 px are jitter, not
  movement. Once idle by the click count, moving the mouse does not stop the ticks (only a click does); idle by the
  mouse count alone, a move ends the stretch.
- 2026-12-11 (D, #18): the selected card's action row follows its card (above the grown card while hovered, above the
  resting card otherwise, with the card's own ease). For keyboard play the Tab-focused card counts as hovered (it
  grows), and drops once the mouse moves.
- 2026-12-11 (D, #12): no other card had the same false trigger (a trigger whose whole effect is one condition was only
  Shen and Grandmother Kaya, who was already filtered).
- 2026-12-11 (D, #24): the match strip's round tools stay Buttons (FieldButton.round_tool: tool()'s states with a
  circular stylebox) rather than becoming GiltRoundButtons, so GameMenu.hold_lit, the chat unread badge and the
  spectator count chip work unchanged. The hidden text "Lobby" button (L12: View lobby lives in the menu) is untouched.
- 2026-12-11 (E, #9): read as the right panel (the coordinator's brief). Gaps grow by weight and each stops at a most
  (header gaps 14-26 px extra, the players stay a pair, the most above Chosen: +60) so a sparse panel does not float
  its elements apart; with two rows of chosen cards the content reaches the panel's foot, with fewer the rest stays
  below. The compact dial / rows of 10 Dec are kept (spacing only). Campaign panel: the gap under the HP grows +20 at
  most. If the owner meant the left list, say so.
- 2026-12-11 (E, #10): 35 earlier card arts (189-235) had been imported lossless without mipmaps, against the import
  spec of design/card-redesign-2026-10-18.md; all 239 now import VRAM-compressed with mipmaps, held by a test.
- 2026-12-11 (E, #11): cost sources come from the engine (GameCore.cost_parts): Powers/Units giving cost flags by name,
  this-turn changes "(this turn)" or "(until your next turn ends)", permanent ones "(permanent)"; a change recorded
  before sources were kept reads "Effect". Shown with the ATK/DEF changes in the same list (no extra caption).
- 2026-12-11 (E, #19): sampled the design's Ribbon Headers sheet: edge bars as drawn, ribbons set so 82 % over the
  dark back gives the design's pixel. On Leave a85a4a/622d24 -> 8e5e3e/4e3424; Summon, Start of Turn, Once Per Turn
  and Ongoing moved slightly to match (Once Per Turn was the most off, redder); the non-design colours are unchanged.
- 2026-12-11 (E, #21): "spread button" read as the deck composition chart button beside the close button.
- 2026-12-11 (C, #1): the main menu keeps opening the gem shop as its own screen (Main); every other bar with the gems
  opens the same shop over its screen (GemShopScreen.open_over: fades in and out, its crumb names that screen, the screen
  underneath keeps its state, its keys are held off). The post-game gem pill is not a menu top bar (the screen claims and
  leaves by itself) and the campaign bars show gold, not gems: neither opens the shop.
- 2026-12-11 (C, #4): one wording everywhere, "Quit to desktop" (the in-game menu's and the campaign map's), the main
  menu's menu included (was "Quit"; the main list's big Quit item is unchanged). From a standalone menu it quits as the
  window's close button does (Main.quit_to_desktop: a live online series asks first); the deck builder asks its
  unsaved-changes question first. No new confirm on plain screens, as the main menu's Quit. The dropdown is 270 px wide
  (the campaign map menu's) so the label has the same air as the others. The post-game cog (in-series, opens Settings
  directly) is unchanged.
- 2026-12-11 (C, #6): the Host Game lobby only chooses Custom decks / Draft (there is no deck list there), so New Deck
  lives on the deck stage before the first game ("Choose your deck", deck_select_view.gd), first on the Custom tab like
  the Decks page's. The full deck builder opens as an overlay page over the game screen (LobbyDeckBuilder, z 106: above
  the series page and pause veil, under the in-game menu, chat and dialogs) instead of navigating away, so the
  GameScreen, its SeatClient and the NetSession are never touched or freed; the game screen's own input is switched off
  while it shows (its shortcuts would act on the page beneath) and restored after. Steam presence stays the session's.
  The builder's bar reads NEW DECK (no Decks / Cards tabs, which would leave the series) and its crumb names the stage.
  A saved deck that can be played (non-empty, owned) comes back selected with READY lit; nothing locks in by itself.
  Not offered once locked in or to spectators. If the series ends meanwhile the page goes with the game screen.
- 2026-12-11 (C, #15): the series confirm moved from Main into the main menu (as the campaign's), so abandoning keeps
  Saved games open without the row (closes when empty). Eyebrow "Series", title "Abandon series?", no body text, buttons
  Cancel / Abandon (danger). The row button uses the in-game Abandon flag instead of the trash can.
- 2026-12-11 (C, #17): the shop keeps its back crumb (as every Gilt screen) and also gets the modals' round x, last in
  the bar after the menu button; both close it.
- 2026-12-11 (C, #24): GiltIconButton gains `ringed` (drawn like GiltRoundButton: 36 px, #0D0B0Acc fill, gold line
  warming on hover, parchment icon warming to gold; icons keep their size: 20 px, the draft fan 27 px). MenuCog is ringed
  by default; the post-game cog is not (its pill is already the round container). The in-game top strip (group D) is
  untouched; the series pages' chat and appendix tools are ringed where game_series_overlay.gd creates them.
- 2026-12-11 (D, #27): root cause: the hover moving from a hand card to a field card dropped the hand card while it was
  still the hover, so the hand's re-layout saw no change and the spread stayed open; nothing else re-laid it out. Fixed
  at the source (GameHoverController.set_hover tells the hand after the switch) plus a per-frame safety net
  (settle_hand) so no exit path can leave the hand spread or a card grown.
- 2026-12-11 (D, #26): "hide until you hover it" also covers keyboard play: the Tab-focused card counts as hovered, so
  its row shows. Several older tests selected a hand card without hovering it and expected the row; they now hover it
  first, as a real click does.
- 2026-12-11 (H, #33): the "little rainbow circle on the card" was OwnershipUi.FinishChip placed top-centre on each
  deck copy in the deck builder (DeckCardGrid.Tile); removed there. FinishChip now only labels a variant beside its
  name in the variant picker; the customise screen's square swatches beside tile names stay (labels, not on a card).
- 2026-12-11 (H, #34): the owner's "tooltip thing" is read as the ember warning beside "Choose the bot's deck" (there
  is no hover tooltip on the check); its text grows from "You will not earn gems from this duel" to "You will not
  earn gems or card progress from this duel" rather than adding a second, duplicate hover tooltip. Mastery is gated in
  StatsObserver.counts_mastery (Series.bot_deck_pick, so it follows a saved and resumed series too); gems were already
  gated by SeriesGems.pays_view, so no post-game gem screen shows.
- 2026-12-11 (owner): keep the script-rendered round wax seals (tools/gen_upgrade_seals.py) rather than AI-generated ones.
- 2026-12-11 (owner): mastery never counts for cards the player has not unlocked, in every mode (draft, campaign, Structure decks): "that's right".
- 2026-12-11 (J, #41): the add has no reflow animation (the deck's grid snaps on add too), so the remaining cards still close the gap at once on a removal while the leaving card covers the place it left; animating the grid's reflow would be a separate change to both paths. The leaving card is an overlay copy, not the deck's own tile, so a run of removals or an Undo mid-animation never meets a half-gone card.
- 2026-12-11 (I, unit price step): "unit" read as every unit category (CardDB.is_unit_category: Basic Units, Units,
  Fusions, Arcanes, Spirits), so Extra Deck units rise too; Spells, Traps and Powers stay flat at their base. The step
  counts every copy owned (any finish, bought, spun or granted), so you pay the price of the copy you are buying.
- 2026-12-11 (I, price table): read from the card data. AP cost: none above 3 today; above 3 would cost cost x 100.
  Domain Tesseracts (Powers, 1 AP) cost 100. Runes are an Arcane's `cost` (the sheet's Tribute Materials); none above
  4 today, above 4 would cost 350 + 50 a rune; Roma, Exile of The Order has a "?" rune count (variable, "+8 ATK/DEF
  for each Rune used") and is priced as the top of the table, 350. "the 20 atk material" read as the material text
  "Unit with 20 or more ATK or DEF": Typhoon Simorgh, Underworld Cerberus, Razeon Storm, Geolock Colossus, Sanctified
  Paladin, Demented Apparition, Bastion Wyrm (350); the other 14 Fusions 250. A Spirit's cost is its Spirit cost
  (1-3: 100-300). Basic Units 50 whatever their AP. The old flat 150 (prices.buy) stays only as the fallback for a
  card no rule covers (no collectible card; a test holds it).
- 2026-12-11 (I, one-click unlock): the "Not enough gems" reason is not written in the card list (show, don't tell:
  the price under the card is already ember, the deny sound plays and both the card and the top bar's gem count shake);
  the deck builder already shows its refusals in its status line, so it says it there too. The deck builder's "Buy
  another copy" (an extra copy, not an unlock) keeps its confirm modal: coordinator's call, question for the owner.
  The confirm-dialog evidence (buy_modal_centred_price_2026_12_11b.png) is therefore that modal: the pair centred under
  the card (centres equal to the pixel), both 220 px wide.
- 2026-12-11 (I, Decks preview): with the per-card buy chips gone, OwnershipUi.BuyChip had no other user and was
  removed. Prices of 1,000 and more now print with the game's thousands separator (GemBank.text), as the top bar does.
- 2026-12-11 (K, #47): gate = DevMode.enabled(), the dev window's own (the editor, or an executable named
  "<name>-dev[-<version>]"). The playtest and live builds are the same export renamed (tools/export_all.py), so the code
  cannot be left out of their pck; instead it cannot run there: DevCardReset.try_click returns false before it reads the
  key, and CardCollection.dev_reset refuses by itself outside the dev build (both tested with the gate off). Hooked at
  CardBrowser._on_click (card list and the deck builder's card list) and DeckBuilder._on_tile_clicked (a deck card: the
  copy is not removed), one line each. A player icon chosen from the card falls back to the default by itself
  (PlayerProfile.icon_id only shows offered icons); the profile file is not touched. Toast: a dark pill with a red DEV
  tag, bottom centre (above the deck builder's undo toast when it shows), 3.2 s, deck_remove sound; dev-only text, so
  it says what went ("2 copies · Tier 3 · 8 plays · 2 wins · Silver border · 1 deck", "Nothing to reset").
- 2026-12-11 (K, #47, cloud): the merge (copy union by uid, max counters, newest border) would undo a reset on the next
  pull. The collection now keeps a per-card reset count ("resets": {"<id>": n}); when merging, the side that has seen
  more resets of a card holds that card's whole record (copies, mastery, border) and the other side's is dropped first;
  equal counts merge as before. A count, not a time stamp: no clock skew between devices, and an older game version
  (which drops the unknown key) cannot bring the card back, since this device keeps the higher count. Cost: progress or
  a copy bought on a second device before it has synced the reset is dropped too (dev tool only, acceptable).
- 2026-12-11 (K, #48): applied in every mode, not only draft (coordinator's reading; flagged to the owner): a
  Structure, campaign or draft deck plays fine but gives no progress to a card the player does not own. Gated in
  CardCollection itself so every caller (host, network client, campaign) follows. Progress earned before this rule on
  unowned cards is kept (nothing wiped). A won game is still keyed as counted even when no card of its deck was owned,
  so buying a card later never counts that old win. Transformation-only forms (never owned) gain nothing. MasteryWatch
  moves its baseline on for unowned cards without announcing them, so buying a card that rose earlier (old progress or
  a cloud merge) announces nothing old. Dev drivers that raise mastery now grant the card first.

- 2026-12-11 (L, splashes): Space and Enter skip too (as do any mouse button and a gamepad's accept / cancel, the
  ui_accept / ui_cancel actions): a player mashing a key to get to the menu should not need to find Esc. One press moves
  one step (Legion -> Team Touch Type -> menu); a held key's repeats are ignored.
- 2026-12-11 (L, splashes): music starts with the menu, after the splashes (Music.start is no longer called at boot when
  the splashes show; the menu's own Music.set_mode starts it, with its usual fade-in). The key clicks play over silence,
  and the menu keeps "music arrives with the menu" as before. Runs without the splashes start the music at boot as before.
- 2026-12-11 (L, splashes): who sees them: a normal launch only. Skipped in a scripted main loop (the test runner and every
  `-s` dev driver), with any `--` argument other than --no-steam / --calm / --debug-margins (all `--*shots=` drivers,
  --bot, --host=, --join=, --seed=, --draft, --telemetry-status), with a Steam lobby at launch (joins straight away), and
  dropped at once if anything shows a screen during them (a Steam invite accepted in the overlay goes to its lobby).
- 2026-12-11 (L, splashes): both splashes share one backdrop, GiltBackdrop "page" (the leather of the collection pages)
  with its grain raised to 0.36 (0.22 on the pages) so the "dark textured" background reads; it stays up between the two,
  so skipping Legion only swaps the logo (the skipped logo fades out in 0.12 s while the keys fade in). The splashes end on
  black and the menu fades in with ScreenFader's times (0.35 s out, 0.55 s in), like every other screen change.
- 2026-12-11 (L, splashes): Team Touch Type art: tools/gen_ttt_splash_keys.py rasterises logo-mark.svg's three keys at
  1.25 px per unit into legion/assets/art/brand/ttt_key_<n>_rim.png (the dark outline) and _cap.png (the face), two
  layers per key so a pressed key keeps the logo's overlaps (all rims under all caps). The wordmark is drawn as text, not
  the dark-grey SVG text: Space Grotesk Bold (the logo's own font, OFL, added to assets/fonts and the credits) in
  #E3E5E4, spread to the logo's textLength and placed at its baseline. A press: 0.05 s down (5.5% of the key's height,
  a 3.5% squash onto its base, cap dimmed to 0.84), 0.12 s back up; pitches 1.0 / 1.07 / 0.94 with +/-2.5% jitter.
  Reduce motion: no settle, travel, rise or shimmer; 0.25 s fades; a press is the cap's dim alone, its click still sounds.
- 2026-12-11 (L, splashes): no Skip button or "click to continue" hint (show, don't tell: the splashes are 3-3.5 s and
  every input skips them). Question for the owner: keep the gilded cursor visible over the splashes, or hide it?
- 2026-12-11 (M, #50): "use the menu to return to game" read as the menu reopening the series result (a Results row,
  shown only while the result is closed, first in the menu); "Main menu" stays the plain way out. Closing the result is
  its round x or Esc only, not a click on the dim (a stray click would hide the result). Chat stays usable after the
  series (talking is not a game action; nothing on the board posts to chat). The menu was already plain after the series
  (leave_is_safe), now covered by a test with the Results row.
- 2026-12-11 (N, #51): the row reads "Main menu" with the log-out icon, the in-game menu's and the campaign map's
  wording and icon for the same action (no home icon exists in the Gilt set). The campaign map keeps its own menu (its
  Main menu already leaves with the run saved); Main.return_to_menu routes the map the same way should a MenuCog ever
  reach it. Over a game screen (the lobby's deck builder) it asks the in-game menu's Main menu question.
- 2026-12-11 (N, #51): no separate leave guard: Main menu reuses guard_quit (the deck builder's "Unsaved changes ...
  Discard?" fits leaving as well as quitting). On the main menu's front page the row is hidden (the player is already
  there); on its pages it goes straight to the front page (not one page up).
- 2026-12-11 (N, #51): Credits sits beside Defaults at Settings' foot, both Gilt secondary buttons of one width,
  centred (a lone quiet link would have been the only one of its kind in the menus). Credits replaces Settings in the
  same dimmed modal and its x / Esc bring Settings back (it is reached only from Settings now); on the main menu it uses
  the content area (pick), over other screens the same SectionHost swaps panels. The in-game Settings plate
  (game_menu.gd, group M's file) has no Credits: question for the owner whether it should.
- 2026-12-11 (O, #52): the unlock sound and animation run from OwnershipUi.set_locked's animated lift, so every
  purchase that lifts a lock on screen gets them (the card list, the builder's one click, and the builder's Buy missing,
  where several cards unlocking at once share one clink through the sound limiter). A first copy with no locked card
  on screen still clinks with the gem sound. The clink starts as the gems land; its strike (~0.14 s into the file)
  meets the shackle's snap. Under Fast animations the animation halves but the clink does not, so the snap lands a
  little before the strike. No caption or text was added.
- 2026-12-11 (O, #52 after 0.8.23): the hovered card's lead-in takes the turn over from the hover's own flip (its tween
  is stopped and the unlock drives flip_t), so a pointer leaving and coming back mid-unlock cannot turn the card away
  under the seal; the turn back to the rules at the end happens only while the pointer is still on the card.

## Later items (coordinator log)
- on domain tesseract type the type names should be coloured correctly: Done. CardKeywords matches the capitalised Type names ("WATER:") and, for consistency, the capitalised Race names on Domain Tesseract - Race ("MAGE:"); evidence tesseract_type_colours_2026_12_11b.png.
- Can you get the team touch type logo from our team touch type website github repo: Done. TeamTouchType/landing-page assets/logo.svg, logo-mark.svg, touchtype.svg and favicon.png saved in design/art/team-touch-type/; where it goes in the game is asked.
- the image preview in the right pane should not align right to the top for units it should be centred on about 30% of the way down the card: Done. CardDetailsPanel.ArtCrop.UNIT_FOCUS 0.3 (the band is centred there; was top-aligned).
- remove the timer ticking sound effect in solo games, campaign and vs bot: Done. IdleClock.awaiting is online only (GameScreen.is_network).
- (owner) the red price / shake is enough when gems are short.
- add two skippable splash screens (Legion, then Team Touch Type with keys clicking): group L; key_click sound options generated for the owner. Done (L): ledger row 49.
- For spells/traps powers this cost section can be wider: Done. The Cost box spans the details pane's row (the two empty spacers are gone); evidence details_cost_full_width_power_2026_12_11b.png.
- (owner) I take back my earlier point: selected cards in the hand stay large with their buttons available (rows 18 and 26 reverted, group D).
- (owner) keep Space Grotesk (SIL OFL, credited) for the Team Touch Type splash wordmark.
- 2026-12-11 (D, #18 / #26 reverted): the owner took both back; the selected hand card is kept lifted with its row as
  before 11 Dec, and hovering another card behaves as before. Kept from the attempt: the row stays over its card as the
  hand re-spreads (GameActionRow.follow, the lifted box taken from the layout's target position, not mid-slide), and
  #27's settling, where "rest" with a selection means the selected card stays large and the spread is round it.
- also can we remove the godot splash screen: Done. project.godot application/boot_splash/show_image=false, boot background the game's dark #141110 (the engine's boot frame shows only that colour before the Legion splash).
- it looks like the statuses on a card have a round border/background around the square icon, we should just have the square icon and make it very slightly larger: Done. GiltCardFace._status_chips draws no dark pill; the badge is STATUS_ICON_K 0.86 of the row (was 0.74) with a soft shadow, the count in outlined text beside it. Buff badges stay round and debuffs square (the colour-blind shape rule). Evidence status_chips_no_pill(_zoom)_2026_12_11b.png.
- snow tiger paladin's on summon effect proc even if there's a unit in the other zone in the column, it shouldn't if there's no space: Done. EffectEngine._listener_ok skips a trigger whose summon goes into this column / the zone it left / beside it while that place has no free zone (column_summon_blocked, already used for Traps, Spells and abilities). Also covers the same pattern on cards 27, 28 and 146 (Akiramari's On Destroy). Regression test test_c190_snow_tiger_on_summon_is_not_offered_when_its_column_is_full, watched failing before the fix; card suites 859/859.
- when you start a series against a bot, it should randomly pick field/card customisations then use that for the whole series: Done for the table (field) and card back. Series.seat_cosmetics rolls DeckCosmetics.random once per bot practice series (own RNG from the series seed, so draws are untouched) and stores it in cfg "cosmetics" (saved series keep it). Campaign enemies keep their deck's themed pair. Pool in data/deck_cosmetics.json "random". Tests watched failing on the old rule; series suites 197/197. Card finishes/borders on the bot's cards: asked.
- when a prompt lets you pick a card from a pile, the button to enlarge the options brings up a modal, in that modal we should separate by draw and spent and also make it wider so five cards fit in a row: Done. PromptOptionsModal groups the options under the pane's own source headers (GamePromptBanner.well_groups: Spent before Draw, as the pane lists them) in a grid each; the panel is 1240 wide (was 1040) for COLS 5 cards at full size; a small window falls back to the old layout. Tests prompt_options_groups_2026_12_11b_test.gd; evidence options_modal_draw_spent / options_modal_five_wide _2026_12_11b.png.
- mumen is letting me arcane summon but doesn't have the blue glow?: Done. GameBoardView.READY_KINDS includes "arcane_tribute" (a field unit's own Arcane Summon, a unit with enough Runes); it was missing, so only the Arcane in the Extra pile glowed. Regression test test_a_unit_that_can_arcane_summon_glows_ready, watched failing before the fix.
- (coordinator, found by group N) the main menu's Quit and its menu popover's Quit to desktop quit without asking, against #28: both now go through Main.quit_to_desktop's "Quit to desktop?" confirm.
- (owner) the in-game Settings panel gets no Credits button: "no".
- the key press sound only plays twice? it should play three times: Done (after 0.8.22). The first key click was the game's first sound, and Sfx drops the sound that creates its voice pool (the pool joins the tree a frame later). SplashScreens._ready calls Sfx.warm_up([key_click]) (warm_up now also loads named streams). Regression test test_all_three_clicks_sound_from_a_cold_start, watched failing before the fix.
