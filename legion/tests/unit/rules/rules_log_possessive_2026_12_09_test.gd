extends GdUnitTestSuite
## Design review m4 (batch 4, 9 Dec 2026): the game log read "Tidepool Fishers's AP is set to 2" and "GAME OVER:
## Tidepool Fishers Wins". A name ending in s takes a bare apostrophe ("Tidepool Fishers' AP"), every other name "'s",
## through one helper (GameCore.possessive); the winner line is in sentence case ("GAME OVER: Briar wins").

const FISHERS := "Tidepool Fishers"
const BRIAR := "Briar"


func _log(m: MatchEngine) -> Array:
	return m.log_entries.map(func(e): return String(e["pub"]))


func test_possessive_adds_an_apostrophe_s_or_a_bare_apostrophe_after_s() -> void:
	assert_str(GameCore.possessive(BRIAR)).is_equal("Briar's")
	assert_str(GameCore.possessive(FISHERS)).is_equal("Tidepool Fishers'")
	assert_str(GameCore.possessive("ATLAS")).is_equal("ATLAS'")
	assert_str(GameCore.possessive("Bot")).is_equal("Bot's")


func test_ap_line_of_a_player_whose_name_ends_in_s_has_a_bare_apostrophe() -> void:
	# Arrange
	var m := TB.make()
	m.players[1]["name"] = FISHERS
	# Act: player 1's turn starts (its AP is set).
	TB.to_turn2(m)
	# Assert
	var lines := _log(m).filter(func(t): return String(t).contains("AP is set to"))
	assert_bool(lines.any(func(t): return String(t).begins_with("Tidepool Fishers' AP is set to"))).is_true()
	assert_bool(lines.any(func(t): return String(t).contains("Fishers's"))).is_false()


func test_ap_line_of_any_other_player_keeps_apostrophe_s() -> void:
	var m := TB.make()
	m.players[1]["name"] = BRIAR
	TB.to_turn2(m)
	assert_bool(_log(m).any(func(t): return String(t).begins_with("Briar's AP is set to"))).is_true()


func test_game_over_line_is_sentence_case() -> void:
	# Arrange
	var m := TB.make()
	m.players[0]["name"] = FISHERS
	# Act
	m.end_game(0, "test")
	# Assert
	assert_array(_log(m)).contains(["GAME OVER: Tidepool Fishers wins"])
