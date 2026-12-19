extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026 on the menus (design/ui-feedback-2026-12-07.md): MM1 the profile on the
## left of the main menu's top bar, MM2 the settings cog on every menu screen, MM3 the symmetrical title
## rule, MM4 larger items, MM5 the card fan splays on hover with no highlight, MM6 Collection, MM7 the
## Gilt line button's muted rest look, HG1 / HG2 the Host Game panel, O30 the cog stays lit while its
## menu is open, G1 no bot record in the menus. Uses its own saves directory; writes no settings.

const SAVES := "user://test_saves_menus_1207"

var _saved_dir := ""
var _motion := false


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	SteamBridge.fake_friends = []
	_motion = UIStyle.reduce_motion
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])


func after_test() -> void:
	SeriesStore.DIR = _saved_dir
	SteamBridge.fake_friends = []
	UIStyle.reduce_motion = _motion


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	return host


func _menu() -> MainMenu:
	var mm := MainMenu.new(SessionOptions.new())
	_host().add_child(mm)
	return mm


# ---------------------------------------------------------------- MM1

func test_mm1_profile_sits_left_and_gems_with_the_cog_right() -> void:
	var mm := _menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var prof := mm.top_bar.left_box.find_child("Profile", false, false) as Control
	assert_object(prof).is_not_null()
	assert_object(prof.find_child("Avatar", true, false)).is_not_null()
	assert_object(prof.find_child("PlayerName", true, false)).is_not_null()
	assert_object(mm.top_bar.right_box.find_child("Profile", true, false)).is_null()
	assert_object(mm.top_bar.right_box.find_child("Gems", false, false)).is_not_null()
	assert_object(mm.cog).is_same(mm.top_bar.cog)
	# Left half / right half of the bar (batch 4: gems, were coins). Owner, 18 Dec 2026, #1: the burger is back on the
	# front page, ending the bar at its right margin, the gems before it.
	assert_float(prof.get_global_rect().end.x).is_less(800.0)
	var coins := mm.top_bar.right_box.find_child("Gems", false, false) as Control
	assert_float(coins.get_global_rect().position.x).is_greater(800.0)
	assert_bool(mm.cog.is_visible_in_tree()).is_true()
	assert_float(mm.cog.get_global_rect().end.x).is_equal_approx(mm.top_bar.size.x - 48.0, 1.0)
	assert_float(coins.get_global_rect().end.x).is_less(mm.cog.get_global_rect().position.x)


# ---------------------------------------------------------------- MM2

func test_mm2_every_page_has_the_cog_in_the_same_place() -> void:
	# Owner, 14 Dec 2026, #11: the front page itself has no menu button; every page has it, in one place.
	var mm := _menu()
	await get_tree().process_frame
	mm.open_page("play")
	await get_tree().process_frame
	var at := mm.page_view.cog.get_global_rect()
	mm.open_page("")
	for p in MainMenu.PAGES:
		mm.open_page(p)
		await get_tree().process_frame
		var c := mm.page_view.cog
		assert_object(c).override_failure_message(p).is_not_null()
		assert_bool(c.is_visible_in_tree()).override_failure_message(p).is_true()
		assert_float(c.get_global_rect().get_center().distance_to(at.get_center())).override_failure_message(p).is_less(2.0)
		mm.open_page("")


func test_mm2_a_cog_section_opens_over_the_page_and_keeps_the_lobby() -> void:
	var mm := _menu()
	var closed := []
	mm.lobby_closed.connect(func(role): closed.append(role))
	mm.pick("@host")
	mm.page_view.cog.pressed.emit()
	assert_bool(mm.cog_menu_open()).is_true()
	assert_object(mm.cog_menu.anchor_button).is_same(mm.page_view.cog)
	mm.cog_menu.rows[0].pressed.emit()
	# The section shows over the dimmed page; the page and its lobby stay.
	assert_str(mm._menu_leaf).is_equal("settings")
	assert_str(mm.page).is_equal("host")
	assert_bool(mm._scrim.visible).is_true()
	assert_array(closed).is_empty()
	# Esc closes the section first; the page is still there.
	mm.step_back()
	assert_str(mm._menu_leaf).is_equal("")
	assert_str(mm.page).is_equal("host")
	assert_array(closed).is_empty()


