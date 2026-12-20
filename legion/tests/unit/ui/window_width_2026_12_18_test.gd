extends GdUnitTestSuite
## Owner feedback of 18 Dec 2026, #17: "we should make sure the campaign map and all other screens fill the width
## correctly". Every full-page screen at the canvas sizes of 1600 x 1000, 1920 x 1080, 2560 x 1080 and 3440 x 1440
## (stretch canvas_items / expand): its top bar and its background reach both edges of the window, and the series pages
## (draft, rewards, rest site) follow a window that changes shape while they are open.

const CANVASES := [Vector2(1600, 1000), Vector2(1778, 1000), Vector2(2370, 1000), Vector2(2389, 1000)]

var host: LocalHost


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_window_width"
	PlayerProgress.persist = false
	CampaignRun.delete_save()
	CardDB.ensure_loaded()


func after_test() -> void:
	CampaignRun.delete_save()


func _run(code: String = "WIDTH218") -> CampaignRun:
	var r := CampaignRun.create(code)
	r.state = "map"
	r.deck = [1, 2, 3, 4, 5]
	r.upgrades = [[], [], [], [], []]
	r.gold = 300
	return r


## [name, what builds the screen, the nodes of it that must reach both edges].
func _screens() -> Array:
	var won := _run()
	won.state = "won"
	return [
		["decks", func(): return DeckListScreen.new(), []],
		["cards", func(): return CardListScreen.new(), []],
		["deck builder", func(): return DeckBuilder.new(), []],
		["gem shop", func(): return GemShopScreen.new(), []],
		["history", func(): return HistoryScreen.new(), []],
		["customise card", func(): return CustomiseCardScreen.new(38), []],
		["post-game gems", func(): return _post_game(), ["Backdrop", "BackdropGrade"]],
		["map", func(): return CampaignMapScreen.new(_run()), ["Backdrop", "Stage", "CandleGrade", "MapTopBar"]],
		["event", func(): return CampaignEventScreen.reward_unlocked(200), ["Table", "Dim"]],
		["run over", func(): return CampaignEventScreen.run_over(won), ["Table", "Dim"]],
		["intro", func(): return CampaignIntroScreen.new({"kind": "elite", "name": "Test", "line": "A line."}),
			["Dark", "Embers", "Vignette"]],
	]


func _post_game() -> PostGameScreen:
	var p := PostGameScreen.new()
	p.setup({"won": true, "gems": 0, "kicker": "", "left": "You", "score": "vs", "right": "Bot"})
	return p


func _assert_spans(c: Control, w: float, why: String) -> void:
	var r := c.get_global_rect()
	assert_bool(r.position.x <= 1.0 and r.end.x >= w - 1.0).override_failure_message("%s: %s %s" % [why, c.name, r]).is_true()


func test_every_screen_fills_the_window_at_every_shape() -> void:
	for s in _screens():
		for sz in CANVASES:
			var c: Control = (s[1] as Callable).call()
			c.set_anchors_preset(Control.PRESET_TOP_LEFT)
			var holder: Control = auto_free(Control.new())
			holder.size = sz
			add_child(holder)
			holder.add_child(c)
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			await await_idle_frame()
			var why := "%s at %s" % [s[0], sz]
			for b in c.find_children("*", "GiltTopBar", true, false) + c.find_children("*", "GiltBackdrop", true, false):
				if (b as Control).is_visible_in_tree():
					_assert_spans(b, sz.x, why)
			for n in s[2]:
				var at := c.find_child(String(n), true, false) as Control
				assert_object(at).override_failure_message("%s has no %s" % [why, n]).is_not_null()
				if at != null:
					_assert_spans(at, sz.x, why)
			holder.queue_free()
			await await_idle_frame()


# ---------------------------------------------------------------- the series pages

