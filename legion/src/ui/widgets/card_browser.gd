class_name CardBrowser
extends VBoxContainer
## The card browser of the Collection, the deck builder and the Add a card reward: the filter row (the search field, the
## Filters button whose popup holds every filter as a graphic, Clear filters, Sort) over a scrolling grid of Gilt cards that
## flip to their rules on hover. Browsing only: it never edits a deck. Owners listen to its signals and decorate cells
## through `pips(id)`. What matches and in what order is CardQuery's, each filter's ticks are a CardFilter, the cells' places
## CardGrid's.
##
## Input (no drag and drop): hover lifts a card, flips it to its rules back and emits `card_hovered`;
## left-click selects it and emits `card_clicked` (with `click_selects` off it selects nothing and only emits
## `card_clicked`: the Collection, where a click buys a locked card or customises an owned one);
## right-click asks for inspection (`card_inspected`). With no text field focused, the arrow keys move the selection
## through the visible cards, Enter emits `card_activated` and I emits `card_inspected` (keyboard inspect).
## The selection glow is drawn only where a card is picked (the Add a card reward); the collection grids (`pips_mode` set)
## show none, and the arrow keys' card wears the hover look there instead.
##
## With `fit_columns` > 0 the cells grow to fill the grid's width in that many columns, keeping the card's
## GiltCardFace.ASPECT. Filtering only parks cells (CardGrid): no card is rebuilt or redrawn, so ~235 Gilt cards filter and
## search at once.
##
##     var b := CardBrowser.new(true, CardBrowser.FOOT_H)
##     b.card_selected.connect(func(id): preview(id))
##     parent.add_child(b)

## Left-click on a card (or keyboard move): `id` is now the selected card.
signal card_selected(id: int)
## Right-click on a card.
signal card_inspected(id: int)
## Enter on the selected card.
signal card_activated(id: int)
## Left mouse click on a card, emitted after `card_selected` (the deck builder adds a copy; with click_selects off,
## emitted alone: the Collection buys or customises).
signal card_clicked(id: int)
## The pointer entered a card (no click). Nothing is emitted when it leaves.
signal card_hovered(id: int)
## The player's collection changed (a copy bought or won anywhere): the owner refreshes its cells' counts. The
## Collection's own grid ("owned" pips) refreshes itself.
signal ownership_changed

## Typing in the search field refreshes at once, then at most once per SEARCH_THROTTLE_MS while keys keep coming (the last
## keystroke always lands).
const SEARCH_THROTTLE_MS := 120

## Off when the owner plays its own sound for a click (the deck builder's add sound).
var click_sound: bool = true

## The grid card (the Gilt card's 2:3) and the room around it for the hover lift and glow (the Collection and the deck
## builder fit larger cards to their width; the Add a card reward keeps this size, READABLE_W). Cards are 20 px apart (the
## cells overhang them by CELL_PAD each side).
const CARD_W := 206
const CARD_H := 309
const CELL_PAD := 10
const CELL_W := CARD_W + CELL_PAD * 2
## Extra gap between cells (the cells' own padding makes the 20 px gutters both ways).
const GRID_MIN_GAP := 0
const ROW_GAP := 0
## Height of the pips line under each card (owners pass it as `footer_px`): 10 px gap + the line.
const FOOT_H := 30
const FILTER_H := 40.0
## Seconds a keyboard / programmatic scroll takes to glide a card into view.
const SCROLL_TIME := 0.22
## Hover lift of a grid card (scale, rise in px).
const HOVER_K := 1.03
const HOVER_RISE := 4.0
## The scroll view starts this many px above the grid (in the gap under the filter row) and the grid sits this far down
## inside it, so the cards rest where they would and a hovered top-row card (its lift, growth and halo, ~16 px over its
## cell) stays inside the clip.
const HOVER_ROOM := 18
## The gap from the filter row down to the scrolling grid's clip edge, the same as from the top bar down to the row
## (CollectionUi.TOP - GiltTopBar.H), so a scrolled grid never runs up against the row. The cards rest HOVER_ROOM +
## CELL_PAD under that edge.
const FILTER_GAP := 20
## The same room at the grid's left edge (the first column's hover growth and halo reach ~2 px past its cell).
const HOVER_SIDE := 8
## The smallest card width of a big card list (the Add a card reward's grid card): the card's rules back stays readable.
## Lists scroll rather than shrink their cards below it (PileBrowser, the deck views).
const READABLE_W := float(CARD_W)

