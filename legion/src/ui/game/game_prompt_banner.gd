class_name GamePromptBanner
extends RefCounted
## My pending choice: the plate that asks it, its answers, and where the plate stands. The plate holds the question beside
## its source card (the lead row), the response strip (PromptResponseStrip), a status line or cost circles, a scrolling
## choice area (option buttons, the Type grid, the card list of PromptWell), then Confirm, the declines and Cancel. What
## the choice means comes from PromptRules, the buttons from PromptButtons.

## Where the plate stands: the free column beside the board, the same column with less and less room, or the strip over
## the board when the column cannot hold it.
enum Layout { SIDE, COMPACT, TIGHT, TOP_STRIP }

## The plate's header.
const TAG := "YOUR DECISION"
## Width of the plate in the top strip.
const BANNER_MIN_W := 300.0
const BANNER_MAX_W := 380.0
## Width of the side column: its narrowest and widest, and the width under which the headline is set smaller.
const BANNER_SIDE_MIN_W := 170.0
const BANNER_SIDE_MAX_W := 300.0
const BANNER_NARROW_W := 240.0
## Gap between the plate and its neighbours.
const BANNER_GAP := 12.0
## Headline size, its size in a narrow or compact column, and the same for an exact payment (whose cost circles say the
## rest). A long title steps down to HEADLINE_MIN_PX to stay within HEADLINE_MAX_LINES lines.
const HEADLINE_PX := 15
const HEADLINE_NARROW_PX := 14
const HEADLINE_PAY_PX := 15
const HEADLINE_PAY_NARROW_PX := 14
const HEADLINE_MAX_LINES := 3
const HEADLINE_MIN_PX := 12
## The source card beside the question, and its size in a compact column.
const SUBJECT_CARD := Vector2(72, 108)
const SUBJECT_CARD_COMPACT := Vector2(56, 84)
## Gap between the Type grid's columns, and the most columns.
const TYPE_GRID_SEP := 10
const TYPE_GRID_MAX_COLS := 3
## Long choices scroll inside the plate; the scroll never gets shorter than this.
const SCROLL_MIN_H := 150.0
## A new choice this soon after my own command is part of that action and sounds no alert (ms).
const PROMPT_ALERT_QUIET_MS := 1500
## Frames after the plate is placed before its settled size is read: first by the card list, then by the column check,
## which must see the plate as the list left it. HousePanel.fit settles within 4.
const WELL_SETTLE_FRAMES := 5
const COLUMN_SETTLE_FRAMES := 6

## The host screen this component works on.
var gs: GameScreen
## The plate.
var ctx_banner: PanelContainer
## The plate's header label, the question, and the status line under it.
var banner_tag: Label
var banner_title: Label
var banner_sub: RichTextLabel
## The row holding the source card and the question.
var lead_row: HBoxContainer
## The card the choice is about; its box is hidden when there is none.
var subject_box: PanelContainer
var subject_card: CardWidget
## Circles of an exact material cost (shown only for exact-total choices).
var cost_pips: CostPips
## The scrolling choice area and its column: the option buttons in a flow, a Type choice's grid (its column count
## follows the plate's width, so every row is even), the options one per row, and the card list.
var choice_area: ScrollArea
var choice_col: VBoxContainer
var banner_flow: HFlowContainer
var type_grid: GridContainer
var banner_list: VBoxContainer
## The answers that stay under the choice area: a multi-pick's Confirm, a board pick's other options.
var banner_btns: VBoxContainer
## The declining answers, one per line, never scrolled away; and the row of the Cancel button.
var decline_col: VBoxContainer
var cancel_row: HBoxContainer
## The cards a response prompt shows, with its answer tiles.
var strip: PromptResponseStrip
## The list of cards offered from piles.
var well: PromptWell
## The pane card whose details the right pane shows.
var peek: PromptPeek
## Where the plate stands now.
var layout: Layout = Layout.SIDE
## Hash of the prompt last rendered (0 forces a re-render).
var prompt_sig: int = 0

