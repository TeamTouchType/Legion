extends GdUnitTestSuite
## Draft bonus card (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): once every card
## is drafted and before the draft is confirmed, `draft_bonus` adds Fusion Configuration (82) or Rune
## Stone (83) to the drafted Main Deck; card_id -1 removes only the bonus copy. The bonus copy joins
## the deck when it locks in. Draft view fields `bonus` and `bonus_options`.

const DraftHelper := preload("res://tests/helpers/draft_helper.gd")

const SMALL := {"unit": 2, "spell": 1, "trap": 0, "power": 0, "extra": 0}
const FUSION_CONFIGURATION := 82
const RUNE_STONE := 83


func _series() -> Series:
	var s := Series.new()
	s.setup({"seed": 13, "deck_mode": "draft", "draft_quota": SMALL})
	return s


func _pick_all(s: Series, p: int) -> void:
	while not s.draft_complete(p):
		assert_str(s.submit(p, {"t": "draft_pick", "index": 0})).is_empty()


func test_draft_view_offers_the_bonus_options() -> void:
	# Arrange
	var s := _series()
	# Act
	var dv: Dictionary = s.view_for(0)["draft"]
	# Assert
	assert_array(dv["bonus_options"]).is_equal([FUSION_CONFIGURATION, RUNE_STONE])
	assert_int(int(dv["bonus"])).is_equal(-1)


func test_bonus_is_refused_before_the_draft_is_complete() -> void:
	# Arrange
	var s := _series()
	# Act
	var err := s.submit(0, {"t": "draft_bonus", "card_id": RUNE_STONE})
	# Assert
	assert_str(err).is_not_empty()
	assert_int(int(s.draft[0].get("bonus", -1))).is_equal(-1)


func test_bonus_card_joins_the_main_deck_when_it_locks() -> void:
	# Arrange
	var s := _series()
	_pick_all(s, 0)
	# Act
	assert_str(s.submit(0, {"t": "draft_bonus", "card_id": RUNE_STONE})).is_empty()
	assert_int(int(s.view_for(0)["draft"]["bonus"])).is_equal(RUNE_STONE)
	assert_str(DraftHelper.confirm(s, 0)).is_empty()
	# Assert
	var drafted: Array = s.draft[0]["picked"]
	assert_int(s.decks[0].size()).is_equal(drafted.size() + int(s.cfg["draft"]["basic_copies"]) + 1)
	assert_int(s.decks[0].count(RUNE_STONE)).is_equal(drafted.count(RUNE_STONE) + 1)
	assert_int(s.deck_upgrades[0].size()).is_equal(s.decks[0].size())


func test_bonus_can_be_switched_and_minus_one_removes_only_the_bonus() -> void:
	# Arrange
	var s := _series()
	_pick_all(s, 0)
	var picked_before: Array = s.draft[0]["picked"].duplicate()
	s.submit(0, {"t": "draft_bonus", "card_id": RUNE_STONE})
	# Act
	assert_str(s.submit(0, {"t": "draft_bonus", "card_id": FUSION_CONFIGURATION})).is_empty()
	assert_int(int(s.draft[0]["bonus"])).is_equal(FUSION_CONFIGURATION)
	assert_str(s.submit(0, {"t": "draft_bonus", "card_id": -1})).is_empty()
	# Assert
	assert_int(int(s.draft[0]["bonus"])).is_equal(-1)
	assert_array(s.draft[0]["picked"]).is_equal(picked_before)
	DraftHelper.confirm(s, 0)
	assert_int(s.decks[0].size()).is_equal(picked_before.size() + int(s.cfg["draft"]["basic_copies"]))


func test_bonus_refuses_a_card_outside_the_options() -> void:
	# Arrange
	var s := _series()
	_pick_all(s, 0)
	# Act / Assert
	assert_str(s.submit(0, {"t": "draft_bonus", "card_id": 13})).is_not_empty()
	assert_int(int(s.draft[0]["bonus"])).is_equal(-1)


func test_bonus_is_refused_after_the_draft_is_confirmed() -> void:
	# Arrange
	var s := _series()
	_pick_all(s, 0)
	DraftHelper.confirm(s, 0)
	# Act
	var err := s.submit(0, {"t": "draft_bonus", "card_id": RUNE_STONE})
	# Assert
	assert_str(err).is_not_empty()
	assert_int(s.decks[0].count(RUNE_STONE)).is_equal(s.draft[0]["picked"].count(RUNE_STONE))


func test_bonus_is_refused_in_a_starter_series() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 13})
	# Act / Assert
	assert_str(s.submit(0, {"t": "draft_bonus", "card_id": RUNE_STONE})).is_not_empty()


func test_draft_bonus_options_come_from_config() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 13, "deck_mode": "draft", "draft_quota": SMALL, "draft_bonus_cards": [RUNE_STONE]})
	_pick_all(s, 0)
	# Act / Assert
	assert_array(s.view_for(0)["draft"]["bonus_options"]).is_equal([RUNE_STONE])
	assert_str(s.submit(0, {"t": "draft_bonus", "card_id": FUSION_CONFIGURATION})).is_not_empty()
