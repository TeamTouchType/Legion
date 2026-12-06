class_name DeckBuilder
extends Control
## The deck builder (Gilt redesign, owner 5 Dec 2026, deck-builder.png). The top bar with the DECKS tab
## active and the "< DECKS" crumb back to the deck list; the shared CardBrowser (search, Type chips, cost
## gems, the dropdown filter) over pages of Gilt cards that flip to their rules on hover, each with its
## "N in deck" pips; and the deck panel on the right: the deck's name (pencil to rename), its card count,
## the AP CURVE and TYPES, the Main and Extra Deck rows (cost gem, name, Type, ×N, the card's art fading in
## from the right) and Save Deck. The deck is a flat id list; Fusion / Arcane / Spirit cards go to the
## Extra Deck automatically. Size is capped by DeckStore (99 combined, 15 Extra, F16) with no visible limit:
## Add simply becomes unavailable. Presentation only: persists through DeckStore.
##
## Input (no drag and drop): left-click a grid card to add a copy (it flies to its row), a deck row to
## remove one; right-click opens the Card Details (with Add To Deck). Keyboard: arrows move the grid
## selection, Enter or + adds the shown card (the last one hovered or picked), - removes one, Esc = Back
## (with the unsaved-changes question) unless the details or a question is open. Edits update `counts` at
## once; the fly and sound (F24) are presentation on top and never gate input.
## The deck list (DeckListScreen) holds the deck operations around editing: new, copy, delete, rename.

## Back (to the deck list).
signal closed
## The COLLECTION tab (after the unsaved-changes question).
signal collection_requested

## The deck panel's width (deck-builder.png: 572 px).
const PANEL_W := 572
## Deck row height and gap (deck-builder.png "Row": 40 px, 5 apart).
const ROW_H := 40
const ROW_GAP := 5
## Gap between the status toast and the bottom edge of the page.
const TOAST_GAP := 24
## Fly animation (F24): seconds, and how many ghost cards may be in flight at once.
const FLY_TIME := 0.34
const MAX_GHOSTS := 6
## The floating card a hovered deck row shows beside the panel.
const ROW_PREVIEW := Vector2(240, 339.3)

## card id -> copies in the working deck
var counts: Dictionary = {}
## The deck's name (an inline field: the pencil focuses it).
var deck_name_edit: LineEdit
var dirty: bool = false
## The shared catalogue browser (filters + grid).
var browser: CardBrowser
## The top bar (crumb, tabs, coins).
var header: GiltTopBar

var _loaded_name: String = ""
var _panel: GiltPanel
var _count_label: Label
var _curve: ApCurve
var _types: TypeCounts
var _deck_scroll: SmoothScroll
var _deck_box: VBoxContainer
var _empty_note: Control
## "main" / "extra" -> {box, list, value (the header's count Label)}
var _sections: Dictionary = {}
## card id -> its deck row (reused between refreshes so hover and scroll survive a click).
var _deck_rows: Dictionary = {}
var _cat_index: Dictionary = {}
var _main_n := 0
var _extra_n := 0
var _save_btn: GiltButton
var _pencil: GiltRoundButton
var _name_err: Label
var _status: Label
var _status_panel: PanelContainer
var _status_tw: Tween
var _summaries: Dictionary = {}
## The card + / - / Enter act on: the last grid card or deck row hovered, or picked.
var _preview_id: int = -1
var _hover_want: int = -1
var _row_preview: CardWidget
var _overlay: ConfirmDialog
var _fx_layer: Control
var _ghosts: Array = []
var _leaving := false


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cat_index = CardBrowser.catalogue_index()
	_build()
	_refresh_deck()
	var ids := browser.visible_ids()
	if not ids.is_empty():
		_select(int(ids[0]))


# ------------------------------------------------------------ pure logic (testable)

## True if card def `d` passes the filters (see CardBrowser.matches).
static func matches(d: Dictionary, query: String, category: String, type: String, race: String, cost: String) -> bool:
	return CardBrowser.matches(d, query, category, type, race, cost)


## Expands a counts dictionary to a sorted id list (the DeckStore format).
static func counts_to_cards(c: Dictionary) -> Array:
	var ids := c.keys()
	ids.sort()
	var out := []
	for id in ids:
		for i in int(c[id]):
			out.append(int(id))
	return out


## Collapses a DeckStore id list into card id -> copies.
static func cards_to_counts(cards: Array) -> Dictionary:
	var c := {}
	for id in cards:
		c[int(id)] = int(c.get(int(id), 0)) + 1
	return c


## Deck card ids in canonical catalogue order (F17): CardDB order, matched by stable id, never
## by display name or insertion order. Unknown ids sort last by id.
static func catalogue_sorted(ids: Array, index_of: Dictionary) -> Array:
	var out := ids.duplicate()
	out.sort_custom(func(a, b):
		var ia: int = index_of.get(int(a), 1 << 30)
		var ib: int = index_of.get(int(b), 1 << 30)
		if ia != ib:
			return ia < ib
		return int(a) < int(b))
	return out


## The up-to-`n` most common non-empty Types in a deck id list, most frequent first.
static func dominant_types(cards: Array, n: int = 3) -> Array:
	var tally := {}
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var t = CardDB.get_def(int(id))["type"]
		if t != null and String(t) != "":
			tally[String(t)] = int(tally.get(String(t), 0)) + 1
	var types := tally.keys()
	types.sort_custom(func(a, b):
		if tally[a] != tally[b]:
			return tally[a] > tally[b]
		return String(a) < String(b))
	return types.slice(0, n)


# ------------------------------------------------------------ public editing API

## Why one more copy of `id` cannot be added right now ("" when it can). A transformation-only
## form (listed while Transformed is ticked, 2026-12-03) never goes in a deck.
func add_block_reason(id: int) -> String:
	if CardBrowser.is_transform_only(id):
		return TRANSFORM_ONLY_REASON
	return DeckStore.add_block_reason(_main_n, _extra_n, id)


