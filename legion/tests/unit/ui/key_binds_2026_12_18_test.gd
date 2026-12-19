extends GdUnitTestSuite
## Owner, 18 Dec 2026, #9: rebinding Cancel and Accept (KeyBinds, KeyCap and the settings' Keys rows). Defaults, two keys
## per action, what can not be bound, conflicts, saving, typing, one press doing one thing, and rebound keys in a real
## match and in a dialog. Uses its own settings file and saves folder, never the player's.

const FILE := "user://test_ui_keys_1218.cfg"
const C := KeyBinds.CANCEL
const A := KeyBinds.ACCEPT

var _f5_hits := 0


func before_test() -> void:
	KeyBinds.settings_path_override = FILE
	_fresh()
	EnterKey.install()
	await await_idle_frame()
	await await_idle_frame()


func after_test() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()
	_fresh()
	KeyBinds.settings_path_override = ""
	KeyBinds.reset_cache()
	KeyBinds.load_settings()


func _fresh() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	KeyBinds.reset_cache()
	KeyBinds.load_settings()


func _key(code: int, down: bool = true, uni: int = 0) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code as Key
	e.pressed = down
	e.unicode = uni
	return e


## A key pressed and let go, through the window as the player's is.
func _tap(code: int, uni: int = 0) -> void:
	get_viewport().push_input(_key(code, true, uni))
	get_viewport().push_input(_key(code, false))


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var mv := InputEventMouseMotion.new()   # a button takes a press only while hovered
	mv.position = at
	mv.global_position = at
	get_viewport().push_input(mv, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)


func _page() -> Dictionary:
	var page: Control = auto_free(Control.new())
	page.size = Vector2(800, 600)
	EnterKey.scope(page)
	add_child(page)
	var hits := {"main": 0, "other": 0}
	var out := {"page": page, "hits": hits}
	for n in ["main", "other"]:
		var b := GiltButton.new(n, "secondary")
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(func(): hits[n] += 1)
		page.add_child(b)
		out[n] = b
	EnterKey.flag(out["main"])
	return out


func _form() -> SettingsForm:
	var form: SettingsForm = auto_free(SettingsForm.new())
	form.size = Vector2(SettingsForm.form_width(), 520)
	add_child(form)
	return form


func _cap(form: SettingsForm, action: StringName, slot: int) -> KeyCap:
	return form.controls["key_%s_%d" % [action, slot]]


func _match_screen() -> GameScreen:
	SeriesStore.DIR = "user://test_saves"
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[host.series.game.active])
	gs.skip_effects()
	await await_idle_frame()
	gs.client = null   # commands are counted (debug_sent), not played
	return gs


# ---------------------------------------------------------------- the bindings

func test_defaults_are_escape_and_space_with_enter() -> void:
	assert_array(KeyBinds.keys(C)).is_equal([KEY_ESCAPE])
	assert_array(KeyBinds.keys(A)).is_equal([KEY_SPACE, KEY_ENTER])
	assert_bool(KeyBinds.is_cancel(_key(KEY_ESCAPE))).is_true()
	for k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		assert_bool(KeyBinds.is_accept(_key(k))).is_true()
		assert_bool(KeyBinds.is_cancel(_key(k))).is_false()


func test_a_release_a_repeat_or_a_shortcut_is_neither() -> void:
	assert_bool(KeyBinds.is_accept(_key(KEY_ENTER, false))).is_false()
	var e := _key(KEY_ENTER)
	e.echo = true
	assert_bool(KeyBinds.is_accept(e)).is_false()
	assert_bool(KeyBinds.is_accept(e, true)).is_true()
	var alt := _key(KEY_ENTER)
	alt.alt_pressed = true
	assert_bool(KeyBinds.is_accept(alt)).is_false()


func test_two_keys_each_and_both_work() -> void:
	assert_str(KeyBinds.bind(C, 1, KEY_F5)).is_equal(KeyBinds.OK)
	assert_bool(KeyBinds.is_cancel(_key(KEY_F5))).is_true()
	assert_bool(KeyBinds.is_cancel(_key(KEY_ESCAPE))).is_true()
	# A third key takes the slot it is put in: never more than two.
	KeyBinds.bind(C, 1, KEY_F6)
	assert_array(KeyBinds.keys(C)).is_equal([KEY_ESCAPE, KEY_F6])


