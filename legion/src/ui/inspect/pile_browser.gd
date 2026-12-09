class_name PileBrowser
extends Control
## The pile browser (F03-02), a Gilt modal since the UI redesign (owner 5 Dec 2026; design draw-pile.png):
## a dim scrim and a framed modal panel (1040 x 860) with the "YOUR PILES" eyebrow, the pile's name as the
## title and the round close button, a Gilt rule, a row of segment tabs (DRAW · 8, SPENT · 9, EXHAUST · 1,
## EXTRA · 3) with the pile's per-kind legend at the right (a coloured diamond and a count for each kind),
## then a grid of Gilt cards that flip to their rules on hover (a modal, not the field). It blocks every
## click to what is underneath. Browsing is read-only: left-clicking a card does nothing; right-clicking one
## opens the CardInspector over the browser, and closing that returns here with the same scroll position.
## Every pile lists in the card list's index order (CardOrder; owner, 9 Dec 2026, batch 4), so the Draw pile's real
## order stays hidden. No caption explains it (owner rule). The cards reveal one by one (CardReveal) on opening and
## on every tab change.
##
## The caller decides WHAT may be listed (it only ever passes cards the viewer may see); this control
## never reads game state:
##   PileBrowser.open(game_screen, "Spent", cards)                       one pile, no tabs
##   PileBrowser.open_piles(game_screen, {"draw": [...], ...}, "draw")    my four piles, with tabs

## Emitted once when the browser closes.
signal closed

## The modal panel (draw-pile.png "Pile Modal").
const PANEL := Vector2(1040, 860)
const PAD := Vector2(36, 28)
const GAP := 28.0
const ROW_GAP := 22.0
const SCROLLBAR_W := 14.0
## Card width range (px): the design's 206.3 is the largest. Owner G8 (7 Dec 2026): never narrower than the
## Add a card reward's grid card (CardBrowser.READABLE_W), so the rules back stays readable; a big pile
## scrolls instead of shrinking its cards.
const CARD_MIN_W := CardBrowser.READABLE_W
const CARD_MAX_W := 206.3
## Tab order and labels.
const ZONES := ["draw", "spent", "exhaust", "extra"]
const ZONE_TITLES := {"draw": "Draw Pile", "spent": "Spent", "exhaust": "Exhaust", "extra": "Extra Deck"}
const ZONE_TABS := {"draw": "Draw", "spent": "Spent", "exhaust": "Exhaust", "extra": "Extra"}
## Legend kinds in order: [label (singular), plural, categories].
const KINDS := [["Unit", "Units", ["basic_unit", "unit"]], ["Spell", "Spells", ["spell"]], ["Trap", "Traps", ["trap"]],
	["Power", "Powers", ["power"]], ["Fusion", "Fusions", ["fusion"]], ["Arcane", "Arcanes", ["arcane"]], ["Spirit", "Spirits", ["spirit"]]]
var _title: String = ""
var _hint: String = ""
var _cards: Array = []
var _piles: Dictionary = {}
var _zone: String = ""
var _on_closed: Callable = Callable()
var _closing: bool = false
var _sig: int = 0
var _built: bool = false
var _panel: GiltPanel
var _eyebrow: Label
var _title_label: Label
var _hint_label: Label
var _tabs: HBoxContainer
var _tab_buttons: Dictionary = {}
var _legend: HBoxContainer
var _bar: HBoxContainer
## The legend's own line under the tabs, used when the tabs and the legend do not fit on one line (batch 4).
var _legend_row: HBoxContainer
var _scroll: ScrollContainer
var _center: CenterContainer
var _grid: GridContainer
var _empty: Label


## Opens a browser as a full-rect child of `parent` listing `cards` (visible card views) under `title`.
## `hint` is kept for callers (a tooltip on the title). `from` (global point, optional) is the pile on
## the board: the cards deal out of it (#90).
static func open(parent: Node, title: String, cards: Array, hint: String = "", on_closed: Callable = Callable(), from: Vector2 = Vector2.INF) -> PileBrowser:
	if parent == null:
		return null
	var b := PileBrowser.new()
	b._title = title
	b._hint = hint
	b._on_closed = on_closed
	b._build()
	parent.add_child(b)
	b.set_cards(cards)
	b._relayout()
	b._appear()
	b.deal_in(from)
	return b


