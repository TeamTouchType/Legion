extends "res://src/dev/gilt_field_shots.gd"
## Development-only windowed evidence for the hud items of the owner's 7 Dec 2026 feedback
## (design/ui-feedback-2026-12-07.md: F3, F4, F7, F10, O2, O3, O8, O18, O26, O30). Launched through its
## boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207_hud_boot.gd -- <absolute dir> --fb1207-hud-shots [--only=<step>] [--tag=x]
## Stages the Gilt field board (gilt_field_shots._stage) through the real engine and LocalHost, then writes
## <tag>_<step>.png (1600x1000) and 3x zoom crops of the plates, gems, phase track and attack preview.

var tag := "after"
## A resting pointer position over nothing (left of the field, below the opponent plate).
const REST := Vector2(160, 460)


func run(main_node: Node, dir: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--tag="):
			tag = String(arg).split("=")[1]
	await super(main_node, dir)


func _steps() -> void:
	if only == "" or only == "field":
		await _field_steps()
	if only == "" or only == "tabs":
		await _tab_steps()
	if only == "" or only == "menu":
		await _menu_steps()
	if only == "" or only == "battle":
		await _battle_hud_steps()
	if only == "" or only == "fusion":
		await _fusion_steps()
	if only == "" or only == "end":
		await _end_steps()
	if only == "" or only == "page":
		await _page_steps()


## A live match: my turn, two of six AP left (gems spent and full), the plates, HP bars, duel controls.
func _field_steps() -> void:
	m.players[a]["ap"] = 2
	m.players[a]["ap_start"] = 6
	m.players[a]["hp"] = 47
	m.players[o]["hp"] = 60
	host.broadcast()
	await _move(REST)
	await _wait(1.0)
	await _save("01_live_match")
	await _zoom("02_zoom_my_plate", (gs.board.plates[1] as Control).get_global_rect().grow_individual(8, 8, 8, 100))
	await _zoom("03_zoom_opp_plate", (gs.board.plates[0] as Control).get_global_rect().grow(8))
	m.players[a]["ap"] = 6
	host.broadcast()
	await _wait(1.0)
	await _zoom("04_zoom_ap_full", (gs.board.plates[1] as Control).get_global_rect().grow(8))
	m.players[a]["hp"] = 12
	host.broadcast()
	await _wait(1.6)
	await _zoom("05_zoom_hp_low", (gs.board.plates[1] as Control).get_global_rect().grow(8))
	m.players[a]["hp"] = 47
	m.players[a]["ap"] = 2
	host.broadcast()
	await _wait(1.0)


## The log / details tabs: the log at rest, a hovered card peeking the details, a selected card, a pile.
func _tab_steps() -> void:
	await _move(REST)
	await _wait(0.6)
	await _save("10_tabs_log")
	await _move(_slot_rect(o, "unit", 1).get_center())
	await _wait(0.8)
	await _save("11_tabs_details_hover")
	gs.selection.select(uids["disciple"])
	await _move(REST)
	await _wait(0.8)
	await _save("12_tabs_details_selected")
	gs.selection.deselect()
	await _wait(0.8)
	gs.details.show_pile("spent")
	await _wait(0.8)
	await _save("13_tabs_pile_list")
	gs.details.close_pile()
	await _wait(0.8)
	await _save("14_tabs_back_to_log")


## O30: the open in-game menu with the pointer resting on the Menu button (its hover glow and cursor).
func _menu_steps() -> void:
	gs.menu.toggle()
	await _move(REST + Vector2(0, 200))
	await _wait(0.6)
	await _save("20_menu_open")
	await _zoom("21_zoom_menu_button_lit", gs.menu.menu_button.get_global_rect().grow_individual(120, 12, 12, 60))
	await _move(gs.menu.menu_button.get_global_rect().get_center())
	await _wait(0.4)
	print("CURSOR over Menu button: ", gs.menu.outside_catcher.mouse_default_cursor_shape, " held=", GameMenu.is_held(gs.menu.menu_button))
	await _zoom("22_zoom_menu_button_pointer", gs.menu.menu_button.get_global_rect().grow_individual(120, 12, 12, 60))
	gs.menu.toggle()
	await _move(REST)
	await _wait(0.6)
	print("held after close=", GameMenu.is_held(gs.menu.menu_button))


## O3 / O26: the Battle Phase track and an attack on an Eternal defender (the Eternal mark on the arrow).
func _battle_hud_steps() -> void:
	m.apply_status(uids["komodo"], "eternal", 1)
	host.handle(a, {"t": "next_phase"})
	_drain()
	await _wait(1.6)
	gs.skip_effects()
	await _move(REST)
	await _wait(0.6)
	await _save("30_battle_phase")
	await _zoom("31_zoom_phase_track", gs.sidebar.turn_panel.get_global_rect().grow(6))
	var su: int = uids["disciple"]
	gs.selection.select(su)
	await _wait(0.4)
	if "Attack" in _row_labels():
		await _click_row("Attack")
		await _wait(0.5)
		for slot in [0, 1, 3, 5]:
			var r := _slot_rect(o, "unit", slot)
			await _move(r.get_center() + Vector2(r.size.x * 0.3, r.size.y * 0.3))
			await _wait(0.7)
			if gs.preview.text != "":
				await _save("32_attack_preview_slot%d_%s" % [slot, gs.preview.verdict])
				await _zoom("33_zoom_attack_preview_slot%d" % slot, r.grow_individual(60, 40, 60, 260))
	gs.selection.cancel()
	gs.selection.cancel()
	await _wait(0.4)


## O8: the slower Fusion summon, captured through its build, climax and landing.
func _fusion_steps() -> void:
	var fx: FxPlayer = gs.fx
	if gs.fx_slot_item(a, "unit", 2).is_empty():
		return
	await _move(REST)
	var t0 := Time.get_ticks_msec()
	fx._summon.play("fusion", a, 2, [], {"id": 12}, gs.mv)
	for t in [0.4, 0.9, 1.3, 1.55, 2.2]:
		while Time.get_ticks_msec() - t0 < int(t * 1000.0):
			await get_tree().process_frame
		await _save("40_fusion_%04d_ms" % int(t * 1000.0))
	await _wait(1.0)
	fx.finish_all()
	await _wait(0.3)


## O2: the victory and defeat presentations, centred on the whole window.
func _end_steps() -> void:
	var fx: FxPlayer = gs.fx
	await _move(REST)
	fx.start_game_end(a)
	await _wait(1.3)
	await _save("50_victory")
	fx.finish_all()
	await _wait(0.4)
	fx.start_game_end(o)
	await _wait(1.3)
	await _save("51_defeat")
	fx.finish_all()
	await _wait(0.4)
	var stage := String(gs.view.get("stage", ""))
	gs.view["stage"] = "over"
	fx.start_game_end(a)
	await _wait(1.6)
	await _save("52_series_victory")
	fx.finish_all()
	await _wait(0.4)
	fx.start_game_end(o)
	await _wait(1.6)
	await _save("53_series_defeat")
	fx.finish_all()
	gs.view["stage"] = stage
	await _wait(0.4)


## O31 / O30: a series page's top bar tools (the chat tool beside the settings cog), at rest and hovered.
func _page_steps() -> void:
	var page := SeriesPage.new()
	page.set_top("Series rewards")
	gs.add_child(page)
	page.z_index = UiLayers.GAME_MENU - 2   # under the menu, as the real series page
	var chat := GameChat.PageTool.new(gs)
	chat.name = "ChatTool"
	page.tools.add_child(chat)
	await _move(Vector2(800, 600))
	await _wait(0.6)
	var bar: Rect2 = page.top_bar.right_box.get_global_rect().grow_individual(40, 10, 10, 10)
	await _save("60_page_top_bar")
	await _zoom("61_zoom_page_tools", bar)
	await _move(chat.get_global_rect().get_center())
	await _wait(0.4)
	await _zoom("62_zoom_page_chat_hover", bar)
	await _move(page.cog.get_global_rect().get_center())
	await _wait(0.4)
	await _zoom("63_zoom_page_cog_hover", bar)
	# O30: the cog stays lit while the menu it opened is up, with the hand over it.
	gs.menu.anchor_override = page.cog
	gs.menu.toggle()
	await _move(Vector2(800, 600))
	await _wait(0.6)
	await _save("64_page_cog_menu_open")
	await _zoom("65_zoom_page_cog_lit_menu_open", bar.grow_individual(0, 0, 0, 120))
	gs.menu.toggle()
	await _wait(0.5)
	gs.menu.anchor_override = null
	page.queue_free()
	await _wait(0.3)


func _save(name: String) -> void:
	await _shot("%s_%s" % [tag, name])
	print("SHOT ", name)


## Saves `r` (global px) of the frame scaled 3x.
func _zoom(name: String, r: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * 3, rr.size.y * 3, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join("%s_%s.png" % [tag, name]))
	print("ZOOM ", name)
