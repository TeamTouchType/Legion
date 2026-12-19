class_name CardBrowser
extends VBoxContainer
## Shared card browsing component (F14; Gilt redesign, owner 5 Dec 2026, card-list.png / deck-builder.png;
## owner feedback 6 Dec 2026, D1-D8): the filter row (Sort, the search field, the Filters button whose popup
## holds every filter as a graphic, Clear filters) over a grid of Gilt cards that flip to their rules on hover. Used
## by the Collection (card list), the deck builder and the Add a card reward. Browsing only: it never edits
## a deck. Owners listen to its signals and decorate cells through `footer(id)` / `pips(id)` /
## `set_marked(id, on)`.
##
## Input (no drag and drop): hover lifts a card, flips it to its rules back and emits `card_hovered`;
## left-click selects it and emits `card_clicked` (with `click_selects` off it selects nothing and only emits
## `card_clicked`: the Collection, where a click buys a locked card or customises an owned one, owner 11 Dec 2026);
## right-click asks for inspection (`card_inspected`). With no text field focused, the arrow keys move the selection
## through the visible cards, Enter emits `card_activated` and I emits `card_inspected` (keyboard inspect).
## The selection glow is drawn only where a card is picked (the Add a card reward): the collection grids
## (`pips_mode` set) show none (D5 / D7); there the arrow keys' card wears the hover look instead.
##
## The grid scrolls (the Collection) or, with `paged_rows` > 0, shows pages of that many rows with a pager
## under it (the deck builder, as its design). With `fit_columns` > 0 (a paged grid: 4) the cells grow to
## fill the grid's width in that many columns (and, paged, its height in `paged_rows` rows), keeping the
## card's GiltCardFace.ASPECT (D5 / D8). Filtering only parks cells (CardGrid): no card is rebuilt or
## redrawn, so ~235 Gilt cards filter and search at once (playtest 2 Dec 2026).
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
## The visible set changed (search, filter or sort).
signal filters_changed
## The page shown changed (paged grids).
signal page_changed(page: int)
## The player's collection changed (a copy bought or won anywhere): the owner refreshes its cells' counts. The
## Collection's own grid ("owned" pips) refreshes itself.
signal ownership_changed

## Playtest 2 Dec 2026 ("the card list sometimes lags on the search"): typing in the search field
## refreshes at once, then at most once per SEARCH_THROTTLE_MS while keys keep coming (the last
## keystroke always lands).
const SEARCH_THROTTLE_MS := 120

## Off when the owner plays its own sound for a click (the deck builder's add sound).
var click_sound: bool = true

## The grid card (card-list.png's 206.3 wide, the Gilt card's 2:3; E2 (owner, 7 Dec 2026): cards a bit taller,
## 2:3, 291 px tall before) and the room around it for the
## hover lift and glow (the Collection fits six columns of larger cards to its width, CardListScreen.COLUMNS;
## the Add a card reward keeps this size, READABLE_W; the deck builder four). Cards are 20 px apart (the
## cells overhang them by CELL_PAD each side).
const CARD_W := 206
const CARD_H := 309
const CELL_PAD := 10
const CELL_W := CARD_W + CELL_PAD * 2
## A paged grid's columns when the owner sets no fit_columns (deck-builder.png: 4 x 2 = 8 a page).
const PAGE_COLS := 4
## Extra gap between cells (the cells' own padding makes the 20 px gutters both ways).
const GRID_MIN_GAP := 0
const ROW_GAP := 0
## Height of the pips line under each card (owners pass it as `footer_px`): 10 px gap + the line.
const FOOT_H := 30
## Search field and filter control heights (the designs' 40 px boxes).
const SEARCH_H := 40.0
const FILTER_H := 40.0
## Seconds a keyboard / programmatic scroll takes to glide a card into view.
const SCROLL_TIME := 0.22
## Hover lift of a grid card (scale, rise in px).
const HOVER_K := 1.03
const HOVER_RISE := 4.0
## Owner CO1 (7 Dec 2026, "hovering a card in the top row overflows the grid and is clipped"): the scroll
## view starts this many px above the grid (in the gap under the filter row) and the grid sits this far
## down inside it, so the cards rest where they did while a hovered top-row card (its lift, growth and
## halo, ~16 px over its cell) stays inside the clip.
const HOVER_ROOM := 18
## Owner, 10 Dec 2026 (b) #40 ("the search box, filters and sort should be vertically centred in their space at the
## top of the screen, they are touching the bottom edge"): the gap from the filter row down to the scrolling grid's
## clip edge, the same as the gap from the top bar down to the row (CollectionUi.TOP - GiltTopBar.H), so a scrolled
## grid never runs up against the row. The cards rest HOVER_ROOM + CELL_PAD under that edge.
const FILTER_GAP := 20
## The same room at the grid's left edge (the first column's hover growth and halo reach ~2 px past its cell).
const HOVER_SIDE := 8
## Owner G8 (7 Dec 2026): the smallest card width of a big card list (the Add a card reward's grid card,
## the size the owner called right): the card's rules back stays readable. Lists scroll rather than
## shrink their cards below it (PileBrowser, the deck views).
const READABLE_W := float(CARD_W)
## The selection glow's old colour (card-list.png #E8B45Acc); the glow is now the card's thin halo.
const SELECT_GLOW := Color(0.91, 0.706, 0.353, 0.8)

## The cost filter's values ([label, value]), one per cost gem of the Filters popup (owner B1, 7 Dec 2026:
## 0 to 4 and Fusion, no "4+"; the highest cost on any card is 4). "ap:N" is the card's cost NUMBER N, whatever
## pays it (AP, Arcane runes or Spirit): an Arcane or Spirit card counts as its number. "kind:fusion" is the
## Fusion units (no number cost). The gems cover the whole model: every gem lit = every value ticked = any cost.
const COST_OPTIONS := [
	["Cost 0", "ap:0"], ["Cost 1", "ap:1"], ["Cost 2", "ap:2"], ["Cost 3", "ap:3"], ["Cost 4", "ap:4"],
	["Fusion", "kind:fusion"],
]
## The Fusion cost gem's label (COST_CHIPS): drawn as the card's Fusion gem, no number.
const FUSION_COST := "Fusion"
## The Type chips' order (card-list.png: Fire first).
const TYPE_ORDER := ["Fire", "Water", "Earth", "Lightning", "Light", "Dark", "Physical"]
## The cost gems of the Filters popup: [label, cost values] (owner B1: a plain "4", and the Fusion gem).
const COST_CHIPS := [["0", ["ap:0"]], ["1", ["ap:1"]], ["2", ["ap:2"]], ["3", ["ap:3"]], ["4", ["ap:4"]],
	[FUSION_COST, ["kind:fusion"]]]
