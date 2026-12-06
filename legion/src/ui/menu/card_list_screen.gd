class_name CardListScreen
extends Control
## The Collection (F14 card list; Gilt redesign, owner 5 Dec 2026, card-list.png): the top bar with
## "< MAIN MENU", the COLLECTION · DECKS tabs and the coin placeholder; the shared CardBrowser (search,
## Type chips, cost gems, the dropdown filter with category / Race / Transformed / Disabled, Sort) over five
## columns of Gilt cards that flip to their rules on hover, each with its owned pips; "148 of 235 cards
## collected" (placeholder, PlayerProfile.COLLECTED) at the foot; and the Selected Card panel on the right:
## the card (with its rules back peeking out behind it), name, tags, ATK / DEF with their base, the rules,
## and the Transforms From / Into links. Browsing only: nothing here edits a deck.
##
## Click a card to select it; click it again (or the panel's card, right-click, Enter) for the Card
## Details modal. Playtest 2 Dec 2026: the list also holds the transformation-only forms, marked by
## CardBrowser.mark_transform_only; the panel links the card one transforms from (click to go there).
## Esc closes an open details modal first (it handles the key itself), otherwise it is the Back crumb.
## Emits `closed` once on Back, `decks_requested` for the DECKS tab.

## Emitted when the screen is closed (Back).
signal closed
## The DECKS tab was chosen.
signal decks_requested

## The Selected Card panel's width (card-list.png: 356 px).
const PREVIEW_W := 356
## The panel's card (the grid's size) and the stack it sits in.
const PANEL_CARD := Vector2(206.3, 291.6)

## The top bar (back crumb, tabs, coins).
var header: GiltTopBar
## The shared browser (filters + grid).
var browser: CardBrowser
## "148 of 235 cards collected".
var collected_label: Label

var _panel: GiltPanel
var _preview_card: CardWidget
var _peek: CardWidget
var _name: Label
var _tags_box: VBoxContainer
var _stats: HBoxContainer
var _atk: CardStatBox
var _def: CardStatBox
var _rules: GiltRulesBlock
var _rules_scroll: SmoothScroll
var _note: Label
var _preview_empty: Control
var _preview_body: Control
var _shown_id: int = -1
## The panel's "Transforms from" link (shown for a transformation-only form) and "Transforms into".
var _from: TransformLink
var _into: TransformLink
var _summaries: Dictionary = {}
var _leaving := false
## The card a second click opens (the one the last click selected; -1 after any other selection).
var _armed_id: int = -1


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header = CollectionUi.frame(self, CollectionUi.TAB_COLLECTION)
	header.back_pressed.connect(_on_back)
	header.tab_selected.connect(func(i: int):
		if i == CollectionUi.TAB_DECKS:
			_go_decks())
	var body := MarginContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The grid's cells overhang its cards by CardBrowser.CELL_PAD: the cards sit at the design's x 48.
	body.add_theme_constant_override("margin_left", int(CollectionUi.LEFT) - CardBrowser.CELL_PAD)
	body.add_theme_constant_override("margin_right", int(CollectionUi.LEFT))
	body.add_theme_constant_override("margin_top", int(CollectionUi.TOP))
	body.add_theme_constant_override("margin_bottom", 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	var row := HBoxContainer.new()
	# The grid is exactly five cells wide (1130 px) with its 4 px scroll bar after it (x 1168).
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)

	var left := Control.new()
	left.name = "Left"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	browser = CardBrowser.new(true, CardBrowser.FOOT_H)
	browser.include_transform_only = true
	browser.pips_mode = "owned"
	browser.scroll_pad = 96
	browser.default_sort = "index"   # owner, 24 Nov: the sheet's index orders the lists
	browser.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	browser.card_selected.connect(show_card)
	browser.card_clicked.connect(_on_card_clicked)
	browser.card_inspected.connect(func(id): inspect_card(id))
	browser.card_activated.connect(func(id): inspect_card(id))
	browser.filters_changed.connect(_on_filters_changed)
	left.add_child(browser)
	browser.build()
	# The grid fades into the page under the last row (card-list.png "Grid Fade"), with the count on it.
	var fade := FootFade.new()
	fade.name = "GridFade"
	fade.anchor_left = 0.0
	fade.anchor_right = 1.0
	fade.anchor_top = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_top = -150
	fade.offset_right = -16
	left.add_child(fade)
	collected_label = Gilt.eyebrow(collected_text(), 14, Gilt.MUTED, 1.5)
	collected_label.name = "Collected"
	collected_label.offset_left = CardBrowser.CELL_PAD
	collected_label.anchor_top = 1.0
	collected_label.anchor_bottom = 1.0
	collected_label.offset_top = -42
	collected_label.offset_bottom = -20
	left.add_child(collected_label)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = PREVIEW_W
	right.add_theme_constant_override("separation", 0)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	_build_preview(right)
	var gap := Control.new()
	gap.custom_minimum_size.y = 1000.0 - CollectionUi.PANEL_BOTTOM
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(gap)

	var ids := browser.visible_ids()
	if not ids.is_empty():
		browser.select(int(ids[0]))
	else:
		_show_empty_preview()


