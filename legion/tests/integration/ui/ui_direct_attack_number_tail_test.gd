extends GdUnitTestSuite
## Owner (10 Dec 2026): "after you attack direct it doesn't start the next animation until after the damage
## number has gone, we should consider that animation ended as soon as the unit returns to its place, we can
## stack the damage numbers that's fine".
##
## On the real GameScreen: a direct attack holds the queue only until the attacker is back in its zone; its
## big damage number keeps floating and fading as a tail. The next queued view (a second direct attack) is
## shown while the first number is still up, and the two numbers stack instead of drawing on top of each
## other. Reduced motion keeps the same rule.

const DT := 1.0 / 480.0

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var a: int
var o: int
var was_seq: bool
var was_rm: bool
var was_fast: bool


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	was_seq = FxPlayer.sequence_views
	was_rm = UIStyle.reduce_motion
	was_fast = UIStyle.fast_anim
	FxPlayer.sequence_views = true
	UIStyle.reduce_motion = false
	UIStyle.fast_anim = false
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 3, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	TB.to_battle(m)
	a = m.active
	o = 1 - a
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	GameScreen._coin_shown[String(host.series.view_for(a).get("save_id", "local"))] = true
	await gs.attach(host.seats[a])
	await await_idle_frame()


func after_test() -> void:
	FxPlayer.sequence_views = was_seq
	UIStyle.reduce_motion = was_rm
	UIStyle.fast_anim = was_fast


## Two attackers (ATK 5 and 7) facing an empty opponent board, shown and settled.
func _board() -> Array:
	for slot in 6:
		var uid := int(m.players[o]["units"][slot]) if slot < m.players[o]["units"].size() else -1
		if uid >= 0:
			TB.kill(m, uid)
	var att := [TB.unit(m, a, 1, 0, "atk", 5, 30), TB.unit(m, a, 1, 1, "atk", 7, 30)]
	host.broadcast()
	gs.skip_effects()
	return att


func _direct(uid: int) -> void:
	assert_str(TB.attack(m, uid, -1)).is_empty()
	host.broadcast()


## The fx-layer labels showing `text` that are still on screen.
func _labels(text: String) -> Array:
	var out := []
	for n in gs.fx_layer.get_children():
		if n is Label and (n as Label).text == text and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _widget(slot: int) -> CardWidget:
	return gs.board.slot_item(a, "unit", slot)["widget"]


## Waits (frames) until `cond` holds, at most `secs`. Returns whether it held.
func _until(cond: Callable, secs: float = 6.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await get_tree().process_frame
	return cond.call()


func test_direct_attack_stops_gating_when_the_attacker_is_back() -> void:
	# Arrange: a direct attack played straight on the strike, its tweens stepped by hand
	var att := _board()
	var e := {"k": "attack", "from": {"p": a, "slot": 0}, "to": {"p": o, "direct": true}}
	var w := _widget(0)
	# Act
	gs.fx._strike.direct(e, 5)
	var t := 0.0
	while gs.fx.gating() and t < 4.0:
		for tw in gs.fx._tweens.filter(func(x): return x is Tween and x.is_valid() and x.is_running()):
			(tw as Tween).custom_step(DT)
		t += DT
	# Assert: the queue is free the moment the attacker is home; the number still floats (a tail)
	assert_float(t).is_less_equal(UIStyle.dur(FxStrike.direct_back_at()) + 0.02)
	assert_vector(w.fx_offset).is_equal(Vector2.ZERO)
	var nums := _labels("-5")
	assert_int(nums.size()).is_equal(1)
	assert_float((nums[0] as Label).modulate.a).is_greater(0.9)
	assert_bool(gs.fx.busy()).is_true()        # the fading number is still a running tail ...
	assert_bool(gs.fx.blocking()).is_false()   # ... but the bot no longer waits for it (owner, 10 Dec 2026)
	assert_int(att.size()).is_equal(2)
	gs.fx.finish_all()


func test_next_attack_starts_before_the_number_has_gone_and_numbers_stack() -> void:
	# Arrange
	var att := _board()
	# Act: two direct attacks back to back; the second view waits for the first strike
	_direct(att[0])
	_direct(att[1])
	assert_int(gs.fx.views.size()).is_equal(1)
	var shown := await _until(func(): return gs.fx.views.is_empty())
	# Assert: the second attack is shown while the first number is still on screen
	assert_bool(shown).is_true()
	var first := _labels("-5")
	assert_int(first.size()).override_failure_message("first number gone before the next attack").is_equal(1)
	assert_float((first[0] as Label).modulate.a).is_greater(0.5)
	# ...and once the second number lands, the two stack instead of overlapping
	var both := await _until(func(): return _labels("-7").size() == 1 and _labels("-5").size() == 1, 3.0)
	assert_bool(both).override_failure_message("both numbers were never on screen together").is_true()
	for i in 12:
		await get_tree().process_frame
	var l5: Label = _labels("-5")[0]
	var l7: Label = _labels("-7")[0]
	var c5 := l5.position + l5.size / 2.0
	var c7 := l7.position + l7.size / 2.0
	var fs := float(l7.get_theme_font_size("font_size"))
	assert_float(absf(c7.y - c5.y)).is_greater_equal(fs * FxStrike.NUMBER_STEP - 1.0)


func test_reduced_motion_number_does_not_hold_the_next_attack() -> void:
	UIStyle.reduce_motion = true
	var att := _board()
	_direct(att[0])
	_direct(att[1])
	assert_int(gs.fx.views.size()).is_equal(1)
	var shown := await _until(func(): return gs.fx.views.is_empty())
	assert_bool(shown).is_true()
	assert_int(_labels("-5").size()).override_failure_message("first number gone before the next attack").is_equal(1)
	var both := await _until(func(): return _labels("-7").size() == 1, 3.0)
	assert_bool(both).is_true()
	var l5: Label = _labels("-5")[0]
	var l7: Label = _labels("-7")[0]
	assert_float(absf(l7.position.y - l5.position.y)).is_greater_equal(float(l7.get_theme_font_size("font_size")) * FxStrike.NUMBER_STEP - 1.0)
