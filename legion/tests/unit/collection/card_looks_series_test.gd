extends GdUnitTestSuite
## Card collection in a match (owner, 10 Dec 2026, design/card-collection.md): a custom deck's copy cosmetics ("looks":
## finish, alt art, chosen border) become per-instance looks every card view shows, to both seats; Structure decks and
## the bot's deck show default cards; hostile looks are cleaned; a saved series keeps them.

const PATH := "user://test_card_looks_series.json"
const BASIC := 1
const UNIT := 7
const FUSION := 59


func before_test() -> void:
	CardCollection.PATH = PATH
	_wipe()


func after_test() -> void:
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	CardCollection.reset_cache()


func _deck() -> Array:
	var d := [UNIT, UNIT, FUSION]
	for i in 17:
		d.append(BASIC)
	return d


func _series() -> Series:
	var s := Series.new()
	s.setup({"seed": 4, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	return s


## The uids of seat p's instances of card `id`, in deck order (instances are created in deck order with fresh uids,
## so the setup order is the order the engine assigned looks in).
func _instances(m: MatchEngine, p: int, id: int) -> Array:
	var out := []
	for uid in m.cards:
		if int(m.cards[uid]["owner"]) == p and int(m.cards[uid]["id"]) == id:
			out.append(uid)
	return out


## Puts instance `uid` of seat p on the Field (visible to both seats).
func _to_field(m: MatchEngine, p: int, uid: int, slot: int) -> void:
	for z in ["hand", "draw"]:
		m.players[p][z].erase(uid)
	m.place_unit(uid, p, slot, "atk")


func test_custom_deck_looks_reach_both_seats_views() -> void:
	var s := _series()
	var looks := {str(UNIT): {"v": ["holo", "common"], "b": "gold"}, str(FUSION): {"v": ["alt_super"], "b": "standard"}}
	assert_str(s.submit(0, {"t": "custom_deck", "cards": _deck(), "name": "Mine", "looks": looks})).is_empty()
	assert_str(s.submit(1, {"t": "pick_starter", "index": 0})).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	var m: MatchEngine = s.game
	var units := _instances(m, 0, UNIT)
	assert_int(units.size()).is_equal(2)
	var got := units.map(func(u): return m.cards[u].get("look", {}))
	# One holo with the gold border, one common with the gold border (in whichever order the uids came).
	assert_array(got).contains_exactly_in_any_order([{"finish": "holo", "border": "gold"}, {"border": "gold"}])
	var holo: int = units[0] if got[0].has("finish") else units[1]
	_to_field(m, 0, holo, 0)
	for viewer in [0, 1]:
		var v := MatchView.card_view(m, holo, viewer)
		assert_str(String(v.get("finish", ""))).is_equal("holo")
		assert_str(String(v.get("border", ""))).is_equal("gold")
		assert_bool(v.get("art") is Dictionary).is_true()       # the art dictionary is untouched
	var f: int = _instances(m, 0, FUSION)[0]
	assert_dict(m.cards[f]["look"]).is_equal({"finish": "gilded", "alt_art": true, "alt_rarity": "super"})
	assert_bool(MatchView.card_view(m, f, 0).get("alt_art", false)).is_true()
	# The Structure deck seat shows default cards; basics without a look carry no keys.
	for uid in m.cards:
		if int(m.cards[uid]["owner"]) == 1:
			assert_bool(m.cards[uid].has("look")).is_false()
	var b: int = _instances(m, 0, BASIC)[0]
	assert_bool(MatchView.card_view(m, b, 0).has("finish")).is_false()


func test_hostile_looks_fall_back_to_default() -> void:
	var s := _series()
	var looks := {str(UNIT): {"v": ["rainbow", 7], "b": "diamond"}, str(BASIC): {"v": ["alt_ultra"], "b": "gold"},
		"x": 5, "99999": {"v": ["holo"]}}
	assert_str(s.submit(0, {"t": "custom_deck", "cards": _deck(), "name": "Mine", "looks": looks})).is_empty()
	assert_dict(s.seat_looks(0)).is_equal({str(BASIC): {"v": ["holo"], "b": "gold"}})   # alt art only on Extra Deck cards
	assert_str(s.submit(1, {"t": "custom_deck", "cards": _deck(), "name": "Theirs", "looks": "junk"})).is_empty()
	assert_dict(s.seat_looks(1)).is_empty()


func test_structure_deck_clears_looks_and_saves_keep_them() -> void:
	var s := _series()
	s.set_seat_looks(1, {str(UNIT): {"v": ["holo"], "b": "standard"}})
	s.submit(1, {"t": "pick_starter", "index": 0})
	assert_dict(s.seat_looks(1)).is_empty()
	s.set_seat_looks(0, {str(UNIT): {"v": ["foil"], "b": "standard"}})
	var back: Variant = JSON.parse_string(JSON.stringify(s.cfg))
	assert_dict(back["looks"][0]).is_equal({str(UNIT): {"v": ["foil"], "b": "standard"}})


func test_bot_deck_pick_strips_looks() -> void:
	var host := LocalHost.new()
	add_child(host)
	host.start({"seed": 5, "best_of": 1, "deck_mode": "starter", "mode": "bot", "bot_deck_pick": true, "names": ["A", "Bot"]})
	host.handle(0, {"t": "bot_deck", "deck": {"t": "custom_deck", "cards": _deck(), "name": "For the bot",
		"looks": {str(UNIT): {"v": ["holo", "holo"], "b": "gold"}}}})
	assert_bool(host.series.deck_ready[1]).is_true()
	assert_dict(host.series.seat_looks(1)).is_empty()
	host.queue_free()
