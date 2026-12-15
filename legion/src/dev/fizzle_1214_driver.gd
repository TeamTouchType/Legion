extends "res://src/dev/fb1210_match_driver.gd"
## Development-only driver behind src/dev/fizzle_1214_shots.gd (owner, 14 Dec 2026). The opponent's Snow Tiger Paladin
## is Protected (a unit in front of it), so their Traps cannot be Destroyed. I cast Contracted Sweeper:
##  1. "targets" (#24): the opponent's face-up (Revealed) Trap is not offered; their set card (hidden from me) and my
##     own set Spell are.
##  2. "fizzle" (#23): I choose the set card, a Trap: the destruction fizzles on it (grey drain, smoke, the cue).
## Frames of the fizzle are saved every FRAME_GAP seconds as fizzle_seq_NN.

const SNOW_TIGER := 190
const SWEEPER := 230
const TH_SPIKES := 195
const RUNE_SPELL := 83
const FRAME_GAP := 0.08


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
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
	_stage10()
	uids["tiger"] = _put(o, SNOW_TIGER, 3, "atk")          # behind the Plant: Protected
	uids["shown"] = _set_card(o, TH_SPIKES, 0)
	m.cards[uids["shown"]]["revealed"] = true               # face up for both players
	uids["hidden"] = _set_card(o, TH_SPIKES, 1)
	uids["mine"] = _set_card(a, RUNE_SPELL, 0)
	uids["sweeper"] = _new(a, SWEEPER, "hand")
	m.players[a]["ap"] = 8
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	host.handle(a, {"t": "cast", "uid": uids["sweeper"]})
	await _wait(1.6)
	var offered: Array = m.pending.get("options", []).map(func(op): return int(op.get("uid", op.get("v", -1))))
	print("OFFERED ", offered, " shown ", uids["shown"], " hidden ", uids["hidden"], " mine ", uids["mine"])
	await _hover_at(Vector2(1400, 400))
	await _wait(0.4)
	await _save("fizzle_targets")
	host.handle(a, {"t": "choose", "id": m.pending["id"], "values": [uids["hidden"]]})
	var guard := 0
	while not m.pending.is_empty() and int(m.pending["player"]) == o and guard < 6:
		_drain(1)
		guard += 1
	host.broadcast()
	# Slow motion from the moment the look starts: a background window draws a frame every ~0.5 s.
	await _wait_for(func() -> bool: return gs.fx_layer.get_children().any(func(n): return n is FxFizzle), 8.0)
	Engine.time_scale = 0.08
	var t0 := Time.get_ticks_msec()
	for i in 24:
		await _frames(2)
		await _save("fizzle_seq_%02d" % i)
		var w: CardWidget = gs.fx_slot_item(o, "backrow", 1)["widget"]
		print("FRAME %02d %d ms mod %s self %s glow %s views %d" % [i, Time.get_ticks_msec() - t0, w.modulate, w.self_modulate, w.fx_glow, gs.fx.views.size()])
	Engine.time_scale = 1.0
	await _wait(1.0)
	# The same look on a face-up unit (my Earth Warrior), as a negated ability or a stopped attack shows it.
	FxFizzle.play(gs.fx, {"p": a, "zone": "unit", "slot": 0})
	await _wait_for(func() -> bool: return gs.fx_layer.get_children().any(func(n): return n is FxFizzle), 2.0)
	Engine.time_scale = 0.08
	for i in 16:
		await _frames(2)
		await _save("fizzle_unit_%02d" % i)
	Engine.time_scale = 1.0
	print("LOG ", _log_tail())
	print("FIZZLE 1214 SHOTS DONE")
	get_tree().quit()


func _set_card(p: int, id: int, col: int) -> int:
	var uid := m._create_instance(id, p)
	m.cards[uid]["zone"] = "backrow"
	m.cards[uid]["slot"] = col
	m.cards[uid]["ctl"] = p
	m.cards[uid]["set_turn"] = m.turn - 1
	m.players[p]["backrow"][col] = uid
	return uid


func _log_tail() -> String:
	var out := []
	for e in m.log_entries.slice(maxi(m.log_entries.size() - 8, 0)):
		out.append(String(e["pub"]))
	return " | ".join(out)
