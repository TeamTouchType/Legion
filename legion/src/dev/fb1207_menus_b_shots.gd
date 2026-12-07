extends SceneTree
## Dev-only windowed evidence of the menus after the owner's second list of 7 Dec 2026
## (design/ui-feedback-2026-12-07b.md: B9-B14). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_menus_b_shots.gd -- <absolute output dir> [only] [nosteam]
## Writes 1600x1000 PNGs (and zoomed crops): the Play banners at rest and unfurled (B9), the Gilt line
## button at rest and hovered on the main menu and in a confirm dialog (B10), the enlarged hit areas
## outlined over the top bars and the cog / back crumb / tab lit by a pointer in their new margin (B11), the
## identity foot (B12), a main menu item's wash growing (B13), and the cursor's press tilt frames composited
## on the menu (B14: the hardware cursor is not in a frame capture). Uses its own saves and statistics.

const SAVES := "user://fb1207_menus_b_shots_saves"
const STATS := "user://fb1207_menus_b_shots_stats.json"

var out_dir := ""
var only := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_menus_b"
	only = args[1] if args.size() > 1 and args[1] != "all" else ""
	if not ("nosteam" in args):
		SteamBridge.init()
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _want(n: String) -> bool:
	return only == "" or n.begins_with(only)


## The frame as it is now (no settling wait).
func _grab(n: String) -> void:
	await RenderingServer.frame_post_draw
	if _want(n):
		root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
		print("SHOT ", n)


func _shot(n: String) -> void:
	await _wait(0.5)
	await _frames(3)
	await _grab(n)


func _crop(n: String, rect: Rect2i, zoom: int = 2) -> void:
	await RenderingServer.frame_post_draw
	if not _want(n):
		return
	var img := root.get_texture().get_image().get_region(rect)
	img.resize(rect.size.x * zoom, rect.size.y * zoom, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e)
	await _frames(2)


func _hover(c: Control) -> void:
	await _move(c.get_global_rect().get_center())


func _unhover() -> void:
	await _move(Vector2(1590, 990))


func _clear_host() -> void:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)


func _menu() -> void:
	await _clear_host()
	mm = MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	await _frames(4)


func _clear_saves() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(fn))


func _save_series() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Fergus", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	s.scores = [2, 1]
	s.game_no = 3
	SeriesStore.save(s)


