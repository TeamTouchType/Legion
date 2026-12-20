extends GdUnitTestSuite
## Owner, 10 Dec 2026 (screenshot): "find why the bot is putting these in attack mode when they're gonna take loads of
## damage". The bot (seat 1) had two Basic Mages (8/6) in Attack stance, Tag Team - C (10/8) and Sparky (8/4) in
## Defense; the player had Tag Team - F 16/24, Magentric 22/16 and three Basic Dragons 14/12, all free to attack. An
## Attack-stance Mage is destroyed by any of them and its controller takes the excess as damage; in Defense it is
## destroyed for no damage. Here the two Attack-stance Mages were the difference between surviving the player's turn
## and losing.
##
## Root cause: BotForecast stopped playing out the opponent's reply as soon as it was lethal, so damage past 0 HP was
## not counted (and the units it had not reached yet counted as alive). Flipping one Mage to Defense still left the
## reply lethal, so it scored no better (worse, even: an earlier lethal left more units "alive"); only flipping both
## escaped, and the search never got that far.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")

const MAGE := TB.WATER                 # Basic Mage (Water) 8/6
const DRAGON := 131                    # Basic Dragon (Lightning): Lightning beats Water
const TAG_F := 9
const MAGENTRIC := 69
const TAG_C := 26
const SPARKY := 74
const HP := 40


func before_test() -> void:
	BotBudget.brisk()


func after_test() -> void:
	BotBudget.restore()


## The player's side of the owner's screenshot (seat 0), every unit in Attack stance.
func _player_side(m: MatchEngine) -> void:
	TB.unit(m, 0, TAG_F, 0, "atk", 16, 24)
	TB.unit(m, 0, MAGENTRIC, 1, "atk", 22, 16)
	TB.unit(m, 0, DRAGON, 2, "atk", 14, 12)
	TB.unit(m, 0, DRAGON, 3, "atk", 14, 12)
	TB.unit(m, 0, DRAGON, 4, "atk", 14, 12)


## Seat 1 (the bot) in its Setup Phase with no AP and no Hand, the player's side of the screenshot, and the bot's
## Tag Team - C and Sparky in Defense. Returns the match.
func _owner_board() -> MatchEngine:
	var m := TB.make()
	TB.to_turn2(m)
	m.players[1]["ap"] = 0
	m.players[1]["hand"].clear()
	_player_side(m)
	TB.unit(m, 1, TAG_C, 2, "def")
	TB.unit(m, 1, SPARKY, 3, "def")
	m.players[0]["hp"] = HP
	m.players[1]["hp"] = HP
	return m


## The owner's board with the two Basic Mages already on the bot's Field in `stance_a` / `stance_b`. Returns [m, mages].
func _owner_board_with_mages(stance_a: String = "atk", stance_b: String = "atk") -> Array:
	var m := _owner_board()
	var a := TB.unit(m, 1, MAGE, 0, stance_a)
	var b := TB.unit(m, 1, MAGE, 1, stance_b)
	return [m, [a, b]]


## Lets brain `b` play seat 1's turn until it ends (or the game does); every command must be legal.
func _play_turn(m: MatchEngine, b: BotBrain) -> void:
	for i in 40:
		if m.winner != -1 or (m.active != 1 and (m.pending.is_empty() or int(m.pending["player"]) != 1)):
			return
		var cmd := b.decide(m)
		if cmd.is_empty():
			return
		assert_str(m.submit(1, cmd)).is_equal("")


## Lets brain `b` play seat 1's Setup Phase (up to the Battle Phase).
func _play_setup(m: MatchEngine, b: BotBrain) -> void:
	for i in 20:
		if m.winner != -1 or m.active != 1 or (m.phase != MatchEngine.PHASE_MAIN1 and m.pending.is_empty()):
			return
		var cmd := b.decide(m)
		if cmd.is_empty():
			return
		assert_str(m.submit(1, cmd)).is_equal("")


