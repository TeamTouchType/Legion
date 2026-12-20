extends GdUnitTestSuite
## The gem shop's success screen closed while its gems still count up: the amount and the balance show the whole purchase
## through the fade; the count never runs on underneath.

const BOUGHT := 1000
const BEFORE := 5000


func test_closing_during_the_count_keeps_the_final_amounts() -> void:
	# Arrange: a purchase whose count is under way
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var o := GemPurchaseOverlay.open(host, BOUGHT, BEFORE, BEFORE + BOUGHT)
	while o.shown == 0:
		await await_idle_frame()
	assert_int(o.shown).is_less(BOUGHT)
	# Act
	o.close()
	# Assert: whole at once, and in every frame of the fade
	var frames := 0
	while is_instance_valid(o) and not o.is_queued_for_deletion() and frames < 240:
		assert_int(o.shown).is_equal(BOUGHT)
		assert_int(o.shown_balance).is_equal(BEFORE + BOUGHT)
		await await_idle_frame()
		frames += 1
	assert_int(frames).is_greater(1)