## The cost filter's values ([label, value]), one per cost gem of the Filters popup (the highest cost on any card is 4).
## "ap:N" is the card's cost NUMBER N, whatever pays it (AP, Arcane runes or Spirit). "kind:fusion" is the Fusion units (no
## number cost). The gems cover the whole model: every gem lit = every value ticked = any cost.
const COST_OPTIONS := [
	["Cost 0", "ap:0"], ["Cost 1", "ap:1"], ["Cost 2", "ap:2"], ["Cost 3", "ap:3"], ["Cost 4", "ap:4"],
	["Fusion", "kind:fusion"],
]
## The Fusion cost gem's label (COST_CHIPS): drawn as the card's Fusion gem, no number.
const FUSION_COST := "Fusion"
## The Type chips' order (card-list.png: Fire first).
const TYPE_ORDER := ["Fire", "Water", "Earth", "Lightning", "Light", "Dark", "Physical"]
## The cost gems of the Filters popup: [label, cost values].
const COST_CHIPS := [["0", ["ap:0"]], ["1", ["ap:1"]], ["2", ["ap:2"]], ["3", ["ap:3"]], ["4", ["ap:4"]],
	[FUSION_COST, ["kind:fusion"]]]
## The sorts ([label, key]): Default is the sheet's index order.
const SORT_OPTIONS := [["Default", "index"], ["Name", "name"], ["Cost", "cost"], ["Highest ATK", "atk"], ["Highest DEF", "def"]]
## Copies owned, most first, ties in the Default order. Offered where the grid shows ownership (pips_mode), after the others.
const SORT_QUANTITY := ["Quantity", "qty"]
## The Sort box's least width (it widens to its longest entry).
const SORT_W := 124.0

## Height reserved under each card for the owner's footer content (0 = none).
var footer_h: int = 0
## Offer the sort selector.
var with_sort: bool = false
## The sort the selector starts on (a SORT_OPTIONS key; set before build()).
var default_sort: String = "index"
## Currently selected card id (-1 = none).
var selected_id: int = -1
## When not empty, only these card ids are browsable (the Add a card reward's pool); set before build(). Empty: every
## collectible card.
var pool: Array = []
## Also hold the transformation-only forms in their sheet-index place and offer the Transformed / Disabled marks
## (special_filter). A form looks like every other card; its footer reads "Transformed" by the Transform blossom. Set
## before build().
var include_transform_only: bool = false
## "owned" (the Collection) or "deck" (the deck builder: copies in the deck) puts a CardOwnFoot line in every cell's footer
## (needs footer_h): the CardPips label, or a locked card's gem price; "" leaves the footers empty. In these grids a card with
## no copy owned is locked (OwnershipUi: dimmed, the lock badge; still inspectable). Set before build().
var pips_mode: String = ""
## Starts with the Basic Units hidden (the Collection, the deck builder): the category filter's defaults are every category
## but BASIC_CATEGORY. The Filters popup's Basic toggle brings them back; Clear filters hides them again, and the default does
## not count as a filter in use. Ignored with a pool. Set before build().
var hide_basics: bool = false
const BASIC_CATEGORY := "basic_unit"
## Off: a left click selects nothing (no glow, no select sound, no pulse) and only emits `card_clicked` (the Collection).
var click_selects: bool = true
## Columns the cells grow to fill (0: fixed CARD_W cards, as many columns as fit). Set before build().
var fit_columns: int = 0
## Room (px) under the last row of a scrolling grid, so it can scroll clear of an owner's foot fade.
var scroll_pad: int = 0

var search: LineEdit
## The category, Type, Race and cost filters. A card passes a filter when its value is ticked; every value ticked = no
## filtering, none = no card. The Filters popup (filter_menu) drives them all; set them in code with set_filter() /
## reset_filter().
var cat_filter: CardFilter
var type_filter: CardFilter
var race_filter: CardFilter
var cost_filter: CardFilter
## Transformed (ticked by default) lists the transformation-only forms; Disabled (unticked by default) lists the cards
## switched off in the sheet. Only a browser that holds the forms has it (lists_transform_only()); null otherwise.
var special_filter: CardFilter
const SPECIAL_TRANSFORMED := "transformed"
const SPECIAL_DISABLED := "disabled"
const SPECIAL_OPTIONS := [["Transformed", SPECIAL_TRANSFORMED], ["Disabled", SPECIAL_DISABLED]]
const SPECIAL_DEFAULT := [SPECIAL_TRANSFORMED]
## The Filters button and its popup over every filter.
var filter_menu: CardFilterMenu
## The filter row's Clear filters (it clears the search too). Dimmed and inert while there is nothing to clear (can_clear()).
var clear_button: CardFilterMenu.ClearButton
## The popup's Type rings (Type name -> chip) and cost gems (COST_CHIPS order).
var type_chips: Dictionary = {}
var cost_chips: Array = []
var sort_opt: OptionButton
var scroll: SmoothScroll
## The scroll area around `scroll`.
var area: ScrollArea
var grid: CardGrid
## card id -> {cell, widget, glow, footer, pips}
var _cells: Dictionary = {}
var _summaries: Dictionary = {}
var _no_match: Control
var _empty_lib: Control
var _scroll_tw: Tween
var _built := false
## The filter row.
var _search_row: HFlowContainer
var _def_list: Array = []
var _pos: Dictionary = {}
var _hay: Dictionary = {}
var _transform_only: Dictionary = {}
var _disabled: Dictionary = {}
var _shown: Dictionary = {}
var _sorted_mode: String = ""
var _last_search_ms: int = -100000
var _search_timer: Timer
## The card the arrow keys last moved to while no selection glow is drawn (it wears the hover look).
var _kb_id: int = -1