func test_the_gamepad_and_godots_actions_follow() -> void:
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_Y
	b.pressed = true
	InputMap.action_add_event("ui_cancel", b)
	KeyBinds.bind(C, 0, KEY_F5)
	assert_bool(_key(KEY_F5).is_action_pressed("ui_cancel")).is_true()
	assert_bool(_key(KEY_ESCAPE).is_action_pressed("ui_cancel")).is_false()
	assert_bool(KeyBinds.is_cancel(b)).is_true()   # the pad's button stays
	InputMap.action_erase_event("ui_cancel", b)


func test_a_key_of_the_other_action_moves() -> void:
	assert_str(KeyBinds.bind(C, 1, KEY_SPACE)).is_equal(KeyBinds.OK)
	assert_array(KeyBinds.keys(C)).is_equal([KEY_ESCAPE, KEY_SPACE])
	assert_array(KeyBinds.keys(A)).is_equal([KEY_ENTER])


func test_an_action_never_ends_with_no_key() -> void:
	assert_str(KeyBinds.bind(A, 0, KEY_ESCAPE)).is_equal(KeyBinds.LAST)
	assert_bool(KeyBinds.unbind(C, 0)).is_false()
	assert_array(KeyBinds.keys(C)).is_equal([KEY_ESCAPE])
	assert_bool(KeyBinds.unbind(A, 0)).is_true()
	assert_bool(KeyBinds.unbind(A, 0)).is_false()
	assert_array(KeyBinds.keys(A)).is_equal([KEY_ENTER])


func test_the_games_own_keys_are_refused() -> void:
	for k in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, GameDevWindow.KEY, KEY_SHIFT, KEY_I, KEY_NONE]:
		assert_str(KeyBinds.bind(A, 0, k)).override_failure_message(str(k)).is_equal(KeyBinds.REFUSED)
	assert_array(KeyBinds.keys(A)).is_equal([KEY_SPACE, KEY_ENTER])


func test_the_actions_own_other_key_swaps_places() -> void:
	assert_str(KeyBinds.bind(A, 0, KEY_KP_ENTER)).is_equal(KeyBinds.OK)
	assert_array(KeyBinds.keys(A)).is_equal([KEY_ENTER, KEY_SPACE])
	assert_str(KeyBinds.bind(A, 0, KEY_ENTER)).is_equal(KeyBinds.SAME)


func test_key_names() -> void:
	assert_array([KEY_ESCAPE, KEY_SPACE, KEY_F5, KEY_Q, KEY_SEMICOLON, KEY_KP_5].map(func(k): return KeyBinds.key_name(k))) \
		.is_equal(["Escape", "Space", "F5", "Q", ";", "Num 5"])


# ---------------------------------------------------------------- saving

func test_bindings_are_saved_beside_the_other_settings_and_read_back() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ui", "fast_anim", true)
	cf.save(FILE)
	KeyBinds.bind(C, 1, KEY_Q)
	KeyBinds.bind(A, 0, KEY_F5)
	# A new run
	KeyBinds.reset_cache()
	assert_array(KeyBinds.keys(C)).is_equal([KEY_ESCAPE, KEY_Q])
	assert_array(KeyBinds.keys(A)).is_equal([KEY_F5, KEY_ENTER])
	assert_bool(_key(KEY_F5).is_action_pressed("ui_accept")).is_true()
	cf = ConfigFile.new()
	cf.load(FILE)
	assert_bool(cf.get_value("ui", "fast_anim", false)).is_true()


func test_automated_runs_never_use_the_players_file() -> void:
	KeyBinds.settings_path_override = ""
	assert_str(KeyBinds.settings_path()).is_equal(KeyBinds.TEST_SETTINGS_PATH)
	assert_str(KeyBinds.settings_path()).is_not_equal(UIStyle.SETTINGS_PATH)
	KeyBinds.settings_path_override = FILE


func test_a_damaged_file_still_leaves_both_actions_a_key() -> void:
	var cf := ConfigFile.new()
	cf.set_value(KeyBinds.SECTION, "cancel", [KEY_TAB, "x"])
	cf.set_value(KeyBinds.SECTION, "accept", [KEY_ESCAPE])
	cf.save(FILE)
	KeyBinds.reset_cache()
	assert_array(KeyBinds.keys(C)).is_equal([KEY_ESCAPE])
	assert_array(KeyBinds.keys(A)).is_equal([KEY_SPACE, KEY_ENTER])


# ---------------------------------------------------------------- the settings rows

