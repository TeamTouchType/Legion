extends "res://src/dev/gilt_field_shots.gd"
## Development-only windowed evidence for the hud items of the owner's second list of 7 Dec 2026
## (design/ui-feedback-2026-12-07b.md: B15, B17, B20, B26, B27). Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207b_hud_boot.gd -- <absolute dir> --fb1207b-hud-shots [--only=<step>]
## Stages the Gilt field board (gilt_field_shots._stage) through the real engine and LocalHost, then writes
## hud_<step>.png (1600x1000) and 3x zoom crops of the side panel's tabs, the turn panel and the Extra Deck list.

## A resting pointer position over nothing (left of the field, below the opponent plate).
const REST := Vector2(160, 460)


func run(main_node: Node, dir: String) -> void:
	# B15: show the default tab (forget any tab chosen in an earlier development run).
	var cf := ConfigFile.new()
	cf.load(SideTabs.settings_path())
	if cf.has_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY):
		cf.erase_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY)
	cf.save(SideTabs.settings_path())
	SideTabs.reset_cache()
	await super(main_node, dir)


func _steps() -> void:
	if only == "" or only == "tabs":
		await _tab_steps()
	if only == "" or only == "pulse":
		await _pulse_steps()
	if only == "" or only == "clock":
		await _clock_steps()
	if only == "" or only == "extra":
		await _extra_steps()


## B15 / B20: Card details on the left and shown by default; the log tab after new lines (no dot).
func _tab_steps() -> void:
	await _move(REST)
	await _wait(1.0)
	await _save("01_match_card_details_default")
	var head: Rect2 = gs.sidebar.side_panel.get_global_rect()
	head.size.y = 90.0
	await _zoom("02_zoom_tabs_details_default", head.grow(6))
	await _move(_slot_rect(o, "unit", 1).get_center())
	await _wait(0.8)
	await _save("03_hover_card_details")
	await _move(REST)
	for i in 3:
		m.add_log("[dev] A new log line while Card details shows (%d)." % (i + 1))
	host.broadcast()
	await _wait(1.0)
	await _zoom("04_zoom_tabs_new_log_lines_no_dot", head.grow(6))
	gs.sidebar.tabs.choose(SideTabs.LOG)
	await _wait(0.8)
	await _save("05_game_log_tab_chosen")
	await _zoom("06_zoom_tabs_log_chosen", head.grow(6))
	gs.sidebar.tabs.choose(SideTabs.DETAILS)
	await _wait(0.6)


## B17: the phase button's "do this next" cue: its two lines breathe (low, rising, peak), no box; Reduce
## motion's steady glow; the button at rest without the cue for comparison.
func _pulse_steps() -> void:
	await _move(REST)
	var tp: Rect2 = gs.sidebar.turn_panel.get_global_rect().grow(6)
	gs.sidebar.set_cta(false)
	await _wait(0.6)
	await _zoom("10_zoom_phase_button_no_cue", tp)
	gs.sidebar.set_cta(true)
	var t0 := Time.get_ticks_msec()
	var per := FieldButton.LinePulse.PERIOD
	for f in [0.02, 0.25, 0.5]:
		while Time.get_ticks_msec() - t0 < int(f * per * 1000.0):
			await get_tree().process_frame
		await _zoom("11_zoom_phase_button_pulse_%02d" % int(f * 100.0), tp)
	await _save("12_phase_button_pulse_peak")
	gs.sidebar.set_cta(false)
	UIStyle.reduce_motion = true
	gs.sidebar.set_cta(true)
	await _wait(0.4)
	await _zoom("13_zoom_phase_button_reduce_motion", tp)
	UIStyle.reduce_motion = false
	gs.sidebar.set_cta(false)
	await _wait(0.4)


## B26: the tighter turn panel with the bigger turn number, timer and hourglass; the hourglass through one loop.
func _clock_steps() -> void:
	await _move(REST)
	await _wait(0.5)
	await _save("20_turn_panel")
	var tp: Rect2 = gs.sidebar.turn_panel.get_global_rect().grow(6)
	await _zoom("21_zoom_turn_panel", tp)
	var cv: Rect2 = gs.sidebar.clock_view.get_global_rect().grow(8)
	var g: DuelClock.Glass = gs.sidebar.clock_view.clock.glass
	# Wait for a fresh loop (just after a flip), then catch the sand running and the next turn over.
	var guard := 0
	while not g.turning() and guard < 900:
		await get_tree().process_frame
		guard += 1
	while g.turning():
		await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	for ms in [300, 1800, 3400]:
		while Time.get_ticks_msec() - t0 < ms:
			await get_tree().process_frame
		await _zoom("22_zoom_hourglass_%04d_ms" % ms, cv)
	guard = 0
	while not g.turning() and guard < 900:
		await get_tree().process_frame
		guard += 1
	for q in [0.3, 0.6]:
		while g.turning() and g.flip < q:
			await get_tree().process_frame
		await _zoom("23_zoom_hourglass_turning_%02d" % int(q * 100.0), cv)


## B27: the Extra Deck list with a Fusion Summon (glowing can-act blue) and a Spirit's summons (plain).
func _extra_steps() -> void:
	_put(a, 27, 2, "atk")          # Hydra (Dragon)
	_put(a, 40, 3, "atk")          # Alasdair: Pay 1 AP: Fusion Summon (Field)
	_new(a, 82, "hand")
	uids["wyrm"] = _new(a, 93, "extra")
	uids["kaya"] = _new(a, 170, "extra")
	_new(a, 34, "spent")
	_new(a, 24, "spent")
	m.players[a]["ap"] = 2
	host.broadcast()
	await _wait(0.8)
	gs.skip_effects()
	gs.selection.open_pile("extra")
	await _move(REST)
	await _wait(1.0)
	await _save("30_extra_deck_list")
	var row: Control = gs.details.pile_row(uids["wyrm"])
	if row != null:
		await _zoom("31_zoom_fusion_summon_glow", row.get_global_rect().grow(10))
		await _wait(CardOverlays.READY_PERIOD_MS / 2000.0)
		await _zoom("32_zoom_fusion_summon_glow_breath", row.get_global_rect().grow(10))
	var krow: Control = gs.details.pile_row(uids["kaya"])
	if krow != null:
		await _zoom("33_zoom_spirit_summons_plain", krow.get_global_rect().grow(10))
	gs.details.close_pile()
	await _wait(0.4)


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
