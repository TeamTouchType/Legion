extends "res://src/dev/gilt_field_shots.gd"
## Development-only windowed evidence for the owner's later notes of 7 Dec 2026 on the match screen: the
## field zones' tinted lines (Power blue, Trap / Spell red), the timer (a smaller turn time over a bigger
## "turn" caption line), the bigger Sacrifice Unit / Trap Prompts labels under the plate, and a pile row's
## floating rules back (no text tooltip), and the mid-duel leave dialog (the question alone). Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207c_hud_boot.gd -- <absolute dir> --fb1207c-hud-shots

const REST := Vector2(160, 460)


func _steps() -> void:
	await _move(REST)
	await _wait(1.0)
	await _save("01_field_zones_timer_plate")
	await _zoom("02_zoom_timer", gs.sidebar.clock_view.get_global_rect().grow(8))
	await _zoom("03_zoom_plate_controls", gs.board.controls.get_global_rect().grow(8))
	_new(a, 34, "spent")
	_new(a, 24, "spent")
	var u := _new(a, 82, "spent")
	host.broadcast()
	await _wait(0.6)
	gs.skip_effects()
	gs.selection.open_pile("spent")
	await _wait(0.6)
	var row: Control = gs.details.pile_row(u)
	# The list's second row (on screen) rather than one scrolled out of view.
	var rows := gs.details.pile_list.get_children().filter(func(c): return c is Control and (c as Control).has_meta("uid"))
	if rows.size() > 1:
		row = rows[1]
	if row != null:
		await _move(row.get_global_rect().get_center())
		await _wait(0.4)
		if gs.details.shown_row_preview() == null:
			row.mouse_entered.emit()
			await _wait(0.2)
	await _save("04_pile_row_rules_back_preview")
	gs.details.close_pile()
	await _wait(0.3)
	# The mid-duel leave dialog: the question alone (owner, 7 Dec 2026).
	gs.menu.confirm_forfeit(false)
	await _wait(0.6)
	await _save("05_leave_mid_duel_are_you_sure")
	gs.menu.close_dialog()


func _save(name: String) -> void:
	await _shot("hud_%s" % name)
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
	crop.save_png(out_dir.path_join("hud_%s.png" % name))
	print("ZOOM ", name)