func test_mm2_a_top_bar_with_gems_has_a_working_cog() -> void:
	var host := _host()
	var bar := GiltTopBar.new("Main menu", "", true)
	host.add_child(bar)
	assert_object(bar.cog).is_not_null()
	assert_int(bar.right_box.get_children().find(bar.cog)).is_equal(bar.right_box.get_child_count() - 1)
	# A bar without the gem count (the series pages bring their own cog) gets none.
	var plain: GiltTopBar = auto_free(GiltTopBar.new("", "", false))
	assert_object(plain.cog).is_null()
	# Standalone: the cog's menu and a section over the screen; Esc closes the section.
	bar.cog.pressed.emit()
	assert_bool(bar.cog.menu_open()).is_true()
	# Batch 4 (owner, 9 Dec 2026): Customisation and Statistics moved to the main menu's profile chooser.
	# Owner, 11 Dec 2026, #4: every menu screen's menu ends with Quit to desktop; group N: Main menu in Credits' place.
	assert_array(bar.cog.dropdown.rows.map(func(r): return r.id)).is_equal(["settings", "main_menu", "quit"])
	bar.cog.dropdown.rows[0].pressed.emit()
	assert_bool(bar.cog.section_open()).is_true()
	assert_object(bar.cog.section.get_parent()).is_same(host)
	assert_object(bar.cog.section.find_child("Leaf_settings", true, false)).is_not_null()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	bar.cog.section._input(esc)
	assert_bool(bar.cog.section_open()).is_false()


func test_mm2_the_collection_screens_bar_has_the_cog() -> void:
	var host := _host()
	var bar := CollectionUi.frame(host, CollectionUi.TAB_DECKS)
	assert_object(bar.cog).is_not_null()
	for id in ["settings", "customisation", "stats", "credits"]:
		var p: Control = MenuCog.build_section(id, host)
		assert_object(p).override_failure_message(id).is_not_null()
		p.free()
	assert_object(MenuCog.build_section("nope", host)).is_null()


# ---------------------------------------------------------------- MM3

func test_mm3_title_rule_fades_to_both_ends_centred_under_the_wordmark() -> void:
	var mm := _menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var block := mm.find_child("TitleBlock", true, false) as Control
	var logo := block.find_child("Logo", false, false) as GiltLogo
	var rule := block.find_child("Rule", true, false) as GiltRule
	assert_bool(rule.fade_l).is_true()
	assert_bool(rule.fade_r).is_true()
	var lr := logo.get_global_rect()
	var mid := lr.position.x + logo.ink_width() / 2.0
	assert_float(rule.get_global_rect().get_center().x).is_equal_approx(mid, 1.0)


# ---------------------------------------------------------------- MM4

func test_mm4_items_are_larger() -> void:
	assert_int(MainMenu.ITEM_PX).is_greater_equal(28)
	var mm := _menu()
	for it in mm.menu_items():
		assert_int(it.title_px).is_equal(MainMenu.ITEM_PX)


# ---------------------------------------------------------------- MM5

