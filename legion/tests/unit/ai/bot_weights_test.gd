extends GdUnitTestSuite
## BotWeights: data/bot_config.json holds every weight exactly once, each brain owns its values, and tune() reaches only
## the brains made after it.


func after_test() -> void:
	BotWeights.untune()


func _properties() -> Array:
	return BotWeights.new().get_property_list().filter(func(p: Dictionary) -> bool:
		return int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p: Dictionary) -> String: return p["name"])


func test_data_file_and_properties_name_the_same_weights() -> void:
	# Arrange
	var props := _properties()
	var keys := BotWeights.data().keys()
	props.sort()
	keys.sort()
	# Act / Assert
	assert_array(keys).is_equal(props)


func test_values_take_the_type_of_their_property() -> void:
	# Arrange / Act
	var w := BotWeights.new()
	# Assert: JSON numbers are floats, the budgets are whole numbers.
	for key: String in BotWeights.data():
		var raw: Variant = BotWeights.data()[key]
		if raw is float:
			assert_float(float(w.get(key))).override_failure_message(key).is_equal(raw)
		else:
			assert_that(w.get(key)).override_failure_message(key).is_equal(raw)


func test_tune_changes_only_brains_made_after_it() -> void:
	# Arrange
	var before := BotBrain.new(0, 1)
	var beam := before.w.beam
	# Act
	var unknown := BotWeights.tune({"BEAM": beam + 4, "DEEP": 0.0, "no_such_weight": 1})
	var after := BotBrain.new(0, 1)
	BotWeights.untune()
	# Assert
	assert_array(unknown).is_equal(["no_such_weight"])
	assert_int(after.w.beam).is_equal(beam + 4)
	assert_bool(after.deep).is_false()
	assert_int(before.w.beam).is_equal(beam)
	assert_int(BotBrain.new(0, 1).w.beam).is_equal(beam)


func test_planner_and_stand_in_share_the_brains_weights() -> void:
	# Arrange
	var brain := BotBrain.new(0, 1)
	# Act
	var planner := BotPlanner.new(brain)
	# Assert
	assert_object(planner.w).is_same(brain.w)
	assert_object(BotPlayout.new(brain.w, 0, 1).theirs.w).is_same(brain.w)