func _stances(m: MatchEngine, units: Array) -> Array:
	return units.map(func(u): return String(m.cards[u]["stance"]) if m.unit_on_field(u) else "gone")


# ---------------------------------------------------------------- the root cause

func test_forecast_reply_counts_damage_past_lethal_so_each_defense_flip_scores_better() -> void:
	# Arrange
	var both_atk: Array = _owner_board_with_mages("atk", "atk")
	var one_def: Array = _owner_board_with_mages("def", "atk")
	var both_def: Array = _owner_board_with_mages("def", "def")
	var b := BotBrain.new(1, 3)
	# Act
	var v_atk := b.evaluate(both_atk[0])
	var v_one := b.evaluate(one_def[0])
	var v_def := b.evaluate(both_def[0])
	# Assert: every Mage moved to Defense saves the damage it leaks, even while the reply is still lethal.
	assert_float(v_one).is_greater(v_atk)
	assert_float(v_def).is_greater(v_one)


func test_forecast_reply_keeps_playing_after_lethal_and_reports_all_damage() -> void:
	# Arrange: both Mages in Attack: 62 damage is on offer (two Dragons on the Mages for 12 each, Tag Team - F and
	# Magentric direct once the Field is clear), well past the bot's 40 HP.
	var m: MatchEngine = _owner_board_with_mages("atk", "atk")[0]
	var forecast := BotForecast.new(BotWeights.new())
	var s := forecast.snapshot(m)
	s["active"] = 0
	# Act
	var r := forecast.battle(s, 0, false, true, true)
	# Assert
	assert_int(int(r["dmg"])).is_equal(62)
	assert_int(int(r["kills"])).is_equal(4)


# ---------------------------------------------------------------- units already on the Field

func test_owner_board_deep_bot_moves_both_attack_stance_mages_to_defense() -> void:
	# Arrange
	var t: Array = _owner_board_with_mages("atk", "atk")
	var m: MatchEngine = t[0]
	var b := BotBrain.new(1, 3)
	# Act
	_play_setup(m, b)
	# Assert
	assert_array(_stances(m, t[1])).is_equal(["def", "def"])


func test_owner_board_one_move_search_moves_both_attack_stance_mages_to_defense() -> void:
	# Arrange
	var t: Array = _owner_board_with_mages("atk", "atk")
	var m: MatchEngine = t[0]
	var b := BotBrain.new(1, 3)
	b.deep = false
	# Act
	_play_setup(m, b)
	# Assert
	assert_array(_stances(m, t[1])).is_equal(["def", "def"])


# ---------------------------------------------------------------- summons from the Hand

func test_owner_board_mages_summoned_from_hand_go_into_defense() -> void:
	# Arrange: the Mages in the bot's Hand with the AP to summon both.
	var m := _owner_board()
	var a := TB.card(m, 1, MAGE)
	var c := TB.card(m, 1, MAGE)
	m.players[1]["ap"] = 2
	var b := BotBrain.new(1, 3)
	# Act
	_play_turn(m, b)
	# Assert: whatever it summoned is in Defense when the player's turn starts.
	for u in [a, c]:
		if m.unit_on_field(u):
			assert_str(String(m.cards[u]["stance"])).is_equal("def")
	assert_int(m.winner).is_equal(-1)


# ---------------------------------------------------------------- effect summons (the stance prompt)

func test_summon_stance_quick_rule_picks_defense_against_stronger_attackers_that_beat_both_stances() -> void:
	# Arrange: a Mage the player's units destroy in either stance (Attack only adds the damage).
	var m := _owner_board()
	var u := TB.card(m, 1, MAGE)
	# Act
	var st := BotStance.summon_stance(m, u, 1)
	# Assert
	assert_str(st).is_equal("def")


func test_summon_stance_quick_rule_keeps_attack_when_nothing_beats_it() -> void:
	# Arrange: the player's only unit is weaker than the Mage.
	var m := TB.make()
	TB.to_turn2(m)
	TB.unit(m, 0, TB.FIRE, 0, "atk", 5, 5)
	var u := TB.card(m, 1, MAGE)
	# Act / Assert
	assert_str(BotStance.summon_stance(m, u, 1)).is_equal("atk")


