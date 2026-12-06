class_name DeckListScreen
extends Control
## The Decks page (Gilt redesign, owner 5 Dec 2026, deck-list.png; owner answer 6: Decks = this page,
## clicking a deck opens the deck builder; owner feedback 6 Dec 2026, D2 / D11 / D12). The top bar with the
## COLLECTION · DECKS tabs; "MY DECKS · N" / "STRUCTURE · 12" segments, a deck search and Sort; a grid of
## compact deck tiles, four to a row (the showcase card's art, the name, Main and Extra counts, the record
## from the player's statistics when there is one, a warning for a deck that cannot be played) led by the
## dashed New Deck tile; on the right the Selected Deck panel (rename pencil, the editable description,
## three fanned cards, Main / Extra / Record, the deck composition (DeckStats), Edit Deck, Copy, Delete).
##
## Click a tile to select it; click it again, double-click it, press Enter or Edit Deck to open it in the
## deck builder. A structure deck is read only: Copy opens a copy in the builder. Every deck operation of
## the old builder lives here or in the builder: new, open, rename, copy, delete.
## Emits `closed` (Back), `collection_requested` (COLLECTION tab) and `open_requested` (the builder).

## Back crumb.
signal closed
## The COLLECTION tab.
signal collection_requested
## Open the deck builder: `kind` "saved" (edit saved deck `deck_name`), "copy" (an unsaved copy of
## `cards` named `deck_name`) or "new" (an empty deck).
signal open_requested(deck_name: String, cards: Array, kind: String)

const PANEL_W := 372
## Deck tiles (D11: smaller, four to a row, more than four rows in view) and the gap between them.
const TILE := Vector2(262, 150)
const TILE_GAP := 20
## Tiles per grid row (the arrow keys move a row up or down by this).
const COLS := 4
## Height of a tile's art band.
const COVER_H := 88.0
const SORTS := ["Last played", "Name", "Cards"]

var header: GiltTopBar
## "mine" or "structure".
var tab := "mine"
var seg_mine: GiltButton
var seg_structure: GiltButton
var search: GiltSearch
var sort_select: GiltSelect
var grid: HFlowContainer
var panel: DeckPanel
## The selected deck: {name, cards, structure: bool, theme} ({} when none).
var selected: Dictionary = {}

var _starters: Array = []
var _stats: Dictionary = {}
var _tiles: Array = []
var _new_tile: Control
var _empty: Control
var _overlay: ConfirmDialog
var _leaving := false


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_starters = Series.load_starters()
	_stats = DeckFacts.by_deck()
	header = CollectionUi.frame(self, CollectionUi.TAB_DECKS)
	header.back_pressed.connect(_on_back)
	header.tab_selected.connect(func(i: int):
		if i == CollectionUi.TAB_COLLECTION:
			_go(func(): collection_requested.emit()))
	var body := MarginContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("margin_left", int(CollectionUi.LEFT))
	body.add_theme_constant_override("margin_right", int(CollectionUi.LEFT))
	body.add_theme_constant_override("margin_top", int(CollectionUi.TOP))
	body.add_theme_constant_override("margin_bottom", int(1000.0 - CollectionUi.PANEL_BOTTOM))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)
	var left := VBoxContainer.new()
	left.name = "Left"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 28)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	_build_filters(left)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(stack)
	var area := ScrollArea.new()
	area.name = "DeckArea"
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.scroll.theme = CollectionUi.scroll_theme()
	stack.add_child(area)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 12)
	area.set_content(pad)
	grid = HFlowContainer.new()
	grid.name = "DeckGrid"
	grid.add_theme_constant_override("h_separation", TILE_GAP)
	grid.add_theme_constant_override("v_separation", TILE_GAP)
	pad.add_child(grid)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(cc)
	_empty = CollectionUi.empty_state("search", "No decks match", "Clear search", func(): set_query(""))
	_empty.visible = false
	cc.add_child(_empty)
	panel = DeckPanel.new()
	panel.custom_minimum_size.x = PANEL_W
	panel.edit_pressed.connect(open_selected)
	panel.copy_pressed.connect(copy_selected)
	panel.delete_pressed.connect(func(): ask_delete())
	panel.new_pressed.connect(func(): _open("", [], "new"))
	panel.rename_submitted.connect(func(n: String): rename_selected(n))
	panel.description_committed.connect(func(n: String, t: String): set_description(n, t))
	row.add_child(panel)
	refresh()


