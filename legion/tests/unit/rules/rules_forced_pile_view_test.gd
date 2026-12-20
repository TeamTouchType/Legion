extends GdUnitTestSuite
## A choice from the opponent's hidden pile (Into the Void 101) shows its chooser the cards as they are: at their owner's
## cost, and building that view changes nothing in the match.

const INTO_THE_VOID := 101
const COUNCIL := 139        # Power: your Spells cost 1 AP less
const HYPNOTISE := 180      # a 2 AP Spell


## Player 0 choosing from player 1's Spent, which holds a Hypnotise: [match, its uid].
func _choosing(council_of: int) -> Array:
	var m := TB.make()
	TB.power(m, council_of, COUNCIL)
	var theirs := TB.card(m, 1, HYPNOTISE, "spent")
	TB.cast(m, 0, INTO_THE_VOID)
	return [m, theirs]


func _shown(m: MatchEngine, viewer: int, uid: int) -> Dictionary:
	for o in MatchView.build(m, viewer)["pending"].get("options", []):
		if int(o.get("card", {}).get("uid", -1)) == uid:
			return o["card"]
	return {}


# @cards 101
func test_c101_a_card_of_the_opponents_pile_shows_its_owners_cost() -> void:
	for council_of in [0, 1]:
		# Arrange
		var made := _choosing(council_of)
		var m: MatchEngine = made[0]
		var uid: int = made[1]
		# Act
		var card := _shown(m, 0, uid)
		# Assert: the chooser's own Magical Council does not make the opponent's card cheaper, its owner's does
		var cost: int = 2 - council_of
		assert_int(m.current_cost(uid)).is_equal(cost)
		assert_int(int(card["cost"])).is_equal(cost)
		assert_str(String(card["cost_text"])).is_equal("%d AP" % cost)
		assert_int(int(card["owner"])).is_equal(1)


# @cards 101
func test_c101_the_other_seats_learn_nothing_from_the_choice() -> void:
	var made := _choosing(0)
	var m: MatchEngine = made[0]
	# The pile's owner sees their own card in their own Spent, never the options; a spectator sees neither.
	assert_bool(MatchView.build(m, 1)["pending"].has("options")).is_false()
	for sp in [MatchView.build_spectator(m, 0), MatchView.build_spectator(m, 1)]:
		assert_bool(sp["pending"].has("options")).is_false()
		assert_bool(var_to_str(sp).contains("Hypnotise")).is_false()
	assert_bool(var_to_str(MatchView.build(m, 0)["players"][1]).contains("Hypnotise")).is_false()


func test_building_a_view_writes_to_no_card() -> void:
	# Arrange: every card refuses a write
	var made := _choosing(0)
	var m: MatchEngine = made[0]
	for u in m.cards:
		(m.cards[u] as Dictionary).make_read_only()
	# Act
	var card := _shown(m, 0, int(made[1]))
	MatchView.build(m, 1)
	MatchView.build_spectator(m, 0)
	# Assert: built to the end
	assert_str(String(card.get("name", ""))).is_equal("Hypnotise")
