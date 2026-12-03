class_name CardListScreen
extends Control
## "Card list" screen of the Decks menu (F14): the full card catalogue for browsing. The shared
## CardBrowser (search, category / Type / Race / cost filters, sort, responsive smooth-scrolling
## grid, hover and selection feedback, no-results state) fills the left; the right pane shows
## the selected card large with its full details. Right-click (or Enter) opens the shared card
## inspector. Browsing only: nothing here edits a deck.
##
## Playtest 2 Dec 2026 (owner: "Card list should show transformed cards but mark them somehow"): the
## list also holds the transformation-only forms (a God after its Soul, Symbiote Larva after Spawn ...),
## each marked by CardBrowser.mark_transform_only; for one of them the pane shows the card it
## transforms from (click it to go there) instead of the "In your decks" line.
##
## Esc closes an open inspector first (it handles the key itself), otherwise it is the Back
## button. Emits `closed` once on Back.

## Emitted when the screen is closed.
signal closed

## P batch B9 (owner, 18 Nov): the details pane is wider (was 380 px).
const PREVIEW_W := 480

## The page header (title, divider, Back).
var header: PageHeader
## The shared browser (filters + grid).
var browser: CardBrowser

var _preview_holder: CenterContainer
var _preview_card: CardWidget
var _details: CardDetailsPanel
var _facts: PreviewFacts
var _preview_title: Label
var _note: Label
var _preview_empty: Control
var _preview_body: Control
var _shown_id: int = -1
## The "transforms from" block of the pane (shown for a transformation-only form).
var _from: TransformFrom
var _summaries: Dictionary = {}
var _leaving := false


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DeckBuilder.table_backdrop(self)
	var margin := UIStyle.full_rect_margin(UIStyle.SAFE_PAGE)
	add_child(margin)
	var root := VBoxContainer.new()
	UIStyle.pad(root, "lg")
	margin.add_child(root)

	# Page header (design review #73): SCREEN title, house divider, a 44 px "‹ Back".
	header = PageHeader.new("Card list")   # 2026-12-03 batch 2 (owner FB-2: was "Card Catalogue")
	header.back_pressed.connect(_on_back)
	root.add_child(header)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIStyle.pad(body, "lg")
	root.add_child(body)

	var left := DeckBuilder.plate()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := VBoxContainer.new()
	UIStyle.pad(lv, "md")
	left.add_child(lv)
	lv.add_child(DeckBuilder.heading("All cards"))
	browser = CardBrowser.new(true, 0)
	browser.include_transform_only = true
	browser.default_sort = "index"   # owner, 24 Nov: the sheet's index orders the lists (was by cost, 18 Nov)
	browser.card_selected.connect(show_card)
	browser.card_inspected.connect(func(id): inspect_card(id))
	browser.card_activated.connect(func(id): inspect_card(id))
	browser.filters_changed.connect(_on_filters_changed)
	lv.add_child(browser)
	browser.build()

	_build_preview(body)
	var ids := browser.visible_ids()
	if not ids.is_empty():
		browser.select(int(ids[0]))
	else:
		_show_empty_preview()


func _build_preview(body: HBoxContainer) -> void:
	var p := DeckBuilder.plate(UIStyle.PANEL_INK)
	p.custom_minimum_size = Vector2(PREVIEW_W, 0)
	body.add_child(p)
	var v := VBoxContainer.new()
	UIStyle.pad(v, "md")
	p.add_child(v)
	v.add_child(DeckBuilder.heading("Selected card"))
	# Illustrated empty state (design review #79): an engraved card outline on the leather, no box.
	_preview_empty = CenterContainer.new()
	_preview_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_empty.add_child(EngravedIcon.empty_state("card", "No card selected", "Click a card in the catalogue to read it here.", "", Callable(), PREVIEW_W - 80.0))
	_preview_empty.visible = false
	v.add_child(_preview_empty)
	_preview_body = VBoxContainer.new()
	_preview_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIStyle.pad(_preview_body, "md")
	v.add_child(_preview_body)
	_preview_holder = CenterContainer.new()
	_preview_body.add_child(_preview_holder)
	# Under the card, outside the details' scroll: always in view, however long the rules are.
	_from = TransformFrom.new()
	_from.base_requested.connect(go_to_card)
	_preview_body.add_child(_from)
	var sc := ScrollArea.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_body.add_child(sc)
	var inner := VBoxContainer.new()
	UIStyle.pad(inner, "md")
	_details = CardDetailsPanel.new()
	_details.construction = true
	_details.raised = true       # 2026-12-03: soft shadows on the stat tiles and rule blocks
	inner.add_child(_details)
	# Always-shown facts under the stats (design review #77): the Rules placeholder of a vanilla
	# card, where the player's saved decks use it, and its kind and cost.
	_facts = PreviewFacts.new(false)
	inner.add_child(_facts)
	_note = UIStyle.label("", 13, UIStyle.BAD, true)
	inner.add_child(_note)
	sc.set_content(inner)


func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