## The sheet-index entry: "Default" (owner, 10 Dec 2026 (b) #43: "the default sort option should be called Default, not
## Sort"; it read "Sort" from FB-3 of 3 Dec 2026, which had renamed "catalog order").
const SORT_OPTIONS := [["Default", "index"], ["Name", "name"], ["Cost", "cost"], ["Highest ATK", "atk"], ["Highest DEF", "def"]]
## Owner, 14 Dec 2026 (#4: "add sort for quantity on card list"): copies owned, most first, ties in the Default order.
## Offered where the grid shows ownership (pips_mode: the card list and the deck builder), after the others.
const SORT_QUANTITY := ["Quantity", "qty"]
## The Sort box's least width (it widens to its longest entry).
const SORT_W := 124.0

## Height reserved under each card for the owner's footer content (0 = none).
var footer_h: int = 0
## Offer the sort selector (the Collection and, owner 9 Dec 2026 batch 4, the deck builder).
var with_sort: bool = false
## P batch B8: the sort the selector starts on (a SORT_OPTIONS key; set before build()). Clear filters leaves the
## sort as the player set it (owner, 9 Dec 2026, batch 4: it clears the filters and the search).
var default_sort: String = "index"
## Currently selected card id (-1 = none).
var selected_id: int = -1
## Rewards v2 (24 Nov): when not empty, only these card ids are browsable (the Add a card reward's
## pool); set before build(). Empty: every collectible card.
var pool: Array = []
## Playtest 2 Dec 2026 (owner: "Card list should show transformed cards but mark them"): also hold
## the transformation-only forms in their sheet-index place and offer the Transformed / Disabled marks
## (special_filter). Owner D3 (6 Dec 2026): a form looks like every other card (no dark tint or frame);
## its footer reads "Transformed" by the Transform blossom. Set before build().
var include_transform_only: bool = false
## "owned" (the Collection: owned pips) or "deck" (the deck builder: copies in the deck) puts a CardOwnFoot
## line in every cell's footer (needs footer_h): the CardPips label, or a locked card's gem price; "" leaves the
## footers to the owner. Owner, 10 Dec 2026 (evening): in these grids a card with no copy owned is locked
## (OwnershipUi: dimmed, the lock badge; still inspectable); owner, 11 Dec 2026: a click on it buys it
## (the owner screen buys a locked card on `card_clicked`). Set before build().
var pips_mode: String = ""
## Rows per page; 0 scrolls the whole grid instead (set before build()).
var paged_rows: int = 0
## Strength of the selection glow (where one is drawn, see show_selection()).
var select_glow: float = 1.0
## Whether the selection wears its glow: SELECTION_AUTO draws it only in a browser without pips (a pick
## list: the Add a card reward); the collection grids (pips_mode set: the Collection, the deck builder)
## cannot select (owner D5 / D7, 6 Dec 2026). SELECTION_ON / SELECTION_OFF force it.
var selection_glow: int = SELECTION_AUTO
const SELECTION_AUTO := 0
const SELECTION_ON := 1
const SELECTION_OFF := 2
## Owner D1 (7 Dec 2026, third list: "Hide basic filter by default"): on, the browser starts with the Basic Units
## hidden (the Collection, the deck builder): its category filter's defaults are every category but
## BASIC_CATEGORY. The Filters popup's Basic toggle brings them back; Clear filters hides them again, and the
## default does not count as a filter in use. Ignored with a pool (the Add a card reward lists its pool whole).
## Set before build().
var hide_basics: bool = false
const BASIC_CATEGORY := "basic_unit"
## Off: a left click selects nothing (no glow, no select sound, no pulse) and only emits `card_clicked` (the
## Collection: owner, 11 Dec 2026, a locked card is bought in one click, an owned one opens its Customise Card screen).
var click_selects: bool = true
## Columns the cells grow to fill (0: fixed CARD_W cards, as many columns as fit). A paged grid without
## one takes PAGE_COLS. Set before build().
var fit_columns: int = 0
## Room (px) under the last row of a scrolling grid, so it can scroll clear of an owner's foot fade.
var scroll_pad: int = 0

var search: LineEdit
## 2026-12-03 (owner: "the filters need to be multi-select"; batch 2 FB-1 / FB-4: tick boxes, all ticked
## by default): the category, Type, Race and cost filter models. A card passes a filter when its value is
## ticked; every value ticked = no filtering, none = no card. The Filters popup (filter_menu, owner D4)
## drives them all. Set them in code with set_filter() / reset_filter().
var cat_filter: MultiFilter
var type_filter: MultiFilter
var race_filter: MultiFilter
var cost_filter: MultiFilter
## 2026-12-03 batch 2 (owner FB-5): Transformed (ticked by default) lists the transformation-only forms;
## Disabled (unticked by default) lists the cards switched off in the sheet. Only a browser that holds
## the forms has it (lists_transform_only()); null otherwise.
var special_filter: MultiFilter
const SPECIAL_TRANSFORMED := "transformed"
const SPECIAL_DISABLED := "disabled"
const SPECIAL_OPTIONS := [["Transformed", SPECIAL_TRANSFORMED], ["Disabled", SPECIAL_DISABLED]]
const SPECIAL_DEFAULT := [SPECIAL_TRANSFORMED]
const SPECIAL_BOTH_TEXT := "Transformed, Disabled"
const SPECIAL_NONE_TEXT := "Standard cards"
## The Filters button and its popup over every filter model (owner D4, 6 Dec 2026).
var filter_menu: CardFilterMenu
## The filter row's Clear filters (owner, 9 Dec 2026, batch 4: out of the popup, where Sort was; it clears the
## search too). Dimmed and inert while there is nothing to clear (can_clear()).
var clear_button: CardFilterMenu.ClearButton
## The popup's Type rings (Type name -> chip) and cost gems (COST_CHIPS order).
var type_chips: Dictionary = {}
var cost_chips: Array = []
var sort_opt: OptionButton
var scroll: SmoothScroll
## The scroll area around `scroll` (null for a paged grid).
var area: ScrollArea
var grid: CardGrid
## The pager under a paged grid (null otherwise).
var pager: Pager

## card id -> {cell, widget, glow, footer, pips}
var _cells: Dictionary = {}
var _summaries: Dictionary = {}
var _no_match: Control
var _empty_lib: Control
var _scroll_tw: Tween
var _built := false
## The filter row (set_filter_tail ends it).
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
	# The scrolling grid's clip edge FILTER_GAP under the row (its HOVER_ROOM is inside the clip): #40.
	add_theme_constant_override("separation", FILTER_GAP + HOVER_ROOM)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	if not _built:
		build()
	if pips_mode != "":
		CardCollection.events().changed.connect(_on_collection_changed)
	_gem_rev = GemBank.revision
	set_process(pips_mode != "")