func _build_filters(left: VBoxContainer) -> void:
	var f := HBoxContainer.new()
	f.name = "Filters"
	f.add_theme_constant_override("separation", 12)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(f)
	seg_mine = GiltButton.segment("My decks", true)
	seg_mine.name = "MyDecks"
	seg_mine.pressed.connect(func(): set_tab("mine"))
	f.add_child(seg_mine)
	seg_structure = GiltButton.segment("Structure", false)
	seg_structure.name = "Structure"
	seg_structure.pressed.connect(func(): set_tab("structure"))
	seg_structure.visible = not _starters.is_empty()
	f.add_child(seg_structure)
	search = GiltSearch.new("Search decks…", 220.0)
	search.name = "Search"
	search.text_changed.connect(func(_t): refresh())
	f.add_child(search)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(sp)
	var cap := Gilt.eyebrow("Sort", 14, Gilt.DIM, 1.0)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.add_child(cap)
	sort_select = GiltSelect.new(170.0)
	sort_select.name = "Sort"
	for s in SORTS:
		sort_select.add_item(s)
	sort_select.item_selected.connect(func(_i): refresh())
	f.add_child(sort_select)


# ------------------------------------------------------------------ data

## The player's saved decks as {name, cards, description, structure: false, theme: ""}.
func my_decks() -> Array:
	return DeckStore.list().map(func(d): return {"name": String(d["name"]), "cards": d["cards"],
		"description": String(d.get("description", "")), "structure": false, "theme": ""})


## The structure decks as {name, cards, description (the theme, read only), structure: true, theme, index}.
func structure_decks() -> Array:
	var out: Array = []
	for i in _starters.size():
		var s: Dictionary = _starters[i]
		out.append({"name": String(s["name"]), "cards": s["main"] + s["extra"], "structure": true,
			"theme": String(s.get("theme", "")), "description": String(s.get("theme", "")), "index": i})
	return out


## The decks the current tab, search and sort show, in order.
func shown_decks() -> Array:
	var list: Array = my_decks() if tab == "mine" else structure_decks()
	var q := search.text.strip_edges().to_lower() if search != null else ""
	if q != "":
		list = list.filter(func(d): return String(d["name"]).to_lower().contains(q) or String(d["theme"]).to_lower().contains(q))
	var mode := sort_select.get_item_text(sort_select.selected) if sort_select != null and sort_select.selected >= 0 else SORTS[0]
	match mode:
		"Name":
			list.sort_custom(func(a, b): return String(a["name"]).to_lower() < String(b["name"]).to_lower())
		"Cards":
			list.sort_custom(func(a, b): return (a["cards"] as Array).size() > (b["cards"] as Array).size())
		_:
			list.sort_custom(func(a, b): return last_played(String(a["name"])) > last_played(String(b["name"])))
	return list


## Unix time of the last recorded game with deck `n` (0 = none).
func last_played(n: String) -> int:
	return int(_stats.get(n, {}).get("last", 0))


## The statistics of deck `n` ({} when it has no recorded game).
func deck_stats(n: String) -> Dictionary:
	return _stats.get(n, {})


# ------------------------------------------------------------------ view

## Switches the segment ("mine" / "structure").
func set_tab(t: String) -> void:
	tab = t
	seg_mine.button_pressed = t == "mine"
	seg_structure.button_pressed = t == "structure"
	selected = {}
	refresh()


## Sets the deck search text.
func set_query(q: String) -> void:
	search.text = q
	search._refont()
	refresh()


