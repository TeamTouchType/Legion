extends GdUnitTestSuite
## The bot's battle model (BotForecast) against the engine: the same targets and the same result for every attack. A new
## immunity, status or guard added to the engine only turns this red.

const PLANT := 220                     # Parasitic Carnivore Plant: cannot be destroyed by battle with an Earth Unit
const MANS_BEST_FRIEND := 73           # warrior_guard
const ELEMENTAL_MASTERY := "elemental_mastery"
const BOARDS := 400
const STATUSES := ["pierce", "burn", "eternal", "infiltrate", "curse", "debilitate"]

var _forecast := BotForecast.new(BotWeights.new())


## Seat 1's Battle Phase of turn 2, both Hands empty.
func _battle_board() -> MatchEngine:
	var m := TB.make()
	TB.p1_battle(m)
	for p in 2:
		m.players[p]["hand"].clear()
	return m


func _basic_warrior() -> int:
	for d in CardDB.all():
		if d["category"] == "basic_unit" and d["race"] == "Warrior":
			return int(d["id"])
	return -1


func _record_of(s: Dictionary, u: int) -> Dictionary:
	for r in s["units"]:
		if int(r["u"]) == u:
			return r
	return {}


func test_targets_and_results_equal_the_engines_on_random_boards() -> void:
	# Arrange
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	var ids := CardDB.all().filter(func(d: Dictionary) -> bool:
		return CardDB.is_unit_category(d["category"]) and CardScripts.is_implemented(int(d["id"]))).map(func(d: Dictionary) -> int: return int(d["id"]))
	var masteries := CardDB.all().filter(func(d: Dictionary) -> bool:
		return ELEMENTAL_MASTERY in CardScripts.get_entry(int(d["id"])).get("flags", [])).map(func(d: Dictionary) -> int: return int(d["id"]))
	assert_array(masteries).is_not_empty()
	var compared := 0
	var wrong := []
	for b in BOARDS:
		var m := _battle_board()
		for p in 2:
			for slot in GameCore.UNIT_SLOTS:
				if rng.randf() < 0.6:
					# The cards whose own rule decides a battle come up often.
					var id: int = [PLANT, MANS_BEST_FRIEND, TB.EARTH, _basic_warrior()][rng.randi_range(0, 3)] if rng.randf() < 0.3 else ids[rng.randi_range(0, ids.size() - 1)]
					var u := TB.unit(m, p, id, slot, "atk" if rng.randf() < 0.6 else "def", rng.randi_range(1, 8) * 5, rng.randi_range(1, 8) * 5)
					for s: String in STATUSES:
						if rng.randf() < 0.12:
							m.cards[u]["st"][s] = rng.randi_range(1, 2)
					if rng.randf() < 0.1:
						m.cards[u]["upgrades"] = [CardUpgrades.MAGIC_SHIELD]
			if rng.randf() < 0.3:
				TB.power(m, p, masteries[0])
		# Act
		var snap := _forecast.snapshot(m)
		for a in m.field_units(1):
			var ra := _record_of(snap, a)
			var model := BotForecast.targets(snap, ra).map(func(t: Dictionary) -> int: return int(t.get("u", -1)))
			var engine := m.attack_targets(a)
			model.sort()
			engine.sort()
			if model != engine:
				wrong.append("board %d %s targets %s, engine %s" % [b, m.name_of(a), model, engine])
			for t: int in engine:
				var r := BotForecast.outcome(snap, ra, _record_of(snap, t) if t != -1 else {})
				var pv := m.battle_preview(a, t)
				compared += 1
				if [r["a_dies"], r["t_dies"], int(r["dmg_def"]), int(r["dmg_att"])] != [pv["a_dies"], pv["t_dies"], int(pv["dmg_opp"]), int(pv["dmg_you"])]:
					wrong.append("board %d %s into %s: %s, engine %s" % [b, m.name_of(a), m.name_of(t) if t != -1 else "direct", r, pv])
	# Assert
	assert_int(compared).is_greater(BOARDS)
	assert_array(wrong.slice(0, 5)).override_failure_message("%d of %d differ: %s" % [wrong.size(), compared, "\n".join(wrong.slice(0, 5))]).is_empty()
