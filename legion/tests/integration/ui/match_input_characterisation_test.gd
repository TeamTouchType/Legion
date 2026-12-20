extends GdUnitTestSuite
## What the match's keys and targeting arrow do today, on the real GameScreen over a local host: Tab, Accept, Cancel and
## the arrows through a summon, a sacrifice and a Trap prompt (GameKeyboard), and where the arrow starts and ends for a
## hand card, a field card and a pile card (GameTargeting). Keys and pointer go through the window as a player's do.

const TestPointer := preload("res://tests/helpers/test_pointer.gd")
const SPARKY := 74        # unit, 0 AP
const NIMBLE_GIVER := 71  # unit, ability: apply 1 Nimble to a unit
const SOLDIER_P := 12     # unit, ability: lose 1 AP, summon a unit from your Spent in this column
const FORCEFIELD := 46    # Trap answering an attack

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var me: int


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	KeyBinds.reset_cache()
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	while m.turn < 2 or m.phase != "main1":
		m.submit(m.active, {"t": "next_phase"})
	me = m.active
	for u in m.players[me]["hand"].duplicate():   # the test's own cards only
		m.move_to_pile(u, "draw")
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[me])
	await _settle()


func after_test() -> void:
	TestPointer.park()
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()


func _settle() -> void:
	host.broadcast()
	for i in 3:
		await await_idle_frame()
	gs.skip_effects()
	gs.fx.finish_all()
	await await_idle_frame()