## Rebuilds the tiles for the tab / search / sort and keeps the selection when it is still shown.
func refresh() -> void:
	seg_mine.text = "My decks · %d" % DeckStore.list().size()
	seg_structure.text = "Structure · %d" % _starters.size()
	for t in _tiles:
		t.queue_free()
	_tiles.clear()
	if _new_tile != null:
		_new_tile.queue_free()
		_new_tile = null
	# D2: New Deck leads the grid.
	if tab == "mine":
		_new_tile = NewDeckTile.new()
		_new_tile.pressed.connect(func(): _open("", [], "new"))
		grid.add_child(_new_tile)
	var decks := shown_decks()
	for d in decks:
		var t := DeckCard.new(d, deck_stats(String(d["name"])))
		var dd: Dictionary = d
		t.pressed.connect(func(): _on_tile_pressed(dd))
		t.double_clicked.connect(func(): select_deck(dd); open_selected())
		grid.add_child(t)
		_tiles.append(t)
	_empty.visible = decks.is_empty() and search.text.strip_edges() != ""
	var keep := {}
	if not selected.is_empty():
		for d in decks:
			if String(d["name"]) == String(selected["name"]) and bool(d["structure"]) == bool(selected["structure"]):
				keep = d
	if keep.is_empty() and not decks.is_empty():
		keep = decks[0]
	select_deck(keep)


## Selects deck `d` (a shown_decks() entry; {} clears): its tile glows and the panel shows it.
func select_deck(d: Dictionary) -> void:
	selected = d
	for t in _tiles:
		(t as DeckCard).set_selected(not d.is_empty() and (t as DeckCard).deck_name() == String(d["name"]))
	panel.show_deck(d, deck_stats(String(d.get("name", ""))), tab == "mine" and DeckStore.list().is_empty())


## The tile of deck `n` (null when not shown).
func tile(n: String) -> DeckCard:
	for t in _tiles:
		if (t as DeckCard).deck_name() == n:
			return t
	return null


## The tiles shown, in order.
func tiles() -> Array:
	return _tiles.duplicate()


## The New Deck tile (null on the Structure tab).
func new_tile() -> Control:
	return _new_tile


## The grid's tiles in order, the New Deck tile first on My decks (tests).
func grid_tiles() -> Array:
	return grid.get_children().filter(func(c): return not c.is_queued_for_deletion())


func _on_tile_pressed(d: Dictionary) -> void:
	if not selected.is_empty() and String(selected["name"]) == String(d["name"]) and bool(selected["structure"]) == bool(d["structure"]):
		open_selected()
		return
	Sfx.play("select", -4.0, 0.03)
	select_deck(d)


# ------------------------------------------------------------------ operations

## Opens the selected deck in the builder (a structure deck: as a copy).
func open_selected() -> void:
	if selected.is_empty():
		return
	if bool(selected["structure"]):
		_open(String(selected["name"]) + " (copy)", selected["cards"], "copy")
	else:
		_open(String(selected["name"]), selected["cards"], "saved")


## Copy: a saved deck is saved again as "<name> (copy)" (selected here); a structure deck opens as an
## unsaved copy in the builder (structure decks are read only).
func copy_selected() -> void:
	if selected.is_empty():
		return
	if bool(selected["structure"]):
		open_selected()
		return
	var n := free_name(String(selected["name"]) + " (copy)")
	DeckStore.save_deck(n, selected["cards"], String(selected.get("description", "")))
	Sfx.play("confirm")
	refresh()
	for d in shown_decks():
		if String(d["name"]) == n:
			select_deck(d)


## `want`, or "<want> 2", "<want> 3"... when a saved deck already has that name.
static func free_name(want: String) -> String:
	var names := DeckStore.list().map(func(d): return String(d["name"]))
	if not names.has(want):
		return want
	var i := 2
	while names.has("%s %d" % [want, i]):
		i += 1
	return "%s %d" % [want, i]