## add_block_reason() of a transformation-only form (never shown: the card's look says it).
const TRANSFORM_ONLY_REASON := "A transformed form is not put in a deck."


## Adds up to `n` copies of card `id`, stopping at the deck caps. Returns the copies added.
func add_card(id: int, n: int = 1) -> int:
	var added := 0
	for i in n:
		if add_block_reason(id) != "":
			break
		counts[id] = int(counts.get(id, 0)) + 1
		if DeckStore.is_extra(id):
			_extra_n += 1
		else:
			_main_n += 1
		added += 1
	if added > 0:
		dirty = true
		_refresh_deck()
		_update_cell(id)
	return added


## Removes one copy of card `id` (no-op when absent; never goes below zero).
func remove_card(id: int) -> bool:
	if int(counts.get(id, 0)) <= 0:
		return false
	counts[id] = int(counts[id]) - 1
	if int(counts[id]) <= 0:
		counts.erase(id)
	dirty = true
	_recount()
	_refresh_deck()
	_update_cell(id)
	return true


## Sets the search text and refreshes the catalogue.
func set_filters(query: String) -> void:
	browser.set_query(query)


## Starts an empty, unnamed deck.
func new_deck() -> void:
	counts = {}
	deck_name_edit.text = ""
	(deck_name_edit as NameEdit).fit()
	_loaded_name = ""
	dirty = false
	_clear_name_error()
	_after_replace()


## Replaces the working deck with `cards` under `name` (not dirty). Never trims: a deck saved
## before the caps opens intact and can only shrink until it is legal again.
func load_cards(name: String, cards: Array) -> void:
	counts = {}
	for id in cards:
		if CardDB.has(int(id)):
			counts[int(id)] = int(counts.get(int(id), 0)) + 1
	deck_name_edit.text = name
	(deck_name_edit as NameEdit).fit()
	_loaded_name = name
	dirty = false
	_clear_name_error()
	_after_replace()


## Opens saved deck `n` (the deck list's Edit Deck); false when there is no such deck.
func open_saved(n: String) -> bool:
	for dk in DeckStore.list():
		if dk["name"] == n:
			load_cards(n, dk["cards"])
			return true
	return false


## An unsaved copy of `cards` named `n` (a structure deck's Copy Deck, the deck list's copies).
func start_copy(n: String, cards: Array) -> void:
	load_cards(n, cards)
	dirty = true
	_loaded_name = ""
	_refresh_deck()


## Saves the working deck under its name; false (with an inline message by the name field) when
## unnamed or over the deck caps.
func save() -> bool:
	var n := deck_name_edit.text.strip_edges()
	if n == "":
		_say("Give the deck a name before saving.", true)
		return false
	var cards := counts_to_cards(counts)
	var err := DeckStore.validate(cards)
	if err != "":
		_say(err, true)
		return false
	DeckStore.save_deck(n, cards)
	dirty = false
	_loaded_name = n
	_clear_name_error()
	_refresh_deck()
	_say("Saved \"%s\"." % n)
	return true


## Renames the loaded saved deck to the text in the name field, keeping the working cards.
## False (with a message) when no saved deck is loaded, the name is empty/unchanged or taken.
func rename_loaded() -> bool:
	var n := deck_name_edit.text.strip_edges()
	if not has_saved_deck_loaded():
		_say("Save the deck first.", true)
		return false
	if n == "" or n == _loaded_name:
		_say("Type a different name to rename \"%s\"." % _loaded_name, true)
		return false
	if _saved_exists(n):
		_say("A saved deck named \"%s\" already exists." % n, true)
		return false
	var err := DeckStore.validate(counts_to_cards(counts))
	if err != "":
		_say(err, true)
		return false
	DeckStore.delete_deck(_loaded_name)
	DeckStore.save_deck(n, counts_to_cards(counts))
	_say("Renamed \"%s\" to \"%s\"." % [_loaded_name, n])
	_loaded_name = n
	dirty = false
	_clear_name_error()
	_refresh_deck()
	return true


## True when the editor holds a deck that exists in the saved list.
func has_saved_deck_loaded() -> bool:
	return _loaded_name != "" and _saved_exists(_loaded_name)


## The name of the saved deck being edited ("" for a new or copied deck).
func loaded_name() -> String:
	return _loaded_name


func _saved_exists(n: String) -> bool:
	for dk in DeckStore.list():
		if dk["name"] == n:
			return true
	return false


## The catalogue card widget of card `id` (null when absent): emit its `pressed` / `right_pressed`.
func cell_widget(id: int) -> CardWidget:
	return browser.cell_widget(id)


## The deck row of card `id` (null when it is not in the deck): emit its `pressed` / `right_pressed`.
func deck_widget(id: int) -> DeckRow:
	return _deck_rows[id] if _deck_rows.has(id) and counts.has(id) else null


## The deck rows in display order (Main, then Extra).
func deck_rows() -> Array:
	var out: Array = []
	for key in ["main", "extra"]:
		for r in (_sections[key]["list"] as VBoxContainer).get_children():
			if not r.is_queued_for_deletion():
				out.append(r)
	return out


## The pips line under catalogue card `id` reads "N in deck" while the deck holds copies ("" otherwise).
func cell_count_text(id: int) -> String:
	var p := browser.pips(id)
	return p.text if p != null and p.mode == "deck" and not p.dim else ""


## The pips line under catalogue card `id` (null for a card without one).
func _cell_tag(id: int) -> CardPips:
	var p := browser.pips(id) if browser != null else null
	return p if p != null and p.mode == "deck" else null


## Number of catalogue cells currently shown (passing the filters).
func visible_cell_count() -> int:
	return browser.visible_count()


