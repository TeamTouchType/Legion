extends GdUnitTestSuite
## Owner feedback of 3 Dec 2026, batch 2 (design/owner-feedback-2026-12-03.md), on the real GameScreen
## bound to a local host:
## FB-11 the turn the local player cannot enter the Battle Phase (Instant Gratification): the Battle
##       capsule is struck out in red and the phase button has a red rim; neither otherwise.
## FB-12 the rewards list: Draft, Remove, Duplicate, Upgrade, Add, a gap, then the basic-unit rewards.
## FB-13 a card pick modal (Mumen's Bounty's pile tray) over the Field: no board card behind it hovers,
##       is aimed at or turns the cursor into a reticle.
## Windowed evidence: src/dev/fb1203_match_shots.gd.

const DIR := "user://test_saves_fb1203"
const MUMENS_BOUNTY := 150

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## Turn 2 (the second player's Setup Phase); returns the active seat. `blocked`: that player cannot enter
## the Battle Phase this turn (the engine's Instant Gratification state, GameCore.battle_blocked).
func _turn2(blocked: bool) -> int:
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	var p := m.active
	if blocked:
		m.players[p]["no_battle_turn"] = m.turn
	return p


func _attach(seat: int) -> void:
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 900)
	add_child(gs)
	await gs.attach(host.seats[seat])
	await _settle()


func _settle() -> void:
	host.broadcast()
	gs.skip_effects()
	for i in 4:
		await await_idle_frame()


# ---------------------------------------------------------------- FB-11

func test_fb11_blocked_turn_strikes_out_battle_and_rims_the_button() -> void:
	# Arrange
	var p := _turn2(true)
	await _attach(p)
	# Act
	gs.sidebar.render_turnbar()
	# Assert
	assert_bool(m.battle_blocked(p)).is_true()
	assert_bool(gs.sidebar.pips.battle_blocked).is_true()
	assert_bool(gs.sidebar.pips.is_blocked(PhasePips.index_of("battle"))).is_true()
	assert_bool(gs.sidebar.pips.is_blocked(PhasePips.index_of("main1"))).is_false()
	assert_bool(gs.sidebar.phase_btn.visible).is_true()
	assert_bool(gs.sidebar.blocked_rim.visible).is_true()
	assert_object(gs.sidebar.phase_btn.find_child("BlockedRim", false, false)).is_same(gs.sidebar.blocked_rim)
	# Owner, 11 Dec 2026: no red border; the button's own lines and glow turn red.
	assert_bool(FieldButton.warning(gs.sidebar.phase_btn)).is_true()
	var hover: FieldButton.LineHover = gs.sidebar.phase_btn.get_node("LineHover")
	assert_float(float(hover.art.param("warn"))).is_equal(1.0)


func test_fb11_normal_turn_has_no_blocked_style() -> void:
	# Arrange
	var p := _turn2(false)
	await _attach(p)
	# Act
	gs.sidebar.render_turnbar()
	# Assert
	assert_bool(gs.sidebar.pips.battle_blocked).is_false()
	assert_bool(gs.sidebar.blocked_rim.visible).is_false()
	assert_bool(FieldButton.warning(gs.sidebar.phase_btn)).is_false()


func test_fb11_first_turn_strikes_out_battle_too() -> void:
	# Owner, 9 Dec 2026, batch 4: turn 1 has no Battle Phase either, so its Battle capsule is crossed out as for
	# Instant Gratification, and the phase button wears the same rim.
	await _attach(m.active)
	# Act
	gs.sidebar.render_turnbar()
	# Assert
	assert_bool(bool(gs.mv["first_turn"])).is_true()
	assert_bool(gs.sidebar.pips.battle_blocked).is_true()
	assert_bool(gs.sidebar.pips.is_blocked(PhasePips.index_of("battle"))).is_true()
	assert_bool(gs.sidebar.blocked_rim.visible).is_true()


func test_fb11_the_opponents_first_turn_is_struck_out_for_me_too() -> void:
	# The game's first turn is public: the other seat sees its Battle capsule crossed out as well.
	await _attach(1 - m.active)
	gs.sidebar.render_turnbar()
	assert_bool(gs.sidebar.pips.battle_blocked).is_true()
	assert_bool(gs.sidebar.blocked_rim.visible).is_false()   # not my button


func test_fb11_recovery_phase_keeps_the_strike_but_not_the_rim() -> void:
	# Arrange
	var p := _turn2(true)
	await _attach(p)
	gs.sidebar.render_turnbar()
	# Act: on to the Recovery Phase (the Battle Phase is skipped).
	host.handle(p, {"t": "next_phase"})
	await _settle()
	gs.sidebar.render_turnbar()
	# Assert
	assert_str(m.phase).is_equal(MatchEngine.PHASE_MAIN2)
	assert_bool(gs.sidebar.pips.battle_blocked).is_true()
	assert_bool(gs.sidebar.blocked_rim.visible).is_false()


func test_fb11_opponents_blocked_turn_is_not_shown_to_me() -> void:
	# Arrange: the other seat watches the blocked player's turn.
	var p := _turn2(true)
	await _attach(1 - p)
	# Act
	gs.sidebar.render_turnbar()
	# Assert
	assert_bool(gs.sidebar.pips.battle_blocked).is_false()
	assert_bool(gs.sidebar.blocked_rim.visible).is_false()


