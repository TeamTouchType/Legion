class_name DeckListScreen
extends Control
## The Decks page (Gilt redesign, owner 5 Dec 2026, deck-list.png; owner answer 6: Decks = this page,
## clicking a deck opens the deck builder; owner feedback 6 Dec 2026, D2 / D11 / D12; 7 Dec 2026, DL2-DL6).
## The top bar with the collection tabs; a deck search, then the "MY DECKS · N" / "STRUCTURE · 12" segments,
## and Sort (B8, 7 Dec 2026: Last played, Recently created, Name, Cards; the choice is remembered across screens
## and restarts, DeckStore.sort_mode()); a grid of square deck tiles (DeckListTile), four to a row (the showcase
## card's art, the name, a line of the description, Main and Extra counts, the record from the player's
## statistics when there is one, a warning for a deck that cannot be played) led by the dashed New Deck tile; on the right the Selected Deck panel (the name and description,
## each with its edit button, three fanned cards that splay on hover, Main / Extra / Record, the composition
## charts (DeckCompositionCharts), Edit Deck, Copy, Delete).
##
## Click a tile to select it; click it again, double-click it, press Enter or Edit Deck to open it in the
## deck builder. A structure deck is read only: Copy opens a copy in the builder. Every deck operation of
## the old builder lives here or in the builder: new, open, rename, copy, delete.
## Emits `closed` (Back), `collection_requested` (COLLECTION tab) and `open_requested` (the builder).
## Owner, 10 Dec 2026 (evening; card collection): a saved deck holding cards not owned often enough is incomplete: its
## tile wears the INCOMPLETE badge and "N missing", and the panel lists the missing cards (MissingStrip) with a buy
## chip each and Buy missing for the lot (buy_missing / buy_one), then the deck is complete again in place.

## Back crumb.
signal closed
## The COLLECTION tab.
signal collection_requested
## Open the deck builder: `kind` "saved" (edit saved deck `deck_name`), "copy" (an unsaved copy of
## `cards` named `deck_name`) or "new" (an empty deck).
signal open_requested(deck_name: String, cards: Array, kind: String)

const PANEL_W := 372
## Deck tiles (D11: four to a row; DL5, owner 7 Dec 2026: square, height = width) and the gap between them.
const TILE := Vector2(262, 262)
const TILE_GAP := 20
## Room over the first row of tiles inside the list's clip (the card lists' HOVER_ROOM + CELL_PAD): #40.
const TILE_TOP := CardBrowser.HOVER_ROOM + CardBrowser.CELL_PAD
## Tiles per grid row (the arrow keys move a row up or down by this).
const COLS := 4
## The sort menu's labels in order (B8; keys and labels in DeckStore.SORTS).
const SORTS := ["Last played", "Recently created", "Name", "Cards"]

## B4 (owner, 7 Dec 2026): the deck the next Decks page opens on (the builder's Save deck returns here with
## the saved deck selected and pulsing). Taken by the next page that opens.
static var _focus_next := ""


## Opens the next Decks page on saved deck `n` (the deck builder, after Save deck).
static func focus_on_open(n: String) -> void:
	_focus_next = n

var header: GiltTopBar
## "mine" or "structure".
var tab := "mine"
var seg_mine: GiltButton
var seg_structure: GiltButton
var search: GiltSearch
var sort_select: OptionButton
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
	# #40 (owner, 10 Dec 2026 b): the tile list's clip edge FILTER_GAP under the row, as on the card lists.
	left.add_theme_constant_override("separation", CardBrowser.FILTER_GAP)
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
	# The tiles rest where the card lists' cards do (HOVER_ROOM + CELL_PAD under the clip edge): switching tabs
	# moves nothing; the room also holds a top-row tile's selection glow.
	pad.add_theme_constant_override("margin_top", TILE_TOP)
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
	panel.rename_handler = func(n: String) -> bool: return rename_selected(n)
	panel.description_committed.connect(func(n: String, t: String): set_description(n, t))
	panel.missing.buy_pressed.connect(func(): buy_missing())
	panel.missing.buy_one.connect(func(id: int): buy_one(id))
	row.add_child(panel)
	refresh()
	if _focus_next != "":
		var n := _focus_next
		_focus_next = ""
		focus_deck(n)
	# Batch 4 (owner, 9 Dec 2026): warm the card art for the Cards tab once this page's fade in is over.
	get_tree().create_timer(CollectionUi.ART_WARM_DELAY).timeout.connect(func(): CollectionUi.warm_card_art())


