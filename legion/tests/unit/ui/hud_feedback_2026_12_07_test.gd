extends GdUnitTestSuite
## The hud items of the owner's 7 Dec 2026 feedback (design/ui-feedback-2026-12-07.md): F4 the empty gem of a
## spent AP, F7 the log / details tabs, F10 the 3D HP vial with one number, O2 the result centred on the
## window, O3 the phase track as an indicator, O8 the slower Fusion set piece, O18 the duel controls as wide
## as the plate, O26 the Eternal mark on the attack arrow, O30 the top buttons' hover while the menu is open,
## O31 the series page's chat tool without a ring.


func before_test() -> void:
	SideTabs.reset_cache()
	var cf := ConfigFile.new()
	cf.load(SideTabs.settings_path())
	if cf.has_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY):
		cf.erase_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY)
	cf.save(SideTabs.settings_path())


func after_test() -> void:
	SideTabs.reset_cache()


# ---------------------------------------------------------------- F4

## Records the gems the row draws instead of drawing them.
class GemProbe extends ApGemRow:
	var gold: Array = []
	var empty: Array = []

	func _draw_gold_gem(_c: Vector2, _s: float, alpha: float, _glow: float) -> void:
		gold.append(alpha)

	func _draw_empty_gem(_c: Vector2, _s: float, alpha: float) -> void:
		empty.append(alpha)


func test_spent_ap_draws_the_owners_empty_gem_not_a_dim_gold_gem() -> void:
	# Arrange: 2 of 6 AP left.
	var g: GemProbe = auto_free(GemProbe.new())
	g.set_values(2, 6, 6, true)
	# Act
	g._draw()
	# Assert: two lit gold gems, four empty gems at full opacity (before: six gold gems, four at 30 %).
	assert_array(g.gold).is_equal([1.0, 1.0])
	assert_array(g.empty).is_equal([1.0, 1.0, 1.0, 1.0])


func test_empty_gem_art_is_imported_with_the_card_parts() -> void:
	assert_bool(ResourceLoader.exists("res://assets/art/card_parts/empty_cost_gem.png")).is_true()
	assert_object(ApGemRow.empty_texture()).is_not_null()
	var t := ApGemRow.empty_texture()
	var gold := Gilt.part("cost_gem")
	# The same proportions as the gold gem, so the two line up in one slot.
	assert_float(float(t.get_width()) / t.get_height()).is_equal_approx(float(gold.get_width()) / gold.get_height(), 0.03)


func test_idle_sockets_before_the_first_turn_are_empty_gems() -> void:
	var g: GemProbe = auto_free(GemProbe.new())
	g.set_values(0, 0, 0, true)
	g._draw()
	assert_array(g.gold).is_empty()
	assert_int(g.empty.size()).is_equal(ApGemRow.IDLE_SLOTS)


# ---------------------------------------------------------------- F10

func test_vial_prints_the_current_health_alone() -> void:
	assert_str(HpVial.number_label(47.0)).is_equal("47")
	assert_str(HpVial.number_label(47.4)).not_contains("/")
	assert_str(HpVial.number_label(-3.0)).is_equal("0")


func test_vial_is_the_shaded_3d_bar_again() -> void:
	var v: HpVial = auto_free(HpVial.new())
	var shaded := false
	for c in v.get_children(true):
		if c is Control and (c as Control).material is ShaderMaterial:
			shaded = ((c as Control).material as ShaderMaterial).shader == HpVial.SHADER
	assert_bool(shaded).is_true()
	assert_float(HpVial.VIAL_SIZE.y).is_greater_equal(28.0)


# ---------------------------------------------------------------- O18

