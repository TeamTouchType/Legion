extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the rules items of owner feedback of 7 Dec 2026
## (design/ui-feedback-2026-12-07.md, area 5): the six cards of the Changes (2) sheet (K1-K6), Void Basilisk's
## optional On Summon asked before the opponent's negate window (O4), Energy Dispel's negate / destroy choice (O11),
## Void Basilisk offered as its own Fusion material (O7) and Akiramari's two once-per-turn abilities (K5).
## Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207_rules_boot.gd -- <absolute dir> --fb1207-shots
## Plays a hot-seat game through the real main scene, writes PNGs and `fb1207_rules_report.json`, quits.

const VOID_BASILISK := 67
const ENERGY_DISPEL := 140
const AKIRAMARI := 146
const MIRRORFLESH := 94
const CHANGED := [91, 89, 164, 181, 146, 104]

var report := {}


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true   # in memory only
	await _frames(5)
	await _card_faces()
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	await _frames(8)
	host = main.local_host
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs = main.screen
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage()
	host.broadcast()
	_view_seat(a)
	await _wait(1.0)
	await _steps()
	_finish_report()


## K1-K6: the big card face of each changed card, on one page.
func _card_faces() -> void:
	var bg := ColorRect.new()
	bg.color = Color("17130f")
	bg.size = Vector2(1600, 1000)
	bg.z_index = 100
	get_tree().root.add_child(bg)
	var x := 16.0
	for id in CHANGED:
		var v := MatchView.summary_view(Series.card_summary(int(id)))
		v["uid"] = 6000 + int(id)
		v["zone"] = "hand"
		var w := CardWidget.new().setup(v, "big", "", false)
		w.auto_hover = false
		bg.add_child(w)
		w.position = Vector2(x, 40)
		x += 262.0
	await _wait(1.0)
	await _shot("k1_k6_changed_cards")
	bg.queue_free()
	await _frames(3)


func _stage() -> void:
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})      # turn 2, Setup Phase, the other player active
	a = m.active
	o = 1 - a
	uids["foe"] = _put(o, 1, 0, "atk")          # Ben's unit in column 1
	var dp := m._create_instance(ENERGY_DISPEL, o)   # set face down in Ben's column 1 on an earlier turn
	m.cards[dp]["zone"] = "backrow"
	m.cards[dp]["slot"] = 0
	m.cards[dp]["ctl"] = o
	m.cards[dp]["set_turn"] = m.turn - 1
	m.players[o]["backrow"][0] = dp
	uids["dispel"] = dp
	uids["vb"] = _new(a, VOID_BASILISK, "hand")
	uids["aki"] = _put(a, AKIRAMARI, 2, "atk")
	uids["basic"] = _put(a, 1, 5, "atk")
	uids["dark"] = _put(a, 129, 4, "atk")       # Basic Monster (Dark): Void Basilisk's Mirrorflesh partner
	uids["mirror"] = _new(a, MIRRORFLESH, "extra")
	m.players[a]["ap"] = 6
	m.add_log("[dev] Board arranged for the 7 Dec rules feedback run.")


