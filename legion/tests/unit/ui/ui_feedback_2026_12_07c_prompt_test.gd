extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, third list (design/ui-feedback-2026-12-07c.md), prompt pane: D3 (the card
## list of a choice is two cards wide; the header's expand button opens the same cards big in a modal with a
## close button, where a pick answers like the list's own) and D4 (a left click on the field never cancels
## the pending choice; Esc and right-click still do). On the real GameScreen bound to a local host.

const TARGET_UNIT := 71     # Faerie Flight, ability: Apply 1 Nimble to a unit (a cancellable board pick; Tyde's was until the 2026-12-08 sheet)

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var me: int


## A seat that records my commands instead of sending them (a choice faked on the view has no engine side).
class SpySeat extends SeatClient:
	var sent: Array = []

	func send(cmd: Dictionary) -> void:
		sent.append(cmd)


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"], "mode": "bot"})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	me = m.active
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[me])
	gs.skip_effects()
	await await_idle_frame()


# ---------------------------------------------------------------- fixtures

## A card view of definition `id` in `zone` with `uid`, mine.
func _card(id: int, uid: int, zone: String) -> Dictionary:
	var c := MatchView.def_view(id)
	c["uid"] = uid
	c["zone"] = zone
	c["owner"] = gs.me()
	c["ctl"] = gs.me()
	return c


## Five of my Spent cards (uids 901..905).
func _spent_cards() -> Array:
	var out := []
	var ids := [1, 110, 120, 1, 110]
	for i in ids.size():
		out.append(_card(ids[i], 901 + i, "spent"))
	return out


## Shows a cancellable pick among pile cards `cards` as my pending choice (max picks `mx`), with my
## commands recorded by a SpySeat. Returns the spy.
func _pile_pick(cards: Array, mx: int = 1) -> SpySeat:
	var spy: SpySeat = auto_free(SpySeat.new())
	spy.seat = gs.client.seat
	gs.client = spy
	var opts := []
	for i in cards.size():
		opts.append({"i": i, "label": String(cards[i]["name"]), "card": cards[i]})
	gs.mv["pending"] = {"id": 7700 + mx, "mine": true, "player": gs.me(), "kind": "select", "prompt": "Choose a unit.",
		"options": opts, "min": 1, "max": mx, "cancellable": true}
	gs.multi = []
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	for i in 6:
		await await_idle_frame()
	return spy


func _well_cards() -> Array:
	return gs.prompt.tray_box.find_children("*", "CardWidget", true, false)


func _expand() -> GiltRoundButton:
	return (gs.prompt.ctx_banner as PromptPlate).expand_button


func _open_modal() -> Control:
	_expand().pressed.emit()
	await await_idle_frame()
	return gs.prompt.options_modal


func _kinds(spy: SpySeat) -> Array:
	return spy.sent.map(func(c): return String(c["t"]))


