extends GdUnitTestSuite
## A guest records games from the views the host sends. What such a view names is checked first: a card that does not
## exist, or a seat that does not, is never kept in the statistics or reported.

const KNOWN := 13
const NOWHERE := 987654

var telemetry: Array = []


func before_test() -> void:
	PlayerStats.clear()
	StatsObserver.client = null
	telemetry = []


func after_test() -> void:
	PlayerStats.clear()
	StatsObserver.client = null


## The host's view after game 1, which the guest in seat `you` won.
func _view(deck: Array, you: Variant = 1) -> Dictionary:
	return {"you": you, "stage": "rewards", "game_no": 1, "best_of": 3, "deck_mode": "starter", "deck_name": "Embers", "scores": [0, 1],
		"tel_ids": {"series": "a".repeat(32), "game": "b".repeat(32)}, "deck": deck, "history": [{"game": 1, "winner": 1, "turns": 8, "hp": [0, 20]}]}


func test_only_cards_that_exist_are_recorded() -> void:
	StatsObserver.client_view(_view([{"id": KNOWN}, {"id": KNOWN}, {"id": NOWHERE}, NOWHERE + 1, -4, "13", null, {"id": "x"}]), "lan")
	var duels: Array = PlayerStats.load_data()["duels"]
	assert_array(duels).has_size(1)
	assert_dict(duels[0]["cards"]).is_equal({str(KNOWN): 2})


func test_a_card_since_replaced_still_counts() -> void:
	var retired: int = CardDB.RETIRED.keys()[0]
	StatsObserver.client_view(_view([{"id": retired}]), "lan")
	assert_dict(PlayerStats.load_data()["duels"][0]["cards"]).is_equal({str(retired): 1})


func test_a_seat_that_does_not_exist_records_nothing(you: Variant, test_parameters := [[7], [-1]]) -> void:
	StatsObserver.client_view(_view([{"id": KNOWN}], you), "lan")
	var over := _view([{"id": KNOWN}], you)
	over["stage"] = "over"
	StatsObserver.client_view(over, "lan")
	assert_array(PlayerStats.load_data()["duels"]).is_empty()
	assert_array(PlayerStats.load_data()["series"]).is_empty()


func test_only_cards_that_exist_are_reported() -> void:
	var c := TelemetryCollector.new()
	c.emit_item = func(_kind: String, _id: String, _state: String, _mode: String, body: Dictionary) -> void: telemetry.append(body)
	var v := _view([{"id": KNOWN}, {"id": NOWHERE}, {"id": -4}])
	v["stage"] = "game"
	c.on_client_view(v, "lan")
	var deck: Dictionary = telemetry[0]["gclient"]["deck"]
	assert_int(int(deck["size"])).is_equal(1)
	assert_dict(deck["main"]).is_equal({str(KNOWN): 1})
