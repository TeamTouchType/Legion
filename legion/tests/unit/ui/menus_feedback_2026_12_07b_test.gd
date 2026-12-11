extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list, on the menus (design/ui-feedback-2026-12-07b.md): B9 the Play
## screen banners unfurl on hover (the rod holds still, the cloth lengthens, the tint brightens), B10 the
## Gilt line button's label rests at the old hover colour and goes almost white on hover, B11 larger click
## areas with the same look (top bar back crumb, settings cog, Collection tabs, the menu pages' crumb),
## B12 a bigger identity foot, B13 the main menu item's wash grows from the left edge, B14 the cursor
## tilts about its tip while the left button is held. Uses its own saves directory; writes no settings.

const SAVES := "user://test_saves_menus_1207b"
const PREFS := "user://test_cursor_menus_1207b.cfg"

var _saved_dir := ""
var _motion := false


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	SteamBridge.fake_friends = []
	_motion = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])
	CursorSkin.uninstall()
	CursorSkin.settings_path_override = PREFS


func after_test() -> void:
	SeriesStore.DIR = _saved_dir
	SteamBridge.fake_friends = []
	UIStyle.reduce_motion = _motion
	CursorSkin.uninstall()
	CursorSkin.settings_path_override = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFS))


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


# ---------------------------------------------------------------- B9

func test_b9_a_hot_banner_lengthens_its_cloth_instead_of_rising() -> void:
	var b: GiltBanner = auto_free(GiltBanner.new("Steam", "Online", null, "globe", "Host or join.", "", Gilt.GOLD))
	assert_float(b.cloth_length()).is_equal(GiltBanner.CLOTH_LEN)
	b.set_hot(true)
	assert_float(b.lift).is_equal(1.0)
	assert_float(b.cloth_length()).is_equal(GiltBanner.CLOTH_LEN + GiltBanner.UNFURL)
	assert_float(GiltBanner.UNFURL).is_greater(0.0)
	# No rise any more: the rod's place is the rest one.
	assert_bool((b.get_script() as Script).get_script_constant_map().has("RISE")).is_false()
	b.set_hot(false)
	assert_float(b.cloth_length()).is_equal(GiltBanner.CLOTH_LEN)


func test_b9_the_hot_banner_tint_and_glow_are_brighter_than_before() -> void:
	# Before B9 the hot tint topped at 33 % (low end 3 %) and the glow at 33 %.
	assert_float(GiltBanner.TINT_TOP.y).is_greater(0.333)
	assert_float(GiltBanner.TINT_LOW.y).is_greater(0.031)
	assert_float(GiltBanner.GLOW).is_greater(0.33)
	# Hovered stays clearly brighter than at rest.
	assert_float(GiltBanner.TINT_TOP.y - GiltBanner.TINT_TOP.x).is_greater(0.1)


func test_banners_at_rest_are_brighter_than_before() -> void:
	# Owner (7 Dec 2026): the Play / Online banners were too muted at rest (78 % lit, tint 18.8 % / 3.1 %).
	assert_float(GiltBanner.REST_ALPHA).is_greater(0.78)
	assert_float(GiltBanner.REST_ALPHA).is_less(1.0)
	assert_float(GiltBanner.TINT_TOP.x).is_greater(0.188)
	assert_float(GiltBanner.TINT_LOW.x).is_greater(0.031)
	assert_float(GiltBanner.TINT_LOW.x).is_less(GiltBanner.TINT_LOW.y)


func test_b9_hovering_eases_the_unfurl_in_the_tree() -> void:
	var host := _host()
	var b := GiltBanner.new("Steam", "Online", null, "globe", "Host or join.", "", Gilt.GOLD)
	host.add_child(b)
	b.set_hot(true)
	await get_tree().process_frame
	assert_float(b.lift).is_less(1.0)
	await get_tree().create_timer(GiltBanner.UNFURL_IN + 0.15).timeout
	assert_float(b.lift).is_equal_approx(1.0, 0.001)


# ---------------------------------------------------------------- B10

