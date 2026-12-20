extends GdUnitTestSuite
## The hud items of the owner's second list of 7 Dec 2026 (design/ui-feedback-2026-12-07b.md): B15 Card details is
## the left, default tab; B17 the phase button's lines pulse instead of a box; B20 no news dot on the Game log
## tab; B26 the bigger, tighter timer box with a looping hourglass; B27 the Fusion Summon button's can-act glow.

var _rm := false


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	SideTabs.reset_cache()
	var cf := ConfigFile.new()
	cf.load(SideTabs.settings_path())
	if cf.has_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY):
		cf.erase_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY)
	cf.save(SideTabs.settings_path())


func after_test() -> void:
	UIStyle.reduce_motion = _rm
	SideTabs.reset_cache()


func _tabs() -> SideTabs:
	var tabs := SideTabs.new(null)
	var col: VBoxContainer = auto_free(VBoxContainer.new())
	tabs.build(col)
	return tabs


# ---------------------------------------------------------------- B15

func test_card_details_is_the_left_tab_and_the_default() -> void:
	var tabs := _tabs()
	assert_str(tabs.strip.row.get_child(0).name).is_equal("Tab_" + SideTabs.DETAILS)
	assert_str(tabs.strip.row.get_child(1).name).is_equal("Tab_" + SideTabs.LOG)
	assert_str(SideTabs.load_chosen()).is_equal(SideTabs.DETAILS)
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)
	assert_int(tabs.visible_index(SideTabs.DETAILS)).is_equal(0)
	assert_int(tabs.visible_index(SideTabs.LOG)).is_equal(1)
	assert_float(tabs.strip.k).is_equal(0.0)            # the diamond sits under the left tab


func test_with_nothing_to_show_the_details_tab_stays() -> void:
	var tabs := _tabs()
	tabs.sync("card:3")
	tabs.sync("")
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)


func test_a_saved_log_choice_is_still_honoured() -> void:
	SideTabs.store_chosen(SideTabs.LOG)
	SideTabs.reset_cache()
	var tabs := _tabs()
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	assert_float(tabs.strip.k).is_equal(1.0)


func test_a_hidden_log_keeps_the_diamond_under_the_details() -> void:
	var tabs := _tabs()
	tabs.set_available(SideTabs.LOG, false)
	assert_int(tabs.visible_index(SideTabs.DETAILS)).is_equal(0)
	assert_float(tabs.strip.k).is_equal(0.0)


# ---------------------------------------------------------------- B20

func test_the_log_tab_never_draws_a_dot() -> void:
	var tabs := _tabs()
	tabs.choose(SideTabs.DETAILS)
	assert_bool(tabs.has_method("set_unread")).is_false()
	assert_bool((tabs.tabs[SideTabs.LOG] as SideTabs.SideTab).has_method("has_dot")).is_false()


# ---------------------------------------------------------------- B17