func test_mm5_fan_cards_have_no_hover_highlight_and_take_no_pointer() -> void:
	var fan: MenuCardFan = auto_free(MenuCardFan.new())
	for c in fan.cards:
		assert_bool(c.auto_hover).is_false()
		assert_int(c.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func test_mm5_hovering_the_fan_splays_it_and_lifts_the_card_under_the_pointer() -> void:
	UIStyle.reduce_motion = true   # poses are taken at once
	var fan := MenuCardFan.new()
	_host().add_child(fan)
	fan.set_process(false)
	await get_tree().process_frame
	var rest := fan.holders.map(func(h): return [h.position, h.rotation])
	# Arrange: the pointer over the centre card.
	var centre: MenuCardFan.FanCard = fan.holders[2]
	var p: Vector2 = centre.get_global_transform() * (MenuCardFan.CARD / 2.0)
	# Act
	fan.update_pointer(p, 10.0)
	# Assert: splayed (side cards wider, centre higher), the centre card lifted to the front.
	assert_bool(fan.splayed).is_true()
	assert_object(fan.hovered).is_same(centre)
	assert_float(fan.holders[0].rotation).is_less(rest[0][1])
	assert_float(fan.holders[1].rotation).is_greater(rest[1][1])
	assert_float(fan.holders[2].position.y).is_less(rest[2][0].y)
	assert_int(centre.z_index).is_greater(fan.holders[0].z_index)
	# Off the fan: still splayed within CLOSE_DELAY, folded after it, back to the rest pose exactly.
	fan.update_pointer(Vector2(10, 10), 10.05)
	assert_bool(fan.splayed).is_true()
	assert_object(fan.hovered).is_null()
	fan.update_pointer(Vector2(10, 10), 10.05 + MenuCardFan.CLOSE_DELAY + 0.01)
	assert_bool(fan.splayed).is_false()
	for i in 3:
		assert_vector(fan.holders[i].position).is_equal_approx(rest[i][0], Vector2(0.01, 0.01))
		assert_float(fan.holders[i].rotation).is_equal_approx(rest[i][1], 0.0001)


func test_mm5_card_lifts_only_after_the_splay_has_started_moving_the_cards() -> void:
	# Owner (7 Dec 2026): entering over the right card used to lift it at once, so it flashed in front of
	# the centre card and then slid out from under the pointer. The lift now waits LIFT_DELAY after the
	# splay starts and goes to whichever card is under the pointer then.
	UIStyle.reduce_motion = false
	var fan := MenuCardFan.new()
	_host().add_child(fan)
	fan.set_process(false)
	await get_tree().process_frame
	var right: MenuCardFan.FanCard = fan.holders[1]
	var p: Vector2 = right.get_global_transform() * Vector2(MenuCardFan.CARD.x * 0.75, MenuCardFan.CARD.y * 0.9)
	var wait := UIStyle.dur(MenuCardFan.LIFT_DELAY)
	# Act: the pointer arrives over the right card.
	fan.update_pointer(p, 10.0)
	# Assert: the fan splays at once, but no card lifts or comes to the front yet.
	assert_bool(fan.splayed).is_true()
	assert_object(fan.hovered).is_null()
	for h in fan.holders:
		assert_int(h.z_index).is_equal(0)
	fan.update_pointer(p, 10.0 + wait * 0.5)
	assert_object(fan.hovered).is_null()
	# After the delay the card under the pointer (as the cards stand now) lifts.
	for h in fan.holders:
		h.splay_k = 1.0
	fan.update_pointer(p, 10.0 + wait + 0.001)
	assert_object(fan.hovered).is_same(fan.card_at(p))
	assert_object(fan.hovered).is_not_null()
	# Folding and coming back waits again.
	fan.set_splayed(false, true)
	fan.update_pointer(p, 20.0)
	assert_bool(fan.splayed).is_true()
	assert_object(fan.hovered).is_null()


func test_mm5_rest_pose_is_the_designs() -> void:
	# Turning about the bottom centre keeps the design's placement (top-left corner, turn about it).
	var fan: MenuCardFan = auto_free(MenuCardFan.new())
	for i in 3:
		var h: MenuCardFan.FanCard = fan.holders[i]
		var corner: Vector2 = h.get_transform() * Vector2.ZERO
		assert_vector(corner).is_equal_approx(MenuCardFan.PLACES[i][0], Vector2(0.01, 0.01))


func test_mm5_side_card_is_found_under_the_pointer() -> void:
	UIStyle.reduce_motion = true
	var fan := MenuCardFan.new()
	_host().add_child(fan)
	fan.set_process(false)
	await get_tree().process_frame
	var left: MenuCardFan.FanCard = fan.holders[0]
	var p: Vector2 = left.get_global_transform() * Vector2(60, 220)   # its uncovered left part
	assert_object(fan.card_at(p)).is_same(left)
	assert_object(fan.card_at(Vector2(5, 5))).is_null()


# ---------------------------------------------------------------- MM7

func test_mm7_line_button_is_muted_at_rest_and_eases_to_the_full_art_on_hover() -> void:
	var host := _host()
	var b := GiltButton.new("Continue series", "primary")
	host.add_child(b)
	b.size = b.custom_minimum_size
	await get_tree().process_frame
	assert_object(b.line_art).is_not_null()
	assert_bool(b.line_art.show_behind_parent).is_true()
	assert_float(float(b.line_art.param("hover"))).is_equal(0.0)
	var rest_col := b._label_color()
	b._set_hover(true)
	await get_tree().create_timer(GiltButton.HOVER_IN + 0.15).timeout
	await get_tree().process_frame
	assert_float(b.hover_k()).is_equal_approx(1.0, 0.001)
	assert_float(float(b.line_art.param("hover"))).is_equal_approx(1.0, 0.001)
	# The label brightens from the muted parchment to ivory.
	assert_float(b._label_color().get_luminance()).is_greater(rest_col.get_luminance())
	b._set_hover(false)
	await get_tree().create_timer(GiltButton.HOVER_OUT + 0.15).timeout
	await get_tree().process_frame
	assert_float(float(b.line_art.param("hover"))).is_equal_approx(0.0, 0.001)


func test_mm7_disabled_line_button_fades_and_other_kinds_have_no_art() -> void:
	var host := _host()
	var b := GiltButton.new("Start battle", "primary")
	b.disabled = true
	host.add_child(b)
	await get_tree().process_frame
	assert_float(float(b.line_art.param("alpha"))).is_less(1.0)
	var s := GiltButton.new("Cancel", "secondary")
	host.add_child(s)
	await get_tree().process_frame
	assert_object(s.line_art).is_null()


# ---------------------------------------------------------------- HG1, HG2

func test_hg1_hg2_host_panel_has_no_title_rule_and_says_start_battle() -> void:
	var mm := _menu()
	mm.pick("@host")
	var leaf := mm.page_view.find_child("Leaf_host_online", true, false) as MenuLeaf
	assert_bool(leaf.rule.visible).is_false()
	var start := mm.page_view.find_child("Start", true, false) as GiltButton
	assert_str(start.text).is_equal(MainMenu.HOST_START_TEXT)
	assert_str(MainMenu.HOST_START_TEXT).is_equal("Start duel")   # owner, 10 Dec 2026, batch b (#28): "start duel"


# ---------------------------------------------------------------- O30

func test_o30_cog_stays_lit_with_the_hand_cursor_while_its_menu_is_open() -> void:
	var mm := _menu()
	await get_tree().process_frame
	assert_bool(mm.cog.lit()).is_false()
	mm.cog.pressed.emit()
	assert_bool(mm.cog.held).is_true()
	assert_bool(mm.cog.lit()).is_true()
	var dd := mm.cog_menu
	var over_cog := dd.anchor_local.get_center()
	assert_int(dd.cursor_at(over_cog)).is_equal(Control.CURSOR_POINTING_HAND)
	assert_int(dd.cursor_at(Vector2(400, 600))).is_equal(Control.CURSOR_ARROW)
	dd.close()
	assert_bool(mm.cog.held).is_false()
	assert_bool(mm.cog.lit()).is_false()


func test_o30_choosing_a_row_releases_the_cog() -> void:
	var mm := _menu()
	mm.cog.pressed.emit()
	mm.cog_menu.rows[0].pressed.emit()
	assert_bool(mm.cog.held).is_false()


# ---------------------------------------------------------------- G1

func test_g1_no_bot_record_in_the_menus() -> void:
	var mm := _menu()
	mm.pick("@play")
	for n in mm.banners:
		var b := mm.banners[n] as GiltBanner
		assert_bool(b.footer.to_lower().contains("record")).override_failure_message(n).is_false()
