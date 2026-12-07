extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, rules items reported through the game screen:
## O7  Void Basilisk could not be picked as a Fusion material: its own Fusion (Field and/or Spent) lists Spent
##     materials in the prompt pane's card grid; the Field Void Basilisk stays uncovered and a click on it picks it.
## G5  Auric's Disciple with Infiltrate could not attack: its row offers Attack, and a protected target is picked
##     on the board.
## The engine always allowed both (tests/unit/rules/rules_feedback_2026_12_07_test.gd); these pin the screen path.

const VOID_BASILISK := 67
const GOJIRUN := 142
const LIGHTNING_MAGE := 130
const AURICS_DISCIPLE := 207

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var me: int


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})          # turn 2: battle is legal
	me = m.active
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[me])
	await await_idle_frame()


func _put(p: int, id: int, slot: int) -> int:
	var uid := m._create_instance(id, p)
	m.cards[uid]["zone"] = "limbo"
	m.place_unit(uid, p, slot, "atk")
	m.cards[uid]["summoned_turn"] = m.turn - 1
	return uid


func _new(p: int, id: int, zone: String) -> int:
	var uid := m._create_instance(id, p)
	m.cards[uid]["zone"] = zone
	m.players[p][zone].append(uid)
	return uid


func _refresh() -> void:
	host.broadcast()
	for i in 3:
		await await_idle_frame()


func _slot_widget(p: int, slot: int) -> CardWidget:
	return gs.fx_slot_item(p, "unit", slot)["widget"]


func _row_button(label: String) -> Button:
	if gs.action_row.stack == null or not is_instance_valid(gs.action_row.stack):
		return null
	for b in gs.action_row.stack.get_children():
		if (b as Button).text == label:
			return b
	return null


func _fmats() -> Array:
	for f in m.stack:
		if f.get("vars", {}).has("fmats"):
			return f["vars"]["fmats"]
	return []


# @cards 67,142
func test_o7_field_void_basilisk_is_picked_on_the_board_while_spent_materials_are_listed() -> void:
	# Arrange: Void Basilisk on the Field, a second one and a Lightning unit in Spent, Gojirun in the Extra Deck.
	var vb := _put(me, VOID_BASILISK, 0)
	var vb_spent := _new(me, VOID_BASILISK, "spent")
	_new(me, LIGHTNING_MAGE, "spent")
	var goj := _new(me, GOJIRUN, "extra")
	await _refresh()
	gs.selection.on_widget_pressed(_slot_widget(me, 0))
	await await_idle_frame()
	var fusion := _row_button("Fusion (Exhaust)")
	assert_object(fusion).is_not_null()
	fusion.pressed.emit()
	await await_idle_frame()
	gs.selection.pick_option(gs.selection.option_for_uid(goj))
	await _refresh()
	# Act: the material prompt lists the Spent cards; the Field Void Basilisk is clicked on the board.
	assert_str(String(m.pending.get("prompt", ""))).contains("material 1 of 2")
	assert_int(gs.selection.option_for_uid(vb_spent)).is_not_equal(-1)
	var w := _slot_widget(me, 0)
	assert_bool(gs.hover.over_modal(w.get_global_rect().get_center())).is_false()
	gs.selection.on_widget_pressed(w)
	await await_idle_frame()
	# Assert
	assert_array(_fmats()).contains_exactly([vb])
	assert_str(String(m.pending.get("prompt", ""))).contains("material 2 of 2")


# @cards 207
func test_g5_aurics_disciple_with_infiltrate_attacks_a_protected_unit_from_the_screen() -> void:
	# Arrange
	var dis := _put(me, AURICS_DISCIPLE, 0)
	m.apply_status(dis, "infiltrate", 1)
	var foe := 1 - me
	_put(foe, 1, 0)
	var back := _put(foe, 1, 3)
	m.submit(me, {"t": "next_phase"})                 # Battle Phase
	await _refresh()
	# Act
	gs.selection.on_widget_pressed(_slot_widget(me, 0))
	await await_idle_frame()
	var attack := _row_button("Attack")
	assert_object(attack).is_not_null()
	attack.pressed.emit()
	await _refresh()
	assert_str(String(m.pending.get("kind", ""))).is_equal("attack_target")
	gs.selection.on_widget_pressed(_slot_widget(foe, 3))
	await _refresh()
	for i in 4:
		if not m.pending.is_empty():
			m.submit(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})
	# Assert
	assert_str(String(m.cards[back]["zone"])).is_equal("spent")
	assert_int(m.status_count(dis, "infiltrate")).is_equal(0)
