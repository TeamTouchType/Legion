extends SceneTree
## Dev-only windowed evidence of the campaign feedback of 18 Dec 2026 through the real Main scene. Two modes:
##   audit: every full-page screen at the shapes of 1600 x 1000, 1920 x 1080, 2560 x 1080 and 3440 x 1440 (#17), as
##          width_<screen>_<shape>.png. CHECK lines compare the screens' top bars with the window's width.
##   flow:  the map from the draft and back (#3, #4), the icons (#5, #13), the map from a fight's rewards with the
##          present on the unburnt room (#11, #12), the burn and the check after them, and the legend (#16).
## Run NOT headless, through the focus-safe wrapper:
##   godot --path legion -s res://src/dev/campaign_1218_shots.gd -- <absolute output dir> <audit|flow>
## A shape too big for the display is shown in a smaller window of the same shape: the canvas (canvas_items / expand)
## has the same size either way, so the layout is the same. Development save folders only.

const SAVES := "user://campaign_1218_shots_saves"
const PROFILE := "user://campaign_1218_shots_%s_profile.cfg"
const SUFFIX := "_2026_12_18.png"
const SHAPES := [Vector2i(1600, 1000), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(3440, 1440)]
## The widest window opened (it fits a laptop's display).
const MAX_W := 1500.0

var out_dir := ""
var mode := "flow"
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://campaign_1218"
	mode = args[1] if args.size() > 1 else "flow"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SAVES + "_" + mode   # the two modes may run side by side
	PlayerProfile.path_override = PROFILE % mode
	PlayerProfile.reset_cache()
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	RunHistory.PATH = "user://dev_run_history_shots_1218_%s.json" % mode
	PlayerProgress.persist = false
	create_timer(420.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _until(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## Gives the window the shape of `sh` (at most MAX_W wide) and waits for the layout.
func _shape(sh: Vector2i) -> void:
	var k := minf(1.0, MAX_W / float(sh.x))
	var px := Vector2i((Vector2(sh) * k).round())
	DisplayServer.window_set_size(px)
	root.size = px
	await _frames(8)


func _shot(file: String) -> Image:
	await _frames(3)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file + SUFFIX))
	printerr("SHOT ", file, " ", img.get_size(), " canvas ", root.get_visible_rect().size)
	return img


