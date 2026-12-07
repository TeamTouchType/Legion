extends GdUnitTestSuite
## The hud items of the owner's second list of 7 Dec 2026 on a live match screen: B15 Card details shows first,
## B17 the phase button has no CtaCue box, B26 the turn panel is shorter than the old 210 px, B27 only the
## Extra Deck list's Fusion Summon button wears the can-act glow.


func before_test() -> void:
	SideTabs.reset_cache()
	var cf := ConfigFile.new()
	cf.load(SideTabs.settings_path())
	if cf.has_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY):
		cf.erase_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY)
	cf.save(SideTabs.settings_path())


func after_test() -> void:
	SideTabs.reset_cache()


func _screen() -> Array:
	SeriesStore.DIR = "user://test_saves"
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	var m: MatchEngine = host.series.game
	while m.turn < 2 or m.phase != "main1":
		m.submit(m.active, {"t": "next_phase"})
	host.broadcast()
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()
	return [gs, host, m, m.active]


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func test_match_opens_on_card_details_with_a_tighter_turn_panel() -> void:
	var r := await _screen()
	var gs: GameScreen = r[0]
	for i in 3:
		await await_idle_frame()
	assert_str(gs.sidebar.tabs.current).is_equal(SideTabs.DETAILS)
	assert_bool(gs.sidebar.tabs.page(SideTabs.DETAILS).visible).is_true()
	assert_float(gs.sidebar.turn_panel.size.y).is_less(210.0)
	assert_array(gs.sidebar.phase_btn.find_children("*", "CtaCue", true, false)).is_empty()


func test_only_the_fusion_summon_button_glows_can_act_blue() -> void:
	var r := await _screen()
	var gs: GameScreen = r[0]
	var host: LocalHost = r[1]
	var m: MatchEngine = r[2]
	var a: int = r[3]
	TB.unit(m, a, 27, 0, "atk")          # Hydra (Dragon)
	TB.unit(m, a, 28, 1, "atk")          # Guardian of the Forest (Beast)
	TB.unit(m, a, 40, 2, "atk")          # Alasdair: Pay 1 AP: Fusion Summon (Field)
	TB.card(m, a, 82, "hand")
	var wyrm := TB.card(m, a, 93, "extra")
	var kaya := TB.card(m, a, 170, "extra")
	TB.card(m, a, 34, "spent")
	TB.card(m, a, 24, "spent")
	m.players[a]["ap"] = 2
	host.broadcast()
	await await_idle_frame()
	gs.details.show_pile("extra")
	await await_idle_frame()
	var fusion: Array = _all(gs.details.pile_row(wyrm)).filter(func(n): return n is Button and n.get_meta("summon_kind", "") == "fusion")
	assert_int(fusion.size()).is_equal(1)
	assert_object((fusion[0] as Node).get_node_or_null(^"CanActRim")).is_not_null()
	var spirit: Array = _all(gs.details.pile_row(kaya)).filter(func(n): return n is Button and n.get_meta("summon_kind", "") == "spirit")
	assert_bool(spirit.is_empty()).is_false()
	for b in spirit:
		assert_object((b as Node).get_node_or_null(^"CanActRim")).is_null()
