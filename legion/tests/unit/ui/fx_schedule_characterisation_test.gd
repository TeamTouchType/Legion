extends "res://tests/helpers/ui_suite.gd"
## FxPlayer.play() turns a batch of log events into a schedule: what plays, when, in which order and what it holds back.
## This suite pins that schedule for every event kind, alone and combined, under each motion setting: the time, tag,
## handler and bound values of every step, the cards hidden ahead and the HP held back. It compares with
## tests/fixtures/fx/schedule.json, so a rewrite of the planning that moves anything by a microsecond fails here.
##
## A wanted change of timing (or a new cue file: a Power's flourish waits for the length of card_play) is recorded anew:
##   LEGION_RECORD_FX_SCHEDULE=1 Godot --headless --path legion -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
##     --ignoreHeadlessMode -a res://tests/unit/ui/fx_schedule_characterisation_test.gd

const FIXTURE := "res://tests/fixtures/fx/schedule.json"
const RECORD_ENV := "LEGION_RECORD_FX_SCHEDULE"
## [fast animations, reduced motion, views waiting behind the batch] by mode name.
const MODES := {
	"normal": [false, false, 0],
	"fast": [true, false, 0],
	"reduced": [false, true, 0],
	"reduced_fast": [true, true, 0],
	"catch_up": [false, false, 2],
}
## Seeded mixed batches per mode (kept as one hash each).
const RANDOM_BATCHES := 150
const SEED := 20261219
## Values longer than this are kept as their hash.
const LONG := 120
## The units on the board.
const UNIT_IDS := [1, 34, 69]

var _fast := false
var _reduced := false


## An FxPlayer that writes its steps down instead of playing them.
class Recorder extends FxPlayer:
	var steps: Array[String] = []

	func _later(delay: float, fn: Callable) -> void:
		steps.append("%.9f %s" % [delay, _call_text(fn)])

	static func _call_text(fn: Callable) -> String:
		return "%s.%s(%s)" % [_text(fn.get_object()), fn.get_method(), ", ".join(fn.get_bound_arguments().map(_text))]

	static func _text(v: Variant) -> String:
		var out := ""
		if v is Object:
			var o: Object = v
			if o is GDScript:
				return String((o as GDScript).get_global_name())
			var s: Script = o.get_script()
			return String(s.get_global_name()) if s != null and s.get_global_name() != &"" else o.get_class()
		if v is Dictionary and (v as Dictionary).has("uid"):   # a card view: what the schedule depends on, never its wording
			return "card %d %s %s %d" % [v["uid"], v["stance"], v["statuses"], v["runes"]]
		if v is Dictionary:
			var parts: Array[String] = []
			for k in v:
				parts.append("%s: %s" % [k, _text(v[k])])
			parts.sort()
			out = "{%s}" % ", ".join(parts)
		elif v is Array:
			out = "[%s]" % ", ".join((v as Array).map(_text))
		elif v is float:
			out = "%.9f" % v
		else:
			out = str(v)
		return out if out.length() <= LONG else "#%s" % out.md5_text().left(12)


func before_test() -> void:
	_fast = UIStyle.fast_anim
	_reduced = UIStyle.reduce_motion


func after_test() -> void:
	UIStyle.fast_anim = _fast
	UIStyle.reduce_motion = _reduced


# ---------------------------------------------------------------- events

static func _at(p: int, slot: int, zone: String = "unit") -> Dictionary:
	return {"p": p, "zone": zone, "slot": slot}


static func _attack(k: String, p: int, slot: int, target: int) -> Dictionary:
	var to := {"p": 1 - p, "direct": true} if target < 0 else {"p": 1 - p, "slot": target}
	return {"k": k, "from": {"p": p, "slot": slot}, "to": to}


static func _destroy(p: int, slot: int, id: int = 1, dest: String = "spent") -> Dictionary:
	return {"k": "destroy", "at": _at(p, slot), "id": id, "dest": dest}


static func _serpent_ids() -> Array:
	return CardDB.all().map(func(c): return int(c["id"])).filter(
		func(id: int) -> bool: return String(Series.card_summary(id).get("name", "")).begins_with(FxSerpent.NAME_PREFIX))