## Renames the selected saved deck to `n`; false (the panel shows why) when empty, unchanged or taken.
func rename_selected(n: String) -> bool:
	var to := n.strip_edges()
	if selected.is_empty() or bool(selected["structure"]):
		return false
	var from := String(selected["name"])
	if to == "" or to == from:
		panel.cancel_rename()
		return false
	if DeckStore.list().any(func(d): return String(d["name"]) == to):
		panel.show_rename_error("A deck named \"%s\" already exists." % to)
		return false
	var cards: Array = selected["cards"]
	var desc := DeckStore.description_of(from)
	DeckStore.delete_deck(from)
	DeckStore.save_deck(to, cards, desc)
	selected = {"name": to, "cards": cards, "description": desc, "structure": false, "theme": ""}
	refresh()
	return true


## Saves `text` as the description of saved deck `n` (the panel's description box). False for a structure
## deck or a deck that no longer exists.
func set_description(n: String, text: String) -> bool:
	if n == "" or not DeckStore.set_description(n, text):
		return false
	if not selected.is_empty() and not bool(selected["structure"]) and String(selected["name"]) == n:
		selected["description"] = DeckStore.description_of(n)
	return true


## Asks before deleting the selected saved deck.
func ask_delete() -> void:
	if selected.is_empty() or bool(selected["structure"]):
		return
	var n := String(selected["name"])
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = ConfirmDialog.open(self, "Delete deck", "Delete \"%s\"? This cannot be undone." % n, "Delete",
		func(): delete_deck(n), "Cancel", "Decks", "danger")


## Deletes saved deck `n` at once (the confirmation's action).
func delete_deck(n: String) -> void:
	DeckStore.delete_deck(n)
	selected = {}
	refresh()


func _open(n: String, cards: Array, kind: String) -> void:
	_go(func(): open_requested.emit(n, cards.duplicate(), kind))


