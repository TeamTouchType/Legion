extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026 on the match board (group D), on the real match screen:
##  #1  the attack indicator shows the fight's HP result: "-4 HP" green when the opponent loses it, red when I do,
##      nothing when nobody loses HP (owner, 14 Dec 2026: "show nothing when 0hp"); read from the authority's battle forecast (BattleOps.battle_preview);
##  #16 Energy Dispel's "Choose one" prompt sits in the left prompt pane, not the top strip over the field;
##  #22 the phase button glows red only while pressing it skips straight to the Recovery Phase, in a deep red;
##  #28 a killing blow's attacker stays above the set Traps (and the other field cards) through its slow-motion
##      wind-up, even when the game ending drops the hover from it.

const ENERGY_DISPEL := 140
const INSTANT_GRAT := 228   # Spell: +2 AP now; next turn -2 AP and no Battle Phase (no target)

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	CardInspector.close_all()


func after_test() -> void:
	CardInspector.close_all()
	UIStyle.reduce_motion = false


## Opens the match screen for seat `p`.
func _attach(p: int) -> void:
	# A 1600 x 1000 window (the screen fills its parent, as in the game)
	var holder: Control = auto_free(Control.new())
	holder.size = Vector2(1600, 1000)
	add_child(holder)
	gs = GameScreen.new()
	gs.size = Vector2(1600, 1000)
	holder.add_child(gs)
	await gs.attach(host.seats[p])
	await await_idle_frame()


func _refresh() -> void:
	host.broadcast()
	await await_idle_frame()


func _frames(n: int) -> void:
	for i in n:
		await await_idle_frame()


