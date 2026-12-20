extends Control
## The card options of my pending choice at a big size, opened from the prompt pane's expand button. A Gilt modal like the
## pile browser (PileBrowser): a dim scrim, a framed panel with the "YOUR DECISION" eyebrow, the choice's headline as the
## title and the round close button, a Gilt rule, then a grid of big cards that turn to their rules on hover. Left-click a
## card to choose it (`picked`); right-click one to read it (`inspected`). A multi-choice (materials, an exact cost) keeps
## the modal open and shows the pane's Confirm under the grid (`confirmed`). The close button, a click on the scrim and
## Esc (GameSelection.cancel) close it and leave the choice pending: closing is never an answer.
##
## The caller decides WHAT is offered and how each card is marked; this control never reads game state and leaves the
## options it is given as they are:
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

## Panel size in a large window (five cards of CARD_MAX_W fit in a row), its padding, the gaps of the card grid and the
## room of the scroll bar.
const PANEL := Vector2(1240, 860)
const COLS := 5
const PAD := Vector2(36, 28)
const GAP := 28.0
const ROW_GAP := 22.0
const SCROLLBAR_W := 14.0
## Card widths of the grid: readable at least, the pile browser's largest at most.
const CARD_MIN_W := PileBrowser.CARD_MIN_W
const CARD_MAX_W := PileBrowser.CARD_MAX_W
## Eyebrow over the title (the prompt pane's own).
const EYEBROW := "YOUR DECISION"
## Height (px) and label size of a multi-choice's Confirm.
const CONFIRM_H := PromptButtons.CONFIRM_H
const CONFIRM_PX := PromptButtons.CONFIRM_PX
## Label size of a source's section header (the pane's own list uses it too).
const SOURCE_HEAD_PX := 12

## The offered options, [{"i": option index, "card": card view, "head": source header}, ...] in list order. Options of
## more than one source ("head", from PromptRules.well_groups) sit under a section header each, in their own grid.
var options: Array = []
## True for a multi-choice (the Confirm shows; a pick does not close the modal).
var multi: bool = false
var _title: String = ""
var _closing: bool = false
var _panel: GiltPanel
var _title_label: Label
var _scroll: ScrollContainer
## A grid of cards per source.
var _grids: Array[GridContainer] = []
var _confirm: Button
var _close_button: BaseButton
## The panel size the last layout chose (_relayout); the panel is held to it (_hold_panel).
var _psz: Vector2 = Vector2.ZERO


## Opens the modal as a full-rect child of `parent` listing `opts` ([{"i", "card"}]) under `title`.
## `is_multi`: a multi-choice (Confirm shown, picks toggle and keep the modal open). The cards reveal one by one,
## as the pile browser's do (CardReveal).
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
		out.append_array(g.get_children())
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


## Columns and card width of the current layout (tests / screenshots); no columns without options.
func current_layout() -> Dictionary:
	if _grids.is_empty():
		return {"cols": 0, "w": 0.0}
	return {"cols": _grids[0].columns, "w": (_grids[0].get_child(0) as Control).custom_minimum_size.x}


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
	GiltModal.play_open(self, _panel)


func _build() -> void:
	name = "PromptOptionsModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.PILE_BROWSER
	z_as_relative = false
	add_to_group(GameHoverController.MODAL_GROUP)   # nothing behind it hovers
	EnterKey.scope(self)   # Enter presses a multi-choice's Confirm (nothing for a single pick)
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
	v.add_child(_build_head())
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
	_build_grids(groups)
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


## The eyebrow, the title and the close button.
func _build_head() -> Control:
	var head := HBoxContainer.new()
	head.name = "Head"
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
	return head


## The cards in a grid per source, each under its header when there are several sources.
func _build_grids(groups: VBoxContainer) -> void:
	var headed := group_heads().size() > 1
	var by_head: Dictionary[String, GridContainer] = {}
	for o in options:
		var h := String(o.get("head", "")) if headed else ""
		if not by_head.has(h):
			var g := GridContainer.new()
			g.name = "Grid" if _grids.is_empty() else "Grid%d" % _grids.size()
			g.add_theme_constant_override("h_separation", int(GAP))
			g.add_theme_constant_override("v_separation", int(ROW_GAP))
			if h != "":
				var sec := GiltSection.new(h, SOURCE_HEAD_PX)
				sec.name = "Head%d" % _grids.size()
				sec.set_meta(PromptRules.SOURCE_HEAD_META, h)
				groups.add_child(sec)
			groups.add_child(g)
			by_head[h] = g
			_grids.append(g)
		by_head[h].add_child(_build_card(o))


func _build_card(o: Dictionary) -> CardWidget:
	var idx := int(o["i"])
	var w := CardWidget.new()
	w.setup(PromptRules.pane_view(o["card"]), "big")
	w.flip_on_hover = true   # a modal: hovering turns the card to its rules
	w.hover_sound = true
	w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	w.set_meta(PromptRules.OPTION_META, idx)
	w.pressed.connect(func(_w): picked.emit(idx))
	w.right_pressed.connect(func(cw): inspected.emit(cw))
	CardShadow.attach(w, 22.0, 10.0, Color(0, 0, 0, 0.7))
	return w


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
		g.columns = cols
		for ch in g.get_children():
			GameUi.resize_card(ch as CardWidget, Vector2(w, roundf(w / GiltCardFace.ASPECT)))
	# A section header spans the row of cards under it.
	for g in _grids:
		var idx := g.get_index()
		if idx > 0:
			var prev := g.get_parent().get_child(idx - 1)
			if prev is Control and prev.has_meta(PromptRules.SOURCE_HEAD_META):
				(prev as Control).custom_minimum_size.x = float(cols) * w + float(cols - 1) * GAP
	_panel.position = ((s - psz) / 2.0).round()
	_panel.pivot_offset = psz / 2.0
	_hold_panel()
	_hold_panel.call_deferred()


## Holds the panel to the chosen size (_psz), the cards scrolling inside it: while its title still wraps at a stale width
## the panel's content is taller than the window, and a panel sized then keeps that height.
func _hold_panel() -> void:
	if _panel == null or _psz == Vector2.ZERO or not is_instance_valid(_panel):
		return
	if not _panel.size.is_equal_approx(_psz):
		_panel.size = _psz