func _go(fn: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	fn.call()


func _on_back() -> void:
	if _leaving:
		return
	Sfx.play("back")
	_go(func(): closed.emit())


func _modal_open() -> bool:
	return _overlay != null and is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion()


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo or not is_visible_in_tree():
		return
	if ke.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _modal_open():
			_overlay.close()
			return
		if panel.renaming():
			panel.cancel_rename()
			return
		if panel.description_focused():
			panel.release_description()
			return
		_on_back()


func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or _modal_open():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var decks := shown_decks()
	if decks.is_empty():
		return
	var at := -1
	for i in decks.size():
		if not selected.is_empty() and String(decks[i]["name"]) == String(selected["name"]):
			at = i
	var step := 0
	match ke.keycode:
		KEY_LEFT: step = -1
		KEY_RIGHT: step = 1
		KEY_UP: step = -COLS
		KEY_DOWN: step = COLS
		KEY_ENTER, KEY_KP_ENTER:
			open_selected()
			get_viewport().set_input_as_handled()
			return
		_:
			return
	select_deck(decks[clampi(at + step, 0, decks.size() - 1)])
	get_viewport().set_input_as_handled()




# ------------------------------------------------------------------ tiles

## A deck tile (D11, owner 6 Dec 2026: smaller, less dead space): 262 x 150, the cover band (the showcase
## card's art fading into the panel), then the name and, under a faint rule, the Main / Extra counts with the
## record or why the deck cannot be played. Selected: a pale gold line and glow. Emits `pressed` and
## `double_clicked`.
class DeckCard extends BaseButton:
	signal double_clicked

	var deck: Dictionary = {}
	var stats: Dictionary = {}
	var selected := false
	var _art: Texture2D
	var _hover := false
	var _name: Label

	func _init(d: Dictionary, st: Dictionary) -> void:
		deck = d
		stats = st
		name = "Deck_" + String(d["name"]).validate_node_name()
		custom_minimum_size = TILE
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cards: Array = d["cards"]
		var show := DeckFacts.showcase(cards, 1)
		if not show.is_empty():
			_art = CardArt.texture_for({"id": int(show[0])})
		var info := VBoxContainer.new()
		info.name = "Info"
		info.add_theme_constant_override("separation", 8)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.anchor_right = 1.0
		info.anchor_bottom = 1.0
		info.offset_left = 16
		info.offset_right = -16
		info.offset_top = COVER_H - 6.0
		info.offset_bottom = -10
		add_child(info)
		_name = Gilt.heading(String(d["name"]).to_upper(), 15, Gilt.IVORY, 1.5)
		_name.name = "Name"
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(_name)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(sp)
		info.add_child(Meta.new(cards, stats))
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func deck_name() -> String:
		return String(deck["name"])

	func set_selected(on: bool) -> void:
		selected = on
		_name.add_theme_color_override("font_color", Gilt.GOLD_L if on else Gilt.IVORY)
		queue_redraw()

	## The tile's texts (tests: what a tile shows).
	func texts() -> Array:
		var out: Array = []
		for l in find_children("*", "Label", true, false):
			if (l as Label).visible and (l as Label).text != "":
				out.append((l as Label).text)
		return out

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
			double_clicked.emit()
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if selected:
			GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.27), 12.0, 0.0, 4.0)
		else:
			GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 12.0, 8.0, 4.0)
		GiltDraw.panel(self, r, Gilt.PANEL_FILL, 0.14, Color.TRANSPARENT, 4.0)
		var cover := Rect2(0, 0, size.x, COVER_H)
		draw_rect(cover.grow(-1.0), Color("0f0c0b"))
		if _art != null:
			GiltDraw.tex_cover(self, _art, cover.grow(-1.0), Color.WHITE, Vector2(0.5, 0.22))
		var c0 := Color(0.067, 0.055, 0.047, 0.0)
		var c1 := Color(0.067, 0.055, 0.047, 0.95)
		var y0 := cover.size.y * 0.3
		draw_polygon(PackedVector2Array([Vector2(1, y0), Vector2(size.x - 1, y0), Vector2(size.x - 1, cover.end.y), Vector2(1, cover.end.y)]),
			PackedColorArray([c0, c0, c1, c1]))
		var edge := Gilt.LINE
		var w := 1.0
		if selected:
			edge = Gilt.GOLD_HI
			w = 1.5
		elif _hover:
			edge = Color(Gilt.GOLD_HI, 0.7)
		GiltDraw.box(self, r, Color.TRANSPARENT, edge, 4.0, w)
		GiltDraw.ornaments(self, r, 7.0)


	## The counts line of a tile: "12 main  3 extra" and, at the right, the record (crossed swords) or why
	## the deck cannot be played (ember triangle). Drawn.
	class Meta extends Control:
		var main := 0
		var extra := 0
		var record := ""
		var warn := ""

		func _init(cards: Array, st: Dictionary) -> void:
			name = "Meta"
			var c := DeckFacts.counts(cards)
			main = c["main"]
			extra = c["extra"]
			warn = DeckFacts.problem(cards)
			if not st.is_empty() and int(st.get("w", 0)) + int(st.get("l", 0)) > 0:
				record = "%d – %d" % [int(st["w"]), int(st["l"])]
			custom_minimum_size = Vector2(0, 30)
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _draw() -> void:
			GiltDraw.hline(self, Vector2(0, 0.5), Vector2(size.x, 0.5), Color(0.788, 0.631, 0.369, 0.25), Color(0.788, 0.631, 0.369, 0.0))
			var hf := Gilt.heading_font(2.0)
			var lf := Gilt.label_font(0.5)
			var y := 24.0
			var x := 0.0
			var main_col := Color("f07a6a") if warn == "Empty" else Gilt.GOLD_L
			GiltDraw.text(self, hf, Vector2(x, y), str(main), 16, main_col, 0.0)
			x += hf.get_string_size(str(main), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4.0
			draw_string(lf, Vector2(x, y), "main", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.DIM)
			x += lf.get_string_size("main", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
			GiltDraw.text(self, hf, Vector2(x, y), str(extra), 16, Color("9fb0ff"), 0.0)
			x += hf.get_string_size(str(extra), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4.0
			draw_string(lf, Vector2(x, y), "extra", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.DIM)
			var right := warn if warn != "" else record
			if right == "":
				return
			var f := Gilt.label_font(1.0 if warn == "" else 0.5)
			var tw := f.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var rx := size.x - tw
			var col := Color("f07a6a") if warn != "" else Gilt.PARCH
			draw_string(f, Vector2(rx, y - 1.0), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
			var ic := Gilt.icon("triangle-alert" if warn != "" else "swords")
			if ic != null:
				draw_texture_rect(ic, Rect2(rx - 19.0, y - 13.0, 13, 13), false, col if warn != "" else Gilt.GOLD)


## The dashed New Deck tile (deck-list.png), the first of the grid (D2): a 48 px ring with a plus and NEW DECK.
class NewDeckTile extends BaseButton:
	var _hover := false

	func _init() -> void:
		name = "NewDeck"
		custom_minimum_size = TILE
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 16)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(v)
		var ring := CollectionUi.Ring.new("plus", 48.0, 20.0)
		ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ring)
		var t := Gilt.heading("NEW DECK", 15, Gilt.PARCH, 3.0, false)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.4 if not _hover else 0.55), Color.TRANSPARENT, 4.0)
		var col := Color(0.788, 0.631, 0.369, 0.4 if not _hover else 0.75)
		var rr := r.grow(-0.5)
		for e in [[rr.position, Vector2(rr.end.x, rr.position.y)], [Vector2(rr.end.x, rr.position.y), rr.end],
				[rr.end, Vector2(rr.position.x, rr.end.y)], [Vector2(rr.position.x, rr.end.y), rr.position]]:
			draw_dashed_line(e[0], e[1], col, 1.0, 4.0, true)


