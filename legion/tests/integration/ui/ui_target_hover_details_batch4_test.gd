extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "when I am choosing a target to apply an effect to, when I hover a potential target it
## should show their details in the right pane even though I technically have a card selected from triggering the
## effect". On the real GameScreen: Faerie Flight's ability (Apply 1 Nimble to a unit) picks a unit on the board.

const TARGETER := 71

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var a: int
var mine: int
var their_unit: int


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	while m.turn < 2 or m.phase != "main1":
		m.submit(m.active, {"t": "next_phase"})
	a = m.active
	mine = TB.unit(m, a, TARGETER, 4, "atk")
	their_unit = TB.unit(m, 1 - a, TB.WATER, 0, "atk")
	host.broadcast()
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[a])
	await await_idle_frame()


## The ability run from its selected card: the target pick is open with Faerie Flight still selected.
func _picking() -> void:
	gs.selection.select(mine)
	await await_idle_frame()
	assert_str(m.submit(a, {"t": "ability", "uid": mine, "idx": 0})).is_equal("")
	host.broadcast()
	gs.skip_effects()
	await await_idle_frame()
	gs.selected_uid = mine
	assert_bool(gs.selection.board_targeting()).is_true()


func test_hovering_a_target_while_picking_shows_its_details() -> void:
	await _picking()
	# Act: hover the opponent's unit (a potential target).
	gs.hover.debug_hover_slot(1 - a, "unit", 0)
	await await_idle_frame()
	# Assert
	assert_int(gs.details.details_uid()).is_equal(their_unit)
	# Off the card, the selected (triggering) card comes back.
	gs.hover.debug_clear()
	await await_idle_frame()
	assert_int(gs.details.details_uid()).is_equal(mine)


func test_without_a_pick_a_selected_card_keeps_the_panel() -> void:
	# J4: outside a target pick, a selected card stays shown while others are hovered.
	gs.selection.select(mine)
	await await_idle_frame()
	gs.hover.debug_hover_slot(1 - a, "unit", 0)
	await await_idle_frame()
	assert_int(gs.details.details_uid()).is_equal(mine)
