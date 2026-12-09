extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "The go to next phase button should trigger immediately, not wait for animations to
## resolve, but it should continue resolving all the previous animations still, but let you start performing next
## phase actions". On the real GameScreen bound to a local host, with the view queue on (L4).

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var a: int
var o: int
var was_seq: bool
var was_rm: bool


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	was_seq = FxPlayer.sequence_views
	was_rm = UIStyle.reduce_motion
	FxPlayer.sequence_views = true
	UIStyle.reduce_motion = false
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


## An attack whose animation is still playing.
func _attack_playing() -> void:
	var att := TB.unit(m, a, 1, 0, "atk", 30, 30)
	var dfn := TB.unit(m, o, 1, 0, "def", 5, 35)
	host.broadcast()
	gs.skip_effects()
	assert_str(TB.attack(m, att, dfn)).is_empty()
	host.broadcast()
	for i in 3:
		await get_tree().process_frame
	assert_bool(gs.fx.gating()).override_failure_message("the attack should still be animating").is_true()


func test_the_phase_moves_on_at_once_while_the_attack_still_plays() -> void:
	await _attack_playing()
	var phase_before := String(gs.mv["phase"])
	# Act
	gs.request_next_phase()
	await get_tree().process_frame
	# Assert: the shown phase is the engine's new one already, and the attack's animation is still running.
	assert_str(String(m.phase)).is_not_equal(phase_before)
	assert_str(String(gs.mv["phase"])).is_equal(String(m.phase))
	assert_bool(gs.fx.gating()).is_true()
	assert_bool(gs.fx.views.is_empty()).is_true()


func test_without_a_press_a_new_view_still_waits_for_the_animation() -> void:
	await _attack_playing()
	var phase_before := String(gs.mv["phase"])
	# Act: the phase moves on by itself (not the button): the queue (L4) still applies.
	host.handle(a, {"t": "next_phase"})
	await get_tree().process_frame
	# Assert
	assert_str(String(gs.mv["phase"])).is_equal(phase_before)
	assert_bool(gs.fx.views.is_empty()).is_false()
