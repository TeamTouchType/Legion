extends SceneTree
## Dev-only windowed evidence of three owner notes of 7 Dec 2026 (after the 0.8.10 local build). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_menus_c_shots.gd -- <absolute output dir>
## 1. The main menu card fan: the pointer arrives over the bottom of the right card. As the splay starts no
##    card lifts (the lift waits MenuCardFan.LIFT_DELAY); after it, the card under the pointer once the
##    cards have moved is the one lifted.
## 1b. The Play screen's banners at rest (REST_ALPHA 0.9, a brighter tint), and one hovered.
## 2. The category word under the name on cards of four kinds (32 face px, up from 27), its lines clear of it.
##    (The menu items' slower wash, GiltNavItem.WASH_GROW 0.45 s, is a timing change: no still shows it.)
## 3. The deck list's description editor open with new text, then a press off it: the text is saved.
## 5. Rules backs with their keywords in bold and colour.
## 4. Drafting: the chart button by Your draft, and the draft's composition shown over its cards.
## Uses its own deck, settings and statistics files (never the player's).

const DECKS := "user://fb1207c_shots_decks.json"
const PREFS := "user://fb1207c_shots_settings.cfg"
const SAVES := "user://fb1207c_shots_saves"
const STATS := "user://fb1207c_shots_stats.json"

var out_dir := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_menus_c"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync, which stalled the frames).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


## Waits until `ms` after `t0` (msec ticks), then saves the next drawn frame; prints the actual time.
func _grab_at(n: String, t0: int, ms: int, crop: Rect2i = Rect2i()) -> void:
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if crop.size != Vector2i.ZERO:
		img = img.get_region(crop)
		img.resize(crop.size.x * 2, crop.size.y * 2, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(n + ".png"))
	print("SHOT %s at %d ms" % [n, Time.get_ticks_msec() - t0])


func _shot(n: String) -> void:
	await _wait(0.5)
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e)


func _press(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e)
		await _frames(1)