func _game(cfg: Dictionary, won: bool = false) -> GameScreen:
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start(cfg)
	if won:
		host.handle(1, {"t": "concede"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	gs.set_anchors_preset(Control.PRESET_TOP_LEFT)
	gs.size = Vector2(1600, 1000)
	await gs.attach(host.seats[0])
	for i in 3:
		await await_idle_frame()
	return gs


## The right end of the stage's right panel (340 px wide, 48 px from the edge).
func _right_panel_end(gs: GameScreen) -> float:
	var out := 0.0
	for c in gs.overlays.overlay_box.get_children():
		if c is Control and (c as Control).visible and absf((c as Control).size.x - 340.0) < 1.0:
			out = maxf(out, (c as Control).get_global_rect().end.x)
	return out


func test_the_draft_follows_a_window_that_changes_shape() -> void:
	var gs := await _game(CampaignRun.create("WIDEDRFT").series_config("draft"))
	for sz in CANVASES + [CANVASES[0]]:
		gs.size = sz
		for i in 3:
			await await_idle_frame()
		assert_float(_right_panel_end(gs)).override_failure_message(str(sz)).is_equal_approx(sz.x - 48.0, 1.5)


func test_the_rewards_follow_a_window_that_changes_shape() -> void:
	var run := _run("WIDERWRD")
	var id: int = run.reachable()[0]
	run.enter(id)
	var gs := await _game(run.series_config("combat", id), true)
	for sz in CANVASES + [CANVASES[0]]:
		gs.size = sz
		for i in 3:
			await await_idle_frame()
		assert_float(_right_panel_end(gs)).override_failure_message(str(sz)).is_equal_approx(sz.x - 48.0, 1.5)


func test_the_rest_sites_scene_follows_a_window_that_changes_shape() -> void:
	var run := _run("WIDEREST")
	var id := -1
	for r in run.map["rooms"]:
		if String(r["kind"]) == "rest":
			id = int(r["id"])
			break
	assert_int(id).is_not_equal(-1)
	run.current = id
	run.hp = 30
	var gs := await _game(run.series_config("rest", id))
	for sz in CANVASES + [CANVASES[0]]:
		gs.size = sz
		for i in 3:
			await await_idle_frame()
		var rest := gs.overlays.overlay_box.find_child("RestSite", true, false) as Control
		assert_object(rest).is_not_null()
		_assert_spans(rest.get_node("Backdrop"), sz.x, "rest at %s" % sz)


func test_a_resize_keeps_the_open_reward_and_its_offer() -> void:
	var run := _run("WIDEKEEP")
	var id: int = run.reachable()[0]
	run.enter(id)
	var gs := await _game(run.series_config("combat", id), true)
	gs.overlays.rewards.mode = "draft"
	gs.overlays.refresh()
	host.handle(0, {"t": "reward_type", "category": "spell"})
	await await_idle_frame()
	var offer: Array = (host.series.rewards[0]["offer"] as Array).duplicate()
	assert_array(offer).is_not_empty()
	gs.size = CANVASES[3]
	for i in 3:
		await await_idle_frame()
	assert_str(gs.overlays.rewards.mode).is_equal("draft")
	assert_array(host.series.rewards[0]["offer"]).is_equal(offer)


## The menu pages (Play, Online, Campaign ...): the title and the page's content frame stay centred however wide the
## window is, and follow a resize.
func test_a_menu_page_centres_its_title_and_content_at_every_width() -> void:
	var holder: Control = auto_free(Control.new())
	holder.size = CANVASES[0]
	add_child(holder)
	var page := MenuPage.new("Play")
	holder.add_child(page)
	for cv in CANVASES:
		holder.size = cv
		for i in 3:
			await await_idle_frame()
		var mid: float = cv.x / 2.0
		assert_float(page.content.get_global_rect().get_center().x).is_equal_approx(mid, 1.0)
		assert_float((page.get_node("Header") as Control).get_global_rect().get_center().x).is_equal_approx(mid, 1.0)
		assert_float(page.content.size.x).is_equal(MenuPage.FRAME_W)
		_assert_spans(page.get_node("Backdrop") as Control, cv.x, "menu page")


func test_the_front_pages_card_fan_moves_over_in_a_wide_window() -> void:
	var holder: Control = auto_free(Control.new())
	holder.size = CANVASES[0]
	add_child(holder)
	var mm := MainMenu.new(SessionOptions.new())
	holder.add_child(mm)
	await await_idle_frame()
	var x0 := mm.card_fan.global_position.x
	assert_float(x0).is_equal(0.0)
	holder.size = CANVASES[2]
	for i in 3:
		await await_idle_frame()
	assert_float(mm.card_fan.global_position.x).is_equal_approx((CANVASES[2].x - CANVASES[0].x) / 2.0, 1.0)
