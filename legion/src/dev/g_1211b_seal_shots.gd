extends SceneTree
## Dev-only windowed evidence of the owner feedback of 11 Dec 2026, group G (#31 art, #32): the 13 upgrade seals,
## round wax seals with no ribbons. Shots: a gallery of every seal large, active and used (CardStamps.Icon, the
## rewards control), with each at card size beside it; cards wearing 3-4 seals at hand, board, mini and big size
## (active and used, with crops zoomed so the ~21 px seals can be judged); the stamp hover tooltip; the rules back's
## upgrade ribbons; the rewards upgrade roll (hovered) and the chosen list's seal icon. Built without Main. Run NOT
## headless:
##   godot --path legion -s res://src/dev/g_1211b_seal_shots.gd -- <absolute output dir> [--tag=<suffix>]
## Development save folder only.

var out_dir := ""
var tag := ""
var host_ui: Control
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://g1211b"
	for a in args:
		if String(a).begins_with("--tag="):
			tag = String(a).split("=")[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(200.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


## The window as an Image; saved as `file` unless it is "" (a frame only cropped from).
func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	if file != "":
		img.save_png(out_dir.path_join(file + tag + ".png"))
		print("SHOT ", file + tag)
	return img


func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_NEAREST)
	sub.save_png(out_dir.path_join(file + tag + ".png"))
	print("SHOT ", file + tag)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _clear() -> void:
	for c in host_ui.get_children():
		c.queue_free()
	await _frames(3)


func _bg() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color("14110e")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host_ui.add_child(bg)
	return bg


func run() -> void:
	CampaignRun.delete_save()
	host_ui = Control.new()
	host_ui.name = "Host"
	host_ui.theme = UIStyle.make_theme()
	root.add_child(host_ui)
	await _frames(4)
	host_ui.size = root.get_visible_rect().size
	await _gallery()
	await _cards()
	await _rewards(Vector2i(1600, 1000), "")
	CampaignRun.delete_save()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("G1211B DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


# ---------------------------------------------------------------- gallery

## Every seal large (active over used), its name, and the seal at card size (21 px) beside its 2x.
func _gallery() -> void:
	_bg()
	var keys := CardStamps.keys()
	_check("13 upgrades in data", keys.size() == 13, str(keys))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.position = Vector2(30, 22)
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 14)
	host_ui.add_child(grid)
	for k in keys:
		_check("art for " + k, CardStamps.texture(k) != null)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.custom_minimum_size.x = 290
		grid.add_child(col)
		var pair := HBoxContainer.new()
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.add_theme_constant_override("separation", 0)
		col.add_child(pair)
		pair.add_child(CardStamps.Icon.new(k, 176.0, false))
		pair.add_child(CardStamps.Icon.new(k, 110.0, true))
		var small := HBoxContainer.new()
		small.alignment = BoxContainer.ALIGNMENT_CENTER
		small.add_theme_constant_override("separation", 10)
		col.add_child(small)
		# The seal as a hand card draws it (21 px across: the Icon's square is 21 / ART_SEAL_K), active and used.
		var px := 21.0 / CardStamps.ART_SEAL_K
		for u in [false, true]:
			var ic := CardStamps.Icon.new(k, px, u)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			small.add_child(ic)
		var nm := Gilt.heading(CardStamps.name_of(k).to_upper(), 13, Gilt.GOLD_L, 1.5)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(nm)
	await _wait(0.6)
	await _shot("upgrade_seals_gallery_2026_12_11b")
	await _clear()


# ---------------------------------------------------------------- cards

func _first(cat: String, skip: int = 0) -> Dictionary:
	var n := 0
	for d in CardDB.all():
		if String(d["category"]) == cat and Series.is_offerable(int(d["id"])):
			if n == skip:
				return Series.card_summary(int(d["id"]))
			n += 1
	return {}


func _cards() -> void:
	_bg()
	var unit := _first("unit", 3)
	var unit2 := _first("unit", 8)
	var spell := _first("spell", 2)
	var trap := _first("trap", 1)
	var fusion := _first("fusion")
	var sets := [
		[unit, "big", ["innate", "tag_team", "elemental", "dead_mans_switch"]],
		[unit2, "hand", [{"key": "vitality", "used": false}, {"key": "cursed_idol", "used": true}, {"key": "magic_shield", "used": false}, {"key": "replay", "used": false}]],
		[spell, "hand", ["economy", "supplies", "gold_stash"]],
		[trap, "hand", [{"key": "empower", "used": true}, {"key": "dimension_traveller", "used": false}, {"key": "magic_shield", "used": true}]],
		[fusion, "mini", ["elemental", "dead_mans_switch", "replay"]],
		[unit, "board", [{"key": "economy", "used": false}, {"key": "empower", "used": true}, {"key": "cursed_idol", "used": false}, {"key": "gold_stash", "used": false}]],
		[unit2, "board", ["tag_team", "supplies", "dimension_traveller"]],
	]
	var row := HBoxContainer.new()
	row.position = Vector2(30, 40)
	row.add_theme_constant_override("separation", 26)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	host_ui.add_child(row)
	var widgets: Array = []
	for s in sets:
		var v := MatchView.summary_view(s[0])
		v["upgrades"] = s[2]
		var cw := CardWidget.new().setup(v, s[1])
		cw.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(cw)
		widgets.append(cw)
	# The same big card flipped to its rules back (the Upgrade ribbons carry each seal).
	var back := MatchView.summary_view(unit2)
	back["upgrades"] = [{"key": "vitality", "used": false}, {"key": "cursed_idol", "used": true}, {"key": "magic_shield", "used": false}]
	var bw := CardWidget.new().setup(back, "big")
	bw.position = Vector2(30, 470)
	host_ui.add_child(bw)
	await _wait(0.5)
	bw.flip_t = 1.0
	await _wait(0.6)
	var img := await _shot("upgrade_seals_cards_2026_12_11b")
	for i in widgets.size():
		var cw: CardWidget = widgets[i]
		var hits := cw.status_hits().filter(func(h): return h.has("stamp"))
		_check("card %d stamp hits" % i, hits.size() == (sets[i][2] as Array).size(), str(hits.size()))
	# Zoomed crops: the hand cards' seal columns and the board cards (3x, nearest: the real pixels).
	var hand: CardWidget = widgets[1]
	var hr := hand.get_global_rect()
	var zr := Rect2(widgets[1].get_global_rect().position, Vector2.ZERO)
	for i in [1, 2, 3]:
		zr = zr.merge((widgets[i] as CardWidget).get_global_rect())
	_zoom(img, zr.grow(4), 2.0, "upgrade_seals_hand_zoom_2026_12_11b")
	var b0: CardWidget = widgets[5]
	var b1: CardWidget = widgets[6]
	var br := b0.get_global_rect().merge(b1.get_global_rect()).grow(4)
	_zoom(img, br, 3.0, "upgrade_seals_board_zoom_2026_12_11b")
	_zoom(img, bw.get_global_rect().grow(4), 2.0, "upgrade_seals_rules_back_2026_12_11b")
	# The hover tooltip on a stamp.
	var hits := hand.status_hits().filter(func(h): return h.has("stamp"))
	if not hits.is_empty():
		var h: Dictionary = hits[hits.size() - 1]
		hand._update_status_tip((h["rect"] as Rect2).get_center())
		await _wait(0.5)
		_check("tooltip names the stamp", StatusTip.shown_text() == CardStamps.name_of(String(h["stamp"])), StatusTip.shown_text())
		var t2 := await _shot("")
		_zoom(t2, Rect2(hr.position + Vector2(-70, -14), Vector2(420, 190)), 2.0, "upgrade_seals_tooltip_2026_12_11b")
		hand._update_status_tip(Vector2(-100, -100))
	await _clear()


# ---------------------------------------------------------------- rewards

func _rewards(win: Vector2i, sfx: String) -> void:
	DisplayServer.window_set_size(win)
	root.size = win
	host_ui.size = Vector2(win)
	await _frames(4)
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	var lh := LocalHost.new()
	host_ui.add_child(lh)
	lh.start({"resume": s})
	var gs := GameScreen.new()
	gs.size = Vector2(win)
	host_ui.add_child(gs)
	await gs.attach(lh.seats[0])
	await _wait(1.6)
	var panels = gs.overlays.rewards
	panels.choose_mode("upgrade")
	await _wait(1.0)
	var groups := GameRewardPanels.deck_groups(gs.view.get("deck", []), true)
	for g in groups:
		if String(g["card"].get("category", "")) == "unit" and CardStamps.can_upgrade("unit", g["upgrades"]):
			panels._sel = String(g["key"])
			break
	panels._sync_confirm()
	panels.confirm_button().pressed.emit()
	await _wait(0.6)
	lh.broadcast()
	await _wait(1.4)
	var stamps := gs.find_children("Stamp_*", "", true, false)
	_check("upgrade roll: three seals", stamps.size() == 3, str(stamps.size()))
	if stamps.size() == 3:
		(stamps[1] as Control).grab_focus()
	await _wait(0.5)
	await _shot("upgrade_seals_rewards_roll_2026_12_11b".replace("_2026", sfx + "_2026"))
	panels.pick_upgrade(1, GameRewardPanels.upgrade_sig(gs.view["rewards"]))
	await _wait(0.6)
	lh.broadcast()
	await _wait(1.6)
	await _shot("upgrade_seals_rewards_chosen_2026_12_11b".replace("_2026", sfx + "_2026"))
	await _clear()