func test_b10_line_button_label_rests_at_the_old_hover_colour_and_goes_almost_white() -> void:
	var old_hover := Gilt.IVORY.lerp(Gilt.GOLD_L, 0.2)
	var rest := GiltButton.line_label_color(0.0)
	assert_float(Vector3(rest.r - old_hover.r, rest.g - old_hover.g, rest.b - old_hover.b).length()).is_less(0.002)
	var hot := GiltButton.line_label_color(1.0)
	assert_float(hot.get_luminance()).is_greater(0.95)
	assert_float(minf(hot.r, minf(hot.g, hot.b))).is_greater(0.9)
	var host := _host()
	var b := GiltButton.new("Continue series", "primary")
	host.add_child(b)
	await get_tree().process_frame
	assert_bool(b._label_color().is_equal_approx(GiltButton.REST_LABEL)).is_true()
	b._set_hover(true)
	await get_tree().create_timer(GiltButton.HOVER_IN + 0.15).timeout
	assert_bool(b._label_color().is_equal_approx(GiltButton.HOVER_LABEL)).is_true()


# ---------------------------------------------------------------- B11

func test_b11_top_bar_back_crumb_takes_clicks_from_the_bars_full_height() -> void:
	var host := _host()
	var bar := GiltTopBar.new("Main menu", "", true)
	host.add_child(bar)
	bar.size = Vector2(1600, GiltTopBar.H)
	await get_tree().process_frame
	var back := bar.back_button
	# Same look: the crumb keeps its size.
	assert_float(back.size.y).is_equal(back.custom_minimum_size.y)
	# The bar's top and bottom edges, and left of the chevron, are the crumb's.
	var top := back.get_global_transform().affine_inverse() * Vector2(back.global_position.x + 10, 1)
	var bottom := back.get_global_transform().affine_inverse() * Vector2(back.global_position.x + 10, GiltTopBar.H - 1)
	assert_bool(back._has_point(top)).is_true()
	assert_bool(back._has_point(bottom)).is_true()
	assert_bool(back._has_point(Vector2(-16, back.size.y / 2.0))).is_true()
	assert_bool(back._has_point(Vector2(-30, back.size.y / 2.0))).is_false()


func test_b11_the_cog_looks_the_same_and_takes_a_larger_area() -> void:
	var cog: MenuCog = auto_free(MenuCog.new())
	cog.size = cog.custom_minimum_size
	assert_float(cog.size.x).is_equal(GiltIconButton.RING_D)   # #24 (owner, 11 Dec 2026): in its round container
	assert_bool(cog._has_point(Vector2(-12, -16))).is_true()
	assert_bool(cog._has_point(cog.size + Vector2(12, 16))).is_true()
	assert_bool(cog._has_point(Vector2(-20, 0))).is_false()
	# 56 x 64 px or more.
	assert_float(cog.size.x + 2.0 * MenuCog.HIT.x).is_greater_equal(56.0)
	assert_float(cog.size.y + 2.0 * MenuCog.HIT.y).is_greater_equal(64.0)


func test_b11_the_cog_is_hovered_from_its_larger_area() -> void:
	var host := _host()
	var bar := GiltTopBar.new("Main menu", "", true)
	host.add_child(bar)
	bar.size = Vector2(1600, GiltTopBar.H)
	await get_tree().process_frame
	await get_tree().process_frame
	var cog := bar.cog
	var p := cog.get_global_rect().position + Vector2(-8, -12)
	assert_bool(cog.get_global_rect().has_point(p)).is_false()
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	get_viewport().push_input(e, true)
	await get_tree().process_frame
	assert_object(get_viewport().gui_get_hovered_control()).is_same(cog)
	assert_bool(cog.lit()).is_true()


func test_b11_collection_tabs_take_the_bars_height_and_half_the_gap() -> void:
	var host := _host()
	var bar := CollectionUi.frame(host, CollectionUi.TAB_DECKS)
	bar.size = Vector2(1600, GiltTopBar.H)
	await get_tree().process_frame
	await get_tree().process_frame
	for t in bar.tabs:
		assert_object(t.hit_margin).is_equal(GiltTopBar.TAB_HIT)
		var top := t.get_global_transform().affine_inverse() * Vector2(t.global_position.x + 4, 1)
		assert_bool(t._has_point(top)).is_true()
		assert_bool(t._has_point(Vector2(-20, t.size.y / 2.0))).is_true()
	# The two tabs' areas do not overlap.
	var a := bar.tabs[0].get_global_rect().grow_individual(GiltTopBar.TAB_HIT.x, 0, GiltTopBar.TAB_HIT.x, 0)
	var b := bar.tabs[1].get_global_rect().grow_individual(GiltTopBar.TAB_HIT.x, 0, GiltTopBar.TAB_HIT.x, 0)
	assert_bool(a.intersects(b)).is_false()


