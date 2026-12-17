extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, prompts area (design/ui-feedback-2026-12-07.md): O9 (an action button
## that does not activate), F8 (Summon Attack / Summon Defense), F11 (Esc skips; a bigger Skip), O5 (the
## response prompt's "Activate" and no button tooltips), O6 (each Skip on its own line), O16 (a full-width
## Confirm), O19 (a pile or declared-card choice in the pane's scrolling card well), O17 (the docked wait
## notice stays on screen), F5 (the duel controls as regular Gilt buttons) and G2 (a 0-cost card at 0 AP).

const SIPHONOPHORE := 157          # Once per turn: draw a card
const SPARKY := 74                 # 0-cost unit
const FOG_OF_WAR := 81             # 0-cost spell
const ENERGY_CAPTURE := 85         # 0-cost trap
const MIRROR := 46                 # Sorcerer's Forcefield (a Trap that answers an attack)
const PREMONITION := 235           # An Auspicious Premonition: "Declare a card name"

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
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()


func _row_button(label: String) -> Button:
	if gs.action_row.stack == null or not is_instance_valid(gs.action_row.stack):
		return null
	for b in gs.action_row.stack.get_children():
		if (b as Button).text == label:
			return b
	return null


func _row_labels() -> Array:
	if gs.action_row.stack == null or not is_instance_valid(gs.action_row.stack):
		return []
	return gs.action_row.stack.get_children().map(func(b): return (b as Button).text)


func _push_mouse(pos: Vector2, button: int = 0, pressed: bool = false) -> void:
	var ev: InputEvent
	if button == 0:
		var mm := InputEventMouseMotion.new()
		mm.position = pos
		mm.global_position = pos
		mm.relative = Vector2(2, 0)
		ev = mm
	else:
		var mb := InputEventMouseButton.new()
		mb.position = pos
		mb.global_position = pos
		mb.button_index = button
		mb.pressed = pressed
		ev = mb
	get_viewport().push_input(ev, true)


func _ability_label(uid: int) -> String:
	for a in gs.action_row.actions_for_card(uid):
		if String(a["t"]) == "ability":
			return String(a["label"])
	return ""


# ---------------------------------------------------------------- O9

## O9 regression: resting on an action button until its tooltip delay has passed opened Godot's tooltip
## window right under the pointer (the themed shadow grew it over the 10 px offset), and the click that
## followed went to that window; the action never ran ("it takes several presses"). TooltipGuard and the
## project's tooltip offset keep the window off the pointer, so the first click after a long rest acts.
func test_o9_a_click_after_resting_on_an_action_button_runs_it() -> void:
	# Arrange: my unit with a once-per-turn ability, selected, its row open.
	var u := TB.unit(m, m.active, SIPHONOPHORE, 1)
	host.broadcast()
	await await_idle_frame()
	gs.selection.select(u)
	await await_idle_frame()
	var b := _row_button(_ability_label(u))
	assert_object(b).is_not_null()
	assert_str(b.tooltip_text).is_not_empty()     # the button keeps its tooltip (TooltipGuard keeps it off the pointer)
	var pos := b.get_global_rect().get_center()
	var sent := gs.debug_sent
	# Act: the pointer rests on the button past the tooltip delay, then clicks once.
	_push_mouse(pos)
	await await_millis(int(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5) * 1000.0) + 500)
	_push_mouse(pos, MOUSE_BUTTON_LEFT, true)
	await await_idle_frame()
	_push_mouse(pos, MOUSE_BUTTON_LEFT, false)
	await await_idle_frame()
	# Assert
	assert_int(gs.debug_sent - sent).is_equal(1)


## O9: an action fires on the press itself, so a row rebuilt before the release cannot lose the click.
func test_o9_action_fires_on_press_even_if_the_row_is_rebuilt_before_release() -> void:
	var u := TB.unit(m, m.active, SIPHONOPHORE, 1)
	host.broadcast()
	await await_idle_frame()
	gs.selection.select(u)
	await await_idle_frame()
	var b := _row_button(_ability_label(u))
	var pos := b.get_global_rect().get_center()
	var sent := gs.debug_sent
	_push_mouse(pos)
	await await_idle_frame()
	_push_mouse(pos, MOUSE_BUTTON_LEFT, true)
	gs.action_row.rebuild()        # e.g. a view applied between the press and the release
	await await_idle_frame()
	_push_mouse(pos, MOUSE_BUTTON_LEFT, false)
	await await_idle_frame()
	assert_int(gs.debug_sent - sent).is_equal(1)