## One event of every kind the rules write (and the variants the schedule treats apart), by name.
static func _singles() -> Dictionary:
	return {
		"attack_unresolved": _attack("attack", 0, 0, 0),
		"battle_unit": _attack("battle", 0, 0, 0),
		"battle_into_defense": _attack("battle", 0, 0, 1),
		"battle_direct": _attack("battle", 1, 1, -1),
		"summon_here": {"k": "summon", "p": 0, "slot": 0, "id": 1},
		"summon_gone": {"k": "summon", "p": 0, "slot": 4, "id": 34, "stance": "def"},
		"summon_gone_unknown": {"k": "summon", "p": 1, "slot": 4},
		"material": {"k": "material", "p": 0, "kind": "fusion", "id": 34, "from": "spent", "to": "exhaust"},
		"sacrifice": {"k": "sacrifice", "p": 0, "at": _at(0, 1), "id": 1, "stance": "atk", "dest": "spent"},
		"exhaust": {"k": "exhaust", "p": 1, "id": 34, "from": "spent"},
		"play_power": {"k": "play", "p": 0, "zone": "power", "slot": 0},
		"play_set": {"k": "play", "p": 1, "zone": "backrow", "slot": 1},
		"hp_loss": {"k": "hp", "p": 1, "d": -4, "via": ""},
		"hp_gain": {"k": "hp", "p": 0, "d": 3, "via": ""},
		"ap_gain": {"k": "ap", "p": 0, "d": 2},
		"ap_loss": {"k": "ap", "p": 1, "d": -1},
		"ap_none": {"k": "ap", "p": 1, "d": 0},
		"draw_mine": {"k": "draw", "p": 0, "n": 2},
		"draw_theirs": {"k": "draw", "p": 1, "n": 3},
		"discard": {"k": "discard", "p": 0, "n": 2},
		"destroy": _destroy(1, 0),
		"destroy_exhaust": _destroy(0, 1, 34, "exhaust"),
		"status": {"k": "status", "at": _at(1, 0), "s": "poison", "n": 2},
		"status_rune": {"k": "status", "at": _at(0, 0), "s": "rune", "n": 1},
		"status_blocked": {"k": "status_blocked", "at": _at(1, 1), "s": "burn", "by": "cleanse", "used": true},
		"status_shield": {"k": "status_blocked", "at": _at(0, 0), "s": "destroy", "by": "eternal", "left": 0},
		"status_tick": {"k": "status_tick", "at": _at(1, 0), "s": "burn", "n": 1},
		"status_expire": {"k": "status_expire", "at": _at(1, 0), "s": "curse"},
		"control_take": {"k": "control", "from": _at(1, 2), "to": _at(0, 2), "p": 0, "id": 34, "back": false},
		"control_back": {"k": "control", "from": _at(0, 2), "to": _at(1, 2), "p": 1, "id": 34, "back": true},
		"control_spent": {"k": "control", "from": _at(0, 3), "to": {}, "p": 1, "id": 34, "back": true, "dest": "spent"},
		"control_nowhere": {"k": "control", "from": {}, "to": {}, "p": 1, "back": true},
		"stat_up": {"k": "stat", "at": _at(0, 0), "from": _at(1, 1), "atk": 2, "def": 0},
		"stat_down": {"k": "stat", "at": _at(1, 0), "atk": -1, "def": 0},
		"stat_even": {"k": "stat", "at": _at(1, 0), "atk": 1, "def": -1},
		"move_mine": {"k": "move", "from": _at(0, 3), "at": _at(0, 0)},
		"move_theirs": {"k": "move", "from": _at(1, 3), "at": _at(1, 0)},
		"move_nowhere": {"k": "move", "from": {}, "at": _at(1, 0)},
		"stance_def": {"k": "stance", "at": _at(0, 0), "to": "def"},
		"stance_atk": {"k": "stance", "at": _at(1, 1), "to": "atk"},
		"trigger": {"k": "trigger", "at": _at(0, 0)},
		"fizzle": {"k": "fizzle", "at": _at(1, 1)},
		"miss": {"k": "miss", "p": 0, "at": _at(0, 0)},
		"reveal": {"k": "reveal", "at": _at(1, 0, "backrow")},
		"upgrade": {"k": "upgrade", "key": "any", "p": 0, "at": {}},
		"shuffle": {"k": "shuffle", "p": 0},
		"to_hand": {"k": "to_hand", "p": 1, "from": "spent", "at": {}},
		"transform": {"k": "transform", "at": _at(0, 0), "from": 1, "to": 34},
		"copy_form": {"k": "copy_form", "at": _at(0, 1), "id": 34, "art": 1},
		"spotlight_spell": {"k": "spotlight", "p": 0, "id": 41, "how": "cast"},
		"spotlight_trap": {"k": "spotlight", "p": 1, "id": 41, "how": "trap", "at": _at(1, 0, "backrow")},
		"turn_mine": {"k": "turn", "p": 0, "turn": 3},
		"turn_theirs": {"k": "turn", "p": 1, "turn": 4},
		"phase_main1": {"k": "phase", "phase": "main1", "turn": 3},
		"phase_battle": {"k": "phase", "phase": "battle", "turn": 3},
		"phase_main2": {"k": "phase", "phase": "main2", "turn": 3},
		"phase_end": {"k": "phase", "phase": "end", "turn": 3},
		"game_over_won": {"k": "game_over", "winner": 0},
		"game_over_lost": {"k": "game_over", "winner": 1},
	}