var _has_subject := false
## The current choice pays an exact total (the cost circles replace the status line).
var _exact_pay := false
## The status line ("" for none).
var _how: String = ""
## The prompt the plate last animated for.
var _shown_pid: int = -2
## The most height the whole plate may take where it stands.
var _scroll_avail: float = 100000.0
## Prompt + column for which the side column needed the compact layout, then the tight one, then proved too short.
var _compact_key: int = 0
var _tight_key: int = 0
var _overflow_key: int = 0
var _well_settle_gen := 0


func _init(screen: GameScreen) -> void:
	gs = screen
	peek = PromptPeek.new(gs)
	strip = PromptResponseStrip.new(gs, peek)
	well = PromptWell.new(gs, peek)


# ---------------------------------------------------------------- building

## Builds the (hidden) plate into the screen.
func build() -> void:
	var plate := PromptPlate.new()
	ctx_banner = plate
	ctx_banner.visible = false
	ctx_banner.z_index = UiLayers.BANNER
	ctx_banner.add_to_group(GameHoverController.MODAL_GROUP)   # nothing behind it hovers
	gs.add_child(ctx_banner)
	banner_tag = plate.title_label
	banner_tag.text = TAG
	_build_lead(plate)
	strip.build(plate, plate.body)
	_build_status(plate.body)
	_build_choice_area(plate)
	banner_btns = _answer_column("AnswerColumn")
	plate.body.add_child(banner_btns)
	decline_col = _answer_column("DeclineColumn")
	decline_col.visible = false
	plate.body.add_child(decline_col)
	cancel_row = HBoxContainer.new()
	cancel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cancel_row.visible = false
	plate.body.add_child(cancel_row)


## The lead row: the source card at the left as its image only (the compact Gilt token; Card details has its text), the
## question beside it. Right-click the card to inspect it in full.
func _build_lead(plate: PromptPlate) -> void:
	banner_title = plate.add_headline("", HEADLINE_PX, false, 8.0, true)
	StatusHelp.watch_label(banner_title)
	subject_box = PanelContainer.new()
	subject_box.name = "SubjectCard"
	subject_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	subject_box.visible = false
	subject_box.mouse_filter = Control.MOUSE_FILTER_PASS
	subject_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var h := BoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subject_box.add_child(h)
	subject_card = CardWidget.new().setup(null, "board")
	GameUi.resize_card(subject_card, SUBJECT_CARD)
	subject_card.auto_hover = false
	subject_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	subject_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	subject_card.right_pressed.connect(func(w): gs.inspect.inspect_widget(w))
	subject_card.mouse_entered.connect(func(): peek.peek(subject_card, true))
	subject_card.mouse_exited.connect(func(): peek.peek(subject_card, false))
	h.add_child(subject_card)
	CardShadow.attach(subject_card, 10.0, 4.0, Color(0, 0, 0, 0.7))
	lead_row = HBoxContainer.new()
	lead_row.name = "LeadRow"
	lead_row.add_theme_constant_override("separation", 12)
	lead_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.body.add_child(lead_row)
	plate.body.move_child(lead_row, banner_title.get_index())
	banner_title.reparent(lead_row)
	banner_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lead_row.add_child(subject_box)
	lead_row.move_child(subject_box, 0)


## The status line and the cost circles.
func _build_status(col: VBoxContainer) -> void:
	banner_sub = RichTextLabel.new()
	banner_sub.bbcode_enabled = true
	banner_sub.fit_content = true
	banner_sub.custom_minimum_size = Vector2(40, 21)
	banner_sub.scroll_active = false
	banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_sub.mouse_filter = Control.MOUSE_FILTER_PASS
	StatusHelp.watch_rich(banner_sub)
	banner_sub.add_theme_font_size_override("normal_font_size", 14)
	banner_sub.add_theme_font_size_override("bold_font_size", 14)
	banner_sub.add_theme_font_override("normal_font", Gilt.body_font())
	banner_sub.add_theme_font_override("bold_font", Gilt.body_font(600))
	col.add_child(banner_sub)
	cost_pips = CostPips.new()
	cost_pips.visible = false
	col.add_child(cost_pips)