## Dashed outlines of the drawn rect (gold) and the hit rect (cyan) of `cs` over the screen (evidence only).
class HitOverlay extends Control:
	var items: Array = []

	func _init(p_items: Array) -> void:
		items = p_items
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 100

	func _draw() -> void:
		for c in items:
			var ctl := c as Control
			var m: Vector2 = ctl.get("hit_margin")
			var r := ctl.get_global_rect()
			_dash(r, Color(1, 0.8, 0.3, 0.9))
			_dash(r.grow_individual(m.x, m.y, m.x, m.y), Color(0.3, 0.9, 1.0, 0.95))

	func _dash(r: Rect2, col: Color) -> void:
		for e in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
				[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			draw_dashed_line(e[0], e[1], col, 1.0, 4.0)


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	SeriesStore.DIR = SAVES
	PlayerStats.PATH = STATS
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	SteamBridge.fake_friends = load("res://src/dev/menus_feedback_shots.gd").design_friends()
	_clear_saves()
	_save_series()
	# ---- main menu: rest, B12 foot, B10 line button, B13 item wash.
	await _menu()
	await _unhover()
	await _shot("01_main_menu")
	await _crop("01z_identity_foot", Rect2i(100, 920, 560, 70))
	await _crop("02z_line_button_rest", Rect2i(100, 390, 460, 110))
	await _hover(mm.continue_button)
	await _wait(0.45)
	await _shot("02_main_menu_line_button_hover")
	await _crop("02z_line_button_hover", Rect2i(100, 390, 460, 110))
	await _unhover()
	await _wait(0.4)
	var item: MenuItem = mm.menu_items()[1]
	var ir := Rect2i(item.get_global_rect().grow(8))
	await _move(item.get_global_rect().get_center())
	await _wait(0.5)
	# The sweep is 0.3 s, shorter than a few frames of a busy machine: held at points of its ease instead.
	# Shares of the sweep's time: 0.15 (45 ms), 0.4 (120 ms), 0.7 (210 ms); the wash width is the cubic ease.
	var stages := [[0.15, "03az_menu_item_wash_045ms"], [0.4, "03bz_menu_item_wash_120ms"], [0.7, "03cz_menu_item_wash_210ms"]]
	for st in stages:
		if item._wash_tw != null and item._wash_tw.is_valid():
			item._wash_tw.kill()
		item._wash_k = 1.0 - pow(1.0 - float(st[0]), 3.0)
		item.queue_redraw()
		await _frames(2)
		await _crop(String(st[1]), ir)
	item._wash_k = 1.0
	item.queue_redraw()
	await _frames(2)
	await _grab("03d_menu_item_wash_full")
	await _crop("03dz_menu_item_wash_full", ir)
	await _unhover()
	await _wait(0.5)
	# ---- B11 on the main menu bar: the cog's hit area outlined, then lit from its margin.
	var ov := HitOverlay.new([mm.cog])
	host.add_child(ov)
	await _shot("04_main_menu_cog_hit_area")
	await _crop("04z_cog_hit_area", Rect2i(1380, 0, 220, 90), 3)
	ov.queue_free()
	await _move(mm.cog.get_global_rect().position + Vector2(-10, -14))
	await _shot("05_main_menu_cog_lit_from_margin")
	await _crop("05z_cog_lit_from_margin", Rect2i(1380, 0, 220, 90), 3)
	await _unhover()
	# ---- B14: the press tilt frames composited on the menu at the pointer (the OS draws the real cursor).
	await _wait(0.3)
	await _cursor_sheet()
	# ---- B9 the Play banners.
	mm.pick("@play")
	await _wait(0.9)
	await _unhover()
	await _shot("10_play_rest")
	var b: GiltBanner = mm.banners["bot"]
	var br := Rect2i(b.get_global_rect().grow_individual(30, 20, 30, 50))
	await _crop("10z_play_banner_rest", br, 1)
	await _hover(b)
	await _wait(0.12)
	await _crop("11az_play_banner_unfurling", br, 1)
	await _wait(0.5)
	await _shot("11_play_banner_hover")
	await _crop("11z_play_banner_hover", br, 1)
	await _unhover()
	await _wait(0.5)
	await _hover(mm.banners["online"])
	await _wait(0.5)
	await _shot("12_play_online_banner_hover")
	await _unhover()
	# B11 the page crumb and cog outlined.
	ov = HitOverlay.new([mm.page_view.crumb, mm.page_view.cog])
	host.add_child(ov)
	await _shot("13_play_crumb_and_cog_hit_areas")
	await _crop("13z_play_crumb_hit_area", Rect2i(30, 80, 300, 80), 3)
	ov.queue_free()
	await _move(mm.page_view.crumb.get_global_rect().position + Vector2(-12, -8))
	await _shot("14_play_crumb_lit_from_margin")
	await _crop("14z_play_crumb_lit_from_margin", Rect2i(30, 80, 300, 80), 3)
	await _unhover()
	mm.pick("@online")
	await _wait(0.9)
	await _hover(mm.banners["host"])
	await _wait(0.5)
	await _shot("15_online_host_banner_hover")
	await _unhover()
	# ---- B11 the collection bar: back crumb, tabs, cog.
	await _clear_host()
	var dl := DeckListScreen.new()
	host.add_child(dl)
	await _frames(6)
	var bar := dl.header
	ov = HitOverlay.new([bar.back_button, bar.tabs[0], bar.tabs[1], bar.cog])
	host.add_child(ov)
	await _shot("20_decks_bar_hit_areas")
	await _crop("20z_decks_bar_left_hit_areas", Rect2i(0, 0, 400, 90), 3)
	await _crop("20z_decks_bar_tabs_hit_areas", Rect2i(600, 0, 400, 90), 3)
	await _crop("20z_decks_bar_cog_hit_areas", Rect2i(1300, 0, 300, 90), 3)
	ov.queue_free()
	await _move(Vector2(bar.back_button.global_position.x + 30, 4))
	await _shot("21_decks_back_lit_from_bar_top")
	await _crop("21z_decks_back_lit_from_bar_top", Rect2i(0, 0, 400, 90), 3)
	await _move(bar.tabs[0].get_global_rect().position + Vector2(-14, -12))
	await _shot("22_decks_cards_tab_lit_from_margin")
	await _crop("22z_decks_cards_tab_lit_from_margin", Rect2i(600, 0, 400, 90), 3)
	await _unhover()
	# ---- B10 a confirm dialog's line button (another screen using it).
	await _clear_host()
	var d := ConfirmDialog.open(host, "Leave series?", "Leave this series?", "Leave and continue", func(): pass, "Stay", "Leave series", "primary")
	await _wait(0.4)
	await _shot("30_confirm_line_button_rest")
	var lb: Control = d.button_for("Leave and continue")
	if lb != null:
		var lr := Rect2i(lb.get_global_rect().grow(16))
		await _crop("30z_confirm_line_button_rest", lr)
		await _hover(lb)
		await _wait(0.45)
		await _shot("31_confirm_line_button_hover")
		await _crop("31z_confirm_line_button_hover", lr)
	await _unhover()
	SteamBridge.fake_friends = []
	print("DONE")
	quit()


## B14 evidence: the tilt's frames for the arrow and the gauntlet at the 28 px and 56 px bakes, drawn on
## the current frame with their hotspot on a marked click point (red dot), upright to fully pressed.
func _cursor_sheet() -> void:
	await RenderingServer.frame_post_draw
	if not _want("06_cursor_press_tilt"):
		return
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(790, 520, 790, 290), Color(0.07, 0.06, 0.05))
	var y := 560
	for n in [28, 56]:
		var x := 820
		for key in [&"normal", &"pointer"]:
			for step in [0, 2, 4, CursorSkin.PRESS_STEPS]:
				var tex: Texture2D
				var hot: Vector2i
				if step == 0:
					tex = CursorSkin.texture(key, n)
					hot = CursorSkin.hotspot_px(CursorSkin.hotspot_units(key), n)
				else:
					var f := CursorSkin.tilted(key, n, step)
					tex = f["tex"]
					hot = f["hot"]
				var ci := tex.get_image()
				ci.decompress()
				ci.convert(Image.FORMAT_RGBA8)
				var at := Vector2i(x, y)
				img.blend_rect(ci, Rect2i(Vector2i.ZERO, ci.get_size()), at - hot)
				img.fill_rect(Rect2i(at - Vector2i(1, 1), Vector2i(2, 2)), Color(1, 0.2, 0.2))
				x += n + 40
			x += 30
		y += 120
	img.save_png(out_dir.path_join("06_cursor_press_tilt.png"))
	img.get_region(Rect2i(780, 520, 820, 300)).save_png(out_dir.path_join("06z_cursor_press_tilt.png"))
	print("SHOT 06_cursor_press_tilt")
