extends GdUnitTestSuite
## Owner, 11 Dec 2026 (group K): "playing a card in draft you have not unlocked should not get you progress on that cards
## tier upgrades". Mastery plays and wins (CardCollection.record_play / record_plays / record_win) count only for cards
## the player owns a copy of (CardCollection.earns_mastery), in every mode (draft, Structure and campaign decks alike;
## the coordinator's reading, flagged to the owner). MasteryWatch never announces a tier of an unowned card.

const COLL := "user://test_card_mastery_ownership.json"
const STATS := "user://test_card_mastery_ownership_stats.json"
const DraftHelper := preload("res://tests/helpers/draft_helper.gd")
const UNIT := 7       # Tag Team - B
const SPELL := 80     # Wings of Aurenthor
const FUSION := 59    # Abysslord the Tidecaller

var _stats_path := ""
var _saved_auto := false


func before_test() -> void:
	CardCollection.PATH = COLL
	_stats_path = PlayerStats.PATH
	PlayerStats.PATH = STATS
	_saved_auto = MasteryNotice.auto_show
	_wipe()
	MasteryWatch.reset()


func after_test() -> void:
	var a := MasteryNotice.active()
	if a != null:
		a.free()
	MasteryNotice.auto_show = _saved_auto
	MasteryWatch.reset()
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerStats.PATH = _stats_path
	StatsObserver.current = null
	StatsObserver.client = null


func _wipe() -> void:
	for p in [COLL, STATS, COLL + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()


func _uid(m: MatchEngine, p: int, id: int) -> int:
	for uid in m.cards:
		if int(m.cards[uid]["owner"]) == p and int(m.cards[uid]["id"]) == id:
			return uid
	return -1


## A drafted Versus Bot series observed from the start, both drafts confirmed (the game is running).
func _draft_game() -> Series:
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 3, "deck_mode": "draft", "mode": "bot", "names": ["A", "Bot"]})
	StatsObserver.attach(s, "bot")
	for p in 2:
		var guard := 0
		while not s.draft_complete(p) and guard < 100:
			assert_str(s.submit(p, {"t": "draft_pick", "index": 0})).is_empty()
			guard += 1
		assert_str(DraftHelper.confirm(s, p)).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	return s


## Two distinct card ids of seat 0's drafted deck that are played from the Hand (not the Basic Unit, not the Extra Deck).
func _two_main_cards(s: Series) -> Array:
	var out := []
	for id in s.decks[0]:
		var cat := String(CardDB.get_def(int(id))["category"])
		if cat == "basic_unit" or CardDB.is_extra_category(cat) or out.has(int(id)):
			continue
		out.append(int(id))
		if out.size() == 2:
			break
	return out


# ------------------------------------------------------------------------------------------------------------- draft

func test_a_draft_game_gives_an_unowned_card_no_plays_and_no_wins() -> void:
	# Arrange: a drafted deck; the player owns a copy of one of its cards, not of the other
	var s := _draft_game()
	var ids := _two_main_cards(s)
	assert_int(ids.size()).is_equal(2)
	var owned := int(ids[0])
	var unowned := int(ids[1])
	CardCollection.grant(owned)
	var m: MatchEngine = s.game
	# Act: both are played from the Hand, then the player wins the game
	m.note("play", {"uid": _uid(m, 0, owned), "p": 0})
	m.note("play", {"uid": _uid(m, 0, unowned), "p": 0})
	s.game.winner = 0
	s.note("game_over", {})
	# Assert: the unowned card gains nothing; the owned one progresses
	assert_int(CardCollection.mastery(unowned)["plays"]).is_equal(0)
	assert_int(CardCollection.mastery(unowned)["wins"]).is_equal(0)
	assert_int(CardCollection.tier(unowned)).is_equal(0)
	assert_int(CardCollection.mastery(owned)["plays"]).is_equal(1)
	assert_int(CardCollection.mastery(owned)["wins"]).is_equal(1)


func test_a_draft_extra_deck_summon_of_an_unowned_card_counts_nothing() -> void:
	var s := _draft_game()
	var extra := -1
	for id in s.decks[0]:
		if CardDB.is_extra_category(String(CardDB.get_def(int(id))["category"])):
			extra = int(id)
			break
	assert_int(extra).is_not_equal(-1)
	var m: MatchEngine = s.game
	m.note("summon", {"uid": _uid(m, 0, extra), "p": 0, "from": "extra"})
	assert_int(CardCollection.mastery(extra)["plays"]).is_equal(0)


