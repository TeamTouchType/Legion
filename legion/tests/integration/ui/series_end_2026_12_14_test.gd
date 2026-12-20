extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026, group E (design/owner-feedback-2026-12-14.md):
## - #17 "The close button on the post series modal over the field does not work, no cursor pointer and modal doesn't
##   close": driven through the real end of a bot series (SessionLauncher.start_bot, the BotPlayer, the post-game gem
##   screen claimed) and clicked through the viewport, not by emitting `pressed`.
## - #18 the result's buttons: Save deck and Main menu side by side, the same look and width, Try again (the primary)
##   alone under them; Try again goes back to the lobby the series came from.
## - #19 every ringed icon button is a true circle (the post-game gem screen's menu button too).

## The waits of these flows (fades, presentations, timers) run this many times faster than in play; they all still run.
const SPEED := 4.0

const DIR := "user://test_saves_series_end_1214"
const PROFILE := "user://test_series_end_1214.cfg"

var _root: Control
var _launcher: SessionLauncher
var _calm := false


func before_test() -> void:
	Engine.time_scale = SPEED
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	_calm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	GameOpening.coin_shown.clear()


func after_test() -> void:
	Engine.time_scale = 1.0
	CardInspector.close_all()
	if _launcher != null:
		_launcher.clear()
	_launcher = null
	if is_instance_valid(_root):
		_root.free()
	UIStyle.reduce_motion = _calm
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


## The real way into a bot series (Main._start_bot -> SessionLauncher.start_bot: the LocalHost, the BotPlayer on seat 1
## and the GameScreen), in a 1600 x 1000 root; the player picks a Structure deck and the series is under way.
func _bot_series(cfg: Dictionary = {}) -> GameScreen:
	_root = Control.new()
	_root.size = Vector2(1600, 1000)
	get_tree().root.add_child(_root)
	var opts := SessionOptions.new()
	opts.choose_bot_deck = false
	_launcher = SessionLauncher.new(_root, opts)
	var c := {"seed": 77, "best_of": 1, "deck_mode": "starter"}
	c.merge(cfg, true)
	_launcher.start_bot(c)
	await await_idle_frame()
	_launcher.local_host.handle(0, {"t": "pick_starter", "index": 0})
	await _until(func(): return String(_launcher.screen.view.get("stage", "")) == "game", 5.0)
	return _launcher.screen


## Polls `cond` every frame for at most `limit` seconds.
func _until(cond: Callable, limit: float) -> bool:
	var until := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < until:
		if bool(cond.call()):
			return true
		await get_tree().process_frame
	return bool(cond.call())


## The series ends (the bot concedes it) and the player claims the post-game gems; returns when the series result shows
## over the final field with nothing above it.
func _end_series(gs: GameScreen) -> void:
	_launcher.local_host.handle(1, {"t": "concede_series"})
	await _until(func(): return gs.overlays.post_game != null and is_instance_valid(gs.overlays.post_game), 15.0)
	var pg := gs.overlays.post_game
	assert_object(pg).override_failure_message("the bot series pays gems: the gem screen shows first").is_not_null()
	await _until(func(): return pg.state == PostGameScreen.State.READY, 10.0)
	pg.claim()
	await _until(func(): return not is_instance_valid(gs.overlays.post_game), 15.0)
	await _until(func(): return gs.overlays.results_open() and gs.overlays.overlay.modulate.a > 0.99, 5.0)
	await await_idle_frame()