func _init(sortable: bool = false, footer_px: int = 0) -> void:
	with_sort = sortable
	footer_h = footer_px
	# The scrolling grid's clip edge FILTER_GAP under the row (its HOVER_ROOM is inside the clip).
	add_theme_constant_override("separation", FILTER_GAP + HOVER_ROOM)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	if not _built:
		build()
	if pips_mode != "":
		CardCollection.events().changed.connect(_on_collection_changed)
		GemBank.events().changed.connect(_on_gems_changed, CONNECT_DEFERRED)


## The purse changed: the locked cards' prices turn ember red when it falls short.
func _on_gems_changed() -> void:
	for id in _cells:
		var own: CardOwnFoot = _cells[id].get("own")
		if own != null and own.price_shown():
			own.price.sync_afford()


func _exit_tree() -> void:
	if CardCollection.events().changed.is_connected(_on_collection_changed):
		CardCollection.events().changed.disconnect(_on_collection_changed)
	if GemBank.events().changed.is_connected(_on_gems_changed):
		GemBank.events().changed.disconnect(_on_gems_changed)


## The collection changed: the cells follow on the next frame (a purchase made here animates its own cell first).
func _on_collection_changed() -> void:
	if not is_inside_tree() or _ownership_queued:
		return
	_ownership_queued = true
	_sync_ownership.call_deferred()


var _ownership_queued := false


func _sync_ownership() -> void:
	_ownership_queued = false
	if not is_inside_tree():
		return
	if pips_mode == "owned":
		for id in _cells:
			sync_owned(int(id))
	ownership_changed.emit()


## Builds the filter row and one cell per catalogue card (once; filters only park cells).
func build() -> void:
	if _built:
		return
	_built = true
	CardDB.ensure_loaded()
	_def_list = _defs()
	for i in _def_list.size():
		var d: Dictionary = _def_list[i]
		_pos[int(d["id"])] = i
		_hay[int(d["id"])] = CardQuery.search_text(d)
		if CardQuery.is_transform_only(int(d["id"])):
			_transform_only[int(d["id"])] = true
		if CardDB.is_disabled(int(d["id"])):
			_disabled[int(d["id"])] = true
	_build_filters()
	var stack := Control.new()
	stack.name = "GridStack"
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(stack)
	grid = CardGrid.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.fit_cols = fit_columns
	grid.extra_h = CELL_PAD * 2 + footer_h
	grid.card_size_changed.connect(_on_card_size)
	area = ScrollArea.new()
	area.name = "GridArea"
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.offset_top = -HOVER_ROOM   # room over the top row for a hovered card
	area.offset_left = -HOVER_SIDE
	stack.add_child(area)
	scroll = area.scroll
	scroll.theme = CollectionUi.scroll_theme()
	grid.fit_scroll = scroll
	var m := MarginContainer.new()
	m.name = "GridPad"
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_top", HOVER_ROOM)
	m.add_theme_constant_override("margin_left", HOVER_SIDE)
	grid.fit_inset = HOVER_SIDE
	m.add_theme_constant_override("margin_bottom", scroll_pad)
	m.add_child(grid)
	scroll.add_child(m)
	for d in _def_list:
		grid.add_child(_make_cell(d))
		_shown[int(d["id"])] = true
	_sorted_mode = "index"
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(cc)
	_no_match = CollectionUi.empty_state("search", "No cards match", "Clear filters", clear_filters)
	cc.add_child(_no_match)
	_empty_lib = CollectionUi.empty_state("layers", "The card library is empty")
	cc.add_child(_empty_lib)
	refresh()


## The Sort box's entries ([label, key]): SORT_OPTIONS, then Quantity where the grid shows ownership (pips_mode).
func sort_options() -> Array:
	var out: Array = SORT_OPTIONS.duplicate()
	if pips_mode != "":
		out.append(SORT_QUANTITY)
	return out


## The card defs this browser shows: every collectible card (with include_transform_only, every card:
## the transformation-only forms in their sheet-index place), or (with a `pool`) the pool's cards in
## catalogue order, followed by any pool card outside the catalogue (Extra Deck forms).
func _defs() -> Array:
	if _built and not _def_list.is_empty():
		return _def_list
	if pool.is_empty():
		if lists_transform_only():
			var every := CardDB.all()
			every.sort_custom(func(a, b): return CardDB.catalogue_before(a, b))
			return every
		return CardDB.collectible()
	var want := {}
	for id in pool:
		want[int(id)] = true
	var out: Array = []
	for d in CardDB.collectible():
		if want.has(int(d["id"])):
			out.append(d)
			want.erase(int(d["id"]))
	for id in want:
		if CardDB.has(int(id)):
			out.append(CardDB.get_def(int(id)))
	return out


# ------------------------------------------------------------ public API

