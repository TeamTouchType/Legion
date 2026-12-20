extends GdUnitTestSuite
## A refusal's shake always ends where the control rested, also when a second one starts before the first is over (a
## double click on a locked option, chip or price).

const REST_X := 244.0
## Seconds between the two shakes: early, in mid swing and late in the first.
const GAPS := [0.03, 0.07, 0.12]

var _rm: bool


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm


## Shakes `c` twice with each gap and checks where it ends.
func _check(c: Control, shake: Callable) -> void:
	add_child(c)
	for gap in GAPS:
		c.position = Vector2(REST_X, 80.0)
		shake.call()
		await get_tree().create_timer(gap).timeout
		shake.call()
		await get_tree().create_timer(0.5).timeout
		assert_float(c.position.x).override_failure_message("%s rests at %.2f after a second shake at %.2f s" % [c.name, c.position.x, gap]) \
			.is_equal(REST_X)


func test_a_price_shaken_twice_returns_to_its_place() -> void:
	var c: Control = auto_free(Control.new())
	await _check(c, func(): UIStyle.shake(c))


func test_a_locked_border_chip_shaken_twice_returns_to_its_place() -> void:
	var chip: CustomiseParts.BorderChip = auto_free(CustomiseParts.BorderChip.new("gold"))
	await _check(chip, chip.wiggle)


func test_a_locked_rest_option_shaken_twice_returns_to_its_place() -> void:
	var o: RestSiteView.RestOption = auto_free(RestSiteView.RestOption.new("heal", "Heal", "heart", Color.WHITE, "", 0, "locked", null))
	await _check(o, o._shake)