func test_a_cap_binds_the_next_key_escape_too_and_nothing_else_hears_it() -> void:
	# Arrange: Settings over a screen, which Escape closes.
	var screen: Control = auto_free(Control.new())
	screen.size = Vector2(1600, 1000)
	add_child(screen)
	var host := MenuCog.SectionHost.new()
	host.section_id = "settings"
	host.show_panel(screen, MenuCog.build_section("settings", host))
	await await_idle_frame()
	var form := host.find_child("SettingsForm", true, false) as SettingsForm
	KeyBinds.bind(C, 0, KEY_F5)
	# Act: Escape into the empty slot
	var cap := _cap(form, C, 1)
	assert_int(cap.key()).is_equal(KEY_NONE)
	cap.listen()
	_tap(KEY_ESCAPE)
	# Assert
	assert_bool(cap.is_listening()).is_false()
	assert_array(KeyBinds.keys(C)).is_equal([KEY_F5, KEY_ESCAPE])
	assert_bool(host.is_closing()).is_false()
	# The same key now closes it.
	_tap(KEY_ESCAPE)
	assert_bool(host.is_closing()).is_true()


func test_no_mouse_button_binds_and_any_click_stops_listening() -> void:
	var form := _form()
	await await_idle_frame()
	var cap := _cap(form, A, 0)
	for b: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		cap.listen()
		_click(Vector2(3, 3), b)
		assert_bool(cap.is_listening()).is_false()
		assert_array(KeyBinds.keys(A)).is_equal([KEY_SPACE, KEY_ENTER])
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = true
		assert_bool(KeyBinds.is_accept(e) or KeyBinds.is_cancel(e)).is_false()


func test_a_click_on_another_cap_listens_there() -> void:
	var form := _form()
	await await_idle_frame()
	_cap(form, A, 0).listen()
	_click(_cap(form, C, 1).get_global_rect().get_center())
	assert_bool(_cap(form, A, 0).is_listening()).is_false()
	assert_bool(_cap(form, C, 1).is_listening()).is_true()
	_cap(form, C, 1).stop()


func test_a_hovered_caps_x_removes_its_key() -> void:
	var form := _form()
	await await_idle_frame()
	var cap := _cap(form, A, 0)
	_click(cap.get_global_transform() * cap.badge_rect().get_center())
	assert_bool(cap.is_listening()).is_false()
	assert_array(KeyBinds.keys(A)).is_equal([KEY_ENTER])
	# The last key has no x: a click there listens.
	_click(cap.get_global_transform() * cap.badge_rect().get_center())
	assert_bool(cap.is_listening()).is_true()
	assert_array(KeyBinds.keys(A)).is_equal([KEY_ENTER])
	cap.stop()


func test_a_refused_key_keeps_listening() -> void:
	var form := _form()
	var cap := _cap(form, A, 0)
	for k in [KEY_TAB, KEY_ESCAPE]:
		cap.listen()
		_tap(k)
		assert_bool(cap.is_listening()).is_true()
	assert_array(KeyBinds.keys(A)).is_equal([KEY_SPACE, KEY_ENTER])
	cap.stop()


func test_defaults_puts_the_keys_back() -> void:
	var form := _form()
	KeyBinds.bind(C, 0, KEY_F5)
	KeyBinds.unbind(A, 0)
	# Every other option is shown at its default first, so the button writes nothing but the keys.
	for k in SettingsForm.DEFAULTS:
		var c = form.controls[k]
		if c is Range:
			(c as Range).set_value_no_signal(float(SettingsForm.DEFAULTS[k]))
		elif c is GiltSelect:
			var ids: Array = (UIStyle.WINDOW_MODES if k == "window_mode" else UIStyle.AA_LEVELS).map(func(e): return e[0])
			(c as GiltSelect).select(ids.find(SettingsForm.DEFAULTS[k]))
		else:
			(c as BaseButton).set_pressed_no_signal(bool(SettingsForm.DEFAULTS[k]))
	form.reset_defaults()
	assert_int(_cap(form, C, 0).key()).is_equal(KEY_ESCAPE)
	assert_int(_cap(form, A, 1).key()).is_equal(KEY_ENTER)


# ---------------------------------------------------------------- typing

func test_typing_stays_typing_whatever_is_bound() -> void:
	# Arrange: letters and Space on both actions, a page whose main button Accept presses.
	KeyBinds.bind(C, 0, KEY_X)
	KeyBinds.bind(A, 1, KEY_Q)
	var p := _page()
	var field := LineEdit.new()
	(p["page"] as Control).add_child(field)
	var sent := []
	field.text_submitted.connect(func(t): sent.append(t))
	field.grab_focus()
	# Act
	for c in [[KEY_X, 120], [KEY_SPACE, 32], [KEY_Q, 113]]:
		assert_bool(KeyBinds.is_cancel(_key(c[0])) or KeyBinds.is_accept(_key(c[0]))).is_false()
		_tap(c[0], c[1])
	# Assert
	assert_str(field.text).is_equal("x q")
	assert_bool(field.is_editing()).is_true()
	_tap(KEY_ENTER)
	assert_array(sent).is_equal(["x q"])   # Enter submits though it is bound to nothing
	assert_int(p["hits"]["main"]).is_equal(0)
	assert_bool(KeyBinds.is_cancel(_key(KEY_ESCAPE))).is_true()   # the way out of a field
	# Out of the field the bindings are whole again.
	field.release_focus()
	assert_bool(KeyBinds.is_cancel(_key(KEY_X))).is_true()
	assert_bool(_key(KEY_X).is_action_pressed("ui_cancel")).is_true()
	assert_bool(KeyBinds.is_cancel(_key(KEY_ESCAPE))).is_false()