## The purse the locked cards' prices were last drawn against (they turn ember red when it falls short).
var _gem_rev := -1


func _process(_dt: float) -> void:
	if GemBank.revision == _gem_rev:
		return
	_gem_rev = GemBank.revision
	for id in _cells:
		var own: CardOwnFoot = _cells[id].get("own")
		if own != null and own.price_shown():
			own.price.sync_afford()


func _exit_tree() -> void:
	if CardCollection.events().changed.is_connected(_on_collection_changed):
		CardCollection.events().changed.disconnect(_on_collection_changed)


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
		_hay[int(d["id"])] = search_text(d)
		if is_transform_only(int(d["id"])):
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
	if paged_rows > 0 and fit_columns <= 0:
		fit_columns = PAGE_COLS
	grid.fit_cols = fit_columns
	grid.extra_h = CELL_PAD * 2 + footer_h
	grid.card_size_changed.connect(_on_card_size)
	if paged_rows > 0:
		grid.page_rows = paged_rows
		grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.add_child(grid)
		grid.gui_input.connect(_on_grid_wheel)
		# CO1: no clip (the other pages' cells are parked far off screen), so a hovered card of the
		# first row lifts over the gap under the filter row instead of losing its top.
		stack.clip_contents = false
		add_theme_constant_override("separation", FILTER_GAP)   # no clip edge: the cards FILTER_GAP under the row
	else:
		area = ScrollArea.new()
		area.name = "GridArea"
		area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		area.offset_top = -HOVER_ROOM   # CO1: room over the top row for a hovered card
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
	_no_match = empty_state("No cards match", "", "Clear filters", clear_filters)
	cc.add_child(_no_match)
	_empty_lib = empty_state("The card library is empty", "", "", Callable(), "layers")
	cc.add_child(_empty_lib)
	if paged_rows > 0:
		pager = Pager.new()
		pager.name = "Pager"
		pager.page_requested.connect(set_page)
		add_child(pager)
		grid.layout_done.connect(_sync_pager)
		grid.layout_done.connect(_align_filter_row)
	refresh()


# ------------------------------------------------------------ pure logic (testable)

## True if card def `d` passes the filters. Each filter is an Array of accepted values (empty = any);
## a card passes a filter when it matches ANY of its values, and must pass EVERY filter (2026-12-03:
## multi-select). A plain String is still read as one value ("" = any). Cost values are as in
## cost_matches() ("ap:N", "ap:N+", "kind:fusion|arcane|spirit"). The search matches every word against the name, rules
## text, race, type and category name.
static func matches(d: Dictionary, query: String, category: Variant, type: Variant, race: Variant, cost: Variant) -> bool:
	var cats := _values(category)
	if not cats.is_empty() and not cats.has(String(d["category"])):
		return false
	var types := _values(type)
	if not types.is_empty() and not types.has(String(d["type"] if d["type"] != null else "")):
		return false
	var races := _values(race)
	if not races.is_empty() and not races.has(String(d["race"] if d["race"] != null else "")):
		return false
	var costs := _values(cost)
	if not costs.is_empty():
		var any := false
		for c in costs:
			if cost_matches(d, String(c)):
				any = true
				break
		if not any:
			return false
	var q := query.strip_edges().to_lower()
	if q != "":
		return words_match(search_text(d), q.split(" ", false))
	return true


## True when card def `d` has cost `spec`: "ap:N" (its cost number is N, or at least N for "ap:N+"; owner B1,
## 7 Dec 2026: an Arcane rune or Spirit cost counts as its number, not only an AP cost; a Fusion unit has
## none) or "kind:fusion|arcane|spirit" (what pays it).
static func cost_matches(d: Dictionary, spec: String) -> bool:
	var parts := spec.split(":")
	if parts.size() < 2:
		return false
	if parts[0] == "kind":
		return d["cost_kind"] == parts[1]
	if d["cost_kind"] == "fusion" or d["cost"] == null:
		return false
	if parts[1].ends_with("+"):
		return int(d["cost"]) >= int(parts[1].trim_suffix("+"))
	return int(d["cost"]) == int(parts[1])


## A filter argument as a list of values: an Array as is, a String as one value ("" = none).
static func _values(v: Variant) -> Array:
	if v is Array:
		return v
	if v is PackedStringArray:
		return Array(v)
	var s := String(v) if v != null else ""
	return [] if s == "" else [s]


## The lower-case text the search looks in for card def `d`: its name, rules text, race, type and
## category name (the browser caches it per card at build()). A transformation-only form also answers
## to "transformed" (2026-12-03).
static func search_text(d: Dictionary) -> String:
	var parts := [String(d["name"]), String(MatchView._rules_text(d)),
		String(d["race"] if d["race"] != null else ""), String(d["type"] if d["type"] != null else ""),
		String(UIStyle.CATEGORY_NAMES.get(d["category"], ""))]
	if is_transform_only(int(d["id"])):
		parts.append(TRANSFORM_ONLY_WORD)
	return " ".join(parts).to_lower()


## The search word every transformation-only form carries (search_text).
const TRANSFORM_ONLY_WORD := "transformed"


## True when every search word in `words` (lower case) occurs in `hay`.
static func words_match(hay: String, words: PackedStringArray) -> bool:
	for word in words:
		if not hay.contains(word):
			return false
	return true


## The Sort box's entries ([label, key]): SORT_OPTIONS, then Quantity where the grid shows ownership (pips_mode).
func sort_options() -> Array:
	var out: Array = SORT_OPTIONS.duplicate()
	if pips_mode != "":
		out.append(SORT_QUANTITY)
	return out


## Sort key comparison for `mode` ("index", "name", "cost", "atk", "def"; "qty" is quantity_before); ties fall back to
## catalogue order. Dynamic (null) stats and non-AP costs sort last.
static func sort_before(a: Dictionary, b: Dictionary, mode: String, index_of: Dictionary) -> bool:
	var ia: int = index_of.get(int(a["id"]), 0)
	var ib: int = index_of.get(int(b["id"]), 0)
	match mode:
		"name":
			var na := String(a["name"]).to_lower()
			var nb := String(b["name"]).to_lower()
			if na != nb:
				return na < nb
		"cost":
			return cost_before(a, b, index_of)
		"atk", "def":
			var va: float = float(a[mode]) if a.get(mode) != null else -1.0
			var vb: float = float(b[mode]) if b.get(mode) != null else -1.0
			if va != vb:
				return va > vb
	return ia < ib


