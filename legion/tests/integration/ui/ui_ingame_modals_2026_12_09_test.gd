extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "The settings modal is off center when you open it from draft/in game, same with
## appendix, both should have close buttons top right like a regular modal, settings bottom close button should be
## removed". Both plates are centred in the screen (they were centred over the board left of the sidebar, half the
## sidebar's width off), at the design size and the wider screens the stretch gives (16:9, ultrawide) and the taller
## one; Settings wears the regular modal's head (GiltModal: title, round close button at the top right) and no bottom
## Close; each round close button closes its plate, and a click off the plate and Esc still do. Design review round 2:
## no kicker on either head (N1), and Settings has the main menu's centred Defaults footer and form width (m10).

## The waits of these flows (fades, presentations, timers) run this many times faster than in play; they all still run.
const SPEED := 4.0

const DIR := "user://test_saves_ingame_modals"
## Screen sizes the 1600 x 1000 design stretches to ("expand"): design, 16:9, 21:9, 32:9-ish ultrawide, 4:3.
const SIZES := [Vector2(1600, 1000), Vector2(1777, 1000), Vector2(2370, 1000), Vector2(2388, 1000), Vector2(1600, 1200)]


func before_test() -> void:
	Engine.time_scale = SPEED
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = false


func after_test() -> void:
	Engine.time_scale = 1.0
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A game screen on seat 0 of a fresh local series: in its first duel, or (`draft`) on the draft page.
func _screen(draft: bool = false) -> GameScreen:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 5, "best_of": 3, "deck_mode": "draft" if draft else "starter", "names": ["Ann", "Bea"]})
	if not draft:
		host.handle(0, {"t": "pick_starter", "index": 0})
		host.handle(1, {"t": "pick_starter", "index": 1})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 4:
		await await_idle_frame()
	return gs


## Resizes the screen (its relayout runs on `resized`).
func _resize(gs: GameScreen, sz: Vector2) -> void:
	gs.size = sz
	await await_idle_frame()
	assert_vector(gs.size).is_equal(sz)


func _open_settings(gs: GameScreen) -> HousePanel:
	gs.menu.toggle()
	await await_idle_frame()
	(gs.menu.items["settings"] as BaseButton).pressed.emit()
	await get_tree().create_timer(0.4).timeout
	assert_bool(gs.menu.settings_popup.visible).is_true()
	return gs.menu.settings_popup as HousePanel


## Asserts plate `p` (a child of `gs`) is centred in the screen within 1 px and inside it.
func _assert_centred(gs: GameScreen, p: Control, what: String) -> void:
	var off := p.get_rect().get_center() - gs.size / 2.0
	assert_float(absf(off.x)).override_failure_message("%s off-centre by %s at %s" % [what, off, gs.size]).is_less_equal(1.0)
	assert_float(absf(off.y)).override_failure_message("%s off-centre by %s at %s" % [what, off, gs.size]).is_less_equal(1.0)
	assert_bool(Rect2(Vector2.ZERO, gs.size).encloses(p.get_rect())).override_failure_message("%s off screen" % what).is_true()


func test_settings_in_a_duel_is_centred_in_the_screen_at_every_size() -> void:
	# Arrange
	var gs := await _screen()
	for sz in SIZES:
		await _resize(gs, sz)
		# Act
		var sp := await _open_settings(gs)
		# Assert
		_assert_centred(gs, sp, "duel settings")
		gs.menu.close_settings()
		await get_tree().create_timer(0.4).timeout


func test_settings_on_the_draft_page_is_centred_in_the_screen() -> void:
	# Arrange: the draft page covers the field (its own top bar and cog).
	var gs := await _screen(true)
	assert_bool(gs.overlays.overlay.visible).is_true()
	for sz in [SIZES[0], SIZES[1], SIZES[3]]:
		await _resize(gs, sz)
		# Act: the page's cog opens the menu, then Settings.
		gs.overlays.open_menu()
		await await_idle_frame()
		(gs.menu.items["settings"] as BaseButton).pressed.emit()
		await get_tree().create_timer(0.4).timeout
		# Assert
		_assert_centred(gs, gs.menu.settings_popup, "draft settings")
		gs.menu.close_settings()
		await get_tree().create_timer(0.4).timeout


func test_an_open_settings_plate_stays_centred_when_the_screen_resizes() -> void:
	# Arrange
	var gs := await _screen()
	var sp := await _open_settings(gs)
	# Act
	await _resize(gs, SIZES[3])
	# Assert
	_assert_centred(gs, sp, "settings after a resize")
	assert_vector(gs.menu.settings_veil.size).is_equal(gs.size)