func test_pulse_is_a_line_glow_layer_not_a_box() -> void:
	var b: Button = auto_free(FieldButton.primary("Go to Battle"))
	add_child(b)
	b.size = Vector2(300, 52)
	FieldButton.set_pulse(b, true)
	var p := b.get_node_or_null(^"LinePulse") as FieldButton.LinePulse
	assert_object(p).is_not_null()
	assert_bool(FieldButton.pulsing(b)).is_true()
	assert_bool(p.show_behind_parent).is_true()          # behind the label, over the line art
	assert_int(p.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_str((p.material as ShaderMaterial).shader.resource_path).is_equal(FieldButton.LinePulse.SHADER)
	FieldButton.set_pulse(b, false)
	assert_bool(FieldButton.pulsing(b)).is_false()


func test_pulse_breathes_slowly_between_dim_and_bright() -> void:
	assert_float(FieldButton.LinePulse.breath(0.0)).is_equal_approx(0.0, 0.0001)
	assert_float(FieldButton.LinePulse.breath(FieldButton.LinePulse.PERIOD / 2.0)).is_equal_approx(1.0, 0.0001)
	assert_float(FieldButton.LinePulse.PERIOD).is_greater_equal(1.8)            # a slow breath
	assert_float(FieldButton.LinePulse.MAX_GLOW - FieldButton.LinePulse.MIN_GLOW).is_greater(0.7)   # quite noticeable


func test_reduce_motion_holds_a_steady_bright_glow() -> void:
	UIStyle.reduce_motion = true
	var b: Button = auto_free(FieldButton.primary("Go to Battle"))
	add_child(b)
	FieldButton.set_pulse(b, true)
	await await_idle_frame()
	var p := b.get_node(^"LinePulse") as FieldButton.LinePulse
	assert_float(float(p.param("glow"))).is_equal_approx(FieldButton.LinePulse.STEADY_GLOW, 0.001)
	assert_bool(p.is_processing()).is_false()


func test_a_button_that_never_pulsed_has_no_pulse_layer() -> void:
	var b: Button = auto_free(FieldButton.primary("Go to Battle"))
	FieldButton.set_pulse(b, false)
	assert_object(b.get_node_or_null(^"LinePulse")).is_null()


func test_sidebar_cue_pulses_the_lines_and_draws_no_rim() -> void:
	var sb := GameSidebar.new(null)
	sb.phase_btn = auto_free(FieldButton.primary("Go to Battle"))
	sb.set_cta(true)
	assert_bool(sb.cta_on).is_true()
	assert_bool(FieldButton.pulsing(sb.phase_btn)).is_true()
	assert_array(sb.phase_btn.find_children("*", "CtaCue", true, false)).is_empty()
	sb.set_cta(false)
	assert_bool(FieldButton.pulsing(sb.phase_btn)).is_false()


# ---------------------------------------------------------------- B26

func test_the_glass_loops_on_its_own_every_few_seconds() -> void:
	var g := DuelClock.Glass.new()
	g.advance(0, 1, 0.0)
	var flips := 0
	var ms := 0
	# Twelve seconds of running time in 50 ms frames, all on one turn.
	while ms < 12000:
		ms += 50
		if g.advance(ms, 1, 0.05):
			flips += 1
			assert_bool(g.turn_flip).is_false()            # the loop's flip is silent
	assert_int(flips).is_greater_equal(2)
	assert_int(DuelClock.Glass.DRAIN_MS + DuelClock.Glass.EMPTY_HOLD_MS + int(DuelClock.Glass.FLIP_S * 1000.0)).is_less(7000)


func test_reduce_motion_keeps_the_glass_still() -> void:
	UIStyle.reduce_motion = true
	var now := [0]
	var clk := DuelClock.new()
	clk.now_ms = func() -> int: return now[0]
	clk.observe({"match": {"turn": 1}})
	var view: DuelClockView = auto_free(DuelClockView.new())
	add_child(view)
	view.set_clock(clk)
	await await_idle_frame()
	now[0] = 3000
	for i in 3:
		await await_idle_frame()
	assert_float(clk.glass.top).is_equal(1.0)
	assert_bool(clk.glass.turning()).is_false()


func test_timer_box_is_bigger_inside_with_little_padding() -> void:
	# B26: the hourglass, the turn time and the caption grew; the box keeps a small margin round them.
	assert_float(DuelClockView.HG_SCALE).is_greater(1.0)
	assert_int(DuelClockView.TIME_PX).is_greater_equal(20)
	var glass_h := 2.0 * (DuelClockView.HG_HH + 1.6) * DuelClockView.HG_SCALE
	assert_float(DuelClockView.H - glass_h).is_less_equal(22.0)
	assert_int(GameSidebar.TURN_TITLE_PX).is_greater(22)
	assert_float(GameSidebar.TURN_PAD).is_less(18.0)


# ---------------------------------------------------------------- B27

func test_can_act_rim_is_a_click_through_overlay() -> void:
	var r: Control = auto_free(GamePileList.CanActRim.new())
	assert_int(r.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_float(r.anchor_right).is_equal(1.0)
	assert_float(r.anchor_bottom).is_equal(1.0)


func test_timer_turn_time_is_smaller_and_its_caption_line_bigger() -> void:
	# Owner (7 Dec 2026, later): the big turn time a bit smaller, the "turn" caption and game time under it bigger.
	assert_int(DuelClockView.TIME_PX).is_less(24)
	assert_int(DuelClockView.CAP_PX).is_greater(12)
	assert_float(DuelClockView.CAP_ICON).is_greater(10.0)
	# The caption line ("turn", the clock, a long game time) still fits right of the hourglass.
	var cap := Gilt.label_font(1.0)
	var line := cap.get_string_size("turn", HORIZONTAL_ALIGNMENT_LEFT, -1, DuelClockView.CAP_PX).x + 8.0 \
		+ DuelClockView.CAP_ICON + 4.0 + cap.get_string_size("1:23:45", HORIZONTAL_ALIGNMENT_LEFT, -1, DuelClockView.CAP_PX).x
	var room := DuelClockView.W - DuelClockView.RIGHT_PAD - (DuelClockView.HG_X + (DuelClockView.HG_HW + 2.0) * DuelClockView.HG_SCALE)
	assert_float(line).is_less(room)
	# The time and the caption stay inside the box's height.
	var big := Gilt.heading_font(2.0, 600)
	assert_float(big.get_ascent(DuelClockView.TIME_PX) * 0.72 + DuelClockView.CAP_GAP + cap.get_descent(DuelClockView.CAP_PX)).is_less(DuelClockView.H - 8.0)