## Sets the search text and refreshes (at once: no throttle).
func set_query(text: String) -> void:
	search.text = text
	if search is GiltSearch:
		(search as GiltSearch).refont()
	refresh()


## True when this browser starts (and clears back to) the Basic Units hidden (hide_basics, no pool).
func hides_basics() -> bool:
	return hide_basics and pool.is_empty()


## The category filter's default ticks: every category key but BASIC_CATEGORY while hides_basics(), else null
## (every category).
func category_defaults() -> Variant:
	if not hides_basics():
		return null
	var out: Array = []
	for k in UIStyle.CATEGORY_NAMES:
		if String(k) != BASIC_CATEGORY:
			out.append(String(k))
	return out


## True when this browser holds the transformation-only forms (include_transform_only, no pool).
func lists_transform_only() -> bool:
	return pool.is_empty() and include_transform_only


## Clear filters (the filter row's button, the no-match state's): empties the search and puts every filter back
## on its default ticks (all ticked; Transformed alone; every category but Basic Units while hides_basics()).
## The sort stays as the player set it.
func clear_filters() -> void:
	search.text = ""
	if search is GiltSearch:
		(search as GiltSearch).refont()
	for f in _filters().values():
		(f as CardFilter).reset()
	refresh()


## True when Clear filters has something to clear: a filter in use or text in the search field.
func can_clear() -> bool:
	return active_filter_count() > 0 or (search != null and search.text != "")


## Number of filters away from their defaults (the Filters button's badge).
func active_filter_count() -> int:
	return filter_menu.active_count() if filter_menu != null else 0


## Opens or closes the Filters popup.
func set_filters_open(on: bool) -> void:
	if filter_menu != null:
		filter_menu.set_open(on)


## True while the Filters popup is open.
func filters_open() -> bool:
	return filter_menu != null and filter_menu.is_open()


## The filters by key: "category", "type", "race", "cost", and "special" when the browser has it.
func _filters() -> Dictionary:
	if cat_filter == null:
		return {}
	var out := {"category": cat_filter, "type": type_filter, "race": race_filter, "cost": cost_filter}
	if special_filter != null:
		out["special"] = special_filter
	return out


## Ticks exactly `values` in filter `key` ("category", "type", "race", "cost" or "special"; values as
## in matches(): category keys, Type / Race names, cost specs; SPECIAL_* for "special") and refreshes.
## [] ticks nothing (no card passes a value filter); reset_filter() ticks the defaults again.
func set_filter(key: String, values: Array) -> void:
	var f: CardFilter = _filters().get(key)
	assert(f != null, "CardBrowser.set_filter: unknown filter '%s'" % key)
	if f == null:
		return
	f.set_values(values)
	refresh()


## Puts filter `key` back on its default ticks and refreshes.
func reset_filter(key: String) -> void:
	var f: CardFilter = _filters().get(key)
	if f == null:
		return
	f.reset()
	refresh()


## The values ticked in filter `key`, in list order (every value when all are ticked).
func filter_values(key: String) -> Array:
	var f: CardFilter = _filters().get(key)
	return [] if f == null else f.values()


## True while the transformation-only forms are listed (Transformed ticked). Without the ticks: true.
func shows_transformed() -> bool:
	return special_filter == null or special_filter.values().has(SPECIAL_TRANSFORMED)


## True while the disabled cards are listed (Disabled ticked). Without the ticks: true.
func shows_disabled() -> bool:
	return special_filter == null or special_filter.values().has(SPECIAL_DISABLED)


func _select_default_sort() -> void:
	if sort_opt == null:
		return
	for i in sort_opt.item_count:
		if String(sort_opt.get_item_metadata(i)) == default_sort:
			sort_opt.select(i)


## Number of cards currently shown (passing the search and filters).
func visible_count() -> int:
	var n := 0
	for id in _shown:
		if _shown[id]:
			n += 1
	return n


## True while card `id` passes the search and filters (its cell is in the grid's flow).
func is_shown(id: int) -> bool:
	return bool(_shown.get(id, false))


## Ids of the shown cards in on-screen order.
func visible_ids() -> Array:
	var out := []
	for grid_cell in grid.get_children():
		var id := int(grid_cell.get_meta("card_id", -1))
		if _shown.get(id, false):
			out.append(id)
	return out


## The card widget of card `id` (null when absent).
func cell_widget(id: int) -> CardWidget:
	return _cells[id]["widget"] if _cells.has(id) else null


## The grid cell of card `id` (null when absent).
func cell(id: int) -> Control:
	return _cells[id]["cell"] if _cells.has(id) else null


## The pips line under card `id` (null without pips_mode).
func pips(id: int) -> CardPips:
	return _cells[id].get("pips") if _cells.has(id) else null


## The footer line (label and buy chip) under card `id` (null without pips_mode).
func own_foot(id: int) -> CardOwnFoot:
	return _cells[id].get("own") if _cells.has(id) else null


