extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026 (#23): a resolution that is stopped (a protected Trap, a negated effect, an attack that
## does not resolve) plays a fizzle: FxFizzle's grey drain and smoke on the card and the "effect_fizzle" cue, once per
## stopped resolution.

const DT := 1.0 / 240.0

var _fast := false
var _reduced := false


func before_test() -> void:
	_fast = UIStyle.fast_anim
	_reduced = UIStyle.reduce_motion
	UIStyle.fast_anim = false
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.fast_anim = _fast
	UIStyle.reduce_motion = _reduced


func _screen() -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	return gs


func _tag(plan: Array, prefix: String) -> Array:
	return plan.filter(func(s): return String(s["tag"]).begins_with(prefix))


func _trap(slot: int) -> Dictionary:
	return {"k": "fizzle", "at": {"p": 0, "zone": "backrow", "slot": slot}, "why": "protected", "p": 0}


func _fizzle_nodes(gs: GameScreen) -> Array:
	return gs.fx_layer.get_children().filter(func(n): return n is FxFizzle)


func test_one_effect_fizzling_on_two_cards_shows_two_looks_and_one_cue() -> void:
	# Arrange
	var gs := _screen()
	await await_idle_frame()
	# Act
	gs.fx.play([_trap(0), _trap(1)], {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	# Assert
	assert_int(_tag(plan, "fizzle").size()).is_equal(2)
	assert_int(_tag(plan, "sfx:effect_fizzle").size()).is_equal(1)


func test_a_stopped_attack_sounds_its_fizzle_not_a_miss() -> void:
	# Arrange
	var gs := _screen()
	await await_idle_frame()
	var at := {"p": 1, "zone": "unit", "slot": 0}
	# Act
	gs.fx.play([{"k": "miss", "p": 1, "at": at}, {"k": "fizzle", "at": at, "why": "attack", "p": 1}], {})
	var plan: Array = gs.fx.last_plan
	gs.fx.finish_all()
	# Assert
	assert_int(_tag(plan, "sfx:effect_fizzle").size()).is_equal(1)
	assert_int(_tag(plan, "sfx:miss").size()).is_equal(0)
	assert_int(_tag(plan, "fizzle").size()).is_equal(1)


func test_the_look_drains_the_card_grey_and_recovers() -> void:
	# Arrange
	var gs := _screen()
	await await_idle_frame()
	var w: CardWidget = gs.fx_slot_item(0, "unit", 0)["widget"]
	w.visible = true
	# Act
	FxFizzle.play(gs.fx, {"p": 0, "zone": "unit", "slot": 0})
	var lowest := 1.0
	var t := 0.0
	while t < FxFizzle.LENGTH + 0.2:
		for tw in gs.fx._tweens.filter(func(x): return x is Tween and x.is_valid() and x.is_running()):
			(tw as Tween).custom_step(DT)
		lowest = minf(lowest, w.modulate.r)
		t += DT
	# Assert: smoke drawn over it, the colour drained, then back to white (its alpha untouched)
	assert_int(_fizzle_nodes(gs).size()).is_equal(1)
	assert_float(lowest).is_less(0.6)
	assert_float(w.modulate.r).is_equal_approx(1.0, 0.01)
	assert_float(w.modulate.a).is_equal_approx(1.0, 0.001)
	gs.fx.finish_all()
	assert_int(_fizzle_nodes(gs).filter(func(n): return not n.is_queued_for_deletion()).size()).is_equal(0)


func test_reduce_motion_keeps_only_the_drain() -> void:
	# Arrange
	var gs := _screen()
	await await_idle_frame()
	UIStyle.reduce_motion = true
	var w: CardWidget = gs.fx_slot_item(0, "unit", 0)["widget"]
	w.visible = true
	# Act
	FxFizzle.play(gs.fx, {"p": 0, "zone": "unit", "slot": 0})
	# Assert: no smoke or sparks, the drain still runs
	assert_int(_fizzle_nodes(gs).size()).is_equal(0)
	assert_bool(gs.fx._tweens.any(func(x): return x is Tween and x.is_valid() and x.is_running())).is_true()
	gs.fx.finish_all()
	assert_float(w.modulate.r).is_equal_approx(1.0, 0.001)


func test_a_fizzle_off_the_field_is_sound_only() -> void:
	# Arrange
	var gs := _screen()
	await await_idle_frame()
	# Act
	gs.fx.play([{"k": "fizzle", "at": {}, "why": "negated", "p": 0}], {})
	var plan: Array = gs.fx.last_plan
	# Assert
	assert_int(_tag(plan, "sfx:effect_fizzle").size()).is_equal(1)
	assert_int(_fizzle_nodes(gs).size()).is_equal(0)
	gs.fx.finish_all()