func _steps() -> void:
	# O4: Ana summons Void Basilisk into column 1; she decides on its optional Debilitate first.
	var err := m.validate(a, {"t": "summon", "uid": uids["vb"]})
	host.handle(a, {"t": "summon", "uid": uids["vb"]})
	_check("Void Basilisk summon", err == "", err)
	if m.pending.get("kind", "") == "slot":
		_answer(a, "Front row, column 1")
	if m.pending.get("kind", "") == "stance":
		_answer(a, "Attack")
	_check("O4 the summoner chooses first", int(m.pending.get("player", -1)) == a and String(m.pending.get("kind", "")) == "select",
		"%s %s" % [m.pending.get("player", -1), m.pending.get("kind", "")])
	host.broadcast()
	_view_seat(a)
	await _move(Vector2(470, 250))      # bare table: no hand card raised
	await _wait(2.0)
	await _shot("o4_1_summoner_chooses_the_debilitate_first")
	host.handle(a, {"t": "choose", "id": m.pending["id"], "values": [uids["foe"]]})
	_check("O4 then the negate window", int(m.pending.get("player", -1)) == o and String(m.pending.get("kind", "")) == "trap_response",
		"%s %s" % [m.pending.get("player", -1), m.pending.get("kind", "")])
	_check("O4 nothing applied yet", m.status_count(uids["foe"], "debilitate") == 0)
	host.broadcast()
	_view_seat(o)
	await _wait(2.0)
	await _shot("o4_2_negate_window_after_the_choice")
	# O11: Ben activates Energy Dispel and chooses negate or destroy.
	_answer(o, "Activate Energy Dispel")
	_check("O11 negate or destroy offered", String(m.pending.get("kind", "")) == "mode"
		and m.pending["options"].size() == 2, str(m.pending.get("options", []).map(func(x): return x["label"])))
	host.broadcast()
	await _wait(2.0)
	await _shot("o11_energy_dispel_negate_or_destroy")
	_answer(o, "Negate the activation")
	host.broadcast()
	await _wait(2.5)
	_check("O11 negated", m.status_count(uids["foe"], "debilitate") == 0 and m.unit_on_field(uids["vb"]))
	_view_seat(a)
	await _wait(1.5)
	await _shot("o11_negated_basilisk_stays")
	# K5: Akiramari's two buttons.
	await _click(_slot_rect(a, "unit", 2).get_center())
	await _wait(1.0)
	report["k5_row"] = _row_labels()
	_check("K5 two Akiramari abilities", _row_labels().filter(func(l): return l in ["Call Basic Unit", "Consume Basic"]).size() == 2, str(_row_labels()))
	await _shot("k5_akiramari_two_abilities")
	await _click(Vector2(1580, 500))
	await _wait(0.5)
	# O7: Void Basilisk's own Fusion Summon offers itself as a material.
	host.handle(a, {"t": "ability", "uid": uids["vb"], "idx": 0})
	if m.pending.get("kind", "") == "select" and String(m.pending.get("prompt", "")).begins_with("Choose a Fusion unit"):
		host.handle(a, {"t": "choose", "id": m.pending["id"], "values": [uids["mirror"]]})
	var offered: Array = m.pending.get("options", []).map(func(x): return int(x.get("uid", -1)))
	_check("O7 Void Basilisk offered as a material", uids["vb"] in offered, str(m.pending.get("prompt", "")))
	host.broadcast()
	await _wait(2.0)
	await _shot("o7_basilisk_offered_as_its_own_material")
	host.handle(a, {"t": "choose", "id": m.pending["id"], "values": [uids["vb"]]})
	host.broadcast()
	await _wait(1.0)
	if m.pending.get("kind", "") == "select":
		host.handle(a, {"t": "choose", "id": m.pending["id"], "values": [uids["dark"]]})
	if m.pending.get("kind", "") == "slot":
		_answer(a, "Front row, column 1")
	if m.pending.get("kind", "") == "stance":
		_answer(a, "Attack")
	host.broadcast()
	await _wait(3.0)
	_check("O7 Mirrorflesh summoned with Void Basilisk", m.unit_on_field(uids["mirror"]) and m.cards[uids["vb"]]["zone"] == "exhaust",
		"%s %s" % [m.cards[uids["mirror"]]["zone"], m.cards[uids["vb"]]["zone"]])
	await _shot("o7_mirrorflesh_from_void_basilisk")


func _finish_report() -> void:
	var fails := checks.filter(func(c): return not c["ok"])
	report["checks"] = checks
	report["passed"] = checks.size() - fails.size()
	report["failed"] = fails.size()
	var f := FileAccess.open(out_dir.path_join("fb1207_rules_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("FB1207 RULES DONE: %d passed, %d failed" % [report["passed"], report["failed"]])
	get_tree().quit()