## The shown card id (the one + / - / Enter act on), -1 when none.
func preview_id() -> int:
	return _preview_id


## True when one more copy of the shown card can be added right now (false: deck full, or none shown).
func can_add_shown() -> bool:
	return _preview_id >= 0 and add_block_reason(_preview_id) == ""


## The Save Deck button.
func save_button() -> GiltButton:
	return _save_btn


## The deck's card count as shown at the top of the panel.
func count_text() -> String:
	return _count_label.text


## The AP curve (copies per cost 0, 1, 2, 3, 4+) as drawn.
func curve_values() -> Array:
	return _curve.values.duplicate()


## The Types shown as [[type, copies], ...].
func type_values() -> Array:
	return _types.values.duplicate()


## Ghost cards currently flying (F24 presentation; dev/test helper).
func ghost_count() -> int:
	_ghosts = _ghosts.filter(func(g): return is_instance_valid(g))
	return _ghosts.size()


## The text of the inline error under the name ("" when none is shown).
func name_error() -> String:
	return _name_err.text if _name_err.visible else ""


## Opens the Card Details for card `id` (with Add To Deck); the working deck changes only through it.
## `from_widget` is the card that was right-clicked; the zoom starts from it (M7).
func inspect_card(id: int, from_widget: Control = null) -> CardInspector:
	if not CardDB.has(id):
		return null
	var w: Control = from_widget if from_widget != null else browser.cell_widget(id)
	var src := CardInspector.source_rect(w) if not (w is DeckRow) else Rect2()
	return CardInspector.open(self, MatchView.summary_view(_summary(id)), Callable(), src, {
		"owned": true,
		"add": func(cid: int) -> bool: return _add_from_details(cid),
		"can_add": func(cid: int) -> bool: return add_block_reason(cid) == "",
		"count": func(cid: int) -> int: return int(counts.get(cid, 0)),
		"deck_name": deck_name_edit.text.strip_edges(),
	})


func _add_from_details(id: int) -> bool:
	_show(id)
	return ui_add()


## Shows card `id` as the one + / - / Enter act on, and selects it in the grid.
func show_preview(id: int) -> void:
	_select(id)


## The pointer is over card `id` (grid card or deck row): + / - act on it. Nothing happens when the
## pointer leaves. Does not touch the grid selection.
func hover_card(id: int) -> void:
	_hover_want = id
	_show(id)


## Add (Enter / +, a grid click, Add To Deck) the shown card: one copy with sound and the fly to its
## row (F24), flying from `from` (default: the card's grid cell). Unavailable (deck full) gives the deny
## sound and a small shake instead.
func ui_add(from: Rect2 = Rect2()) -> bool:
	if _preview_id < 0:
		return false
	if CardBrowser.is_transform_only(_preview_id):
		# View and inspect only: the deny sound and a shake of its cell, no words (show, don't tell).
		Sfx.play("deny")
		_shake(browser.cell(_preview_id))
		return false
	if add_block_reason(_preview_id) != "":
		Sfx.play("deny")
		_shake(browser.cell(_preview_id))
		_say(add_block_reason(_preview_id))
		return false
	if from.size == Vector2.ZERO:
		var w := browser.cell_widget(_preview_id)
		if w != null and w.is_visible_in_tree():
			from = CardInspector.source_rect(w)
	var id := _preview_id
	add_card(id)
	Sfx.play("deck_add", 0.0, 0.04)
	_pop(_cell_tag(id))
	_queue_fly(id, from)
	return true


## Remove (- or a deck-row click) one copy of the shown card, with sound.
func ui_remove() -> bool:
	if _preview_id < 0 or int(counts.get(_preview_id, 0)) <= 0:
		Sfx.play("deny")
		return false
	var id := _preview_id
	remove_card(id)
	Sfx.play("deck_remove", 0.0, 0.04)
	_pop(_cell_tag(id))
	if _deck_rows.has(id):
		_pop(_deck_rows[id])
	return true


# ------------------------------------------------------------ construction

func _build() -> void:
	header = CollectionUi.frame(self, CollectionUi.TAB_DECKS, "Decks")
	header.back_pressed.connect(_on_back)
	header.tab_selected.connect(func(i: int):
		if i == CollectionUi.TAB_COLLECTION:
			header.select_tab(CollectionUi.TAB_DECKS)   # until the question is answered
			_guard_unsaved(func():
				if _leaving:
					return
				_leaving = true
				collection_requested.emit()))
	var body := MarginContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The grid's cells overhang its cards by CardBrowser.CELL_PAD: the cards sit at the design's x 48.
	body.add_theme_constant_override("margin_left", int(CollectionUi.LEFT) - CardBrowser.CELL_PAD)
	body.add_theme_constant_override("margin_right", int(CollectionUi.LEFT))
	body.add_theme_constant_override("margin_top", int(CollectionUi.TOP))
	body.add_theme_constant_override("margin_bottom", int(1000.0 - CollectionUi.PANEL_BOTTOM))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)
	_build_catalogue(row)
	_build_deck(row)

	# Status toast: floats over the bottom edge so a message never pushes anything around.
	_status_panel = PanelContainer.new()
	_status_panel.name = "Toast"
	var ssb := CollectionUi.box_style(false, Color(0.063, 0.051, 0.043, 0.97))
	ssb.content_margin_left = 22
	ssb.content_margin_right = 22
	ssb.content_margin_top = 10
	ssb.content_margin_bottom = 10
	ssb.shadow_color = Color(0, 0, 0, 0.6)
	ssb.shadow_size = 14
	ssb.shadow_offset = Vector2(0, 6)
	_status_panel.add_theme_stylebox_override("panel", ssb)
	_status_panel.visible = false
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.anchor_left = 0.5
	_status_panel.anchor_right = 0.5
	_status_panel.anchor_top = 1.0
	_status_panel.anchor_bottom = 1.0
	_status_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status_panel.offset_bottom = -TOAST_GAP
	_status_panel.offset_top = -TOAST_GAP
	_status_panel.z_index = 4
	_status = Gilt.body("", 15, Gilt.PARCH)
	_status_panel.add_child(_status)
	add_child(_status_panel)

	# Ghost cards fly on this layer, and the hovered row's card floats here; it never takes input.
	_fx_layer = Control.new()
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.z_index = 5
	add_child(_fx_layer)
	_row_preview = CardWidget.new()
	_row_preview.name = "RowPreview"
	_row_preview.auto_hover = false
	_row_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row_preview.visible = false
	_fx_layer.add_child(_row_preview)


