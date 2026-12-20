extends GdUnitTestSuite
## MatchEngine.normalise_cmd: a command read from JSON (every number a float), or with a field of the wrong kind, is
## converted once, as it arrives.


func test_a_command_from_json_plays_as_one_with_whole_numbers() -> void:
	# Arrange
	var m := TB.make()
	var uid := TB.card(m, 0, TB.WATER)
	m.players[0]["ap"] = 5
	var sent := {"t": "summon", "uid": float(uid), "stance": "def"}
	# Act / Assert: the summon, then the answer to its zone prompt
	assert_str(m.submit(0, sent)).is_equal("")
	assert_str(m.submit(0, {"t": "choose", "id": float(m.pending["id"]), "indices": [0.0]})).is_equal("")
	assert_str(String(m.cards[uid]["zone"])).is_equal("unit")
	assert_str(String(m.cards[uid]["stance"])).is_equal("def")
	assert_float(sent["uid"]).is_equal(float(uid))   # the sender's dictionary is not changed


func test_a_command_with_fields_of_the_wrong_kind_is_refused() -> void:
	var m := TB.make()
	for cmd in [{"t": 5}, {}, {"t": "summon", "uid": {}}, {"t": "summon", "uid": null}, {"t": "choose", "id": [], "indices": "x"},
			{"t": "cancel", "id": {}}, {"t": "ability", "uid": true, "idx": []}, {"t": "trap_prompts", "mode": 3}]:
		assert_str(m.submit(0, cmd)).override_failure_message(str(cmd)).is_not_equal("")