## Shows card `id` in the right-hand pane.
func show_card(id: int) -> void:
	if not CardDB.has(id):
		_show_empty_preview()
		return
	_preview_empty.visible = false
	_preview_body.visible = true
	if id == _shown_id:
		return
	_shown_id = id
	for c in _preview_holder.get_children():
		_preview_holder.remove_child(c)
		c.queue_free()
	var s := _summary(id)
	_preview_card = CardWidget.new().setup(MatchView.summary_view(s), "big")
	_preview_card.show_tooltip = false   # P batch (show, don't tell): no "Right-click to inspect" tooltip
	_preview_card.right_pressed.connect(func(pw): inspect_card(id, pw))
	_preview_card.pressed.connect(func(pw): inspect_card(id, pw))
	_preview_holder.add_child(_preview_card)
	var only := CardBrowser.is_transform_only(id)
	if only:
		CardBrowser.mark_transform_only(_preview_card)
	_details.show_card(MatchView.summary_view(s))
	_facts.show_card(id, _details.sections.has("rules"))
	_facts.set_usage_visible(not only)   # a transformed form is never in a deck
	_from.show_for(id)
	_note.visible = s["support"] != "full"
	_note.text = "Implementation: %s" % s["support"]
	if not UIStyle.reduce_motion and is_inside_tree():
		_preview_card.modulate.a = 0.0
		_preview_card.pivot_offset = _preview_card.size / 2.0
		_preview_card.scale = Vector2(0.96, 0.96)
		var tw := _preview_card.create_tween().set_parallel(true)
		tw.tween_property(_preview_card, "modulate:a", 1.0, UIStyle.dur(0.14))
		tw.tween_property(_preview_card, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The card shown in the preview pane (-1 when none).
func shown_id() -> int:
	return _shown_id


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


## True while the preview shows its "No card selected" state.
func preview_is_empty() -> bool:
	return _preview_empty.visible


## Opens the shared inspector for card `id`. `from_widget` is the card that was clicked (the
## preview card); the zoom starts from it (M7). Without one it starts from the card's catalogue
## cell when that cell is on screen.
func inspect_card(id: int, from_widget: Control = null) -> CardInspector:
	var w: Control = from_widget if from_widget != null else browser.cell_widget(id)
	return CardInspector.open(self, MatchView.summary_view(_summary(id)), Callable(), CardInspector.source_rect(w))


func _show_empty_preview() -> void:
	_shown_id = -1
	_preview_empty.visible = true
	_preview_body.visible = false


## Keeps the preview in step with the filters: a selection the filters hid gives way to the first
## visible card; no visible cards shows the empty preview.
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
	Sfx.play("back")   # F22: Back button and Esc alike; one sound (coalesced with the button's)
	_leaving = true
	closed.emit()


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo or ke.keycode != KEY_ESCAPE or not is_visible_in_tree():
		return
	if CardInspector.open_count() > 0:
		return   # the inspector closes itself on this key; nothing else happens
	get_viewport().set_input_as_handled()
	_on_back()


## Number of cards per CardScripts support status ("full", "partial", ...).
static func support_counts() -> Dictionary:
	var counts := {}
	for d in CardDB.collectible():
		var s := CardScripts.support_status(d["id"])
		counts[s] = counts.get(s, 0) + 1
	return counts


## Playtest 2 Dec 2026: the pane's "Transforms from" block for a transformation-only form: the
## Transform blossom and caption, then the card it transforms from as a small live card with its name.
## Clicking the card emits `base_requested` (the screen selects that card). Hidden for other cards.
class TransformFrom extends PanelContainer:
	signal base_requested(id: int)

	## The preview card's size (2:3).
	const CARD := Vector2(64, 96)
	## The card shown (-1 when hidden).
	var base_id: int = -1
	var _card: CardWidget
	var _name: Label

	func _init() -> void:
		name = "TransformFrom"
		visible = false
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := CardDetailsPanel.block_style(TransformGlyph.COLOR, 0.85, UIStyle.CONTENT_FLOOR)
		sb.bg_color = Color(0.075, 0.05, 0.085, 0.92)
		sb.border_width_left = CardDetailsPanel.BLOCK_BAR_W
		add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 7)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(head)
		head.add_child(TransformGlyph.new(16.0))
		var cap := UIStyle.label("TRANSFORMS FROM", 14, TransformGlyph.COLOR)
		cap.add_theme_font_override("font", UIStyle.font_bold())
		head.add_child(cap)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		_card = CardWidget.new()
		_card.name = "BaseCard"
		_card.show_tooltip = false
		_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_card.pressed.connect(func(_w):
			if base_id != -1:
				Sfx.play("select")
				base_requested.emit(base_id))
		_card.mouse_entered.connect(func(): _card.fx_glow = Color(TransformGlyph.COLOR, 0.85))
		_card.mouse_exited.connect(func(): _card.fx_glow = Color(TransformGlyph.COLOR, 0.0))
		row.add_child(_card)
		_name = UIStyle.label("", 19, UIStyle.GOLD_HI, true, true)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_name)

	## Shows the block for card `id` (its base card); hides it for a card that is not a
	## transformation-only form. Returns true when shown.
	func show_for(id: int) -> bool:
		base_id = CardListScreen.transforms_from(id)
		visible = base_id != -1
		if not visible:
			return false
		_card.setup(MatchView.def_view(base_id), "mini")
		GameUi.resize_card(_card, CARD)
		var mark := _card.get_node_or_null("TransformOnlyMark")
		if mark != null:
			mark.free()
		_card.modulate = Color.WHITE
		if CardBrowser.is_transform_only(base_id):
			CardBrowser.mark_transform_only(_card)   # Larva, itself a transformed form
		_name.text = String(CardDB.get_def(base_id)["name"])
		return true

	## The base card widget (tests and dev drivers).
	func base_card() -> CardWidget:
		return _card
