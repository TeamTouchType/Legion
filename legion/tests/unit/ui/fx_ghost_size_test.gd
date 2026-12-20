extends GdUnitTestSuite
## A card leaving the board is drawn by a ghost that lies exactly on the card it stands for, at every window size: in most
## windows the field draws its cards smaller than their base size, and the ghost with them.

const SIZES := [Vector2(1600, 1600), Vector2(1600, 1000), Vector2(1600, 900), Vector2(1280, 800)]


func _view(slot_stance: String) -> Dictionary:
	var v := MatchView.summary_view(Series.card_summary(1))
	v["stance"] = slot_stance
	return {"players": [{"units": [null, v, null, null, null], "backrow": [null], "powers": [null]}, {"units": [], "backrow": [], "powers": []}]}


func _screen(size: Vector2) -> GameScreen:
	var window: Control = auto_free(Control.new())   # the screen fills its parent
	add_child(window)
	window.size = size
	var gs := GameScreen.new()
	window.add_child(gs)
	return gs


func test_ghost_lies_on_its_slot_at_every_window_size() -> void:
	var at := {"p": 0, "zone": "unit", "slot": 1}
	var scales := []
	for size in SIZES:
		for stance in ["atk", "def"]:
			# Arrange
			var gs := _screen(size)
			await await_idle_frame()
			await await_idle_frame()
			# Act: the card destroyed by the killing blow stands as a ghost
			var g: CardWidget = gs.fx.piles.hold_ghost({"k": "destroy", "at": at, "id": 1}, _view(stance))
			var base := CardWidget.new()
			base.setup(g.view, "board", "", stance == "def")
			var want := base.size * gs.field_scale()
			base.free()
			scales.append(gs.field_scale())
			await await_idle_frame()
			await await_idle_frame()
			# Assert
			var note := "%s %s at field scale %.3f: ghost %s, card %s" % [size, stance, gs.field_scale(), g.size, want]
			assert_vector(g.size).override_failure_message(note).is_equal_approx(want, Vector2(0.51, 0.51))
			var off := g.get_global_rect().get_center() - gs.fx_slot_global_rect(0, "unit", 1).get_center()
			assert_vector(off).override_failure_message("off centre by %s, %s" % [off, note]).is_equal_approx(Vector2.ZERO, Vector2(0.51, 0.51))
			gs.fx.finish_all()
	assert_bool(scales.min() < 0.99 and scales.max() > 1.01).override_failure_message("field scales tried: %s" % [scales]).is_true()


func test_summon_ghost_stands_on_its_slot_in_a_small_window() -> void:
	# Arrange
	var gs := _screen(Vector2(1600, 900))
	await await_idle_frame()
	await await_idle_frame()
	# Act: a unit summoned and removed in the same batch
	var g := gs.fx.piles.summon_ghost(0, 1, {"k": "summon", "p": 0, "slot": 1, "id": 1})
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	var slot := gs.fx_slot_global_rect(0, "unit", 1)
	assert_vector(g.get_global_rect().get_center()).is_equal_approx(slot.get_center(), Vector2(0.51, 0.51))
	assert_vector(g.size).is_equal_approx(g.custom_minimum_size, Vector2(0.51, 0.51))
	gs.fx.finish_all()