## Opens the browser on my piles (`piles`: zone -> visible card views) at tab `zone`, with the tabs.
static func open_piles(parent: Node, piles: Dictionary, zone: String, on_closed: Callable = Callable(), from: Vector2 = Vector2.INF) -> PileBrowser:
	if parent == null:
		return null
	var b := PileBrowser.new()
	b._piles = piles
	b._zone = zone
	b._title = ZONE_TITLES.get(zone, zone.capitalize())
	b._on_closed = on_closed
	b._build()
	parent.add_child(b)
	b.set_cards(sorted(zone, piles.get(zone, [])))
	b._relayout()
	b._appear()
	b.deal_in(from)
	return b


## The listing order of pile `zone`: every pile (Draw, Spent, Exhaust, Extra) in the card list's index order
## (CardOrder.views; owner, 9 Dec 2026, batch 4: "order them by index, same as we do for card list"). The Draw
## pile's real order stays hidden. `zone` is kept for callers.
static func sorted(_zone: String, cards: Array) -> Array:
	return CardOrder.views(cards)


## The zone of the open tab ("" for a single list).
func zone() -> String:
	return _zone


## Updates every pile's cards (after a new view); keeps the open tab and its scroll position.
func set_piles(piles: Dictionary) -> void:
	_piles = piles
	_update_tabs()
	set_cards(sorted(_zone, piles.get(_zone, [])))


## Shows tab `zone`.
func show_zone(zone_id: String) -> void:
	if _piles.is_empty() or zone_id == _zone:
		_update_tabs()
		return
	_zone = zone_id
	_title = ZONE_TITLES.get(zone_id, zone_id.capitalize())
	# D12 (owner, 7 Dec 2026, third list): the tabs are toggle segments with no ButtonGroup, so a click left
	# the old tab pressed as well; only the shown pile's tab reads as selected.
	_update_tabs()
	_scroll.scroll_vertical = 0
	set_cards(sorted(zone_id, _piles.get(zone_id, [])))
	Sfx.play("select")
	deal_in()


## The opening deal (design review #90; owner, 9 Dec 2026, batch 4: the shared CardReveal): the cards appear one
## after another, each gliding from `from` (the pile on the board, a global point; default: a short rise) to its
## place and growing, with one soft card_draw. Under reduce motion they show at once. Returns false when nothing
## is dealt.
func deal_in(from: Vector2 = Vector2.INF, sound: bool = true) -> bool:
	if _closing:
		return false
	return CardReveal.play(self, _grid.get_children(), from, sound)


## Best grid for `n` cards of 2:3 shape in `avail` px: returns {"cols", "w", "scroll"}. Prefers the
## largest cards (up to `wmax`) that all fit without scrolling; when they cannot fit at `wmin` or
## larger, uses the most columns whose cards are still at least `wmin` wide and scrolls.
static func best_layout(n: int, avail: Vector2, wmin: float, wmax: float, gap: float) -> Dictionary:
	if n <= 0:
		return {"cols": 1, "w": wmin, "scroll": false}
	var last := {"cols": 1, "w": clampf(avail.x, 80.0, wmax), "scroll": true}
	for cols in range(1, n + 1):
		var w := minf((avail.x - gap * float(cols - 1)) / float(cols), wmax)
		if w < wmin and cols > 1:
			break
		var rows := ceili(float(n) / float(cols))
		var need := float(rows) * w * 1.5 + float(rows - 1) * gap
		last = {"cols": cols, "w": maxf(w, 80.0), "scroll": need > avail.y + 0.5}
		if need <= avail.y + 0.5:
			return last
	return last


## Replaces the listed cards (e.g. after a new view); keeps the scroll position.
func set_cards(cards: Array) -> void:
	var sig := hash([_zone, cards])
	if _built and sig == _sig:
		return
	# Batch 4 (owner, 9 Dec 2026): a new view that changes the pile while the cards are still dealing (a card
	# drawn or spent) used to swap in a fully shown grid mid-deal; the new grid continues the reveal instead.
	var was_dealing := CardReveal.is_playing(self)
	CardReveal.cancel(self)
	_built = true
	_sig = sig
	_cards = cards
	var keep := _scroll.scroll_vertical
	for ch in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()
	for c in cards:
		var w := CardWidget.new()
		w.show_tooltip = false
		w.setup(c, "big")
		w.flip_on_hover = true   # a modal: hovering turns the card to its rules
		w.mouse_default_cursor_shape = Control.CURSOR_ARROW
		w.right_pressed.connect(_on_card_right)
		w.hover_sound = true
		CardShadow.attach(w, 22.0, 10.0, Color(0, 0, 0, 0.7))
		_grid.add_child(w)
	_empty.visible = cards.is_empty()
	_update_title()
	_update_legend()
	_relayout()
	_scroll.set_deferred("scroll_vertical", keep)
	if was_dealing:
		deal_in(Vector2.INF, false)