func _build_choice_area(plate: PromptPlate) -> void:
	choice_area = ScrollArea.new()
	choice_area.name = "ChoiceArea"
	choice_area.visible = false
	choice_area.mouse_filter = Control.MOUSE_FILTER_PASS
	choice_area.set_fade_tint(Color(Gilt.MODAL_FILL, 0.97))
	plate.body.add_child(choice_area)
	choice_col = VBoxContainer.new()
	choice_col.name = "ChoiceColumn"
	choice_col.add_theme_constant_override("separation", 6)
	choice_area.set_content(choice_col)
	choice_col.minimum_size_changed.connect(_update_scroll_min)
	banner_flow = HFlowContainer.new()
	banner_flow.add_theme_constant_override("h_separation", 6)
	banner_flow.add_theme_constant_override("v_separation", 6)
	choice_col.add_child(banner_flow)
	type_grid = GridContainer.new()
	type_grid.add_theme_constant_override("h_separation", TYPE_GRID_SEP)
	type_grid.add_theme_constant_override("v_separation", 6)
	type_grid.visible = false
	choice_col.add_child(type_grid)
	banner_list = VBoxContainer.new()
	banner_list.add_theme_constant_override("separation", 6)
	banner_list.visible = false
	choice_col.add_child(banner_list)
	well.build(plate, choice_col)


