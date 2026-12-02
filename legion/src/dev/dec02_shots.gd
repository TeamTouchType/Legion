extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the owner's playtest of 2 Dec 2026 (UI items 1 and 2).
## Launched with
##   godot --path legion -- --dec02-shots=<absolute dir>
## 1. The card list lists the transformation-only forms in their sheet-index place, marked (muted face,
##    Transform frame and blossom medallion); the pane links the card each transforms from, and a click
##    on it goes there. The deck builder still lists collectible cards only.
## 2. A hot-seat draft series to its rewards: the rewards modal is centred on the field (left of the
##    sidebar) at 1600x900, 1280x720 and 1280x1024, nothing overflows it, the sidebar is uncovered and
##    takes the pointer (the log's Hide button works). The draft and next-game modals for comparison.
## Writes PNGs prefixed "d_" and `dec02_report.json`, then quits.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _window(Vector2i(1600, 900))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true   # in memory only
	await _frames(5)
	main._privacy = false
	await _card_list()
	await _rewards()
	_finish()


func _window(sz: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await _frames(2)
	DisplayServer.window_set_size(sz)
	await _frames(4)
	DisplayServer.window_set_size(sz)
	await _wait(0.5)


# ---------------------------------------------------------------- 1. card list

func _card_list() -> void:
	main._show_card_list()
	await _frames(6)
	await _move(Vector2(20, 980))
	await _wait(1.0)
	var cl := main.menu as CardListScreen
	var b := cl.browser
	_check("card list lists every card", b.visible_count() == CardDB.all().size(), "%d of %d" % [b.visible_count(), CardDB.all().size()])
	var only := b.visible_ids().filter(func(id): return CardBrowser.is_transform_only(int(id)))
	_check("transformation-only forms listed", only.size() >= 10, str(only.size()))
	var marked := only.filter(func(id): return b.cell_widget(int(id)).get_node_or_null("TransformOnlyMark") != null)
	_check("each transformation-only form is marked", marked.size() == only.size())
	var plain := b.visible_ids().filter(func(id): return not CardBrowser.is_transform_only(int(id)) and b.cell_widget(int(id)).get_node_or_null("TransformOnlyMark") != null)
	_check("no collectible card is marked", plain.is_empty(), str(plain))
	# Zadus (203) follows its Soul (202) in the sheet's order.
	var ids := b.visible_ids()
	_check("a God sits right after its Soul", ids.find(203) == ids.find(202) + 1, "%d %d" % [ids.find(202), ids.find(203)])
	b.select(202)
	b.reveal(202)
	await _wait(0.8)
	await _move(b.cell_widget(203).get_global_rect().get_center())
	await _wait(0.6)
	await _shot("d_01_card_list_soul_then_marked_god")
	b.select(203)
	await _wait(0.8)
	_check("the pane links the card it transforms from", cl._from.visible and cl._from.base_id == 202)
	_check("no 'In your decks' for a transformed form", not cl._facts._usage.visible)
	await _shot("d_02_card_list_god_selected_transforms_from")
	# The Symbiote chain: Larva comes from Spawn, Siphonophore from Larva.
	b.select(157)
	b.reveal(157)
	await _wait(0.8)
	_check("Siphonophore links Larva", cl._from.base_id == 156)
	await _shot("d_03_card_list_siphonophore")
	await _click(cl._from.base_card().get_global_rect().get_center())
	await _wait(0.8)
	_check("clicking the linked card selects it", b.selected_id == 156 and cl.shown_id() == 156, str(b.selected_id))
	await _shot("d_04_card_list_clicked_through_to_larva")
	# A filter that hides the base: the click clears the filters and goes there.
	for i in b.race_opt.item_count:
		if String(b.race_opt.get_item_metadata(i)) == "God":
			b.race_opt.select(i)
	b.refresh()
	await _wait(0.6)
	b.select(203)
	await _wait(0.6)
	await _shot("d_05_card_list_gods_filter")
	await _click(cl._from.base_card().get_global_rect().get_center())
	await _wait(0.8)
	_check("a hidden base: filters cleared, base selected", b.selected_id == 202 and b.is_shown(202) and b.visible_count() == CardDB.all().size())
	await _shot("d_06_card_list_back_to_soul")
	main._show_deck_builder()
	await _frames(6)
	await _wait(1.0)
	var db := main.menu as DeckBuilder
	var leak := db.browser.visible_ids().filter(func(id): return CardBrowser.is_transform_only(int(id)))
	_check("deck builder lists collectible cards only", leak.is_empty() and db.browser.visible_count() == CardDB.collectible().size(), str(leak))
	await _shot("d_07_deck_builder_unchanged")


# ---------------------------------------------------------------- 2. rewards modal

func _rewards() -> void:
	main._clear_screens()
	await _wait(0.4)
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "draft", "names": ["Ana", "Ben"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	_view_seat(0)
	await _wait(1.2)
	_check("draft modal left of the sidebar (unchanged)", gs.overlays.overlay.get_global_rect().end.x <= gs.size.x - gs.sidebar_w + 0.5)
	await _shot("d_09_draft_modal")
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	host.handle(0, {"t": "draft_confirm"})
	while not host.series.draft_complete(1) and guard < 200:
		host.handle(1, {"t": "draft_pick", "index": 0})
		guard += 1
	host.handle(1, {"t": "draft_confirm"})
	await _wait(0.6)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_view_seat(0)
	await _wait(2.0)
	host.handle(1, {"t": "concede"})
	await _wait(0.3)
	_view_seat(0)
	await _wait(6.0)
	_check("rewards stage", String(host.series.stage) == "rewards", String(host.series.stage))
	for win in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1280, 1024)]:
		await _window(win)
		_view_seat(0)
		await _wait(1.2)
		var tag := "%dx%d" % [win.x, win.y]
		var rw := gs.overlays.rewards
		_fit(tag + " types")
		await _move(Vector2(10, 10))
		await _shot("d_10_rewards_types_%s" % tag)
		rw.choose_mode("add")
		await _wait(0.9)
		_fit(tag + " add")
		await _shot("d_11_rewards_add_%s" % tag)
		rw.choose_mode("duplicate")
		await _wait(0.9)
		_fit(tag + " duplicate")
		await _shot("d_12_rewards_duplicate_%s" % tag)
	await _window(Vector2i(1600, 900))
	_view_seat(0)
	await _wait(1.0)
	await _sidebar_live()
	host.handle(0, {"t": "reward_finish"})
	host.handle(1, {"t": "reward_finish"})
	await _wait(0.4)
	_view_seat(0)
	await _wait(1.2)
	_check("next game stage", String(host.series.stage) == "first_player", String(host.series.stage))
	_check("next game: the dim covers the sidebar as before", gs.overlays.overlay_dim.size.x >= gs.size.x - 1.0)
	await _shot("d_15_next_game_modal")