## The batches with rules of their own: name -> the batches played one after another on the same screen.
static func _scenes() -> Dictionary:
	var s := _singles()
	var mat := func(kind: String, p: int, from: String) -> Dictionary:
		return {"k": "material", "p": p, "kind": kind, "id": 34, "from": from, "to": "spent", "at": {}}
	var out := {
		"everything_in_order": [s.values().filter(func(e): return e["k"] != "game_over")],
		"everything_reversed": [_reversed(s.values().filter(func(e): return e["k"] != "game_over"))],
		"turn_start": [[s["status_tick"], s["hp_loss"], s["status_expire"], s["turn_mine"], s["phase_main1"], s["ap_gain"], s["draw_mine"]]],
		"turn_end": [[s["phase_end"], s["control_back"], s["discard"], s["turn_theirs"], s["phase_main1"], s["draw_theirs"]]],
		"two_attacks": [[_attack("attack", 0, 0, 0), _attack("battle", 0, 0, 0), _destroy(1, 0), _attack("attack", 0, 1, 1), _attack("battle", 0, 1, 1), s["hp_loss"]]],
		"declared_then_another": [[_attack("attack", 0, 0, 0), _attack("attack", 0, 1, 1), _attack("battle", 0, 1, 1)]],
		"direct_damage": [[_attack("attack", 0, 0, -1), _attack("battle", 0, 0, -1), {"k": "hp", "p": 1, "d": -5, "via": "direct"}, s["draw_theirs"]]],
		"direct_kill": [[_attack("attack", 0, 0, -1), _attack("battle", 0, 0, -1), {"k": "hp", "p": 1, "d": -9, "via": "direct"}, s["game_over_won"]]],
		"direct_kill_lost": [[_attack("battle", 1, 0, -1), {"k": "hp", "p": 0, "d": -9, "via": "direct"}, s["game_over_lost"]]],
		"unit_kill": [[_attack("battle", 0, 0, 0), _destroy(1, 0), {"k": "hp", "p": 1, "d": -9, "via": "battle"}, s["game_over_won"]]],
		"unit_kill_survivor": [[_attack("battle", 0, 0, 1), {"k": "hp", "p": 1, "d": -9, "via": "battle"}, s["game_over_won"]]],
		"unit_kill_after_attack": [[_attack("battle", 0, 1, 1), _attack("battle", 0, 0, 0), _destroy(1, 0), {"k": "hp", "p": 1, "d": -9, "via": "battle"}, s["game_over_won"]]],
		"trap_window_unit_kill": [[_attack("attack", 0, 0, 0)], [s["spotlight_trap"], _attack("battle", 0, 0, 0)], [_destroy(1, 0), {"k": "hp", "p": 1, "d": -9, "via": "battle"}, s["game_over_won"]]],
		"trap_window_direct_kill": [[_attack("battle", 0, 0, -1)], [s["ap_gain"], {"k": "hp", "p": 1, "d": -9, "via": "direct"}, s["game_over_won"]]],
		"new_turn_forgets_the_attack": [[_attack("battle", 0, 0, 0), s["turn_theirs"]], [{"k": "hp", "p": 1, "d": -9, "via": "battle"}, s["game_over_won"]]],
		"effect_kill": [[s["spotlight_spell"], {"k": "hp", "p": 1, "d": -9, "via": ""}, s["game_over_won"]]],
		"surrender": [[s["game_over_lost"]]],
		"sacrifice_for_ap": [[s["sacrifice"], s["ap_gain"], s["summon_here"], s["trigger"]]],
		"summoned_and_destroyed": [[s["summon_gone"], s["trigger"], _destroy(0, 4, 34), s["hp_loss"]]],
		"failed_summon": [[mat.call("fusion", 0, "hand"), mat.call("spirit", 1, "spent"), s["trigger"]]],
		"materials_of_both": [[mat.call("arcane", 1, "spent"), mat.call("fusion", 0, "hand"), s["summon_here"], s["trigger"]]],
		"statuses_pile_up": [[s["status"], {"k": "status", "at": _at(1, 0), "s": "burn", "n": 1}, {"k": "status", "at": _at(1, 0), "s": "curse", "n": 1}, s["status_rune"], s["hp_loss"]]],
		"curse_clears_buffs": [[{"k": "status", "at": _at(1, 0), "s": "curse", "n": 1}, {"k": "status_expire", "at": _at(1, 0), "s": "pierce"}, {"k": "status_expire", "at": _at(1, 0), "s": "curse"}, s["trigger"]]],
		"shield_spent": [[s["status_shield"], {"k": "status_expire", "at": _at(0, 0), "s": "eternal"}, s["hp_loss"]]],
		"fizzles_share_a_cue": [[s["fizzle"], s["fizzle"], s["fizzle"], s["fizzle"], s["fizzle"], s["hp_loss"], s["fizzle"]]],
		"hypnotise_then_effects": [[s["spotlight_spell"], s["control_take"], s["trigger"], s["hp_gain"]]],
		"transform_then_effects": [[s["trigger"], s["transform"], s["status_rune"], s["copy_form"], s["hp_gain"]]],
		"too_long": [_repeated(s["exhaust"], 8) + [_attack("battle", 0, 0, 0), s["play_power"], s["hp_loss"]] + _repeated(s["exhaust"], 8)],
		"too_long_with_holds": [_repeated(s["exhaust"], 7) + [s["spotlight_spell"], s["summon_gone"], s["control_take"]] + _repeated(s["exhaust"], 7) + [s["transform"], s["play_set"]]],
		"nothing": [[]],
	}
	for kind in ["fusion", "arcane", "spirit"]:
		out["set_piece_" + kind] = [[mat.call(kind, 0, "spent"), mat.call(kind, 0, "hand"), s["summon_here"], s["trigger"], s["hp_loss"]]]
		out["set_piece_gone_" + kind] = [[mat.call(kind, 0, "spent"), s["summon_gone"], _destroy(0, 4, 34)]]
	var serpents := _serpent_ids()
	if serpents.size() >= 2:
		var strike := [s["summon_gone"], {"k": "hp", "p": 1, "d": -30, "via": ""}, _destroy(0, 0, serpents[0]), _destroy(0, 1, serpents[1])]
		out["serpent_strike"] = [strike + [s["trigger"]]]
		out["serpent_kill"] = [strike + [s["game_over_won"]]]
	return out