## Card `id`'s cell as owned now ("owned" pips: the Collection): the lock and the count line. The deck builder
## keeps its own cells ("deck" pips: DeckBuilder._update_cell).
func sync_owned(id: int, animate: bool = false) -> void:
	var foot := own_foot(id)
	if foot == null or pips_mode != "owned":
		return
	var w := cell_widget(id)
	if CardQuery.is_transform_only(id):
		foot.pips.set_form()
		foot.set_state(false, false)
		return
	var free := CardCollection.is_free(id)
	if free:
		foot.pips.set_free()
	else:
		foot.pips.set_owned(CardCollection.owned_count(id))
	foot.set_state(OwnershipUi.is_locked(id), not free and CardDB.is_collectible(id), id)
	OwnershipUi.set_locked(w, OwnershipUi.is_locked(id), animate)


## True while card `id` wears the selection glow (never in a grid that shows none: show_selection()).
func is_selected_cell(id: int) -> bool:
	return _cells.has(id) and (_cells[id]["glow"] as SelGlow).selected and show_selection()


## True when the selected card wears the warm selection glow: in a browser without pips (a pick list: the Add a card
## reward). The collection grids cannot select.
func show_selection() -> bool:
	return pips_mode == ""


## Selects card `id` (the warm selection glow where one is drawn). `notify` emits card_selected.
func select(id: int, notify: bool = true) -> void:
	if _cells.has(selected_id):
		var og: SelGlow = _cells[selected_id]["glow"]
		og.selected = false
		og.sync()
	selected_id = id
	if _cells.has(id) and show_selection():
		var g: SelGlow = _cells[id]["glow"]
		g.selected = true
		g.sync()
	if notify:
		card_selected.emit(id)


