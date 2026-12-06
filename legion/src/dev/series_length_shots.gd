extends SceneTree
## Dev-only windowed evidence for Q1 (owner, 6 Dec 2026: Best of 9 and 11): the series widgets at
## best of 3, 7, 9 and 11, each in the space the game gives it: the sidebar's SeriesMedallion in a
## sidebar-wide panel, the in-game menu's compact SeriesScoreboard scaled into GameMenu.SERIES_W, and
## the SeriesResults card (the scoreboard's hover card and the spectator's series section). Two shots:
## a series in progress and the same series over. Run NOT headless:
##   godot --path legion -s res://src/dev/series_length_shots.gd -- <absolute output dir>

const LENGTHS := [3, 7, 9, 11]
const COL_W := 400.0
## The sidebar series panel: the column is SIDEBAR_W wide less its right margin.
const SIDE_PANEL_W := FieldGeo.SIDEBAR_W - FieldGeo.SIDE_RIGHT

var out_dir: String = ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://series_length_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


## Results (winner seat per game) of a series of `best` in progress, and of the same series decided.
func _results(best: int, over: bool) -> Array:
	var need := best / 2 + 1
	var mid: Array = {3: [0], 7: [1, 0, 0, 1], 9: [0, 1, 1, 0, 0, 1], 11: [1, 0, 0, 1, 1, 0, 0, 1]}[best]
	if not over:
		return mid
	var out := mid.duplicate()
	var sc := [out.count(0), out.count(1)]
	while sc[0] < need and sc[1] < need:
		var w := out.size() % 2   # alternate to the end, so long series go the distance
		out.append(w)
		sc[w] += 1
	return out


func _view(best: int, results: Array, names: Array, over: bool) -> Dictionary:
	var hist := []
	var sc := [0, 0]
	for i in results.size():
		hist.append({"game": i + 1, "winner": int(results[i]), "turns": 6 + (i * 3) % 7})
		sc[int(results[i])] += 1
	return {"best_of": best, "history": hist, "scores": sc, "names": names,
		"stage": "over" if over else "game", "mode": "steam", "game_no": results.size() + (0 if over else 1)}


func _label(text: String, at: Vector2) -> void:
	var l := Gilt.eyebrow(text, 13, Gilt.MUTED, 3.0)
	l.position = at
	root.add_child(l)


func _shot(over: bool, file: String) -> void:
	for c in root.get_children():
		c.queue_free()
	await process_frame
	var bg := UIStyle.table_background()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	for ci in LENGTHS.size():
		var best: int = LENGTHS[ci]
		var x0 := ci * COL_W
		var names: Array = ["Ana", "Ben"] if ci % 2 == 0 else ["Maximiliana Thornwood", "Bartholomew Ashgrave"]
		var res := _results(best, over)
		var view := _view(best, res, names, over)
		_label("BEST OF %d" % best, Vector2(x0 + 24, 14))
		# 1. The sidebar's series panel with the medallion (as GameSidebar.update_series builds it).
		var panel := GameUi.gilt_panel()
		panel.position = Vector2(x0 + (COL_W - SIDE_PANEL_W) / 2.0, 40)
		panel.custom_minimum_size = Vector2(SIDE_PANEL_W, 0)
		root.add_child(panel)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		panel.add_child(box)
		box.add_child(GameUi.gilt_header("Series"))
		var med := SeriesMedallion.new().setup(best, res.map(func(w): return 0 if int(w) == 0 else 1), -1 if over else res.size())
		med.clock = func() -> float: return 0.6
		med.colors = [SeriesResults.SEAT_COLORS[0], SeriesResults.SEAT_COLORS[1]]
		box.add_child(med)
		# 2. The in-game menu's compact scoreboard, fitted into SERIES_W as GameMenu._fit_scoreboard does.
		var holder := Control.new()
		holder.position = Vector2(x0 + (COL_W - GameMenu.SERIES_W) / 2.0, 340)
		holder.size = Vector2(GameMenu.SERIES_W, 60)
		root.add_child(holder)
		var frame := ColorRect.new()   # the menu's series width, faintly
		frame.color = Color(1, 1, 1, 0.05)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(frame)
		var sb := SeriesScoreboard.new()
		sb.compact = true
		sb.name_max = GameMenu.SERIES_NAME_MAX
		sb.clock = func() -> float: return 0.6
		holder.add_child(sb)
		sb.visible = true
		sb.show_model(SeriesResults.model(view, 0), "k%d" % ci)
		var k := minf(1.0, GameMenu.SERIES_W / maxf(1.0, sb.size.x))
		sb.scale = Vector2(k, k)
		sb.place()
		# 3. The full results card (hover card / spectator section) in a modal-style panel.
		var card_panel := GiltPanel.new(Vector4(12, 14, 12, 14), true)
		card_panel.position = Vector2(x0 + (COL_W - SeriesResults.W - 24.0) / 2.0, 430)
		root.add_child(card_panel)
		var card := SeriesResults.new().setup(SeriesResults.model(view, 0))
		card.clock = func() -> float: return 0.6
		card_panel.add_child(card)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_width() != 1600:
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(file))
	print("saved ", file)


func run() -> void:
	await process_frame
	await _shot(false, "series_lengths_in_progress.png")
	await _shot(true, "series_lengths_over.png")
	quit(0)