## Answers whatever is pending with its first option (end-of-turn discards and the like).
func _drain() -> void:
	for i in 12:
		if m.pending.is_empty():
			return
		m.submit(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Moves the game on to the first turn after the opening one, in its Setup Phase.
func _to_turn2() -> void:
	var guard := 0
	while m.turn < 2 and guard < 8:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()


func _free_slot(p: int) -> int:
	for s in 6:
		if int(m.players[p]["units"][s]) == -1:
			return s
	return -1


func _clear_units(p: int) -> void:
	for s in 6:
		var u := int(m.players[p]["units"][s])
		if u != -1:
			m.players[p]["units"][s] = -1
			m.cards[u]["zone"] = "spent"
			m.players[p]["spent"].append(u)


# ---------------------------------------------------------------- #1 the HP result on the attack indicator

func test_hp_result_of_a_won_fight_is_the_opponents_loss_in_green() -> void:
	# Arrange: my 20 ATK against their 16 ATK (owner's example)
	await _attach(m.active)
	var a := m.active
	var mine := TB.unit(m, a, TB.WATER, _free_slot(a), "atk", 20, 10)
	var theirs := TB.unit(m, 1 - a, TB.WATER, _free_slot(1 - a), "atk", 16, 10)
	# Act
	var hp := GameCombatPreview.hp_result(m.battle_preview(mine, theirs))
	# Assert
	assert_array(hp).is_equal([{"text": "-4 HP", "key": "good"}])


func test_hp_result_of_a_lost_fight_is_my_loss_in_red() -> void:
	await _attach(m.active)
	var a := m.active
	var mine := TB.unit(m, a, TB.WATER, _free_slot(a), "atk", 16, 10)
	var theirs := TB.unit(m, 1 - a, TB.WATER, _free_slot(1 - a), "atk", 20, 10)
	assert_array(GameCombatPreview.hp_result(m.battle_preview(mine, theirs))).is_equal([{"text": "-4 HP", "key": "bad"}])


func test_hp_result_of_a_tie_or_a_defense_stance_fight_is_no_hp_lost() -> void:
	await _attach(m.active)
	var a := m.active
	var mine := TB.unit(m, a, TB.WATER, _free_slot(a), "atk", 18, 10)
	var even := TB.unit(m, 1 - a, TB.WATER, _free_slot(1 - a), "atk", 18, 10)
	var wall := TB.unit(m, 1 - a, TB.WATER, _free_slot(1 - a), "def", 10, 12)
	# Assert: a tie trades the units and costs nobody HP; beating a Defense-stance unit deals no damage (no Pierce)
	assert_array(GameCombatPreview.hp_result(m.battle_preview(mine, even))).is_empty()   # owner, 14 Dec 2026: "show nothing when 0hp"
	assert_array(GameCombatPreview.hp_result(m.battle_preview(mine, wall))).is_empty()   # owner, 14 Dec 2026: "show nothing when 0hp"


func test_hp_result_against_defense_stance_reads_the_def_and_pierce() -> void:
	await _attach(m.active)
	var a := m.active
	var weak := TB.unit(m, a, TB.WATER, _free_slot(a), "atk", 8, 10)
	var strong := TB.unit(m, a, TB.WATER, _free_slot(a), "atk", 30, 10)
	var wall := TB.unit(m, 1 - a, TB.WATER, _free_slot(1 - a), "def", 40, 12)
	m.cards[strong]["st"]["pierce"] = 1
	# Assert: 8 ATK into 12 DEF costs me 4; 30 ATK with Pierce into 12 DEF costs them 18
	assert_array(GameCombatPreview.hp_result(m.battle_preview(weak, wall))).is_equal([{"text": "-4 HP", "key": "bad"}])
	assert_array(GameCombatPreview.hp_result(m.battle_preview(strong, wall))).is_equal([{"text": "-18 HP", "key": "good"}])


func test_hp_result_of_a_direct_attack_is_the_full_damage_and_burn_is_mine() -> void:
	await _attach(m.active)
	var a := m.active
	var u := TB.unit(m, a, TB.WATER, _free_slot(a), "atk", 22, 10)
	assert_array(GameCombatPreview.hp_result(m.battle_preview(u, -1))).is_equal([{"text": "-22 HP", "key": "good"}])
	m.cards[u]["st"]["burn"] = 3
	assert_array(GameCombatPreview.hp_result(m.battle_preview(u, -1))).is_equal(
		[{"text": "-22 HP", "key": "good"}, {"text": "-3 HP", "key": "bad"}])
	assert_array(GameCombatPreview.hp_result({})).is_empty()


func test_aiming_an_attack_puts_the_hp_result_on_the_arrow_and_leaving_clears_it() -> void:
	# Arrange: my Battle Phase, my 20 ATK attacker aiming at their 16 ATK unit
	_to_turn2()
	var a := m.active
	_clear_units(1 - a)
	var mine := TB.unit(m, a, TB.WATER, 0, "atk", 20, 10)
	var theirs := TB.unit(m, 1 - a, TB.WATER, 1, "atk", 16, 10)
	assert_str(m.submit(a, {"t": "next_phase"})).is_equal("")
	await _attach(a)
	assert_str(m.submit(a, {"t": "attack", "uid": mine})).is_equal("")
	await _refresh()
	await _frames(2)
	# Act: point at the target
	var opt := gs.selection.option_for_ref(1 - a, "unit", int(m.cards[theirs]["slot"]))
	assert_int(opt).is_not_equal(-1)
	gs.targeting.hover_opt = opt
	await _frames(3)
	# Assert: the arrow carries the green "-4 HP"
	assert_str(gs.preview.verdict).is_equal("good")
	assert_array(gs.arrow.hp).is_equal([{"text": "-4 HP", "key": "good"}])
	var sz := gs.arrow.hp_size()
	assert_float(sz.x).is_greater(30.0)
	# Leaving the target clears it
	gs.targeting.hover_opt = -1
	await _frames(3)
	assert_array(gs.arrow.hp).is_empty()
	assert_array(gs.preview.hp).is_empty()


func test_hp_tag_sits_beside_the_verdict_disk_clear_of_the_arrow() -> void:
	var sz := Vector2(80, 28)
	var vc := Vector2(500, 400)
	var area := Vector2(1600, 1000)
	# An attack up the board: right of the arrowhead (on from the disk, away from the target's stat badges), clear of
	# the disk (radius 16)
	var up := ArrowLayer.hp_rect(vc, Vector2(0, -1), sz, area)
	assert_float(up.get_center().y).is_equal(vc.y - ArrowLayer.HP_AHEAD)
	assert_float(up.position.x).is_greater_equal(vc.x + 16.0)
	# A sideways arrow: over the arrowhead
	var side := ArrowLayer.hp_rect(vc, Vector2(1, 0), sz, area)
	assert_float(side.get_center().x).is_equal(vc.x + ArrowLayer.HP_AHEAD)
	assert_float(side.end.y).is_less_equal(vc.y - 16.0)
	# A diagonal arrow up the board: on its upper side (never down over the target's stat badges)
	for dir in [Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
		assert_float(ArrowLayer.hp_rect(vc, dir, sz, area).get_center().y).is_less(vc.y - ArrowLayer.HP_AHEAD * 0.7)
	# A diagonal arrow: the tag's box never touches the arrow's line through the disk
	for dir in [Vector2(0.7, -0.7), Vector2(-0.7, -0.7), Vector2(0.4, 0.9)]:
		var r := ArrowLayer.hp_rect(vc, dir, sz, area)
		var n := Vector2(-dir.y, dir.x).normalized()
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		var sides := corners.map(func(c): return signf((c - vc).dot(n)))
		assert_bool(sides.all(func(v): return v == sides[0] and v != 0.0)).is_true()
	# Near the right edge: the other side
	var edge := ArrowLayer.hp_rect(Vector2(1580, 400), Vector2(0, -1), sz, area)
	assert_float(edge.end.x).is_less_equal(1580.0 - 16.0)
	# At the top of the layer, an arrow running sideways: below instead
	var top := ArrowLayer.hp_rect(Vector2(500, 20), Vector2(1, 0), sz, area)
	assert_float(top.position.y).is_greater_equal(20.0 + 16.0)


# ---------------------------------------------------------------- #16 Energy Dispel's prompt in the left pane

func test_energy_dispel_prompts_sit_in_the_left_pane() -> void:
	# Arrange: the opponent casts a Spell into my set Energy Dispel (a long headline and effect)
	var a := m.active
	var me := 1 - a
	TB.set_card(m, me, ENERGY_DISPEL, 0)
	await _attach(me)
	TB.cast(m, a, INSTANT_GRAT)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	# Act: the response prompt
	await _show_prompt()
	# Assert: in the left column, between the plates (it used to overflow the column and move to the top strip)
	_assert_in_left_pane()
	# Act: I activate it; its "Choose one"
	assert_str(TB.choose(m, ["Activate Energy Dispel"])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("mode")
	await _show_prompt()
	# Assert
	_assert_in_left_pane()


func _show_prompt() -> void:
	await _refresh()
	for i in 4:
		gs.skip_effects()
		await _frames(3)
	await _frames(24)   # the side-fit check settles (compact, then tight) over a few frames each


func _assert_in_left_pane() -> void:
	var pb := gs.prompt
	assert_bool(pb.ctx_banner.visible).is_true()
	assert_bool(pb.layout == GamePromptBanner.Layout.TOP_STRIP).is_false()
	assert_float(pb.ctx_banner.position.x).is_equal_approx(FieldGeo.PLATE_X, 1.0)
	var opp_plate := gs.board.plates[0] as Control
	assert_float(pb.ctx_banner.position.y).is_greater(opp_plate.position.y + opp_plate.size.y - 1.0)
	var mine_plate := gs.board.plates[1] as Control
	assert_float(pb.ctx_banner.position.y + pb.ctx_banner.size.y).is_less_equal(mine_plate.position.y + 0.5)


# ---------------------------------------------------------------- #22 the phase button's red glow

func test_phase_button_glows_red_only_when_it_skips_to_recovery() -> void:
	var mv := {"active": 0, "phase": "main1"}
	# Setup Phase, my turn: red only when the button goes straight to the Recovery Phase
	assert_bool(GameSidebar.skips_battle(mv, GameSidebar.RECOVERY_LABEL, 0, false)).is_true()
	assert_bool(GameSidebar.skips_battle(mv, "Go to Battle Phase", 0, false)).is_false()
	# The Battle Phase's own "Go to Recovery" and the Recovery Phase never warn
	assert_bool(GameSidebar.skips_battle({"active": 0, "phase": "battle"}, GameSidebar.RECOVERY_LABEL, 0, false)).is_false()
	assert_bool(GameSidebar.skips_battle({"active": 0, "phase": "main2"}, "End turn", 0, false)).is_false()
	# Not on the opponent's turn, nor for a spectator
	assert_bool(GameSidebar.skips_battle({"active": 1, "phase": "main1"}, GameSidebar.RECOVERY_LABEL, 0, false)).is_false()
	assert_bool(GameSidebar.skips_battle(mv, GameSidebar.RECOVERY_LABEL, 0, true)).is_false()


func test_phase_button_warning_follows_the_game_turn_by_turn() -> void:
	# The opening turn has no Battle Phase: red in its Setup Phase
	var a := m.active
	await _attach(a)
	await _refresh()
	var b := gs.sidebar.phase_btn
	assert_bool(FieldButton.warning(b)).is_true()
	# Its Recovery Phase: not red
	assert_str(m.submit(a, {"t": "next_phase"})).is_equal("")
	await _refresh()
	assert_str(String(m.phase)).is_equal("main2")
	assert_bool(FieldButton.warning(b)).is_false()
	# My next turn with a Battle Phase: not red in Setup, Battle or Recovery
	_drain()
	assert_str(m.submit(a, {"t": "next_phase"})).is_equal("")
	_drain()
	assert_str(m.submit(m.active, {"t": "next_phase"})).is_equal("")
	_drain()
	assert_str(m.submit(m.active, {"t": "next_phase"})).is_equal("")
	_drain()
	assert_str(m.submit(m.active, {"t": "next_phase"})).is_equal("")
	_drain()
	assert_int(m.active).is_equal(a)
	await _refresh()
	assert_str(String(m.phase)).is_equal("main1")
	assert_bool(FieldButton.warning(b)).is_false()
	assert_str(m.submit(a, {"t": "next_phase"})).is_equal("")
	await _refresh()
	assert_str(String(m.phase)).is_equal("battle")
	assert_bool(FieldButton.warning(b)).is_false()
	# A turn whose Battle Phase is blocked (Instant Gratification): red again in its Setup Phase
	m.phase = "main1"
	m.players[a]["no_battle_turn"] = m.turn
	await _refresh()
	assert_bool(FieldButton.warning(b)).is_true()


func test_warning_red_is_a_deep_saturated_red() -> void:
	# Arrange: a primary button in warning
	var b: Button = auto_free(FieldButton.primary("Go to Recovery"))
	add_child(b)
	await await_idle_frame()
	# Act
	FieldButton.set_warning(b, true)
	FieldButton.set_pulse(b, true)
	# Assert: the glow, the lines' tint and their near-white cores all go a deep red
	var lh := b.get_node_or_null(^"LineHover") as FieldButton.LineHover
	assert_float(float(lh.art.param("warn"))).is_equal(1.0)
	var pulse := b.get_node_or_null(^"LinePulse") as FieldButton.LinePulse
	var glow: Color = pulse.param("tint")
	for c in [glow, FieldButton.WARN_GLOW]:
		assert_float(c.r).is_greater(0.9)
		assert_float(c.g).is_less(0.2)
		assert_float(c.b).is_less(0.2)
	var sh: Shader = load(GiltButton.LINE_SHADER)
	assert_bool(sh.code.contains("uniform vec3 warn_tint : source_color = vec3(1.0, 0.13, 0.08);")).is_true()
	assert_bool(sh.code.contains("core_range")).is_true()
	# Off again: the gold glow comes back, with no error
	FieldButton.set_warning(b, false)
	assert_float(float(lh.art.param("warn"))).is_equal(0.0)
	var back: Variant = pulse.param("tint")
	assert_bool(back == null or (back as Color).g > 0.5).is_true()


# ---------------------------------------------------------------- #28 the killing blow above the set Traps

func test_a_dropped_hover_keeps_the_layer_an_animation_raised_the_card_to() -> void:
	await _attach(m.active)
	var holder: Control = auto_free(Control.new())
	# An animation raised it, then the hover lifted and dropped it
	holder.z_index = UiLayers.FX_CARD_FRONT
	holder.set_meta(&"hv_z0", UiLayers.FX_CARD_FRONT)
	holder.z_index = UiLayers.LIFTED_CARD
	GameHoverController.drop_z(holder)
	assert_int(holder.z_index).is_equal(UiLayers.FX_CARD_FRONT)
	# Lifted at rest, then the animation raised it while lifted: the drop leaves the animation's layer
	holder.set_meta(&"hv_z0", 0)
	holder.z_index = UiLayers.FX_CARD_FRONT
	GameHoverController.drop_z(holder)
	assert_int(holder.z_index).is_equal(UiLayers.FX_CARD_FRONT)
	# An ordinary hover: back to 0
	holder.set_meta(&"hv_z0", 0)
	holder.z_index = UiLayers.LIFTED_CARD
	GameHoverController.drop_z(holder)
	assert_int(holder.z_index).is_equal(0)


func test_killing_blow_attacker_stays_above_a_set_trap_through_its_wind_up() -> void:
	# Arrange: my Battle Phase, my unit in front of my set Trap, the opponent on 5 HP with no units
	_to_turn2()
	var a := m.active
	_clear_units(1 - a)
	_clear_units(a)
	var att := TB.unit(m, a, TB.WATER, 0, "atk", 30, 10)
	TB.set_card(m, a, ENERGY_DISPEL, 0)
	m.players[1 - a]["hp"] = 5
	assert_str(m.submit(a, {"t": "next_phase"})).is_equal("")
	await _attach(a)
	await _refresh()
	gs.skip_effects()
	await _frames(3)
	# The pointer rests on my attacker (it was clicked to attack): the hover lifts it
	var it := gs.selection.item_for_uid(att)
	assert_dict(it).is_not_empty()
	var holder: Control = it["holder"]
	var centre := holder.get_global_rect().get_center()
	gs.hover.forced = true
	gs.hover.set_hover(it)
	await _frames(2)
	var trap_it: Dictionary = gs.board.slot_item(a, "backrow", 0)
	var trap_holder: Control = trap_it["holder"]
	# Act: the killing direct attack
	assert_str(TB.attack(m, att, -1)).is_equal("")
	_drain()
	host.broadcast()
	# Assert: from the start of the wind-up to its impact the attacker draws above the Trap (the game ending blocks
	# the hover, which drops the attacker as the wind-up starts)
	var lowest := 9999
	var raised := false
	var t0 := Time.get_ticks_msec()
	var until := t0 + int(FxStrike.lethal_impact_at() * 1000.0)
	while Time.get_ticks_msec() < until:
		gs.hover.update(centre)
		await await_idle_frame()
		if holder.z_index >= UiLayers.FX_CARD_FRONT:
			raised = true
		if raised:
			lowest = mini(lowest, holder.z_index)
	assert_bool(raised).is_true()
	assert_int(lowest).is_greater_equal(UiLayers.FX_CARD_FRONT)
	assert_int(lowest).is_greater(trap_holder.z_index)
