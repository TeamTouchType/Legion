class_name PromptWell
extends RefCounted
## The card list inside the prompt pane, for a choice among cards that are on no board zone and not in the Hand (Spent,
## Draw, Extra, an opponent's pile, a declared card name): two cards wide, under a header per source when the effect
## picks from several. Click a card to choose it; the pane's expand button shows the same cards big
## (PromptOptionsModal). A picked card glows, a card that would overpay an exact cost dims.

const OptionsModal := preload("res://src/ui/game/prompt_options_modal.gd")
## Gap between the cards, columns, and the widest and narrowest a card gets.
const GAP := 12.0
const COLS := 2
const CARD_MAX := 236.0
const CARD_MIN := 56.0
## Room (px) kept clear on each side of a card for its selection glow and the hover grow (the scroll clips wider ones).
const EDGE := 12.0
## Room above the cards for their order badges, and under the last one.
const LEAD_H := 8.0
const TAIL_H := 4.0
## A hovered card grows by this factor in this many seconds (still under Reduce motion).
const HOVER_SCALE := 1.035
const HOVER_S := 0.16

## The engraved well (a child of the pane's choice column) and its column: a lead spacer, then per source its header and
## its grid.
var tray: PanelContainer
var tray_box: VBoxContainer
## uid -> card view of the cards listed now.
var tray_cards: Dictionary = {}
## The big modal of the list's cards while it is open (null / freed when not).
var options_modal: OptionsModal = null
## The question over the list (the modal's title).
var title: String = ""

var _gs: GameScreen
var _panel: PromptPlate
var _peek: PromptPeek
## The options listed now ([{"i", "card"}]), and what the list was built from (the choice and its offered cards): the
## same list shown again (a pick of a multi-choice) updates the marks in place, so hover and scroll stay put.
var _opts: Array = []
var _key: int = 0


func _init(screen: GameScreen, peek: PromptPeek) -> void:
	_gs = screen
	_peek = peek


## Builds the (hidden) well into `col` of the pane `panel` and wires the pane's expand button.
func build(panel: PromptPlate, col: VBoxContainer) -> void:
	_panel = panel
	tray = PanelContainer.new()
	tray.name = "CardWell"
	# A recessed Gilt well: darker than the plate, a faint gold hairline.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.016, 0.013, 0.62)
	sb.border_color = Gilt.LINE_FAINT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 6
	sb.content_margin_bottom = 10
	tray.add_theme_stylebox_override("panel", sb)
	tray.visible = false
	tray.mouse_filter = Control.MOUSE_FILTER_PASS
	tray.add_to_group(GameHoverController.MODAL_GROUP)   # nothing behind it hovers
	col.add_child(tray)
	tray_box = VBoxContainer.new()
	tray_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_box.add_theme_constant_override("separation", 0)
	tray_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_child(tray_box)
	_panel.expand_button.pressed.connect(open_options)


## Lists the cards choice `pd` offers off the board, or hides the list when there are none or the pane is not `shown`.
## Returns true when the list was built anew (the pane must be placed again).
func render(pd: Dictionary, shown: bool) -> bool:
	var opts := _listed(pd, shown)
	var was_open := tray.visible
	var show := shown and not opts.is_empty()
	_panel.expand_button.visible = show
	if not show:
		close_options()
		_opts = []
		_key = 0
		tray_cards.clear()
		GameUi.clear(tray_box)
		tray.visible = false
		return false
	var key := hash([pd.get("id", -1), opts])
	if was_open and key == _key:
		for w in card_widgets():
			_mark(w, pd)
		_mark_modal(pd)
		return false
	close_options()
	_opts = opts
	_key = key
	_build_list(pd, not was_open and not UIStyle.reduce_motion)
	if not was_open:
		Sfx.play("panel_open")
	return true


## The list's card widgets.
func card_widgets() -> Array:
	var out := []
	var stack: Array = [tray_box]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is CardWidget:
				out.append(c)
			else:
				stack.append(c)
	return out


## Global rect of the listed card `uid`, or Rect2() when the list does not show it.
func card_rect(uid: int) -> Rect2:
	if tray != null and tray.visible:
		for w in card_widgets():
			if int(w.view.get("uid", -9)) == uid:
				return w.get_global_rect()
	return Rect2()