func test_summon_stance_quick_rule_keeps_attack_on_an_empty_opposing_field() -> void:
	var m := TB.make()
	TB.to_turn2(m)
	var u := TB.card(m, 1, MAGE)
	assert_str(BotStance.summon_stance(m, u, 1)).is_equal("atk")


func test_stance_prompt_on_owner_board_is_answered_with_defense_shallow_and_deep() -> void:
	# Arrange: an effect summon, which asks the stance in a prompt (the zone first, then the stance).
	var m := _owner_board()
	var u := TB.card(m, 1, MAGE)
	m.push_frame(m.make_frame(u, 1, [{"op": "pick_slot", "zone": "unit", "as": "slot"},
		{"op": "pick_stance", "as": "stance", "slot": "$slot", "ask": true},
		{"op": "place", "target": "self", "slot": "$slot", "stance": "$stance"}], "effect summon"))
	m.run()
	assert_str(TB.choose(m, [TB.slot_label(0)])).is_equal("")
	assert_str(String(m.pending.get("kind", ""))).is_equal("stance")
	var b := BotBrain.new(1, 3)
	b.deep = false
	var def_i := -1
	for i in m.pending["options"].size():
		if String(m.pending["options"][i]["label"]) == SummonOps.STANCE_DEF_LABEL:
			def_i = i
	# Act
	var shallow := b.choose(b.belief(m), 0)
	var deep_i := b._cheap_index(m, m.pending)
	# Assert
	assert_array(shallow["indices"]).is_equal([def_i])
	assert_int(deep_i).is_equal(def_i)


# ---------------------------------------------------------------- Attack is still right

func test_lethal_race_on_an_empty_opposing_field_flips_the_mages_to_attack_and_wins() -> void:
	# Arrange: the player has no units and 16 HP: the two 8-ATK Mages in Defense are exactly lethal if they attack.
	var m := TB.make()
	TB.to_turn2(m)
	m.players[1]["ap"] = 0
	m.players[1]["hand"].clear()
	TB.unit(m, 1, MAGE, 0, "def")
	TB.unit(m, 1, MAGE, 1, "def")
	m.players[0]["hp"] = 16
	var b := BotBrain.new(1, 3)
	# Act
	_play_turn(m, b)
	# Assert
	assert_int(m.winner).is_equal(1)


func test_mage_from_hand_is_summoned_in_attack_against_an_empty_field() -> void:
	# Arrange: nothing on the player's Field: the Mage attacks directly this turn.
	var m := TB.make()
	TB.to_turn2(m)
	m.players[1]["hand"].clear()
	var u := TB.card(m, 1, MAGE)
	m.players[1]["ap"] = 1
	var start_hp: int = m.players[0]["hp"]
	var b := BotBrain.new(1, 3)
	# Act
	_play_setup(m, b)
	# Assert
	assert_bool(m.unit_on_field(u)).is_true()
	assert_str(String(m.cards[u]["stance"])).is_equal("atk")
	_play_turn(m, b)
	assert_int(int(m.players[0]["hp"])).is_less(start_hp)


func test_attack_stance_mage_that_beats_every_opposing_unit_stays_in_attack() -> void:
	# Arrange: the player's units are all weaker than the Mage: no reason to defend.
	var m := TB.make()
	TB.to_turn2(m)
	m.players[1]["ap"] = 0
	m.players[1]["hand"].clear()
	var u := TB.unit(m, 1, MAGE, 0, "atk")
	TB.unit(m, 0, TB.FIRE, 0, "atk", 4, 4)
	TB.unit(m, 0, TB.FIRE, 1, "atk", 4, 4)
	var b := BotBrain.new(1, 3)
	# Act
	_play_setup(m, b)
	# Assert
	assert_str(String(m.cards[u]["stance"])).is_equal("atk")