## O9: a rebuild for the same card (its actions changed under it) swaps the buttons in place, fully
## opaque, without the entrance motion; a newly selected card's row still rises in.
func test_o9_same_card_rebuild_keeps_buttons_still() -> void:
	var u := TB.unit(m, m.active, SIPHONOPHORE, 1)
	host.broadcast()
	await await_idle_frame()
	gs.selection.select(u)
	await await_idle_frame()
	gs.action_row.rebuild()
	for b in gs.action_row.stack.get_children():
		assert_float((b as Control).modulate.a).is_equal(1.0)


# ---------------------------------------------------------------- F8

func test_f8_a_hand_unit_offers_summon_attack_and_summon_defense() -> void:
	var u := TB.card(m, m.active, TB.WATER)
	m.players[m.active]["ap"] = 5
	host.broadcast()
	await await_idle_frame()
	gs.selection.select(u)
	await await_idle_frame()
	assert_array(_row_labels()).contains_exactly(["Summon Attack", "Summon Defense"])


func test_f8_each_summon_button_sends_its_stance() -> void:
	var u := TB.card(m, m.active, TB.WATER)
	m.players[m.active]["ap"] = 5
	host.broadcast()
	await await_idle_frame()
	var sent: Array = []
	var acts := gs.action_row.actions_for_card(u)
	for a in acts:
		sent.append(String(a.get("stance", "")))
	assert_array(sent).contains_exactly(["atk", "def"])
	# Summon Attack runs the summon (zone choice next).
	gs.selection.select(u)
	await await_idle_frame()
	_row_button("Summon Attack").pressed.emit()
	await await_idle_frame()
	assert_str(String(m.pending.get("kind", ""))).is_equal("slot")


func test_f8_stance_variants_keep_other_actions_and_tutorial_offers_attack_only() -> void:
	var cast := {"t": "cast", "uid": 3, "label": "Cast", "ok": true}
	assert_array(GameActionRow.stance_variants(cast)).is_equal([cast])
	var named := {"t": "summon", "uid": 3, "stance": "atk", "label": "Summon", "ok": true}
	assert_array(GameActionRow.stance_variants(named)).is_equal([named])
	var plain := {"t": "arcane", "uid": 3, "label": "Summon", "ok": true}
	var two := GameActionRow.stance_variants(plain)
	assert_array(two.map(func(a): return a["label"])).contains_exactly(["Summon Attack", "Summon Defense"])
	assert_array(GameActionRow.stance_variants(plain, true).map(func(a): return a["stance"])).contains_exactly(["atk"])


# ---------------------------------------------------------------- G2

## G2: a 0-cost unit, Spell and Trap glow and offer their actions with 0 AP (the UI only follows the
## authority's legal actions; it never checks AP itself).
func test_g2_zero_cost_cards_are_ready_and_playable_at_zero_ap() -> void:
	var p := m.active
	var u := TB.card(m, p, SPARKY)
	var s := TB.card(m, p, FOG_OF_WAR)
	var t := TB.card(m, p, ENERGY_CAPTURE)
	m.players[p]["ap"] = 0
	host.broadcast()
	await await_idle_frame()
	for uid in [u, s, t]:
		assert_bool(gs.board.ready_uids.has(uid)).is_true()
		assert_bool((gs.hand.items[uid]["widget"] as CardWidget).is_ready_on()).is_true()
		assert_array(gs.action_row.actions_for_card(uid)).is_not_empty()