func test_b11_the_menu_pages_crumb_takes_a_larger_area() -> void:
	var p: MenuPage = auto_free(MenuPage.new("Online", "Play"))
	p.crumb.size = p.crumb.custom_minimum_size
	assert_bool(p.crumb._has_point(Vector2(-14, -10))).is_true()
	assert_bool(p.crumb._has_point(Vector2(p.crumb.size.x + 14, p.crumb.size.y + 10))).is_true()


# ---------------------------------------------------------------- B12

func test_b12_identity_foot_is_a_bit_bigger() -> void:
	assert_int(MainMenu.IDENTITY_PX).is_greater(13)
	var box: VBoxContainer = auto_free(MainMenu.identity_block())
	for c in box.get_children():
		assert_int((c as Label).get_theme_font_size("font_size")).is_equal(MainMenu.IDENTITY_PX)


func test_b12_main_menu_foot_last_line_sits_at_the_foot_position() -> void:
	var mm := _menu()
	await get_tree().process_frame
	var foot := mm.find_child("IdentityBlock", true, false) as VBoxContainer
	assert_object(foot).is_not_null()
	var last := foot.get_child(foot.get_child_count() - 1) as Control
	assert_float(foot.position.y + last.position.y).is_equal_approx(MainMenu.FOOT_POS.y, 1.0)


# ---------------------------------------------------------------- B13

func test_b13_menu_item_wash_grows_from_the_left_edge_and_shrinks_back() -> void:
	var mm := _menu()
	await get_tree().process_frame
	for i in 4:
		await get_tree().process_frame   # past the menu's first heavy frames
	var mi: MenuItem = mm.menu_items()[0]
	assert_bool(mi.grow_wash).is_true()
	assert_float(mi.wash_width_k()).is_equal(0.0)
	mi.mouse_entered.emit()
	await get_tree().process_frame
	var early := mi.wash_width_k()
	assert_float(early).is_greater(0.0)
	assert_float(early).is_less(0.6)
	await get_tree().create_timer(GiltNavItem.WASH_GROW * 0.5).timeout
	var mid := mi.wash_width_k()
	assert_float(mid).is_greater(early)
	await get_tree().create_timer(GiltNavItem.WASH_GROW * 0.5 + 0.1).timeout
	assert_float(mi.wash_width_k()).is_equal_approx(1.0, 0.001)
	mi.mouse_exited.emit()
	await get_tree().process_frame
	assert_float(mi.wash_width_k()).is_less(1.0)
	await get_tree().create_timer(GiltNavItem.WASH_GROW + 0.1).timeout
	assert_float(mi.wash_width_k()).is_equal(0.0)


func test_b13_reduce_motion_shows_the_full_wash_at_once() -> void:
	UIStyle.reduce_motion = true
	var mm := _menu()
	await get_tree().process_frame
	var mi: MenuItem = mm.menu_items()[0]
	mi.mouse_entered.emit()
	assert_float(mi.wash_width_k()).is_equal(1.0)
	mi.mouse_exited.emit()
	assert_float(mi.wash_width_k()).is_equal(0.0)


func test_b13_other_nav_items_keep_their_full_width_fade() -> void:
	var n: GiltNavItem = auto_free(GiltNavItem.new("Settings"))
	assert_bool(n.grow_wash).is_false()
	n.active = true
	assert_float(n.wash_width_k()).is_equal(1.0)


# ---------------------------------------------------------------- B14

func test_b14_pressing_eases_the_cursor_to_its_tilt_and_holds_it() -> void:
	CursorSkin.force_size(28)
	assert_str(String(CursorSkin.applied()[Input.CURSOR_ARROW])).is_equal("normal@28")
	CursorSkin.set_pressed(true)
	CursorSkin.tick(CursorSkin.PRESS_IN * 0.3)
	assert_float(CursorSkin.press_k()).is_greater(0.0)
	assert_float(CursorSkin.press_k()).is_less(1.0)
	CursorSkin.tick(CursorSkin.PRESS_IN)
	assert_float(CursorSkin.press_k()).is_equal(1.0)
	assert_int(CursorSkin.press_step()).is_equal(CursorSkin.PRESS_STEPS)
	assert_str(String(CursorSkin.applied()[Input.CURSOR_ARROW])).is_equal("normal@28r%d" % CursorSkin.PRESS_STEPS)
	# Held: it stays tilted however long.
	CursorSkin.tick(2.0)
	assert_int(CursorSkin.press_step()).is_equal(CursorSkin.PRESS_STEPS)
	# Other shapes are not touched.
	assert_str(String(CursorSkin.applied()[Input.CURSOR_POINTING_HAND])).is_equal("pointer@28")