func _push_key(k: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = down
		gs.get_viewport().push_input(ev, true)
	await await_idle_frame()


func _push_click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = at
		ev.button_index = button
		ev.pressed = down
		gs.get_viewport().push_input(ev, true)
	await await_idle_frame()
	gs.skip_effects()


## Opens Faerie Flight's targeted ability (a cancellable board pick on the real engine); returns its pending id.
func _open_target_pick() -> int:
	var u := TB.unit(m, me, TARGET_UNIT, 0)
	TB.unit(m, 1 - me, TB.WATER, 1)
	host.broadcast()
	gs.skip_effects()
	var act := {}
	for a in gs.mv.get("actions", []):
		if String(a["t"]) == "ability" and int(a.get("uid", -1)) == u and a["ok"]:
			act = a
	assert_bool(act.is_empty()).override_failure_message("no targeted ability offered").is_false()
	gs.action_row.run_action(u, act)
	gs.skip_effects()
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(bool(m.pending.get("cancellable", false))).is_true()
	return int(m.pending["id"])


## Global centres of every board zone that does not answer the pending choice (its card when one is there).
func _non_target_zone_points() -> Array:
	var out := []
	for k in gs.board.slots:
		var sl: Dictionary = gs.board.slots[k]
		var parts := (k as String).split(":")
		var p := gs.me() if parts[0] == "1" else 1 - gs.me()
		if gs.selection.option_for_ref(p, String(sl["zone"]), int(parts[2])) != -1:
			continue
		var w: CardWidget = sl["widget"]
		out.append(((w if w.visible else sl["bg"]) as Control).get_global_rect().get_center())
	return out


# ---------------------------------------------------------------- D3: two cards wide

func test_well_card_width_fits_two_cards_across_the_pane() -> void:
	# Arrange: the pane body of the side column at 1600 x 1000 is about 264 px wide.
	var body := 264.0
	# Act
	var w := GamePromptBanner.well_card_w(body)
	# Assert: two cards and their gap fit inside the well's padding and edges; one column is twice as wide.
	assert_int(GamePromptBanner.WELL_COLS).is_equal(2)
	assert_float(2.0 * w + GamePromptBanner.WELL_GAP).is_less_equal(body - 18.0 - 2.0 * GamePromptBanner.WELL_EDGE)
	assert_float(w).is_greater_equal(GamePromptBanner.WELL_CARD_MIN)
	assert_float(GamePromptBanner.well_card_w(body, INF, 1)).is_greater(w * 1.8)


func test_pile_choice_lists_cards_two_per_row_inside_the_well() -> void:
	# Arrange / Act: a pick among five Spent cards.
	await _pile_pick(_spent_cards())
	var pr := gs.prompt
	var cards := _well_cards()
	# Assert: rows of two (left, right), the fifth alone on the third row, every card inside the well.
	assert_bool(pr.tray.visible).is_true()
	assert_int(cards.size()).is_equal(5)
	var r: Array = cards.map(func(c): return (c as Control).get_global_rect())
	assert_float(r[0].position.y).is_equal_approx(r[1].position.y, 0.5)
	assert_float(r[1].position.x).is_greater(r[0].end.x)
	assert_float(r[2].position.x).is_equal_approx(r[0].position.x, 0.5)
	assert_float(r[2].position.y).is_greater(r[0].end.y)
	assert_float(r[4].position.y).is_greater(r[2].end.y)
	var well: Rect2 = pr.tray.get_global_rect()
	for rc in r:
		assert_float((rc as Rect2).position.x).is_greater_equal(well.position.x)
		assert_float((rc as Rect2).end.x).is_less_equal(well.end.x)


# ---------------------------------------------------------------- D3: the big modal

func test_expand_button_shows_only_while_the_pane_lists_cards() -> void:
	# Arrange / Act: a card list, then the choice ends.
	await _pile_pick(_spent_cards())
	var shown := _expand().is_visible_in_tree()
	gs.mv["pending"] = {}
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	await await_idle_frame()
	# Assert: an icon button (no text), there only with the list.
	assert_bool(shown).is_true()
	assert_str(_expand().icon_name).is_equal("maximize")
	assert_str(_expand().tooltip_text).is_empty()
	assert_bool(_expand().visible).is_false()


func test_expand_button_opens_a_modal_holding_every_option_big() -> void:
	# Arrange
	await _pile_pick(_spent_cards())
	var small := (_well_cards()[0] as Control).size.x
	# Act
	var modal := await _open_modal()
	await await_idle_frame()
	# Assert: one big card per option, in the list's order, over the screen.
	assert_object(modal).is_not_null()
	assert_bool(gs.prompt.options_open()).is_true()
	assert_bool(modal.is_visible_in_tree()).is_true()
	var ws: Array = modal.card_widgets()
	assert_array(ws.map(func(w): return int((w as Node).get_meta("option")))).is_equal([0, 1, 2, 3, 4])
	assert_array(ws.map(func(w): return int((w as CardWidget).view["uid"]))).is_equal([901, 902, 903, 904, 905])
	assert_float((ws[0] as Control).size.x).is_greater(small * 1.5)
	assert_int(modal.z_index).is_greater(gs.prompt.ctx_banner.z_index)


func test_picking_a_card_in_the_modal_answers_the_choice_and_closes_it() -> void:
	# Arrange
	var spy := await _pile_pick(_spent_cards())
	var modal := await _open_modal()
	# Act: pick the third card.
	(modal.card_widgets()[2] as CardWidget).pressed.emit(modal.card_widgets()[2])
	await await_idle_frame()
	# Assert: the same answer as the list's card, and the modal is gone.
	assert_array(spy.sent).is_equal([{"t": "choose", "id": 7701, "indices": [2]}])
	assert_bool(gs.prompt.options_open()).is_false()


func test_multi_pick_in_the_modal_marks_the_card_and_its_confirm_answers() -> void:
	# Arrange: pick two of five.
	var spy := await _pile_pick(_spent_cards(), 2)
	var modal := await _open_modal()
	var ws: Array = modal.card_widgets()
	# Act: two picks, then the modal's Confirm.
	(ws[1] as CardWidget).pressed.emit(ws[1])
	(ws[3] as CardWidget).pressed.emit(ws[3])
	await await_idle_frame()
	var still_open: bool = gs.prompt.options_open()
	# Owner, 11 Dec 2026: picked cards of a multi-pick glow blue (picked), not the selection corners.
	var marked: bool = (ws[1] as CardWidget).picked and (ws[3] as CardWidget).picked and not (ws[1] as CardWidget).selected
	var order := [(ws[1] as CardWidget).order_no, (ws[3] as CardWidget).order_no]
	var confirm: Button = modal.confirm_button()
	assert_object(confirm).is_not_null()
	assert_bool(confirm.disabled).is_false()
	confirm.pressed.emit()
	await await_idle_frame()
	# Assert
	assert_bool(still_open).is_true()
	assert_bool(marked).is_true()
	assert_array(order).is_equal([1, 2])
	assert_array(spy.sent).is_equal([{"t": "choose", "id": 7702, "indices": [1, 3]}])
	assert_bool(gs.prompt.options_open()).is_false()


func test_close_button_closes_the_modal_and_keeps_the_choice() -> void:
	# Arrange
	var spy := await _pile_pick(_spent_cards())
	var modal := await _open_modal()
	# Act
	modal.close_button().pressed.emit()
	await await_idle_frame()
	# Assert: nothing sent; the choice and its list are still up.
	assert_bool(gs.prompt.options_open()).is_false()
	assert_array(spy.sent).is_empty()
	assert_bool(gs.prompt.tray.visible).is_true()
	assert_int(int(gs.pending().get("id", -1))).is_equal(7701)


func test_esc_closes_the_modal_without_cancelling_then_cancels_the_choice() -> void:
	# Arrange
	var spy := await _pile_pick(_spent_cards())
	await _open_modal()
	# Act: Esc once (the modal), then again (the choice).
	await _push_key(KEY_ESCAPE)
	var after_first := _kinds(spy)
	var closed: bool = not gs.prompt.options_open()
	await _push_key(KEY_ESCAPE)
	# Assert
	assert_bool(closed).is_true()
	assert_array(after_first).is_empty()
	assert_array(_kinds(spy)).is_equal(["cancel"])


func test_the_modal_closes_when_the_choice_ends() -> void:
	# Arrange
	await _pile_pick(_spent_cards())
	await _open_modal()
	# Act: the choice is answered elsewhere (a new view without it).
	gs.mv["pending"] = {}
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	await await_idle_frame()
	# Assert
	assert_bool(gs.prompt.options_open()).is_false()


# ---------------------------------------------------------------- D4: field clicks keep the choice

func test_left_click_on_the_field_with_a_choice_pending_does_not_cancel_it() -> void:
	# Arrange: a cancellable target pick on the real engine.
	var pid := await _open_target_pick()
	var sent := gs.debug_sent
	var points := _non_target_zone_points()
	points.append_array([Vector2(800, 500), Vector2(20, 500), Vector2(800, 20), Vector2(1590, 990)])
	for uid in gs.hand.items:
		points.append((gs.hand.items[uid]["widget"] as Control).get_global_rect().get_center())
	assert_int(points.size()).is_greater(10)
	# Act: left-click every zone that answers nothing, the bare table and the Hand.
	for at in points:
		await _push_click(at)
	# Assert: nothing sent; the same choice is still waiting.
	assert_int(gs.debug_sent).is_equal(sent)
	assert_int(int(m.pending.get("id", -1))).is_equal(pid)
	assert_bool(gs.prompt.ctx_banner.visible).is_true()


func test_reclicking_a_card_with_a_choice_pending_plays_no_cancel_cue() -> void:
	# Arrange: a choice up, and a Hand card that does not answer it.
	await _open_target_pick()
	var uid := -1
	for u in gs.hand.items:
		if gs.selection.option_for_uid(u) == -1:
			uid = u
	assert_int(uid).is_not_equal(-1)
	var at := (gs.hand.items[uid]["widget"] as Control).get_global_rect().get_center()
	await _push_click(at)
	await await_idle_frame()
	Sfx.debug_ui.clear()
	# Act: click it again (it deselects).
	await _push_click(at)
	await await_idle_frame()
	# Assert: no "cancel" cue, which would sound like the choice was cancelled.
	assert_array(Sfx.debug_ui).not_contains(["cancel"])


func test_esc_with_a_choice_pending_still_cancels_it() -> void:
	# Arrange
	var pid := await _open_target_pick()
	# Act
	await _push_key(KEY_ESCAPE)
	gs.skip_effects()
	# Assert
	assert_int(int(m.pending.get("id", -1))).is_not_equal(pid)


func test_right_click_on_the_field_with_a_choice_pending_does_not_cancel_it() -> void:
	# Arrange: owner, 7 Dec 2026 (D4): the click that cancelled the prompt was a right-click.
	var pid := await _open_target_pick()
	var sent := gs.debug_sent
	var points: Array[Vector2] = []
	for k in gs.board.slots:
		var sl: Dictionary = gs.board.slots[k]
		if (k as String).begins_with("1:unit:") and not (sl["widget"] as CardWidget).visible:
			points.append((sl["bg"] as Control).get_global_rect().get_center())
	points.append_array([Vector2(800, 500), Vector2(20, 500), Vector2(800, 20)])
	assert_int(points.size()).is_greater(3)
	# Act: right-click every empty zone of mine and the bare table.
	for at in points:
		await _push_click(at, MOUSE_BUTTON_RIGHT)
	# Assert: nothing sent; the same choice is still waiting.
	assert_int(gs.debug_sent).is_equal(sent)
	assert_int(int(m.pending.get("id", -1))).is_equal(pid)
	assert_bool(gs.prompt.ctx_banner.visible).is_true()


func test_right_click_with_no_choice_pending_still_clears_the_selection() -> void:
	# Arrange: my own Hand card selected, nothing pending.
	assert_bool(gs.pending().is_empty()).is_true()
	var uid: int = gs.hand.items.keys()[0]
	gs.selection.select(uid)
	assert_int(gs.selected_uid).is_equal(uid)
	# Act
	await _push_click(Vector2(800, 500), MOUSE_BUTTON_RIGHT)
	# Assert
	assert_int(gs.selected_uid).is_equal(-1)


func test_modal_with_many_options_stays_on_screen_and_scrolls() -> void:
	# Arrange: a multi-pick among twelve cards (evidence 2026-12-07d: the panel grew to 2523 px tall and its
	# Confirm sat off the screen).
	var cards := []
	for i in 12:
		cards.append(_card([1, 110, 120][i % 3], 901 + i, "spent"))
	await _pile_pick(cards, 2)
	var modal := await _open_modal()
	for i in 4:
		await await_idle_frame()
	# Act
	var panel: Control = modal.get_node("Panel")
	var pr := panel.get_global_rect()
	var cr: Rect2 = modal.confirm_button().get_global_rect()
	var screen := Rect2(Vector2.ZERO, gs.size)
	# Assert: the panel and its Confirm lie inside the window; the cards scroll instead.
	assert_bool(screen.grow(0.5).encloses(pr)).is_true()
	assert_bool(pr.grow(0.5).encloses(cr)).is_true()
	assert_float(panel.get_combined_minimum_size().y).is_less_equal(gs.size.y)
