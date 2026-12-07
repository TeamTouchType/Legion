extends "res://src/dev/f02_driver.gd"
## Development-only windowed check of the global tooltip fix (TooltipGuard, 7 Dec 2026): on several
## screens (main menu, card list, deck builder, decks, match) it rests the pointer on controls that
## have a tooltip until the tooltip shows, then clicks once with real pointer events, and records
## whether the tooltip window covered the pointer and whether the control got the click.
##   godot --path legion -s res://src/dev/fb1207_prompts_boot.gd -- <absolute dir> tooltips --fb1207-shots

var results: Array = []


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx._muted = true
	await _frames(10)
	main._privacy = false
	await _screen("menu", func(): main._show_menu())
	await _screen("card_list", func(): main._show_card_list())
	await _screen("decks", func(): main._show_decks())
	await _screen("deck_builder", func(): main._show_deck_builder())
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
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	a = m.active
	uids["auric"] = _put(a, 207, 0, "atk")
	uids["h"] = _new(a, 1, "hand")
	m.players[a]["ap"] = 6
	host.broadcast()
	_view_seat(a)
	await _wait(2.0)
	await _screen("match", func(): gs.selection.cancel())
	await _screen("match_action_row", func(): gs.selection.cancel(); gs.selection.select(uids["auric"]), "stack")
	await _screen("match_hand_row", func(): gs.selection.cancel(); gs.selection.select(uids["h"]), "stack")
	var f := FileAccess.open(out_dir.path_join("tooltips_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "  "))
	f.close()
	var bad := results.filter(func(r): return not bool(r["clicked"]))
	print("TOOLTIP CHECK DONE: %d controls, %d lost clicks" % [results.size(), bad.size()])
	get_tree().quit()


## Up to four visible controls with a tooltip (buttons, cards...) under `root_node` (the whole scene by
## default), the top strip's menu / appendix buttons left out (they open a modal).
func _candidates(root_node: Node) -> Array:
	var out := []
	for n in (root_node if root_node != null else get_tree().root).find_children("*", "Control", true, false):
		var b := n as Control
		if not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if (b is BaseButton and (b as BaseButton).disabled) or str(b.get_path()).contains("TopRow"):
			continue
		var r := b.get_global_rect()
		if r.size.x < 12 or r.size.y < 12 or not Rect2(Vector2.ZERO, Vector2(1600, 1000)).encloses(r):
			continue
		if b.get_tooltip(r.size / 2.0) == "":
			continue
		out.append(b)
		if out.size() >= 4:
			break
	return out


## Opens the screen (`open`), then for each of its first tooltip controls: rest, click, record.
func _screen(tag: String, open: Callable, where: String = "") -> void:
	for i in 4:
		open.call()
		await _frames(25)
		var root_node: Node = gs.action_row.stack if where == "stack" else null
		var list := _candidates(root_node)
		if i >= list.size():
			return
		await _dwell_click(tag, list[i])


func _dwell_click(tag: String, b: Control) -> void:
	var hits := [0]
	var cb := func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			hits[0] += 1
	# Count the press the control receives (gui_input), whatever kind of control it is.
	b.gui_input.connect(cb)
	var pos := b.get_global_rect().get_center()
	_hold = Vector2(-1, -1)
	await _push_once(pos)
	for i in 80:
		await get_tree().process_frame
	var covered := false
	var shown := false
	for w in get_viewport().get_embedded_subwindows():
		if w is PopupPanel and (w as Window).theme_type_variation == &"TooltipPanel" and w.visible:
			shown = true
			covered = covered or Rect2(w.position, w.size).has_point(pos)
	await _shot("tip_%s_%d" % [tag, results.size()])
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await get_tree().process_frame
	if is_instance_valid(b) and b.gui_input.is_connected(cb):
		b.gui_input.disconnect(cb)
	# Release away from it (nothing is activated).
	var up := ev.duplicate()
	up.pressed = false
	up.position = Vector2(2, 2)
	up.global_position = Vector2(2, 2)
	get_viewport().push_input(up, true)
	await _frames(3)
	var rec := {"screen": tag, "control": (b.get_class() + " " + str(b.get("text"))) if is_instance_valid(b) else "(gone)",
		"tooltip_shown": shown, "tooltip_covered_pointer": covered, "clicked": hits[0] > 0}
	results.append(rec)
	print("TIP ", JSON.stringify(rec))


func _push_once(pos: Vector2) -> void:
	get_viewport().warp_mouse(pos)
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = Vector2(3, 0)
	get_viewport().push_input(ev, true)
	await _frames(2)