## The Quantity order (#4, 14 Dec 2026): more copies owned first (`owned`: card id -> copies), ties in `index_of` order.
static func quantity_before(a: Dictionary, b: Dictionary, owned: Dictionary, index_of: Dictionary) -> bool:
	var na: int = owned.get(int(a["id"]), 0)
	var nb: int = owned.get(int(b["id"]), 0)
	if na != nb:
		return na > nb
	return int(index_of.get(int(a["id"]), 0)) < int(index_of.get(int(b["id"]), 0))


## P batch B8 (owner, 18 Nov): the cost order of card defs (or summaries with "category", "cost_kind"
## and "cost"): Basic units first, then by AP cost (Fusion / Arcane / Spirit costs last), ties in
## `index_of` order (card id -> catalogue position). Shared by the card list and the series deck viewer.
static func cost_before(a: Dictionary, b: Dictionary, index_of: Dictionary) -> bool:
	var ba := String(a.get("category", "")) == "basic_unit"
	var bb := String(b.get("category", "")) == "basic_unit"
	if ba != bb:
		return ba
	var ca: float = float(a["cost"]) if String(a.get("cost_kind", "")) == "ap" and a.get("cost") != null else 1000.0
	var cb: float = float(b["cost"]) if String(b.get("cost_kind", "")) == "ap" and b.get("cost") != null else 1000.0
	if ca != cb:
		return ca < cb
	var ia: int = index_of.get(int(a["id"]), 1 << 30)
	var ib: int = index_of.get(int(b["id"]), 1 << 30)
	return ia < ib if ia != ib else int(a["id"]) < int(b["id"])


## Card id -> position in canonical catalogue order (CardDB.collectible(): L23, no transformation-only forms).
static func catalogue_index() -> Dictionary:
	var out := {}
	var i := 0
	for d in CardDB.collectible():
		out[int(d["id"])] = i
		i += 1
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
		(search as GiltSearch)._refont()
	refresh()


## True when this browser starts (and clears back to) the Basic Units hidden (D1: hide_basics, no pool).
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


## True when card `id` is a transformation-only form (listed only with include_transform_only).
static func is_transform_only(id: int) -> bool:
	return CardDB.has(id) and not CardDB.is_collectible(id)


## Clear filters (the filter row's button, the no-match state's): empties the search and puts every filter back
## on its default ticks (all ticked; Transformed alone; every category but Basic Units while hides_basics()).
## The sort stays as the player set it (batch 4: a sort hides no card, and the button is named for the filters).
func clear_filters() -> void:
	search.text = ""
	if search is GiltSearch:
		(search as GiltSearch)._refont()
	for f in _filters().values():
		(f as MultiFilter).reset()
	refresh()


## True when Clear filters has something to clear: a filter in use or text in the search field.
func can_clear() -> bool:
	return active_filter_count() > 0 or (search != null and search.text != "")


## Puts every filter back on its default ticks: not the search or the sort.
func reset_filters() -> void:
	for f in _filters().values():
		(f as MultiFilter).reset()
	refresh()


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


## The tick-box filters by key: "category", "type", "race", "cost", and "special" when the browser has it.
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
	var f: MultiFilter = _filters().get(key)
	assert(f != null, "CardBrowser.set_filter: unknown filter '%s'" % key)
	if f == null:
		return
	f.set_values(values)
	refresh()


## Puts filter `key` back on its default ticks and refreshes.
func reset_filter(key: String) -> void:
	var f: MultiFilter = _filters().get(key)
	if f == null:
		return
	f.reset()
	refresh()


## The values ticked in filter `key`, in list order (every value when all are ticked).
func filter_values(key: String) -> Array:
	var f: MultiFilter = _filters().get(key)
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


## Number of cards currently shown (passing the search and filters, on any page).
func visible_count() -> int:
	var n := 0
	for id in _shown:
		if _shown[id]:
			n += 1
	return n


## True while card `id` passes the search and filters (its cell is in the grid's flow).
func is_shown(id: int) -> bool:
	return bool(_shown.get(id, false))


## Ids of the shown cards in on-screen order (every page).
func visible_ids() -> Array:
	var out := []
	for cell in grid.get_children():
		var id := int(cell.get_meta("card_id", -1))
		if _shown.get(id, false):
			out.append(id)
	return out


## The card widget of card `id` (null when absent).
func cell_widget(id: int) -> CardWidget:
	return _cells[id]["widget"] if _cells.has(id) else null


## The grid cell of card `id` (null when absent).
func cell(id: int) -> Control:
	return _cells[id]["cell"] if _cells.has(id) else null


## The footer slot under card `id` (a Control of footer_h; null without footers).
func footer(id: int) -> Control:
	return _cells[id]["footer"] if _cells.has(id) else null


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
	if is_transform_only(id):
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


## Shows or hides a soft gold glow behind card `id` (an owner's mark, e.g. "in the deck").
func set_marked(id: int, on: bool) -> void:
	if _cells.has(id):
		var g: SelGlow = _cells[id]["glow"]
		g.marked = on
		g.sync()


## True while card `id` wears the selection glow (never in a grid that shows none: show_selection()).
func is_selected_cell(id: int) -> bool:
	return _cells.has(id) and (_cells[id]["glow"] as SelGlow).selected and show_selection()


## True when the selected card wears the warm selection glow (see selection_glow).
func show_selection() -> bool:
	if selection_glow == SELECTION_AUTO:
		return pips_mode == ""
	return selection_glow == SELECTION_ON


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


## Brings card `id` into view: glides the scroll view (or turns to its page).
func reveal(id: int) -> void:
	if not _cells.has(id) or not is_shown(id):
		return   # a parked (filtered-out) cell has no place in the view
	if paged_rows > 0:
		var i := visible_ids().find(id)
		var ps := grid.page_size()
		if i >= 0 and ps > 0:
			set_page(i / ps)
		return
	if scroll == null:
		return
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
	if _scroll_tw != null and _scroll_tw.is_valid():
		_scroll_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		scroll.scroll_vertical = int(to)
		return
	_scroll_tw = create_tween()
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


## Columns of CELL_W cells (GRID_MIN_GAP apart) that fit `width` px (at least one).
static func grid_columns(width: float) -> int:
	return maxi(1, int(floor((width + GRID_MIN_GAP) / float(CELL_W + GRID_MIN_GAP))))


## Left inset of the centred grid at `width` px: the leftover width split equally either side.
static func grid_inset(width: float) -> float:
	var cols := grid_columns(width)
	return floorf((width - cols * CELL_W - (cols - 1) * GRID_MIN_GAP) / 2.0)


## The page shown (paged grids; 0 otherwise).
func page() -> int:
	return grid.page if grid != null else 0