## Updates the pile name shown in the title.
func set_title(t: String) -> void:
	_title = t
	_update_title()


## The listed card views.
func cards() -> Array:
	return _cards


## Current scroll offset (px).
func scroll_position() -> int:
	return _scroll.scroll_vertical


## Card widgets in list order (tests).
func card_widgets() -> Array:
	return _grid.get_children()


## Columns and card width of the current layout (tests / screenshots).
func current_layout() -> Dictionary:
	return {"cols": _grid.columns, "w": float(CardWidget.SIZES["big"].x) if _grid.get_child_count() == 0 else (_grid.get_child(0) as Control).size.x}


## Closes the browser (idempotent), then runs the on_closed callback.
func close() -> void:
	if _closing:
		return
	_closing = true
	CardReveal.cancel(self)
	visible = false
	closed.emit()
	if _on_closed.is_valid():
		_on_closed.call()
	queue_free()


func _update_title() -> void:
	_title_label.text = _title if not _piles.is_empty() else "%s (%d)" % [_title, _cards.size()]
	_title_label.tooltip_text = _hint


func _update_tabs() -> void:
	for z in _tab_buttons:
		var b: GiltButton = _tab_buttons[z]
		b.text = "%s · %d" % [ZONE_TABS[z], (_piles.get(z, []) as Array).size()]
		b.set_pressed_no_signal(z == _zone)
		b.queue_redraw()


## The per-kind legend of the listed cards: a diamond in the kind's colour and "5 Units" for each kind
## present (data, so it stays).
func _update_legend() -> void:
	for ch in _legend.get_children():
		_legend.remove_child(ch)
		ch.queue_free()
	for k in KINDS:
		var n := 0
		for c in _cards:
			if String(c.get("category", "")) in k[2]:
				n += 1
		if n == 0:
			continue
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		var d := LegendDiamond.new(Gilt.category_color(String(k[2][0])).lerp(Gilt.GOLD, 0.0))
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(d)
		item.add_child(Gilt.eyebrow("%d %s" % [n, k[0] if n == 1 else k[1]], 14, Gilt.PARCH, 1.0))
		_legend.add_child(item)
	_place_legend()


## Batch 4 (owner, 9 Dec 2026, polish): a pile of six or seven kinds made the tabs and the legend wider than the
## panel, which then grew past its design width off-centre. The legend keeps its place right of the tabs when it
## fits and drops to its own line under them (right-aligned) when it does not; the panel keeps its width.
func _place_legend() -> void:
	if _legend == null or _bar == null:
		return
	var s := size if size.x > 100.0 else Vector2(1600, 1000)
	var inner := minf(PANEL.x, s.x - 48.0) - 2.0 * PAD.x
	var need := _tabs.get_combined_minimum_size().x + 8.0 + _legend.get_combined_minimum_size().x
	var below := need > inner + 0.5
	var want: Node = _legend_row if below else _bar
	if _legend.get_parent() != want:
		_legend.get_parent().remove_child(_legend)
		want.add_child(_legend)
	_legend_row.visible = below


## True while the legend sits on its own line under the tabs (tests).
func legend_below() -> bool:
	return _legend_row != null and _legend_row.visible


