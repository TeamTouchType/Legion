extends SceneTree
## Dev-only windowed evidence + flow check for the Card list screen (F14). Run NOT headless:
##   godot --path legion -s res://src/dev/catalogue_flow_shots.gd -- <absolute output dir> [WxH]
## Opens the card list from the main menu and drives it with real pointer / key events: hover,
## select, keyboard navigation, search, category filter, sort, no-results, the tick-box Cost list
## (Clear all / Select all, closed labels; 2026-12-03 batch 2 FB-1 / FB-4), the Transformed / Disabled
## dropdown (FB-5), inspect, Esc priority and Esc back; then the Host game panel with Draft chosen
## (FB-6: no "Each player drafts" block). Saves screenshots and quits with the number of failed checks.

var out_dir: String = ""
var main: Node
var cl: CardListScreen
var tag: String = ""
var fails: int = 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://catalogue"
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


func _move(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	mv.relative = Vector2(4, 0)
	root.push_input(mv, true)
	await _frames(3)


func _click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	await _move(pos)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = button
		ev.pressed = pressed
		root.push_input(ev, true)
		await _frames(1)
	await _frames(3)


func _click_node(c: Control, button: int = MOUSE_BUTTON_LEFT) -> void:
	await _click(c.get_global_rect().get_center(), button)


func _wheel(pos: Vector2, down: bool, n: int) -> void:
	await _move(pos)
	for i in n:
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.position = pos
			ev.global_position = pos
			ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
			ev.pressed = pressed
			ev.factor = 1.0
			root.push_input(ev, true)
		await _frames(2)


func _key(code: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev, false)
		await _frames(1)
	await _frames(3)


## Cards the list shows by default: every card but the disabled ones (FB-5: Disabled unticked).
func _default_count() -> int:
	return CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"]))).size()


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(6)
	main._show_card_list()
	await _frames(8)
	cl = main.menu as CardListScreen
	var b := cl.browser
	_check("every enabled card shown", b.visible_count() == _default_count())
	_check("first card previewed", cl.shown_id() == int(b.visible_ids()[0]))
	_check("title reads Card list", cl.header.title.text.to_lower() == "card list")
	_check("sort reads Default", b.sort_opt.get_item_text(b.sort_opt.selected) == "Default")
	await _shot("01_catalogue")

	# Hover and select a unit card in the second row.
	var ids := b.visible_ids()
	var pick := int(ids[mini(b.columns() + 1, ids.size() - 1)])
	var w := b.cell_widget(pick)
	await _move(w.get_global_rect().get_center())
	await _click_node(w)
	_check("click selects into preview", cl.shown_id() == pick and w.selected)
	await _shot("02_selected")

	# Keyboard navigation.
	await _key(KEY_RIGHT)
	_check("Right arrow moves the selection", cl.shown_id() == int(ids[ids.find(pick) + 1]))
	await _key(KEY_DOWN)
	_check("Down arrow moves a row", cl.shown_id() == int(ids[ids.find(pick) + 1 + b.columns()]))

	# Smooth wheel scrolling.
	await _wheel(b.scroll.get_global_rect().get_center(), true, 6)
	await create_timer(0.5).timeout
	_check("wheel scrolls the grid", b.scroll.scroll_vertical > 0)
	await _shot("03_scrolled")
	await _wheel(b.scroll.get_global_rect().get_center(), false, 12)

	# Search, category filter, sort, no results.
	await _click_node(b.search)
	b.search.text = "dragon"
	b.search.text_changed.emit("dragon")
	await _frames(3)
	_check("search narrows the grid", b.visible_count() > 0 and b.visible_count() < _default_count())
	_check("preview follows the visible set", b.visible_ids().has(cl.shown_id()))
	await _shot("04_search_dragon")
	b.search.text = ""
	b.search.text_changed.emit("")
	b.search.release_focus()
	b.set_filter("category", ["fusion"])
	b.sort_opt.select(3)   # Highest ATK
	b.refresh()
	await _frames(3)
	var all_fusion := true
	for id in b.visible_ids():
		all_fusion = all_fusion and CardDB.get_def(int(id))["category"] == "fusion"
	_check("category filter shows only Fusion", all_fusion and b.visible_count() > 0)
	await _shot("05_fusion_by_atk")
	b.search.text = "zzzz-no-such-card"
	b.search.text_changed.emit(b.search.text)
	await _frames(3)
	_check("no-results state", b.visible_count() == 0 and b._no_match.visible and cl.preview_is_empty())
	await _shot("06_no_results")
	var clear := b._no_match.find_children("*", "Button", true, false)
	await _click_node(clear[0])
	_check("Clear filters restores everything", b.visible_count() == _default_count() and not cl.preview_is_empty())
	b.search.release_focus()

	# 2026-12-03 batch 2 (FB-1 / FB-4): the Cost list is tick boxes, all ticked, then a "Clear all"
	# button row. Open it with a click; work it with the keyboard (Down skips the separator).
	await _click_node(b.cost_filter)
	var pop := b.cost_filter.get_popup()
	var btn_i := b.cost_filter.button_index()
	_check("Cost list opens", pop.visible)
	_check("no Any row: the first row is the first cost", pop.get_item_text(0) == String(CardBrowser.COST_OPTIONS[0][0]))
	_check("every cost ticked by default", b.cost_filter.all_ticked() and b.cost_filter.text == "Any cost")
	_check("the last row is Clear all", pop.get_item_text(btn_i) == "Clear all" and btn_i == pop.item_count - 1)
	await _shot("08_cost_list_all_ticked")
	# Down x2 then Enter: untick "1 AP" (list stays open).
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check("one cost unticked, list still open", pop.visible and not b.filter_values("cost").has("ap:1"))
	_check("several ticked: Multiple costs", b.cost_filter.text == "Multiple costs")
	_check("button now Select all", pop.get_item_text(btn_i) == "Select all")
	# Down to the button row, Enter: Select all; Enter again: Clear all.
	for i in CardBrowser.COST_OPTIONS.size() - 1:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check("Select all ticks every cost", b.cost_filter.all_ticked() and b.cost_filter.text == "Any cost" and pop.visible)
	await _key(KEY_ENTER)
	_check("Clear all unticks every cost: No costs, no card", b.cost_filter.none_ticked() and b.cost_filter.text == "No costs" and b.visible_count() == 0)
	await _shot("09_cost_list_none")
	# Up skips the separator to Spirit, then Arcane: two costs ticked.
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	var two := ["kind:arcane", "kind:spirit"]
	_check("two costs ticked", b.filter_values("cost") == two and pop.visible)
	var either := b.visible_count() > 0
	for id in b.visible_ids():
		either = either and ["arcane", "spirit"].has(String(CardDB.get_def(int(id))["cost_kind"]))
	_check("cards of either cost shown", either)
	await _key(KEY_ESCAPE)
	await _frames(4)
	_check("Esc closes only the list", not pop.visible and main.menu == cl)
	_check("closed label: Multiple costs", b.cost_filter.text == "Multiple costs")
	await _shot("10_cost_multiple_closed")
	b.reset_filter("cost")

	# FB-5: the Transformed / Disabled dropdown. Transformed ticked, Disabled not, by default.
	var sp := b.special_filter
	_check("Transformed / Disabled dropdown present", sp != null)
	_check("defaults: Transformed on, Disabled off", b.shows_transformed() and not b.shows_disabled() and sp.text == "Transformed")
	var dis: Array = CardDB.all().filter(func(d): return CardDB.is_disabled(int(d["id"]))).map(func(d): return int(d["id"]))
	_check("disabled cards hidden by default", dis.all(func(id): return not b.is_shown(int(id))))
	_check("transformed forms listed by default", CardDB.all().any(func(d): return CardBrowser.is_transform_only(int(d["id"])) and b.is_shown(int(d["id"]))))
	await _click_node(sp)
	var sp_pop := sp.get_popup()
	_check("dropdown opens", sp_pop.visible)
	await _shot("11_transformed_disabled_open")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check("Disabled ticked: disabled cards listed", b.shows_disabled() and dis.all(func(id): return b.is_shown(int(id))) and sp.text == "Transformed, Disabled")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	_check("Transformed unticked: no form listed", not b.shows_transformed() and b.visible_ids().all(func(id): return not CardBrowser.is_transform_only(int(id))) and sp.text == "Disabled")
	await _key(KEY_ESCAPE)
	await _frames(4)
	if not dis.is_empty():
		b.select(int(dis[0]))
		b.reveal(int(dis[0]))
		await create_timer(0.4).timeout
	await _shot("12_disabled_only_closed")
	var reset: Button = null
	for btn in b.find_children("*", "Button", true, false):
		if (btn as Button).text == "Clear filters" and not b._no_match.is_ancestor_of(btn):
			reset = btn
	await _click_node(reset)
	_check("Clear filters: Transformed on, Disabled off again", b.shows_transformed() and not b.shows_disabled() and b.visible_count() == _default_count())

	# Inspect, Esc priority, Esc back.
	var w2 := b.cell_widget(int(b.visible_ids()[2]))
	await _click_node(w2, MOUSE_BUTTON_RIGHT)
	_check("right-click inspects", CardInspector.open_count() == 1)
	await _shot("07_inspector")
	await _key(KEY_ESCAPE)
	await _frames(4)
	_check("Esc closes only the inspector", CardInspector.open_count() == 0 and main.menu == cl)
	await _key(KEY_ESCAPE)
	await create_timer(1.4).timeout
	_check("Esc goes back to the main menu", main.menu is MainMenu)

	# FB-6: the Host game panel with Draft chosen has no "Each player drafts" block.
	var mm := main.menu as MainMenu
	main.opts["deck_mode"] = "draft"
	mm.pick("@play")
	await _frames(2)
	mm.pick("@online")
	await _frames(2)
	mm.pick("host_online")
	await create_timer(0.8).timeout
	_check("no draft summary on the host panel", mm.find_child("DraftSummary", true, false) == null)
	_check("no EACH PLAYER DRAFTS text", mm.find_children("*", "Label", true, false).all(func(l): return not (l as Label).text.to_upper().contains("EACH PLAYER DRAFTS")))
	await _shot("13_host_panel_draft")
	print("DONE fails=", fails)
	quit(fails)