func _answer_column(node_name: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = node_name
	v.add_theme_constant_override("separation", 6)
	return v


# ---------------------------------------------------------------- showing the choice

## The plate and its card list follow the pending choice (rebuilt only when it changes).
func render() -> void:
	var view := gs.view
	var mv := gs.mv
	var pd := gs.pending()
	var sig := hash([view.get("stage", ""), view.get("net", {}), pd, mv.get("active", -1), mv.get("winner", -1), mv.get("resolving", false),
		gs.multi, view.get("deck_ready", []), view.get("you", 0)])
	if sig == prompt_sig:
		return
	# A Fusion started from the Extra Deck list answers its "which Fusion unit" prompt with the unit the player chose
	# there; the plate then shows the next step instead.
	if gs.fusion.answer_prompt():
		return
	prompt_sig = sig
	gs.targeting.hover_opt = -1
	var was_peek := peek.active()
	_render_plate(pd)
	_render_well(pd)
	if not ctx_banner.visible:
		peek.end()              # the choice is over; the right pane shows what it did before
	elif was_peek:
		peek.retake.call_deferred(ctx_banner)  # a card rebuilt under the still pointer keeps the right pane


## The plate for choice `pd`: what is being chosen and its answers, or hidden when no choice of mine is pending.
func _render_plate(pd: Dictionary) -> void:
	var on: bool = not pd.is_empty() and pd.get("mine", false) and not gs.overlays.overlay.visible and gs.view.get("stage", "") == "game"
	ctx_banner.visible = on
	if not on:
		strip.disarm()
	_animate(on, int(pd.get("id", -1)) if on else -1)
	for box in [banner_btns, cancel_row, banner_flow, banner_list, type_grid, decline_col]:
		GameUi.clear(box)
	for box in [cancel_row, banner_flow, banner_list, type_grid, decline_col]:
		(box as Control).visible = false
	_exact_pay = false
	strip.unlight()
	if not on:
		choice_area.visible = false
		return
	_render_question(pd)
	_render_answers(pd)
	_sync_choice_area()
	if pd["cancellable"] and not gs.view.has("tutorial"):   # a forced tutorial step has no Cancel button
		var x := PromptPlate.CancelButton.new()
		x.pressed.connect(gs.selection.cancel)
		cancel_row.add_child(x)
		cancel_row.visible = true
	place_banner()


## The headline, the source card, the strip and the status. Only data is written under the question (a multi-pick's
## count, an exact cost's circles): the highlighted zones and cards and the buttons say the rest.
func _render_question(pd: Dictionary) -> void:
	var c := subject_for(pd)
	banner_title.text = PromptRules.headline(pd, String(c.get("name", "")))
	_has_subject = not c.is_empty()
	subject_box.visible = _has_subject and layout != Layout.TOP_STRIP
	if _has_subject:
		subject_card.setup(PromptRules.pane_view(c), "board")
		GameUi.resize_card(subject_card, SUBJECT_CARD)
	strip.render(pd, layout == Layout.TOP_STRIP)
	_how = PromptRules.multi_status(pd, gs.multi) if int(pd["max"]) > 1 else ""
	var ep := PromptRules.exact_payment(pd, gs.multi)
	_exact_pay = not ep.is_empty()
	cost_pips.visible = _exact_pay
	if _exact_pay:
		cost_pips.set_payment(int(ep["need"]), ep["costs"])
		cost_pips.tooltip_text = PromptRules.exact_status(ep)
	update_banner_sub()


## The answers: cards and zones are picked on the board, declared names in the card list and a response on its tile; every
## other option is a button here. The declining options come last, each on its own line.
func _render_answers(pd: Dictionary) -> void:
	var pick := gs.selection.board_targeting()
	var type_choice := PromptRules.is_type_choice(pd)
	var status_choice := not type_choice and PromptRules.is_status_choice(pd)
	var in_grid := type_choice or (status_choice and not pick)
	var declare := {} if pick else PromptRules.declare_cards(pd)
	var row: Control = (banner_btns as Control) if pick else (type_grid as Control) if in_grid else (banner_list as Control) if _is_list(pd) else (banner_flow as Control)
	for o in pd["options"]:
		var idx: int = o["i"]
		var label := String(o["label"])
		var decline := PromptRules.is_decline(label)
		if (pick and (o.has("ref") or o.has("slot") or o.has("card"))) or declare.has(idx) or (not decline and strip.answers(idx)):
			continue
		var b := _answer_button(pd, label, idx in gs.multi, pick, in_grid)
		_wire_answer(b, idx)
		if PromptRules.is_main_answer(pd, o, 0, pick):
			b.set_meta(PromptRules.MAIN_META, true)
		if decline:
			b.set_meta("decline", true)
			decline_col.add_child(b)
			continue
		if row == banner_list or row == banner_btns:
			PromptButtons.list_button(b)
		row.add_child(b)
	_order_declines()
	decline_col.visible = decline_col.get_child_count() > 0
	if int(pd["max"]) > 1:
		banner_btns.add_child(_confirm_button(pd))
	if not pick and row.get_child_count() > 0:
		row.visible = true
	if in_grid:
		PromptButtons.even_type_widths(row)


## True when the options of `pd` go one per row.
func _is_list(pd: Dictionary) -> bool:
	return String(pd["kind"]) in PromptRules.LIST_KINDS or PromptRules.has_decline(pd) or String(pd["kind"]) == "stance" \
		or (pd.get("options", []) as Array).size() > 4 or PromptRules.has_long_option(pd)


## The button of the option labelled `label` of `pd`, `chosen` when a multi-pick has it, `in_grid` in the Type grid.
func _answer_button(pd: Dictionary, label: String, chosen: bool, pick: bool, in_grid: bool) -> Button:
	if PromptRules.is_decline(label):
		return PromptButtons.decline_button(label)
	var kind := String(pd["kind"])
	var shown := ("✓ " if chosen else "") + label
	var b: Button
	if PromptRules.is_status_choice(pd):
		b = PromptButtons.status_button(label)
		b.set_meta("type_choice", label)
		b.set_meta("status_choice", PromptRules.status_key_of(label))
	elif PromptRules.is_type_choice(pd):
		b = PromptButtons.type_button(label)
		b.set_meta("type_choice", label)
	elif kind == "confirm" and label == MatchEngine.SACRIFICE_YES:
		b = FieldButton.danger(shown, 13)       # a sacrifice cannot be undone
		b.custom_minimum_size.y = PromptButtons.CONFIRM_H
	elif kind == "attack_target":
		b = FieldButton.primary(shown, 14)
	elif not pick and (label.begins_with(PromptRules.ACTIVATE_LABEL) or (kind == "confirm" and label == "Yes") \
			or (kind == "transform" and label == MatchEngine.TRANSFORM_YES)):
		b = FieldButton.primary(shown, 14)
		b.custom_minimum_size.y = PromptButtons.CONFIRM_H
	elif kind == "stance" and PromptRules.stance_of(label) != "":
		b = PromptButtons.stance_button(shown, label)
	else:
		b = FieldButton.secondary(shown, 13)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, PromptButtons.OPTION_H + (6 if in_grid else 0))
	return b