## Brings card `id` into view: glides the scroll view.
func reveal(id: int) -> void:
	if not _cells.has(id) or not is_shown(id):
		return   # a parked (filtered-out) cell has no place in the view
	var c: Control = _cells[id]["cell"]
	# The cell's place in the scroll content (the grid sits HOVER_ROOM down in it); the room over the
	# cell is brought into view with it, so its hover lift is never clipped.
	var top := maxf(0.0, grid.position.y + c.position.y - HOVER_ROOM)
	var bottom := grid.position.y + c.position.y + c.size.y
	var view_h := scroll.size.y
	var cur := float(scroll.scroll_vertical)
	var to := cur
	if top < cur:
		to = top
	elif bottom > cur + view_h:
		to = bottom - view_h
	if is_equal_approx(to, cur):
		return
	if UIStyle.reduce_motion or not is_inside_tree():
		if _scroll_tw != null:
			_scroll_tw.kill()
		scroll.scroll_vertical = int(to)
		return
	_scroll_tw = UIStyle.retween(self, _scroll_tw)
	_scroll_tw.tween_property(scroll, "scroll_vertical", int(to), UIStyle.dur(SCROLL_TIME)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Moves the selection `step` visible cards (keyboard navigation); returns the new id. Without a
## selection glow the card moved to wears the hover look (lift and glow) until the pointer takes over.
func move_selection(step: int) -> int:
	var ids := visible_ids()
	if ids.is_empty():
		return -1
	var at := ids.find(selected_id)
	var to := 0 if at < 0 else clampi(at + step, 0, ids.size() - 1)
	select(int(ids[to]))
	reveal(int(ids[to]))
	if not show_selection():
		_set_kb_focus(int(ids[to]))
	return int(ids[to])


## The card the arrow keys rest on (-1 when the pointer took over or a glow marks the selection).
func keyboard_focus() -> int:
	return _kb_id


func _set_kb_focus(id: int) -> void:
	if id == _kb_id:
		return
	var old := cell_widget(_kb_id)
	if old != null:
		old.hovered = false
		if not old.pointer_inside():
			old.ease_hover(false)
	_kb_id = id
	var w := cell_widget(id)
	if w != null:
		w.hovered = true
		w.ease_hover(true, HOVER_K, HOVER_RISE)


## Number of grid columns at the current width.
func columns() -> int:
	return grid.columns() if grid != null else 1


## Re-applies search, filters and sort. Only cells whose state changes are touched: a filtered-out
## cell is parked by the grid (still drawn once, off screen), never hidden, so bringing it back costs
## no redraw.
func refresh() -> void:
	if search == null:
		return
	if _search_timer != null:
		_search_timer.stop()
	var blocked := false
	for f in [cat_filter, type_filter, race_filter, cost_filter]:
		if (f as CardFilter).none_ticked():
			blocked = true
	var cat := cat_filter.active_values()
	var type := type_filter.active_values()
	var race := race_filter.active_values()
	var cost := cost_filter.active_values()
	var forms_on := shows_transformed()
	var disabled_on := shows_disabled()
	var words := search.text.strip_edges().to_lower().split(" ", false)
	var n := 0
	for d in _def_list:
		var id := int(d["id"])
		var shows := not blocked and (forms_on or not _transform_only.has(id)) and (disabled_on or not _disabled.has(id)) \
			and CardQuery.matches(d, "", cat, type, race, cost) and (words.is_empty() or CardQuery.words_match(String(_hay[id]), words))
		if shows != bool(_shown.get(id, false)):
			_shown[id] = shows
			var c: Dictionary = _cells[id]
			grid.set_shown(c["cell"], shows)
			var w: CardWidget = c["widget"]
			if not shows and w.lift_k > 1.0:
				w.ease_hover(false)   # parked under the pointer: no lift left on it when it returns
		if shows:
			n += 1
	_apply_sort()
	_no_match.visible = n == 0 and not _cells.is_empty()
	_empty_lib.visible = _cells.is_empty()
	_sync_controls()


# ------------------------------------------------------------ construction

## The card size the grid's cells hold now (CARD_W x CARD_H unless fit_columns sizes them).
func card_size() -> Vector2:
	return grid.card_size() if grid != null else Vector2(CARD_W, CARD_H)


## The grid laid its cells out at a new card size: every cell follows (CardGrid.Cell).
func _on_card_size(cs: Vector2) -> void:
	for id in _cells:
		var c: CardGrid.Cell = _cells[id]["cell"]
		c.set_card_size(cs)


func _build_filters() -> void:
	search = GiltSearch.new("Search cards…", 224.0)
	search.name = "Search"
	search.text_changed.connect(func(_t):
		_sync_clear()   # the Clear button wakes with the first letter, not the throttled refresh
		_on_search_typed())
	_search_timer = Timer.new()
	_search_timer.one_shot = true
	_search_timer.timeout.connect(_search_now)
	add_child(_search_timer)
	# The filters: the Filters popup is their control.
	var cats: Array = []
	for k in UIStyle.CATEGORY_NAMES:
		cats.append([UIStyle.CATEGORY_NAMES[k], k])
	cat_filter = CardFilter.new(cats, category_defaults())
	type_filter = CardFilter.new(_pairs(CardDB.ELEMENTS))
	race_filter = CardFilter.new(_pairs(CardDB.RACES))
	cost_filter = CardFilter.new(COST_OPTIONS)
	if lists_transform_only():
		special_filter = CardFilter.new(SPECIAL_OPTIONS, SPECIAL_DEFAULT)
	# The row: the search field, the Filters button and Clear filters at the left, Sort at the right.
	_search_row = HFlowContainer.new()
	_search_row.name = "SearchRow"
	_search_row.add_theme_constant_override("h_separation", 14)
	_search_row.add_theme_constant_override("v_separation", 10)
	# Indented by the cells' padding: the row lines up with the cards, not their cells.
	var indent := MarginContainer.new()
	indent.name = "FilterRow"
	indent.add_theme_constant_override("margin_left", CELL_PAD)
	indent.add_theme_constant_override("margin_right", CELL_PAD)
	var line := HBoxContainer.new()
	line.name = "FilterLine"
	line.add_theme_constant_override("separation", 14)
	_search_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_search_row)
	indent.add_child(line)
	add_child(indent)
	if with_sort:
		var opts := sort_options()
		sort_opt = sort_box(opts.map(func(c): return c[0]))
		for i in opts.size():
			sort_opt.set_item_metadata(i, opts[i][1])
		_select_default_sort()
		sort_opt.item_selected.connect(func(_i): refresh())
		line.add_child(sort_opt)
	_search_row.add_child(search)
	filter_menu = CardFilterMenu.new(_filters())
	filter_menu.changed.connect(refresh)
	type_chips = filter_menu.type_chips
	cost_chips = filter_menu.cost_chips
	_search_row.add_child(filter_menu)
	clear_button = CardFilterMenu.ClearButton.new()
	clear_button.pressed.connect(clear_filters)
	_search_row.add_child(clear_button)


## The house Sort box (named "Sort"): `labels` in order, FILTER_H tall, the sort glyph before the order in use. The
## card lists and the Decks page share it.
static func sort_box(labels: Array) -> OptionButton:
	var o := OptionButton.new()
	o.name = "Sort"
	for l in labels:
		o.add_item(String(l))
	o.custom_minimum_size = Vector2(SORT_W, FILTER_H)
	CollectionUi.style_option(o)
	_style_sort(o)
	o.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return o


## The Filters and Clear filters face (Cormorant italic 16, parchment) after a small sort glyph (SortGlyph) at their icon's
## place, so the row's three boxes read alike.
static func _style_sort(o: OptionButton) -> void:
	o.add_theme_font_override("font", Gilt.label_font(0.5))
	o.add_theme_font_size_override("font_size", 16)
	for st in ["normal", "disabled", "focus", "hover", "pressed", "hover_pressed"]:
		var sb := o.get_theme_stylebox(st).duplicate() as StyleBoxFlat
		if sb == null:
			continue
		sb.content_margin_left = SortGlyph.TEXT_X
		o.add_theme_stylebox_override(st, sb)
	var g := SortGlyph.new()
	g.name = "SortGlyph"
	o.add_child(g, false, Node.INTERNAL_MODE_FRONT)
	o.mouse_entered.connect(func(): g.hot = true; g.queue_redraw())
	o.mouse_exited.connect(func(): g.hot = false; g.queue_redraw())


