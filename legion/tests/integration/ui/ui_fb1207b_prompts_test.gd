extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list, prompts area (design/ui-feedback-2026-12-07b.md): B18 (hovering
## a prompt-pane card shows it in the right pane), B21 (a picked list card wears only the selection corners),
## B22 (a header per source; the list is two cards wide since D3), B23 (the Trap prompt's cards and the effect text
## alone) and B24 (Activate above Skip, outside the card well; the two Skips in one text colour). B23 / B24 as
## reshaped by the owner's #1 of 16 Dec 2026 (the trigger row and one choice tile per Trap).

const MIRROR := 46                 # Sorcerer's Forcefield (a Trap that answers an attack)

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


## Opens a Trap window for the opponent of the active player (my attack, their set Trap answering it) and
## shows it from their seat. Returns [attacker uid, trap uid], or [] when no window opened.
func _trap_window() -> Array:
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
	if String(m.pending.get("kind", "")) != "trap_response":
		return []
	await gs.attach(host.seats[int(m.pending["player"])])
	for i in 6:
		await await_idle_frame()
	return [atk, tr]


## A card view of definition `id` in `zone` with `uid`, owned by `owner`.
func _card(id: int, uid: int, zone: String, owner: int) -> Dictionary:
	var c := MatchView.def_view(id)
	c["uid"] = uid
	c["zone"] = zone
	c["owner"] = owner
	c["ctl"] = owner
	return c


## Shows a pick of pile cards `cards` ({uid: view}) as my pending choice (max picks `mx`).
func _pile_pick(cards: Array, mx: int = 1) -> Dictionary:
	var opts := []
	for i in cards.size():
		opts.append({"i": i, "label": String(cards[i]["name"]), "card": cards[i]})
	var pd := {"id": 7700 + mx, "mine": true, "player": gs.me(), "kind": "select", "prompt": "Choose a unit.",
		"options": opts, "min": 1, "max": mx, "cancellable": true}
	gs.mv["pending"] = pd
	gs.multi = []
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	for i in 4:
		await await_idle_frame()
	return pd


func _well_cards() -> Array:
	return gs.prompt.tray_box.find_children("*", "CardWidget", true, false)


func _heads() -> Array:
	return gs.prompt.tray_box.get_children().filter(func(n): return (n as Node).has_meta("source_head")).map(func(n): return String(n.get_meta("source_head")))


# ---------------------------------------------------------------- B23 / B24

func test_b23_response_effect_text_drops_the_condition_and_the_activation_caption() -> void:
	var c := MatchView.def_view(MIRROR)
	var t := GamePromptBanner.response_effect_text(c)
	assert_str(t).is_not_empty()
	assert_str(t).not_contains("On Activation")
	assert_str(t).not_contains("Condition")
	var act: Array = (c.get("text_parts", []) as Array).filter(func(p): return String(p["k"]) == MatchView.PART_ACTIVATION)
	assert_int(act.size()).is_equal(1)
	assert_str(t).is_equal(String(act[0]["t"]).strip_edges())
	# Without the split sections (an older view): the same, read from the plain text.
	var plain := {"text": "Condition: If your opponent attacks:\nOn Activation: Destroy the attacker."}
	assert_str(GamePromptBanner.response_effect_text(plain)).is_equal("Destroy the attacker.")
	assert_str(GamePromptBanner.response_effect_text({})).is_empty()


## #1 (owner, 16 Dec 2026) replaced B23's cards side by side under role captions: the triggering card is one row in the
## well (its name beside it), a chevron points down to my Trap's choice tile, which shows the Trap's name and only its
## effect text (no Condition, no "On Activation" caption, no "Your response" caption).
func test_b23_trap_prompt_shows_trigger_row_then_the_traps_tile_with_the_effect_alone() -> void:
	var r := await _trap_window()
	assert_array(r).override_failure_message("no trap window: %s" % str(m.pending)).is_not_empty()
	var pr := gs.prompt
	var kids := pr.mention_row.get_children()
	assert_int(kids.size()).is_equal(1)
	assert_str(String(kids[0].get_meta("role", ""))).is_equal("attacker")
	var trig: CardWidget = kids[0].find_children("*", "CardWidget", true, false)[0]
	assert_int(int(trig.view["uid"])).is_equal(r[0])
	var tiles := pr.trap_tiles.get_children()
	assert_int(tiles.size()).is_equal(1)
	var tile := tiles[0] as GamePromptBanner.AnswerTile
	var trap := tile.card
	assert_int(int(trap.view["uid"])).is_equal(r[1])
	assert_bool(bool(trap.view.get("face_up", false))).is_true()
	# The tile under the well, the chevron between; the tile's card on the left, its text beside it.
	assert_float(tile.get_global_rect().position.y).is_greater(pr.mention_box.get_global_rect().end.y)
	assert_float(pr.trap_chevron.get_global_rect().get_center().y).is_between(pr.mention_box.get_global_rect().end.y,
		tile.get_global_rect().position.y)
	assert_float(trap.get_global_rect().end.x).is_less(tile.name_label.get_global_rect().position.x)
	# Names: the trigger's beside its card, the Trap's on its tile; no role captions.
	var names := []
	for n in (kids[0] as Node).get_children():
		if n is Label and n.has_meta("name"):
			names.append((n as Label).text)
	assert_array(names).is_equal([String(trig.view["name"])])
	assert_str(tile.name_label.text).is_equal(String(trap.view["name"]))
	assert_int(pr.ctx_banner.find_children("*", "Label", true, false).filter(func(l): return l.has_meta("role_caption")).size()).is_equal(0)
	# Only the Trap's effect text.
	assert_str(tile.effect_label.text).is_equal(GamePromptBanner.response_effect_text(trap.view))
	assert_str(tile.effect_label.text).not_contains("On Activation")
	assert_bool(tile.effect_label.is_visible_in_tree()).is_true()


## #1 (owner, 16 Dec 2026; was B24's gold Activate button directly above Skip): the Trap's tile is its Activate,
## outside the card well and above the Skips; the two Skips read in one text colour.
func test_b24_the_traps_tile_activates_it_above_the_skips() -> void:
	var r := await _trap_window()
	assert_array(r).is_not_empty()
	var pr := gs.prompt
	var col := pr.decline_col.get_children()
	assert_array(col.map(func(b): return (b as Button).text)).is_equal([EffectEngine.TRAP_SKIP, EffectEngine.TRAP_PASS_TURN])
	var tile := pr.trap_tiles.get_child(0) as GamePromptBanner.AnswerTile
	var skip := col[0] as Button
	var turn := col[1] as Button
	assert_bool(pr.mention_box.is_ancestor_of(tile)).is_false()
	assert_float(skip.global_position.y).is_greater(tile.get_global_rect().end.y)
	assert_float(tile.size.x).is_equal_approx(skip.size.x, 0.5)
	# The two Skips read in one text colour.
	assert_object(turn.get_theme_color("font_color")).is_equal(skip.get_theme_color("font_color"))
	# The tile answers the Trap.
	tile.pressed.emit()
	await await_idle_frame()
	assert_str(String(m.pending.get("kind", ""))).is_not_equal("trap_response")


# ---------------------------------------------------------------- B22

func test_b22_well_groups_head_each_source_only_when_there_are_several() -> void:
	var me := 0
	var sp := {"i": 0, "label": "a", "card": _card(1, 501, "spent", me)}
	var dr := {"i": 1, "label": "b", "card": _card(1, 502, "draw", me)}
	var sp2 := {"i": 2, "label": "c", "card": _card(1, 503, "spent", me)}
	var theirs := {"i": 3, "label": "d", "card": _card(1, 504, "spent", 1)}
	var field := {"i": 4, "label": "e", "ref": {"p": me, "zone": "unit", "slot": 0}, "card": _card(1, 505, "unit", me)}
	# One source: one group, no header.
	var one := GamePromptBanner.well_groups({"options": [sp, sp2]}, [sp, sp2], me)
	assert_int(one.size()).is_equal(1)
	assert_str(String(one[0][0])).is_empty()
	# Several: a group per source in reading order (Draw listed first still reads after Spent).
	var two := GamePromptBanner.well_groups({"options": [dr, sp, sp2, theirs]}, [dr, sp, sp2, theirs], me)
	assert_array(two.map(func(g): return String(g[0]))).is_equal(["Spent", "Draw", "Opponent's Spent"])
	assert_array((two[0][1] as Array).map(func(o): return int(o["i"]))).is_equal([0, 2])
	# A Field card picked on the board still makes the list's own cards headed.
	var mixed := GamePromptBanner.well_groups({"options": [field, sp]}, [sp], me)
	assert_array(mixed.map(func(g): return String(g[0]))).is_equal(["Spent"])
	assert_str(GamePromptBanner.option_source(field, me)).is_equal("Field")
	assert_str(GamePromptBanner.option_source({"i": 9, "label": "Skip"}, me)).is_empty()


## D3 (owner, 7 Dec 2026) replaced B22's one card wide: two cards a row (ui_feedback_2026_12_07c_prompt_test).
func test_b22_list_is_two_cards_wide_with_a_header_per_source() -> void:
	var me := gs.me()
	await _pile_pick([_card(1, 601, "spent", me), _card(110, 602, "draw", me), _card(120, 603, "spent", me)])
	var pr := gs.prompt
	assert_bool(pr.tray.visible).is_true()
	assert_array(_heads()).is_equal(["Spent", "Draw"])
	var cards := _well_cards()
	assert_int(cards.size()).is_equal(3)
	# The two Spent cards share a row; the Draw card heads its own group under them.
	var r: Array = cards.map(func(c): return (c as Control).get_global_rect())
	assert_float(r[0].position.y).is_equal_approx(r[1].position.y, 0.5)
	assert_float(r[1].position.x).is_greater(r[0].end.x)
	assert_float(r[2].position.y).is_greater(r[0].end.y)
	for c in cards:
		assert_float((c as Control).size.x).is_greater_equal(GamePromptBanner.WELL_CARD_MIN)
		assert_float((c as Control).get_global_rect().end.x).is_less_equal(pr.tray.get_global_rect().end.x)
	# One source: no header.
	await _pile_pick([_card(1, 611, "spent", me), _card(110, 612, "spent", me)])
	assert_array(_heads()).is_empty()
	assert_int(_well_cards().size()).is_equal(2)


# ---------------------------------------------------------------- B21

func test_b21_a_picked_list_card_wears_only_the_blue_glow() -> void:
	# B21, then owner 11 Dec 2026: "when selecting multiple cards for a card like plan b, we should not highlight them
	# with the corners we should highlight them with the blue glow".
	var me := gs.me()
	await _pile_pick([_card(1, 701, "spent", me), _card(110, 702, "spent", me), _card(120, 703, "spent", me)], 2)
	var before := _well_cards()
	for w in before:
		assert_bool((w as CardWidget).highlighted).is_false()   # no yellow frame on the offered cards
		assert_bool((w as CardWidget).selected).is_false()
	gs.selection.pick_option(1)
	await await_idle_frame()
	var after := _well_cards()
	assert_object(after[1]).is_same(before[1])                  # marked in place, not rebuilt
	var w1 := after[1] as CardWidget
	assert_bool(w1.picked).is_true()
	assert_bool(w1.selected).is_false()                         # no corners
	assert_bool(w1.highlighted).is_false()
	assert_int(w1.order_no).is_equal(1)
	assert_bool((after[0] as CardWidget).picked).is_false()
	gs.selection.pick_option(1)                                  # deselect
	await await_idle_frame()
	assert_bool(w1.picked).is_false()
	gs.multi = []


# ---------------------------------------------------------------- B18

func test_b18_hovering_a_list_card_shows_it_in_card_details_over_the_selection() -> void:
	var me := gs.me()
	var sel := -1
	for c in gs.pv(me).get("hand", []):
		sel = int(c["uid"])
		break
	assert_int(sel).is_not_equal(-1)
	gs.selection.select(sel)
	await _pile_pick([_card(1, 801, "spent", me), _card(110, 802, "spent", me)])
	var w := _well_cards()[1] as CardWidget
	w.mouse_entered.emit()
	await await_idle_frame()
	assert_int(int(gs.details.log_card.get("uid", -1))).is_equal(802)
	assert_str(gs.details.subject()).is_equal("log:%d" % int(w.view["id"]))
	assert_str(gs.sidebar.tabs.current).is_equal(SideTabs.DETAILS)
	assert_object(gs.prompt.peeked()).is_same(w)
	w.mouse_exited.emit()
	await await_idle_frame()
	assert_object(gs.prompt.peeked()).is_null()
	assert_int(gs.selected_uid).is_equal(sel)                   # the selection comes back
	assert_bool(gs.details.log_card.is_empty()).is_true()


func test_b18_hovering_the_trap_prompts_cards_shows_them_and_a_hidden_card_shows_nothing() -> void:
	var r := await _trap_window()
	assert_array(r).is_not_empty()
	# #1 (16 Dec 2026): hovering anywhere on the Trap's tile shows its card.
	var tile := gs.prompt.trap_tiles.get_child(0) as GamePromptBanner.AnswerTile
	tile.mouse_entered.emit()
	await await_idle_frame()
	assert_int(int(gs.details.log_card.get("uid", -1))).is_equal(r[1])
	tile.mouse_exited.emit()
	await await_idle_frame()
	assert_bool(gs.details.log_card.is_empty()).is_true()
	assert_bool(GamePromptBanner.can_peek({"hidden": true, "zone": "backrow"})).is_false()
	assert_bool(GamePromptBanner.can_peek({})).is_false()


func test_b18_the_peek_ends_with_the_choice() -> void:
	var me := gs.me()
	await _pile_pick([_card(1, 901, "spent", me)])
	var w := _well_cards()[0] as CardWidget
	w.mouse_entered.emit()
	assert_object(gs.prompt.peeked()).is_same(w)
	gs.mv["pending"] = {}
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	assert_object(gs.prompt.peeked()).is_null()
	assert_bool(gs.details.log_card.is_empty()).is_true()


## Owner, 9 Dec 2026, batch 4: a Trap prompt's Activate was taller (it felt cramped at the confirm height). #1 (16 Dec
## 2026): the Activate is now the Trap's choice tile, never shorter than that Activate was.
func test_batch4_the_traps_activate_is_never_cramped() -> void:
	assert_float(GamePromptBanner.TILE_MIN_ROOM).is_greater_equal(GamePromptBanner.CONFIRM_H)
	assert_float(GamePromptBanner.CONFIRM_H).is_greater(GamePromptBanner.SKIP_H)   # 10 Dec 2026: every gold answer this tall