func _key(code: int, shift: bool = false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code as Key
		e.shift_pressed = shift
		e.pressed = down
		get_viewport().push_input(e)
	await await_idle_frame()


## Moves the pointer to `at` on the screen. Without a display only the window's own input moves it, in window pixels.
func _point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = get_window().get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await await_idle_frame()
	assert_vector(gs.get_global_mouse_position()).is_equal_approx(at, Vector2(1, 1))


func _kind() -> String:
	return String(m.pending.get("kind", ""))


func _zone(uid: int) -> String:
	return String(m.cards[uid]["zone"])


func _hand_rect(uid: int) -> Rect2:
	return (gs.hand.items[uid]["holder"] as Control).get_global_rect()


func _zone_rect(slot: int) -> Rect2:
	return (gs.fx_slot_item(me, "unit", slot)["zone_node"] as Control).get_global_rect()


# ---------------------------------------------------------------- keys: a summon

func test_summon_by_keyboard_alone_up_to_the_zone() -> void:
	# Arrange
	var uids := [TB.card(m, me, SPARKY), TB.card(m, me, SPARKY), TB.card(m, me, SPARKY)]
	await _settle()
	# Tab opens each card that can act in turn and starts again after the last; Shift+Tab goes back.
	var seen := []
	for i in 4:
		await _key(KEY_TAB)
		seen.append(gs.keyboard.kb_uid)
		assert_int(gs.selected_uid).is_equal(seen[i])
	assert_array(seen.slice(0, 3)).contains_exactly_in_any_order(uids)
	assert_int(seen[3]).is_equal(seen[0])
	await _key(KEY_TAB, true)
	assert_int(gs.keyboard.kb_uid).is_equal(seen[2])
	var first: int = seen[2]
	# The arrows walk its actions and stop at both ends.
	var acts := gs.action_row.actions_for_card(first)
	assert_int(acts.size()).is_greater(1)
	assert_int(gs.keyboard.kb_idx).is_equal(0)
	await _key(KEY_UP)
	assert_int(gs.keyboard.kb_idx).is_equal(0)
	for i in acts.size() + 2:
		await _key(KEY_DOWN)
	assert_int(gs.keyboard.kb_idx).is_equal(acts.size() - 1)
	for i in acts.size() + 2:
		await _key(KEY_LEFT)
	assert_int(gs.keyboard.kb_idx).is_equal(0)
	await _key(KEY_RIGHT)
	assert_int(gs.keyboard.kb_idx).is_equal(1)
	await _key(KEY_LEFT)
	# Accept runs the action under the keyboard: a summon, which asks for a zone.
	assert_str(String(acts[0]["t"])).is_equal("summon")
	await _key(KEY_ENTER)
	await _settle()
	assert_str(_kind()).is_equal("slot")
	assert_str(_zone(first)).is_not_equal("unit")


func test_zone_prompt_waits_for_a_zone_and_cancel_takes_the_summon_back() -> void:
	# Arrange
	var a := TB.card(m, me, SPARKY)
	await _settle()
	await _point(Vector2(2, 2))
	await _key(KEY_TAB)
	await _key(KEY_SPACE)
	await _settle()
	assert_str(_kind()).is_equal("slot")
	var phase := m.phase
	# Accept with no zone under the pointer answers nothing and ends no phase; Tab and the arrows do nothing.
	for k in [KEY_ENTER, KEY_TAB, KEY_UP, KEY_RIGHT]:
		await _key(k)
	assert_str(_kind()).is_equal("slot")
	assert_str(m.phase).is_equal(phase)
	# Cancel takes it back to the Hand, unpaid, and opens no menu.
	await _key(KEY_ESCAPE)
	await _settle()
	assert_dict(m.pending).is_empty()
	assert_str(_zone(a)).is_equal("hand")
	assert_bool(gs.menu.game_menu.visible).is_false()
	# With the pointer on a free zone, Accept places the unit there.
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	await _settle()
	await _point(_zone_rect(1).get_center())
	await _key(KEY_ENTER)
	await _settle()
	assert_str(_zone(a)).is_equal("unit")
	assert_int(m.cards[a]["slot"]).is_equal(1)
	assert_dict(m.pending).is_empty()


func test_accept_with_nothing_selected_ends_the_phase_and_cancel_opens_the_menu() -> void:
	await _key(KEY_ENTER)
	await _settle()
	assert_str(m.phase).is_equal("battle")
	await _key(KEY_ESCAPE)
	assert_bool(gs.menu.game_menu.visible).is_true()
	await _key(KEY_ESCAPE)
	assert_str(m.phase).is_equal("battle")


# ---------------------------------------------------------------- keys: a sacrifice

func test_sacrifice_by_keyboard() -> void:
	# Arrange: two units that may be sacrificed, one summoned this turn that may not.
	var a := TB.unit(m, me, TB.WATER, 0)
	var b := TB.unit(m, me, TB.FIRE, 1)
	var fresh := TB.unit(m, me, TB.WATER, 2, "atk", null, null, true)
	await _settle()
	gs.board.controls.sacrifice_btn.pressed.emit()
	await await_idle_frame()
	assert_bool(gs.sacrifice.active).is_true()
	var ap: int = m.players[me]["ap"]
	var phase := m.phase
	# Accept before a unit is chosen: refused, and the phase does not end.
	await _key(KEY_ENTER)
	assert_array([_zone(a), _zone(b), _zone(fresh)]).is_equal(["unit", "unit", "unit"])
	assert_str(m.phase).is_equal(phase)
	# Tab and the arrows walk only the two that may go.
	var seen := []
	for k in [KEY_TAB, KEY_RIGHT, KEY_DOWN]:
		await _key(k)
		seen.append(gs.sacrifice.kb_uid)
	assert_array([seen[0], seen[1]]).contains_exactly_in_any_order([a, b])
	assert_int(seen[2]).is_equal(seen[0])
	await _key(KEY_LEFT)
	assert_int(gs.sacrifice.kb_uid).is_equal(seen[1])
	await _key(KEY_TAB, true)
	assert_int(gs.sacrifice.kb_uid).is_equal(seen[0])
	# Accept sacrifices it at once and the mode stays on.
	await _key(KEY_SPACE)
	await _settle()
	assert_str(_zone(seen[0])).is_equal("spent")
	assert_str(_zone(seen[1])).is_equal("unit")
	assert_int(m.players[me]["ap"]).is_equal(ap + 1)
	assert_bool(gs.sacrifice.active).is_true()
	# Cancel only leaves the mode.
	await _key(KEY_ESCAPE)
	assert_bool(gs.sacrifice.active).is_false()
	assert_bool(gs.menu.game_menu.visible).is_false()
	assert_str(_zone(seen[1])).is_equal("unit")


# ---------------------------------------------------------------- keys and arrow: a Trap prompt

## The opponent attacks my unit in zone 0 while I hold a set Trap; returns [attacker, my unit, Trap].
func _attacked() -> Array:
	var foe := 1 - me
	var mine := TB.unit(m, me, TB.WATER, 0)
	for i in 2:
		TB.unit(m, foe, TB.WATER, i + 4, "def", 0, 10)
	var atk := TB.unit(m, foe, TB.FIRE, 1, "atk", 14)
	var trap := TB.set_card(m, me, FORCEFIELD, 1)
	m.active = foe
	m.phase = "battle"
	await _settle()
	assert_str(TB.attack(m, atk, mine)).is_empty()
	await _settle()
	assert_str(_kind()).is_equal("trap_response")
	assert_int(int(m.pending["player"])).is_equal(me)
	return [atk, mine, trap]


func test_trap_prompt_ignores_tab_and_arrows_and_accept_activates_the_trap() -> void:
	var u := await _attacked()
	var id := int(m.pending["id"])
	for k in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		await _key(k)
	assert_int(int(m.pending.get("id", -1))).is_equal(id)
	assert_int(gs.keyboard.kb_uid).is_equal(-1)
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	assert_bool(gs.keyboard.handle_key(tab)).is_false()   # left to whoever wants it
	await _key(KEY_ENTER)
	await _settle()
	assert_str(_zone(u[2])).is_equal("spent")      # the Trap was used
	assert_str(_zone(u[0])).is_equal("spent")      # and destroyed the attacker
	assert_str(_zone(u[1])).is_equal("unit")


func test_trap_prompt_cancel_skips_the_trap() -> void:
	var u := await _attacked()
	await _key(KEY_ESCAPE)
	await _settle()
	assert_str(_zone(u[2])).is_equal("backrow")
	assert_str(_zone(u[1])).is_equal("spent")      # 8 ATK against 14: the attack went through
	assert_bool(gs.menu.game_menu.visible).is_false()


func test_trap_prompt_arrow_runs_from_the_attacker_to_its_target() -> void:
	await _attacked()
	await _point(Vector2(2, 2))
	gs.targeting.update_arrow()
	_assert_arrow(gs.fx_slot_global_rect(1 - me, "unit", 1), gs.fx_slot_global_rect(me, "unit", 0))
	assert_object(gs.arrow.col).is_equal(GameTargeting.HOSTILE_COLOR)


# ---------------------------------------------------------------- the targeting arrow

## The arrow is up, from the centre of `from` to the centre of `to` (global rects).
func _assert_arrow(from: Rect2, to: Rect2) -> void:
	assert_bool(gs.arrow.on).override_failure_message("no arrow").is_true()
	var inv := gs.arrow.get_global_transform().affine_inverse()
	assert_bool(from.size != Vector2.ZERO and to.size != Vector2.ZERO).is_true()
	assert_vector(gs.arrow.a).is_equal_approx(inv * from.get_center(), Vector2(0.5, 0.5))
	assert_vector(gs.arrow.b).is_equal_approx(inv * to.get_center(), Vector2(0.5, 0.5))


func test_arrow_of_a_hand_card_runs_from_the_hand_to_the_zone_under_the_pointer() -> void:
	# Arrange
	var a := TB.card(m, me, SPARKY)
	await _settle()
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	await _settle()
	# No arrow while the pointer is on no zone.
	await _point(Vector2(2, 2))
	gs.targeting.update_arrow()
	assert_bool(gs.arrow.on).is_false()
	# Act / Assert: it follows the pointer from zone to zone.
	for slot in [1, 5]:
		await _point(_zone_rect(slot).get_center())
		gs.targeting.update_arrow()
		_assert_arrow(_hand_rect(a), _zone_rect(slot))
	# The answer takes it down and forgets the option pointed at.
	gs.targeting.hover_opt = gs.targeting.option_under_pointer()
	assert_int(gs.targeting.hover_opt).is_not_equal(-1)
	await _key(KEY_ENTER)
	assert_bool(gs.arrow.on).is_false()
	assert_int(gs.targeting.hover_opt).is_equal(-1)


func test_arrow_of_a_field_card_runs_from_its_zone_to_the_unit_under_the_pointer() -> void:
	# Arrange
	var giver := TB.unit(m, me, NIMBLE_GIVER, 4)
	TB.unit(m, me, TB.WATER, 0)
	TB.unit(m, 1 - me, TB.FIRE, 2)
	m.players[me]["ap"] = 3
	await _settle()
	host.handle(me, {"t": "ability", "uid": giver, "idx": 0})
	await _settle()
	assert_str(_kind()).is_equal("select")
	# Act / Assert: mine, then the opponent's.
	for spot in [[me, 0], [1 - me, 2]]:
		var to := gs.fx_slot_global_rect(spot[0], "unit", spot[1])
		await _point(to.get_center())
		gs.targeting.update_arrow()
		_assert_arrow(gs.fx_slot_global_rect(me, "unit", 4), to)


func test_arrow_of_a_pile_card_starts_where_the_card_is_shown() -> void:
	# Arrange: an ability summons a unit out of my Spent.
	var p := TB.unit(m, me, SOLDIER_P, 4)
	var dead := TB.card(m, me, TB.FIRE, "spent")
	m.players[me]["ap"] = 2
	await _settle()
	host.handle(me, {"t": "ability", "uid": p, "idx": 0})
	await _settle()
	# Choosing the pile card itself draws no arrow: it is on no zone.
	if _kind() == "select":
		gs.targeting.hover_opt = 0
		gs.targeting.update_arrow()
		assert_bool(gs.arrow.on).is_false()
		gs.targeting.hover_opt = -1
		TB.choose_uids(m, [dead])
		await _settle()
	assert_str(_kind()).is_equal("slot")
	# Act
	await _point(_zone_rect(1).get_center())
	gs.targeting.update_arrow()
	# Assert: from the prompt's picture of it, or the Spent pile when the prompt shows none; never the ability's unit.
	var shown: CardWidget = gs.prompt.subject_card
	var pile: Rect2 = gs.board.piles[1]["spent"].get_global_rect()
	_assert_arrow(shown.get_global_rect() if shown != null and shown.is_visible_in_tree() else pile, _zone_rect(1))