# ---------------------------------------------------------------- FB-12

func test_fb12_rewards_list_order_with_a_gap_before_the_basic_rewards() -> void:
	# Arrange: Bea concedes game 1; Ann chooses rewards.
	host.handle(1, {"t": "concede"})
	await _attach(0)
	# Act
	var list := gs.overlays.overlay_box.find_child("RewardList", true, false) as Control
	# Assert
	assert_object(list).is_not_null()
	var keys := []
	var gap_at := -1
	for i in list.get_child_count():
		var c := list.get_child(i)
		if c is RewardRow:
			keys.append((c as RewardRow).key)
		elif c.name == "BasicGap":
			gap_at = keys.size()
			assert_float((c as Control).custom_minimum_size.y).is_greater_equal(GameRewardPanels.BASIC_GAP)
	assert_array(keys).is_equal(["draft", "remove", "duplicate", "upgrade", "add", "basic", "extra_basic"])
	assert_int(gap_at).is_equal(5)                              # after Add, before Change basic units


# ---------------------------------------------------------------- FB-13

## Opens Mumen's Bounty's On Summon card pick (the pile tray) for the active player, with own units in
## the front row behind the tray.
func _open_pick() -> int:
	var p := _turn2(false)
	for s in 3:
		TB.unit(m, p, TB.WATER, s)
	for s in 3:
		TB.unit(m, 1 - p, TB.FIRE, s)
	for i in 3:
		TB.card(m, p, TB.WATER, "spent")
	var mb := TB.card(m, p, MUMENS_BOUNTY)
	m.players[p]["ap"] = 6
	await _attach(p)
	host.handle(p, {"t": "summon", "uid": mb, "stance": "atk"})
	for want in [TB.slot_label(4), "Attack"]:
		var opts: Array = m.pending.get("options", [])
		for i in opts.size():
			if String(opts[i].get("label", "")) == want:
				host.handle(p, {"t": "choose", "id": m.pending["id"], "indices": [i]})
				break
	await _settle()
	return p


## A point inside the card pick (the pane's card well), on none of its cards.
func _spot_in_pick() -> Vector2:
	var tr: Rect2 = gs.prompt.well.tray.get_global_rect()
	var cards := gs.prompt.well.tray.find_children("*", "CardWidget", true, false).map(func(w): return (w as Control).get_global_rect().grow(4.0))
	for yy in range(int(tr.position.y) + 2, int(tr.end.y) - 2, 3):
		for xx in range(int(tr.position.x) + 2, int(tr.end.x) - 2, 3):
			var pnt := Vector2(xx, yy)
			if not cards.any(func(cr): return (cr as Rect2).has_point(pnt)):
				return pnt
	return tr.position + Vector2(2, 2)


## The centre of a visible Field card.
func _field_card_spot() -> Vector2:
	for k in gs.board.slots.keys():
		var sl: Dictionary = gs.board.slots[k]
		var w: CardWidget = sl["widget"]
		if w.visible and not w.view.is_empty() and not w.view.get("hidden", false):
			return (sl["holder"] as Control).get_global_rect().get_center()
	return Vector2.INF


## FB-13, O19 (owner, 7 Dec 2026): the card pick is no longer a box over the Field: it sits in the prompt
## pane beside it, covering no zone, and the pointer over it hovers and aims at nothing behind it.
func test_fb13_board_card_behind_the_pick_modal_gets_no_hover() -> void:
	# Arrange
	await _open_pick()
	assert_bool(gs.prompt.well.tray.visible).override_failure_message("pending %s" % str(m.pending.get("kind", ""))).is_true()
	var well := gs.prompt.well.tray.get_global_rect()
	for k in gs.board.slots.keys():
		assert_bool(well.intersects((gs.board.slots[k]["zone_node"] as Control).get_global_rect())).override_failure_message(k).is_false()
	var spot := _spot_in_pick()
	# Act
	gs.hover.update(spot)
	# Assert: nothing behind the modal is found, hovered or aimed at.
	assert_bool(gs.hover.over_modal(spot)).is_true()
	assert_dict(gs.hover.items_under(spot, "")).is_empty()
	assert_dict(gs.hover.hv).is_empty()
	assert_int(gs.cursor.card_under(spot)).is_equal(-1)


func test_fb13_the_same_board_card_hovers_once_the_modal_is_gone() -> void:
	# Arrange: a Field card beside the pick.
	await _open_pick()
	var spot := _field_card_spot()
	assert_bool(spot != Vector2.INF).is_true()
	# Act
	var it := gs.hover.items_under(spot, "")
	# Assert: the Field around the pane hovers as usual while the pick is open.
	assert_bool(gs.hover.over_modal(spot)).is_false()
	assert_dict(it).is_not_empty()
	assert_str(String(it["kind"])).is_not_equal("hand")


func test_fb13_the_pick_modal_and_prompt_plate_are_modal_surfaces() -> void:
	# Arrange
	await _open_pick()
	# Act
	var modals := get_tree().get_nodes_in_group(GameHoverController.MODAL_GROUP)
	# Assert
	assert_bool(gs.prompt.well.tray in modals).is_true()
	assert_bool(gs.prompt.ctx_banner in modals).is_true()
