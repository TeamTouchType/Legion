extends GdUnitTestSuite
## The side items of the owner's third list of 7 Dec 2026 (design/ui-feedback-2026-12-07c.md): D12 the pile
## viewer's tabs show exactly one selected tab, the one whose pile is listed; D14 with the Game log tab on,
## hovering a card does not bring the Card details pane forward.

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var _rm := false


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = true   # the tab pages swap at once (no cross-fade to wait for)
	SideTabs.reset_cache()
	var cf := ConfigFile.new()
	cf.load(SideTabs.settings_path())
	if cf.has_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY):
		cf.erase_section_key(SideTabs.PREF_SECTION, SideTabs.PREF_KEY)
	cf.save(SideTabs.settings_path())
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()


func after_test() -> void:
	UIStyle.reduce_motion = _rm   # put back (a later suite in the same process saw reduced motion)
	CardInspector.close_all()
	if gs != null and is_instance_valid(gs) and gs.inspect.browser != null and is_instance_valid(gs.inspect.browser):
		gs.inspect.browser.queue_free()
	SideTabs.reset_cache()


## A real left click on `b` (press and release at its centre, through the viewport), so a toggle button
## toggles exactly as under the player's mouse.
func _click(b: Control) -> void:
	var at := b.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	b.get_viewport().push_input(mv, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		b.get_viewport().push_input(ev, true)
	await await_idle_frame()


## The pile tabs of browser `pb` that read as selected (pressed), by zone.
func _pressed_tabs(pb: PileBrowser) -> Array:
	var out := []
	for z in PileBrowser.ZONES:
		var t := pb.find_child("Tab_" + z, true, false) as GiltButton
		if t != null and t.button_pressed:
			out.append(z)
	return out


func _tab(pb: PileBrowser, zone: String) -> GiltButton:
	return pb.find_child("Tab_" + zone, true, false) as GiltButton


# ---------------------------------------------------------------- D12

func test_d12_clicking_two_pile_tabs_in_turn_leaves_only_the_last_selected() -> void:
	# Arrange: my piles open at Draw.
	assert_bool(gs.inspect.open_pile("draw")).is_true()
	var pb: PileBrowser = gs.inspect.browser
	await await_idle_frame()
	assert_array(_pressed_tabs(pb)).is_equal(["draw"])
	# Act: the Spent tab, then the Exhaust tab.
	await _click(_tab(pb, "spent"))
	assert_str(pb.zone()).is_equal("spent")
	await _click(_tab(pb, "exhaust"))
	# Assert: one tab reads as selected, the one whose pile is listed.
	assert_str(pb.zone()).is_equal("exhaust")
	assert_array(_pressed_tabs(pb)).is_equal(["exhaust"])
	assert_int(pb.cards().size()).is_equal((gs.pv(gs.me()).get("exhaust", []) as Array).size())


func test_d12_clicking_the_open_tab_again_keeps_it_selected() -> void:
	# Arrange
	gs.inspect.open_pile("spent")
	var pb: PileBrowser = gs.inspect.browser
	await await_idle_frame()
	# Act: a second click on the tab already shown (a toggle would release it).
	await _click(_tab(pb, "spent"))
	# Assert
	assert_str(pb.zone()).is_equal("spent")
	assert_array(_pressed_tabs(pb)).is_equal(["spent"])


func test_d12_opening_another_pile_selects_only_its_tab() -> void:
	# Arrange: the browser open on Draw, its Spent tab clicked.
	gs.inspect.open_pile("draw")
	await await_idle_frame()
	await _click(_tab(gs.inspect.browser, "spent"))
	# Act: another pile is right-clicked on the board.
	gs.inspect.open_pile("extra")
	await await_idle_frame()
	# Assert
	var pb: PileBrowser = gs.inspect.browser
	assert_str(pb.zone()).is_equal("extra")
	assert_array(_pressed_tabs(pb)).is_equal(["extra"])


# ---------------------------------------------------------------- D14

func test_d14_hovering_a_card_on_the_game_log_keeps_the_log_tab() -> void:
	# Arrange: the viewer reads the log, nothing selected.
	var tabs := gs.sidebar.tabs
	tabs.choose(SideTabs.LOG)
	gs.selection.deselect()
	assert_int(gs.hand.order.size()).is_greater(0)
	# Act: a Hand card is hovered.
	gs.hover.debug_hover_hand(0)
	await await_idle_frame()
	# Assert: the hover is the details' subject, but the log stays in front.
	assert_str(gs.details.subject()).is_equal(SideTabs.HOVER + str(gs.hand.order[0]))
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	assert_bool(tabs.page(SideTabs.LOG).visible).is_true()
	assert_bool(tabs.page(SideTabs.DETAILS).visible).is_false()
	gs.hover.debug_clear()


func test_d14_clicking_a_card_on_the_game_log_still_brings_the_details() -> void:
	# Arrange
	var tabs := gs.sidebar.tabs
	tabs.choose(SideTabs.LOG)
	var uid: int = gs.hand.order[0]
	gs.hover.debug_hover_hand(0)
	await await_idle_frame()
	# Act: the hovered card is clicked (selected).
	gs.selection.select(uid)
	await await_idle_frame()
	# Assert
	assert_str(gs.details.subject()).is_equal("card:%d" % uid)
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)
	gs.hover.debug_clear()


func test_d14_hovering_a_card_on_card_details_still_shows_it_there() -> void:
	# Arrange: the default tab (Card details), nothing selected.
	var tabs := gs.sidebar.tabs
	gs.selection.deselect()
	# Act
	gs.hover.debug_hover_hand(0)
	await await_idle_frame()
	# Assert: B4 is unchanged there.
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)
	assert_int(gs.details.details_uid()).is_equal(gs.hand.order[0])
	gs.hover.debug_clear()


func test_d14_hovering_a_card_name_in_the_log_leaves_the_details_alone() -> void:
	# Arrange
	var tabs := gs.sidebar.tabs
	tabs.choose(SideTabs.LOG)
	gs.selection.deselect()
	var before := gs.details.subject()
	var id := int(CardDB.all()[0]["id"])
	# Act: the pointer rests on a card link of the log.
	gs.game_log.label.meta_hover_started.emit("card:%d" % id)
	await await_idle_frame()
	# Assert
	assert_str(gs.details.subject()).is_equal(before)
	assert_bool(gs.details.log_card.is_empty()).is_true()
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	gs.game_log.label.meta_hover_ended.emit("card:%d" % id)


func test_d14_a_hover_subject_never_brings_the_details_forward() -> void:
	# Arrange: the tabs alone, the viewer on the log.
	var tabs := SideTabs.new(null)
	tabs.build(auto_free(VBoxContainer.new()))
	tabs.choose(SideTabs.LOG)
	# Act
	tabs.sync(SideTabs.HOVER + "12")
	# Assert
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	assert_bool(SideTabs.brings_forward(SideTabs.HOVER + "12")).is_false()
	assert_bool(SideTabs.brings_forward("card:12")).is_true()
	assert_bool(SideTabs.brings_forward("")).is_false()