## "148 of 235 cards collected": the placeholder owned count (PlayerProfile) of the collectable cards.
static func collected_text() -> String:
	return "%d of %d cards collected" % [PlayerProfile.COLLECTED, CardDB.collectible().size()]


func _build_preview(host: VBoxContainer) -> void:
	_panel = GiltPanel.new(Vector4(24, 26, 24, 22))
	_panel.name = "SelectedPanel"
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	var eb := Gilt.eyebrow("SELECTED CARD", 12, Gilt.GOLD, 4.0)
	eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(eb)
	_preview_empty = CollectionUi.empty_state("layers", "No card selected")
	_preview_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_empty.visible = false
	v.add_child(_preview_empty)
	var body := VBoxContainer.new()
	body.name = "PreviewBody"
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_body = body
	v.add_child(body)
	# The card stack (300 px): the rules back peeks out behind the card, turned 5 degrees.
	var stack := Control.new()
	stack.name = "CardStack"
	stack.custom_minimum_size = Vector2(0, 300)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(stack)
	_peek = CardWidget.new()
	_peek.name = "PeekBack"
	_peek.auto_hover = false
	_peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek.modulate = Color(1, 1, 1, 0.6)
	stack.add_child(_peek)
	_preview_card = CardWidget.new()
	_preview_card.name = "PreviewCard"
	_preview_card.flip_on_hover = true
	_preview_card.right_pressed.connect(func(pw): inspect_card(_shown_id, pw))
	_preview_card.pressed.connect(func(pw): inspect_card(_shown_id, pw))
	stack.add_child(_preview_card)
	stack.resized.connect(func(): _place_stack(stack))
	var id_box := VBoxContainer.new()
	id_box.add_theme_constant_override("separation", 8)
	id_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(id_box)
	_name = Gilt.heading("", 18, Gilt.IVORY, 1.0)
	_name.name = "CardName"
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.add_theme_constant_override("line_spacing", -4)
	id_box.add_child(_name)
	_tags_box = VBoxContainer.new()
	_tags_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	id_box.add_child(_tags_box)
	_note = Gilt.eyebrow("", 13, Color("f08a7a"), 1.0)
	_note.name = "SupportNote"
	_note.visible = false
	id_box.add_child(_note)
	_stats = HBoxContainer.new()
	_stats.name = "Stats"
	_stats.add_theme_constant_override("separation", 10)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_stats)
	_atk = CardStatBox.new("ATK")
	_def = CardStatBox.new("DEF")
	_stats.add_child(_atk)
	_stats.add_child(_def)
	_rules_scroll = SmoothScroll.new()
	_rules_scroll.name = "RulesScroll"
	_rules_scroll.theme = CollectionUi.scroll_theme()
	_rules_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_rules_scroll)
	_rules = GiltRulesBlock.new([], 14.0)
	_rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules.add_theme_constant_override("separation", 12)
	_rules_scroll.add_child(_rules)
	_from = TransformLink.new("from")
	_from.base_requested.connect(go_to_card)
	body.add_child(_from)
	_into = TransformLink.new("into")
	_into.base_requested.connect(go_to_card)
	body.add_child(_into)


func _place_stack(stack: Control) -> void:
	var x := floorf((stack.size.x - PANEL_CARD.x) / 2.0)
	GameUi.resize_card(_preview_card, PANEL_CARD)
	_preview_card.position = Vector2(x, 2)
	GameUi.resize_card(_peek, PANEL_CARD)
	_peek.pivot_offset = Vector2.ZERO
	_peek.position = Vector2(x + 42.0, 10)
	_peek.rotation = deg_to_rad(5.0)


func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


