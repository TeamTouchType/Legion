extends GdUnitTestSuite
## Card mastery counting (owner, 10 Dec 2026, design/card-collection.md): every real game counts (a bot series too, not
## the tutorial nor a scripted series), only the local seat's plays (Hand plays and Extra Deck summons), a win adds one
## to every card of the local deck once per game; a network client counts its own seat from its views.

const COLL := "user://test_card_mastery_observer.json"
const STATS := "user://test_card_mastery_observer_stats.json"
const BASIC := 1
const UNIT := 7
const FUSION := 59

var _stats_path := ""


func before_test() -> void:
	CardCollection.PATH = COLL
	_stats_path = PlayerStats.PATH
	PlayerStats.PATH = STATS
	_wipe()
	# Owner, 11 Dec 2026: only cards the player owns gain mastery (card_mastery_ownership_2026_12_11b_test.gd).
	for id in [BASIC, UNIT, FUSION]:
		CardCollection.grant(id)


func after_test() -> void:
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerStats.PATH = _stats_path
	StatsObserver.current = null
	StatsObserver.client = null


func _wipe() -> void:
	for p in [COLL, STATS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()


func _deck() -> Array:
	var d := [UNIT, UNIT, FUSION]
	for i in 17:
		d.append(BASIC)
	return d


## A series in `mode` observed from the start, both decks locked in (the game is running).
func _game(mode: String) -> Series:
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 3, "deck_mode": "starter", "names": ["A", "B"], "mode": mode})
	StatsObserver.attach(s, mode)
	s.submit(0, {"t": "custom_deck", "cards": _deck(), "name": "Mine"})
	s.submit(1, {"t": "custom_deck", "cards": _deck(), "name": "Theirs"})
	return s


func _uid(m: MatchEngine, p: int, id: int) -> int:
	for uid in m.cards:
		if int(m.cards[uid]["owner"]) == p and int(m.cards[uid]["id"]) == id:
			return uid
	return -1


func test_bot_series_counts_the_players_plays_only() -> void:
	var s := _game("bot")
	assert_object(StatsObserver.current).is_not_null()
	assert_bool(StatsObserver.current.record_stats).is_false()
	var m: MatchEngine = s.game
	m.note("play", {"uid": _uid(m, 0, UNIT), "p": 0})
	m.note("play", {"uid": _uid(m, 0, UNIT), "p": 0})
	m.note("play", {"uid": _uid(m, 1, UNIT), "p": 1})                       # the opponent's: not counted
	m.note("summon", {"uid": _uid(m, 0, FUSION), "p": 0, "from": "extra"})  # an Extra Deck summon counts
	m.note("summon", {"uid": _uid(m, 0, UNIT), "p": 0, "from": "limbo"})    # the Hand play was already counted
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(2)
	assert_int(CardCollection.mastery(FUSION)["plays"]).is_equal(1)
	assert_bool(FileAccess.file_exists(STATS)).is_false()                   # bot practice keeps no statistics


func test_a_won_game_counts_each_deck_card_once() -> void:
	var s := _game("bot")
	s.game.winner = 0
	s.note("game_over", {})
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(1)
	assert_int(CardCollection.mastery(FUSION)["wins"]).is_equal(1)
	assert_int(CardCollection.mastery(BASIC)["wins"]).is_equal(1)


func test_a_lost_game_counts_no_win() -> void:
	var s := _game("bot")
	s.game.winner = 1
	s.note("game_over", {})
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(0)


func test_tutorial_and_scripted_series_count_nothing() -> void:
	for mode in ["tutorial", ""]:
		var s := _game(mode)
		assert_object(StatsObserver.current).is_null()
		var m: MatchEngine = s.game
		m.note("play", {"uid": _uid(m, 0, UNIT), "p": 0})
		s.game.winner = 0
		s.note("game_over", {})
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(0)
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(0)


func test_engine_tracks_extra_deck_summons_for_views() -> void:
	var s := _game("bot")
	var m: MatchEngine = s.game
	m.note("play", {"uid": _uid(m, 0, UNIT), "p": 0})
	m.note("summon", {"uid": _uid(m, 0, FUSION), "p": 0, "from": "extra"})
	m.note("summon", {"uid": _uid(m, 1, FUSION), "p": 1, "from": "extra"})
	assert_dict(MatchView.mastery_plays(m, 0)).is_equal({str(UNIT): 1, str(FUSION): 1})
	assert_dict(MatchView.mastery_plays(m, 1)).is_equal({str(FUSION): 1})
	assert_dict(MatchView.build(m, 0)["mastery_plays"]).is_equal({str(UNIT): 1, str(FUSION): 1})


func test_network_client_counts_its_own_plays_and_wins_from_views() -> void:
	var base := {"you": 1, "stage": "game", "game_no": 1, "tel_ids": {"series": "s1"}, "history": []}
	var v := base.duplicate(true)
	v["match"] = {"turn": 1, "active": 1, "mastery_plays": {str(UNIT): 1}}
	StatsObserver.client_view(v, "steam")
	v["match"]["mastery_plays"] = {str(UNIT): 2, str(FUSION): 1}
	StatsObserver.client_view(v, "steam")
	StatsObserver.client_view(v, "steam")       # the same view again counts nothing more
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(2)
	assert_int(CardCollection.mastery(FUSION)["plays"]).is_equal(1)
	# Game 1 won by the client (seat 1): every card of its deck gets a win, once even if the view repeats.
	var over := base.duplicate(true)
	over["stage"] = "rewards"
	over["history"] = [{"game": 1, "winner": 1, "turns": 6}]
	over["deck"] = [{"id": UNIT}, {"id": UNIT}, {"id": FUSION}]
	StatsObserver.client_view(over, "steam")
	StatsObserver.client = null                  # a restarted client sees the same end again
	StatsObserver.client_view(over, "steam")
	assert_int(CardCollection.mastery(UNIT)["wins"]).is_equal(1)
	assert_int(CardCollection.mastery(FUSION)["wins"]).is_equal(1)
	# Game 2 starts the play counts again from nothing.
	var g2 := base.duplicate(true)
	g2["game_no"] = 2
	g2["match"] = {"turn": 1, "active": 0, "mastery_plays": {str(UNIT): 1}}
	StatsObserver.client_view(g2, "steam")
	assert_int(CardCollection.mastery(UNIT)["plays"]).is_equal(3)