func _build_filters(left: VBoxContainer) -> void:
	var f := HBoxContainer.new()
	f.name = "Filters"
	f.add_theme_constant_override("separation", 12)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(f)
	# DL6 (owner, 7 Dec 2026): the search leads the row, then the My decks / Structure segments.
	search = GiltSearch.new("Search decks…", 220.0)
	search.name = "Search"
	search.text_changed.connect(func(_t): refresh())
	f.add_child(search)
	seg_mine = GiltButton.segment("My decks", true)
	seg_mine.name = "MyDecks"
	seg_mine.pressed.connect(func(): set_tab("mine"))
	f.add_child(seg_mine)
	seg_structure = GiltButton.segment("Structure", false)
	seg_structure.name = "Structure"
	seg_structure.pressed.connect(func(): set_tab("structure"))
	seg_structure.visible = not _starters.is_empty()
	f.add_child(seg_structure)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(sp)
	# #44 (owner, 10 Dec 2026 b): the card lists' Sort box (its glyph, face and chevron; no "Sort" caption).
	sort_select = CardBrowser.sort_box(SORTS)
	sort_select.select(maxi(0, DeckStore.sort_keys().find(DeckStore.sort_mode())))
	sort_select.item_selected.connect(func(i: int):
		DeckStore.set_sort_mode(String(DeckStore.sort_keys()[clampi(i, 0, SORTS.size() - 1)]))
		refresh())
	f.add_child(sort_select)


# ------------------------------------------------------------------ data

## The player's saved decks as {name, cards, description, created, structure: false, theme: "", index (the
## place in the deck file)}.
func my_decks() -> Array:
	var out: Array = []
	var all := DeckStore.list()
	for i in all.size():
		var d: Dictionary = all[i]
		out.append({"name": String(d["name"]), "cards": d["cards"], "description": String(d.get("description", "")),
			"created": int(d.get("created", 0)), "structure": false, "theme": "", "index": i,
			"variants": d.get("variants", {})})
	return out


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
	return sort_decks(list, sort_mode(), _stats)


## The sort shown (a DeckStore.SORTS key).
func sort_mode() -> String:
	if sort_select == null or sort_select.selected < 0:
		return DeckStore.sort_mode()
	return String(DeckStore.sort_keys()[clampi(sort_select.selected, 0, SORTS.size() - 1)])


## Chooses sort `key` (a DeckStore.SORTS key), remembers it and re-sorts the tiles.
func set_sort(key: String) -> void:
	var i := DeckStore.sort_keys().find(key)
	if i < 0:
		return
	sort_select.select(i)
	DeckStore.set_sort_mode(key)
	refresh()


## `decks` (my_decks() / structure_decks() entries) in sort `mode` (B8), with the player's statistics by deck
## name `stats` (DeckFacts.by_deck()). Shared with the deck select screen before a game.
## - "played": the last recorded game first; decks never played after them, newest created first.
## - "created" (Recently created): the newest created first (DeckStore: decks from before created times keep
##   their saved order). Structure decks have no created time: their catalogue order.
## - "name": A to Z, ignoring case. - "cards": the most cards first, then by name.
static func sort_decks(decks: Array, mode: String, stats: Dictionary) -> Array:
	var list := decks.duplicate()
	var played := func(d) -> int: return int(stats.get(String(d["name"]), {}).get("last", 0))
	var by_name := func(a, b) -> bool: return String(a["name"]).to_lower() < String(b["name"]).to_lower()
	var newer := func(a, b) -> bool:
		if int(a.get("created", 0)) != int(b.get("created", 0)):
			return int(a.get("created", 0)) > int(b.get("created", 0))
		if bool(a.get("structure", false)):
			return int(a.get("index", 0)) < int(b.get("index", 0))
		return int(a.get("index", 0)) > int(b.get("index", 0))
	match mode:
		DeckStore.SORT_NAME:
			list.sort_custom(by_name)
		DeckStore.SORT_CARDS:
			list.sort_custom(func(a, b):
				var na := (a["cards"] as Array).size()
				var nb := (b["cards"] as Array).size()
				return na > nb if na != nb else by_name.call(a, b))
		DeckStore.SORT_CREATED:
			list.sort_custom(newer)
		_:
			list.sort_custom(func(a, b):
				var pa: int = played.call(a)
				var pb: int = played.call(b)
				return pa > pb if pa != pb else newer.call(a, b))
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
		var t := DeckListTile.new(d, deck_stats(String(d["name"])))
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
		(t as DeckListTile).set_selected(not d.is_empty() and (t as DeckListTile).deck_name() == String(d["name"]))
	panel.show_deck(d, deck_stats(String(d.get("name", ""))), tab == "mine" and DeckStore.list().is_empty())