## Shows card `id` in the Selected Card panel.
func show_card(id: int) -> void:
	if not CardDB.has(id):
		_show_empty_preview()
		return
	_preview_empty.visible = false
	_preview_body.visible = true
	if id == _shown_id:
		return
	_shown_id = id
	_armed_id = -1
	var s := _summary(id)
	var v := MatchView.summary_view(s)
	_preview_card.setup(v, "big")
	_peek.setup(v, "big")
	_peek.flip_t = 1.0
	_place_stack(_preview_card.get_parent())
	for n in ["TransformOnlyMark", "DisabledBand"]:
		var m: Node = _preview_card.get_node_or_null(n)
		if m != null:
			m.free()
	_preview_card.modulate = Color.WHITE
	var only := CardBrowser.is_transform_only(id)
	if only:
		CardBrowser.mark_transform_only(_preview_card)
	if CardDB.is_disabled(id):
		CardBrowser.mark_disabled(_preview_card)
	_name.text = String(s["name"])
	for c in _tags_box.get_children():
		c.queue_free()
	_tags_box.add_child(CollectionUi.tags(v))
	var unit := CardDetailsPanel.is_unit_view(v)
	_stats.visible = unit
	if unit:
		_atk.set_values(v.get("atk"), v.get("printed_atk"))
		_def.set_values(v.get("def"), v.get("printed_def"))
	_rules.set_sections(CollectionUi.rule_sections(v))
	_rules_scroll.scroll_vertical = 0
	_from.show_for(id)
	_into.show_for(id)
	_note.visible = s["support"] != "full"
	_note.text = "Implementation: %s" % s["support"]
	if not UIStyle.reduce_motion and is_inside_tree():
		_preview_card.modulate.a = 0.0
		var tw := _preview_card.create_tween()
		tw.tween_property(_preview_card, "modulate:a", 1.0, UIStyle.dur(0.14))


## The card shown in the panel (-1 when none).
func shown_id() -> int:
	return _shown_id


## The panel's big card (tests, dev drivers).
func preview_card() -> CardWidget:
	return _preview_card


## The card transformation-only form `id` transforms from (the card whose `transforms_into` is it;
## Symbiote Larva for Siphonophore), -1 for any other card.
static func transforms_from(id: int) -> int:
	if not CardBrowser.is_transform_only(id):
		return -1
	for d in CardDB.all():
		if CardDB.transforms_into(int(d["id"])) == id:
			return int(d["id"])
	return -1


## Selects card `id` in the list and scrolls it into view; filters that hide it are cleared first.
func go_to_card(id: int) -> void:
	if browser.cell(id) == null:
		return
	if not browser.is_shown(id):
		browser.clear_filters()
		if not browser.is_shown(id) and CardDB.is_disabled(id):
			# A disabled card is hidden by default (FB-5): tick Disabled to reach it.
			browser.set_filter("special", browser.filter_values("special") + [CardBrowser.SPECIAL_DISABLED])
		await get_tree().process_frame   # the grid lays the returned cells out
	browser.select(id)
	browser.reveal(id)


## True while the panel shows its "No card selected" state.
func preview_is_empty() -> bool:
	return _preview_empty.visible


## Opens the Card Details modal for card `id`. `from_widget` is the card that was clicked; the zoom
## starts from it (M7). Without one it starts from the card's grid cell when that cell is on screen.
func inspect_card(id: int, from_widget: Control = null) -> CardInspector:
	if not CardDB.has(id):
		return null
	var w: Control = from_widget if from_widget != null else browser.cell_widget(id)
	return CardInspector.open(self, MatchView.summary_view(_summary(id)), Callable(), CardInspector.source_rect(w), {"owned": true})


## A grid click: the first selects (the browser already did); a click on the card already shown opens
## its details.
func _on_card_clicked(id: int) -> void:
	if _armed_id == id:
		inspect_card(id)
	_armed_id = id


func _show_empty_preview() -> void:
	_shown_id = -1
	_preview_empty.visible = true
	_preview_body.visible = false


## Keeps the panel in step with the filters: a selection the filters hid gives way to the first visible
## card; no visible cards shows the empty panel.
func _on_filters_changed() -> void:
	if _preview_body == null:
		return
	var ids := browser.visible_ids()
	if ids.is_empty():
		_show_empty_preview()
	elif not ids.has(browser.selected_id):
		browser.select(int(ids[0]))
	else:
		show_card(browser.selected_id)