func _build_catalogue(row: HBoxContainer) -> void:
	browser = CardBrowser.new(false, CardBrowser.FOOT_H)
	browser.name = "Browser"
	# 2026-12-03 batch 2 (owner FB-5): the transformation-only forms are listed while Transformed is
	# ticked (the default), marked, view and inspect only: never added.
	browser.include_transform_only = true
	browser.pips_mode = "deck"
	browser.paged_rows = 2
	browser.select_glow = 0.4
	browser.size_flags_horizontal = Control.SIZE_FILL
	browser.custom_minimum_size.x = CardBrowser.CELL_W * 4
	browser.card_selected.connect(func(id): _select(id, false))
	browser.card_inspected.connect(func(id): inspect_card(id))
	browser.card_activated.connect(func(_id): ui_add())
	browser.click_sound = false
	browser.card_clicked.connect(_on_catalogue_clicked)
	browser.card_hovered.connect(_on_hover)
	row.add_child(browser)
	browser.build()
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)


func _build_deck(row: HBoxContainer) -> void:
	_panel = GiltPanel.new(Vector4(28, 26, 28, 24))
	_panel.name = "DeckPanel"
	_panel.custom_minimum_size.x = PANEL_W
	row.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	# Head: DECK, the name (pencil) and the card count.
	var head := HBoxContainer.new()
	head.name = "DeckHead"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var hl := VBoxContainer.new()
	hl.add_theme_constant_override("separation", 4)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(hl)
	hl.add_child(Gilt.eyebrow("DECK", 13, Gilt.GOLD, 4.0))
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl.add_child(nr)
	deck_name_edit = NameEdit.new()
	deck_name_edit.name = "DeckName"
	deck_name_edit.placeholder_text = "Unnamed deck"
	deck_name_edit.max_length = 40
	deck_name_edit.text_changed.connect(func(_t):
		dirty = true
		_clear_name_error()
		(deck_name_edit as NameEdit).fit()
		_update_actions())
	deck_name_edit.text_submitted.connect(func(_t):
		deck_name_edit.release_focus()
		_on_save_pressed())
	nr.add_child(deck_name_edit)
	_pencil = GiltRoundButton.new("pencil", 30.0, 14.0)
	_pencil.name = "RenamePencil"
	_pencil.icon_color = Gilt.GOLD
	_pencil.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pencil.pressed.connect(func():
		deck_name_edit.grab_focus()
		deck_name_edit.select_all())
	nr.add_child(_pencil)
	_name_err = Gilt.eyebrow("", 13, Color("f08a7a"), 0.5)
	_name_err.name = "NameError"
	_name_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_err.visible = false
	hl.add_child(_name_err)
	var cnt := HBoxContainer.new()
	cnt.add_theme_constant_override("separation", 6)
	cnt.size_flags_vertical = Control.SIZE_SHRINK_END
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(cnt)
	_count_label = Gilt.heading("0", 26, Gilt.GOLD_L, 2.0, false, 700)
	_count_label.name = "Count"
	cnt.add_child(_count_label)
	var cards_l := Gilt.eyebrow("cards", 16, Gilt.MUTED, 1.0)
	cards_l.size_flags_vertical = Control.SIZE_SHRINK_END
	cnt.add_child(cards_l)
	# AP CURVE and TYPES.
	var stats := HBoxContainer.new()
	stats.name = "DeckStats"
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stats)
	var cl := VBoxContainer.new()
	cl.add_theme_constant_override("separation", 8)
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(cl)
	cl.add_child(Gilt.eyebrow("AP CURVE", 12, Gilt.DIM, 3.0))
	_curve = ApCurve.new()
	cl.add_child(_curve)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(sp)
	var tl := VBoxContainer.new()
	tl.add_theme_constant_override("separation", 8)
	tl.size_flags_vertical = Control.SIZE_SHRINK_END
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(tl)
	var tcap := Gilt.eyebrow("TYPES", 12, Gilt.DIM, 3.0)
	tcap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tl.add_child(tcap)
	_types = TypeCounts.new()
	_types.size_flags_horizontal = Control.SIZE_SHRINK_END
	tl.add_child(_types)
	v.add_child(GiltRule.new(true, true))
	# The rows: the Main Deck, then the Extra Deck, each under its count.
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stack)
	_deck_scroll = SmoothScroll.new()
	_deck_scroll.name = "DeckScroll"
	_deck_scroll.theme = CollectionUi.scroll_theme()
	_deck_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_deck_scroll)
	_deck_box = VBoxContainer.new()
	_deck_box.name = "DeckList"
	_deck_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_box.add_theme_constant_override("separation", 18)
	_deck_scroll.add_child(_deck_box)
	for key in ["main", "extra"]:
		var box := VBoxContainer.new()
		box.name = "MainDeck" if key == "main" else "ExtraDeck"
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_deck_box.add_child(box)
		var sec := GiltSection.new("Main deck" if key == "main" else "Extra deck", 12)
		var val := Gilt.heading("0", 13, Gilt.GOLD_L if key == "main" else Color("9fb0ff"), 1.0, false, 700)
		val.name = "Value"
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sec.add_child(val)
		box.add_child(sec)
		var list := VBoxContainer.new()
		list.name = "Rows"
		list.add_theme_constant_override("separation", ROW_GAP)
		list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(list)
		_sections[key] = {"box": box, "list": list, "value": val}
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(cc)
	_empty_note = CollectionUi.empty_state("layers", "The deck is empty")
	cc.add_child(_empty_note)
	# Save Deck.
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot)
	_save_btn = GiltButton.new("Save deck", "primary")
	_save_btn.name = "SaveDeck"
	_save_btn.custom_minimum_size.x = 290
	_save_btn.height = 57.0
	_save_btn.pressed.connect(_on_save_pressed)
	foot.add_child(_save_btn)


