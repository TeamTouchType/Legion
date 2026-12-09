extends GdUnitTestSuite
## The Gilt UI kit (src/ui/gilt; UI redesign 5 Dec 2026): fonts, icons, and the behaviour of the reusable
## controls (select, segment button, check, slider, pips, modal, tags).


func test_fonts_resolve_with_tracking_and_weight() -> void:
	var h := Gilt.heading_font(4.0, 700)
	assert_object(h.base_font).is_not_null()
	assert_int(h.spacing_glyph).is_equal(4)
	assert_int(int(h.variation_opentype[Gilt.WGHT])).is_equal(700)
	assert_object(Gilt.heading_font(4.0, 700)).is_same(h)   # cached
	assert_str(Gilt.label_font().base_font.resource_path).is_equal(Gilt.FONT_CORMORANT_I)
	assert_str(Gilt.body_font().base_font.resource_path).is_equal(Gilt.FONT_GARAMOND)


func test_every_design_icon_loads() -> void:
	for n in ["x", "chevron-left", "chevron-down", "search", "coins", "gem", "settings", "layers", "sparkles", "skull",
			"infinity", "rotate-cw", "refresh-cw", "triangle-alert", "git-merge", "hourglass", "book-open", "menu",
			"eye", "crown", "sword", "_check_on", "_check_off", "sunrise", "user", "trophy"]:
		assert_object(Gilt.icon(n)).override_failure_message("icon %s" % n).is_not_null()
	assert_object(Gilt.icon("no-such-icon")).is_null()


func test_select_single_choice_emits_and_shows_the_item() -> void:
	var s: GiltSelect = auto_free(GiltSelect.new())
	s.add_item("Fullscreen", 0)
	s.add_item("Windowed", 1)
	assert_int(s.selected).is_equal(0)
	var got := []
	s.item_selected.connect(func(i): got.append(i))
	s._on_index(1)
	assert_int(s.selected).is_equal(1)
	assert_int(s.get_selected_id()).is_equal(1)
	assert_array(got).is_equal([1])
	assert_str(s._value_text()).is_equal("Windowed")


func test_select_multi_choice_toggles_ticks() -> void:
	var s: GiltSelect = auto_free(GiltSelect.new())
	s.multi = true
	s.summary = "All Categories"
	s.add_item("Unit", 10)
	s.add_item("Spell", 11)
	var got := []
	s.items_changed.connect(func(ids): got.append(ids))
	s._on_index(1)
	assert_array(s.checked_ids()).is_equal([11])
	s._on_index(0)
	assert_array(s.checked_ids()).is_equal([10, 11])
	assert_int(got.size()).is_equal(2)
	assert_str(s._value_text()).is_equal("All Categories")


func test_segment_button_toggles_and_sizes_to_its_label() -> void:
	var a: GiltButton = auto_free(GiltButton.segment("Best of 3", true))
	var b: GiltButton = auto_free(GiltButton.segment("Best of 3 games here"))
	assert_bool(a.toggle_mode).is_true()
	assert_bool(a.button_pressed).is_true()
	assert_bool(b.button_pressed).is_false()
	assert_float(b.custom_minimum_size.x).is_greater(a.custom_minimum_size.x)
	assert_float(a.custom_minimum_size.y).is_equal(40.0)


func test_primary_button_uses_the_banner_height() -> void:
	var p: GiltButton = auto_free(GiltButton.new("Host Lobby", "primary"))
	assert_float(p.custom_minimum_size.y).is_equal(57.0)
	assert_int(p.font_size).is_equal(18)


func test_check_toggles() -> void:
	var c: GiltCheck = auto_free(GiltCheck.new("Reduced motion", false))
	assert_bool(c.button_pressed).is_false()
	c.button_pressed = true
	assert_bool(c.button_pressed).is_true()
	assert_float(c.custom_minimum_size.x).is_greater(20.0)


func test_slider_sets_value_from_the_pointer() -> void:
	var s: GiltSlider = auto_free(GiltSlider.new(170))
	s.size = Vector2(170, 20)
	s._set_from(9.0 + 152.0 / 2.0)
	assert_float(s.value).is_equal_approx(0.5, 0.01)
	s._set_from(-50.0)
	assert_float(s.value).is_equal(0.0)


func test_pips_size_to_their_count() -> void:
	var p: GiltPips = auto_free(GiltPips.new(4, 3, 11.0, 6.0))
	assert_float(p.custom_minimum_size.x).is_equal(4 * 11.0 + 3 * 6.0)
	assert_int(p.filled).is_equal(3)


func test_modal_closes_and_frees() -> void:
	var host: Control = auto_free(Control.new())
	add_child(host)
	host.size = Vector2(1600, 1000)
	var m := GiltModal.new("Options", "Settings", Vector2(400, 300))
	var closed := [false]
	m.closed.connect(func(): closed[0] = true)
	m.open(host)
	await get_tree().process_frame
	assert_vector(m.panel.size).is_equal(Vector2(400, 300))
	assert_vector(m.panel.position).is_equal(Vector2(600, 350))
	m.close()
	await get_tree().create_timer(0.4).timeout
	assert_bool(closed[0]).is_true()
	assert_bool(is_instance_valid(m)).is_false()


func test_tag_sizes_to_text_and_icon() -> void:
	var a: GiltTag = auto_free(GiltTag.new("Unit"))
	var b: GiltTag = auto_free(GiltTag.new("Unit", "gem"))
	assert_float(b.custom_minimum_size.x).is_greater(a.custom_minimum_size.x)
	assert_float(a.custom_minimum_size.y).is_equal(24.0)


func test_profile_placeholders() -> void:
	# Owner, 5 Dec 2026: rank and collection shown with placeholder values (owner, 9 Dec 2026, batch 4: the
	# placeholder coins became the real gem count, GemBank).
	assert_str(PlayerProfile.RANK_TEXT).is_not_empty()
	assert_int(PlayerProfile.COLLECTED).is_greater(0)
	assert_str(PlayerProfile.display_name()).is_not_empty()
