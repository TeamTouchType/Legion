extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: a Fusion's build makes a sound from its first moment, a wobbly magical layer as long as
## the build, ending on the climax.


func test_the_fusion_build_up_layer_starts_at_once_and_ends_on_the_climax() -> void:
	assert_bool(FileAccess.file_exists("res://assets/audio/sfx/fusion_buildup.wav")).is_true()
	assert_bool("fusion_buildup" in Sfx.NAMES).is_true()
	var cue := FxSummon.buildup_cue("fusion", 1.0)
	# Starts within a tenth of a second of the build, from the file's start, and ends on the climax.
	assert_float(cue.x).is_less(0.1)
	assert_float(cue.y).is_equal(0.0)
	assert_float(cue.x + FxSummon.BUILDUP_LEN).is_equal_approx(float(FxSummon.CLIMAX["fusion"]), 0.01)
	# Sped up: it starts at once, part-way into the file, and still ends on the climax.
	var fast := FxSummon.buildup_cue("fusion", 0.5)
	assert_float(fast.x).is_equal(0.0)
	assert_float(FxSummon.BUILDUP_LEN - fast.y).is_equal_approx(float(FxSummon.CLIMAX["fusion"]) * 0.5, 0.01)
	assert_object(FxSummon.buildup_cue("arcane", 1.0)).is_equal(Vector2.ZERO)