# ------------------------------------------------------------ refresh

func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


func _recount() -> void:
	var sc := DeckStore.split_counts(counts_to_cards(counts))
	_main_n = sc["main"]
	_extra_n = sc["extra"]


## After the whole deck was replaced (new / load / copy).
func _after_replace() -> void:
	_recount()
	_refresh_deck()
	for id in browser._cells:
		_update_cell(id)


func _select(id: int, sync_browser: bool = true) -> void:
	if not CardDB.has(id):
		return
	if sync_browser and browser.selected_id != id:
		browser.select(id, false)
	_hover_want = id
	_show(id)


## Makes card `id` the shown card (+ / - / Enter) and marks its deck row.
func _show(id: int) -> void:
	if not CardDB.has(id):
		return
	_preview_id = id
	_mark_deck_selection()


## Pointer entered a grid card: it becomes the shown card once the pointer has rested a moment.
func _on_hover(id: int) -> void:
	_hover_want = id
	if not is_inside_tree():
		hover_card(id)
		return
	await get_tree().create_timer(0.05).timeout
	if _hover_want == id and is_inside_tree():
		_show(id)


func _mark_deck_selection() -> void:
	for rid in _deck_rows:
		(_deck_rows[rid] as DeckRow).set_selected(int(rid) == _preview_id)


func _update_cell(id: int) -> void:
	var p := _cell_tag(id)
	if p == null:
		return
	p.set_in_deck(int(counts.get(id, 0)), PlayerProfile.owned_count(id))


## One deck row (built once per card id).
func _make_row(id: int) -> DeckRow:
	var r := DeckRow.new(MatchView.summary_view(_summary(id)))
	r.mouse_entered.connect(func():
		_on_hover(id)
		_show_row_preview(r))
	r.mouse_exited.connect(func(): _hide_row_preview(r))
	r.pressed.connect(func(_r): _on_row_clicked(id))
	r.right_pressed.connect(func(rw): inspect_card(id, rw))
	_deck_rows[id] = r
	return r


## A deck-row click: selects the card and removes one copy (the remove sound replaces the select).
func _on_row_clicked(id: int) -> void:
	_select(id)
	browser.reveal(id)
	ui_remove()
	if not counts.has(id):
		_row_preview.visible = false


## Grid click: the browser has already selected it; add one copy flying from the clicked card.
func _on_catalogue_clicked(id: int) -> void:
	var w := browser.cell_widget(id)
	ui_add(w.get_global_rect() if w != null and w.is_inside_tree() else Rect2())


## The hovered deck row's card floats beside the panel, level with the row.
func _show_row_preview(r: DeckRow) -> void:
	if not r.is_inside_tree():
		return
	_row_preview.setup(r.view, "big")
	GameUi.resize_card(_row_preview, ROW_PREVIEW)
	var rr := r.get_global_rect()
	var pr := _panel.get_global_rect()
	var origin := _fx_layer.get_global_rect().position
	var y := clampf(rr.get_center().y - ROW_PREVIEW.y / 2.0, pr.position.y, pr.end.y - ROW_PREVIEW.y)
	_row_preview.position = Vector2(pr.position.x - ROW_PREVIEW.x - 18.0, y) - origin
	_row_preview.visible = true
	_row_preview.set_meta("row", r.card_id)


func _hide_row_preview(r: DeckRow) -> void:
	if _row_preview.has_meta("row") and int(_row_preview.get_meta("row")) == r.card_id:
		_row_preview.visible = false


## Syncs the persistent Main / Extra sections with `counts`: rows are reused and only reordered
## (canonical catalogue order, F17), so hover and scroll survive every edit.
func _refresh_deck() -> void:
	for id in _deck_rows.keys():
		if not counts.has(id):
			var gone: Control = _deck_rows[id]
			_deck_rows.erase(id)
			if gone.get_parent() != null:
				gone.get_parent().remove_child(gone)
			gone.queue_free()
	var groups := {"main": [], "extra": []}
	var totals := {"main": 0, "extra": 0}
	for id in counts.keys():
		var key := "extra" if DeckStore.is_extra(int(id)) else "main"
		groups[key].append(int(id))
		totals[key] += int(counts[id])
	for key in ["main", "extra"]:
		var sec: Dictionary = _sections[key]
		var list: VBoxContainer = sec["list"]
		var ids := catalogue_sorted(groups[key], _cat_index)
		for i in ids.size():
			var id: int = ids[i]
			var r: DeckRow = _deck_rows[id] if _deck_rows.has(id) else _make_row(id)
			if r.get_parent() != list:
				if r.get_parent() != null:
					r.get_parent().remove_child(r)
				list.add_child(r)
			if r.get_index() != i:
				list.move_child(r, i)
			r.set_count(int(counts[id]))
		(sec["value"] as Label).text = str(totals[key])
		(sec["box"] as Control).visible = not ids.is_empty()
	var total: int = totals["main"] + totals["extra"]
	_count_label.text = str(total)
	var cards := counts_to_cards(counts)
	_curve.set_values(DeckFacts.curve(cards))
	_types.set_values(DeckFacts.type_counts(cards))
	_empty_note.visible = total == 0
	_deck_scroll.visible = total > 0
	_mark_deck_selection()
	_update_actions()


