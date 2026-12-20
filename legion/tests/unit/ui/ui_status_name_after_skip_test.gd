extends GdUnitTestSuite
## L batch final QA (design/qa-final-2026-11-05.md): a status look on a card whose previous status
## name was freed by a skip (FxPlayer.finish_all: a game switch, a reconnect, skip_effects) must still
## play. FxStatus._name read the remembered label into a typed `Label` variable, and assigning a freed
## instance is a script error, so the name (and the error spam) broke every later status on that card.
## Found by tests/perf/perf_run.gd.


func test_status_name_plays_after_the_previous_name_was_freed_by_a_skip() -> void:
	# Arrange
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await await_idle_frame()
	var st: FxStatus = gs.fx.status
	var at := {"p": 0, "zone": "unit", "slot": 0}
	var rect := Rect2(400, 400, 85, 128)
	st._name(at, rect, "Poison", Color.WHITE, 17, 1.0)
	gs.fx.finish_all()
	await await_idle_frame()
	await await_idle_frame()
	# Act: the next status name on the same card.
	st._name(at, rect, "Burn", Color.WHITE, 17, 1.0)
	# Assert: it was created and remembered (a script error would have aborted before).
	var shown = st._names.get(FxStatus.slot_key(at), null)
	assert_bool(shown != null and is_instance_valid(shown)).is_true()
	assert_str((shown as Label).text).is_equal("Burn")


## Steps every floating name by `secs` and lets freed ones go.
func _step(gs: GameScreen, secs: float) -> void:
	for tw in gs.fx._tails.duplicate():
		if tw is Tween and tw.is_valid() and tw.is_running():
			(tw as Tween).custom_step(secs)
	await await_idle_frame()
	await await_idle_frame()


## A name that gives way to the next one on its card is freed by its quick fade or by the end of its own rise, whichever
## comes first; the other must then find nothing to do, without an engine error.
func test_a_replaced_status_name_goes_without_an_error() -> void:
	var rect := Rect2(400, 400, 85, 128)
	var rm := UIStyle.reduce_motion
	for reduced in [false, true]:
		UIStyle.reduce_motion = reduced
		for rise_played in [0.1, 0.97]:
			# Arrange
			var gs: GameScreen = auto_free(GameScreen.new())
			add_child(gs)
			await await_idle_frame()
			var at := {"p": 0, "zone": "unit", "slot": 0}
			gs.fx.status._name(at, rect, "Poison", Color.WHITE, 17, 1.0)
			await _step(gs, rise_played)
			# Act: the next name takes its place, then both run to their end
			gs.fx.status._name(at, rect, "Burn", Color.WHITE, 17, 1.0)
			await assert_error(func() -> void:
				await _step(gs, 0.04)
				await _step(gs, 0.04)
				await _step(gs, 1.0)).is_success()
			# Assert
			assert_dict(gs.fx.status._names).is_empty()
	UIStyle.reduce_motion = rm
