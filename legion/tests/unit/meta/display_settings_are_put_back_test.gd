extends GdUnitTestSuite
## Suites do not leave Reduced motion or Fast animations switched on: a later suite would then see cards that jump where
## they should fly, and pass or fail by the order the suites ran in.

const SourceScan := preload("res://tests/helpers/source_scan.gd")


func test_no_suite_ends_with_a_display_setting_on(flag: String, test_parameters := [["reduce_motion"], ["fast_anim"]]) -> void:
	var sets := RegEx.create_from_string("UIStyle\\.%s\\s*=[^=]\\s*(\\w+)" % flag)
	var left := []
	for path in SourceScan.scripts("res://tests"):
		if not String(path).ends_with("_test.gd"):
			continue
		var code: String = SourceScan.code(path)
		var found := sets.search_all(code)
		if found.is_empty() or found[-1].get_string(1) != "true":
			continue
		# The last line that sets it, sets it on: fine when the suite's clean-up puts it back.
		var put_back := false
		for part in code.split("\nfunc "):
			put_back = put_back or (part.begins_with("after") and sets.search(part) != null)
		if not put_back:
			left.append(path)
	assert_array(left).override_failure_message("leave UIStyle.%s on: %s" % [flag, left]).is_empty()
