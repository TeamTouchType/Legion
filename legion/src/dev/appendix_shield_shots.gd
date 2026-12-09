extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the owner's feedback of 9 Dec 2026: the appendix in its new design (no close
## button; a click off it closes it), the Shield badge on a unit and in the prompt-free board, and the Shield animation
## (applied: a shield forms and settles; blocking a destruction: it takes the hit and cracks, then fades with stacks
## left or shatters on its last). Launched with
##   godot --path legion -- --appendix-shots=<absolute dir>
## Writes PNGs and `appendix_report.json`. The animation frames are taken with Engine.time_scale slowed (SLOW).

const BASTION := 93
const KOMODO := 110
## Time scale while the animation frames are captured.
const SLOW := 0.12


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true   # in memory only
	await _frames(5)
	main._privacy = false
	await _board()
	await _appendix()
	await _shield_fx()
	_finish_report()


func _board() -> void:
	main._start_local({"seed": 4242, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	await _frames(8)
	host = main.local_host
	host.handle(0, {"t": "pick_starter", "index": 7})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs = main.screen
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	a = m.active
	o = 1 - a
	uids["bastion"] = _put(a, BASTION, 1, "atk")
	uids["mage"] = _put(a, 1, 2, "atk")
	uids["komodo"] = _put(o, KOMODO, 1, "atk")
	m.cards[uids["bastion"]]["st"] = {"eternal": 2, "pierce": 1}
	m.cards[uids["komodo"]]["st"] = {"eternal": 1}
	m.add_log("[dev] Board arranged for the 9 Dec appendix / Shield verification run.")
	host.broadcast()
	_view_seat(a)
	await _move(Vector2(1120, 640))
	await _wait(6.5)   # past the coin flip
	await _shot("01_board_shield_badges")
	_zoom("01b_shield_badge_zoom", _slot_rect(a, "unit", 1).grow(30))
	_zoom("01c_shield_badge_opponent_zoom", _slot_rect(o, "unit", 1).grow(30))
	_check("Shield badge texture is the shield SVG", CardStatusIcons.badge("eternal").resource_path.ends_with("badge_eternal.svg"))


func _appendix() -> void:
	await _click(gs.appendix.button.get_global_rect().get_center())
	await _wait(0.8)
	_check("appendix opens from the book button", gs.appendix.is_open())
	# Batch 4 (owner, 9 Dec 2026): the regular modal's round close button is back at the top right.
	_check("appendix has its round close button", gs.appendix.close_button != null and gs.appendix.close_button.is_visible_in_tree())
	await _move(Vector2(1500, 900))
	await _wait(0.3)
	await _shot("02_appendix_top")
	var sc := gs.appendix.scroll
	sc.scroll_vertical = 470
	await _wait(0.3)
	await _shot("03_appendix_buffs")
	sc.scroll_vertical = 100000
	await _wait(0.3)
	await _shot("04_appendix_bottom")
	# A full-length render of the plate's content for side-by-side comparison with appendix.png.
	await _full_plate("05_appendix_full_content")
	sc.scroll_vertical = 0
	await _wait(0.2)
	# A click off the plate closes it.
	var r := gs.appendix.panel.get_global_rect()
	await _click(Vector2(r.position.x - 40.0, r.get_center().y))
	await _wait(0.6)
	_check("a click outside closes the appendix", not gs.appendix.is_open())
	await _shot("06_after_outside_click")
	await _click(gs.appendix.button.get_global_rect().get_center())
	await _wait(0.6)
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check("Esc closes the appendix", not gs.appendix.is_open())


## The plate's whole list rendered in one tall image: the plate is grown past the window into a SubViewport-free
## capture by scrolling page by page and stitching the list area.
func _full_plate(name: String) -> void:
	var sc := gs.appendix.scroll
	var pr := gs.appendix.panel.get_global_rect()
	var srect := sc.get_global_rect()
	var total := int(gs.appendix.list.get_combined_minimum_size().y)
	var page := int(srect.size.y)
	var head_h := int(srect.position.y - pr.position.y)
	var out := Image.create(int(pr.size.x), head_h + total + int(GameAppendix.PAD_BOTTOM), false, Image.FORMAT_RGBA8)
	out.fill(Color("0e0c0b"))
	sc.scroll_vertical = 0
	await _wait(0.25)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(int(pr.position.x), int(pr.position.y), int(pr.size.x), head_h), Vector2i.ZERO)
	var y := 0
	while y < total:
		sc.scroll_vertical = y
		await _wait(0.2)
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var off := sc.scroll_vertical
		var h := mini(page, total - off)
		out.blit_rect(img, Rect2i(int(pr.position.x), int(srect.position.y), int(pr.size.x), h), Vector2i(0, head_h + off))
		if off + page >= total:
			break
		y = off + page
	out.save_png(out_dir.path_join(name + ".png"))


func _shield_fx() -> void:
	var rect := _slot_rect(a, "unit", 2).grow(46)
	# Applied: a shield forms on the Mage and settles.
	Engine.time_scale = SLOW
	m.apply_status(uids["mage"], "eternal", 1)
	host.broadcast()
	await _frames_of("07_apply", rect, 6, 0.1)
	Engine.time_scale = 1.0
	await _wait(1.5)
	# Blocking: the Bastion (2 Shield) is destroyed by an effect: the shield takes the hit, cracks and fades.
	rect = _slot_rect(a, "unit", 1).grow(46)
	Engine.time_scale = SLOW
	m.destroy(uids["bastion"], "effect", -1, o)
	m.run()
	host.broadcast()
	await _frames_of("08_block", rect, 6, 0.1)
	Engine.time_scale = 1.0
	await _wait(1.5)
	_check("the Bastion survived with 1 Shield", m.unit_on_field(uids["bastion"]) and m.status_count(uids["bastion"], "eternal") == 1)
	# The last stack: it shatters.
	Engine.time_scale = SLOW
	m.destroy(uids["bastion"], "effect", -1, o)
	m.run()
	host.broadcast()
	await _frames_of("09_break", rect, 7, 0.1)
	Engine.time_scale = 1.0
	await _wait(1.5)
	_check("the Bastion survived its last Shield", m.unit_on_field(uids["bastion"]) and m.status_count(uids["bastion"], "eternal") == 0)
	await _shot("10_board_after_shields")


## `n` zoomed frames of the board region `rect`, `step` game seconds apart (real time scaled by Engine.time_scale).
func _frames_of(prefix: String, rect: Rect2, n: int, step: float) -> void:
	for i in n:
		await _wait(step / Engine.time_scale * 0.5 if i == 0 else step / Engine.time_scale)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		_save_zoom(img, "%s_%d" % [prefix, i], rect)


func _zoom(name: String, rect: Rect2) -> void:
	_save_zoom(get_viewport().get_texture().get_image(), name, rect)


func _save_zoom(img: Image, name: String, rect: Rect2) -> void:
	var r := Rect2i(rect).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop := img.get_region(r)
	crop.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(name + ".png"))


func _finish_report() -> void:
	Engine.time_scale = 1.0
	var fails := checks.filter(func(c): return not c["ok"])
	var f := FileAccess.open(out_dir.path_join("appendix_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - fails.size(), "failed": fails.size()}, "  "))
	f.close()
	print("APPENDIX DRIVER DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	get_tree().quit()