static func _reversed(a: Array) -> Array:
	var out := a.duplicate()
	out.reverse()
	return out


static func _repeated(e: Dictionary, n: int) -> Array:
	var out := []
	for i in n:
		out.append(e)
	return out


## Seeded mixed batches of 1 to 12 events; one in eight ends the game.
static func _random_batches() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var pool := _singles().values().filter(func(e): return e["k"] != "game_over")
	var out := []
	for i in RANDOM_BATCHES:
		var b := []
		for j in rng.randi_range(1, 12):
			b.append(pool[rng.randi_range(0, pool.size() - 1)])
		if i % 8 == 7:
			var winner := rng.randi_range(0, 1)
			b.append({"k": "hp", "p": 1 - winner, "d": -6, "via": ["", "battle", "direct"][rng.randi_range(0, 2)]})
			b.append({"k": "game_over", "winner": winner})
		out.append([b])
	return out


# ---------------------------------------------------------------- the screen

## A unit's card view with statuses, as the board shows it.
static func _card(id: int, uid: int, stance: String) -> Dictionary:
	var v := MatchView.summary_view(Series.card_summary(id))
	v["uid"] = uid
	v["stance"] = stance
	v["owner"] = 0 if uid < 100 else 1
	v["statuses"] = {"poison": 2, "curse": 1}
	v["runes"] = 1
	return v


## The view before the batches: units in slots 0 to 3 of both players (the opponent's second in Defense).
static func _before() -> Dictionary:
	var players := []
	for p in 2:
		var units := []
		for slot in 5:
			units.append(_card(UNIT_IDS[slot % UNIT_IDS.size()], p * 100 + slot, "def" if p == 1 and slot == 1 else "atk") if slot < 4 else null)
		players.append({"hp": 12 + p, "name": "P%d" % p, "units": units, "backrow": [null, null, null, null, null], "powers": [null, null]})
	return {"players": players}


## Shows the units of `before` in slots 0 to 2 (slot 3 has just emptied).
func _lay_out(gs: GameScreen, before: Dictionary) -> void:
	for p in 2:
		for slot in 5:
			var w: CardWidget = gs.fx_slot_item(p, "unit", slot)["widget"]
			w.visible = slot < 3
			w.modulate.a = 1.0
			if slot < 3:
				w.view = (before["players"][p]["units"][slot] as Dictionary).duplicate(true)