func test_duel_controls_are_exactly_the_plate_width() -> void:
	assert_float(DuelControls.plate_width()).is_equal(PlayerPlate.PLATE_W)
	assert_float(DuelControls.block_size().x).is_equal(PlayerPlate.PLATE_W)
	# Every label still fits at the stepped size.
	assert_float(DuelControls.label_need(DuelControls.label_px())).is_less_equal(PlayerPlate.PLATE_W)
	var dc: DuelControls = auto_free(DuelControls.new())
	assert_float(dc.sacrifice_btn.size.x).is_equal(PlayerPlate.PLATE_W)
	assert_float(dc.prompts_btn.size.x).is_equal(PlayerPlate.PLATE_W)



func test_duel_control_labels_are_bigger_and_still_fit() -> void:
	# Owner (7 Dec 2026): the Sacrifice Unit and Trap Prompts labels bigger (they showed at 11 px).
	assert_int(DuelControls.label_px()).is_greater_equal(14)
	assert_float(DuelControls.label_need(DuelControls.label_px())).is_less_equal(PlayerPlate.PLATE_W)
	var dc: DuelControls = auto_free(DuelControls.new())
	for b in [dc.sacrifice_btn, dc.prompts_btn]:
		assert_int(b.get_theme_font_size("font_size")).is_equal(DuelControls.label_px())
		assert_object(b.get_theme_font("font")).is_same(GameActionRow.ActionButton.plain_label_font())


# ---------------------------------------------------------------- O3

