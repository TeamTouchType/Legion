extends "res://src/dev/fb1210_match_driver.gd"
## Development-only driver behind src/dev/e1211b_match_shots.gd (owner feedback of 11 Dec 2026, group E). The 10 Dec
## match board (fb1210_match_driver) with, on my side, Zadus (On Leave ribbon), Magical Council and Domain Tesseract -
## Race in the Power zones, and in Hand Impale and Crush (new art; Impale 1 AP made cheaper by the Council), The Lone
## Warrior made cheaper this turn by Tyde and dearer for good by an effect. Steps: the Card details pane of each (unit
## art top-aligned, a Spell's centred; the cost's sources listed under the Cost box; the ribbons' colours), and the
## Domain Tesseract's and Crush's art on their cards in Hand.

const E_ZADUS := 203
const COUNCIL := 139
const TESS_RACE := 244
const TESS_TYPE := 236
const IMPALE := 251
const CRUSH := 252
const LONE := 38
const TYDE := 172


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
	_stage_e()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	await _details_e()
	_finish()


func _stage_e() -> void:
	uids["zadus"] = _put(a, E_ZADUS, 3, "atk")
	for spec in [[COUNCIL, 0], [TESS_RACE, 1]]:
		var uid := m._create_instance(int(spec[0]), a)
		m.cards[uid]["zone"] = "power"
		m.cards[uid]["slot"] = int(spec[1])
		m.cards[uid]["face_up"] = true
		m.players[a]["powers"][int(spec[1])] = uid
		uids["pow%d" % int(spec[0])] = uid
	uids["impale"] = _new(a, IMPALE, "hand")
	uids["crush"] = _new(a, CRUSH, "hand")
	uids["tess_type"] = _new(a, TESS_TYPE, "hand")
	var lone := _new(a, LONE, "hand")
	uids["lone"] = lone
	var tyde := _new(a, TYDE, "spent")
	m.cards[lone]["cost_t"].append({"n": -1, "turn": m.turn, "until": m.turn, "src": m.name_of(tyde)})
	m.change_cost_perm(lone, 1, false, "Street Venom")


func _details_e() -> void:
	await _save("e_board")
	for k in ["zadus", "earth", "impale", "crush", "lone", "pow244", "tess_type"]:
		gs.selection.select(uids[k])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.9)
		var dv: Control = gs.details.details_view
		print("DETAILS %s cost_parts %s" % [k, str(gs.details.details_view.get("sections"))])
		await _zoom("e_details_%s" % k, _srect(dv, 10), 2)
		if k in ["zadus", "impale"]:
			await _save("e_details_full_%s" % k)
		gs.selection.deselect()
		await _wait(0.4)