## Owner, 11 Dec 2026: "mumen is letting me arcane summon but doesn't have the blue glow?": a field unit whose Runes
## let it Arcane Summon (its own "Arcane Summon" button) glows as ready.
func test_a_unit_that_can_arcane_summon_glows_ready() -> void:
	var p := m.active
	var u := TB.unit(m, p, 1, 1)                          # Basic Mage
	m.apply_status(u, "rune", 2)
	TB.card(m, p, 222, "extra")                           # Noble Arthur, Arcane, 1 Rune
	m.players[p]["ap"] = 8
	host.broadcast()
	await await_idle_frame()
	var kinds := (gs.mv.get("actions", []) as Array).filter(func(a): return a["ok"] and int(a.get("uid", -1)) == u).map(func(a): return String(a["t"]))
	assert_array(kinds).contains(["arcane_tribute"])
	assert_bool(gs.board.ready_uids.has(u)).is_true()


# ---------------------------------------------------------------- F11 / O5 / O6

## Opens a Trap window for the opponent of the active player: my direct attack, their set Trap answering it.
func _open_trap_window() -> bool:
	var me := m.active
	var o := 1 - me
	for i in 2:
		TB.unit(m, me, TB.WATER, i + 4, "def", 0, 10)
	var atk := TB.unit(m, me, TB.FIRE, 0, "atk", 14)
	var tr := m._create_instance(MIRROR, o)
	m.cards[tr]["zone"] = "backrow"
	m.cards[tr]["slot"] = 1
	m.cards[tr]["ctl"] = o
	m.cards[tr]["set_turn"] = m.turn - 1
	m.players[o]["backrow"][1] = tr
	m.turn = maxi(m.turn, 2)
	m.phase = "battle"
	host.broadcast()
	host.handle(me, {"t": "attack", "uid": atk, "mode": "direct"})
	if String(m.pending.get("kind", "")) == "attack_target":
		for i in m.pending["options"].size():
			if not m.pending["options"][i].has("uid"):
				host.handle(me, {"t": "choose", "id": m.pending["id"], "indices": [i]})
				break
	return String(m.pending.get("kind", "")) == "trap_response"


func test_o5_o6_f11_trap_prompt_activate_and_skips() -> void:
	# Arrange: the opponent's Trap window, shown from their seat.
	var ok := _open_trap_window()
	assert_bool(ok).override_failure_message("no trap window: %s" % str(m.pending)).is_true()
	await gs.attach(host.seats[int(m.pending["player"])])
	await await_idle_frame()
	var pr := gs.prompt
	# Assert O5: one Activate, no tooltip on any prompt button. #1 (owner, 16 Dec 2026; was B24's Activate button
	# above Skip): the Trap's choice tile is its Activate, outside the card well, above the Skips.
	var buttons: Array = pr.ctx_banner.find_children("*", "Button", true, false)
	var activate := buttons.filter(func(b): return b is GamePromptBanner.AnswerTile)
	assert_int(activate.size()).is_equal(1)
	assert_bool(pr.mention_box.is_ancestor_of(activate[0])).is_false()
	assert_float((activate[0] as Control).get_global_rect().end.y).is_less_equal(pr.decline_col.get_global_rect().position.y)
	for b in buttons:
		assert_str((b as Button).tooltip_text).override_failure_message((b as Button).text).is_empty()
	# Assert O6 / F11: each declining answer on its own line, Skip first and the bigger one.
	var declines: Array = pr.decline_col.get_children().filter(func(b): return (b as Node).has_meta("decline"))
	assert_int(declines.size()).is_equal(2)
	assert_str((declines[0] as Button).text).is_equal(EffectEngine.TRAP_SKIP)
	assert_str((declines[1] as Button).text).is_equal(EffectEngine.TRAP_PASS_TURN)
	assert_float((declines[0] as Button).custom_minimum_size.y).is_equal(GamePromptBanner.SKIP_H)
	assert_bool((declines[0] as Button).custom_minimum_size.y > (declines[1] as Button).custom_minimum_size.y).is_true()
	# Act F11: Esc skips the effect.
	var pid := int(m.pending["id"])
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	gs.keyboard.handle_key(esc)
	await await_idle_frame()
	assert_bool(m.pending.is_empty() or int(m.pending.get("id", -1)) != pid).is_true()
	assert_bool(gs.menu.game_menu.visible).is_false()