## Number of pages (1 for a scrolling grid).
func page_count() -> int:
	return grid.page_count() if grid != null and paged_rows > 0 else 1


## Turns a paged grid to page `p` (clamped).
func set_page(p: int) -> void:
	if grid == null or paged_rows <= 0:
		return
	var to := clampi(p, 0, maxi(0, grid.page_count() - 1))
	if to == grid.page:
		_sync_pager()
		return
	grid.page = to
	grid.queue_sort()
	_sync_pager()
	page_changed.emit(to)


## A paged grid centres its columns when its height bounds the cards: the filter row starts over the
## first card, as everywhere else.
func _align_filter_row() -> void:
	var indent := _search_row.get_parent() as MarginContainer if _search_row != null else null
	if indent == null:
		return
	var want := CELL_PAD + int(grid.page_inset)
	if indent.get_theme_constant("margin_left") != want:
		indent.add_theme_constant_override("margin_left", want)


func _sync_pager() -> void:
	if pager != null:
		pager.set_state(grid.page, grid.page_count())


func _on_grid_wheel(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		set_page(page() + 1)
		grid.accept_event()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		set_page(page() - 1)
		grid.accept_event()


## Re-applies search, filters and sort. Only cells whose state changes are touched: a filtered-out
## cell is parked by the grid (still drawn once, off screen), never hidden, so bringing it back costs
## no redraw (playtest 2 Dec: showing ~200 hidden cards again redrew every card face, 0.6 s).
func refresh() -> void:
	if search == null:
		return
	if _search_timer != null:
		_search_timer.stop()
	var blocked := false
	for f in [cat_filter, type_filter, race_filter, cost_filter]:
		if (f as MultiFilter).none_ticked():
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
		var show := not blocked and (forms_on or not _transform_only.has(id)) and (disabled_on or not _disabled.has(id)) \
			and matches(d, "", cat, type, race, cost) and (words.is_empty() or words_match(String(_hay[id]), words))
		if show != bool(_shown.get(id, false)):
			_shown[id] = show
			var c: Dictionary = _cells[id]
			grid.set_shown(c["cell"], show)
			var w: CardWidget = c["widget"]
			if not show and w.lift_k > 1.0:
				w.ease_hover(false)   # parked under the pointer: no lift left on it when it returns
		if show:
			n += 1
	_apply_sort()
	if paged_rows > 0 and grid.page != 0:
		grid.page = 0
		grid.queue_sort()
	_no_match.visible = n == 0 and not _cells.is_empty()
	_empty_lib.visible = _cells.is_empty()
	_sync_controls()
	_sync_pager()
	filters_changed.emit()


# ------------------------------------------------------------ construction

## The card size the grid's cells hold now (CARD_W x CARD_H unless fit_columns sizes them).
func card_size() -> Vector2:
	return grid.card_size() if grid != null else Vector2(CARD_W, CARD_H)


## The card size that fills `cols` columns of a `grid_size` grid (cells CELL_PAD around each card and
## `extra_h` px over and under it, e.g. 2 * CELL_PAD + footer), and, with `rows` > 0, also fits that
## many rows in its height. Whole pixels wide, GiltCardFace.ASPECT, never under 40 px wide.
static func fit_card_size(grid_size: Vector2, cols: int, rows: int, extra_h: float) -> Vector2:
	var cw := floorf(grid_size.x / maxf(1.0, cols)) - CELL_PAD * 2.0
	if rows > 0 and grid_size.y > 0.0:
		var ch := floorf(grid_size.y / rows) - extra_h
		cw = minf(cw, floorf(ch * GiltCardFace.ASPECT))
	cw = maxf(40.0, cw)
	return Vector2(cw, roundf(cw / GiltCardFace.ASPECT))


## The grid laid its cells out at a new card size: every cell follows (GridCell).
func _on_card_size(cs: Vector2) -> void:
	for id in _cells:
		var c: GridCell = _cells[id]["cell"]
		c.set_card_size(cs)


## Empty / no-results state: a Gilt ring with `glyph` (a Lucide icon; "magnifier" = search), a title
## and an optional secondary action. `hint` is kept for callers and not shown (show, don't tell).
static func empty_state(title: String, _hint: String, action: String, on_action: Callable, glyph: String = "magnifier") -> Control:
	var icon := "search" if glyph == "magnifier" else ("layers" if glyph == "card" else glyph)
	return CollectionUi.empty_state(icon, title, action, on_action)


## Gives a LineEdit the Gilt input look (ink well, thin gold line, gold when focused; ember for errors).
static func style_edit(le: LineEdit, err: bool = false) -> void:
	CollectionUi.style_edit(le, err)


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
	# The models (hidden: the Filters popup is their control; tests open their tick lists).
	var cats: Array = []
	for k in UIStyle.CATEGORY_NAMES:
		cats.append([UIStyle.CATEGORY_NAMES[k], k])
	cat_filter = MultiFilter.new("All Categories", "categories", cats, category_defaults())
	type_filter = MultiFilter.new("Any Type", "Types", _pairs(CardDB.ELEMENTS))
	race_filter = MultiFilter.new("All Races", "Races", _pairs(CardDB.RACES))
	cost_filter = MultiFilter.new("Any cost", "costs", COST_OPTIONS)
	cat_filter.name = "CategoryFilter"
	type_filter.name = "TypeFilter"
	race_filter.name = "RaceFilter"
	cost_filter.name = "CostFilter"
	var models: Array = [cat_filter, type_filter, race_filter, cost_filter]
	if lists_transform_only():
		special_filter = MultiFilter.new(SPECIAL_BOTH_TEXT, "", SPECIAL_OPTIONS, SPECIAL_DEFAULT)
		special_filter.name = "SpecialFilter"
		special_filter.set_labels(SPECIAL_BOTH_TEXT, SPECIAL_BOTH_TEXT, SPECIAL_NONE_TEXT)
		models.append(special_filter)
	for f in models:
		f.visible = false
		f.changed.connect(refresh)
		add_child(f)
	# The visible row (owner, 9 Dec 2026, batch 4): the search field, the Filters button (its popup holds every
	# filter, owner D4) and Clear filters at the left; Sort aligned to the right (owner, later the same day: "the sort
	# ... should be aligned to the right, not on the left with the filters").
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
	var by_key := {"type": type_filter, "race": race_filter, "category": cat_filter, "cost": cost_filter}
	if special_filter != null:
		by_key["special"] = special_filter
	filter_menu = CardFilterMenu.new(by_key)
	filter_menu.changed.connect(refresh)
	type_chips = filter_menu.type_chips
	cost_chips = filter_menu.cost_chips
	_search_row.add_child(filter_menu)
	clear_button = CardFilterMenu.ClearButton.new()
	clear_button.pressed.connect(clear_filters)
	_search_row.add_child(clear_button)


## The house Sort box (named "Sort"): `labels` in order, FILTER_H tall, the sort glyph before the order in use. The
## card lists and the Decks page share it (owner, 10 Dec 2026 (b) #44: "the sort on the decks should be made to look
## like the sort on the card list").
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


## Design review of batch 4 (m24, 9 Dec 2026): the row's labels in one face. Sort shows the order in use in the Filters
## and Clear filters face (Cormorant italic 16, parchment) after a small sort glyph (SortGlyph) at their icon's
## place, so the three boxes read alike. The default order reads "Default" (#43, 10 Dec 2026 b).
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


## The search field's width (the Collection 230; narrower rows shrink it).
func set_search_width(w: float) -> void:
	if search == null:
		build()
	search.custom_minimum_size.x = w


## The owner's control at the right end of the filter row (rewards v2: Add a card's Add button).
func set_filter_tail(c: Control) -> void:
	if _search_row == null:
		build()
	c.set_meta("filter_tail", true)
	c.size_flags_vertical = Control.SIZE_FILL
	_search_row.add_child(c)


## The control set_filter_tail() placed (null when none).
func filter_tail() -> Control:
	if _search_row == null:
		return null
	for ch in _search_row.get_children():
		if ch.has_meta("filter_tail"):
			return ch
	return null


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


## 2026-11-10: greys card widget `w` of a disabled card (CardDB.DISABLED) and lays a thin "DISABLED"
## band across it (Gilt: an ember line, Cinzel caps). Used by the grids and the deck rows' previews.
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
	var c := GridCell.new()
	c.set_meta("card_id", id)
	c.footer_h = footer_h
	# A fit grid sizes its cells itself (no minimum: they may shrink below CARD_W).
	if fit_columns <= 0:
		c.custom_minimum_size = Vector2(CELL_W, CELL_PAD * 2 + CARD_H + footer_h)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var glow := SelGlow.new()
	glow.strength = select_glow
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
			if is_transform_only(id):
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
		return   # owner, 11 Dec 2026: dev build, backtick held: the card was reset; no buy, customise, add or select
	if not click_selects:
		card_clicked.emit(id)   # the owner acts (the Collection: buy or customise); nothing is selected
		return
	if id != selected_id and click_sound:
		Sfx.play("select", -4.0, 0.03)
	select(id)
	_pulse(cell_widget(id))
	card_clicked.emit(id)


## Brief scale pulse on a clicked card (skipped under reduced motion).
func _pulse(w: Control) -> void:
	if w == null or UIStyle.reduce_motion or not w.is_inside_tree():
		return
	w.pivot_offset = w.size / 2.0
	w.scale = Vector2(0.96, 0.96)
	var tw := w.create_tween()
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
		defs.sort_custom(func(a, b): return quantity_before(a, b, owned, _pos))
	elif mode != "index":
		defs.sort_custom(func(a, b): return sort_before(a, b, mode, _pos))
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


## The selection or an owner's softer mark round a grid card at its resting rect: the card's own thin
## bright halo (CardOverlays.halo, owner C2, 6 Dec 2026: no wide glow), in the selection's pale gold or,
## for a mark, the hover gold at less strength. It sits outside the card, so it shows behind it.
class SelGlow extends Control:
	var selected := false
	var marked := false
	var strength := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func sync() -> void:
		visible = selected or marked
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := GiltCardFace.radius_for(size.x)
		if selected:
			CardOverlays.halo(self, r, rad, CardOverlays.SELECT_HALO, clampf(strength, 0.0, 1.0))
		else:
			CardOverlays.halo(self, r, rad, CardOverlays.HOVER_HALO, 0.45)


## One grid cell: the card (CARD_W x CARD_H, or the fit size) CELL_PAD in from its edges with its glow
## behind it and the footer under it. set_card_size() re-lays it out (a fit grid resizes every cell).
##
## Owner D6 (6 Dec 2026, "the top row disappears before it has fully left the view"): a CardWidget paints
## its face and overlays on internal 0 x 0 Controls at its top-left corner, and Godot culls a Control's
## canvas item by the Control's own rect, so a card vanished as soon as its top-left corner left the
## scroll view while the rest of it was still in view. Each cell stretches those internal canvas items
## over the whole card (anchors, no offset: the drawing does not move), so a card is drawn until it has
## wholly left the view.
class GridCell extends Control:
	var widget: CardWidget
	var glow: SelGlow
	var footer: Control
	var footer_h := 0
	var _card := Vector2.ZERO

	## Sizes the card to `cs` and places the glow, card and footer.
	func set_card_size(cs: Vector2) -> void:
		if cs.is_equal_approx(_card):
			return
		_card = cs
		var pad := float(CardBrowser.CELL_PAD)
		if glow != null:
			glow.position = Vector2(pad, pad)
			glow.size = cs
		if widget != null:
			if widget.lift_k != 1.0 or widget.lift_offset != Vector2.ZERO:
				widget.lift_k = 1.0
				widget.lift_offset = Vector2.ZERO
			GameUi.resize_card(widget, cs)
			widget.position = Vector2(pad, pad)
			_cull_rects()
		if footer != null:
			footer.position = Vector2(0, pad + cs.y + 4.0)
			footer.size = Vector2(cs.x + pad * 2.0, footer_h - 4.0)
			var pp := footer.get_node_or_null("Pips") as CardPips
			if pp == null:
				pp = footer.get_node_or_null("OwnFoot/Pips") as CardPips
			if pp != null:
				pp.font_px = 14 if cs.x >= 240.0 else CardPips.FONT_PX
			var own := footer.get_node_or_null("OwnFoot") as CardOwnFoot
			if own != null:
				own.relayout()

	## The card size the cell holds.
	func card_size() -> Vector2:
		return _card

	## The card's internal canvas items (face, overlays) span the card: culled only once it is out of view.
	func _cull_rects() -> void:
		if widget == null:
			return
		var own := widget.get_children(false)
		for ch in widget.get_children(true):
			var ci := ch as Control
			if ci != null and not own.has(ci) and ci.position == Vector2.ZERO and ci.anchor_right == 0.0:
				ci.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The pager under a paged grid (deck-builder.png): a chevron either side, one diamond per page (a
## window of seven around the page shown) and "Page 2 of 12" in Cormorant italic.
class Pager extends HBoxContainer:
	signal page_requested(p: int)

	const MAX_DOTS := 7
	var page := 0
	var count := 1
	var prev: GiltRoundButton
	var next: GiltRoundButton
	var _dots: Dots
	var _label: Label

	func _init() -> void:
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", 18)
		custom_minimum_size = Vector2(0, 32)
		prev = GiltRoundButton.new("chevron-left", 28.0, 16.0)
		prev.icon_color = Gilt.GOLD
		prev.pressed.connect(func(): page_requested.emit(page - 1))
		add_child(prev)
		_dots = Dots.new()
		_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_dots)
		_label = Gilt.eyebrow("", 14, Gilt.MUTED, 1.5)
		_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_label)
		next = GiltRoundButton.new("chevron-right", 28.0, 16.0)
		next.icon_color = Gilt.GOLD
		next.pressed.connect(func(): page_requested.emit(page + 1))
		add_child(next)

	func set_state(p: int, n: int) -> void:
		page = p
		count = maxi(1, n)
		_label.text = "Page %d of %d" % [page + 1, count]
		prev.disabled = page <= 0
		next.disabled = page >= count - 1
		prev.modulate.a = 0.35 if prev.disabled else 1.0
		next.modulate.a = 0.35 if next.disabled else 1.0
		_dots.page = page
		_dots.count = count
		_dots.update_minimum_size()
		_dots.queue_redraw()
		visible = count > 1

	class Dots extends Control:
		var page := 0
		var count := 1

		func _init() -> void:
			mouse_filter = Control.MOUSE_FILTER_IGNORE

		func _get_minimum_size() -> Vector2:
			var n := mini(count, MAX_DOTS)
			return Vector2(maxf(0.0, n * 6.0 + (n - 1) * 8.0 + 4.0), 12)

		func _draw() -> void:
			var n := mini(count, MAX_DOTS)
			var first := clampi(page - MAX_DOTS / 2, 0, maxi(0, count - MAX_DOTS))
			for i in n:
				var c := Vector2(5.0 + i * 14.0, size.y / 2.0)
				if first + i == page:
					GiltDraw.diamond(self, c, 9.0)
				else:
					GiltDraw.diamond(self, c, 5.0, 5.0, 0.7, [Gilt.GOLD_D, Gilt.GOLD_D, Gilt.GOLD_D], Color(0, 0, 0, 0))