## Button `b` answers option `idx`, and makes it the option under the pointer while hovered.
func _wire_answer(b: Button, idx: int) -> void:
	b.tooltip_text = ""
	b.set_meta(PromptRules.OPTION_META, idx)
	b.pressed.connect(gs.selection.pick_option.bind(idx))
	b.mouse_entered.connect(func(): gs.targeting.hover_opt = idx)
	b.mouse_exited.connect(func(): if gs.targeting.hover_opt == idx: gs.targeting.hover_opt = -1)


## The Confirm of a multi-pick (materials, an exact cost): a full-width gold answer, enabled once the picks may stand.
func _confirm_button(pd: Dictionary) -> Button:
	var c := FieldButton.primary("Confirm", PromptButtons.CONFIRM_PX)
	c.name = "ConfirmButton"
	c.custom_minimum_size = Vector2(0, PromptButtons.CONFIRM_H)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.disabled = MatchView.multi_pick_error(pd, gs.multi) != ""
	c.pressed.connect(gs.selection.confirm_multi)
	return c


## The plain declines (Skip, No, Pass) above "Skip for the rest of this turn".
func _order_declines() -> void:
	for b in decline_col.get_children():
		if (b as Node).has_meta("skip_turn"):
			decline_col.move_child(b, -1)


func _render_well(pd: Dictionary) -> void:
	well.title = banner_title.text
	var rebuilt := well.render(pd, ctx_banner.visible)
	_sync_choice_area()
	if rebuilt:
		place_banner()


## The visible card my choice `pd` is about, or {}: the card a placement prompt places, else the choice's source, else
## the card of mine or of the Field the prompt names. Only cards this seat may see are ever used: the source is given only
## when visible (MatchView) and hidden cards carry no name. A Trap response, a reaction and a Transform show their cards
## in the strip.
func subject_for(pd: Dictionary) -> Dictionary:
	if pd.is_empty() or not bool(pd.get("mine", false)) or String(pd.get("kind", "")) == "transform" or PromptRules.on_tiles(pd):
		return {}
	var placing := gs.details.find_card(int(pd.get("placing_uid", -1)))
	if not placing.is_empty():
		return placing
	var src := gs.details.find_card(int(pd.get("source_uid", -1)))
	var sc: Variant = pd.get("source_card", {})
	if src.is_empty() and sc is Dictionary and (sc as Dictionary).has("uid") and not (sc as Dictionary).get("hidden", false):
		src = sc   # e.g. a resolving Spell, which no pile of the view lists
	var prompt := String(pd.get("prompt", ""))
	if not src.is_empty() and prompt.contains(String(src.get("name", "~"))):
		return src
	# The prompt names another card (the Fusion unit being summoned with a Spell's materials, zone and stance): show that
	# one. The longest name wins ("Dragon" vs "Ultimate Dragon").
	var best := {}
	for p in 2:
		var pv := gs.pv(p)
		var zones := ["extra", "hand", "units", "backrow", "powers"] if p == gs.me() else ["units", "backrow", "powers"]
		for z in zones:
			for c in pv.get(z, []):
				if c == null or c.get("hidden", false):
					continue
				var nm := String(c.get("name", ""))
				if nm != "" and prompt.contains(nm) and nm.length() > String(best.get("name", "")).length():
					best = c
	return best if not best.is_empty() else src


## The status line: how many are picked, or the hovered battle target coloured by the expected outcome (the full
## breakdown is the tooltip). A choice with nothing to say here leaves no empty line, and an exact payment's status is
## its circles' tooltip.
func update_banner_sub() -> void:
	if banner_sub == null:
		return
	var pv := gs.preview
	var t := "[color=#c2b8a2]%s[/color]" % _how.replace("[", "(")
	if pv.text != "":
		var col: Color = GameScreen.VERDICT_COLORS.get(pv.verdict, UIStyle.TEXT)
		t = "[b][color=#%s]%s[/color][/b]" % [col.to_html(false), pv.target.replace("[", "(")]
	var shown := pv.text != "" or not (_exact_pay or _how == "")
	if banner_sub.visible != shown:
		banner_sub.visible = shown
		if ctx_banner != null and ctx_banner.visible:
			place_banner()
	t = StatusHelp.linkify(t)
	if banner_sub.text != t:
		banner_sub.text = t
		banner_sub.tooltip_text = pv.text if pv.text != "" else _how
		if ctx_banner != null and ctx_banner.visible:
			place_banner()


