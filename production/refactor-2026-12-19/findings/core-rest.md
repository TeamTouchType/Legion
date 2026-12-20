# CORE-REST review (the src/core and src/ai files core.md had not read), frozen v0.8.26

Overall health: good, with one weak spot. The small core files (stores, gems, upgrades, campaign decks, cosmetics, dev commands) are short, typed, defensive about bad data and mostly do one job. The drafter is sound: over 12 simulated series (both deck modes, drafts and rewards) it sent 656 commands and the series refused none. The bot's battle model is also closer to the engine than expected: over 6000 random unit pairs its legal targets never differed from the engine's, and its battle result differed only for one card. The weak spot is everything around that single battle. `BotForecast` copies the rules by hand and no test ties it to the engine, so it has missed a rule added on 24 Nov, gets the turn on which Paralyse wears off wrong, and never uses up anything a battle uses up (Burn, Shield, Pierce, Infiltrate, Man's Best Friend). These make the bot misjudge positions; they do not break the rules of play. One real rules bug turned up in the engine (Tyrant's Lantern's Type).

Method: every file was read end to end in the frozen copy. Probes ran headless in a private copy with its own HOME. PROVEN means a probe reproduced it, or a whole-word search over src, tests, tools and data for dead code. Items already in core.md, services.md or tests.md are cross-referenced, not repeated.

---

### CREST-01 The bot thinks a unit with 1 Paralyse can attack on its next turn
type: bug      status: PROVEN
where: src/ai/bot_brain.gd:716 (`s["active"] = 1 - mover`) and :904 (`s["active"] = q` in `stance_loss`), read by src/ai/bot_forecast.gd:243-247 (`attackers`); engine: src/core/match_engine.gd:313-325 (`_op_end_turn_statuses`)
problem: the engine counts Paralyse down at the end of the turn of the paralysed unit's own controller. An opposing unit with 1 Paralyse therefore misses its whole next turn. `attackers` is written for that ("free next turn only if it is the side to move with 1 stack left"), but both callers first set `active` to the replying side, so the stack is taken off one turn early. Probe, one opposing 30 ATK unit: `evaluate` gives -61.36 with no Paralyse, -59.86 with 1 stack and -26.50 with 2; `stance_loss` is 39.5 with 0 and with 1 stack. In the engine the unit with 1 stack gets "Paralysed." on that turn. Thirteen card-script uses apply exactly 1 stack, three apply 2, so the bot sees almost no value in most of its Paralyse cards.
change: delete bot_brain.gd:716 and :718 (the snapshot's `active` is already the mover) and :904 (`stance_loss` is called on the bot's own turn, so `active` is already `me`).
gain: the bot values Paralyse correctly and stops guarding against units that cannot attack; three lines fewer.
risk: medium (it changes bot play). No test covers it: add one with 0, 1 and 2 stacks beside tests/unit/ai/bot_smarter_1214_test.gd, then rerun the bot suites and the arena baseline.
behaviour: CHANGES (plain bug fix: the bot uses Paralyse better)

### CREST-02 Tyrant's Lantern's Fire Type survives leaving the Field
type: bug      status: PROVEN
where: src/core/game_core.gd:1205-1229 (`_reset_field_state` erases `lantern_t` at :1226 but not `type_t`), :522-530 (`unit_type`); set at src/core/special_ops.gd:627
problem: the Lantern writes two fields, and only one is cleared when the unit leaves the Field. Probe: a Water unit takes the Lantern, leaves for Spent and comes back the same turn. Its +4 ATK, its Burn and `lantern_t` are gone, but `unit_type` still says Fire, so Type advantage and Type conditions are wrong for the rest of that turn. `type_t` also wins over `type_o`.
change: add `inst.erase("type_t")` next to :1226.
gain: one effect ends as a whole.
risk: low. Covering tests: cards_db_update_2026_11_03 and 2026_11_10 (Lantern); add the leave-and-return case.
behaviour: CHANGES (plain bug fix)
question for the owner: `attacked_turn` and `moved_turn` are not reset either. A unit that attacked, left and came back in the same Battle Phase is refused a second attack ("already attacked this turn", probed), although the comment at :1207 says a returning card "is a new card". Not proposed as a fix: it needs a ruling.

### CREST-03 The forecast does not know Parasitic Carnivore Plant's Earth immunity
type: bug      status: PROVEN
where: src/ai/bot_forecast.gd:88 (record) and :151-156 (`_survives`); engine: src/core/effect_engine.gd:1533, src/core/battle_ops.gd:248
problem: the flag `battle_immune_earth` (card 220, 24 Nov) was added to the engine and to the preview, not to the forecast. 51 of 6000 random battles differ from `battle_preview`, every one of them involving card 220. Example: an Earth unit attacks the Plant; the preview says it survives, the forecast counts it destroyed (12.75 points).
change: add `"immE": m.has_flag(u, "battle_immune_earth")` to `_record` and `_virtual` and the Earth test to `_survives`, or do CREST-07, which removes the copy.
gain: the bot stops protecting the Plant from attacks that cannot destroy it, and stops making such attacks itself.
risk: low. Covering tests: bot suites; CREST-07's agreement test.
behaviour: CHANGES (plain bug fix, bot only)

### CREST-04 The bot's draft and reward decisions run on the main thread and block it for up to 0.3 s
type: bug      status: PROVEN (the blocking time; the visible hitch was not filmed)
where: src/ai/bot_player.gd:91 (`cmd = brain.series_command(s)`), compare :139-146 (`_think` uses a thread for game moves); cost in src/ai/bot_drafter.gd:177-189 (`best_pick`) and :326-400 (`reward_options`)
problem: the class says it "thinks on a worker thread so the screen never stutters", which holds only during a game. Timed alone, headless, editor binary, on this Mac: reward_type median 60 ms (starter decks) and 218 ms (drafted decks), worst 264 ms; draft_pick median 68 ms, worst 296 ms; reward_duplicate worst 252 ms. Each is a frame that long while the player is on the draft or reward screen. An exported build will be faster; a slow PC will not.
change: run `series_command` through the same thread helper on a snapshot (`Series.from_save(s.to_save())`, made on the main thread), and keep the existing `host.series != s` check after the wait. The static caches in BotSynergy and BotDeckScore are used only by the bot in the product, so one worker at a time is safe. First confirm that the save carries everything the drafter reads during a draft: `draft`, `seen_cards`, `cfg`, `deck_ready`.
gain: no dropped frames on the draft and reward screens; the class comment becomes true.
risk: medium (threading). Covering tests: bot drafter suites, series_mixed_deck_modes_test; add a BotPlayer draft test.
behaviour: none (same choices)

### CREST-05 The forecast never uses up what a battle uses up, and misses the second attack
type: bug      status: PROVEN
where: src/ai/bot_forecast.gd:259-332 (`battle`), :85-91 (record), :240 (`attackers`)
problem: `evaluate` plays up to three battles on one snapshot, but these states stay as they were. Probed against the engine:
  - Burn: the engine removes it after the unit's attack; the model charges it again in the follow-up (4 then 4 more; engine 4 then 0).
  - Shield on the attacker: the engine spends it when the attacker would die; the model spends only the defender's (model 1 left, engine 0).
  - Pierce and Infiltrate: the engine spends a stack per use; the model keeps both for ever.
  - Man's Best Friend: the engine Exhausts it on the first save, so three attackers destroy both units; the model saves the Warrior every time and destroys nothing.
  - The Great Leviathan's second attack: the engine allows it; the model counts the unit as done.
change: keep `pierce` and `infil` as stack counts; after the chosen attack set the attacker's `burn` to 0, take one Pierce or Infiltrate when used, spend the attacker's `eternal` as for the defender; store the guard's record instead of `guarded: true` and mark it dead when used; set `attacked` from `m._second_attack_ok`. Extend the `apply == false` restore (:266-316) to every field changed.
gain: forecasts over two turns stop drifting from the rules.
risk: medium (bot strength changes; weights were tuned with the old model). Rerun the arena baseline; add one test per bullet.
behaviour: CHANGES (bot only). Best done together with CREST-01 and 03, then measured once.

### CREST-06 While Sneaky Snunday is active the bot's targeting rule picks the wrong side
type: bug      status: PROVEN
where: src/ai/bot_targets.gd:77-85 (the "stat" case of `_scan`)
problem: the rule reads "+8 ATK" as helpful and forbids opposing units. While Snunday reverses gains and losses, +8 is a loss. Probe: with Snunday active and a choice of any unit for +8 ATK, the only option left is the bot's own unit, which drops from 20 to 12 ATK. The rule is a hard filter, so the search never sees the better answer.
change: pass the match to `polarity` and flip the sign of "stat" when `m.reversal_active()`.
gain: the "never harm your own card" rule holds on that turn too.
risk: low. Covering tests: bot_smarter_1214_test.gd; add this case.
behaviour: CHANGES (plain bug fix, bot only)

### CREST-07 The battle result is worked out in three places, and nothing checks that they agree
type: duplication      status: n/a
where: src/core/battle_ops.gd:266-357 (`battle_preview`), src/ai/bot_forecast.gd:151-198 (`_survives`, `outcome`), src/ai/bot_stance.gd:151-160 (`_clash`, the Type-advantage sum again); related: CORE-23 (engine against preview)
problem: CREST-03 is what this copying costs. `_clash` also ignores Shield and immunities. Today the first two agree on everything but card 220.
change: (1) a pure `static func battle_result(av: int, dv: int, def_atk: bool, pierce: bool, no_dmg: bool) -> Dictionary` in BattleOps, called by `battle_preview` and `BotForecast.outcome`; (2) a static `advantage(type_a, type_b) -> int` (1, 0, -1) used by `battle_values`, `outcome` and `_clash`; (3) a seeded test that builds random unit pairs and asserts `outcome` equals `battle_preview` and `_targets` equals `attack_targets`.
gain: the next immunity or status cannot be added to the engine only without a red test. The test alone is worth doing even if (1) and (2) are not.
risk: low for (3), medium for (1) and (2). Covering tests: battle preview and bot suites.
behaviour: none

### CREST-08 The "named card" synergy can never fire
type: dead      status: PROVEN
where: src/ai/bot_synergy.gd:276-280, :337-345 (`_names`, `_id_by_name`), the `names` profile key; src/ai/bot_deck_score.gd:47 (`NAME_SYN`), :349-351
problem: no card has a non-empty `names` list. Cards name other cards only in their `transform` text (16, 37, 160, 206), which `_build` does not read. The pattern `'([^']+)'` would also cut "Tyrant's Lantern" and "Auric's Disciple" at the apostrophe, although its own comment gives the Lantern as the example.
change: delete the feature. The alternative, reading `transform` and matching known card names, makes the bot draft Lanterns for Edwin: that is a design choice.
gain: about 15 lines and one false weight gone.
risk: low. Covering tests: bot drafter suites.
behaviour: none if deleted; CHANGES if made to work

### CREST-09 Upgrade definitions are loaded by two classes, and the data's `trigger` is read by nobody
type: duplication      status: PROVEN
where: src/core/card_upgrades.gd (the class "every surface reads the definitions through"), src/ui/card/card_stamps.gd:40-105 (its own loader, `FALLBACK`, `WAX`, `defs`, `keys`, `def_of`), used by chosen_reward.gd:116 and :125 and game_reward_panels.gd:884; `PLAY_KEYS` at card_upgrades.gd:11
problem: data/card_upgrades.json is parsed and cached twice, with two `keys()` and two `def_of()`. `CardStamps.FALLBACK` lists 4 of the 13 upgrades. The JSON says which upgrades fire on play (`"trigger": "play"`), but the engine uses the hand-written `PLAY_KEYS`; they agree today, and a new play upgrade added to the data would silently do nothing. `CardUpgrades.def_of` and `colours` have no product caller, only tests; `GOLD_STASH` has no reader at all (special_ops.gd:43 uses the literal).
change: CardStamps reads `CardUpgrades.keys()` and `def_of()` and drops its loader and `FALLBACK`; `WAX` stays only for keys without `colours`, if the art still needs it. Replace `PLAY_KEYS` by a filter on `trigger == "play"`. Use `CardUpgrades.GOLD_STASH` in special_ops.gd.
gain: one loader (about 35 lines fewer); adding an upgrade is a data change plus its effect.
risk: low to medium: compare seal colours by screenshot, since `WAX` and the JSON differ (Economy d4700f against e08a1e). Covering tests: card_stamps_test, card_upgrades_csv_2026_12_11_test, reward_panels_layout_test.
behaviour: none if the seal colours are kept

### CREST-10 GemBank writes the same load, change, save block five times
type: duplication      status: n/a
where: src/core/gem_bank.gd:74-82, :86-93, :122-140, :145-168; src/core/tutorial_reward.gd:48-61 (writes GemBank's key itself, then resets its cache and bumps its revision)
problem: each block must remember to keep the cache, the file and `revision` together, and the `PAID_KEEP` trimming is written twice. TutorialReward reaches into GemBank's storage to get "gems and flag in one write". `SeriesGems.owed` also calls `was_paid` per game, and each call reloads the settings file.
change: `static func _commit(total_n: int, values: Dictionary = {}) -> bool` as the only writer, returning whether the save worked; `add_once(key, n)` becomes `add_once_many({key: n})`; add `add_with_flag(n, flag_key) -> bool` for TutorialReward; `owed` reads the paid list once. Build on SERV-04's settings owner if that lands first, and emit MENUS' proposed `changed` signal in `_commit`.
gain: one place where gems are written; the save result can be checked (today only TutorialReward checks it).
risk: low to medium (currency). Keep two quirks: `add_once` with an empty key is a plain add, and a key with 0 gems is still recorded as paid.
behaviour: none

### CREST-11 Renaming a deck deletes it on disk before saving it under the new name
type: bug      status: SUSPECTED (two writes PROVEN; the loss needs a crash or a failed second write)
where: src/core/deck_store.gd:145-157 (`rename_deck`: `delete_deck(from)`, then `save_deck(to, ...)`)
problem: the file is rewritten without the deck, read back, then written with it. A crash or a full disk in between loses the deck. SERV-04's atomic write does not fix this: each write would be whole, and the first one lacks the deck.
change: build the new list in memory (drop `from`, append the renamed entry, as `save_deck` does) and call `_write` once; share the entry-building part with `save_deck`.
gain: a rename can no longer lose a deck; one write and one parse fewer.
risk: low. Covering tests: decks_feedback_1207b_test (rename, created time). `revision` then rises by 1 instead of 2; CloudProfile only compares it.
behaviour: none

### CREST-12 BotDeckScore has its own tune(), which nothing calls and which misses three weights
type: structure      status: PROVEN
where: src/ai/bot_deck_score.gd:24-73 (about 25 static weights), :84-114 (`tune`)
problem: extends CORE-07, which lists BotBrain, BotForecast and BotPlanner only. `BotDeckScore.tune` has no caller in src, tests or tools. It rejects `MONO_SYN` and `NO_ZERO_KEEP` as unknown (probed) and has no case for `UPG_PER_PLAY`. The weights are hardcoded, against the house rule that AI values come from data files.
change: include BotDeckScore, BotDrafter's constants and BotStance's constants in CORE-07's move to data/bot_config.json; delete this `tune`.
gain: one source for bot weights; about 30 lines fewer.
risk: low (values unchanged). Covering tests: bot_drafter_draft_test, bot_drafter_rewards_test, bot_matched_deck_test.
behaviour: none

### CREST-13 BotStance: a debug explanation built on every one-move decision, and wrong for one stance
type: practice      status: PROVEN
where: src/ai/bot_stance.gd:88-124 (`explain`, `_threatened`, `compare_text`), called from src/ai/bot_brain.gd:373-379 (`_debug_text`); src/ai/bot_stance.gd:43-44 (`worth`) against bot_forecast.gd:46-57
problem: (1) `compare_text` exists for `last_debug`, which only tests read, yet it runs battle previews and formats text in the shipped game after each one-move decision that is a stance change or a summon. (2) `_threatened` promises to judge the unit "as an Attack-stance unit" but previews its current stance: a 5/30 unit in Defense facing 20 ATK is called safe in Attack (+0.5), and once in Attack it is not. (3) `offense` is live (`likely_attackers` asks whether it is above 0) and uses other unit weights (0.45 per ATK) than the forecast (0.6), so "worth attacking" has two definitions.
change: delete `explain`, `_threatened`, `compare_text`, `posture` and their constants, and shorten `_debug_text`; keep `offense` and `summon_stance`; make `offense` use `BotForecast.worth`.
gain: about 60 lines fewer and one unit valuation.
risk: low for the deletion, medium for the shared `worth`. Covering tests: bot_stance_test.gd:29 and :68-73 test the explanation and go with it.
behaviour: none for the deletion; CHANGES (bot, slightly) for the shared `worth`

### CREST-14 SeriesGems still carries the rules of the modes that no longer pay
type: patch      status: PROVEN
where: src/core/series_gems.gd:26 (`PAYING_MODES := ["bot"]`), :39-40 (`pays`), :45-50 (`pays_view`)
problem: only bot series pay, so after the `pays(mode)` check the `mode == "bot"` test is always true and the final `return true` cannot be reached. The header and src/ui/game/game_series_overlay.gd:696 still talk about multiplayer pay; the overlay says 100 and 40, the amounts are 200 and 80.
change: `pays_view` returns one condition (mode "bot", not a spectator, no campaign, the bot picked its own deck, seat 0); drop `PAYING_MODES` and `pays`; correct both comments. Keep the data keys `mp_win` and `mp_loss`.
gain: the rule "which series pay" reads in one line.
risk: low. Covering tests: the series gems suites.
behaviour: none

### CREST-15 Small dead code and comments that do not match
type: dead      status: PROVEN
where and change:
  - src/ai/bot_drafter.gd:462-483 `upgrade_target`: its only caller is the BotBrain wrapper CORE-12 already lists, whose only caller is a test. Delete both; today's choice is made in `reward_options`.
  - src/core/campaign_decks.gd:130 `problem`: called only by campaign_decks_test.gd:96. Move it into that test.
  - src/ai/bot_deck_score.gd:314 `_synergy(p, counts, deck)`: `deck` is never used. Drop it.
  - src/ai/bot_drafter.gd:263 `_top`: the comment says ties go in Race / Type order; the code sorts them alphabetically. Correct the comment, not the code.
gain: about 35 lines fewer; comments that can be trusted.
risk: low. Covering tests: the suites named.
behaviour: none

### CREST-16 DeckStore repeats two small expressions
type: duplication      status: n/a
where: src/core/deck_store.gd:342 and :369 (the same "cards of a deck Dictionary or id list" expression); :245 and :254 (the same "is an Extra Deck card" test)
change: `static func cards_of(deck: Variant) -> Array`, used by both; `split_counts` calls `is_extra`.
gain: one reading of "a deck or a list of ids".
risk: low. Covering tests: deck store and collection suites.
behaviour: none

---

## Looked at and fine

- `BotForecast.battle` goes on past the defender's 0 HP: deliberate and explained at :302-306; stopping at the killing blow hid the stances that survive.
- `BotDrafter.matched_starter` reads the opponent's deck: an owner rule, for matchmaking before the series only.
- `BotDeckScore._combos` seeds its own generator per deck size: every deck is judged on the same hands. It never touches the match's random source.
- `BotTargets` answers "no rule" for moves, control changes, copies and counted values (Overextend): the normal search decides those, and Overextend offers only opposing units anyway.
- Every text rule in `BotSynergy` (effects, wants, gives, answers, fears) matches at least one current card. 19 non-basic cards are valued at no effect (Mithral Dome, Elemental Mastery, Rotmaw Risen and others). That is a tuning gap, not a code fault; changing it changes drafting.
- `DeckCosmetics.TYPES` holds the same seven Types as `CardDB.ELEMENTS` in another order: the order is its tie-break.
- `CampaignIntro.pick` always draws a cutout, even when the deck names one: it keeps the line's draw stable for a seed.
- `SeriesStore.list` deletes finished and retired saves while listing: the documented clean-up, not a side effect to remove.
- `SavedGames.entries` filters to one entry per kind although the store keeps one: it covers saves from before that rule.
- `DevCommands` is refused by the engine unless `dev_commands` is on, and look-ahead copies switch it off.
- `GemBank.was_paid` keeps 256 keys: one per game, far more than any series that can still be resumed.
- `PlayerProgress.PATH` ignoring the test path is a real problem, already reported in tests.md (the player_progress.gd:12 item).

---

## Files read

src/ai:
- bot_cards.gd: read in full
- bot_config.gd: read in full
- bot_deck_score.gd: read in full
- bot_drafter.gd: read in full
- bot_forecast.gd: read in full
- bot_player.gd: read in full
- bot_stance.gd: read in full
- bot_synergy.gd: read in full
- bot_targets.gd: read in full

src/core:
- campaign_decks.gd: read in full
- campaign_intro.gd: read in full
- card_upgrades.gd: read in full
- deck_cosmetics.gd: read in full
- deck_store.gd: read in full
- dev_commands.gd: read in full
- dev_mode.gd: read in full
- game_core.gd: read in full (core.md could not certify lines 1-1400)
- gem_bank.gd: read in full
- gem_shop.gd: read in full
- mastery_watch.gd: read in full
- player_progress.gd: read in full
- saved_games.gd: read in full
- series_gems.gd: read in full
- series_store.gd: read in full
- tutorial_reward.gd: read in full

Read again only for the comparison with the engine: battle_ops.gd in full; parts of effect_engine.gd (destroy, immunity, guards), fusion_ops.gd (material checks), match_engine.gd (turn start and end, clone), series.gd (rewards), bot_brain.gd (choices, evaluate, stance guard).