## The rewards modal sits in the field (left of the sidebar), the dim leaves the sidebar out, and
## nothing inside the modal reaches outside it.
func _fit(name: String) -> void:
	_check(name + ": modal in the field, left of the sidebar", _in_field(),
		"modal %s, field right %.0f" % [gs.overlays.overlay.get_global_rect(), gs.size.x - gs.sidebar_w])
	var dim := gs.overlays.overlay_dim
	_check(name + ": the dim stops at the sidebar", absf(dim.size.x - (gs.size.x - gs.sidebar_w)) < 1.0, "%.0f" % dim.size.x)
	var bad := _overflow()
	_check(name + ": nothing outside the modal", bad.is_empty(), str(bad.slice(0, 6)))
	var wrap := gs.overlays.overlay_box.get_parent() as Control
	var sc := wrap.get_parent() as Control
	_check(name + ": the modal does not scroll", wrap.get_combined_minimum_size().y <= sc.size.y + 1.0,
		"content %.0f, room %.0f" % [wrap.get_combined_minimum_size().y, sc.size.y])


func _in_field() -> bool:
	var r := gs.overlays.overlay.get_global_rect()
	var field := gs.overlays.modal_region()
	var centred := absf(r.get_center().x - field.get_center().x) <= 1.5
	return r.position.x >= -0.5 and r.end.x <= gs.size.x - gs.sidebar_w + 0.5 and centred


## The sidebar takes the pointer while the rewards are open: the log's Hide button is hovered and
## clicked through the viewport.
func _sidebar_live() -> void:
	var hide := _find_button(gs.sidebar.log_panel, "Hide")
	_check("log Hide button found", hide != null)
	if hide == null:
		return
	var at := hide.get_global_rect().get_center()
	await _move(at)
	await _wait(0.4)
	var hov := get_viewport().gui_get_hovered_control()
	_check("the sidebar takes the pointer during rewards", hov != null and (hov == hide or hide.is_ancestor_of(hov)), str(hov))
	await _shot("d_13_rewards_sidebar_hover")
	var before := hide.text
	await _click(at)
	await _wait(0.6)
	_check("the log's Hide button works during rewards", hide.text != before, "%s -> %s" % [before, hide.text])
	await _shot("d_14_rewards_log_hidden")
	var again := _find_button(gs.sidebar.log_panel, hide.text) if is_instance_valid(hide) else null
	if again != null:
		await _click(again.get_global_rect().get_center())
		await _wait(0.4)


func _overflow() -> Array:
	var out: Array = []
	var frame := gs.overlays.overlay.get_global_rect().grow(1.0)
	_walk(gs.overlays.overlay_box, frame, out)
	return out


func _walk(n: Node, frame: Rect2, out: Array) -> void:
	if n is ScrollContainer and n != gs.overlays.overlay_box.get_parent().get_parent():
		var rc := (n as Control).get_global_rect()
		if not frame.encloses(rc):
			out.append("%s %s" % [n.name, rc])
		return
	if n is Control and (n as Control).is_visible_in_tree() and not (n as Control).top_level:
		var r := (n as Control).get_global_rect()
		if r.size.x > 0.5 and r.size.y > 0.5 and not frame.encloses(r):
			out.append("%s %s" % [n.name, r])
			return
	for ch in n.get_children():
		_walk(ch, frame, out)


func _finish() -> void:
	var fails := checks.filter(func(c): return not c["ok"])
	var f := FileAccess.open(out_dir.path_join("dec02_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - fails.size(), "failed": fails.size()}, "  "))
	f.close()
	print("DEC02 DRIVER DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	get_tree().quit()
