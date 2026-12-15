# Owner feedback, 14 Dec 2026

The owner's items, verbatim (duplicates in the list merged), with the group that owns each. Specialists mark their
rows and log judgement calls under "Decisions log" (re-read the file right before editing; others edit it too).

| # | Owner's words | Group | Status |
|---|---|---|---|
| 1 | We should add the result of a combat to the indicator, e.g -4 HP in green if your atk is 20 and theirs is 16, and red if vice versa for example | D | done (D) |
| 2 | add a max value to buy a copy price never more than spin at max | A | done |
| 3 | Double all gem rewards | A | done |
| 4 | add sort for quantity on card list | A | done |
| 5 | gilded and foil effects should be a bit more obvious | B | done (B): stronger Foil sheen, Gilded gold wash and gilt edge; finishes_before_after_*_2026_12_14.png |
| 6 | no cards yet modal at start of campaign should have a button for 'draft cards' | F | done (F) |
| 7 | Double click on a unit in hand should summon attack, and on a spell should cast | C | done |
| 8 | Make bot smarter, sometimes does dumb descisions | I | done (stance guard, side-aware targets, value trades, stale losing attacks called off, time-cap fix; tests/unit/ai/bot_smarter_1214_test.gd) |
| 9 | Pre-elite encounter screen should make you click to porgress not auto progress to the duel | F | done (F) |
| 10 | The enter key should accept a prompt when pressed / pressing enter should accept a prompt when it is shown in game | C | done |
| 11 | On the main menu remove the burger menu top left, and add settings to the list of main options above quit | B | done (B): no burger on the front page, Settings above Quit; main_menu_front_page_2026_12_14.png |
| 12 | We should remove the default icons, just have the card icons, put the steam icon first in that list and remove the card icons header | B | done (B): Steam first, then card icons, no header, no portraits; profile_icon_picker*_2026_12_14.png |
| 13 | Any button that lets you do an action that costs gems if you click it but cant afford it it should bring up a modal that says would you like to purchase more gems? | A | done |
| 14 | Give gems for completing the tutorial for the first time | A | done |
| 15 | on the deck list if a deck is incomplete we shouldn't show the list of missing cards in the right panel, and we shouldn't have the button to buy missing there, just keep the incomplete text with the amount missing, they can buy missing from within the deck screen | A | done |
| 16 | the prompt for energy dispel is appearing in the middle of the field not on the left for some reason | D | done (D) |
| 17 | The close button on the post series modal over the field does not work, no cursor pointer and modal doesn't close | E | Done (E): cause: the round x was added to the modal panel in front of its content (INTERNAL_MODE_FRONT), and the column filling the panel (ModalBox, a PASS container) is later in tree order, so it took every hover and click over the button (the 11 Dec test emitted `pressed`, never clicked). Now added after the content (INTERNAL_MODE_BACK): the pointing-hand cursor shows and a click closes it. Regression test plays a real bot series through SessionLauncher.start_bot to the end, claims the gem screen and clicks through the viewport (failed before the fix: hovered ModalBox, cursor 0) (series_end_close_hover_, series_end_close_hover_zoom_, series_end_after_close_*2026_12_14.png) |
| 18 | Also on that screen we should have two buttons in one one row that look the same, save deck and main menu, then below that with a fancy button we should have try again (this matches post campaign modal) which puts you back into the lobby, this should apply to multiplayer and verses bot | E | Done (E): as the campaign end page: Main menu and Save deck side by side in the Gilt secondary at one width, Try again (the ornamental primary) alone under them. Try again: versus bot -> the Versus Bot page with the series' choices kept (Best of, deck or draft, Start duel ready); online -> the host's lobby reopened on the same connection (NetSession.reopen_lobby: the opponent keeps the seat if still there, else the seat is open; spectators stay), the guest waits on the lobby screen for it (their result stays until they press Try again; their deck choice is sent again) and a host who leaves instead ends the wait as a closed lobby (no hang); a guest whose host already left hosts a new lobby (series_end_buttons_, series_end_buttons_zoom_, series_end_try_again_hover_zoom_, series_end_try_again_bot_lobby_*2026_12_14.png) |
| 19 | The menu button on the claim gems screen after a series is not round, it has a slightly flat top and bottom | E | Done (E): cause: the 28 px button sat un-ringed in a pill 14 px wider each side (56 x 44, a stadium). Root fix in GiltIconButton: a ringed button is a square of at least its ring (`ring_d`, settable; draw bounded by the shorter side), its pointer area square too (MenuCog's 14 x 18 hit margin squares to 18); the post-game menu button is now ringed itself at 44 px with the gem pill's fill and line. Series page, main menu and post-game bars checked (post_game_menu_button_round_, post_game_menu_button_round_zoom_, series_page_top_bar_round_zoom_, main_menu_top_bar_round_zoom_*2026_12_14.png) |
| 20 | The team touch type click sound effect is too late, the keypress happens before the sound | coordinator | Done: the click starts 70 ms in (SplashScreens.CLICK_FROM), past its soft lead-in, so its strike (89 ms into the file) sounds as the key bottoms out (50 ms after the press starts); tests check the timing and the file's measured strike |
| 21 | Pressing enter on any modal or screen should select the main button option is there is one, like rest site should select finish, gem rewards it should claim etc etc | C | done |
| 22 | The next phase button bottom right of the field should only have the red glow when you care going straight to recovery phase, and when you don't have a battle phase the red glow should be more red, looks too white still | D | done (D) |
| 23 | We need a sound effect for an effect being activate but not resolving, I/e snow tiger paladin prevents contracted sweeper, or plan B prevents a battle from resolving. We need like a shutdown/fizzle noise. | H | done (engine fizzle event, `effect_fizzle` cue with a fallback until the owner's take lands, grey-drain and smoke look) |
| 24 | When selecting a trap/power to destroy, we should not allow selecting one that can't be destroyed by effects like snow tiger paladins? | H | done (every choice feeding a destroy offers only destroyable cards, as far as the chooser can see) |
| 25 | in the right details pane when it shows you the effect modifications like krakeshin shows "krakeshin +6/+0", firstly on hover we should show the effect text, and 2 if there's multiple applications of the same effect we should say "Krakeshin x2 +12/+0" not list them individually | G | done (ChangeSources: merged lines and effect tooltip, pane and Card Details modal) |
| 26 | Heal in the shop should not | - | owner: ignore |
| 27 | The appendix button should be available on the campaign map as well, same place as on the rewards/draft screen | F | done (F) |
| 28 | When a unit card slow motion winds up in the animation to make the killing blow, it shows as below a set trap vertically even though it feels like it should be above | D | done (D) |
| 29 | The sound effect that plays when a room is burnt up as it's visited, we have a quick woosh, but we also need to add a crackling fire sound effect that takes longer to resolve closer to the length of the whole animation, quick rise and slightly slower fade | F | done (F); owner's take 14 Dec: wood4 layered with wood2 (wood2 at 0.6 s), mastered as room_burn_crackle.wav |
| 30 | In the run history screen, when you hover over a room on the path taken section it should show a tooltip of the card that was on the map for that room. | F | done (F) |

## Owner answers (14 Dec 2026)
- Tutorial first completion: 500 gems ("500 is fine for tutorial").
- Double gem rewards: "double everything" (every source that pays gems).
- Combat indicator: as described (the attack preview shows the fight's HP result, green when you win, red when you lose).
- Bot: "leaves stuff in attack position when it can't attack anything, sometimes applies debuffs to itself, sometimes sacrifices a better unit to bring back a worse one and stuff like that".
- Item 26: ignore.

## Decisions log
- 2026-12-14 (B, #11): the only burger on the main menu's front page sits at the top RIGHT (beside the gems); that is
  the one removed ("top left" read as the burger). It is hidden on the front page only; every page below and every
  other screen keeps its menu button. Settings is a list item above Quit and opens the same centred Settings section
  (Credits at its foot); Esc closes it. Quit stays last and still asks first.
- 2026-12-14 (B, #12): the "default icons" are the twelve card portraits every player had; they are gone. The picker
  is one list: the Steam avatar first (while Steam is up), then the card icons mastery unlocked, no header. A saved
  icon no longer offered reads as the Steam avatar, else the first card icon (read time; the settings file is only
  rewritten when the player next saves). With no Steam and no card icon yet there is nothing to pick: the picker
  shows no grid and the avatar keeps the old fallback art (card 20) as a picture only. A picked card icon is now
  saved by its id even when it is the default, so a later unlock never changes the player's pick.
- 2026-12-14 (B, #5): Foil and Gilded made stronger in the finish shader only (still on the art, never over the name
  or numbers). Foil: a broad cool sheen with a bright core and brushed-metal streaks, drifting without a rest, glitter
  flaring as it passes. Gilded: a heavier gold wash, a burnished gilt edge round the art with light running along it,
  a slow lustre between sweeps, and a wider, more frequent shine sweep (3.8 s). Holographic unchanged. Strengths are
  tuning knobs (CardCosmetics.FINISH_TUNING); reduce motion still freezes both at their still pose.
- 2026-12-14 (B, tooling): the shared focus-safe wrapper (scratchpad godot_bg.sh) did not exist during group B's run;
  B's windowed shots ran through a stand-in that launches Godot with `open -g -n -W` (background, never brought
  forward; muted by CLAUDECODE=1 and the -s dev script). The Steam-first picker shot stands Steam in (no account's
  persona or avatar is shot), so its Steam slot shows the loading glyph.
- 2026-12-14 (G, #25): the merged count is written "×2" ("Krakeshin ×2 +12/+0"), the same sign as the STATUSES rows
  beside it ("Poison ×2"), not a letter x. Lines merge on source card name + effect + span: the engine now keeps on
  each ATK / DEF change its source card's id and effect (the trigger, ability or aura that made it), so two copies of
  one card merge while the same card's different effects, or "(this turn)" vs a lasting change, stay apart. Cost lines
  (GameCore.cost_parts) merge on name + span. The tooltip is the source card's rules block that states the change,
  verbatim (as the rules list splits it), keywords bold and coloured as on the card; no header (the line names the
  card). A source with no card ("effect") has no tooltip. If merged changes cancel to +0/+0 the line is dropped.
  Windowed shots used group B's `open -g -n -W` stand-in (the shared wrapper was missing).
- 2026-12-14 (F, #6): the empty deck modal's main action is the gold line button "Draft cards" (GiltButton primary,
  EnterKey-flagged), replacing the small secondary "Draft"; the round close button and the scrim still close. From a peek
  out of the draft with no deck it returns to the draft; a peek from rewards (never empty) offers none.
- 2026-12-14 (F, #9): the elite/boss intro (one screen for both) no longer ends by itself. Once the line is complete the
  small Skip gives way to a gold "Fight" button (swords icon, same corner, fades in over 0.25 s, EnterKey-flagged); a
  click anywhere, Enter or Space also goes on. A press within 0.3 s of the line completing is ignored, so a double click
  that finished the typing never skips the line unread. Esc is still Skip at any time. No "click to continue" caption
  (show, don't tell): the Fight button is the cue. Under reduce motion the Fight button comes after the line's reading
  time, or at once on a click.
- 2026-12-14 (F, #27): the map's bar gets the rewards/draft bars' book (GameAppendix.PageTool, ringed) between the deck
  and the menu, in peek too; it opens the same appendix over the map (GameAppendix now takes a host control, the game
  screen by default). Esc / gamepad B close it; while open the map does not pan and a peek's Esc does not leave.
- 2026-12-14 (F, #29): measured the burn: flames 1.6 s, char 0.88-1.84 s, embers stop at 1.84 s and die out by 2.74 s
  (CampaignMapScreen.burn_length). New cue room_burn_crackle (Sfx.NAMES) starts with the room_burn whoosh; its voice
  (Sfx.play_voice) rises from silence over 0.12 s, holds at -4 dB, and fades over 0.9 s to end with the last ember at
  2.74 s (or with the clip, if shorter). Until the owner's take lands at legion/assets/audio/sfx/room_burn_crackle.wav
  it borrows status_burn ("quick whoosh into crackling flames"), not room_burn, which would only double the whoosh.
  sfx-cues.json has no entry for it yet (coordinator's generation).
- 2026-12-14 (F, #30): campaign history records now store "arts", the card each room of the path showed on the map
  (-1 for ? and rest rooms). Records from before have none and show no hover cards; the cloud copy is unchanged in shape
  (records are one encoded body), and a merge prefers the copy that has the cards when an older build re-uploaded the
  same run. Hovering a room badge swells it and shows that card as its tooltip: a fight's card face (as the final deck's)
  or a ? / rest room's card back. Also fixed: the Path taken strip renamed its badges after a second layout.
- 2026-12-14 (C, #10): Enter on my prompt (never the opponent's; the chat line keeps Enter while typing): a multi-choice
  presses Confirm once it may be confirmed (count and exact total, the button's own rule); a pick-one choice takes the
  option under the pointer (a highlighted card, zone or answer button, or the list card shown in the right pane), else
  its main answer: the Yes of a yes / no, a Trap's Activate when only one Trap may answer, Transform, an optional
  effect's "Activate ...". Nothing else: with nothing highlighted and no main answer (several Traps, a target, a stance,
  a type), Enter waits. Never J11's Sacrifice (the danger confirm). Under a prompt Enter never ends the phase.
- 2026-12-14 (C, #21): one mechanism, EnterKey (src/ui/widgets/enter_key.gd): every GiltModal is a scope, other pages
  call EnterKey.scope; a screen names its main button with EnterKey.flag (a rank lets an open picker's action outrank
  the page's own). Enter or keypad Enter presses the TOPMOST shown scope's main button when shown and enabled; the
  topmost scope keeps Enter even when its button is disabled or it has none, so Enter never reaches a screen under a
  modal (fixed with it: Enter under the in-game Concede / Forfeit dialog used to end the phase). A focused button, a
  text field being typed in and a screen's own Enter handling come first. A danger ConfirmDialog (Forfeit, Concede,
  Delete, Abandon) names no main button: Enter never confirms it (its focused Cancel answers a focused Enter, as
  before). The gamepad's accept is left as it was (focus navigation). Covered: every ConfirmDialog's primary (Buy a
  card, the gems-short offer, leave / save dialogs), the rest site's Finish, a rest or reward picker's action
  (Duplicate / Upgrade / Remove / Add: disabled until a card is chosen, and then never Finish or Skip), the series
  result (Try again where offered, else Main menu), Ready up, the deck page's Ready, the draft's Confirm deck, the host's
  Claim this game while paused, the campaign ? room's Continue and the run end's Try again, the main menu's start
  banners (Versus Bot start, the lobby's Ready up / host start, Join), the campaign panel's Continue / Start run and Options' Done,
  the profile's Save, Saved games (the top row's Resume, the most recently played), the spin result (Claim / Done, never
  Spin again, which spends gems), the prompt's big card list (a multi-choice's Confirm), the empty deck modal's Draft
  cards (F). Already Enter by their own handling: the post-game gem Claim, the buy-gems overlay, the elite / boss
  intro (F's Fight). No hint of which button Enter presses is drawn (show, don't tell).
- 2026-12-14 (C, #7): a double click on a Unit in the Hand plays Summon Attack (then its zone choice, as the button);
  on a Spell in the Hand, Cast. Only when that action is legal now (the action row's own check): otherwise the deny cue
  and nothing sent (no AP, not my move, a choice pending). The first click still selects. Traps and Powers in the Hand
  keep the 10 Dec rule (a double click runs a card's only action: Set, Play Power); field cards too.
- 2026-12-14 A #2: `CardCollection.prices().buy_max` caps `buy_price` (so `buy_total`, the Missing strip total, the Customise
  Card screen's BUY A COPY, the price under a locked card and Buy another copy all follow). Data key `prices.buy_max` in
  legion/data/card_collection.json; left out (as shipped) it is the spin price, 800. The cap applies to the whole price
  (base + Unit step), so no card ever costs more than a spin.
- 2026-12-14 A #3 (owner: "double everything"): every gem payout doubled in data (legion/data/mode_config.json "gems"):
  bot series game won `mp_win` 100 -> 200, lost `mp_loss` 40 -> 80; campaign rooms `combat` 50 -> 100, `elite` 80 -> 160,
  `boss` 250 -> 500, `rest` 10 -> 20, `unknown` (? room) 10 -> 20; run end `spare_gold_gems` 10 -> 20 per
  `spare_gold_per` 100 gold (unchanged). Code fallbacks follow (SeriesGems WIN/LOSS_FALLBACK 200/80, CampaignRun
  spare-gold fallback 20). Not doubled (not rewards): the gem shop's packs (bought gems), shop prices, card prices and
  the spin. No other source pays gems: mastery tiers pay none, there is no daily, the post-game gem screen and campaign
  banking pay the amounts above. The new tutorial reward (#14) is the owner's own 500, not doubled. Heads-up (group E's
  screen, not changed): the post-game gem flight spends ~0.004 s a gem after the first ~94, so a doubled campaign run of
  ~1,500 gems takes ~7 s to land unless clicked; worth a faster tail if it drags.
- 2026-12-14 A #4: "Quantity" is the last entry of the Sort box (after Highest DEF; same plain wording, the box's sort
  icon), offered where the grid shows ownership (the card list and the deck builder), not in the draft's Add a card
  list. Copies owned, most first, ties in the Default order. A purchase does not re-sort at once (the card just bought
  stays under the pointer); the next search, filter or sort choice sorts with the new counts.
- 2026-12-14 A #13: `GemShortDialog` (legion/src/ui/collection/gem_short_dialog.gd, a ConfirmDialog): deny sound, eyebrow
  "Gems", title "Not enough gems", text "Would you like to purchase more gems?", Cancel / Gem shop (gold primary, holds
  the focus, so Enter goes to the shop). Gem shop opens GemShopScreen.open_over the screen, exactly as the top bar's
  gem count does; Back returns. Esc closes the dialog before the screen under it sees it. Buttons covered: a click /
  Enter on a locked card in the card list and in the deck builder (first copy), "Buy another copy"'s Buy (deck
  builder), the deck builder's Buy missing, the Customise Card screen's BUY A COPY and SPIN, the spin screen's SPIN
  AGAIN. Those stay clickable while short (prices in ember red, no "Not enough gems." tooltip); a block not about gems
  still disables with its reason. Judgement call: Buy missing short of its total now buys nothing and asks (it used to
  buy what the gems covered). The shake-only response is gone for these.
- 2026-12-14 A #14: `TutorialReward` (legion/src/core/tutorial_reward.gd), amount `gems.tutorial_complete` = 500 in
  mode_config. Paid the first time every lesson is finished (whichever lesson completes the set; a player who finished
  them all before this build is paid when the next lesson closes), once per profile: gems and the flag
  `[progress] tutorial_reward` written in one save of the profile settings file. Shown with the post-game gem screen
  (VICTORY, kicker "TUTORIAL COMPLETE", the gems flying into the count with the tick) when the player leaves the
  completion card (Back to menu, Next, Replay, the X); PostGameScreen gained opts `"banked"` (show only, never pay).
  Not cloud-synced (no one-time flag is; gems are): a fresh install restoring a profile could earn it once more.
- 2026-12-14 A #15: the Decks page's panel shows the ember INCOMPLETE and "N missing" in the SELECTED DECK eyebrow's place
  (so the panel keeps its height with the charts back), no list of missing cards, no Buy missing
  (`DeckListScreen.buy_missing` removed; `MissingStrip.new(false)` is the header alone). The deck builder's strip keeps
  Buy missing.
- 2026-12-14 (D, #1): the HP result is a pill beside the arrowhead (on the arrow's upper side, so it never covers the target's ATK / DEF badges): the opponent's loss "-N HP" in the card text's heal green, mine in its damage red, "0 HP" in parchment when nobody loses HP (ties, Defense-stance targets); both when both lose HP (Burn). Read from BattleOps.battle_preview. Direct attacks never had an aiming arrow (the button attacks at once), so hovering "Attack Direct" now shows the same indicator to the opponent with the full damage (the action carries its forecast).
- 2026-12-14 (D, #16): Energy Dispel's response prompt (long headline + effect) overflowed the left column at 1000 px and fell back to the top strip. A third, tight side layout (small cards, 4 effect lines) now comes before the top strip, for every Trap prompt; the top strip stays only for windows too short even for that.
- 2026-12-14 (D, #22): the warning is now set from one rule (my Setup Phase and the button reads "Go to Recovery") instead of a visibility signal; the hairlines' near-white cores turn red too and the red is deeper (warn_tint 1.0/0.13/0.08, glow 1.0/0.12/0.06). Also fixed an error logged when the glow's warning was turned off.
- 2026-12-14 (D, #28): cause: the game ending blocks the hover, and dropping the hovered attacker reset its layer to 0 mid wind-up, under the set Traps and the darkened table. A dropped card now returns to the layer an animation gave it.
- 2026-12-14 (E, #18): button order follows the campaign end page (Main menu left, Save deck right), not the order the owner listed them, since the owner asked it to match that modal. Save deck shows as before only for a draft series with a deck (a Structure / custom deck is already the player's): there Main menu stands alone on the first row with Try again under it. Try again is offered to the players of bot and Steam series (not spectators, not the campaign, not vaulted LAN). Spectators keep Main menu only.
- 2026-12-14 (E, #18): "same setup" keeps the deck or draft choice on the page Try again opens (MainMenu.keep_choices), overriding the 10 Dec "nothing preselected" for that one page; a page opened any other way still starts unchosen. Online, the guest must press Ready up again in the reopened lobby (the host may change Best of first).
- 2026-12-14 (E, coordinator): the post-game gems now land within LANDING_MAX_S = 3 s whatever the amount: up to max_flights() (about 145) gems still fly one by one at the old pace; a bigger amount flies that many gems carrying it between them, so the count climbs in bigger steps to the exact total. Ticks run on the screen's clock, 0.08 s apart (0.12 s for big amounts), and the last landing chime is louder (+1 dB, was -2) (post_game_gems_landing_mid_2026_12_14.png).
- 2026-12-14 (E, coordinator): tests/integration/ui/n_batch_series_screens_test.gd test_batch4_draft_series_result_offers_save_deck asserted Save deck before Main menu (the old order); it now checks Main menu just before Save deck and still checks that a draft series offers Save deck and a Structure one does not.
- 2026-12-14 (H, #23): one public presentation event `{"k": "fizzle", "at": board position or {}, "p", "why"}`
  (EffectEngine.fizzle_fx) wherever a resolution is stopped. Hooks: (1) EffectEngine.destroy refused by Snow Tiger
  Paladin, Tiger Mage or "This Power cannot be Destroyed" (on the protected card); (2) a unit's battle immunity
  (Parasitic Carnivore Plant and the 22+ ATK / Lightning immunities: the battle's destruction fizzles on the unit);
  (3) Mithral Dome saving a card (EffectOps._op_destroy, on each saved card); (4) a chosen destroy target that left the
  Field before the destruction resolved ("gone", sound only); (5) "Destroy this Unit: ..." whose cost was prevented
  (only when destroy() did not already show one); (6) a negated activation (MatchEngine._op_check_negated, on the
  card: Energy Dispel, Spell Nullification); (7) every declared attack that does not resolve (BattleOps._miss_fx: target
  left, e.g. Plan B; attacker gone; target now Protected; direct attack no longer legal; on the attacker, else the
  target); (8) a resolving effect with no legal target (EffectOps._op_choose, only when its card is public: a hidden
  card's timing would give it away); (9) a Fusion Summon whose materials are gone. Not hooked: Shield, Magic Shield and
  Man's Best Friend saves (they already have their own look and sound: the Shield's crack and status_blocked, the
  upgrade's stamp), and Domain locks (they stop an activation before it happens, nothing is activated to fizzle).
- 2026-12-14 (H, #23): sound. `effect_fizzle` is registered in Sfx.NAMES and borrows `status_blocked` (the ward's
  blocked cue) until `legion/assets/audio/sfx/effect_fizzle.wav` lands; a generation prompt is in
  design/audio/sfx-cues.json. The stopped attack's old "miss" cue is now silent (its fizzle carries the sound), so an
  attack Plan B stops sounds once. "Don't spam": one event per stopped resolution per card, and FxPlayer sounds only the
  first fizzle within 0.35 s of a batch (an effect stopped on several protected Traps at once is one cue, a puff on
  each card).
- 2026-12-14 (H, #23): look (FxFizzle, legion/src/ui/fx/fx_fizzle.gd, 0.8 s): the card drains to a cold grey and
  recovers, a ring of sparks gutters inward, and grey smoke wisps curl up past its top edge. Reduce motion: the drain
  only. A fizzle with no board position (a negated Spell resolving in limbo, a target already gone) is sound only.
- 2026-12-14 (H, #24): EffectEngine.destroy_block(uid) is the shared "cannot be destroyed now" check (Snow Tiger
  Paladin's Traps, Tiger Mage's Powers, Shameful Regret); destroy() and the targeting both read it. CardScripts marks
  every choose op whose variable a later destroy (or Plan B) in the same op list destroys with the selector flag
  `"destroyable": true` (computed when the scripts are built: 19 choices on 19 cards, card wording untouched), and select()
  drops cards that fail destroyable_for. So Contracted Sweeper, Kamikaze Krew, Drako, Auric's option, Plan B and the
  rest never offer a protected card; a Spell with no other target is "No legal target." (not castable), an optional
  choice is not prompted, a Trap is not offered (its existing no-target rules). Energy Dispel's "Destroy that card"
  option is hidden when that card is protected (only "Negate" remains, taken without asking).
- 2026-12-14 (H, #24): hidden information. Whether a set card is a Trap is hidden from its opponent, so a FACE-DOWN
  Trap Snow Tiger Paladin protects is still offered to the opponent's choice (excluding it would reveal it is a Trap);
  choosing it fizzles (#23). Face-up (Revealed) protected Traps, and the chooser's own protected set Traps, are not
  offered. Mithral Dome is a set Trap's answer, so it never filters targets.
- 2026-12-14 (H, #24, units): no effect makes a unit indestructible by effects today (Shield, Magic Shield and Man's
  Best Friend only absorb a destruction, so destroying such a unit is still a legal way to strip them; the immunities
  are battle-only), so the same rule changes no unit choice. destroy_block is where a future "this Unit cannot be
  Destroyed" would go, and the targeting would follow automatically.
- 2026-12-14 (I, #8): stance. Rules checked: stance changes are free and unlimited in the Setup Phase, impossible in the
  Battle Phase, and in the Recovery Phase only for units summoned then; Paralysed units cannot change; there is no
  summoning sickness (a unit summoned in the Setup Phase may attack), so "summoned this turn without rush" does not
  apply. So the decision is made as the bot leaves its Setup Phase (and at the end of the Recovery Phase for units
  summoned then): every Attack-stance unit not in the plan's attacks goes to Defense when that lowers its expected
  loss to the opponent's best single attack next turn (their units, which may all flip to Attack, plus a likely new
  14 ATK unit) by more than 1 (BotBrain.stance_guard / stance_loss). A unit whose ATK holds off every likely attacker
  while its DEF would not stays in Attack. Root cause of the old behaviour: the possible-world test rated leaving an
  8/6 in Attack higher because the stand-in opponent traded its own 8/6 into it.
- 2026-12-14 (I, #8): targets. BotTargets reads what the effect does to the chosen card (Debuff, lost ATK/DEF, Destroy =
  harmful; Buff, Rune, gained ATK/DEF = helpful; both = mixed, no rule, e.g. Street Venom and Tyrant's Lantern stay
  allowed on its own units). Harmful never picks its own card, helpful never an opposing one, while any other option or
  Skip exists; only the wrong side left: Cancel where the prompt allows (a lead target before paying), else the least
  valuable card. Exception: "destroy one of your units: ..." is a price, judged by the value-trade rule instead. The
  self-debuffs came from the quick rule deep in the look-ahead taking the first option (often its own unit) and from
  lone-target prompts answered without a search (Fledgling Drake burning itself, Void Basilisk debilitating itself).
- 2026-12-14 (I, #8): value trades. Only the least valuable sacrificable unit is offered as a sacrifice (plus units whose
  own effect wants it: Sparky, Mumen's Bounty...). A turn that gives up units (sacrifice, tribute, own effect) carries
  a debt of their worth less what that move gained; later AP-spending moves pay it off with what they gain (new units,
  enemy units removed, HP, Powers/set cards valued at 3-6 + 5 per AP of cost). A turn ending in debt pays 40 + 2x the
  debt, i.e. effectively never (the world test had valued "sacrifice Tag Team - J, set Sorcerer's Forcefield" at +45).
- 2026-12-14 (I, #8): self-play blunders fixed: (a) an attack whose every target loses (no kill, attacker dies or takes
  damage) is weighed against cancelling the target prompt; this also removes deliberate suicide attacks to fill Spent
  for a Spirit summon (Edwin + Pickpocket into Alasdair for 16 HP); (b) a planner move that changes nothing visible is
  dropped (prevented an attack-cancel loop); (c) when a plan ran out of its 10 s time cap, untested plans were compared
  on the beam score against tested plans' world blend (different scale), which ended turns with AP and a unit in Hand
  unspent on slow or loaded machines; untested plans are now left out. Not changed: card wording, rules, the opponent
  stand-in in the worlds.
- 2026-12-14 (I, #8): tools. tests/perf/bot_baseline_v2/ is a frozen copy of the 0.8.23 bot (arena --b=v2);
  tests/perf/bot_blunders.gd plays seeded games and lists blunders (exposed_atk, self_debuff, bad_trade, losing_attack,
  unspent_ap); both take --nocap (no plan time cap, repeatable on a loaded machine).
- 2026-12-14 (I, #8, full-suite fix): the non-deep search (BotBrain.best_action, used when `deep` is off and by the
  rules test's bot series) kept choosing an attack that its own target prompt then called off, forever (seeds 29, 41,
  53 hit the 6000-step cap, all inside one turn: attack, cancel, attack...). best_action now drops a move whose result
  looks the same as the position before it, as the planner already did. The series end in 212-345 steps again.
- 2026-12-14 (owner answers, second round): fizzle = take 3 (mastered to effect_fizzle.wav); every crackle take "too aggressive" (regenerated softer); the burger removed was the top-right one ("correct"); Enter on the series result is not delayed ("no"); the attack indicator shows nothing for a fight in which nobody loses HP ("show nothing when 0hp"; done in GameCombatPreview.hp_result); Buy missing short of gems buys none ("buy none", as built); Save deck stays draft-only ("no").
- 2026-12-14 (owner, bot): "we shouldn't be hardcoding anything, it should be figuring out what is likely to happen and selecting the best path, it should only take a losing trade if there's some gain in it, and ideally it looks a turn or two ahead and figures out if a losing trade is likely to be worth it." Group I reworks the stance guard and trade rule as look-ahead evaluation with tunable data, no fixed 14 ATK assumption.
- 2026-12-14 (I, #8, rework after the owner's answer "we shouldn't be hardcoding anything ... it should only take a
  losing trade if there's some gain in it, and ideally it looks a turn or two ahead"):
  stance: the fixed "likely 14 ATK summon" is gone. BotBrain.likely_summons estimates the opponent's next turn from
  what the bot may legally know: its next turn's AP (base plus public AP changes), Hand size after the draw, a free
  zone, and the likely cards of its deck (BotWorlds.background: cards it has shown, ones like them, rarely any other;
  never a hidden card's identity). The guard compares the expected loss in each stance over those likely summons
  (weighted) plus the units on the Field. Trades: the near-infinite penalty and the "only the least valuable unit may
  be sacrificed" rule are gone. A plan that ends its turn owing material is a losing trade and is chosen only when its
  look-ahead value (the opponent's reply played in possible worlds, then the forecast of the bot's own next turn)
  beats the best tested plan without one by a margin; the best non-trading plan is always tested for that comparison.
  The one-move search applies the same comparison with its two-step look-ahead. Which unit to sacrifice is now the
  look-ahead's call (a test checks it keeps the better unit when nothing threatens either). Weights: data/bot_config.json
  (BotConfig): stance_guard.margin, stance_guard.threat_pool_cap, trades.slack, trades.margin, trades.card_ap_value.
  Self-play (no time cap, 18 games each, same seeds): 0.8.23 bot exposed_atk 6, bad_trade 6, self_debuff 3,
  losing_attack 2, unspent_ap 1; new bot exposed_atk 1, bad_trade 3 (look-ahead-approved, e.g. two units sacrificed to
  set two Traps), self_debuff 0, losing_attack 1 (an attack that strips Yamata's Shield), unspent_ap 5 (open: the world
  test sometimes prefers not summoning a Basic Unit in the Recovery Phase).
- 2026-12-14 (I, #8, passive turns and Trap value): cause of "turn ended with AP and a playable unit in Hand": the
  position score counted a unit the forecast expects to be destroyed as worth nothing, so a blocker summoned with spare
  AP in the Recovery Phase scored no better than the card discarded at the end of the turn (less the cost of a move).
  BotBrain.evaluate now counts such a unit for a share of its worth, both sides alike (bot_config.json
  forecast.destroyed_unit_share = 0.25: the forecast is one greedy line, not a certainty, and the opponent must spend an
  attack on it). One remaining case is correct play: summoning would have given the opponent's Courageous Soldier
  +4/+4. Set Spells and Traps no longer get a flat per-AP credit in the trade measure; what they do is left to the
  look-ahead (the opponent's reply played in possible worlds with them live), so a losing trade made to set one must
  win there. Self-play, same 18 games, no time cap: exposed_atk 1, bad_trade 3 (unit-for-unit swaps the look-ahead
  approved, incl. one turn that sacrificed two units around setting Traps), self_debuff 0, losing_attack 3 (all attacks
  that strip Yamata's Shields), unspent_ap 3 (was 5; 0.8.23: 1).