## The Sort box's glyph (Lucide arrow-down-up, drawn: the Gilt icon set has none): two thin gold arrows, one down and
## one up, 16 px at the place the Filters and Clear filters icons take (x 14, centred), brighter on hover.
class SortGlyph extends Control:
	## Where the box's text starts (the Filters button's: 14 + 16 + 9).
	const TEXT_X := 39
	const PX := 16.0
	var hot := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2(14, 12)
		size = Vector2(PX, PX)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PARENTED or what == NOTIFICATION_RESIZED:
			var p := get_parent() as Control
			if p != null and not p.resized.is_connected(_place):
				p.resized.connect(_place)
			_place()

	func _place() -> void:
		var p := get_parent() as Control
		if p != null:
			position = Vector2(14, roundf((p.size.y - PX) / 2.0))

	func _draw() -> void:
		# Lucide arrow-down-up on its 24 grid, stroke 2 (the filter icon's weight at 16 px).
		var k := PX / 24.0
		var w := 2.0 * k
		var c := Gilt.GOLD_L if hot else Gilt.GOLD
		var pts := [
			[Vector2(7, 4), Vector2(7, 20)], [Vector2(3, 16), Vector2(7, 20)], [Vector2(7, 20), Vector2(11, 16)],
			[Vector2(17, 20), Vector2(17, 4)], [Vector2(13, 8), Vector2(17, 4)], [Vector2(17, 4), Vector2(21, 8)],
		]
		for seg in pts:
			draw_line(seg[0] * k, seg[1] * k, c, w, true)
		for q in [Vector2(7, 4), Vector2(7, 20), Vector2(3, 16), Vector2(11, 16), Vector2(17, 20), Vector2(17, 4), Vector2(13, 8), Vector2(21, 8)]:
			draw_circle(q * k, w / 2.0, c, true, -1.0, true)   # round caps and joins


## Puts the Filters popup in step with the models (after a change in code or a reset).
func _sync_controls() -> void:
	if filter_menu != null:
		filter_menu.sync()
	_sync_clear()


## Wakes or dims Clear filters (can_clear()).
func _sync_clear() -> void:
	if clear_button != null:
		clear_button.set_live(can_clear())


func _on_search_typed() -> void:
	var since := Time.get_ticks_msec() - _last_search_ms
	if since >= SEARCH_THROTTLE_MS or not is_inside_tree():
		_search_now()
		return
	if _search_timer.is_stopped():
		_search_timer.start(float(SEARCH_THROTTLE_MS - since) / 1000.0)


func _search_now() -> void:
	_last_search_ms = Time.get_ticks_msec()
	refresh()


## True while a typed search waits for its throttled refresh.
func search_pending() -> bool:
	return _search_timer != null and not _search_timer.is_stopped()


static func _pairs(items: Array) -> Array:
	return items.map(func(it): return [String(it), String(it)])


func _sel(o: OptionButton) -> String:
	return String(o.get_item_metadata(o.selected)) if o != null and o.selected >= 0 else ""


func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


## Greys card widget `w` of a disabled card (CardDB.is_disabled) and lays a thin "DISABLED"
## band across it. Used by the grids and the deck rows' previews.
static func mark_disabled(w: CardWidget) -> void:
	if w.get_node_or_null("DisabledBand") != null:
		return
	w.modulate = Color(0.62, 0.62, 0.62, 0.92)
	var band := DisabledBand.new()
	band.name = "DisabledBand"
	band.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	band.offset_top = -13
	band.offset_bottom = 13
	w.add_child(band)


## The ember band of a disabled card.
class DisabledBand extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.05, 0.035, 0.03, 0.88))
		var e := Color(Gilt.BAD, 0.85)
		GiltDraw.hline(self, Vector2(0, 0.5), Vector2(size.x, 0.5), Color(e, 0.0), e)
		GiltDraw.hline(self, Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), e, Color(e, 0.0))
		var f := Gilt.heading_font(3.0)
		var fs := clampi(int(size.y * 0.46), 9, 14)
		GiltDraw.text_centered(self, f, r, "DISABLED", fs, Gilt.BAD, 0.6)


