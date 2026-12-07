extends "res://src/dev/f02_driver.gd"
## Development-only windowed trace of the owner's 7 Dec 2026 reports O7 (Void Basilisk could not be picked as a
## Fusion material) and G5 (Auric's Disciple with Infiltrate could not attack anyone) through the real game screen,
## with real pointer clicks: the card's action row, the left prompt pane's card grid, the board targets and the
## attack arrow. Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207_rules_trace_boot.gd -- <absolute dir> --fb1207-shots
## Writes PNGs and `fb1207_rules_trace_report.json`, then quits.

const VOID_BASILISK := 67
const MIRRORFLESH := 94
const GOJIRUN := 142
const FUSION_LAB := 89
const AURICS_DISCIPLE := 207
const GEOLOCK := 57
const STREET_VENOM := 182

var report := {}


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	await _o7_own_ability()
	await _o7_lab_and_spent()
	await _g5_geolock()
	await _g5_street_venom()
	_finish_report()


## A fresh hot-seat game at turn 2, Setup Phase; `a` is the active seat, `o` the other.
func _new_game(seed_value: int) -> void:
	main._privacy = false
	main._start_local({"seed": seed_value, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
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
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	a = m.active
	o = 1 - a
	uids = {}


## The visible CardWidget showing `uid` inside the left prompt pane (its card grid), or null.
func _prompt_widget(uid: int) -> CardWidget:
	for w in gs.find_children("*", "CardWidget", true, false):
		var cw := w as CardWidget
		if cw.is_visible_in_tree() and int(cw.view.get("uid", -1)) == uid:
			return cw
	return null


func _pending_sig() -> String:
	return "%s/%s/%s" % [m.pending.get("kind", ""), m.pending.get("prompt", ""), m.pending.get("id", -1)]


func _row_has(label: String) -> bool:
	return _row_labels().has(label)


# ---------------------------------------------------------------- O7

func _o7_own_ability() -> void:
	await _new_game(4242)
	uids["vb"] = _put(a, VOID_BASILISK, 1, "atk")
	uids["dark"] = _put(a, 129, 2, "atk")                           # Basic Monster (Dark)
	uids["mirror"] = _new(a, MIRRORFLESH, "extra")
	m.players[a]["ap"] = 6
	host.broadcast()
	_view_seat(a)
	await _wait(1.5)
	await _click(_slot_rect(a, "unit", 1).get_center())
	await _wait(0.6)
	report["o7_row"] = _row_labels()
	_check("O7 Void Basilisk's row offers its Fusion", _row_has("Fusion (Exhaust)"), str(_row_labels()))
	await _shot("o7_a1_basilisk_row")
	await _click_row("Fusion (Exhaust)")
	await _wait(0.8)
	_check("O7 Fusion unit pick open", String(m.pending.get("prompt", "")).begins_with("Choose a Fusion unit"), _pending_sig())
	var fw := _prompt_widget(uids["mirror"])
	_check("O7 Mirrorflesh shown in the prompt grid", fw != null)
	await _shot("o7_a2_fusion_unit_grid")
	if fw != null:
		await _click(fw.get_global_rect().get_center())
		await _wait(0.8)
	_check("O7 material 1 prompt", String(m.pending.get("prompt", "")).contains("material 1 of 2"), _pending_sig())
	var offered: Array = m.pending.get("options", []).map(func(x): return int(x.get("uid", -1)))
	_check("O7 engine offers Void Basilisk", uids["vb"] in offered, str(offered))
	await _shot("o7_a3_material_prompt")
	var before := _pending_sig()
	await _click(_slot_rect(a, "unit", 1).get_center())             # Void Basilisk on the board
	await _wait(0.8)
	var fm: Array = []
	for f in m.stack:
		if f.get("vars", {}).has("fmats"):
			fm = f["vars"]["fmats"]
	report["o7_after_click"] = _pending_sig()
	_check("O7 clicking Void Basilisk on the board picks it as a material", uids["vb"] in fm, "fmats %s; before %s; after %s" % [fm, before, _pending_sig()])
	await _shot("o7_a4_after_clicking_basilisk")
	await _click(_slot_rect(a, "unit", 2).get_center())             # the Basic Monster
	await _wait(0.8)
	for i in 3:
		if m.pending.get("kind", "") == "slot":
			_answer(a, "Front row, column 2")
		elif m.pending.get("kind", "") == "stance":
			_answer(a, "Attack")
		host.broadcast()
		await _wait(0.6)
	await _wait(2.0)
	_check("O7 Mirrorflesh summoned from Void Basilisk", m.unit_on_field(uids["mirror"]) and String(m.cards[uids["vb"]]["zone"]) == "exhaust",
		"%s %s" % [m.cards[uids["mirror"]]["zone"], m.cards[uids["vb"]]["zone"]])
	await _shot("o7_a5_summoned")


func _o7_lab_and_spent() -> void:
	await _new_game(4343)
	var lab := m._create_instance(FUSION_LAB, a)
	m.cards[lab]["zone"] = "power"
	m.cards[lab]["slot"] = 0
	m.cards[lab]["face_up"] = true
	m.players[a]["powers"][0] = lab
	uids["lab"] = lab
	uids["vb"] = _put(a, VOID_BASILISK, 0, "atk")
	uids["light"] = _put(a, 130, 1, "atk")                          # Basic Mage (Lightning)
	uids["goj"] = _new(a, GOJIRUN, "extra")
	uids["vb2"] = _put(a, VOID_BASILISK, 4, "atk")
	uids["vb_spent"] = _new(a, VOID_BASILISK, "spent")
	m.players[a]["ap"] = 6
	host.broadcast()
	_view_seat(a)
	await _wait(1.5)
	# Fusion Laboratory: Void Basilisk (Field) as the Dragon.
	await _click(_slot_rect(a, "power", 0).get_center())
	await _wait(0.6)
	report["o7_lab_row"] = _row_labels()
	await _click_row("Fusion Summon")
	await _wait(0.8)
	var gw := _prompt_widget(uids["goj"])
	if gw != null:
		await _click(gw.get_global_rect().get_center())
		await _wait(0.8)
	_check("O7 Lab: Gojirun's Dragon prompt", String(m.pending.get("prompt", "")).contains("for the summon of Gojirun"), _pending_sig())
	await _shot("o7_b1_lab_dragon_prompt")
	await _click(_slot_rect(a, "unit", 0).get_center())
	await _wait(0.8)
	var fm: Array = []
	for f in m.stack:
		if f.get("vars", {}).has("fmats"):
			fm = f["vars"]["fmats"]
	_check("O7 Lab: clicking Void Basilisk picks it", uids["vb"] in fm, "fmats %s; %s" % [fm, _pending_sig()])
	await _shot("o7_b2_lab_after_click")
	# Cancel back out, then Void Basilisk's own Fusion with the Spent copy.
	for i in 4:
		if not m.pending.is_empty() and m.pending.get("cancellable", false):
			host.handle(a, {"t": "cancel", "id": m.pending["id"]})
	host.broadcast()
	await _wait(1.0)
	await _click(_slot_rect(a, "unit", 4).get_center())
	await _wait(0.6)
	await _click_row("Fusion (Exhaust)")
	await _wait(0.8)
	gw = _prompt_widget(uids["goj"])
	if gw != null:
		await _click(gw.get_global_rect().get_center())
		await _wait(0.8)
	var sw := _prompt_widget(uids["vb_spent"])
	_check("O7 Spent Void Basilisk shown in the prompt grid", sw != null, _pending_sig())
	await _shot("o7_b3_spent_basilisk_in_grid")
	# The 0.8.9 case: Spent options listed in a pile tray that covered the Field (FB-13: nothing behind a modal
	# takes a click), so the Field Void Basilisk under it could not be picked. Now the grid is in the left pane:
	# the Field Void Basilisk is not covered, and a click on it picks it.
	var field_r := _slot_rect(a, "unit", 4)
	var covered := gs.hover.over_modal(field_r.get_center())
	for w in gs.find_children("*", "CardWidget", true, false):
		var cw := w as CardWidget
		if cw.is_visible_in_tree() and int(cw.view.get("uid", -1)) == uids["vb_spent"] and cw.get_global_rect().intersects(field_r):
			covered = true
	report["o7_field_basilisk_covered"] = covered
	_check("O7 the Field Void Basilisk is not covered by the material picker", not covered)
	await _click(field_r.get_center())
	await _wait(0.8)
	fm = []
	for f in m.stack:
		if f.get("vars", {}).has("fmats"):
			fm = f["vars"]["fmats"]
	_check("O7 with Spent materials listed, clicking the Field Void Basilisk picks it", uids["vb2"] in fm, "fmats %s; %s" % [fm, _pending_sig()])
	await _shot("o7_b4_after_clicking_field_basilisk")
	# and the Spent copy for the second material slot is not needed: cancel, reopen, pick the Spent one.
	for i in 6:
		if not m.pending.is_empty() and m.pending.get("cancellable", false):
			host.handle(a, {"t": "cancel", "id": m.pending["id"]})
	host.broadcast()
	await _wait(1.0)
	await _click(_slot_rect(a, "unit", 4).get_center())
	await _wait(0.6)
	await _click_row("Fusion (Exhaust)")
	await _wait(0.8)
	gw = _prompt_widget(uids["goj"])
	if gw != null:
		await _click(gw.get_global_rect().get_center())
		await _wait(0.8)
	sw = _prompt_widget(uids["vb_spent"])
	if sw != null:
		await _click(sw.get_global_rect().get_center())
		await _wait(0.8)
	fm = []
	for f in m.stack:
		if f.get("vars", {}).has("fmats"):
			fm = f["vars"]["fmats"]
	_check("O7 clicking the Spent Void Basilisk in the grid picks it", uids["vb_spent"] in fm, "fmats %s; %s" % [fm, _pending_sig()])
	await _shot("o7_b5_after_clicking_spent_basilisk")


# ---------------------------------------------------------------- G5

func _g5_setup(seed_value: int) -> void:
	await _new_game(seed_value)
	uids["dis"] = _put(a, AURICS_DISCIPLE, 0, "atk")
	uids["geo"] = _put(a, GEOLOCK, 1, "atk")
	uids["front"] = _put(o, 1, 0, "atk")
	uids["back"] = _put(o, 1, 3, "atk")
	uids["side"] = _put(o, 1, 2, "atk")
	m.players[a]["ap"] = 6
	host.broadcast()
	_view_seat(a)
	await _wait(1.5)


func _attack_by_clicks(tag: String, target_slot: int, target: int) -> void:
	host.handle(a, {"t": "next_phase"})                            # Battle Phase
	host.broadcast()
	await _wait(1.0)
	await _click(_slot_rect(a, "unit", 0).get_center())
	await _wait(0.6)
	report[tag + "_row"] = _row_labels()
	_check("G5 %s: Disciple's row offers Attack" % tag, _row_has("Attack"), str(_row_labels()))
	await _shot("g5_%s_1_row" % tag)
	await _click_row("Attack")
	await _wait(0.8)
	report[tag + "_pending"] = _pending_sig()
	if String(m.pending.get("kind", "")) == "attack_target":
		var opts: Array = m.pending["options"].map(func(x): return int(x.get("uid", -9)))
		_check("G5 %s: protected and unprotected targets offered" % tag, uids["back"] in opts and uids["front"] in opts, str(opts))
		await _move(_slot_rect(o, "unit", target_slot).get_center())
		await _wait(0.6)
		await _shot("g5_%s_2_arrow_on_target" % tag)
		await _click(_slot_rect(o, "unit", target_slot).get_center())
		await _wait(1.5)
	for i in 6:
		if not m.pending.is_empty():
			var pd: Dictionary = m.pending
			host.handle(int(pd["player"]), {"t": "choose", "id": pd["id"], "indices": [0]})
	host.broadcast()
	await _wait(2.0)
	_check("G5 %s: the Disciple attacked" % tag, TB_log(m).contains("Auric's Disciple attacks"), report[tag + "_pending"])
	_check("G5 %s: the target is destroyed" % tag, target == -1 or String(m.cards[target]["zone"]) == "spent", String(m.cards[target]["zone"]) if target != -1 else "")
	await _shot("g5_%s_3_after" % tag)


func TB_log(mm: MatchEngine) -> String:
	return "\n".join(mm.log_entries.map(func(e): return e["pub"]))


func _g5_geolock() -> void:
	await _g5_setup(4444)
	# Geolock gives the Disciple Infiltrate through its row button and a board click.
	await _click(_slot_rect(a, "unit", 1).get_center())
	await _wait(0.6)
	report["g5_geo_row"] = _row_labels()
	await _click_row("Infiltrate, Nimble")
	await _wait(0.8)
	await _click(_slot_rect(a, "unit", 0).get_center())
	await _wait(1.0)
	for i in 4:
		if not m.pending.is_empty():
			host.handle(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})
	host.broadcast()
	await _wait(1.0)
	_check("G5 Geolock gave 1 Infiltrate", m.status_count(uids["dis"], "infiltrate") == 1, _pending_sig())
	await _attack_by_clicks("geolock", 3, uids["back"])


func _g5_street_venom() -> void:
	await _g5_setup(4545)
	uids["sv"] = _new(a, STREET_VENOM, "hand")
	host.broadcast()
	await _wait(1.0)
	await _click(_hand_rect(uids["sv"]).get_center())
	await _wait(0.6)
	report["g5_sv_row"] = _row_labels()
	await _click_row("Cast")
	await _wait(0.8)
	await _click(_slot_rect(a, "unit", 0).get_center())
	await _wait(1.0)
	for i in 4:
		if not m.pending.is_empty():
			host.handle(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})
	host.broadcast()
	await _wait(1.0)
	_check("G5 Street Venom gave Blind and Infiltrate", m.status_count(uids["dis"], "infiltrate") == 1 and m.status_count(uids["dis"], "blind") == 1, _pending_sig())
	await _attack_by_clicks("street_venom", 3, -1)


func _finish_report() -> void:
	var fails := checks.filter(func(c): return not c["ok"])
	report["checks"] = checks
	report["passed"] = checks.size() - fails.size()
	report["failed"] = fails.size()
	var f := FileAccess.open(out_dir.path_join("fb1207_rules_trace_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("FB1207 RULES TRACE DONE: %d passed, %d failed" % [report["passed"], report["failed"]])
	get_tree().quit()