## The tile of deck `n` (null when not shown).
func tile(n: String) -> DeckListTile:
	for t in _tiles:
		if (t as DeckListTile).deck_name() == n:
			return t
	return null


## B4: shows saved deck `n` (My decks, the search cleared when it hides it), selects it, scrolls it into view
## and pulses its tile. False when there is no such deck.
func focus_deck(n: String) -> bool:
	if not DeckStore.list().any(func(d): return String(d["name"]) == n):
		return false
	if tab != "mine":
		set_tab("mine")
	if tile(n) == null and search.text != "":
		set_query("")
	for d in shown_decks():
		if String(d["name"]) == n:
			select_deck(d)
	var t := tile(n)
	if t == null:
		return false
	_reveal_and_pulse.call_deferred(t)
	return true


func _reveal_and_pulse(t: DeckListTile) -> void:
	if not is_instance_valid(t) or not t.is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(t):
		return
	var area := find_child("DeckArea", true, false) as ScrollArea
	if area != null:
		area.scroll.ensure_control_visible(t)
	t.pulse()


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
	DeckStore.save_deck(n, selected["cards"], String(selected.get("description", "")), 0, selected.get("variants", {}))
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
	DeckStore.rename_deck(from, to)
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
	# B2: the deck's tile shows the new description at once.
	var t := tile(n) if tab == "mine" else null
	if t != null:
		t.set_description(DeckStore.description_of(n))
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


## Buys every copy the selected saved deck lacks (the panel's Buy missing), while the gems last; the tiles and the
## panel follow. Returns the copies bought (0: refused, the button shakes).
func buy_missing() -> int:
	if selected.is_empty() or bool(selected["structure"]):
		return 0
	var before := GemBank.total()
	var bought := 0
	for p in DeckStore.deck_problems(selected["cards"]):
		for i in int(p["need"]) - int(p["have"]):
			if CardCollection.buy_copy(int(p["id"])).is_empty():
				break
			bought += 1
	_after_buy(bought, before, panel.missing.buy_button)
	return bought


## Buys one copy of card `id` (its chip in the panel's missing list). Returns true when bought.
func buy_one(id: int) -> bool:
	var before := GemBank.total()
	var ok := not CardCollection.buy_copy(id).is_empty()
	var row := panel.missing.list.get_node_or_null("Row%d" % id)
	_after_buy(1 if ok else 0, before, row.get_node_or_null("BuyChip") if row != null else null)
	return ok


## After a purchase from the panel: the sound, the gem count rolling down, the gems flying to the deck, then the
## tiles and the panel as they are now. Nothing bought: the deny sound and a shake of `src`.
func _after_buy(bought: int, before: int, src: Control) -> void:
	if bought <= 0:
		Sfx.play("deny")
		OwnershipUi.shake(src)
		return
	Sfx.play(OwnershipUi.BUY_SFX)
	var counter := OwnershipUi.gem_counter(self)
	if counter != null and counter.has_method("count_from"):
		counter.call("count_from", before)
	var t := tile(String(selected["name"]))
	if t != null:
		OwnershipUi.fly_gems(self, t)
	refresh()
	var nt := tile(String(selected.get("name", "")))
	if nt != null:
		nt.pulse()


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


