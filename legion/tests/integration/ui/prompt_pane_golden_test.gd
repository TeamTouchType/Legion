extends GdUnitTestSuite
## Every kind of prompt the engine sends, as the player gets it. tests/fixtures/prompts/views.bin holds real views, one per
## prompt shape met in seeded games (tests/tools/collect_prompts.gd); golden.json holds what the pane shows and answers for
## each: the headline, the layout, the pane's place, its buttons with text and place, what Enter answers and what Escape
## does, in the smallest window the game lays out and in a smaller one where the column is too short.
##
## After a wanted change of the pane, record it again and read the difference:
##   godot --headless --path legion -s res://tests/tools/record_prompts.gd -- --views=res://tests/fixtures/prompts/views.bin
##       --golden=res://tests/fixtures/prompts/golden.json

const Recorder := preload("res://tests/tools/prompt_recorder.gd")
const VIEWS := "res://tests/fixtures/prompts/views.bin"
const GOLDEN := "res://tests/fixtures/prompts/golden.json"


func after_test() -> void:
	UIStyle.reduce_motion = false


func test_every_prompt_kind_of_the_engine_is_stored() -> void:
	var kinds := {}
	for e in Recorder.load_views(VIEWS):
		var pd: Dictionary = e["match"]["pending"]
		if bool(pd["mine"]):
			kinds[String(pd["kind"])] = true
	for kind in ["select", "slot", "stance", "mode", "confirm", "order", "attack_target", "transform", "trap_response"]:
		assert_bool(kinds.has(kind)).override_failure_message("no stored prompt of kind %s" % kind).is_true()


func test_prompts_in_the_smallest_window() -> void:
	await _assert_golden("1600x1000")


func test_prompts_in_a_window_with_a_short_column() -> void:
	await _assert_golden("1280x720")


func _assert_golden(window: String) -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))[window]
	var now: Dictionary = await Recorder.golden(self, VIEWS, window)
	assert_array(now.keys()).is_equal(golden.keys())
	for shape in golden:
		assert_str(JSON.stringify(now.get(shape), " ")).override_failure_message(
			"%s at %s\nwas %s\nnow %s" % [shape, window, JSON.stringify(golden[shape], " "), JSON.stringify(now.get(shape), " ")]) \
			.is_equal(JSON.stringify(golden[shape], " "))