func test_appendix_is_centred_in_the_screen_at_every_size() -> void:
	# Arrange
	var gs := await _screen()
	for sz in SIZES:
		await _resize(gs, sz)
		# Act
		gs.appendix.open_box()
		await get_tree().create_timer(0.4).timeout
		# Assert
		_assert_centred(gs, gs.appendix.panel, "appendix")
		gs.appendix.close_box()
		await get_tree().create_timer(0.4).timeout


func test_settings_has_the_title_only_head_and_no_bottom_close() -> void:
	# Arrange / Act
	var gs := await _screen()
	var sp := await _open_settings(gs)
	# Assert: the plate's only Close is the round button, at the top right (GiltModal's insets).
	var close := gs.menu.settings_close
	assert_bool(close is GiltRoundButton).is_true()
	var named := sp.find_children("Close", "", true, false)
	assert_array(named).has_size(1)
	assert_object(named[0]).is_same(close)
	assert_array(sp.find_children("*", "Button", true, false).filter(func(b): return (b as Button).text == "Close")).is_empty()
	var r := sp.get_global_rect()
	var c := close.get_global_rect()
	assert_float(c.end.x).is_equal_approx(r.end.x - GameMenu.MODAL_PAD.x, 1.0)
	assert_float(c.position.y).is_equal_approx(r.position.y + GameMenu.MODAL_PAD.y, 1.0)
	# The head: the title alone (round 2, N1: no "IN GAME" kicker), level with the close button's top.
	assert_object(sp.find_child("Eyebrow", true, false)).is_null()
	var title := sp.find_child("Title", true, false) as Label
	assert_str(title.text).is_equal("Settings")
	assert_float(title.get_global_rect().position.y).is_equal_approx(r.position.y + GameMenu.MODAL_PAD.y, 1.0)


func test_settings_has_the_main_menu_defaults_footer_centred_under_the_form() -> void:
	# Arrange / Act
	var gs := await _screen()
	var sp := await _open_settings(gs)
	# Assert: Defaults, the plate's last row, centred under it, wired to the form's reset (MenuCog.build_section's).
	var d := gs.menu.settings_defaults
	assert_object(d).is_not_null()
	assert_bool(d is GiltButton).is_true()
	assert_str(d.name).is_equal("Defaults")
	assert_bool(d.pressed.is_connected(gs.menu.settings_form.reset_defaults)).is_true()
	var body := (sp as HousePanel).body
	assert_object(body.get_child(body.get_child_count() - 1)).is_same(d.get_parent())
	assert_float(d.get_global_rect().get_center().x).is_equal_approx(sp.get_global_rect().get_center().x, 1.0)
	assert_bool(d.get_global_rect().position.y > gs.menu.settings_form.get_global_rect().end.y).is_true()
	# The form at the main menu's width (the plate is then the menu Settings' 920 px).
	assert_float(gs.menu.settings_form.size.x).is_equal(SettingsForm.form_width())
	assert_float(sp.size.x).is_equal(SettingsForm.form_width() + 2.0 * GameMenu.MODAL_PAD.x)


func test_settings_close_button_closes_it_with_the_closing_motion() -> void:
	# Arrange
	var gs := await _screen()
	var sp := await _open_settings(gs)
	# Act
	gs.menu.settings_close.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	# Assert
	assert_bool(sp.visible).is_false()
	assert_bool(gs.menu.settings_veil.visible).is_false()


func test_appendix_close_button_closes_it_and_releases_the_book_button() -> void:
	# Arrange
	var gs := await _screen()
	gs.appendix.button.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	assert_bool(gs.appendix.is_open()).is_true()
	# Act
	gs.appendix.close_button.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	# Assert
	assert_bool(gs.appendix.is_open()).is_false()
	assert_bool(gs.appendix.veil.visible).is_false()
	assert_bool(GameMenu.is_held(gs.appendix.button)).is_false()


func test_centred_places_a_plate_in_the_middle_and_never_off_the_top_left() -> void:
	assert_vector(GameMenu.centred(Vector2(1600, 1000), Vector2(772, 491))).is_equal(Vector2(414, 254))
	assert_vector(GameMenu.centred(Vector2(2388, 1000), Vector2(840, 952))).is_equal(Vector2(774, 24))
	assert_vector(GameMenu.centred(Vector2(600, 400), Vector2(800, 500))).is_equal(Vector2.ZERO)
