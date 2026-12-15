extends Control
## D3 (owner, 7 Dec 2026): the card options of my pending choice at a big size, opened from the prompt
## pane's expand button. A Gilt modal like the pile browser (PileBrowser): a dim scrim, a framed panel with
## the "YOUR DECISION" eyebrow, the choice's headline as the title and the round close button, a Gilt rule,
## then a grid of big cards that turn to their rules on hover. Left-click a card to choose it (`picked`);
## right-click one to read it (`inspected`). A multi-choice (materials, an exact cost) keeps the modal open
## and shows the pane's Confirm under the grid (`confirmed`). The close button, a click on the scrim and
## Esc (GameSelection.cancel) close it and leave the choice pending: closing is never an answer.
##
## The caller decides WHAT is offered and how each card is marked; this control never reads game state:
##     var m := PromptOptionsModal.open(game_screen, "Choose a unit", [{"i": 0, "card": view}, ...], false)
##     m.picked.connect(func(i): ...)

## A card of the grid was left-clicked: option index `option`.
signal picked(option: int)
## A card of the grid was right-clicked (read it in the inspector).
signal inspected(widget: CardWidget)
## The Confirm of a multi-choice was pressed.
signal confirmed
## Emitted once when the modal closes.
signal closed

const SELF := preload("res://src/ui/game/prompt_options_modal.gd")

## Panel size in a large window, its padding, the gaps of the card grid and the room of the scroll bar. Owner,
## 11 Dec 2026: "make it wider so five cards fit in a row" (COLS cards of CARD_MAX_W; was 1040, four).
const PANEL := Vector2(1240, 860)
const COLS := 5
const PAD := Vector2(36, 28)
const GAP := 28.0
const ROW_GAP := 22.0
const SCROLLBAR_W := 14.0
## Height (px) of the panel's head, rule and footer: the rest is the card grid's.
const CHROME_H := 150.0
## Card widths of the grid: readable at least, the pile browser's largest at most.
const CARD_MIN_W := PileBrowser.CARD_MIN_W
const CARD_MAX_W := PileBrowser.CARD_MAX_W
## Eyebrow over the title (the prompt pane's own).
const EYEBROW := "YOUR DECISION"
## Height (px) and label size of a multi-choice's Confirm.
const CONFIRM_H := GamePromptBanner.CONFIRM_H   # owner, 10 Dec 2026: the gold answers are taller
const CONFIRM_PX := 15

## The offered options, [{"i": option index, "card": card view, "head": source header}, ...] in list order. Owner,
## 11 Dec 2026: "in that modal we should separate by draw and spent": options of more than one source ("head",
## the pane's own headers, GamePromptBanner.well_groups) sit under a section header each, in their own grid.
var options: Array = []
## True for a multi-choice (the Confirm shows; a pick does not close the modal).
var multi: bool = false
var _title: String = ""
var _closing: bool = false
var _panel: GiltPanel
var _title_label: Label
var _scroll: ScrollContainer
## The first group's grid (current_layout); every group's grid is in _grids.
var _grid: GridContainer
var _grids: Array = []
var _confirm: Button
var _close_button: BaseButton
## The panel size the last layout chose (_relayout); the panel is held to it (_hold_panel).
var _psz: Vector2 = Vector2.ZERO


## Opens the modal as a full-rect child of `parent` listing `opts` ([{"i", "card"}]) under `title`.
## `is_multi`: a multi-choice (Confirm shown, picks toggle and keep the modal open). The cards reveal one by one,
## as the pile browser's do (CardReveal; owner, 9 Dec 2026, batch 4).
static func open(parent: Node, title: String, opts: Array, is_multi: bool) -> Control:
	if parent == null:
		return null
	var m: Control = SELF.new()
	m.options = opts
	m.multi = is_multi
	m._title = title
	m._build()
	parent.add_child(m)
	m._relayout()
	m._appear()
	CardReveal.play(m, m.card_widgets())
	return m


## The grids' card widgets in list order (each carries its option index as meta "option").
func card_widgets() -> Array:
	var out := []
	for g in _grids:
		out.append_array((g as GridContainer).get_children())
	return out


## The section headers shown, in order ([] when the options come from one source).
func group_heads() -> Array:
	var out := []
	for o in options:
		var h := String(o.get("head", ""))
		if h != "" and not (h in out):
			out.append(h)
	return out


## The round close button.
func close_button() -> BaseButton:
	return _close_button


## The Confirm of a multi-choice (null for a single choice).
func confirm_button() -> Button:
	return _confirm


## Columns and card width of the current layout (tests / screenshots).
func current_layout() -> Dictionary:
	var w := 0.0 if _grid.get_child_count() == 0 else (_grid.get_child(0) as Control).custom_minimum_size.x
	return {"cols": _grid.columns, "w": w}


## True until the modal has been closed.
func is_open() -> bool:
	return not _closing and is_inside_tree()


## Closes the modal (idempotent). Never answers or cancels the choice.
func close() -> void:
	if _closing:
		return
	_closing = true
	CardReveal.cancel(self)
	visible = false
	closed.emit()
	queue_free()