## Attention treatment: a pop and gold flare when a new choice appears, then a gentle breathing border and glow
## (HousePanel.attend), static under Reduce motion. A choice the player did not just ask for is heard too.
func _animate(on: bool, pid: int) -> void:
	var plate := ctx_banner as HousePanel
	if not on:
		plate.calm()
		_shown_pid = -2
		return
	var fresh := pid != _shown_pid
	_shown_pid = pid
	plate.attend(fresh)
	if wants_alert(fresh, Time.get_ticks_msec(), gs.notices.last_sent_ms):
		Sfx.play("prompt_alert")


## Whether a new choice of the local player (`fresh`) sounds prompt_alert at clock `now_ms`. A choice that follows the
## player's own command (sent at `sent_ms`, within PROMPT_ALERT_QUIET_MS: a target or stance step of their own action) is
## already answered by its click; one that arrives on its own (a Trap window, a turn-start Transform offer) is announced.
static func wants_alert(fresh: bool, now_ms: int, sent_ms: int) -> bool:
	return fresh and now_ms - sent_ms > PROMPT_ALERT_QUIET_MS


# ---------------------------------------------------------------- Enter

## The button Enter presses for my shown pick-one choice: its one main answer (PromptRules.is_main_answer) while it is
## shown and enabled; null when there is none or several (several Traps may answer: the player picks).
func enter_button() -> BaseButton:
	if ctx_banner == null or not ctx_banner.is_visible_in_tree():
		return null
	var found: Array[BaseButton] = []
	for c in ctx_banner.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.has_meta(PromptRules.MAIN_META) and not b.is_queued_for_deletion() and b.is_visible_in_tree() and not b.disabled:
			found.append(b)
	return found[0] if found.size() == 1 else null


## The option of my shown pick-one choice that is highlighted now (Enter takes it): the card, zone or answer button under
## the pointer, or the list card shown in the right pane; -1 when none.
func enter_option() -> int:
	if ctx_banner == null or not ctx_banner.is_visible_in_tree():
		return -1
	var pd := gs.pending()
	if pd.is_empty() or not pd.get("mine", false) or int(pd.get("max", 1)) > 1:
		return -1
	var opt := gs.targeting.option_under_pointer() if gs.is_inside_tree() else -1
	if opt == -1:
		var w := peek.card()
		if w != null and w.has_meta(PromptRules.OPTION_META) and w.is_visible_in_tree():
			opt = int(w.get_meta(PromptRules.OPTION_META))
	if opt == -1:
		return -1
	for o in pd.get("options", []):
		if int(o["i"]) == opt:
			return opt
	return -1


# ---------------------------------------------------------------- placement

## Puts the plate in its place for the choice it shows. Preferred: the free column at the left, under the opponent's plate
## and above mine, as wide as the plates and clear of every zone and pile. A column that is too narrow, or that proved too
## short for this choice, gives way to the top strip, centred between the seat label and the opponent's plate.
func place_banner() -> void:
	if ctx_banner == null:
		return
	var area := gs.play_area
	var board := gs.board
	var have_zones := not board.slots.is_empty() and board.plates.size() > 1
	if have_zones:
		var opp := board.plates[0] as Control
		var top := opp.position.y + opp.get_combined_minimum_size().y + BANNER_GAP + 4.0
		var bottom := (board.plates[1] as Control).position.y - BANNER_GAP
		var edge := area.end.x
		for k in board.slots:
			edge = minf(edge, (board.slots[k]["zone_node"] as Control).position.x)
		var w := minf(BANNER_SIDE_MAX_W, edge - BANNER_GAP - 4.0 - FieldGeo.PLATE_X)
		var key := hash([prompt_sig, banner_title.text, w, bottom - top])
		if w >= BANNER_SIDE_MIN_W and key != _overflow_key:
			_place_in_column(key, Rect2(FieldGeo.PLATE_X, top, w, bottom - top), bottom)
			return
	_place_in_top_strip(area)