## Saves the canvas region `r` of shot `img`, `k` times larger.
func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var s := float(img.get_width()) / root.get_visible_rect().size.x
	var rr := Rect2i(Rect2(r.position * s, r.size * s)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var sub := img.get_region(rr)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file + SUFFIX))
	printerr("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	printerr("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _move_mouse(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev, true)


func _click(c: Control) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = c.get_global_rect().get_center()
		ev.global_position = ev.position
		root.push_input(ev, true)
		await _frames(2)


func run() -> void:
	Sfx._muted = true
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _shape(SHAPES[0])
	if main.has_method("_show_menu"):
		main._show_menu()
	await _wait(0.5)
	if mode == "audit":
		await _audit()
	else:
		await _flow()
	main.campaign = null
	CampaignRun.delete_save()
	var bad := checks.filter(func(c): return not c[1]).size()
	printerr("CAMPAIGN 1218 DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


# ---------------------------------------------------------------- the width audit (#17)

## Shoots the screen now showing at every shape, with a CHECK that each visible top bar spans the window.
func _widths(n: String) -> void:
	for sh in SHAPES:
		await _shape(sh)
		await _wait(0.35)
		await _shot("width_%s_%dx%d" % [n, sh.x, sh.y])
		var w := root.get_visible_rect().size.x
		for b in root.find_children("*", "GiltTopBar", true, false):
			if (b as Control).is_visible_in_tree():
				var r := (b as Control).get_global_rect()
				_check("%s %dx%d bar spans" % [n, sh.x, sh.y], absf(r.position.x) < 1.5 and absf(r.end.x - w) < 1.5, r)
	await _shape(SHAPES[0])


func _sample_run(code: String, gold: int = 300) -> CampaignRun:
	var r := CampaignRun.create(code)
	r.state = "map"
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.upgrades = [[], [], [], [], [], [], [], []]
	r.gold = gold
	return r


## A page of its own over a cleared Main.
func _page(c: Control) -> void:
	main.campaign = null
	main._clear_screens()
	await _frames(3)
	main.add_child(c)
	await _wait(0.8)


func _audit() -> void:
	await _widths("main_menu")
	(main.menu as MainMenu).open_page("play")
	await _wait(0.5)
	await _widths("play_page")
	(main.menu as MainMenu).open_page("campaign")
	await _wait(0.5)
	await _widths("campaign_page")
	main._show_decks()
	await _wait(0.8)
	await _widths("decks")
	main._open_deck_builder()
	await _wait(0.8)
	await _widths("deck_builder")
	main._show_card_list()
	await _wait(1.0)
	await _widths("card_list")
	CustomiseCardScreen.open(main.menu, 38)
	await _wait(1.0)
	await _widths("customise_card")
	main._show_gem_shop()
	await _wait(1.0)
	await _widths("gem_shop")
	main._show_history()
	await _wait(0.8)
	await _widths("history")
	var won := _sample_run("WIDEAAAA")
	won.state = "won"
	var ev := CampaignEventScreen.reward_unlocked(200)
	await _page(ev)
	await _widths("event")
	ev.queue_free()
	var over := CampaignEventScreen.run_over(won)
	await _page(over)
	await _widths("run_over")
	over.queue_free()
	var intro := CampaignIntroScreen.new(CampaignIntro.pick(CampaignIntro.load_data(), "elite", "t07-e1", 7,
		"Witches of the Shifting Hue"))
	await _page(intro)
	intro.set_process(false)
	intro.advance(CampaignIntroScreen.wait_at(intro.line.get_total_character_count()) + 5.0)
	await _widths("intro")
	intro.queue_free()
	var pg := PostGameScreen.open(main, {"won": true, "gems": 0, "kicker": "FLOOR 7 OF 12", "left": "You", "score": "vs",
		"right": "The Cartographer"})
	await _wait(2.5)
	await _widths("post_game")
	pg.queue_free()
	await _frames(3)
	# The campaign: the map, the draft, the map from it.
	main._new_campaign("WOODMAP1")
	await _until(func(): return main.menu is CampaignMapScreen and not main._fader.busy, 6.0)
	await _wait(0.5)
	await _widths("map")
	(main.menu as CampaignMapScreen)._on_draft_pressed()
	await _until(func(): return main.screen != null and not main._fader.busy, 6.0)
	await _wait(2.0)
	await _widths("draft")
	(main.screen.find_child("ViewMapTool", true, false) as BaseButton).pressed.emit()
	await _wait(0.5)
	await _widths("map_from_draft")
	_peek().peek_closed.emit()
	await _frames(3)
	await _fight_rewards("PENNANT2", func(): await _widths("field"))
	await _widths("rewards")
	(main.screen.find_child("ViewMapTool", true, false) as BaseButton).pressed.emit()
	await _wait(0.5)
	await _widths("map_from_rewards")
	_peek().peek_closed.emit()
	await _frames(3)
	# A rest site.
	var rr := _sample_run("RESTSITE")
	var rest := -1
	for room in rr.map["rooms"]:
		if String(room["kind"]) == "rest":
			rest = int(room["id"])
			break
	main.campaign = rr
	rr.current = rest
	rr.hp = 30
	main._clear_screens()
	main._campaign_room(rr, rest, "rest")
	await _wait(2.0)
	await _widths("rest")


## Plays run `code`'s first fight to its won rewards through Main (`in_game` is called on the field).
func _fight_rewards(code: String, in_game: Callable = Callable()) -> CampaignRun:
	var r := _sample_run(code)
	main._show_campaign_map(r)
	await _wait(0.5)
	main._enter_room(r, r.reachable()[0])
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME \
		and not main._fader.busy, 8.0)
	await _wait(2.0)
	if in_game.is_valid():
		await in_game.call()
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS and main.screen.overlays.overlay.visible, 12.0)
	await _wait(2.0)
	return r


# ---------------------------------------------------------------- the flow

func _peek() -> CampaignMapScreen:
	return main.find_child("CampaignMapPeek", false, false) as CampaignMapScreen


func _open_peek() -> CampaignMapScreen:
	await _click(main.screen.overlays.overlay.tools.find_child("ViewMapTool", false, false))
	await _wait(0.4)
	_move_mouse(Vector2(800, 990))
	await _wait(0.3)
	return _peek()


## The centres of the page's map, deck, book and menu buttons.
func _page_icons() -> Array:
	var tools: Control = main.screen.overlays.overlay.tools
	var out := ["ViewMapTool", "ViewDeckTool", "AppendixTool"].map(func(n):
		return (tools.find_child(n, false, false) as Control).get_global_rect().get_center())
	return out + [(main.screen.overlays.overlay.cog as Control).get_global_rect().get_center()]


## The centres of the map's draft (or present), deck, book and menu buttons.
func _map_icons(m: CampaignMapScreen) -> Array:
	return ["RewardsButton", "DeckButton", "AppendixButton", "MenuButton"].map(func(n):
		return (m.find_child(n, true, false) as Control).get_global_rect().get_center())


## The canvas rect round room `id`'s card on map `m`.
func _card_rect(m: CampaignMapScreen, id: int) -> Rect2:
	return (m.rooms[id] as Control).get_global_rect().grow_individual(50, 60, 60, 24)


const ICON_ROW := Rect2(1180, 0, 420, 72)


