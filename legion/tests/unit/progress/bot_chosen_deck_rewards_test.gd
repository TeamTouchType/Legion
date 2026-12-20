extends GdUnitTestSuite
## Owner, 11 Dec 2026 (#34): "playing a bot when you choose there deck should not count towards card progress or gems,
## make sure the tooltip thing says so". A Versus Bot series with "Choose the bot's deck" on (Series.bot_deck_pick)
## counts no card mastery (StatsObserver.counts_mastery) and pays no gems (SeriesGems.pays_view), so the post-game gem
## screen has nothing to show; a bot series whose deck the bot picked still counts and pays; the campaign and online
## modes are unaffected. The Versus Bot panel's warning says so.

const COLL := "user://test_bot_chosen_deck_rewards.json"
const PROFILE := "user://test_bot_chosen_deck_rewards.cfg"
const BASIC := 1
const UNIT := 7


func before_test() -> void:
	CardCollection.PATH = COLL
	PlayerProfile.path_override = PROFILE
	_wipe()


func after_test() -> void:
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	StatsObserver.current = null


func _wipe() -> void:
	for p in [COLL, PROFILE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _deck() -> Array:
	var d := [UNIT, UNIT]
	for i in 18:
		d.append(BASIC)
	return d


## A best-of-1 bot series observed from the start (`pick`: the player chose the bot's deck), the game running.
func _bot_series(pick: bool) -> Series:
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 1, "deck_mode": "starter", "mode": "bot", "names": ["A", "Bot"], "bot_deck_pick": pick})
	StatsObserver.attach(s, "bot")
	s.submit(0, {"t": "custom_deck", "cards": _deck(), "name": "Mine"})
	s.submit(1, {"t": "custom_deck", "cards": _deck(), "name": "Theirs"})
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	return s


func _uid(m: MatchEngine, p: int, id: int) -> int:
	for uid in m.cards:
		if int(m.cards[uid]["owner"]) == p and int(m.cards[uid]["id"]) == id:
			return uid
	return -1


## Plays a UNIT from the player's hand, then the player wins the game (the series ends).
func _play_and_win(s: Series) -> void:
	var m: MatchEngine = s.game
	m.note("play", {"uid": _uid(m, 0, UNIT), "p": 0})
	assert_str(s.award_game(0, "test")).is_equal("")
	assert_str(s.stage).is_equal(Series.STAGE_OVER)


func test_a_won_game_with_the_bots_deck_chosen_gives_no_mastery_and_no_gems() -> void:
	# Arrange (the card is owned, so only the chosen bot deck keeps its mastery at 0)
	CardCollection.grant(UNIT)
	var s := _bot_series(true)
	assert_bool(s.bot_deck_pick()).is_true()
	# Act
	_play_and_win(s)
	# Assert: no plays, no wins, no gems owed, no post-game payout, nothing banked
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(0)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(0)
	assert_int(CardCollection.mastery(BASIC)["wins"]).is_equal(0)
	assert_bool(s.view_for(0).get("bot_deck_pick", false)).is_true()
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()
	assert_bool(SeriesGems.ends_with_gems(s.view_for(0))).is_false()
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)


func test_a_won_game_with_the_bot_picking_its_own_deck_still_gives_mastery_and_gems() -> void:
	# Arrange (owner, 11 Dec 2026: only a card the player owns gains mastery)
	CardCollection.grant(UNIT)
	var s := _bot_series(false)
	# Act
	_play_and_win(s)
	# Assert
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(1)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(1)
	var pay := SeriesGems.payout(s.view_for(0))
	assert_int(int(pay.get("gems", 0))).is_equal(SeriesGems.for_game(true))
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(SeriesGems.for_game(true))
	assert_int(GemBank.total()).is_equal(SeriesGems.for_game(true))


func test_counts_mastery_only_skips_the_chosen_bot_deck() -> void:
	var picked := Series.new()
	picked.setup({"seed": 1, "best_of": 1, "deck_mode": "starter", "mode": "bot", "bot_deck_pick": true})
	var plain := Series.new()
	plain.setup({"seed": 1, "best_of": 1, "deck_mode": "starter", "mode": "bot", "bot_deck_pick": false})
	var draft := Series.new()   # a drafted bot series never has the player choosing the bot's deck
	draft.setup({"seed": 1, "best_of": 1, "deck_mode": "draft", "mode": "bot", "bot_deck_pick": true})
	assert_bool(StatsObserver.counts_mastery(picked, "bot")).is_false()
	assert_bool(StatsObserver.counts_mastery(plain, "bot")).is_true()
	assert_bool(StatsObserver.counts_mastery(draft, "bot")).is_true()
	for mode in ["campaign", "lan", "steam"]:
		var s := Series.new()
		s.setup({"seed": 1, "best_of": 1, "deck_mode": "starter", "mode": mode, "bot_deck_pick": true})
		assert_bool(StatsObserver.counts_mastery(s, mode)).override_failure_message(mode).is_true()
	assert_bool(StatsObserver.counts_mastery(plain, "")).is_false()   # a scripted series
	assert_bool(StatsObserver.counts_mastery(plain, "tutorial")).is_false()


func test_the_versus_bot_warning_names_gems_and_card_progress() -> void:
	assert_str(SeriesGems.NO_GEMS_WARNING).is_equal("You will not earn gems or card progress from this duel")
	var opts := SessionOptions.new()
	opts.set_choose_bot_deck(true)
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	var p: Control = auto_free(UiProbe.leaf_panel(mm, "bot"))
	(p.find_child("DeckMode", true, false) as DeckModePicker).buttons[0].pressed.emit()
	var warn := p.find_child("NoGemsWarning", true, false) as Control
	assert_bool(warn.visible).is_true()
	assert_str((warn.find_child("Text", true, false) as Label).text).is_equal(SeriesGems.NO_GEMS_WARNING)
	opts.set_choose_bot_deck(false)
