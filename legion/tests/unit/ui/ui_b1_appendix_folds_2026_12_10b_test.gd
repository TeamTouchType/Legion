extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026 (b), #2 (design/owner-feedback-2026-12-10b.md): the appendix's sections fold. Buffs,
## Debuffs and Runes start closed (their status cards hidden), Type advantage open; a click on a section's head opens
## or closes it with an animated reveal (instant under reduce motion), the chevron turns, the plate grows with its top
## kept; Enter (gamepad A) opens every section, or closes them all.

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	UIStyle.reduce_motion = false
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()


func after_test() -> void:
	UIStyle.reduce_motion = false


func _open() -> void:
	gs.appendix.button.pressed.emit()
	await await_idle_frame()
	await await_millis(450)   # the opening pop settled
	assert_bool(gs.appendix.is_open()).is_true()


func test_the_appendix_has_four_folds_in_order() -> void:
	var titles := gs.appendix.folds.map(func(f): return f.title)
	assert_array(titles).is_equal(["Type advantage", "Buffs", "Debuffs", "Runes"])
	for f in gs.appendix.folds:
		assert_str((f as GameAppendix.Fold).head.label_text()).is_equal(String(f.title).to_upper())


func test_buffs_debuffs_and_runes_start_closed_and_type_advantage_open() -> void:
	await _open()
	for t in ["Buffs", "Debuffs", "Runes"]:
		var f := gs.appendix.fold(t)
		assert_bool(f.open).override_failure_message(t).is_false()
		assert_float(f.openness()).is_equal(0.0)
		assert_float(f.body.size.y).override_failure_message(t).is_equal(0.0)
	for k in CardDB.STATUS_ORDER + ["rune"]:
		var card := gs.appendix.panel.find_child("Status_%s" % k, true, false) as Control
		assert_bool(card.is_visible_in_tree()).override_failure_message("%s shows while closed" % k).is_false()
	var ty := gs.appendix.fold("Type advantage")
	assert_bool(ty.open).is_true()
	assert_bool(gs.appendix.types.is_visible_in_tree()).is_true()


func test_the_closed_plate_fits_without_scrolling() -> void:
	await _open()
	assert_float(gs.appendix.panel.size.y).is_equal_approx(gs.appendix.full_height(), 1.0)
	assert_float(gs.appendix.panel.size.y).is_less(gs.size.y - 2.0 * GameAppendix.EDGE)


func test_a_click_on_a_head_opens_the_section_with_its_motion() -> void:
	await _open()
	var f := gs.appendix.fold("Buffs")
	var top := gs.appendix.panel.position.y
	var h0 := gs.appendix.panel.size.y
	f.head.pressed.emit()
	assert_bool(f.open).is_true()
	await await_millis(60)
	var mid := f.openness()
	assert_float(mid).is_greater(0.0)
	assert_float(mid).is_less(1.0)
	await await_millis(600)
	assert_float(f.openness()).is_equal(1.0)
	assert_float(f.head.chevron.rotation).is_equal_approx(PI, 0.001)
	for k in CardDB.BUFFS:
		assert_bool((gs.appendix.panel.find_child("Status_%s" % k, true, false) as Control).is_visible_in_tree()).is_true()
	# The plate grew, its top kept still (or risen only as far as the window's edge needs).
	assert_float(gs.appendix.panel.size.y).is_greater(h0)
	var limit := gs.size.y - GameAppendix.EDGE
	assert_float(gs.appendix.panel.position.y + gs.appendix.panel.size.y).is_less_equal(limit + 0.5)
	if top + gs.appendix.panel.size.y <= limit:
		assert_float(gs.appendix.panel.position.y).is_equal_approx(top, 0.5)


func test_a_second_click_closes_it_again() -> void:
	UIStyle.reduce_motion = true
	await _open()
	var f := gs.appendix.fold("Debuffs")
	f.head.pressed.emit()
	assert_float(f.openness()).is_equal(1.0)
	f.head.pressed.emit()
	assert_bool(f.open).is_false()
	assert_float(f.openness()).is_equal(0.0)
	assert_float(f.head.chevron.rotation).is_equal(0.0)
	assert_bool(f.body.visible).is_false()


func test_reduce_motion_opens_at_once() -> void:
	UIStyle.reduce_motion = true
	await _open()
	var f := gs.appendix.fold("Runes")
	f.head.pressed.emit()
	assert_float(f.openness()).is_equal(1.0)
	await await_idle_frame()
	assert_bool((gs.appendix.panel.find_child("Status_rune", true, false) as Control).is_visible_in_tree()).is_true()


func test_the_open_plate_never_passes_the_window_and_the_list_scrolls() -> void:
	UIStyle.reduce_motion = true
	await _open()
	gs.appendix.toggle_all()
	await await_idle_frame()
	await await_idle_frame()
	for f in gs.appendix.folds:
		assert_bool((f as GameAppendix.Fold).open).is_true()
	var r := gs.appendix.panel.get_rect()
	assert_float(r.position.y).is_greater_equal(GameAppendix.EDGE - 0.5)
	assert_float(r.end.y).is_less_equal(gs.size.y - GameAppendix.EDGE + 0.5)
	assert_float(gs.appendix.full_height()).is_greater(r.size.y)   # the rest scrolls


func test_enter_opens_every_section_then_closes_them_all() -> void:
	UIStyle.reduce_motion = true
	await _open()
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	(gs.appendix.panel.find_child("AppendixKeys", true, false) as Node)._unhandled_input(ev)
	for f in gs.appendix.folds:
		assert_bool((f as GameAppendix.Fold).open).is_true()
	(gs.appendix.panel.find_child("AppendixKeys", true, false) as Node)._unhandled_input(ev)
	for f in gs.appendix.folds:
		assert_bool((f as GameAppendix.Fold).open).is_false()


func test_a_head_is_a_quiet_button_with_a_pointing_hand() -> void:
	var h := gs.appendix.fold("Buffs").head
	assert_int(h.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	assert_str(String(h.get_meta(Sfx.BUTTON_META))).is_equal("none")   # the fold plays toggle_on / toggle_off
	assert_object(h.chevron.texture).is_not_null()


func test_each_section_holds_its_content_under_its_head() -> void:
	await _open()
	var ty := gs.appendix.fold("Type advantage")
	assert_bool(ty.body.is_ancestor_of(gs.appendix.types)).is_true()
	assert_float(ty.head.get_global_rect().end.y).is_less_equal(gs.appendix.types.get_global_rect().position.y + 0.5)
	assert_float(ty.head.chevron.rotation).is_equal_approx(PI, 0.001)   # open: the chevron points up
	for t in ["Buffs", "Debuffs"]:
		var grid := gs.appendix.panel.find_child("Grid_%s" % t, true, false) as Control
		assert_bool(gs.appendix.fold(t).body.is_ancestor_of(grid)).override_failure_message(t).is_true()
	assert_bool(gs.appendix.fold("Runes").body.is_ancestor_of(gs.appendix.panel.find_child("Status_rune", true, false))).is_true()
	# The list itself is never faded by a section's motion.
	assert_float(gs.appendix.list.modulate.a).is_equal(1.0)