func _move_to(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	get_viewport().push_input(mv, true)
	await await_idle_frame()


func _click_at(at: Vector2) -> void:
	await _move_to(at)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await await_idle_frame()


# ---------------------------------------------------------------- #17 the close button

func test_close_button_over_the_field_takes_the_pointer_and_the_click() -> void:
	var gs := await _bot_series()
	await _end_series(gs)
	var ov := gs.overlays.overlay
	assert_bool(ov.close_button.is_visible_in_tree()).is_true()
	var at := ov.close_button.get_global_rect().get_center()
	await _move_to(at)
	var hov := get_viewport().gui_get_hovered_control()
	assert_object(hov).override_failure_message("hovered %s" % hov).is_same(ov.close_button)
	assert_int(hov.get_cursor_shape(hov.get_global_transform().affine_inverse() * at)).is_equal(Control.CURSOR_POINTING_HAND)
	await _click_at(at)
	await _until(func(): return not gs.overlays.overlay.visible, 2.0)
	assert_bool(gs.overlays.results_closed).is_true()
	assert_bool(ov.visible).is_false()
	assert_bool(gs.overlays.overlay_dim.visible).is_false()
	assert_bool(gs.reviewing()).is_true()


func test_every_button_of_the_result_takes_the_pointer() -> void:
	var gs := await _bot_series()
	await _end_series(gs)
	var ov := gs.overlays.overlay
	for b in ov.modal_panel.find_children("*", "BaseButton", true, false):
		var btn := b as BaseButton
		if not btn.is_visible_in_tree():
			continue
		await _move_to(btn.get_global_rect().get_center())
		var hov := get_viewport().gui_get_hovered_control()
		assert_bool(hov == btn or btn.is_ancestor_of(hov)).override_failure_message("%s: hovered %s" % [btn.name, hov]).is_true()


# ---------------------------------------------------------------- #18 the result's buttons

func _btn(gs: GameScreen, n: String) -> GiltButton:
	return gs.overlays.overlay.modal_panel.find_child(n, true, false) as GiltButton


func test_result_has_main_menu_and_save_deck_alike_side_by_side_then_try_again_under_them() -> void:
	var gs := await _bot_series()
	await _end_series(gs)
	# A draft series' result (the drafted deck can be kept): rebuilt from the same view with a deck to save.
	gs.view["deck_mode"] = "draft"
	gs.view["deck"] = [{"id": 1}, {"id": 2}]
	gs.overlays.refresh()
	await await_idle_frame()
	var menu_b := _btn(gs, "BackToMenu")
	var save := _btn(gs, "SaveDeck")
	var again := _btn(gs, "TryAgain")
	assert_object(menu_b).is_not_null()
	assert_object(save).is_not_null()
	assert_object(again).is_not_null()
	# One row, the same Gilt secondary look and width; Main menu first, as the campaign's end page.
	assert_object(menu_b.get_parent()).is_same(save.get_parent())
	assert_str(menu_b.kind).is_equal("secondary")
	assert_str(save.kind).is_equal("secondary")
	assert_float(menu_b.size.x).is_equal_approx(save.size.x, 0.5)
	assert_float(menu_b.size.y).is_equal_approx(save.size.y, 0.5)
	assert_float(menu_b.global_position.y).is_equal_approx(save.global_position.y, 0.5)
	assert_float(menu_b.global_position.x).is_less(save.global_position.x)
	assert_float(menu_b.size.x).is_greater_equal(CampaignEventScreen.BUTTON_W_PAIR)
	# Try again: the primary, alone under them, centred under the pair.
	assert_str(again.kind).is_equal("primary")
	assert_float(again.global_position.y).is_greater(menu_b.global_position.y + menu_b.size.y)
	var pair_mid := (menu_b.get_global_rect().position.x + save.get_global_rect().end.x) / 2.0
	assert_float(again.get_global_rect().get_center().x).is_equal_approx(pair_mid, 1.0)
	assert_float(again.size.x).is_equal_approx(menu_b.size.x, 0.5)


func test_a_structure_deck_series_has_no_save_deck_as_before() -> void:
	var gs := await _bot_series()
	await _end_series(gs)
	assert_object(_btn(gs, "SaveDeck")).is_null()   # a Structure deck is already the player's: nothing to save
	assert_object(_btn(gs, "BackToMenu")).is_not_null()
	assert_str(_btn(gs, "BackToMenu").kind).is_equal("secondary")
	assert_object(_btn(gs, "TryAgain")).is_not_null()


func test_try_again_only_for_bot_and_online_series() -> void:
	assert_bool(GameSeriesOverlay.can_try_again({"mode": "bot"})).is_true()
	assert_bool(GameSeriesOverlay.can_try_again({"mode": "steam"})).is_true()
	assert_bool(GameSeriesOverlay.can_try_again({"mode": ""})).is_false()     # a scripted series
	assert_bool(GameSeriesOverlay.can_try_again({"mode": "bot", "campaign": {"floor": 1}})).is_false()


func test_clicking_try_again_asks_for_the_lobby() -> void:
	var gs := await _bot_series()
	await _end_series(gs)
	var asked := [0]
	_launcher.retry_requested.connect(func(): asked[0] += 1)
	await _click_at(_btn(gs, "TryAgain").get_global_rect().get_center())
	assert_int(asked[0]).is_equal(1)


# ---------------------------------------------------------------- #19 round icon buttons

func test_a_ringed_icon_button_is_a_square_holding_a_circle() -> void:
	var b: GiltIconButton = auto_free(GiltIconButton.new("menu", 20.0))
	b.ringed = true
	assert_float(b.custom_minimum_size.x).is_equal(b.custom_minimum_size.y)
	b.ring_d = 44.0
	assert_vector(b.custom_minimum_size).is_equal(Vector2(44, 44))
	# The pointer area is square too (MenuCog's wider-than-tall hit margin was 14 x 18).
	var cog: MenuCog = auto_free(MenuCog.new())
	cog.size = cog.custom_minimum_size
	var m := MenuCog.HIT.y
	assert_bool(cog._has_point(Vector2(-m + 1.0, cog.size.y / 2.0))).is_true()
	assert_bool(cog._has_point(Vector2(cog.size.x / 2.0, -m + 1.0))).is_true()


func test_post_game_menu_button_is_round() -> void:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var pg := PostGameScreen.open(host, {"won": true, "gems": 40, "kicker": "BEST OF 1", "left": "You", "score": "1 — 0",
		"right": "Bot", "key": ""})
	pg.set_process(false)
	await await_idle_frame()
	await await_idle_frame()
	var cog := pg.cog
	assert_bool(cog.ringed).is_true()
	assert_float(cog.size.x).is_equal_approx(cog.size.y, 0.5)
	assert_float(cog.size.y).is_equal_approx(PostGameScreen.PILL_H, 0.5)
	# As tall as the gem pill beside it, its centre on the pill's.
	var pill := pg.find_child("GemBalance", true, false) as Control
	assert_float(cog.get_global_rect().get_center().y).is_equal_approx(pill.get_global_rect().get_center().y, 0.5)
	assert_object(pg.find_child("CogPill", true, false)).is_null()
	pg.free()


func test_every_top_bar_ring_is_round() -> void:
	var sp: SeriesPage = auto_free(SeriesPage.new())
	sp.size = Vector2(1600, 1000)
	add_child(sp)
	await await_idle_frame()
	for b in sp.find_children("*", "GiltIconButton", true, false):
		var ib := b as GiltIconButton
		if ib.ringed and ib.is_visible_in_tree():
			assert_float(ib.size.x).override_failure_message(String(ib.name)).is_equal_approx(ib.size.y, 0.5)


# ---------------------------------------------------------------- #18 Try again through Main

func _find_button(root: Node, label: String) -> GiltButton:
	for b in root.find_children("*", "GiltButton", true, false):
		if (b as GiltButton).text == label and (b as Control).is_visible_in_tree():
			return b as GiltButton
	return null


func test_try_again_after_a_bot_series_opens_versus_bot_with_the_same_setup() -> void:
	# Arrange: the real Main, a best-of-1 bot series with a Structure deck, finished.
	var main: Node = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()
	await _until(func(): return main.menu is MainMenu and not UiProbe.fading(main), 5.0)
	main.options.choose_bot_deck = false
	main.options.bot_level = "easy"
	main.opts["best_of"] = 1
	main.opts["deck_mode"] = "starter"
	main._start_bot(main.opts.duplicate(true))
	await _until(func(): return main.screen != null and main.local_host != null, 5.0)
	_launcher = main._sessions
	main.local_host.handle(0, {"t": "pick_starter", "index": 0})
	var gs: GameScreen = main.screen
	await _until(func(): return String(gs.view.get("stage", "")) == "game", 5.0)
	await _end_series(gs)
	# Act
	await _click_at(_btn(gs, "TryAgain").get_global_rect().get_center())
	assert_bool(await _until(func(): return main.menu is MainMenu and not UiProbe.fading(main), 6.0)).is_true()
	# Assert: the Versus Bot page, its choices those of the series (Start duel ready at once), no game left behind.
	var m := main.menu as MainMenu
	assert_str(m.page).is_equal("bot")
	assert_object(main.screen).is_null()
	assert_str(String(main.opts["deck_mode"])).is_equal("starter")
	assert_int(int(main.opts["best_of"])).is_equal(1)
	assert_int((m.page_view.find_child("BotLevel", true, false) as GiltSegments).selected).is_equal(BotWeights.LEVELS.find("easy"))
	var start := _find_button(m, BotPanel.START_TEXT)
	assert_object(start).is_not_null()
	assert_bool(start.disabled).is_false()
	assert_bool(m.keep_choices).is_false()   # only for that page: later pages open with nothing chosen (#18 of 10 Dec)
	_launcher = null
