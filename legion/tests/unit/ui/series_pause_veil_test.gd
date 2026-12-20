extends GdUnitTestSuite
## The network pause's panel stays the same panel while what it offers stays the same: a claim counting down or a new
## message changes its words only, so a button being pressed is not taken away under the pointer.

var gs: GameScreen


func before_test() -> void:
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)


func _paused(claim_in: int, message: String = "Ben lost the connection.", more: Dictionary = {}) -> SeriesPauseVeil:
	var net := {"paused": true, "is_host": true, "claim_in": claim_in, "message": message}
	net.merge(more, true)
	gs.view = {"stage": Series.STAGE_GAME, "net": net}
	gs.overlays.pause.render()
	return gs.overlays.pause


func _part(nm: String) -> Control:
	return gs.overlays.pause.box.find_child(nm, true, false) as Control


func test_a_claim_counting_down_keeps_the_buttons() -> void:
	_paused(2)
	var claim := _part("ClaimGame") as GiltButton
	var leave := _part("LeaveMatch")
	assert_bool(claim.disabled).is_true()
	assert_str(claim.text).is_equal("Claim in 2 s")
	_paused(0, "Still waiting.")
	assert_object(_part("LeaveMatch")).is_same(leave)
	assert_object(_part("ClaimGame")).is_same(claim)
	assert_bool(claim.disabled).is_false()
	assert_str(claim.text).is_equal("Claim this game")
	assert_float(claim.custom_minimum_size.x).is_equal(300.0)
	assert_bool(gs.overlays.pause.box.find_children("*", "Label", true, false).any(func(l): return (l as Label).text == "Still waiting.")).is_true()


func test_a_host_who_is_gone_changes_what_the_panel_offers() -> void:
	_paused(-1)
	assert_object(_part("PauseElapsed")).is_not_null()
	_paused(-1, "The host has left.", {"host_gone": true})
	await await_idle_frame()
	assert_object(_part("PauseElapsed")).is_null()
	assert_str((_part("LeaveMatch") as GiltButton).text).is_equal("Main menu")


func test_it_hides_when_the_match_goes_on() -> void:
	_paused(5)
	assert_bool(gs.overlays.pause.is_open()).is_true()
	gs.view = {"stage": Series.STAGE_GAME, "net": {"paused": false}}
	gs.overlays.pause.render()
	assert_bool(gs.overlays.pause.is_open()).is_false()