# ----------------------------------------------------------------------------------------------- every other mode

func test_a_structure_deck_game_gives_unowned_cards_nothing() -> void:
	# Arrange: a Versus Bot series on the prebuilt Structure decks (no ownership needed to play them)
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 1, "mode": "bot"})
	StatsObserver.attach(s, "bot")
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	var first := int(s.decks[0][0])
	# Act
	s.game.change_hp(1, -999, " (test)")
	s._on_game_over()
	# Assert
	assert_int(CardCollection.mastery(first)["wins"]).is_equal(0)


func test_record_functions_skip_cards_not_owned() -> void:
	CardCollection.record_play(UNIT)
	CardCollection.record_plays({UNIT: 3, SPELL: 2})
	assert_bool(CardCollection.record_win([UNIT, SPELL], "g:unowned")).is_false()
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(0)
	assert_int(CardCollection.mastery(SPELL)["wins"]).is_equal(0)
	assert_bool(CardCollection.earns_mastery(UNIT)).is_false()
	# Owned: it counts, the unowned one in the same calls still does not.
	CardCollection.grant(UNIT)
	assert_bool(CardCollection.earns_mastery(UNIT)).is_true()
	CardCollection.record_plays({UNIT: 3, SPELL: 2})
	assert_bool(CardCollection.record_win([UNIT, SPELL], "g:owned")).is_true()
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(3)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(1)
	assert_int(CardCollection.mastery(SPELL)["plays"]).is_equal(0)
	assert_int(CardCollection.mastery(SPELL)["wins"]).is_equal(0)


func test_an_old_win_does_not_count_once_the_card_is_bought() -> void:
	# A game won with an unowned card is keyed as counted, so a re-shown game end after buying the card adds nothing.
	CardCollection.record_win([UNIT], "g:s1:1")
	CardCollection.grant(UNIT)
	assert_bool(CardCollection.record_win([UNIT], "g:s1:1")).is_false()
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(0)


func test_progress_from_before_stays_on_an_unowned_card() -> void:
	# Arrange: plays counted before the rule (no copy owned)
	var f := FileAccess.open(COLL, FileAccess.WRITE)
	f.store_string(JSON.stringify({"mastery": {str(UNIT): {"plays": 3, "wins": 0}}}))
	f.close()
	CardCollection.reset_cache()
	# Act
	CardCollection.record_play(UNIT)
	# Assert
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(3)   # kept, not raised
	assert_int(CardCollection.tier(UNIT)).is_equal(2)


# ------------------------------------------------------------------------------------------------- tier-up notice

func _reach(id: int, t: int) -> void:
	var d: Dictionary = CardCollection.tiers()[t - 1]
	var st := CardCollection.snapshot()
	st["mastery"][str(id)] = {"plays": int(d["plays"]), "wins": int(d["wins"])}
	var f := FileAccess.open(COLL, FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()
	CardCollection.reset_cache()


func test_the_tier_up_notice_is_quiet_for_unowned_cards() -> void:
	# Arrange: an owned card and an unowned one both rise (the unowned one by a cloud merge from another device)
	MasteryNotice.auto_show = true
	CardCollection.grant(UNIT)
	MasteryWatch.prime()
	_reach(UNIT, 2)
	_reach(SPELL, 3)
	# Act
	var got := MasteryWatch.take()
	# Assert: only the owned card is announced
	assert_array(got.map(func(e): return int(e["id"]))).is_equal([UNIT])
	# Buying the card later announces nothing old: the baseline moved on.
	CardCollection.grant(SPELL)
	assert_bool(MasteryWatch.has_pending()).is_false()
	assert_array(MasteryWatch.take()).is_empty()


func test_no_notice_shows_when_only_unowned_cards_rose() -> void:
	MasteryNotice.auto_show = true
	MasteryWatch.prime()
	_reach(FUSION, 4)
	assert_bool(MasteryWatch.has_pending()).is_false()
	assert_object(MasteryNotice.show_pending(self)).is_null()
	assert_object(MasteryNotice.active()).is_null()