## The Selected Deck panel (deck-list.png, owner feedback 6 Dec 2026 D12, 7 Dec 2026 DL2-DL4): SELECTED DECK,
## the name and the description as DeckInlineEdits (the pencil opens each in place with confirm and cancel;
## a confirmed name renames the deck, a confirmed description is saved; a structure deck shows its theme, read
## only, without pencils), three fanned cards that splay out a little while the pointer is over them (C4:
## they do not turn over), the Main / Extra / Record boxes (Record only when games are recorded), the deck
## composition charts (DeckCompositionCharts), EDIT DECK, then Copy and Delete (a structure deck: Copy Deck
## only). With no saved deck at all it shows the empty state.
class DeckPanel extends GiltPanel:
	signal edit_pressed
	signal copy_pressed
	signal delete_pressed
	signal new_pressed
	signal rename_submitted(new_name: String)
	## The description of saved deck `deck_name` was confirmed as `text`.
	signal description_committed(deck_name: String, text: String)

	## Size of a fanned card (the Gilt card's aspect). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (140 x 197.9 before).
	const FAN_CARD := Vector2(140, 210)
	## The fanned cards by slot (left, right, middle): offset from the centred card and turn, at rest and
	## splayed (DL4: hovering spreads them a little and lifts the middle one).
	const FAN_REST := [[Vector2(-73, 16), -7.0], [Vector2(73, 0), 7.0], [Vector2(0, 2), 0.0]]
	const FAN_SPLAY := [[Vector2(-92, 20), -10.5], [Vector2(92, -1), 10.5], [Vector2(0, -5), 0.0]]
	## Seconds of the splay.
	const SPLAY_TIME := 0.22
	## Owner, 10 Dec 2026 (b) #45 ("a bit more spacing between the elements - card art/stats/spread charts, just a
	## little so there is less dead space at the bottom"): the room the panel has left over is shared out between
	## the gaps over the fan, between the fan and the boxes, between the boxes and the charts, and under the charts
	## (in these shares), so a short description spreads the elements and a three-line one still fits.
	const FAN_SHARE := 1.0
	const BOXES_SHARE := 1.5
	const CHARTS_SHARE := 1.5
	const FOOT_SHARE := 2.0
	## The least gap over the charts (on top of the body's 10 px separation), as before #45.
	const CHARTS_GAP := 4

	var deck: Dictionary = {}
	## Called with a confirmed name: true when the deck was renamed (the screen's rename_selected).
	var rename_handler: Callable
	var _body: VBoxContainer
	var _empty: VBoxContainer
	var _title: DeckInlineEdit
	var _rename_err: Label
	var _desc_edit: DeckInlineEdit
	var _fan: Control
	var _splay := 0.0
	var _splay_tw: Tween
	var _boxes: GridContainer
	var _charts: DeckCompositionCharts
	var edit_button: GiltButton
	var copy_button: GiltButton
	var delete_button: GiltButton
	## The cards an incomplete saved deck lacks, with their buy chips and Buy missing (hidden when complete).
	var missing: MissingStrip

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
		_body.add_theme_constant_override("separation", 10)
		_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(_body)
		_title = DeckInlineEdit.new("title", 19, Gilt.IVORY, true)
		_title.name = "DeckName"
		_title.on_confirm = func(t: String) -> bool:
			rename_submitted.emit(t)
			return bool(rename_handler.call(t)) if rename_handler.is_valid() else false
		_title.edited.connect(func(_t): _rename_err.visible = false)
		_title.editing_changed.connect(func(on: bool): if not on: _rename_err.visible = false)
		_body.add_child(_title)
		_rename_err = Gilt.eyebrow("", 13, Color("f08a7a"), 0.5)
		_rename_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rename_err.visible = false
		_body.add_child(_rename_err)
		_desc_edit = DeckInlineEdit.new("description", 15, Gilt.PARCH, false, 3)
		_desc_edit.placeholder = "Description"
		_desc_edit.on_confirm = func(t: String) -> bool:
			if not deck.is_empty() and not bool(deck["structure"]):
				deck["description"] = t
				description_committed.emit(String(deck["name"]), t)
			return true
		_body.add_child(_desc_edit)
		missing = MissingStrip.new(true)
		_body.add_child(missing)
		_body.add_child(_spacer("FanGap", 0, FAN_SHARE))
		_fan = Control.new()
		_fan.name = "KeyCards"
		_fan.custom_minimum_size = Vector2(0, 220)
		# The fan takes the pointer (its cards do not) so the whole spread reacts as one.
		_fan.mouse_filter = Control.MOUSE_FILTER_PASS
		_fan.resized.connect(func(): _place_fan())
		_fan.mouse_entered.connect(func(): set_splayed(true))
		_fan.mouse_exited.connect(func(): set_splayed(false))
		_body.add_child(_fan)
		_body.add_child(_spacer("BoxesGap", 0, BOXES_SHARE))
		_boxes = GridContainer.new()
		_boxes.columns = 2
		_boxes.add_theme_constant_override("h_separation", 8)
		_boxes.add_theme_constant_override("v_separation", 8)
		_boxes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(_boxes)
		_body.add_child(_spacer("ChartsGap", CHARTS_GAP, CHARTS_SHARE))
		_charts = DeckCompositionCharts.new()
		_body.add_child(_charts)
		_body.add_child(_spacer("FootGap", 0, FOOT_SHARE))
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

	## A gap in the body at least `h` px tall (the body's separation adds 10 more around it) taking `share` of the
	## panel's spare height.
	static func _spacer(n: String, h: int, share: float) -> Control:
		var c := Control.new()
		c.name = n
		c.custom_minimum_size.y = h
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = share
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return c

	## Shows deck `d` ({} with `no_decks`: the empty state) and its statistics `st`. A description still being
	## edited for the deck shown before is saved first (nothing typed is lost); an open rename is dropped.
	func show_deck(d: Dictionary, st: Dictionary, no_decks: bool) -> void:
		commit_description()
		deck = d
		_empty.visible = d.is_empty() and no_decks
		_body.visible = not d.is_empty()
		if d.is_empty():
			_title.set_value("")
			return
		var cards: Array = d["cards"]
		var structure := bool(d["structure"])
		_title.set_value(String(d["name"]), structure)
		_rename_err.visible = false
		var desc := String(d.get("description", ""))
		_desc_edit.set_value(desc, structure)
		_desc_edit.visible = not structure or desc != ""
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
		_charts.set_cards(cards)
		missing.show_problems([] if structure else DeckStore.deck_problems(cards))
		# An incomplete deck shows what it lacks where its composition was (the panel keeps its height).
		_charts.visible = not missing.visible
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

	## Spreads the fanned cards a little (`on`, the pointer is over them) or gathers them, eased over
	## SPLAY_TIME (at once under Reduce motion).
	func set_splayed(on: bool) -> void:
		var to := 1.0 if on else 0.0
		if _splay_tw != null and _splay_tw.is_valid():
			_splay_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			_set_splay(to)
			return
		_splay_tw = create_tween()
		_splay_tw.tween_method(_set_splay, _splay, to, SPLAY_TIME * absf(to - _splay)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	## How far the fan is spread: 0 at rest, 1 splayed.
	func splay_amount() -> float:
		return _splay

	func _set_splay(v: float) -> void:
		_splay = v
		_place_fan()

	## Lays the fanned cards out across the panel's width, between the rest and the splayed spots.
	func _place_fan() -> void:
		var cx := (_fan.size.x - FAN_CARD.x) / 2.0
		for w in _fan.get_children():
			if w.is_queued_for_deletion():
				continue
			var slot := int(w.get_meta("slot", 2))
			var a: Array = FAN_REST[slot]
			var b: Array = FAN_SPLAY[slot]
			# Sized here, in the tree: a size set before that is lost to the kind's own size.
			GameUi.resize_card(w as CardWidget, FAN_CARD)
			(w as Control).pivot_offset = Vector2.ZERO
			(w as Control).position = Vector2(cx, 0) + (a[0] as Vector2).lerp(b[0] as Vector2, _splay)
			(w as Control).rotation = deg_to_rad(lerpf(float(a[1]), float(b[1]), _splay))

	## Opens the name in its editor (the pencil).
	func begin_rename() -> void:
		if deck.is_empty() or bool(deck["structure"]):
			return
		_title.begin_edit()

	## True while the name's editor is open.
	func renaming() -> bool:
		return _title.is_editing()

	func cancel_rename() -> void:
		_title.cancel()
		_rename_err.visible = false

	func show_rename_error(t: String) -> void:
		_rename_err.text = t
		_rename_err.visible = true
		_title.set_error(true)

	## The name's editor field (tests).
	func rename_field() -> LineEdit:
		return _title.input as LineEdit

	## The name as an inline edit.
	func title_edit() -> DeckInlineEdit:
		return _title

	## The description as an inline edit.
	func description_edit() -> DeckInlineEdit:
		return _desc_edit

	## The description's text box (the editor; its text is the description at rest too).
	func description_box() -> DeckDescription:
		return _desc_edit.input as DeckDescription

	## True while the description's editor is open.
	func description_focused() -> bool:
		return _desc_edit.is_editing()

	## Closes the description's editor without saving (Esc).
	func release_description() -> void:
		_desc_edit.cancel()

	## Saves a description still being edited (selecting another deck, leaving the page).
	func commit_description() -> void:
		if _desc_edit.is_editing():
			_desc_edit.confirm()

	## The deck composition charts.
	func stats() -> DeckCompositionCharts:
		return _charts

	## The value boxes' captions (tests).
	func box_captions() -> Array:
		return _boxes.get_children().filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return (b as Box).caption)

	## The panel's key cards (tests).
	func key_cards() -> Array:
		return _fan.get_children().filter(func(w): return not w.is_queued_for_deletion())

	func _notification(what: int) -> void:
		if what == NOTIFICATION_EXIT_TREE:
			commit_description()

	class Box extends Control:
		var caption := ""
		var value := ""

		func _init(cap: String, val: String) -> void:
			caption = cap
			value = val
			custom_minimum_size = Vector2(0, 52)
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _draw() -> void:
			var r := Rect2(Vector2.ZERO, size)
			GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), Color(0.788, 0.631, 0.369, 0.2), 3.0)
			var lf := Gilt.label_font(2.5)
			draw_string(lf, Vector2(12, 8 + lf.get_ascent(11)), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.GOLD)
			var hf := Gilt.heading_font(2.0)
			GiltDraw.text(self, hf, Vector2(12, size.y - 11.0), value, 18, Gilt.IVORY, 0.0)