func _on_card_right(w: CardWidget) -> void:
	# Opens over the browser; the browser itself stays untouched underneath.
	CardInspector.open(self, w.view, Callable(), w.get_global_rect())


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
	name = "PileBrowser"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.PILE_BROWSER
	z_as_relative = false
	var dim := ColorRect.new()
	dim.name = "Scrim"
	dim.color = Gilt.DIM_SCRIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			close())
	add_child(dim)
	_panel = GiltPanel.new(Vector4(PAD.x, PAD.y, PAD.x, PAD.y))
	GiltPanel.modal_style(_panel)
	_panel.name = "Panel"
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
	_eyebrow = Gilt.eyebrow("YOUR PILES" if not _piles.is_empty() else "YOUR CARDS", 13, Gilt.GOLD, 4.0)
	titles.add_child(_eyebrow)
	_title_label = Gilt.heading("", 30, Gilt.IVORY, 3.0)
	_title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	titles.add_child(_title_label)
	_hint_label = Gilt.body("", 15, Gilt.MUTED)
	_hint_label.visible = false   # owner rule: no explanation caption
	titles.add_child(_hint_label)
	var x := GiltChips.round_button("x")
	x.name = "Close"
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.pressed.connect(close)
	head.add_child(x)
	v.add_child(GiltRule.new(true, true))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var bar := HBoxContainer.new()
	bar.name = "PileTabs"
	bar.add_theme_constant_override("separation", 8)
	body.add_child(bar)
	_bar = bar
	_legend_row = HBoxContainer.new()
	_legend_row.name = "LegendRow"
	_legend_row.alignment = BoxContainer.ALIGNMENT_END
	_legend_row.visible = false
	body.add_child(_legend_row)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_tabs)
	if not _piles.is_empty():
		for z in ZONES:
			var b := GiltButton.segment("", z == _zone)
			b.name = "Tab_" + z
			b.font_size = 14
			b.track = 2.5
			var zz: String = z
			b.pressed.connect(func(): show_zone(zz))
			_tabs.add_child(b)
			_tab_buttons[z] = b
		_update_tabs()
	_legend = HBoxContainer.new()
	_legend.name = "Legend"
	_legend.add_theme_constant_override("separation", 16)
	_legend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_legend)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)
	_center = CenterContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_center)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 10)
	_center.add_child(pad)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", int(GAP))
	_grid.add_theme_constant_override("v_separation", int(ROW_GAP))
	pad.add_child(_grid)
	_empty = Gilt.heading("Empty", 20, Gilt.MUTED, 3.0, false)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.visible = false
	body.add_child(_empty)
	resized.connect(_relayout)


## Lays the panel out in the window (the design's 1040 x 860, smaller on a small window) and sizes the grid
## cards to fill it.
func _relayout() -> void:
	if _panel == null:
		return
	var s := size if size.x > 100.0 else Vector2(1600, 1000)
	var psz := Vector2(minf(PANEL.x, s.x - 48.0), minf(PANEL.y, s.y - 40.0))
	_place_legend()
	_panel.size = psz
	# Centred on the size it really takes (a content minimum wider than psz would otherwise sit off-centre).
	var real := _panel.size
	_panel.position = ((s - real) / 2.0).round()
	_panel.pivot_offset = real / 2.0
	var avail := Vector2(psz.x - 2.0 * PAD.x - SCROLLBAR_W - 8.0, psz.y - 2.0 * PAD.y - 180.0)
	var lay := readable_layout(_cards.size(), avail.x, CARD_MIN_W, CARD_MAX_W, GAP)
	_grid.columns = int(lay["cols"])
	var w: float = lay["w"]
	for ch in _grid.get_children():
		GameUi.resize_card(ch as CardWidget, Vector2(w, roundf(w / GiltCardFace.ASPECT)))


## Owner G8 (7 Dec 2026): the pile grid for `n` cards in `width` px: as many columns as fit cards at least
## `wmin` wide (`gap` apart; never more columns than cards, at least one), the cards as wide as the columns
## allow up to `wmax`. The rows then scroll: cards never shrink under `wmin` to fit a big pile.
## Returns {"cols", "w"}.
static func readable_layout(n: int, width: float, wmin: float, wmax: float, gap: float) -> Dictionary:
	var cols := maxi(1, int(floorf((width + gap) / (wmin + gap))))
	cols = clampi(cols, 1, maxi(1, n))
	var w := clampf((width - gap * float(cols - 1)) / float(cols), wmin, wmax)
	return {"cols": cols, "w": w}


func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and CardInspector.open_count() == 0:
		get_viewport().set_input_as_handled()
		close()


## A legend's 8 px diamond in a kind's colour.
class LegendDiamond extends Control:
	var col: Color

	func _init(c: Color) -> void:
		col = c
		custom_minimum_size = Vector2(8, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		GiltDraw.diamond(self, c, 8.0, 8.0, 1.0, [col.lightened(0.35), col, col.darkened(0.35)])