func test_f11_skip_option_prefers_the_plain_skip() -> void:
	var pd := {"mine": true, "options": [{"i": 0, "label": EffectEngine.TRAP_PASS_TURN}, {"i": 1, "label": EffectEngine.TRAP_SKIP},
		{"i": 2, "label": "Activate X", "card": {"uid": 5}}]}
	assert_int(GameSelection.skip_option(pd)).is_equal(1)
	assert_int(GameSelection.skip_option({"mine": true, "options": [{"i": 0, "label": "Yes"}, {"i": 1, "label": "No"}]})).is_equal(1)
	assert_int(GameSelection.skip_option({"mine": true, "options": [{"i": 0, "label": "Yes"}]})).is_equal(-1)
	assert_int(GameSelection.skip_option({"mine": false, "options": [{"i": 0, "label": "Skip"}]})).is_equal(-1)


# ---------------------------------------------------------------- O16 / O19

func test_o19_o16_pile_choice_sits_in_the_pane_with_a_full_width_confirm() -> void:
	# Arrange: a Spirit summon pays from Spent (a multi-pick of pile cards), in turn 2's Setup Phase.
	while m.turn < 2 or m.phase != "main1":
		m.submit(m.active, {"t": "next_phase"})
	await gs.attach(host.seats[m.active])
	var p := m.active
	for id in [1, 110, 120, 1, 110]:
		TB.card(m, p, id, "spent")
	var spirit := TB.card(m, p, 171, "extra")   # Flying Sandworm, Spirit
	m.players[p]["ap"] = 5
	host.broadcast()
	await await_idle_frame()
	assert_str(m.validate(p, {"t": "spirit", "uid": spirit})).is_empty()
	host.handle(p, {"t": "spirit", "uid": spirit, "stance": "atk"})
	await await_idle_frame()
	await await_millis(200)
	var pr := gs.prompt
	assert_bool(pr.tray.visible).is_true()
	# The well is inside the pane, beside the Field (never over a zone).
	assert_bool(pr.ctx_banner.is_ancestor_of(pr.tray)).is_true()
	var well := pr.tray.get_global_rect()
	for k in gs.board.slots:
		assert_bool(well.intersects((gs.board.slots[k]["zone_node"] as Control).get_global_rect())).override_failure_message(k).is_false()
	# The pane stays above my own plate (long lists scroll inside it).
	var plate := (gs.board.plates[1] as Control).get_global_rect()
	assert_float(pr.ctx_banner.get_global_rect().end.y).is_less_equal(plate.position.y)
	# O16: the Confirm spans the pane.
	var confirm := pr.banner_btns.find_child("ConfirmButton", true, false) as Button
	assert_object(confirm).is_not_null()
	assert_float(confirm.custom_minimum_size.y).is_equal(GamePromptBanner.CONFIRM_H)
	assert_int(confirm.size_flags_horizontal & Control.SIZE_EXPAND).is_not_zero()


func test_o19_declared_card_names_show_as_cards_in_the_well() -> void:
	var pd := {"kind": "mode", "mine": true, "options": [{"i": 0, "label": "Basic Mage"}, {"i": 1, "label": "Sparky"}]}
	var dc := GamePromptBanner.declare_cards(pd)
	assert_int(dc.size()).is_equal(2)
	assert_str(String(dc[1]["name"])).is_equal("Sparky")
	assert_dict(GamePromptBanner.declare_cards({"kind": "mode", "mine": true, "options": [{"i": 0, "label": "Water"}]})).is_empty()


## B22 / D3 (owner, 7 Dec 2026, replaces O19's columns): the list is two cards wide, the cards sharing the
## pane's width (their edges kept clear for the selection corners), capped by WELL_CARD_MAX and by the height given.
func test_o19_well_columns_follow_the_pane_width() -> void:
	var w := GamePromptBanner.well_card_w(264.0)
	assert_float(w).is_greater(80.0)
	assert_float(2.0 * w + GamePromptBanner.WELL_GAP).is_less_equal(264.0 - 18.0 - 2.0 * GamePromptBanner.WELL_EDGE)
	assert_float(GamePromptBanner.well_card_w(264.0, INF, 1)).is_greater(180.0)
	assert_float(GamePromptBanner.well_card_w(2000.0)).is_equal(GamePromptBanner.WELL_CARD_MAX)
	assert_float(GamePromptBanner.well_card_w(60.0)).is_equal(GamePromptBanner.WELL_CARD_MIN)
	assert_float(GamePromptBanner.well_card_w(264.0, 200.0) / GiltCardFace.ASPECT).is_less_equal(200.5)


