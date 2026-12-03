extends SceneTree
## Dev-only windowed evidence for the deck builder's transformation-only forms (2026-12-03). Run NOT headless:
##   godot --path legion -s res://src/dev/deck_builder_transform_shots.gd -- <absolute output dir> [WxH]
## Opens the deck builder from the main menu and ticks Transformed with a real click (every form,
## middle forms included), clicks a form (it is not added), then searches "transform" and "Komodo".
## Saves screenshots and quits with the number of failed checks.

var out_dir: String = ""
var tag: String = ""
var fails: int = 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://deck_transform"
	var sz := Vector2i(1600, 1000)
	if args.size() > 1:
		var p := String(args[1]).split("x")
		sz = Vector2i(int(p[0]), int(p[1]))
	tag = "%dx%d" % [sz.x, sz.y]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = sz
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("%s_%s.png" % [name, tag]))


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", name])


func _click(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	mv.relative = Vector2(4, 0)
	root.push_input(mv, true)
	await _frames(3)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		root.push_input(ev, true)
		await _frames(1)
	await _frames(3)


func _search(b: CardBrowser, text: String) -> void:
	b.search.text = text
	b.search.text_changed.emit(text)
	await _frames(3)
	b.search.release_focus()


func run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(6)
	main._show_deck_builder()
	await _frames(10)
	var db := main.menu as DeckBuilder
	var b := db.browser
	var forms: Array = CardDB.all().filter(func(d): return CardBrowser.is_transform_only(int(d["id"]))).map(func(d): return int(d["id"]))
	_check("unsearched: no forms listed", b.visible_ids().all(func(id): return not forms.has(int(id))))

	await _click(b.transformed_check.get_global_rect().get_center())
	_check("Transformed lists every form", b.visible_count() == forms.size() and forms.all(func(id): return b.is_shown(int(id))))
	var w := b.cell_widget(199)   # Angered Komodo, a middle form
	await _click(w.get_global_rect().get_center())
	_check("a click on a form adds nothing", db.counts.is_empty() and db.preview_id() == 199)
	await create_timer(0.5).timeout
	_check("the deny shake leaves the card in its place", w.rest_position() == Vector2(CardBrowser.CELL_PAD, CardBrowser.CELL_PAD))
	await _shot("11_deck_builder_transformed")

	await _frames(10)
	await _click(b.transformed_check.get_global_rect().get_center())
	_check("a second click unticks Transformed", not b.transformed_only())
	await _search(b, "transform")
	_check("search 'transform' lists every form", forms.all(func(id): return b.is_shown(int(id))))
	_check("search 'transform' lists collectible cards too", b.visible_ids().any(func(id): return CardDB.is_collectible(int(id))))
	await _shot("12_deck_builder_search_transform")

	await _search(b, "Komodo")
	_check("search 'Komodo' lists Battle, Angered and Bloodlust", b.is_shown(35) and b.is_shown(199) and b.is_shown(200))
	await _shot("13_deck_builder_search_komodo")
	print("DONE fails=", fails)
	quit(fails)