## Save Deck reads as available only while there is something to save.
func _update_actions() -> void:
	if _save_btn == null:
		return
	_save_btn.disabled = not dirty and has_saved_deck_loaded()


# ------------------------------------------------------------ edit feedback (F24)

## Scale pop on `c` (a pips line or a row). Static under reduced motion.
func _pop(c: Control, _flash: Color = Color.WHITE) -> void:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree() or UIStyle.reduce_motion:
		return
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	c.scale = Vector2(1.06, 1.06)
	tw.tween_property(c, "scale", Vector2.ONE, UIStyle.dur(0.24)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake(c: Control) -> void:
	if c == null or UIStyle.reduce_motion or not c.is_inside_tree():
		return
	var x0 := c.position.x
	var tw := c.create_tween()
	for dx in [-5.0, 5.0, -3.0, 3.0, 0.0]:
		tw.tween_property(c, "position:x", x0 + dx, 0.035)
	tw.finished.connect(func(): if is_instance_valid(c) and c.get_parent() is Container: (c.get_parent() as Container).queue_sort())


## Waits one frame (the new / moved row gets its layout), then flies a ghost from `from` to it.
func _queue_fly(id: int, from: Rect2) -> void:
	if UIStyle.reduce_motion or from.size == Vector2.ZERO or not is_inside_tree():
		_reveal_row(id)
		return
	get_tree().process_frame.connect(_fly_to_row.bind(id, from), CONNECT_ONE_SHOT)


func _fly_to_row(id: int, from: Rect2) -> void:
	if not is_inside_tree() or not _deck_rows.has(id):
		return
	_reveal_row(id)
	var r: Control = _deck_rows[id]
	var to := r.get_global_rect()
	var clip := _deck_scroll.get_global_rect()
	to.position.y = clampf(to.position.y, clip.position.y, clip.end.y - to.size.y)
	_fly(id, from, to)


## Scrolls the deck list so row `id` is in view.
func _reveal_row(id: int) -> void:
	if not _deck_rows.has(id) or not _deck_scroll.is_inside_tree():
		return
	var r: Control = _deck_rows[id]
	var top := r.get_global_rect().position.y - _deck_box.get_global_rect().position.y
	var bottom := top + r.size.y
	var cur := float(_deck_scroll.scroll_vertical)
	var view_h := _deck_scroll.size.y
	if top < cur:
		_deck_scroll.scroll_to(top)
	elif bottom > cur + view_h:
		_deck_scroll.scroll_to(bottom - view_h)


## A non-interactive card flying from `from` into the row rect `to` (global rects), shrinking and fading.
func _fly(id: int, from: Rect2, to: Rect2) -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	ghost_count()
	while _ghosts.size() >= MAX_GHOSTS:
		var old: Control = _ghosts.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var g := CardWidget.new().setup(MatchView.summary_view(_summary(id)), "mini")
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.auto_hover = false
	GameUi.resize_card(g, from.size)
	_fx_layer.add_child(g)
	_ghosts.append(g)
	var origin := _fx_layer.get_global_rect().position
	g.pivot_offset = Vector2.ZERO
	g.position = from.position - origin
	var k := to.size.y / maxf(1.0, from.size.y)
	var end := Vector2(to.position.x + 4.0, to.position.y) - origin
	var t := UIStyle.dur(FLY_TIME)
	var tw := g.create_tween()
	tw.set_parallel(true)
	tw.tween_property(g, "position", end, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "scale", Vector2(k, k), t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "modulate:a", 0.0, t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.finished.connect(func():
		if _deck_rows.has(id):
			(_deck_rows[id] as DeckRow).flash()
		g.queue_free())


# ------------------------------------------------------------ actions

## Reports `text`. Problems with the name (save, rename) show inline under the name; everything else
## goes to the toast at the bottom, which fades after a few seconds.
func _say(text: String, bad: bool = false) -> void:
	if bad:
		_show_name_error(text)
		return
	_status.text = text
	_status_panel.visible = true
	_status_panel.modulate.a = 1.0
	if _status_tw != null and _status_tw.is_valid():
		_status_tw.kill()
	if not UIStyle.reduce_motion and is_inside_tree():
		_status_tw = create_tween()
		_status_tw.tween_interval(4.0)
		_status_tw.tween_property(_status_panel, "modulate:a", 0.0, 0.6)


func _show_name_error(text: String) -> void:
	_name_err.text = text
	_name_err.visible = true
	(deck_name_edit as NameEdit).err = true
	deck_name_edit.queue_redraw()


func _clear_name_error() -> void:
	if _name_err == null or not _name_err.visible:
		return
	_name_err.visible = false
	_name_err.text = ""
	(deck_name_edit as NameEdit).err = false
	deck_name_edit.queue_redraw()


## Save Deck / Enter in the name: a renamed saved deck is renamed (with its cards); a name another saved
## deck has asks before replacing it; otherwise it saves.
func _on_save_pressed() -> void:
	var n := deck_name_edit.text.strip_edges()
	if has_saved_deck_loaded() and n != "" and n != _loaded_name and not _saved_exists(n):
		if rename_loaded():
			return
	if n != "" and n != _loaded_name and _saved_exists(n):
		_confirm("Replace deck", "A saved deck named \"%s\" already exists. Replace it?" % n, "Replace", func(): save())
	else:
		save()


## Runs `proceed` immediately, or after confirmation if there are unsaved edits.
func _guard_unsaved(proceed: Callable) -> void:
	if dirty and not counts.is_empty():
		_confirm("Unsaved changes", "You have unsaved changes to this deck. Discard them?", "Discard", proceed)
	else:
		proceed.call()


## Back crumb and Esc (F21): one flow, including the unsaved-changes question; emits `closed` at most once.
func _on_back() -> void:
	if _leaving:
		return
	Sfx.play("back")
	_guard_unsaved(func():
		if _leaving:
			return
		_leaving = true
		closed.emit())


## Esc: open details close themselves first (they handle the key); an open question is cancelled;
## otherwise Esc is Back. + / - / Enter edit the shown card.
func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or not is_visible_in_tree():
		return
	if ke.keycode == KEY_ESCAPE:
		if ke.echo or CardInspector.open_count() > 0:
			return
		get_viewport().set_input_as_handled()
		if _overlay != null and is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion():
			_overlay.close()
			return
		if deck_name_edit.has_focus():
			deck_name_edit.release_focus()
			return
		_on_back()


func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or CardInspector.open_count() > 0 or _modal_open():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	match ke.keycode:
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			ui_add()
		KEY_MINUS, KEY_KP_SUBTRACT:
			ui_remove()
		_:
			return
	get_viewport().set_input_as_handled()


func _modal_open() -> bool:
	return _overlay != null and is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion()


## Asks `text` in the shared ConfirmDialog; `on_yes` runs when `yes_text` is pressed. Every question
## asked here (replace, discard) loses work if confirmed, so the confirm is the danger family.
func _confirm(title: String, text: String, yes_text: String, on_yes: Callable) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = ConfirmDialog.open(self, title, text, yes_text, on_yes, "Cancel", "Deck builder", "danger")


# ------------------------------------------------------------ pieces

## The deck's name as an inline field: Cinzel on the panel with no box until it is edited (focused: the
## ink well and a gold line; an error: an ember line).
class NameEdit extends LineEdit:
	## The widest the field grows (it fits its text up to this, the pencil right after it).
	const MAX_W := 372.0
	var err := false

	func _init() -> void:
		custom_minimum_size = Vector2(120, 36)
		text_changed.connect(func(_t): fit())
		var idle := StyleBoxEmpty.new()
		idle.content_margin_left = 0
		idle.content_margin_right = 4
		add_theme_stylebox_override("normal", idle)
		add_theme_stylebox_override("read_only", idle)
		var f := CollectionUi.box_style(true, Color(0.043, 0.035, 0.031, 0.7))
		f.content_margin_left = 8
		add_theme_stylebox_override("focus", f)
		add_theme_font_override("font", Gilt.heading_font(2.0))
		add_theme_font_size_override("font_size", 22)
		add_theme_color_override("font_color", Gilt.IVORY)
		add_theme_color_override("font_placeholder_color", Gilt.DIM)
		add_theme_color_override("caret_color", Gilt.GOLD_L)
		add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
		caret_blink = true

	## Fits the field to its text (or the placeholder), between 120 px and MAX_W.
	func fit() -> void:
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var t := text if text != "" else placeholder_text
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0
		custom_minimum_size.x = clampf(w, 120.0, MAX_W)

	func _draw() -> void:
		if err:
			draw_line(Vector2(0, size.y - 1.0), Vector2(size.x, size.y - 1.0), Color(Gilt.BAD, 0.8), 1.0)


## One deck row (deck-builder.png "Row"): 40 px, the card's art across it fading in from the right, the
## cost gem, the name, the Type icon and ×N; a category tint at the right for the non-unit kinds. Hover
## brightens the line; the shown card's row has a gold line. Emits `pressed(row)` (remove a copy) and
## `right_pressed(row)` (details), like a CardWidget.
class DeckRow extends Control:
	signal pressed(row: DeckRow)
	signal right_pressed(row: DeckRow)

	var view: Dictionary = {}
	var card_id := -1
	var count := 1
	var selected := false
	var _art: Texture2D
	var _hover := false
	var _flash := 0.0

	func _init(v: Dictionary) -> void:
		view = v
		card_id = int(v.get("id", -1))
		name = "Row%d" % card_id
		custom_minimum_size = Vector2(0, ROW_H)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_art = CardArt.texture_for(v)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func set_count(n: int) -> void:
		if n != count:
			count = n
			queue_redraw()

	func set_selected(on: bool) -> void:
		if on != selected:
			selected = on
			queue_redraw()

	## A short warm flash when a copy lands (F24).
	func flash() -> void:
		if UIStyle.reduce_motion or not is_inside_tree():
			return
		var tw := create_tween()
		tw.tween_method(func(k: float): _flash = k; queue_redraw(), 1.0, 0.0, UIStyle.dur(0.4))

	## "×3" as drawn.
	func count_text() -> String:
		return "×%d" % count

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit(self)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			right_pressed.emit(self)
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var base := Color("0f0c0b")
		draw_rect(r, base)
		if _art != null:
			var ar := Rect2(size.x * 0.35, 0, size.x * 0.65, size.y)
			GiltDraw.tex_cover(self, _art, ar, Color(1, 1, 1, 0.85), Vector2(0.5, 0.32))
		var c0 := base
		var c1 := Color(base, 0.7)
		var c2 := Color(base, 0.2)
		var x35 := size.x * 0.35
		var x75 := size.x * 0.75
		draw_rect(Rect2(0, 0, x35 + 1.0, size.y), c0)
		draw_polygon(PackedVector2Array([Vector2(x35, 0), Vector2(x75, 0), Vector2(x75, size.y), Vector2(x35, size.y)]),
			PackedColorArray([c0, c1, c1, c0]))
		draw_polygon(PackedVector2Array([Vector2(x75, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(x75, size.y)]),
			PackedColorArray([c1, c2, c2, c1]))
		var cat := String(view.get("category", ""))
		if not (cat in ["unit", "basic_unit"]):
			var tc := Gilt.category_color(cat)
			draw_polygon(PackedVector2Array([Vector2(size.x * 0.6, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x * 0.6, size.y)]),
				PackedColorArray([Color(tc, 0.0), Color(tc, 0.16), Color(tc, 0.16), Color(tc, 0.0)]))
		if _flash > 0.0:
			draw_rect(r, Color(Gilt.GOLD_HI, 0.18 * _flash))
		CollectionUi.draw_cost_gem(self, Rect2(6, (size.y - 30.0) / 2.0, 26, 30), view)
		var hf := Gilt.heading_font(0.5)
		var y := (size.y - (hf.get_ascent(14) + hf.get_descent(14))) / 2.0 + hf.get_ascent(14)
		var off := CardDB.is_disabled(card_id)
		var cnt := count_text()
		var bf := Gilt.heading_font(0.0, 700)
		var cw := bf.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var right := size.x - 12.0 - cw
		GiltDraw.text(self, bf, Vector2(right, y), cnt, 14, Gilt.GOLD, 0.6)
		var t := String(view.get("type", "")) if view.get("type") != null else ""
		var tex := Gilt.type_icon(t) if t != "" else null
		var name_w := right - 42.0 - 10.0
		if tex != null:
			GiltDraw.tex_fit(self, tex, Rect2(right - 26.0, (size.y - 16.0) / 2.0, 16, 16))
			name_w -= 26.0
		if off:
			var ic := Gilt.icon("ban")
			if ic != null:
				draw_texture_rect(ic, Rect2(right - (52.0 if tex != null else 26.0), (size.y - 15.0) / 2.0, 15, 15), false, Color(Gilt.BAD, 0.9))
			name_w -= 26.0
		GiltDraw.text(self, hf, Vector2(42, y), String(view.get("name", "")), 14, Gilt.MUTED if off else Gilt.IVORY, 0.85,
			HORIZONTAL_ALIGNMENT_LEFT, name_w)
		var edge := Color(0.788, 0.631, 0.369, 0.25)
		if selected:
			edge = Color(Gilt.GOLD_HI, 0.85)
		elif _hover:
			edge = Color(Gilt.GOLD_HI, 0.6)
		GiltDraw.box(self, r, Color.TRANSPARENT, edge, 3.0)


## The AP CURVE (deck-builder.png): five bars for costs 0, 1, 2, 3, 4+, the count above each and the cost
## under it; the tallest bar in the gold gradient, the others in dark bronze.
class ApCurve extends Control:
	const BAR_W := 34.0
	const BAR_GAP := 10.0
	const MAX_H := 56.0
	var values: Array = [0, 0, 0, 0, 0]

	func _init() -> void:
		custom_minimum_size = Vector2(5 * BAR_W + 4 * BAR_GAP, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(v: Array) -> void:
		values = v.duplicate()
		queue_redraw()

	func _draw() -> void:
		var top := 0
		for v in values:
			top = maxi(top, int(v))
		var hf := Gilt.heading_font(0.0)
		var lf := Gilt.label_font(0.5)
		var base_y := size.y - 18.0
		for i in values.size():
			var n := int(values[i])
			var h := 0.0 if top <= 0 else maxf(4.0 if n > 0 else 0.0, MAX_H * float(n) / float(top))
			var x := i * (BAR_W + BAR_GAP)
			var hi := n == top and n > 0
			if h > 0.0:
				var br := Rect2(x, base_y - h, BAR_W, h)
				var cols: Array = Gilt.GOLD_GRAD if hi else [Color("8a6e3e"), Color("6a5530"), Color("4a3a24")]
				draw_polygon(PackedVector2Array([br.position, Vector2(br.end.x, br.position.y), br.end, Vector2(br.position.x, br.end.y)]),
					PackedColorArray([cols[0], cols[0], cols[2], cols[2]]))
				GiltDraw.box(self, br, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.25), 1.0)
			else:
				GiltDraw.hline(self, Vector2(x, base_y - 0.5), Vector2(x + BAR_W, base_y - 0.5), Color(Gilt.GOLD_D, 0.5), Color(Gilt.GOLD_D, 0.5))
			var s := str(n)
			var sw := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(hf, Vector2(x + (BAR_W - sw) / 2.0, base_y - h - 5.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.GOLD_L if hi else Gilt.MUTED)
			var lab := "4+" if i == 4 else str(i)
			var lw := lf.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(lf, Vector2(x + (BAR_W - lw) / 2.0, size.y - 2.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.DIM)


## The TYPES of the deck (deck-builder.png): each Type's ring and icon with its copies under it, most
## common first.
class TypeCounts extends Control:
	const RING := 36.0
	const GAP := 14.0
	## Five or more Types draw a little tighter (seven fit beside the curve).
	const RING_TIGHT := 32.0
	const GAP_TIGHT := 7.0
	var values: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, RING + 22.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ring() -> float:
		return RING if values.size() <= 4 else RING_TIGHT

	func _gap() -> float:
		return GAP if values.size() <= 4 else GAP_TIGHT

	func set_values(v: Array) -> void:
		values = v.duplicate()
		custom_minimum_size.x = maxf(0.0, values.size() * _ring() + (values.size() - 1) * _gap())
		update_minimum_size()
		queue_redraw()

	func _draw() -> void:
		var hf := Gilt.heading_font(2.0)
		var ring := _ring()
		for i in values.size():
			var x := i * (ring + _gap())
			var r := Rect2(x, RING - ring, ring, ring)
			GiltDraw.tex(self, Gilt.part("type_ring"), r)
			var it := Gilt.type_icon(String(values[i][0]))
			var isz := ring * 0.56
			GiltDraw.tex_fit(self, it, Rect2(r.get_center() - Vector2(isz, isz) / 2.0, Vector2(isz, isz)))
			var s := str(values[i][1])
			var sw := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(hf, Vector2(x + (ring - sw) / 2.0 + 1.0, RING + 17.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Gilt.PARCH)