# ------------------------------------------------------------------ the panel

## The Selected Deck panel (deck-list.png, owner feedback 6 Dec 2026 D12): SELECTED DECK, the name with the
## rename pencil, the description box (editable for a saved deck, saved as typed; a structure deck shows its
## theme, read only), three fanned cards (C4: they do not turn over on hover), the Main / Extra / Record
## boxes (Record only when games are recorded), the deck composition (DeckStats: cost curve and average,
## Types, races, categories), EDIT DECK, then Copy and Delete (a structure deck: Copy Deck only).
## With no saved deck at all it shows the empty state.
class DeckPanel extends GiltPanel:
	signal edit_pressed
	signal copy_pressed
	signal delete_pressed
	signal new_pressed
	signal rename_submitted(new_name: String)
	## The description box of saved deck `deck_name` was edited to `text`.
	signal description_committed(deck_name: String, text: String)

	## Size of a fanned card (the Gilt card's aspect).
	const FAN_CARD := Vector2(146, 206.4)

	var deck: Dictionary = {}
	var _body: VBoxContainer
	var _empty: VBoxContainer
	var _name: Label
	var _rename: LineEdit
	var _rename_err: Label
	var _pencil: GiltRoundButton
	var _desc: DeckDescription
	var _fan: Control
	var _boxes: GridContainer
	var _stats: DeckStats
	var edit_button: GiltButton
	var copy_button: GiltButton
	var delete_button: GiltButton

	func _init() -> void:
		super._init(Vector4(24, 26, 24, 22))
		name = "DeckPanel"
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		v.add_child(Gilt.eyebrow("SELECTED DECK", 12, Gilt.GOLD, 4.0))
		_empty = CollectionUi.empty_state("layers", "No decks yet")
		_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(_empty)
		_body = VBoxContainer.new()
		_body.name = "DeckBody"
		_body.add_theme_constant_override("separation", 12)
		_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(_body)
		var nr := HBoxContainer.new()
		nr.add_theme_constant_override("separation", 8)
		nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(nr)
		_name = Gilt.heading("", 19, Gilt.IVORY, 2.0)
		_name.name = "DeckName"
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nr.add_child(_name)
		_rename = LineEdit.new()
		_rename.name = "RenameField"
		_rename.visible = false
		_rename.max_length = 40
		_rename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CollectionUi.style_edit(_rename)
		_rename.add_theme_font_override("font", Gilt.heading_font(1.0))
		_rename.add_theme_font_size_override("font_size", 16)
		_rename.text_submitted.connect(func(t: String): rename_submitted.emit(t))
		_rename.text_changed.connect(func(_t): _rename_err.visible = false)
		nr.add_child(_rename)
		_pencil = GiltRoundButton.new("pencil", 30.0, 14.0)
		_pencil.name = "RenamePencil"
		_pencil.icon_color = Gilt.GOLD
		_pencil.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_pencil.pressed.connect(begin_rename)
		nr.add_child(_pencil)
		_rename_err = Gilt.eyebrow("", 13, Color("f08a7a"), 0.5)
		_rename_err.visible = false
		_body.add_child(_rename_err)
		_desc = DeckDescription.new()
		_desc.max_lines = 3
		_desc.committed.connect(func(t: String):
			if not deck.is_empty() and not bool(deck["structure"]):
				deck["description"] = t
				description_committed.emit(String(deck["name"]), t))
		_body.add_child(_desc)
		_fan = Control.new()
		_fan.name = "KeyCards"
		_fan.custom_minimum_size = Vector2(0, 236)
		_fan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fan.resized.connect(func(): _place_fan())
		_body.add_child(_fan)
		_boxes = GridContainer.new()
		_boxes.columns = 2
		_boxes.add_theme_constant_override("h_separation", 8)
		_boxes.add_theme_constant_override("v_separation", 8)
		_boxes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(_boxes)
		_stats = DeckStats.new()
		_body.add_child(_stats)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(sp)
		edit_button = GiltButton.new("Edit deck", "primary")
		edit_button.name = "EditDeck"
		edit_button.custom_minimum_size.x = 324
		edit_button.height = 56.0
		edit_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		edit_button.pressed.connect(func(): edit_pressed.emit())
		_body.add_child(edit_button)
		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 8)
		acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(acts)
		copy_button = GiltButton.new("Copy", "secondary", "copy", 13)
		copy_button.name = "Copy"
		copy_button.track = 1.5
		copy_button.height = 40.0
		copy_button.pad_x = 10.0
		copy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy_button.pressed.connect(func(): copy_pressed.emit())
		acts.add_child(copy_button)
		delete_button = GiltButton.new("Delete", "danger", "trash-2", 13)
		delete_button.name = "Delete"
		delete_button.track = 1.5
		delete_button.height = 40.0
		delete_button.pad_x = 10.0
		delete_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		delete_button.pressed.connect(func(): delete_pressed.emit())
		acts.add_child(delete_button)

	## Shows deck `d` ({} with `no_decks`: the empty state) and its statistics `st`. A description still
	## being typed for the deck shown before is saved first.
	func show_deck(d: Dictionary, st: Dictionary, no_decks: bool) -> void:
		_desc.commit()
		deck = d
		cancel_rename()
		_empty.visible = d.is_empty() and no_decks
		_body.visible = not d.is_empty()
		if d.is_empty():
			return
		var cards: Array = d["cards"]
		var structure := bool(d["structure"])
		_name.text = String(d["name"]).to_upper()
		_pencil.visible = not structure
		var desc := String(d.get("description", ""))
		_desc.set_value(desc, structure)
		_desc.visible = not structure or desc != ""
		_build_fan(cards)
		for c in _boxes.get_children():
			c.queue_free()
		var c := DeckFacts.counts(cards)
		var games := int(st.get("w", 0)) + int(st.get("l", 0))
		_boxes.columns = 3 if games > 0 else 2
		_boxes.add_child(Box.new("Main" if games > 0 else "Main deck", str(c["main"])))
		_boxes.add_child(Box.new("Extra" if games > 0 else "Extra deck", str(c["extra"])))
		if games > 0:
			_boxes.add_child(Box.new("Record", "%d – %d" % [int(st["w"]), int(st["l"])]))
		_stats.set_cards(cards)
		edit_button.text = "Copy deck" if structure else "Edit deck"
		copy_button.visible = not structure
		delete_button.visible = not structure

	func _build_fan(cards: Array) -> void:
		for ch in _fan.get_children():
			ch.queue_free()
		var ids := DeckFacts.showcase(cards, 3)
		if ids.is_empty():
			return
		# The first card in the middle and on top; the second to the left turned -7°, the third to the right
		# turned 7° (deck-list.png "Key Cards", scaled to FAN_CARD).
		var order := [1, 2, 0] if ids.size() >= 3 else ([1, 0] if ids.size() == 2 else [0])
		for k in order.size():
			var idx: int = order[k]
			var w := CardWidget.new().setup(MatchView.def_view(int(ids[idx])), "hand")
			w.auto_hover = false
			w.flip_on_hover = false
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			GameUi.resize_card(w, FAN_CARD)
			w.pivot_offset = Vector2.ZERO
			w.set_meta("slot", k if ids.size() >= 3 else (k + 1 if ids.size() == 2 else 2))
			_fan.add_child(w)
		_place_fan()

	## Lays the fanned cards out across the panel's width.
	func _place_fan() -> void:
		var spots := [[Vector2(-76, 17), -7.0], [Vector2(76, 0), 7.0], [Vector2(0, 2), 0.0]]
		var cx := (_fan.size.x - FAN_CARD.x) / 2.0
		for w in _fan.get_children():
			if w.is_queued_for_deletion():
				continue
			var spot: Array = spots[int(w.get_meta("slot", 2))]
			# Sized here, in the tree: a size set before that is lost to the kind's own size.
			GameUi.resize_card(w as CardWidget, FAN_CARD)
			(w as Control).pivot_offset = Vector2.ZERO
			(w as Control).position = Vector2(cx, 0) + (spot[0] as Vector2)
			(w as Control).rotation = deg_to_rad(float(spot[1]))

	## Turns the name into the rename field (the pencil).
	func begin_rename() -> void:
		if deck.is_empty() or bool(deck["structure"]):
			return
		_name.visible = false
		_pencil.visible = false
		_rename.visible = true
		_rename.text = String(deck["name"])
		_rename.grab_focus()
		_rename.select_all()

	## True while the rename field is open.
	func renaming() -> bool:
		return _rename.visible

	func cancel_rename() -> void:
		_rename.visible = false
		_rename_err.visible = false
		_name.visible = true
		_pencil.visible = not deck.is_empty() and not bool(deck["structure"])

	func show_rename_error(t: String) -> void:
		_rename_err.text = t
		_rename_err.visible = true

	## The rename field (tests).
	func rename_field() -> LineEdit:
		return _rename

	## The description box.
	func description_box() -> DeckDescription:
		return _desc

	## True while the description is being typed in.
	func description_focused() -> bool:
		return _desc.has_focus()

	## Leaves the description box (saving what was typed).
	func release_description() -> void:
		_desc.release_focus()
		_desc.commit()

	## The deck composition block.
	func stats() -> DeckStats:
		return _stats

	## The value boxes' captions (tests).
	func box_captions() -> Array:
		return _boxes.get_children().filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return (b as Box).caption)

	## The panel's key cards (tests).
	func key_cards() -> Array:
		return _fan.get_children().filter(func(w): return not w.is_queued_for_deletion())

	class Box extends Control:
		var caption := ""
		var value := ""

		func _init(cap: String, val: String) -> void:
			caption = cap
			value = val
			custom_minimum_size = Vector2(0, 56)
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _draw() -> void:
			var r := Rect2(Vector2.ZERO, size)
			GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), Color(0.788, 0.631, 0.369, 0.2), 3.0)
			var lf := Gilt.label_font(2.5)
			draw_string(lf, Vector2(12, 9 + lf.get_ascent(11)), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.GOLD)
			var hf := Gilt.heading_font(2.0)
			GiltDraw.text(self, hf, Vector2(12, size.y - 12.0), value, 18, Gilt.IVORY, 0.0)