## The options listed: the choice's cards in no zone of the board or Hand, or the cards its declared names stand for.
func _listed(pd: Dictionary, shown: bool) -> Array:
	var opts: Array = _gs.selection.tray_options(pd) if _gs.selection.board_targeting() else []
	if opts.is_empty() and shown:
		var dc := PromptRules.declare_cards(pd)
		for o in pd.get("options", []):
			if dc.has(int(o["i"])):
				opts.append({"i": int(o["i"]), "card": dc[int(o["i"])], "declare": true})
	return opts


func _build_list(pd: Dictionary, deal_in: bool) -> void:
	tray_cards.clear()
	GameUi.clear(tray_box)
	tray.visible = true
	tray_box.add_child(_spacer(LEAD_H))
	var k := 0
	for g in PromptRules.well_groups(pd, _opts, _gs.me()):
		var head := String(g[0])
		if head != "":
			tray_box.add_child(_source_head(head, tray_box.get_child_count() > 1))
		var grid := GridContainer.new()
		grid.columns = COLS
		grid.add_theme_constant_override("h_separation", int(GAP))
		grid.add_theme_constant_override("v_separation", int(GAP))
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray_box.add_child(grid)
		for o in g[1]:
			var w := _card(o, pd)
			grid.add_child(w)
			if deal_in:
				# The cards deal into the well one after another (fade and a short rise).
				w.modulate.a = 0.0
				var tw := w.create_tween()
				tw.tween_interval(UIStyle.dur(0.03 * mini(k, 10)))
				tw.tween_property(w, "modulate:a", 1.0, UIStyle.dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			k += 1
	tray_box.add_child(_spacer(TAIL_H))


## The list card of option `o`.
func _card(o: Dictionary, pd: Dictionary) -> CardWidget:
	var view: Dictionary = o["card"]
	tray_cards[int(view.get("uid", -1))] = view
	var idx: int = o["i"]
	var w := CardWidget.new().setup(PromptRules.pane_view(view), "mini")
	w.auto_hover = false     # the grow and the right pane say it (no hover frame)
	w.hover_sound = true
	CardShadow.attach(w, 12.0, 5.0, Color(0, 0, 0, 0.7))
	w.set_meta(PromptRules.OPTION_META, idx)
	_mark(w, pd)
	w.pressed.connect(func(_w): _gs.selection.pick_option(idx))
	w.right_pressed.connect(_gs.inspect.inspect_widget)
	w.mouse_entered.connect(_hover.bind(w, true))
	w.mouse_exited.connect(_hover.bind(w, false))
	return w


## A source header of the list: the Gilt section label ("SPENT ———"); a later one has air above it.
func _source_head(text: String, later: bool) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_meta(PromptRules.SOURCE_HEAD_META, text)
	if later:
		v.add_child(_spacer(10.0))
	var s := GiltSection.new(text, OptionsModal.SOURCE_HEAD_PX)
	s.name = "SourceHead"
	v.add_child(s)
	v.add_child(_spacer(8.0))
	return v


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A list card's marks for choice `pd`: picked -> its glow and pick order; would overpay -> dimmed with the forbidden
## pointer; otherwise plain (every card of the list is a choice).
func _mark(w: CardWidget, pd: Dictionary) -> void:
	var idx := int(w.get_meta(PromptRules.OPTION_META, -1))
	var over := PromptRules.would_overpay(pd, _gs.multi, idx)
	w.set_marks(false, false, over)
	w.set_picked(idx in _gs.multi)
	w.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if over else Control.CURSOR_POINTING_HAND
	w.set_meta(PromptRules.OVERPAY_META, over)
	w.order_no = _gs.selection.order_no(idx)


## Hovering a list card grows it a little about its centre and shows it in the right pane.
func _hover(w: CardWidget, on: bool) -> void:
	if not is_instance_valid(w):
		return
	_peek.peek(w, on)
	var to := Vector2.ONE * (HOVER_SCALE if on else 1.0)
	if UIStyle.reduce_motion:
		w.scale = Vector2.ONE
		return
	w.pivot_offset = w.size / 2.0
	var tw := UIStyle.restart_tween(w, &"well_hover_tw")
	tw.tween_property(w, "scale", to, HOVER_S if on else HOVER_S * 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- sizes

## The width of a card of a list `cols` cards wide in a pane body `content_w` wide: the well's padding, the scroll bar's
## room and EDGE on each side kept clear, CARD_MIN to CARD_MAX, and no taller than `max_h`.
static func card_w(content_w: float, max_h: float = INF, cols: int = COLS) -> float:
	var inner := content_w - 18.0 - (8.0 + UIStyle.SCROLL_CONTENT_GAP) - 2.0 * EDGE
	var n := maxi(1, cols)
	var cw := clampf(floorf((inner - GAP * float(n - 1)) / float(n)), CARD_MIN, CARD_MAX)
	if cw / GiltCardFace.ASPECT > max_h:
		cw = maxf(CARD_MIN, floorf(max_h * GiltCardFace.ASPECT))
	return cw


## The tallest a card may be in a scrolling list `room` px tall, so a whole card is always in view; at least CARD_MIN
## wide.
func card_max_h(room: float) -> float:
	var sb := tray.get_theme_stylebox("panel")
	var pad := sb.get_margin(SIDE_TOP) + sb.get_margin(SIDE_BOTTOM) + LEAD_H + TAIL_H + EDGE
	return maxf(CARD_MIN / GiltCardFace.ASPECT, room - pad)


## Sizes the cards for a pane body `content_w` wide and a scrolling list `room` px tall.
func fit(content_w: float, room: float) -> void:
	var cw := card_w(content_w, card_max_h(room))
	var sz := Vector2(cw, roundf(cw / GiltCardFace.ASPECT))
	for w in card_widgets():
		if not (w as CardWidget).custom_minimum_size.is_equal_approx(sz):
			GameUi.resize_card(w, sz)


## True when the listed cards have another size than `fit` would give them now.
func wants_fit(content_w: float, room: float) -> bool:
	var ws := card_widgets()
	return not ws.is_empty() and absf((ws[0] as Control).custom_minimum_size.x - card_w(content_w, card_max_h(room))) > 1.0


# ---------------------------------------------------------------- the big modal

## Opens the list's cards at a big size over the screen, grouped by source as the list is; picking a card there answers
## like picking it in the list. No-op while there is no list.
func open_options() -> void:
	if _opts.is_empty() or not tray.visible or options_open():
		return
	var pd := _gs.pending()
	_gs.hover.clear()
	var tagged := []
	for g in PromptRules.well_groups(pd, _opts, _gs.me()):
		for o in g[1]:
			var t: Dictionary = (o as Dictionary).duplicate()
			t["head"] = String(g[0])
			tagged.append(t)
	var m := OptionsModal.open(_gs, title, tagged, int(pd.get("max", 1)) > 1) as OptionsModal
	options_modal = m
	m.picked.connect(_modal_pick)
	m.confirmed.connect(_modal_confirm)
	m.inspected.connect(func(w: CardWidget): _gs.inspect.inspect_widget(w))
	m.closed.connect(func(): if options_modal == m: options_modal = null)
	_mark_modal(pd)


## True while the big modal of the list is open.
func options_open() -> bool:
	return options_modal != null and is_instance_valid(options_modal) and options_modal.is_open()


## Closes the big modal of the list (the choice stays pending). True when it was open.
func close_options() -> bool:
	if not options_open():
		options_modal = null
		return false
	options_modal.close()
	options_modal = null
	return true


## A single choice closes the modal with its pick; a multi-choice keeps it open with the pick marked.
func _modal_pick(idx: int) -> void:
	var single := int(_gs.pending().get("max", 1)) <= 1
	_gs.selection.pick_option(idx)
	if single:
		close_options()


func _modal_confirm() -> void:
	_gs.selection.confirm_multi()
	close_options()


## The modal's cards wear the list's marks; its Confirm is enabled as the pane's is.
func _mark_modal(pd: Dictionary) -> void:
	if not options_open():
		return
	for w in options_modal.card_widgets():
		_mark(w, pd)
	var c := options_modal.confirm_button()
	if c != null:
		c.disabled = MatchView.multi_pick_error(pd, _gs.multi) != ""
