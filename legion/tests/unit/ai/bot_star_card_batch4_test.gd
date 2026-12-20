extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "Campaign deck bots should have an added rule to encourage bringing out their named
## card, if a deck's main card is Underworld King it should prioritise bringing that card out". BotBrain.star_card is
## worth W_STAR more on the bot's Field, and the campaign fight hands the deck's main card to its bot.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")

const A := 1   # Basic Mage (Water, 8/8, cost 1)
const B := 4   # Basic Beast (Water, 8/8, cost 1): the same unit in all but name


func before_test() -> void:
	BotBudget.brisk()


func after_test() -> void:
	BotBudget.restore()


## The bot's (seat 1) Setup Phase with exactly 1 AP and two identical cost-1 units in Hand.
func _bot_turn() -> Array:
	var m := TB.make(11)
	while m.active != 1 or m.turn < 2 or m.phase != MatchEngine.PHASE_MAIN1:
		m.submit(m.active, {"t": "next_phase"})
	m.players[1]["hand"] = []
	var a := TB.card(m, 1, A, "hand")
	var b := TB.card(m, 1, B, "hand")
	m.players[1]["ap"] = 1
	return [m, a, b]


func _first_summon(star: int) -> int:
	var r := _bot_turn()
	var m: MatchEngine = r[0]
	var brain := BotBrain.new(1, 5)
	brain.star_card = star
	var cmd := brain.decide(m)
	# The planner may lead with a non-summon step; play until its first summon.
	for i in 6:
		if String(cmd.get("t", "")) == "summon" or cmd.is_empty():
			break
		m.submit(1, cmd)
		cmd = brain.decide(m)
	return int(m.cards[int(cmd.get("uid", -1))]["id"]) if String(cmd.get("t", "")) == "summon" else -1


func test_the_bot_summons_its_star_card_first() -> void:
	assert_int(_first_summon(A)).is_equal(A)
	assert_int(_first_summon(B)).is_equal(B)


func test_the_star_is_worth_more_on_the_field_only_for_the_bot() -> void:
	var r := _bot_turn()
	var m: MatchEngine = r[0]
	var brain := BotBrain.new(1, 5)
	assert_float(brain.star_value(m)).is_equal(0.0)
	brain.star_card = A
	assert_float(brain.star_value(m)).is_equal(brain.w.w_star_hand)   # in Hand, playable this turn
	TB.unit(m, 1, A, 0, "atk")
	assert_float(brain.star_value(m)).is_equal(brain.w.w_star + brain.w.w_star_hand)
	TB.unit(m, 0, A, 0, "atk")                                          # the opponent's copy counts for nothing
	assert_float(brain.star_value(m)).is_equal(brain.w.w_star + brain.w.w_star_hand)


func test_a_campaign_fight_names_its_decks_main_card() -> void:
	var run := CampaignRun.create("STARCARD")
	run.state = "map"
	run.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	run.upgrades = [[], [], [], [], [], [], [], []]
	var id: int = run.reachable()[0]
	var cfg := run.series_config("combat", id)
	assert_int(int(cfg["campaign_room"]["enemy_main"])).is_equal(int(run.room(id)["art"]))


## Short of AP for its main card (Underworld King, cost 3, with 2 AP), the bot sacrifices its least valuable unit,
## then summons the card.
func test_short_of_ap_the_bot_sacrifices_its_weakest_unit_then_summons_its_star() -> void:
	const KING := 219
	var r := _bot_turn()
	var m: MatchEngine = r[0]
	m.players[1]["hand"] = []
	var king := TB.card(m, 1, KING, "hand")
	var weak := TB.unit(m, 1, B, 3, "atk", 2, 2)
	TB.unit(m, 1, A, 4, "atk", 30, 30)
	m.players[1]["ap"] = 2
	var brain := BotBrain.new(1, 5)
	brain.star_card = KING
	var first := brain.star_command(m)
	assert_str(String(first.get("t", ""))).is_equal("sacrifice")
	assert_int(int(first.get("uid", -1))).is_equal(weak)
	assert_str(m.submit(1, first)).is_equal("")
	var second := brain.star_command(m)
	assert_str(String(second.get("t", ""))).is_equal("summon")
	assert_int(int(second.get("uid", -1))).is_equal(king)
	# Without a star, nothing is forced.
	brain.star_card = -1
	assert_bool(brain.star_command(m).is_empty()).is_true()