func _make_cell(d: Dictionary) -> Control:
	var id := int(d["id"])
	var sm := _summary(id)
	var c := CardGrid.Cell.new()
	c.set_meta("card_id", id)
	c.footer_h = footer_h
	# A fit grid sizes its cells itself (no minimum: they may shrink below CARD_W).
	if fit_columns <= 0:
		c.custom_minimum_size = Vector2(CELL_W, CELL_PAD * 2 + CARD_H + footer_h)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var glow := SelGlow.new()
	c.glow = glow
	c.add_child(glow)
	var w := CardWidget.new().setup(MatchView.summary_view(sm), "mini")
	w.flip_on_hover = true
	w.pressed.connect(func(_w): _on_click(id))
	w.right_pressed.connect(func(_w): card_inspected.emit(id))
	w.mouse_entered.connect(func():
		if _kb_id != -1 and _kb_id != id:
			_set_kb_focus(-1)   # the pointer takes over from the arrow keys
		w.ease_hover(true, HOVER_K, HOVER_RISE)
		card_hovered.emit(id))
	w.mouse_exited.connect(func():
		if _kb_id != id:
			w.ease_hover(false))
	w.hover_sound = true
	c.widget = w
	c.add_child(w)
	if CardDB.is_disabled(id):
		mark_disabled(w)
	var foot: Control = null
	var pp: CardPips = null
	var own: CardOwnFoot = null
	if footer_h > 0:
		foot = Control.new()
		foot.name = "Footer"
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.footer = foot
		c.add_child(foot)
		if pips_mode != "":
			own = CardOwnFoot.new()
			own.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			foot.add_child(own)
			pp = own.pips
			var free := CardCollection.is_free(id)
			if CardQuery.is_transform_only(id):
				pp.set_form()
				own.set_state(false, false)
			elif pips_mode == "deck":
				pp.set_in_deck(0, CardCollection.owned_count(id), free)
				own.set_state(OwnershipUi.is_locked(id), not free and CardDB.is_collectible(id), id)
			elif free:
				pp.set_free()
				own.set_state(false, false)
			else:
				pp.set_owned(CardCollection.owned_count(id))
				own.set_state(OwnershipUi.is_locked(id), CardDB.is_collectible(id), id)
			if OwnershipUi.is_locked(id):
				OwnershipUi.set_locked(w, true)
	c.set_card_size(Vector2(CARD_W, CARD_H) if fit_columns <= 0 else grid.card_size())
	_cells[id] = {"cell": c, "widget": w, "glow": glow, "footer": foot, "pips": pp, "own": own}
	return c


func _on_click(id: int) -> void:
	if DevCardReset.try_click(id, self):
		return   # dev build, backtick held: the card was reset; no buy, customise, add or select
	if not click_selects:
		card_clicked.emit(id)   # the owner acts (the Collection: buy or customise); nothing is selected
		return
	if id != selected_id and click_sound:
		Sfx.play("select", -4.0, 0.03)
	select(id)
	UIStyle.pop(cell_widget(id), 0.96, 0.16)
	card_clicked.emit(id)


## Puts the grid's cells in the selected sort's order; nothing to do while the sort is unchanged. Quantity re-sorts at
## every refresh (a search, a filter, the sort chosen again) with the copies owned then; a purchase alone leaves the
## cards where they are, so the card just bought does not jump away from the pointer.
func _apply_sort() -> void:
	var mode := _sel(sort_opt) if sort_opt != null else ""
	if mode == "":
		mode = "index"
	if mode == _sorted_mode and mode != SORT_QUANTITY[1]:
		return
	_sorted_mode = mode
	var defs := _def_list.duplicate()
	if mode == SORT_QUANTITY[1]:
		var have := {}
		for c in CardCollection.all_copies():   # one pass (owned_count per card would rescan every copy)
			have[int(c["id"])] = int(have.get(int(c["id"]), 0)) + 1
		var owned := {}
		for d in defs:
			owned[int(d["id"])] = int(have.get(CardDB.current_id(int(d["id"])), 0))
		defs.sort_custom(func(a, b): return CardQuery.quantity_before(a, b, owned, _pos))
	elif mode != "index":
		defs.sort_custom(func(a, b): return CardQuery.sort_before(a, b, mode, _pos))
	for i in defs.size():
		var c: Control = _cells[int(defs[i]["id"])]["cell"]
		if c.get_index() != i:
			grid.move_child(c, i)


## Arrow keys move the selection, Enter activates it (never while typing or under a modal).
func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or not is_visible_in_tree() or CardInspector.open_count() > 0:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if KeyBinds.is_accept(ke, true):
		if selected_id >= 0 and not ke.echo and not EnterKey.button_has_key():
			card_activated.emit(selected_id)
			get_viewport().set_input_as_handled()
		return
	var step := 0
	match ke.keycode:
		KEY_LEFT: step = -1
		KEY_RIGHT: step = 1
		KEY_UP: step = -columns()
		KEY_DOWN: step = columns()
		KEY_I:
			# Keyboard inspect (the right-click's Card Details) for the arrow keys' card.
			if selected_id >= 0 and not ke.echo and not ke.is_command_or_control_pressed():
				card_inspected.emit(selected_id)
				get_viewport().set_input_as_handled()
			return
		_:
			return
	move_selection(step)
	get_viewport().set_input_as_handled()


## The selection glow round a grid card at its resting rect: the card's own thin bright halo (CardOverlays.halo) in the
## selection's pale gold. It sits outside the card, so it shows behind it.
class SelGlow extends Control:
	var selected := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func sync() -> void:
		visible = selected
		queue_redraw()

	func _draw() -> void:
		CardOverlays.halo(self, Rect2(Vector2.ZERO, size), GiltCardFace.radius_for(size.x), CardOverlays.SELECT_HALO, 1.0)