func _flow() -> void:
	main._new_campaign("WOODMAP1")
	await _until(func(): return main.menu is CampaignMapScreen and not main._fader.busy, 6.0)
	_move_mouse(Vector2(800, 990))
	await _wait(0.6)
	var map: CampaignMapScreen = main.menu
	var img := await _shot("campaign_legend")
	_zoom(img, Rect2(0, 700, 420, 300), 2.5, "campaign_legend_zoom")
	await _click(map.draft_node)
	await _until(func(): return main.screen != null and not main._fader.busy, 6.0)
	await _wait(2.0)
	# #4: the deck button before any pick, then with two cards drafted.
	var deck_btn: Control = main.screen.overlays.overlay.tools.find_child("ViewDeckTool", false, false)
	await _click(deck_btn)
	await _wait(0.6)
	await _shot("campaign_draft_deck_empty")
	main.screen.overlays.pile_box.close()
	await _wait(0.4)
	for i in 2:
		main.local_host.handle(0, {"t": "draft_pick", "index": 0})
		await _wait(0.9)
	_move_mouse(Vector2(800, 990))
	await _wait(0.8)
	img = await _shot("campaign_topbar_draft")
	_zoom(img, ICON_ROW, 3.0, "campaign_topbar_draft_icons_zoom")
	var page := _page_icons()
	deck_btn = main.screen.overlays.overlay.tools.find_child("ViewDeckTool", false, false)
	await _click(deck_btn)
	await _wait(0.9)
	await _shot("campaign_draft_deck")
	main.screen.overlays.pile_box.close()
	await _wait(0.4)
	map = await _open_peek()
	img = await _shot("campaign_topbar_map_from_draft")
	_zoom(img, ICON_ROW, 3.0, "campaign_topbar_map_from_draft_icons_zoom")
	_check("#4 the icons hold still between the draft and its map", page == _map_icons(map), [page, _map_icons(map)])
	# #3: a real click on the Draft card.
	var host = main.local_host
	_zoom(img, map.draft_node.get_global_rect().grow(50.0), 3.0, "campaign_draft_card_zoom")
	await _click(map.draft_node)
	await _wait(0.3)
	_check("#3 the Draft card returns to the draft", _peek() == null and main.screen.visible and main.local_host == host \
		and (host.series.draft[0]["picked"] as Array).size() == 2)
	# #11 / #12: a won fight's rewards, the map from them.
	var r := await _fight_rewards("PENNANT2")
	var id: int = r.current
	_move_mouse(Vector2(800, 990))
	img = await _shot("campaign_topbar_rewards")
	_zoom(img, ICON_ROW, 3.0, "campaign_topbar_rewards_icons_zoom")
	page = _page_icons()
	map = await _open_peek()
	img = await _shot("campaign_map_present_icon")
	_zoom(img, ICON_ROW, 3.0, "campaign_topbar_map_from_rewards_icons_zoom")
	_zoom(img, _card_rect(map, id), 3.0, "campaign_map_present_icon_zoom")
	_check("#4 the icons hold still between the rewards and their map", page == _map_icons(map), [page, _map_icons(map)])
	_check("#12 unburnt, with the present", (map.rooms[id] as CampaignMapScreen.MapRoom).frame.mark == "gift" \
		and not (map.rooms[id] as CampaignMapScreen.MapRoom).visited)
	await _click(map.rooms[id])
	await _wait(0.3)
	_check("#11 the card returns to the rewards", _peek() == null and main.screen.visible)
	# The rewards done: the burn, then the check.
	main.local_host.handle(0, {"t": "leave_room"})
	await _until(func(): return main.menu is CampaignMapScreen, 6.0)
	map = main.menu
	var node: CampaignMapScreen.MapRoom = map.rooms[id]
	await _until(func(): return not main._fader.busy or node.visited, 3.0)
	img = await _shot("campaign_map_after_rewards_opening")
	_zoom(img, _card_rect(map, id), 3.0, "campaign_map_after_rewards_opening_zoom")
	var mat := (node.card as CanvasItem).material as ShaderMaterial
	await _until(func(): return float(mat.get_shader_parameter("burn") if mat.get_shader_parameter("burn") != null else 0.0) > 0.45, 4.0)
	img = await _shot("campaign_map_after_rewards_burning")
	_zoom(img, _card_rect(map, id), 3.0, "campaign_map_after_rewards_burning_zoom")
	await _until(func(): return node.visited, 6.0)
	await _wait(1.2)
	img = await _shot("campaign_map_after_rewards_check")
	_zoom(img, _card_rect(map, id), 3.0, "campaign_map_after_rewards_check_zoom")
	_check("#12 burnt, with the check", node.frame.mark == "check" and float(mat.get_shader_parameter("char_amt")) == 1.0)