func _on_back() -> void:
	if _leaving:
		return
	Sfx.play("back")
	_leaving = true
	closed.emit()


func _go_decks() -> void:
	if _leaving:
		return
	_leaving = true
	decks_requested.emit()


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo or ke.keycode != KEY_ESCAPE or not is_visible_in_tree():
		return
	if CardInspector.open_count() > 0:
		return   # the modal closes itself on this key; nothing else happens
	get_viewport().set_input_as_handled()
	_on_back()


## Number of cards per CardScripts support status ("full", "partial", ...).
static func support_counts() -> Dictionary:
	var counts := {}
	for d in CardDB.collectible():
		var s := CardScripts.support_status(d["id"])
		counts[s] = counts.get(s, 0) + 1
	return counts


## The grid's foot fade (card-list.png "Grid Fade": clear to #0F0C0A fa at 62%).
class FootFade extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c0 := Color(0.059, 0.047, 0.039, 0.0)
		var c1 := Color(0.059, 0.047, 0.039, 0.98)
		var y1 := size.y * 0.62
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, y1), Vector2(0, y1)]),
			PackedColorArray([c0, c0, c1, c1]))
		draw_rect(Rect2(0, y1, size.x, size.y - y1), c1)


## The panel's transformation link (card-list.png "Transforms From"): a dark row with a pink line, the
## linked card's art, "↻ TRANSFORMS FROM" (or INTO) and its name, and a chevron. "from" shows for a
## transformation-only form (the card it transforms from), "into" for a card that transforms. Clicking it
## (or emitting `pressed`) emits `base_requested` with the linked id (the screen selects that card).
class TransformLink extends BaseButton:
	signal base_requested(id: int)

	## "from" or "into".
	var kind := "from"
	## The linked card (-1 when hidden).
	var base_id: int = -1
	var _art: Texture2D
	var _name: Label
	var _cap: Label
	var _hover := false

	func _init(p_kind: String = "from") -> void:
		kind = p_kind
		name = "TransformFrom" if kind == "from" else "TransformInto"
		visible = false
		custom_minimum_size = Vector2(0, 78)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.anchor_right = 1.0
		col.anchor_bottom = 1.0
		col.offset_left = 12 + 40 + 12
		col.offset_right = -34
		add_child(col)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 5)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(head)
		var ic := Gilt.icon_rect("refresh-cw", 11.0, TransformGlyph.COLOR)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(ic)
		_cap = Gilt.eyebrow("TRANSFORMS FROM" if kind == "from" else "TRANSFORMS INTO", 11, TransformGlyph.COLOR, 2.0)
		head.add_child(_cap)
		_name = Gilt.heading("", 13, Gilt.IVORY, 0.0, false)
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.add_theme_constant_override("line_spacing", -2)
		col.add_child(_name)
		pressed.connect(func():
			if base_id != -1:
				Sfx.play("select")
				base_requested.emit(base_id))
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	## Shows the link for card `id`; hides it when `id` has no such link. Returns true when shown.
	func show_for(id: int) -> bool:
		base_id = CardListScreen.transforms_from(id) if kind == "from" else CardDB.transforms_into(id)
		visible = base_id != -1
		if not visible:
			return false
		var v := MatchView.def_view(base_id)
		_art = CardArt.texture_for(v)
		_name.text = String(v["name"])
		queue_redraw()
		return true

	## The link itself (tests and dev drivers press it).
	func base_card() -> Control:
		return self

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var pink := TransformGlyph.COLOR
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), Color(pink, 0.33 if not _hover else 0.7), 3.0)
		if _hover:
			GiltDraw.box(self, r, Color(pink, 0.06), Color.TRANSPARENT, 3.0)
		var ar := Rect2(12, (size.y - 56.0) / 2.0, 40, 56)
		draw_rect(ar, Color("0f0c0b"))
		if _art != null:
			GiltDraw.tex_cover(self, _art, ar, Color.WHITE, Vector2(0.5, 0.3))
		GiltDraw.box(self, ar, Color.TRANSPARENT, Gilt.LINE, 3.0)
		var ch := Gilt.icon("chevron-right")
		if ch != null:
			draw_texture_rect(ch, Rect2(Vector2(size.x - 26.0, (size.y - 14.0) / 2.0), Vector2(14, 14)), false,
				Gilt.GOLD_L if _hover else Gilt.GOLD)