## The window changed size. A shown plate is placed twice: each placement starts a column check of its own, and a prompt
## that overruns the column takes one step (compact, tight, top strip) per check, so with a single placement some prompts
## would end at another step in a small window.
func relayout() -> void:
	place_banner()
	if ctx_banner.visible:
		place_banner()


func _place_in_column(key: int, column: Rect2, bottom: float) -> void:
	_set_layout(Layout.TIGHT if key == _tight_key else Layout.COMPACT if key == _compact_key else Layout.SIDE)
	ctx_banner.position = column.position
	_scroll_avail = column.size.y
	strip.start_column(key, column.size.y)
	_size_plate(column.size.x)
	@warning_ignore("missing_await")   # fire and forget: it re-places the banner after a few frames when it does not fit
	_check_column_fit(key, bottom)


func _place_in_top_strip(area: Rect2) -> void:
	_set_layout(Layout.TOP_STRIP)
	var left := area.position.x + 230.0
	var right := area.end.x - 230.0
	var w := clampf(right - left, BANNER_MIN_W, BANNER_MAX_W)
	_scroll_avail = maxf(SCROLL_MIN_H + 120.0, area.size.y * 0.62)
	_size_plate(w)
	ctx_banner.position = Vector2(maxf(area.position.x + 8.0, (left + right) / 2.0 - w / 2.0), 10.0)


## In the top strip the plate is a compact bar without the source card, so it never hides the opponent's zones.
func _set_layout(to: Layout) -> void:
	layout = to
	subject_box.visible = _has_subject and to != Layout.TOP_STRIP
	strip.move_to(gs.pending(), to == Layout.TOP_STRIP)


## Once the plate has settled, one that overruns the side column is laid out compact, then tight, and only then moves to
## the top strip for this prompt. Choice tiles first take the share of the column the rest of the plate leaves them; a
## prompt on tiles never moves over the board.
func _check_column_fit(key: int, bottom: float) -> void:
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	var tree := gs.get_tree()
	for i in COLUMN_SETTLE_FRAMES:
		await tree.process_frame
	if not is_instance_valid(gs) or not ctx_banner.visible or key == _overflow_key:
		return
	if strip.refit(key, bottom):
		place_banner()
		return
	if ctx_banner.position.y + ctx_banner.size.y > bottom + 0.5:
		if _compact_key != key:
			_compact_key = key
		elif _tight_key != key:
			_tight_key = key
		elif strip.shows_tiles():
			return                    # its tiles are as small as they go
		else:
			_overflow_key = key
		place_banner()


## Lays the plate's parts out for a plate `w` wide and sizes it. HousePanel.fit measures itself in passes after layout, so
## wrapped labels that were laid out at a stale width cannot leave it too tall.
func _size_plate(w: float) -> void:
	var compact := layout != Layout.SIDE
	var inner := w - (ctx_banner as HousePanel).chrome_size().x
	strip.fit(w, compact)
	_fit_type_grid(inner, compact)
	GameUi.resize_card(subject_card, SUBJECT_CARD_COMPACT if compact else SUBJECT_CARD)
	_fit_headline(inner, compact or w < BANNER_NARROW_W)
	if well.tray.visible:
		well.fit(inner, _list_room())
		@warning_ignore("missing_await")   # fire and forget: it refits the well after a few frames
		_settle_well()
	_update_scroll_min()
	(ctx_banner as HousePanel).fit(w)


func _fit_headline(inner: float, small: bool) -> void:
	var px := HEADLINE_NARROW_PX if small else HEADLINE_PX
	if _exact_pay:
		px = HEADLINE_PAY_NARROW_PX if small else HEADLINE_PAY_PX
	if subject_box.visible:
		inner -= subject_card.custom_minimum_size.x + float(lead_row.get_theme_constant("separation"))
	banner_title.add_theme_font_size_override("font_size", headline_px(banner_title.text, inner, px))