func test_phase_track_is_an_indicator_not_buttons() -> void:
	var p: PhasePips = auto_free(PhasePips.new())
	assert_int(p.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int(p.mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)
	p.size = Vector2(270, 34)
	# Three nodes on one rail, each centred in its third.
	for i in 3:
		assert_float(p.node_pos(i).y).is_equal(PhasePips.RAIL_Y)
		assert_float(p.node_pos(i).x).is_equal_approx(p._rect(i).get_center().x, 0.01)


# ---------------------------------------------------------------- O26

func test_eternal_defender_is_read_from_the_card_view() -> void:
	assert_bool(GameCombatPreview.has_eternal({"statuses": {"eternal": 1}})).is_true()
	assert_bool(GameCombatPreview.has_eternal({"statuses": {"burn": 2}})).is_false()
	assert_bool(GameCombatPreview.has_eternal({})).is_false()


func test_arrow_shows_the_eternal_symbol_instead_of_the_even_mark() -> void:
	var ar: ArrowLayer = auto_free(ArrowLayer.new())
	ar.verdict = "neutral"
	assert_bool(ar.shows_eternal()).is_false()
	ar.eternal = true
	assert_bool(ar.shows_eternal()).is_true()
	assert_object(CardStatusIcons.badge("eternal")).is_not_null()
	# Owner, 10 Dec 2026: a favourable verdict on a defender that survives shows the badge too; ✕ keeps its mark.
	ar.verdict = "good"
	assert_bool(ar.shows_eternal()).is_true()
	for v in ["bad", ""]:
		ar.verdict = v
		assert_bool(ar.shows_eternal()).is_false()


# ---------------------------------------------------------------- O2

## A screen whose play field is the left part of the window (as the match screen's).
class FieldScreen extends Control:
	func board_global_rect() -> Rect2:
		return Rect2(Vector2(300, 0), Vector2(900, 1000))


func test_result_centres_on_the_whole_window_not_the_field() -> void:
	var screen: FieldScreen = auto_free(FieldScreen.new())
	add_child(screen)
	screen.position = Vector2.ZERO
	screen.size = Vector2(1600, 1000)
	assert_object(FxGameEnd.field_rect(screen)).is_equal(FxGameEnd.veil_rect(screen))
	assert_float(FxGameEnd.field_rect(screen).get_center().x).is_equal(800.0)
	remove_child(screen)


# ---------------------------------------------------------------- O8

func test_fusion_builds_as_long_as_the_other_set_pieces() -> void:
	assert_float(float(FxSummon.CLIMAX["fusion"])).is_greater_equal(float(FxSummon.CLIMAX["spirit"]))
	assert_float(float(FxSummon.LEN["fusion"])).is_greater_equal(float(FxSummon.LEN["spirit"]))
	assert_float(float(FxSummon.LEN["fusion"])).is_less_equal(float(FxSummon.LEN["arcane"]))
	# The charge cue still peaks on the climax: it starts that much later (7 Dec layered riser: crest 0.93 s in).
	assert_float(FxSummon.charge_delay("fusion")).is_equal_approx(float(FxSummon.CLIMAX["fusion"]) - 0.93, 0.001)
	assert_float(FxSummon.charge_delay("arcane")).is_equal(0.0)


# ---------------------------------------------------------------- O30

func test_open_menu_catcher_shows_the_hand_over_the_top_buttons() -> void:
	# Arrange: a top-right button under the open menu's full-window catcher.
	var root: Control = auto_free(Control.new())
	add_child(root)
	root.size = Vector2(1600, 1000)
	var b := Button.new()
	root.add_child(b)
	b.position = Vector2(1200, 24)
	b.size = Vector2(38, 38)
	var c := GameMenu.OutsideCatcher.new()
	root.add_child(c)
	c.size = root.size
	c.passes = func() -> Array: return [b]
	# Act / Assert: the hand over the button, the arrow elsewhere (before: the arrow everywhere).
	assert_int(c.cursor_at(Vector2(1219, 43))).is_equal(Control.CURSOR_POINTING_HAND)
	assert_int(c.cursor_at(Vector2(600, 500))).is_equal(Control.CURSOR_ARROW)
	b.visible = false
	assert_int(c.cursor_at(Vector2(1219, 43))).is_equal(Control.CURSOR_ARROW)
	remove_child(root)


func test_a_popups_button_stays_lit_while_it_is_open() -> void:
	# A Gilt tool button (Menu, Chat) wears its hover look while held, and gets its own look back after.
	var b: Button = auto_free(FieldButton.tool("menu"))
	var rest := b.get_theme_stylebox("normal")
	GameMenu.hold_lit(b, true)
	assert_bool(GameMenu.is_held(b)).is_true()
	assert_object(b.get_theme_stylebox("normal")).is_same(b.get_theme_stylebox("hover"))
	assert_object(b.get_theme_color("icon_normal_color")).is_equal(b.get_theme_color("icon_hover_color"))
	GameMenu.hold_lit(b, false)
	assert_bool(GameMenu.is_held(b)).is_false()
	assert_object(b.get_theme_stylebox("normal")).is_same(rest)
	# A GiltIconButton (the series page's cog) through its own `held`.
	var cog: GiltIconButton = auto_free(GiltIconButton.new("settings"))
	GameMenu.hold_lit(cog, true)
	assert_bool(cog.lit()).is_true()
	GameMenu.hold_lit(cog, false)
	assert_bool(cog.lit()).is_false()


# ---------------------------------------------------------------- O31

func test_series_page_chat_tool_is_a_bare_icon_like_the_cog() -> void:
	var t: GameChat.PageTool = auto_free(GameChat.PageTool.new(null))
	assert_object(t).is_instanceof(GiltIconButton)
	var o: Object = t
	assert_bool(o is GiltRoundButton).is_false()   # no ring (the GameSeriesOverlay.ChatTool had one)
	assert_float(t.px).is_equal(SeriesPage.COG_PX)
	assert_int(t.unread()).is_equal(0)


# ---------------------------------------------------------------- F7

func _tabs() -> SideTabs:
	var tabs := SideTabs.new(null)
	var col: VBoxContainer = auto_free(VBoxContainer.new())
	tabs.build(col)
	return tabs


func test_log_and_details_are_two_tabs_of_one_panel() -> void:
	var tabs := _tabs()
	assert_int(tabs.tabs.size()).is_equal(2)
	assert_str((tabs.tabs[SideTabs.LOG] as GiltTab).text).is_equal("GAME LOG")
	assert_str((tabs.tabs[SideTabs.DETAILS] as GiltTab).text).is_equal("CARD DETAILS")
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)   # B15 (second list, 7 Dec): Card details by default
	assert_bool(tabs.page(SideTabs.DETAILS).visible).is_true()
	assert_bool(tabs.page(SideTabs.LOG).visible).is_false()