# ---------------------------------------------------------------- one press, one thing

func test_accept_on_a_focused_button_presses_that_button_only() -> void:
	for k in [KEY_SPACE, KEY_ENTER]:
		var p := _page()
		(p["other"] as Control).grab_focus()
		_tap(k)
		assert_dict(p["hits"]).is_equal({"main": 0, "other": 1})
		(p["main"] as Control).grab_focus()
		_tap(k)
		assert_dict(p["hits"]).is_equal({"main": 1, "other": 1})
		(p["page"] as Control).hide()


func test_accept_after_a_mouse_click_presses_the_main_button_only() -> void:
	for k in [KEY_SPACE, KEY_ENTER]:
		var p := _page()
		(p["other"] as Control).grab_focus(true)   # as a click leaves it: focused, not shown
		_tap(k)
		assert_dict(p["hits"]).is_equal({"main": 1, "other": 0})
		(p["page"] as Control).hide()


func test_accept_never_reaches_a_focused_button_under_a_modal() -> void:
	var p := _page()
	(p["other"] as Control).grab_focus()
	var m := GiltModal.new("", "Over", Vector2(400, 200), true)
	add_child(m)
	_tap(KEY_SPACE)
	assert_dict(p["hits"]).is_equal({"main": 0, "other": 0})
	m.free()


func test_space_ends_the_phase_once_even_with_a_button_focused() -> void:
	# Arrange
	var gs := await _match_screen()
	var b := Button.new()
	gs.add_child(b)
	b.pressed.connect(func(): _f5_hits += 1)
	_f5_hits = 0
	b.grab_focus()
	var sent := gs.debug_sent
	# Act
	_tap(KEY_SPACE)
	# Assert
	assert_int(gs.debug_sent).is_equal(sent + 1)
	assert_int(_f5_hits).is_equal(0)


func test_accept_under_the_open_rules_book_does_not_end_the_phase() -> void:
	var gs := await _match_screen()
	gs.appendix.toggle()
	assert_bool(gs.appendix.is_open()).is_true()
	var sent := gs.debug_sent
	_tap(KEY_SPACE)
	assert_int(gs.debug_sent).is_equal(sent)


# ---------------------------------------------------------------- rebound keys at work

func test_rebound_keys_work_in_the_match() -> void:
	var gs := await _match_screen()
	KeyBinds.bind(A, 0, KEY_F5)
	KeyBinds.bind(C, 0, KEY_Q)
	var sent := gs.debug_sent
	_tap(KEY_SPACE)   # no longer bound
	assert_int(gs.debug_sent).is_equal(sent)
	_tap(KEY_F5)
	assert_int(gs.debug_sent).is_equal(sent + 1)
	_tap(KEY_ESCAPE)   # no longer bound
	assert_bool(gs.menu.game_menu.visible).is_false()
	_tap(KEY_Q)
	assert_bool(gs.menu.game_menu.visible).is_true()


func test_rebound_keys_work_in_a_dialog() -> void:
	KeyBinds.bind(A, 0, KEY_F5)
	KeyBinds.bind(C, 0, KEY_Q)
	var ran := [0]
	var d := ConfirmDialog.open(self, "Start?", "", "Start", func(): ran[0] += 1, "Cancel", "", "primary")
	await await_idle_frame()
	_tap(KEY_F5)
	assert_int(ran[0]).is_equal(1)
	assert_bool(d.is_queued_for_deletion()).is_true()
	await await_idle_frame()
	d = ConfirmDialog.open(self, "Start?", "", "Start", func(): ran[0] += 1, "Cancel", "", "primary")
	await await_idle_frame()
	_tap(KEY_ESCAPE)
	assert_bool(d.is_queued_for_deletion()).is_false()
	_tap(KEY_Q)
	assert_bool(d.is_queued_for_deletion()).is_true()
	assert_int(ran[0]).is_equal(1)
	await await_idle_frame()