# ---------------------------------------------------------------- O17 / F5

func test_o17_docked_wait_notice_fits_the_dock_width() -> void:
	assert_float(WaitNotice.dock_scale_for(300.0, 0.0)).is_equal(WaitNotice.DOCK_SCALE)
	assert_float(WaitNotice.dock_scale_for(300.0, 600.0)).is_equal(WaitNotice.DOCK_SCALE)
	assert_float(WaitNotice.dock_scale_for(500.0, 270.0) * 500.0).is_equal_approx(270.0, 0.01)
	# On the screen: a long name docked under the opponent's plate stays inside the window.
	m.players[1 - m.active]["name"] = "The Ashen Court of the Long Night"
	host.broadcast()
	await await_idle_frame()
	var wn := gs.prompt.wait_chip as WaitNotice
	wn.show_text("The Ashen Court of the Long Night is choosing…")
	wn._appear()
	wn._settle()
	wn.dock_k = 1.0
	wn.pop = 1.0
	wn._apply()
	var r := Rect2(wn.position + wn.size / 2.0 - wn.size * wn.scale.x / 2.0, wn.size * wn.scale.x)
	assert_float(r.position.x).is_greater_equal(0.0)
	assert_bool(wn.sub.visible).is_false()
	wn.show_text("")


func test_f5_duel_controls_are_regular_gilt_buttons() -> void:
	var b := GameActionRow.ActionButton.new("Sacrifice Unit", "sacrifice_pick")
	add_child(b)
	assert_bool(b.plain).is_true()
	var want: StyleBoxFlat = FieldButton.styles("secondary")["normal"]
	var got := b.get_theme_stylebox("normal") as StyleBoxFlat
	assert_object(got.bg_color).is_equal(want.bg_color)
	assert_object(got.border_color).is_equal(want.border_color)
	b.latched = true
	assert_bool(b.is_processing()).is_false()          # no breathing ember glow
	assert_object((b.get_theme_stylebox("normal") as StyleBoxFlat).border_color).is_equal((FieldButton.styles("secondary")["hover"] as StyleBoxFlat).border_color)
	var row_b := GameActionRow.ActionButton.new("Attack", "attack")
	add_child(row_b)
	assert_bool(row_b.plain).is_false()
	b.queue_free()
	row_b.queue_free()


## F8 follow-up: the Extra Deck pile view offers Summon Attack / Summon Defense in the action row's Gilt
## box (ActionButton), with the stance glyphs, like the card's own row.
func test_f8_extra_pile_summon_buttons_are_action_row_boxes() -> void:
	# Arrange: turn 2's Setup Phase, a Spirit unit payable from Spent.
	while m.turn < 2 or m.phase != "main1":
		m.submit(m.active, {"t": "next_phase"})
	await gs.attach(host.seats[m.active])
	var p := m.active
	TB.card(m, p, 1, "spent")
	var spirit := TB.card(m, p, 171, "extra")
	m.players[p]["ap"] = 5
	host.broadcast()
	await await_idle_frame()
	# Act
	gs.details.show_pile("extra")
	for i in 3:
		await await_idle_frame()
	# Assert
	var row := gs.details.pile_row(spirit)
	assert_object(row).is_not_null()
	var btns := row.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("summon_kind"))
	assert_array(btns.map(func(b): return (b as Button).text)).contains_exactly(["Summon Attack", "Summon Defense"])
	for b in btns:
		assert_bool(b is GameActionRow.ActionButton).is_true()
	assert_array(btns.map(func(b): return (b as GameActionRow.ActionButton).to_stance)).contains_exactly(["atk", "def"])