func test_b14_releasing_eases_it_back_upright() -> void:
	CursorSkin.force_size(28)
	CursorSkin.set_pressed(true)
	CursorSkin.tick(1.0)
	CursorSkin.set_pressed(false)
	CursorSkin.tick(CursorSkin.PRESS_OUT * 0.2)
	assert_float(CursorSkin.press_k()).is_greater(0.0)
	assert_float(CursorSkin.press_k()).is_less(1.0)
	CursorSkin.tick(CursorSkin.PRESS_OUT)
	assert_float(CursorSkin.press_k()).is_equal(0.0)
	assert_int(CursorSkin.press_step()).is_equal(0)
	assert_str(String(CursorSkin.applied()[Input.CURSOR_ARROW])).is_equal("normal@28")


func test_b14_reduce_motion_snaps_the_tilt() -> void:
	UIStyle.reduce_motion = true
	CursorSkin.force_size(28)
	CursorSkin.set_pressed(true)
	assert_int(CursorSkin.press_step()).is_equal(CursorSkin.PRESS_STEPS)
	CursorSkin.set_pressed(false)
	assert_int(CursorSkin.press_step()).is_equal(0)


func test_b14_a_mode_tilts_too_and_the_shown_shape_follows() -> void:
	CursorSkin.force_size(28)
	CursorSkin.set_mode(&"knife")
	CursorSkin.set_press_shape(Input.CURSOR_POINTING_HAND)
	CursorSkin.set_pressed(true)
	CursorSkin.tick(1.0)
	assert_str(String(CursorSkin.applied()[Input.CURSOR_POINTING_HAND])).is_equal("knife@28r%d" % CursorSkin.PRESS_STEPS)
	assert_str(String(CursorSkin.applied()[Input.CURSOR_ARROW])).is_equal("knife@28")


func test_b14_the_setting_off_shows_the_system_cursor_while_pressed() -> void:
	CursorSkin.force_size(28)
	CursorSkin.set_enabled(false)
	CursorSkin.set_pressed(true)
	CursorSkin.tick(1.0)
	assert_str(String(CursorSkin.applied().get(Input.CURSOR_ARROW, ""))).is_equal("")


func test_b14_the_tilt_turns_about_the_tip() -> void:
	# The hotspot pixel (the tip) is drawn art in every tilted frame, at every size, for every art.
	for key in CursorSkin.ART:
		for n in [24, 28, 48, 72]:
			var f := CursorSkin.tilted(key, n, CursorSkin.PRESS_STEPS)
			assert_bool(f.is_empty()).is_false()
			var img: Image = (f["tex"] as Texture2D).get_image()
			var h: Vector2i = f["hot"]
			assert_bool(Rect2i(Vector2i.ZERO, img.get_size()).has_point(h)).is_true()
			assert_float(img.get_pixelv(h).a).override_failure_message("%s_%d tilted tip %s is transparent" % [key, n, h]).is_greater(0.3)
			assert_int(img.get_width()).is_less_equal(256)


func test_b14_rotate_about_keeps_the_pivot_on_its_pixel() -> void:
	# A single opaque pixel at the pivot stays at the new hotspot; the canvas grows to hold the corners.
	var src := Image.create_empty(20, 20, false, Image.FORMAT_RGBA8)
	src.set_pixel(3, 3, Color.WHITE)
	var r := CursorSkin.rotate_about(src, Vector2i(3, 3), -12.0)
	var img: Image = r["image"]
	var h: Vector2i = r["hot"]
	assert_float(img.get_pixelv(h).a).is_greater(0.9)
	assert_int(img.get_width()).is_greater(20)
	var same := CursorSkin.rotate_about(src, Vector2i(3, 3), 0.0)
	assert_object(same["hot"]).is_equal(Vector2i(3, 3))
	assert_int((same["image"] as Image).get_width()).is_equal(20)


func test_b14_install_adds_the_press_driver_and_uninstall_removes_it() -> void:
	CursorSkin.install()
	await get_tree().process_frame
	var d := get_tree().root.get_node_or_null("CursorPress")
	assert_object(d).is_not_null()
	CursorSkin.uninstall()
	await get_tree().process_frame
	assert_bool(is_instance_valid(d) and d.is_inside_tree()).is_false()