## Headline size for `text` in a `width` px column: `px` when it fits in HEADLINE_MAX_LINES lines, else the largest size
## down to HEADLINE_MIN_PX that does (HEADLINE_MIN_PX when none does).
static func headline_px(text: String, width: float, px: int) -> int:
	if text == "" or width <= 1.0:
		return px
	for fs in range(px, HEADLINE_MIN_PX - 1, -1):
		if headline_lines(text, width, fs) <= HEADLINE_MAX_LINES:
			return fs
	return mini(px, HEADLINE_MIN_PX)


## Lines `text` takes word-wrapped at `width` px in the headline face at `fs` px.
static func headline_lines(text: String, width: float, fs: int) -> int:
	var font := Gilt.heading_font(1.5)
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, fs, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	return maxi(1, roundi(h / maxf(1.0, font.get_height(fs))))


## Type buttons for a body `inner` wide: regular or compact style, all one width, and as many grid columns as fit (at
## most TYPE_GRID_MAX_COLS); the columns share the row width evenly.
func _fit_type_grid(inner: float, compact: bool) -> void:
	if not type_grid.visible:
		return
	var btns := type_grid.get_children().filter(func(b): return b is Button and b.has_meta("type_choice"))
	if btns.is_empty():
		return
	type_grid.add_theme_constant_override("v_separation", 6 if compact else TYPE_GRID_SEP)
	for b in btns:
		PromptButtons.compact_type_button(b, compact)
	PromptButtons.even_type_widths(type_grid)
	var bw: float = (btns[0] as Button).custom_minimum_size.x
	var cols := clampi(int(floor((inner + TYPE_GRID_SEP) / (bw + TYPE_GRID_SEP))), 1, mini(TYPE_GRID_MAX_COLS, btns.size()))
	type_grid.columns = cols
	var cell := floorf((inner - TYPE_GRID_SEP * (cols - 1)) / cols)
	for b in btns:
		(b as Button).custom_minimum_size.x = maxf(bw, cell)


## Shows the choice area while any of its parts has content.
func _sync_choice_area() -> void:
	choice_area.visible = choice_col.get_children().any(func(c): return (c as Control).visible and (c as Node).get_child_count() > 0)
	_update_scroll_min()


## The choice area takes its content's height, up to the room the plate has left where it stands, never under
## SCROLL_MIN_H; beyond that it scrolls.
func _update_scroll_min() -> void:
	if choice_area == null or ctx_banner == null:
		return
	if not choice_area.visible:
		choice_area.custom_minimum_size.y = 0.0
		return
	var content := choice_col.get_combined_minimum_size().y
	var rest := ctx_banner.get_combined_minimum_size().y - choice_area.get_combined_minimum_size().y
	var cap := maxf(SCROLL_MIN_H, _scroll_avail - rest)
	var want := ceilf(minf(content, cap))
	if absf(choice_area.custom_minimum_size.y - want) > 0.5:
		choice_area.custom_minimum_size.y = want


## The height the scrolling card list gets where the plate stands. The rest of the plate is measured from its laid-out
## size once it has one (its minimum size runs tall while its labels still wrap at a stale width; _settle_well fits the
## list again once the plate has settled).
func _list_room() -> float:
	var rest := ctx_banner.get_combined_minimum_size().y - choice_area.get_combined_minimum_size().y
	if ctx_banner.is_visible_in_tree() and ctx_banner.size.y > 0.0 and choice_area.size.y > 0.0:
		rest = ctx_banner.size.y - choice_area.size.y
	return maxf(SCROLL_MIN_H, _scroll_avail - rest)


## Once the plate has settled, the list's cards are measured against it again; the plate is placed again only when that
## changes their size.
func _settle_well() -> void:
	_well_settle_gen += 1
	var gen := _well_settle_gen
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	var tree := gs.get_tree()
	for i in WELL_SETTLE_FRAMES:
		await tree.process_frame
	if gen != _well_settle_gen or not is_instance_valid(gs) or not well.tray.visible or not ctx_banner.visible:
		return
	if well.wants_fit(ctx_banner.size.x - (ctx_banner as HousePanel).chrome_size().x, _list_room()):
		place_banner()