func _clear_host() -> void:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	SeriesStore.DIR = SAVES
	PlayerStats.PATH = STATS
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	DeckStore.PATH = DECKS
	DeckStore.PREFS_PATH = PREFS
	MenuCardFan.showcase_seed = 7
	# ---- 1. the card fan.
	await _clear_host()
	mm = MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	_move(Vector2(1590, 990))
	await _wait(0.8)
	var fan := mm.find_child("CardFan", true, false) as MenuCardFan
	# The fan is driven with its own clock (update_pointer) so the real mouse over the window cannot move it,
	# and a frame capture's stall cannot skew the delay.
	fan.set_process(false)
	var right: MenuCardFan.FanCard = fan.holders[1]
	# The bottom of the right card: the splay swings it out from under this point.
	var p: Vector2 = right.get_global_transform() * Vector2(MenuCardFan.CARD.x * 0.3, MenuCardFan.CARD.y * 0.93)
	await _shot("01_fan_rest")
	print("  card under the pointer at rest: ", fan.card_at(p).name if fan.card_at(p) != null else "none")
	fan.update_pointer(p, 10.0)
	await _frames(2)
	await _grab_at("02_fan_splaying_none_lifted", Time.get_ticks_msec(), 0)
	print("  hovered as the splay starts: ", fan.hovered.name if fan.hovered != null else "none")
	await _wait(0.4)
	fan.update_pointer(p, 10.0 + MenuCardFan.LIFT_DELAY + 0.001)
	await _wait(0.4)
	await _grab_at("03_fan_after_delay_card_under_pointer_lifted", Time.get_ticks_msec(), 0)
	print("  hovered after LIFT_DELAY: ", fan.hovered.name if fan.hovered != null else "none")
	fan.set_splayed(false, true)
	await _wait(0.3)
	# ---- 1b. the Play banners at rest (owner, 7 Dec 2026: brighter at rest), then one hovered.
	mm.pick("@play")
	await _wait(0.9)
	await _shot("05_play_banners_rest")
	var b: GiltBanner = mm.banners.values()[0]
	b.set_hot(true)
	await _shot("06_play_banner_hovered")
	b.set_hot(false)
	await _wait(0.4)
	# ---- 2. the category word on cards of each kind (owner, 7 Dec 2026: a bit bigger).
	await _clear_host()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.05)
	bg.size = Vector2(1600, 1000)
	host.add_child(bg)
	var x := 30.0
	for nm in ["Chaos Witch", "Leah, Head Councillor of The Order", "Tactical Arrangements", "Yamata, Apophis of the Flame"]:
		var id := MenuCardFan.find_card(nm)
		if id < 0:
			print("  no card ", nm)
			continue
		var w := CardWidget.new()
		w.auto_hover = false
		w.flip_on_hover = false
		host.add_child(w)
		w.setup(MatchView.def_view(id), "hand")
		w.position = Vector2(x, 60)
		w.size = Vector2(360, 509)
		x += 390.0
	await _shot("10_category_word_cards")
	await _grab_at("11z_category_word_zoom", Time.get_ticks_msec(), 0, Rect2i(30, 470, 1530, 60))
	# The Arcane rune's blue number, no outline (owner, 7 Dec 2026).
	await _grab_at("12z_arcane_cost_no_outline", Time.get_ticks_msec(), 0, Rect2i(420, 60, 160, 160))
	# ---- 3. the deck list's description: a press off the editor saves it.
	await _clear_host()
	var f := FileAccess.open(DECKS, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	DeckStore.save_deck("Moving Ocean", CardDB.all().slice(0, 30).map(func(d): return int(d["id"])),
		"Tempo: bounce, freeze, Spirit finish.")
	var s := DeckListScreen.new()
	host.add_child(s)
	await _frames(4)
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Moving Ocean")[0])
	await _wait(0.5)
	var ed := s.panel.description_edit()
	ed.begin_edit()
	s.panel.description_box().text = "Tempo: bounce, freeze, then a Spirit to finish. Hold Tsunami for the swing turn."
	await _shot("20_deck_description_editing")
	await _press(Vector2(700, 940))
	await _shot("21_deck_description_saved_after_click_off")
	print("  editing after click off: ", ed.is_editing(), "  saved: ", DeckStore.description_of("Moving Ocean"))
	# ---- 5. rules backs: status names, categories, AP costs and races in bold and colour (owner, 7 Dec 2026).
	await _clear_host()
	var bg2 := ColorRect.new()
	bg2.color = Color(0.07, 0.06, 0.05)
	bg2.size = Vector2(1600, 1000)
	host.add_child(bg2)
	var x2 := 30.0
	for nm in ["Trigonam", "Leah, Head Councillor of The Order", "Street Venom", "The Sweeper"]:
		var id2 := MenuCardFan.find_card(nm)
		if id2 < 0:
			print("  no card ", nm)
			continue
		var cw := CardWidget.new()
		cw.auto_hover = false
		host.add_child(cw)
		cw.setup(MatchView.def_view(id2), "hand")
		cw.position = Vector2(x2, 60)
		cw.size = Vector2(360, 509)
		cw._set_flip_t(1.0)
		x2 += 390.0
	await _shot("40_rules_back_keywords")
	await _grab_at("41z_rules_back_keywords_zoom", Time.get_ticks_msec(), 0, Rect2i(30, 60, 750, 509))
	# ---- 4. drafting: the chart button by Your draft shows the composition over the drafted cards.
	await _clear_host()
	var lh := LocalHost.new()
	root.add_child(lh)
	lh.start({"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["Ann", "Bea"], "mode": "local"})
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	host.add_child(gs)
	await gs.attach(lh.seats[0])
	await _frames(4)
	for i in 6:
		lh.handle(0, {"t": "draft_pick", "index": 0})
	gs.overlays.refresh()
	await _shot("30_draft_chart_button")
	var cb := gs.overlays.overlay_box.find_child("DraftChartsButton", true, false) as BaseButton
	cb.button_pressed = true
	await _shot("31_draft_composition_shown")
	gs.queue_free()
	lh.queue_free()
	for path in [DECKS, PREFS, STATS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