## Playtest 2 Dec 2026: the browser's grid. Lays its cells out in centred columns of equal cells (a lone
## short row centred), but a filtered-out cell is parked far outside the view instead of hidden: it keeps
## its drawn face, so a filter change that brings back 200 cards moves them instead of redrawing them.
## With `page_rows` > 0 it shows one page of that many rows; the other shown cells wait off screen too.
## With `fit_cols` > 0 (owner D5 / D8, 6 Dec 2026) the cells are sized to fill the width in that many
## columns (and, paged, the height in page_rows rows): `card_size_changed` tells the browser to resize
## its cells; a scrolling fit grid lays out its full rows left to right with no inset.
class CardGrid extends Container:
	## A layout pass finished (the pager re-reads the page count).
	signal layout_done
	## The fit card size changed (fit_cols > 0).
	signal card_size_changed(card: Vector2)
	## Where parked cells wait (outside any scroll view's clip: never drawn on screen, never hit).
	const PARK := Vector2(-200000, -200000)
	var page_rows := 0
	var page := 0
	## Columns to fill (0: as many CELL_W cells as fit).
	var fit_cols := 0
	## Height a cell adds to its card (2 * CELL_PAD + footer).
	var extra_h := 0.0
	## A scrolling fit grid's scroll view: the cells fit its width less the scroll bar's room whether the
	## bar shows or not (else a bar that hides when the cards fit widens them until it is needed again).
	var fit_scroll: ScrollContainer
	## Px of the scroll view's width left of the grid (the browser's HOVER_SIDE room): not cell width.
	var fit_inset := 0.0
	## A paged grid's left inset (its columns centred in the width): the filter row follows it.
	var page_inset := 0.0
	var _parked: Dictionary = {}
	var _fit_card := Vector2(CardBrowser.CARD_W, CardBrowser.CARD_H)

	## Shows (`on`) or parks cell `c`.
	func set_shown(c: Control, on: bool) -> void:
		if on == not _parked.has(c):
			return
		if on:
			_parked.erase(c)
		else:
			_parked[c] = true
		queue_sort()
		update_minimum_size()

	## True when cell `c` is parked (filtered out).
	func is_parked(c: Control) -> bool:
		return _parked.has(c)

	## Number of cells in the flow.
	func shown_count() -> int:
		return get_child_count() - _parked.size()

	## The card size of the cells (the fit size, or the first cell's).
	func card_size() -> Vector2:
		if fit_cols > 0:
			return _fit_card
		var cs := _cell_size()
		return Vector2(cs.x - CardBrowser.CELL_PAD * 2.0, cs.y - extra_h)

	func _cell_size() -> Vector2:
		if fit_cols > 0:
			return Vector2(_fit_card.x + CardBrowser.CELL_PAD * 2.0, _fit_card.y + extra_h)
		for c in get_children():
			if c is Control:
				return (c as Control).get_combined_minimum_size()
		return Vector2(CardBrowser.CELL_W, CardBrowser.CELL_W)

	## Columns laid out now.
	func columns() -> int:
		return _cols()

	func _cols() -> int:
		if fit_cols > 0:
			return fit_cols
		return maxi(1, int(floor(size.x / _cell_size().x)))

	## Cells per page (0 for a scrolling grid).
	func page_size() -> int:
		return _cols() * page_rows if page_rows > 0 else 0

	## Pages the shown cells fill (at least 1).
	func page_count() -> int:
		var ps := page_size()
		return 1 if ps <= 0 else maxi(1, ceili(float(shown_count()) / ps))

	func _get_minimum_size() -> Vector2:
		var n := shown_count()
		if n <= 0:
			return Vector2.ZERO
		var cs := _cell_size()
		if page_rows > 0:
			return Vector2(0 if fit_cols > 0 else cs.x, 0)
		if fit_cols > 0:
			return Vector2(0, ceilf(float(n) / fit_cols) * cs.y)
		var cols := maxi(1, int(floor(size.x / cs.x)))
		return Vector2(cs.x, ceilf(float(n) / cols) * cs.y)

	## The width the fit cells fill: the grid's, or its scroll view's less the scroll bar and its gap.
	func fit_width() -> float:
		if fit_scroll == null or not is_instance_valid(fit_scroll):
			return size.x
		var bar := fit_scroll.get_v_scroll_bar()
		var room := bar.get_combined_minimum_size().x + float(fit_scroll.get_theme_constant("scrollbar_v_separation"))
		return minf(size.x, fit_scroll.size.x - room - fit_inset)

	## Re-reads the fit card size for the current size; true when it changed.
	func _refit() -> bool:
		if fit_cols <= 0 or size.x <= 0.0:
			return false
		var want := CardBrowser.fit_card_size(Vector2(fit_width(), size.y), fit_cols, page_rows, extra_h)
		if want.is_equal_approx(_fit_card):
			return false
		_fit_card = want
		card_size_changed.emit(want)
		update_minimum_size()
		return true

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_refit()
			update_minimum_size()
		elif what == NOTIFICATION_SORT_CHILDREN:
			_refit()
			_layout()

	func _layout() -> void:
		var cs := _cell_size()
		var cols := _cols()
		var n := shown_count()
		var ps := page_size()
		if ps > 0:
			page = clampi(page, 0, maxi(0, ceili(float(n) / ps) - 1))
		var on_page := mini(cols, n) if ps <= 0 else mini(cols, maxi(0, n - page * ps))
		var inset := floorf((size.x - on_page * cs.x) / 2.0) if ps <= 0 else floorf((size.x - cols * cs.x) / 2.0)
		if fit_cols > 0 and ps <= 0:
			inset = 0.0   # full rows fill the width (fit_width); a short row starts left
		if ps > 0:
			page_inset = maxf(0.0, inset)
		var i := 0
		for ch in get_children():
			var c := ch as Control
			if c == null or c.top_level:
				continue
			if _parked.has(c):
				fit_child_in_rect(c, Rect2(PARK, cs))
				continue
			var j := i
			if ps > 0:
				if i < page * ps or i >= (page + 1) * ps:
					fit_child_in_rect(c, Rect2(PARK + Vector2(0, 2000), cs))
					i += 1
					continue
				j = i - page * ps
			fit_child_in_rect(c, Rect2(Vector2(inset + (j % cols) * cs.x, floorf(float(j) / cols) * cs.y), cs))
			i += 1
		layout_done.emit()

	func _on_child_exiting(n: Node) -> void:
		_parked.erase(n)

	func _init() -> void:
		child_exiting_tree.connect(_on_child_exiting)