func test_a_card_to_read_brings_the_details_forward_and_back() -> void:
	var tabs := _tabs()
	tabs.choose(SideTabs.LOG)                  # a viewer who reads the log
	tabs.sync("card:12")
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)
	assert_bool(tabs.page(SideTabs.DETAILS).visible).is_true()
	tabs.sync("")   # out of the tree: back at once (in play after RETURN_GRACE)
	assert_str(tabs.current).is_equal(SideTabs.LOG)


func test_a_tab_click_wins_and_is_remembered() -> void:
	var tabs := _tabs()
	tabs.sync("card:12")
	tabs.choose(SideTabs.LOG)                  # read the log while the card stays selected
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	tabs.sync("card:12")                       # same subject: stays on the log
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	tabs.choose(SideTabs.DETAILS)
	tabs.sync("")
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)   # the chosen tab stays
	SideTabs.reset_cache()
	assert_str(SideTabs.load_chosen()).is_equal(SideTabs.DETAILS)


func test_new_log_lines_put_no_dot_on_the_log_tab() -> void:
	# B20 (second list, 7 Dec): the F7 news dot is gone (there is nothing to mark, nothing to clear).
	var tabs := _tabs()
	tabs.sync("pile:spent")
	assert_bool(tabs.has_method("note_log_lines")).is_false()
	assert_bool("unread" in tabs).is_false()
	assert_bool((tabs.tabs[SideTabs.LOG] as SideTabs.SideTab).has_method("set_dot")).is_false()


func test_a_missing_log_shows_the_details_tab() -> void:
	var tabs := _tabs()
	tabs.set_available(SideTabs.LOG, false)    # the draft: no match yet
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)
	assert_bool((tabs.tabs[SideTabs.LOG] as Control).visible).is_false()


func test_log_builds_into_its_tab_page_without_hide_or_size_buttons() -> void:
	var log := GameLog.new(null)
	var page: VBoxContainer = auto_free(VBoxContainer.new())
	log.build(page)
	assert_object(log.label).is_not_null()
	assert_bool(log.label.is_ancestor_of(page) or page.is_ancestor_of(log.label)).is_true()
	assert_bool("hide_btn" in log).is_false()
	assert_bool("toggle" in log).is_false()


# ---------------------------------------------------------------- F3

func test_opponent_plate_keeps_no_room_for_the_hand() -> void:
	# The board draws the opponent's hand at the top of the field; the plate no longer places a fan.
	var pl: PlayerPlate = auto_free(PlayerPlate.new())
	assert_bool(pl.has_method("fan_rect")).is_false()


# ---------------------------------------------------------------- board follow-up: ghost cards at the field's size

## A screen whose field cards are drawn at 98 % of the base size (as the board's fitted field).
class ScaledScreen extends RefCounted:
	func field_scale() -> float:
		return 0.98


func test_effect_ghost_cards_match_the_field_cards_size() -> void:
	# Arrange
	var g: CardWidget = auto_free(CardWidget.new())
	g.setup(MatchView.def_view(1), "board")
	var base := g.size
	# Act
	var sz := FxSummon.fit_field(g, ScaledScreen.new())
	add_child(g)   # FxPlayer.add_node puts the ghost in the tree right after
	await await_idle_frame()
	await await_idle_frame()
	# Assert: 2 % smaller, like the field cards (before: the base size).
	assert_vector(sz).is_equal((base * 0.98).round())
	assert_vector(g.size).is_equal(sz)
	assert_vector(g.custom_minimum_size).is_equal(g.size)
	remove_child(g)
