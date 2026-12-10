extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/fb1210_engine_shots.gd (owner's engine notes of 10 Dec 2026). The 7 Dec
## match (a scripted bot seat played through the real LocalHost, seen from seat 0). Steps (`only` picks one):
##  "effect":  Tag Team - X's ability summons a unit from my Spent in my own Setup Phase: the Attack / Defense
##             stance prompt for it.
##  "fusion":  Fusion Configuration summons Bastion Wyrm from the Extra Deck in the prompt window: its stance prompt.
##  "void":    Into the Void, cast: the pick from the opponent's Spent, with no Cancel.
##  "kingpin": Kingpin of the Marked Claw's ability: its 10 HP Damage paid, the pick from the opponent's Spent, no Cancel.

const TAG_TEAM_X := 12
const POLY := 82
const BASTION_WYRM := 93
const BEAST := 4
const DRAGON := 116
const INTO_THE_VOID := 101
const KINGPIN := 218


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._clear_screens()
	await _frames(2)
	main._sessions._start_local_host({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"],
		"mode": "bot", "bot_deck_pick": false})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage_fb()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	if only == "" or only == "effect":
		await _effect()
	if only == "" or only == "fusion":
		await _fusion()
	if only == "" or only == "void":
		await _void()
	if only == "" or only == "kingpin":
		await _kingpin()
	_finish()


## Seat 0's own Setup Phase (turn 3+) with an empty board, cards in both Spents and plenty of AP.
func _stage_fb() -> void:
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	for p in 2:
		for u in m.field_units(p):
			m.move_to_pile(u, "spent")
	uids["o1"] = _put(o, 110, 1, "atk")
	for id in [1, 110, 3, 120, 23, 72]:
		_new(o, id, "spent")
	uids["dead"] = _new(a, 3, "spent")
	m.players[a]["ap"] = 9
	m.add_log("[dev] Board arranged for the 10 Dec engine run.")


func _shot_prompt(name: String) -> void:
	host.broadcast()
	await _wait(1.0)
	gs.skip_effects()
	await _wait(0.5)
	print("%s pending kind %s cancellable %s options %s" % [name, m.pending.get("kind", ""), m.pending.get("cancellable", ""),
		m.pending.get("options", []).map(func(op): return op.get("label", ""))])
	await _save(name)
	await _zoom(name + "_pane", _srect(gs.prompt.ctx_banner, 12), 2)


func _choose_v(v: int) -> void:
	host.handle(a, {"t": "choose", "id": m.pending["id"], "values": [v]})


func _effect() -> void:
	var x := _put(a, TAG_TEAM_X, 3, "atk")
	host.broadcast()
	await _wait(0.5)
	host.handle(a, {"t": "ability", "uid": x, "idx": 0})
	_choose_v(uids["dead"])
	if String(m.pending.get("kind", "")) == "slot":
		_choose_v(0)
	await _shot_prompt("stance_choice_effect_summon_2026_12_10")
	_drain()
	for u in [x, uids["dead"]]:
		if m.unit_on_field(u):
			m.move_to_pile(u, "spent")
	host.broadcast()
	await _wait(0.5)


func _fusion() -> void:
	var b := _put(a, BEAST, 1, "atk", 20)
	var d := _put(a, DRAGON, 2, "atk")
	var wyrm := _new(a, BASTION_WYRM, "extra")
	var poly := _new(a, POLY, "hand")
	host.broadcast()
	await _wait(0.5)
	host.handle(a, {"t": "cast", "uid": poly})
	for v in [wyrm, b, d, 1]:
		_choose_v(v)
	await _shot_prompt("stance_choice_extra_deck_summon_2026_12_10")
	_drain()
	for u in m.field_units(a):
		m.move_to_pile(u, "spent")
	host.broadcast()
	await _wait(0.5)


func _void() -> void:
	var v := _new(a, INTO_THE_VOID, "hand")
	host.broadcast()
	await _wait(0.5)
	host.handle(a, {"t": "cast", "uid": v})
	await _shot_prompt("opp_spent_pick_no_cancel_into_the_void_2026_12_10")
	_drain()
	host.broadcast()
	await _wait(0.5)


func _kingpin() -> void:
	var k := _put(a, KINGPIN, 0, "atk")
	host.broadcast()
	await _wait(0.5)
	host.handle(a, {"t": "ability", "uid": k, "idx": 0})
	await _shot_prompt("opp_spent_pick_no_cancel_kingpin_2026_12_10")
	_drain()
