extends GdUnitTestSuite
## Owner, 14 Dec 2026 (#21): "Pressing enter on any modal or screen should select the main button option if there is
## one". EnterKey: the topmost shown scope (a GiltModal, or a page that calls EnterKey.scope) takes Enter and presses its
## flagged main button when it is shown and enabled; a danger ConfirmDialog flags nothing; a typed text field keeps Enter.


func after_test() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()


func _key(code: int, alt := false, echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.alt_pressed = alt
	e.echo = echo
	return e


## A full-rect page scope with a flagged main button (and a plain one), counting the main button's presses.
func _page(label: String, z := 0) -> Dictionary:
	var page: Control = auto_free(Control.new())
	page.name = label
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.z_index = z
	EnterKey.scope(page)
	var main := GiltButton.new("Go", "primary")
	main.name = "Main"
	EnterKey.flag(main)
	page.add_child(main)
	var other := GiltButton.new("Other", "secondary")
	other.name = "Other"
	page.add_child(other)
	add_child(page)
	var hits := {"main": 0, "other": 0}
	main.pressed.connect(func(): hits["main"] += 1)
	other.pressed.connect(func(): hits["other"] += 1)
	return {"page": page, "main": main, "other": other, "hits": hits}


func test_is_enter_takes_the_accept_keys_only() -> void:
	assert_bool(EnterKey.is_enter(_key(KEY_ENTER))).is_true()
	assert_bool(EnterKey.is_enter(_key(KEY_KP_ENTER))).is_true()
	assert_bool(EnterKey.is_enter(_key(KEY_SPACE))).is_true()               # owner, 18 Dec 2026, #9
	assert_bool(EnterKey.is_enter(_key(KEY_ESCAPE))).is_false()
	assert_bool(EnterKey.is_enter(_key(KEY_ENTER, true))).is_false()        # Alt+Enter is the window's
	assert_bool(EnterKey.is_enter(_key(KEY_ENTER, false, true))).is_false() # a held key repeats nothing


func test_enter_presses_the_open_scopes_main_button() -> void:
	# Arrange
	var p := _page("PageA")
	# Act
	var took := EnterKey.press_top(get_tree())
	# Assert
	assert_bool(took).is_true()
	assert_int(p["hits"]["main"]).is_equal(1)
	assert_int(p["hits"]["other"]).is_equal(0)


func test_no_scope_leaves_enter_alone() -> void:
	var p := _page("PageA")
	(p["page"] as Control).visible = false
	assert_object(EnterKey.top(get_tree())).is_null()
	assert_bool(EnterKey.press_top(get_tree())).is_false()
	assert_int(p["hits"]["main"]).is_equal(0)


func test_the_topmost_scope_wins_by_z_then_by_tree_order() -> void:
	# Arrange: B above A by z although A comes later in the tree.
	var b := _page("PageB", 5)
	var a := _page("PageA", 0)
	# Act / Assert
	assert_object(EnterKey.top(get_tree())).is_same(b["page"])
	EnterKey.press_top(get_tree())
	assert_int(b["hits"]["main"]).is_equal(1)
	assert_int(a["hits"]["main"]).is_equal(0)
	# Same z: the later one (drawn last) wins.
	(b["page"] as Control).z_index = 0
	assert_object(EnterKey.top(get_tree())).is_same(a["page"])


func test_a_disabled_main_button_takes_enter_without_falling_through() -> void:
	# Arrange: a modal over a page; the modal's button is disabled (nothing chosen yet).
	var under := _page("Under")
	var over := _page("Over", 10)
	(over["main"] as BaseButton).disabled = true
	# Act
	var took := EnterKey.press_top(get_tree())
	# Assert: the key is taken, nothing is pressed (never the page under the modal).
	assert_bool(took).is_true()
	assert_int(over["hits"]["main"]).is_equal(0)
	assert_int(under["hits"]["main"]).is_equal(0)
	assert_object(EnterKey.target(get_tree())).is_null()


func test_a_scope_without_a_main_button_blocks_the_page_under_it() -> void:
	var under := _page("Under")
	var m: GiltModal = auto_free(GiltModal.new("", "Your piles", Vector2(400, 300)))
	m.open(self)
	assert_object(EnterKey.top(get_tree())).is_same(m)
	assert_bool(EnterKey.press_top(get_tree())).is_true()
	assert_int(under["hits"]["main"]).is_equal(0)


func test_the_higher_rank_wins_and_a_hidden_button_is_skipped() -> void:
	# Arrange: an open picker's action (rank 1) over the page's own main button (rank 0).
	var p := _page("Page")
	var pick := GiltButton.new("Duplicate", "primary")
	EnterKey.flag(pick, 1)
	(p["page"] as Control).add_child(pick)
	var picked := [0]
	pick.pressed.connect(func(): picked[0] += 1)
	# Act / Assert
	assert_object(EnterKey.primary_of(p["page"])).is_same(pick)
	EnterKey.press_top(get_tree())
	assert_int(picked[0]).is_equal(1)
	assert_int(p["hits"]["main"]).is_equal(0)
	pick.visible = false
	assert_object(EnterKey.primary_of(p["page"])).is_same(p["main"])


func test_a_nested_scopes_buttons_are_its_own() -> void:
	var outer := _page("Outer")
	var inner: Control = Control.new()
	EnterKey.scope(inner)
	(outer["page"] as Control).add_child(inner)
	var b := GiltButton.new("Inner", "primary")
	EnterKey.flag(b, 5)
	inner.add_child(b)
	assert_object(EnterKey.primary_of(outer["page"])).is_same(outer["main"])
	assert_object(EnterKey.primary_of(inner)).is_same(b)
	assert_object(EnterKey.top(get_tree())).is_same(inner)


func test_a_faded_out_button_is_not_shown_yet() -> void:
	var p := _page("Page")
	(p["main"] as Control).modulate.a = 0.0
	assert_object(EnterKey.primary_of(p["page"])).is_null()
	(p["main"] as Control).modulate.a = 1.0
	assert_object(EnterKey.primary_of(p["page"])).is_same(p["main"])


func test_typing_in_a_text_field_keeps_enter() -> void:
	# Arrange
	var p := _page("Page")
	var field := LineEdit.new()
	(p["page"] as Control).add_child(field)
	field.grab_focus()
	# Act
	var took := EnterKey.press_top(get_tree())
	# Assert
	assert_bool(EnterKey.typing(get_tree())).is_true()
	assert_bool(took).is_false()
	assert_int(p["hits"]["main"]).is_equal(0)


func test_a_closing_modal_no_longer_takes_enter() -> void:
	var m: GiltModal = auto_free(GiltModal.new("", "Options", Vector2(400, 300)))
	m.open(self)
	assert_object(EnterKey.top(get_tree())).is_same(m)
	m.close()
	assert_bool(m.is_closing()).is_true()
	assert_object(EnterKey.top(get_tree())).is_null()


func test_confirm_dialog_enter_presses_its_confirm_even_without_the_focus() -> void:
	# Arrange
	var ran := [0]
	var d := ConfirmDialog.open(self, "Leave the lobby?", "", "Leave", func(): ran[0] += 1, "Stay", "Lobby")
	await await_idle_frame()
	d.focus_button().release_focus()
	# Act
	EnterKey.press_top(get_tree())
	# Assert
	assert_int(ran[0]).is_equal(1)
	assert_bool(d.is_queued_for_deletion()).is_true()
	await await_idle_frame()


func test_a_danger_confirm_dialog_never_confirms_on_enter() -> void:
	# Arrange: Forfeit (cannot be undone).
	var ran := [0]
	var d := ConfirmDialog.open(self, "Forfeit the series?", "", "Forfeit", func(): ran[0] += 1, "Keep playing",
		"Leave game", "danger")
	await await_idle_frame()
	# Assert: no main button, so Enter through EnterKey presses nothing ...
	assert_object(EnterKey.primary_of(d.modal)).is_null()
	assert_bool(EnterKey.press_top(get_tree())).is_true()
	assert_int(ran[0]).is_equal(0)
	# ... and the real key, through the viewport, reaches the focused Cancel at most (Enter keeps the player safe).
	get_viewport().push_input(_key(KEY_ENTER))
	await await_idle_frame()
	assert_int(ran[0]).is_equal(0)
	if is_instance_valid(d):
		d.close(false)
	await await_idle_frame()


func test_the_installed_handler_presses_the_main_button_on_a_real_key() -> void:
	# Arrange
	EnterKey.install()
	await await_idle_frame()
	await await_idle_frame()
	var p := _page("Page")
	# Act
	get_viewport().push_input(_key(KEY_KP_ENTER))
	await await_idle_frame()
	# Assert
	assert_int(p["hits"]["main"]).is_equal(1)