## The popup check box icons of a MultiFilter (the Gilt diamond ticks). Cached.
static var _box_icons := {}


static func box_icon(on: bool) -> Texture2D:
	if not _box_icons.has(on):
		_box_icons[on] = Gilt.icon_tex("_check_on" if on else "_check_off", MultiFilter.BOX_PX)
	return _box_icons[on]


## 2026-12-03 (owner: "the filters need to be multi-select"; batch 2 FB-1 / FB-4: "just tickboxes
## with them all selected by default, and a button at the bottom to clear all/select all"): a filter
## model whose list is one tick box per value, all ticked by default (or `defaults`), then a separator
## and a button row: "Clear all" while every value is ticked, "Select all" otherwise. Closed label:
## every value ticked = any_text, one = its name, several = multi_text, none = none_text. In the Gilt
## browser it is hidden: the chips and the dropdown (CardFilterMenu) drive it; it keeps the state and API.
class MultiFilter extends MenuButton:
	## The player ticked, unticked or pressed the button row (not emitted by set_values()).
	signal changed

	const BOX_PX := 18
	const FIRST := 0
	const CLEAR_ALL := "Clear all"
	const SELECT_ALL := "Select all"

	var any_text: String
	var multi_text: String
	var none_text: String
	var options: Array
	var defaults: Array = []
	var _ticked: Array = []

	## `plural_noun` makes the several / none labels ("costs" -> "Multiple costs", "No costs");
	## `default_vals` (null = every value) are ticked at the start and on reset().
	func _init(any_label: String, plural_noun: String, opts: Array, default_vals: Variant = null) -> void:
		any_text = any_label
		multi_text = "Multiple %s" % plural_noun
		none_text = "No %s" % plural_noun
		options = opts
		flat = false
		focus_mode = Control.FOCUS_NONE
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		CollectionUi.style_menu_button(self)
		var p := get_popup()
		p.hide_on_checkable_item_selection = false
		p.hide_on_item_selection = false
		for i in opts.size():
			p.add_check_item(String(opts[i][0]))
			p.set_item_metadata(FIRST + i, String(opts[i][1]))
		p.add_separator()
		p.add_item(CLEAR_ALL)
		p.index_pressed.connect(_on_index)
		if default_vals == null:
			for o in opts:
				defaults.append(String(o[1]))
		else:
			for v in default_vals:
				defaults.append(String(v))
		set_values(defaults)

	## Replaces the closed labels (all, several, none ticked); one ticked still shows its name.
	func set_labels(all_label: String, several_label: String, nothing_label: String) -> void:
		any_text = all_label
		multi_text = several_label
		none_text = nothing_label
		_sync()

	## Popup index of the button row ("Clear all" / "Select all").
	func button_index() -> int:
		return FIRST + options.size() + 1

	## The ticked values, in list order.
	func values() -> Array:
		return _ticked.duplicate()

	func all_ticked() -> bool:
		return _ticked.size() == options.size()

	func none_ticked() -> bool:
		return _ticked.is_empty()

	## The values to filter by: [] while every value is ticked (no filtering), else the ticked ones.
	## Check none_ticked() first: [] then means no card, not any.
	func active_values() -> Array:
		return [] if all_ticked() else values()

	## Ticks exactly `vals` (unknown values are ignored). Emits nothing.
	func set_values(vals: Array) -> void:
		var want := {}
		for v in vals:
			want[String(v)] = true
		_ticked.clear()
		for o in options:
			if want.has(String(o[1])):
				_ticked.append(String(o[1]))
		_sync()

	## Ticks the defaults again. Emits nothing.
	func reset() -> void:
		set_values(defaults)

	## The closed label for the current ticks.
	func label_text() -> String:
		if _ticked.size() == options.size():
			return any_text
		if _ticked.is_empty():
			return none_text
		if _ticked.size() == 1:
			for o in options:
				if String(o[1]) == _ticked[0]:
					return String(o[0])
		return multi_text

	func button_text() -> String:
		return CLEAR_ALL if all_ticked() else SELECT_ALL

	func _on_index(i: int) -> void:
		var p := get_popup()
		if i == button_index():
			if all_ticked():
				set_values([])
			else:
				set_values(options.map(func(o): return String(o[1])))
		elif i >= FIRST and i < FIRST + options.size():
			var v := String(p.get_item_metadata(i))
			var vals := values()
			if vals.has(v):
				vals.erase(v)
			else:
				vals.append(v)
			set_values(vals)
		else:
			return
		changed.emit()

	func _sync() -> void:
		var p := get_popup()
		for i in options.size():
			p.set_item_checked(FIRST + i, _ticked.has(String(options[i][1])))
		p.set_item_text(button_index(), button_text())
		text = label_text()