## Plays `batches` one after another and returns everything planned, one line per step or held thing.
func _record(gs: GameScreen, fx: Recorder, batches: Array, waiting: int) -> Array[String]:
	var before := _before()
	var out: Array[String] = []
	fx._last_attack = {}
	fx.last_lethal_mode = ""
	for b in batches:
		_lay_out(gs, before)
		fx.views.clear()
		for i in waiting:
			fx.views.push({})
		fx.steps.clear()
		fx.last_plan = []
		var t0 := Time.get_ticks_msec()
		fx._stall_at = 0
		fx.play(b, before)
		var t1 := Time.get_ticks_msec()
		assert_int(fx.last_plan.size()).is_equal(fx.steps.size())
		var end := 0.0
		for i in fx.steps.size():
			out.append("%s  %s" % [fx.last_plan[i]["tag"], fx.steps[i]])
			assert_str("%.9f" % float(fx.last_plan[i]["t"])).is_equal(fx.steps[i].get_slice(" ", 0))
			end = maxf(end, float(fx.last_plan[i]["t"]))
		if not (b as Array).is_empty():
			var grace := int((end / fx.speed + FxPlayer.SPOT_HOLD * 2.0 + FxPlayer.STALL_GRACE) * 1000.0)
			assert_int(fx._stall_at).is_between(t0 + grace, t1 + grace)
		var hidden: Array[String] = []
		for p in 2:
			for slot in 5:
				if (gs.fx_slot_item(p, "unit", slot)["widget"] as CardWidget).modulate.a < 1.0:
					hidden.append("%d:%d" % [p, slot])
			if gs.plate_of(p).hp_held():
				out.append("= hp of %d held at %d" % [p, gs.plate_of(p).hp_bar.hp])
		out.append("= speed %.2f, lethal '%s', hidden [%s]" % [fx.speed, fx.last_lethal_mode, ", ".join(hidden)])
		fx.finish_all()
	fx.views.clear()
	return out


## Every case in every mode: {"mode/case": [lines]} and {"mode/random": [one hash per batch]}.
func _record_all(gs: GameScreen) -> Dictionary:
	var fx := Recorder.new()
	fx.screen = gs
	gs.add_child(fx)
	var old_view := gs.view
	gs.view = {"you": 0, "game_no": 1}
	var out := {}
	var singles := _singles()
	var scenes := _scenes()
	var mixed := _random_batches()
	for mode in MODES:
		UIStyle.fast_anim = MODES[mode][0]
		UIStyle.reduce_motion = MODES[mode][1]
		for n in singles:
			out["%s/%s" % [mode, n]] = _record(gs, fx, [[singles[n]]], MODES[mode][2])
		for n in scenes:
			out["%s/%s" % [mode, n]] = _record(gs, fx, scenes[n], MODES[mode][2])
		out["%s/random" % mode] = mixed.map(func(b): return "\n".join(_record(gs, fx, b, MODES[mode][2])).md5_text())
	gs.view = old_view
	return out


# ---------------------------------------------------------------- tests

func test_every_batch_plays_on_the_recorded_schedule() -> void:
	# Arrange
	var gs := game_screen()
	await await_idle_frame()
	# Act
	var got := _record_all(gs)
	if OS.get_environment(RECORD_ENV) != "":
		var out := FileAccess.open(FIXTURE, FileAccess.WRITE)
		out.store_string(JSON.stringify(got, "\t", false) + "\n")
		out.close()
	# Assert
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	assert_array(got.keys()).is_equal(want.keys())
	for name in want:
		assert_str("\n".join(got[name])).override_failure_message("%s\nrecorded:\n%s\nnow:\n%s" % [name, "\n".join(want[name]), "\n".join(got[name])]).is_equal("\n".join(want[name]))


## The kinds play() plans are all in the singles above, so a new kind is recorded with the rest.
func test_every_planned_kind_is_recorded() -> void:
	var kinds := {}
	for e in _singles().values():
		kinds[e["k"]] = true
	for k in ["attack", "battle", "summon", "material", "sacrifice", "exhaust", "play", "hp", "ap", "draw", "discard", "destroy",
			"status", "status_blocked", "status_tick", "status_expire", "control", "stat", "move", "stance", "trigger", "fizzle",
			"transform", "copy_form", "spotlight", "turn", "phase", "game_over"]:
		assert_bool(kinds.has(k)).override_failure_message(k).is_true()