func _appear() -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	Sfx.play("panel_open")
	modulate.a = 0.0
	_panel.scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.16))
	tw.tween_property(_panel, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _build() -> void:
	name = "PromptOptionsModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.PILE_BROWSER
	z_as_relative = false
	add_to_group(GameHoverController.MODAL_GROUP)   # FB-13: nothing behind it hovers
	EnterKey.scope(self)   # owner, 14 Dec 2026 (#21): Enter presses a multi-choice's Confirm (nothing for a single pick)
	var dim := ColorRect.new()
	dim.name = "Scrim"
	dim.color = Gilt.DIM_SCRIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			dim.accept_event()
			Sfx.play("back")
			close())
	add_child(dim)
	_panel = GiltPanel.new(Vector4(PAD.x, PAD.y, PAD.x, PAD.y))
	GiltPanel.modal_style(_panel)
	_panel.name = "Panel"
	_panel.resized.connect(_hold_panel)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	head.name = "Head"
	v.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 6)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(Gilt.eyebrow(EYEBROW, 13, Gilt.GOLD, 4.0))
	_title_label = Gilt.heading(_title, 30, Gilt.IVORY, 3.0)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_title_label)
	var x := GiltChips.round_button("x")
	x.name = "Close"
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.set_meta(Sfx.BUTTON_META, "back")
	x.pressed.connect(close)
	head.add_child(x)
	_close_button = x
	v.add_child(GiltRule.new(true, true))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 10)
	center.add_child(pad)
	var groups := VBoxContainer.new()
	groups.name = "Groups"
	groups.add_theme_constant_override("separation", 14)
	pad.add_child(groups)
	var heads := group_heads()
	var by_head := {}
	for o in options:
		var h := String(o.get("head", "")) if heads.size() > 1 else ""
		if not by_head.has(h):
			var g := GridContainer.new()
			g.name = "Grid" if _grids.is_empty() else "Grid%d" % _grids.size()
			g.add_theme_constant_override("h_separation", int(GAP))
			g.add_theme_constant_override("v_separation", int(ROW_GAP))
			if h != "":
				var sec := GiltSection.new(h, GamePromptBanner.SOURCE_HEAD_PX)
				sec.name = "Head%d" % _grids.size()
				sec.set_meta("source_head", h)
				groups.add_child(sec)
			groups.add_child(g)
			by_head[h] = g
			_grids.append(g)
		o["_grid"] = by_head[h]
	_grid = _grids[0] if not _grids.is_empty() else GridContainer.new()
	for o in options:
		var idx := int(o["i"])
		var w := CardWidget.new()
		w.show_tooltip = false
		w.setup(GamePromptBanner.pane_view(o["card"]), "big")
		w.flip_on_hover = true   # a modal: hovering turns the card to its rules
		w.hover_sound = true
		w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		w.set_meta("option", idx)
		w.pressed.connect(func(_w): picked.emit(idx))
		w.right_pressed.connect(func(cw): inspected.emit(cw))
		CardShadow.attach(w, 22.0, 10.0, Color(0, 0, 0, 0.7))
		(o["_grid"] as GridContainer).add_child(w)
		o.erase("_grid")
	if multi:
		var c := FieldButton.primary("Confirm", CONFIRM_PX)
		c.name = "ConfirmButton"
		c.custom_minimum_size = Vector2(240, CONFIRM_H)
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.pressed.connect(func(): confirmed.emit())
		v.add_child(c)
		EnterKey.flag(c)
		_confirm = c
	resized.connect(_relayout)


## Lays the panel out in the window (PANEL, smaller in a small window) and sizes the cards to fill it.
func _relayout() -> void:
	if _panel == null:
		return
	var s := size if size.x > 100.0 else Vector2(1600, 1000)
	var psz := Vector2(minf(PANEL.x, s.x - 48.0), minf(PANEL.y, s.y - 40.0))
	_psz = psz
	# The title wraps in the panel's width: give it that width up front, so it never measures itself in a
	# sliver (one word a line, hundreds of px tall) and grows the panel past the window.
	_title_label.custom_minimum_size.x = maxf(0.0, psz.x - 2.0 * PAD.x - 60.0)
	var avail_w := psz.x - 2.0 * PAD.x - SCROLLBAR_W - 8.0
	# COLS a row at up to CARD_MAX_W; a window too small for COLS readable cards takes the pile browser's layout.
	var cols := COLS
	var w := minf(CARD_MAX_W, floorf((avail_w - float(COLS - 1) * GAP) / float(COLS)))
	if w < CARD_MIN_W:
		var lay := PileBrowser.readable_layout(options.size(), avail_w, CARD_MIN_W, CARD_MAX_W, GAP)
		cols = int(lay["cols"])
		w = lay["w"]
	for g in _grids:
		(g as GridContainer).columns = cols
		for ch in (g as GridContainer).get_children():
			GameUi.resize_card(ch as CardWidget, Vector2(w, roundf(w / GiltCardFace.ASPECT)))
	# A section header spans the row of cards under it.
	for n in _grids:
		var idx := (n as Node).get_index()
		if idx > 0:
			var prev := (n as Node).get_parent().get_child(idx - 1)
			if prev is Control and prev.has_meta("source_head"):
				(prev as Control).custom_minimum_size.x = float(cols) * w + float(cols - 1) * GAP
	_panel.position = ((s - psz) / 2.0).round()
	_panel.pivot_offset = psz / 2.0
	_hold_panel()
	_hold_panel.call_deferred()


## Evidence 2026-12-07d: the panel grew to 2523 px (its Confirm off the window) and a container never shrinks
## it back. Holds it to the chosen size (_psz): the cards scroll inside it instead.
func _hold_panel() -> void:
	if _panel == null or _psz == Vector2.ZERO or not is_instance_valid(_panel):
		return
	if not _panel.size.is_equal_approx(_psz):
		_panel.size = _psz
