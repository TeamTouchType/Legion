class_name CardBrowser
extends VBoxContainer
## Shared card browsing component (F14, used by the Card list screen, the deck builder and the Add a card reward):
## a search field and filter row over a responsive, smoothly scrolling grid of 2:3 cards.
## Browsing only: it never edits a deck. Owners listen to its signals and decorate cells through
## `footer(id)` / `set_marked(id, on)` (the deck builder puts its count tags there).
##
## Input (no drag and drop): hover highlights a card (and emits `card_hovered`), left-click selects it (`card_selected`),
## right-click asks for inspection (`card_inspected`); a mouse click also emits `card_clicked`. With no text field focused, the arrow keys
## move the selection through the visible cards and Enter emits `card_activated`.
##
##     var b := CardBrowser.new()
##     b.card_selected.connect(func(id): preview(id))
##     b.card_inspected.connect(func(id): CardInspector.open(self, view_of(id)))
##     parent.add_child(b)

## Left-click on a card (or keyboard move): `id` is now the selected card.
signal card_selected(id: int)
## Right-click on a card.
signal card_inspected(id: int)
## Enter on the selected card.
signal card_activated(id: int)
## Left mouse click on a card, emitted after `card_selected` (the deck builder adds a copy).
signal card_clicked(id: int)
## The pointer entered a card (no click). Nothing is emitted when it leaves.
signal card_hovered(id: int)
## The visible set changed (search, filter or sort).
signal filters_changed

## Playtest 2 Dec 2026 ("the card list sometimes lags on the search"): typing in the search field
## refreshes at once, then at most once per SEARCH_THROTTLE_MS while keys keep coming (the last
## keystroke always lands). Filtering itself only moves cells in and out of the grid (CardGrid): no
## card is rebuilt or redrawn, and the order changes only when the sort does.
const SEARCH_THROTTLE_MS := 120

## Off when the owner plays its own sound for a click (the deck builder's add sound).
var click_sound: bool = true

## Card ("hand" 120x180) and the room around it for the glow and selection brackets.
const CARD_W := 120
const CARD_H := 180
const CELL_PAD := 8
const CELL_W := CARD_W + CELL_PAD * 2
## Gap between cells. Each cell keeps CELL_PAD around its card, so the visible gutter between two
## cards is 2 * CELL_PAD + this: 16 px both ways (design review #74: equal 16 px gutters). The
## columns are centred and the leftover width is split equally either side.
const GRID_MIN_GAP := 0
const ROW_GAP := 0
## Search field and filter control heights (design review #78: 40 and 36 px).
const SEARCH_H := 40.0
const FILTER_H := 36.0
## Seconds a keyboard / programmatic scroll takes to glide a card into view.
const SCROLL_TIME := 0.22

## The cost filter's values ([label, value]).
const COST_OPTIONS := [
	["0 AP", "ap:0"], ["1 AP", "ap:1"], ["2 AP", "ap:2"], ["3 AP", "ap:3"],
	["4 AP", "ap:4"], ["5+ AP", "ap:5+"], ["Fusion", "kind:fusion"], ["Arcane", "kind:arcane"],
	["Spirit", "kind:spirit"],
]
## 2026-12-03 batch 2 (owner FB-3: "Change 'catalog order' to 'Sort'"): the sheet-index entry reads "Sort".
const SORT_OPTIONS := [["Sort", "index"], ["Name", "name"], ["Cost", "cost"], ["Highest ATK", "atk"], ["Highest DEF", "def"]]

## Height reserved under each card for the owner's footer content (0 = none).
var footer_h: int = 0
## Offer the sort selector (the catalogue screen; the deck builder keeps catalogue order).
var with_sort: bool = false
## P batch B8: the sort the selector starts on and returns to on clear_filters() (a SORT_OPTIONS key;
## set before build()). The card list starts on "cost" (Basics first, then by cost).
var default_sort: String = "index"
## Currently selected card id (-1 = none).
var selected_id: int = -1
## Rewards v2 (24 Nov): when not empty, only these card ids are browsable (the Add a card reward's
## pool); set before build(). Empty: every collectible card.
var pool: Array = []
## Playtest 2 Dec 2026 (owner: "Card list should show transformed cards but mark them"): also hold
## the transformation-only forms (CardDB.is_collectible false: the Gods, Leviathan, Symbiote Larva ...)
## in their sheet-index place, marked with mark_transform_only(), and offer the Transformed / Disabled
## dropdown (special_filter). Set before build(). The card list and the deck builder set it (the deck
## builder keeps the forms out of decks: view and inspect only); the Add a card reward does not.
var include_transform_only: bool = false

var search: LineEdit
## 2026-12-03 (owner: "the filters need to be multi-select"; batch 2 FB-1 / FB-4: tick boxes only,
## all ticked by default): the category, Type, Race and cost filters (MultiFilter). A card passes a
## filter when its value is ticked; every value ticked = no filtering, none = no card. Set them in
## code with set_filter() / reset_filter().
var cat_filter: MultiFilter
var type_filter: MultiFilter
var race_filter: MultiFilter
var cost_filter: MultiFilter
## 2026-12-03 batch 2 (owner FB-5): the Transformed / Disabled dropdown (a MultiFilter, key "special").
## "Transformed" (ticked by default) lists the transformation-only forms; "Disabled" (unticked by
## default) lists the cards switched off in the sheet (CardDB.is_disabled), greyed by mark_disabled.
## Only a browser that holds the forms has it (lists_transform_only()); null otherwise.
var special_filter: MultiFilter
## special_filter's values.
const SPECIAL_TRANSFORMED := "transformed"
const SPECIAL_DISABLED := "disabled"
## special_filter's options and default ticks.
const SPECIAL_OPTIONS := [["Transformed", SPECIAL_TRANSFORMED], ["Disabled", SPECIAL_DISABLED]]
const SPECIAL_DEFAULT := [SPECIAL_TRANSFORMED]
## special_filter's closed labels: both ticked, none ticked (one ticked: its name).
const SPECIAL_BOTH_TEXT := "Transformed, Disabled"
const SPECIAL_NONE_TEXT := "Standard cards"
var sort_opt: OptionButton
var scroll: SmoothScroll
## The scroll area around `scroll` (fade masks, track).
var area: ScrollArea
var grid: CardGrid

## card id -> {cell, widget, glow, footer}
var _cells: Dictionary = {}
var _summaries: Dictionary = {}
var _no_match: Control
var _empty_lib: Control
var _scroll_tw: Tween
var _built := false
## The search field's row (set_filter_tail ends it).
var _search_row: HBoxContainer
## The browsed definitions in catalogue order (built once by build(): the pool and the catalogue are
## fixed for the browser's life), their positions, and each card's lower-case search text.
var _def_list: Array = []
var _pos: Dictionary = {}
var _hay: Dictionary = {}
## Card id -> true for the browsed transformation-only forms (the Transformed option).
var _transform_only: Dictionary = {}
## Card id -> true for the browsed disabled cards (the Disabled option).
var _disabled: Dictionary = {}
## Card id -> true while its cell is shown (the filters pass it).
var _shown: Dictionary = {}
## The sort the grid's children are in now ("" before build).
var _sorted_mode: String = ""
## Search throttle (see SEARCH_THROTTLE_MS): when the last search refresh ran (ms) and the timer of
## the pending trailing one.
var _last_search_ms: int = -100000
var _search_timer: Timer


func _init(sortable: bool = false, footer_px: int = 0) -> void:
	with_sort = sortable
	footer_h = footer_px
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	if not _built:
		build()


## Builds the filter row and one cell per catalogue card (once; filters only hide cells).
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
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(stack)
	# A ScrollArea: the house track 12 px from the grid and 24 px fade masks while more cards lie
	# above or below (design review #74, #105).
	area = ScrollArea.new()
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(area)
	scroll = area.scroll
	grid = CardGrid.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for d in _def_list:
		grid.add_child(_make_cell(d))
		_shown[int(d["id"])] = true
	_sorted_mode = "index"
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(cc)
	_no_match = empty_state("No cards match", "Try another search or loosen the filters.", "Clear filters", clear_filters)
	cc.add_child(_no_match)
	_empty_lib = empty_state("The card library is empty", "No card data could be loaded.", "", Callable(), "card")
	cc.add_child(_empty_lib)
	refresh()


# ------------------------------------------------------------ pure logic (testable)

## True if card def `d` passes the filters. Each filter is an Array of accepted values (empty = any);
## a card passes a filter when it matches ANY of its values, and must pass EVERY filter (2026-12-03:
## multi-select). A plain String is still read as one value ("" = any). Cost values are "ap:N",
## "ap:5+" or "kind:fusion|arcane|spirit". The search matches every word against the name, rules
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


## True when card def `d` has cost `spec` ("ap:N", "ap:5+" or "kind:fusion|arcane|spirit").
static func cost_matches(d: Dictionary, spec: String) -> bool:
	var parts := spec.split(":")
	if parts.size() < 2:
		return false
	if parts[0] == "kind":
		return d["cost_kind"] == parts[1]
	if d["cost_kind"] != "ap" or d["cost"] == null:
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
## category name (the browser caches it per card at build()).
## A transformation-only form also answers to "transformed" (2026-12-03: searching "transform"
## lists the forms beside the cards whose text mentions Transform).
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


## Sort key comparison for `mode` ("index", "name", "cost", "atk", "def"); ties fall back to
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
	refresh()


## True when this browser holds the transformation-only forms (include_transform_only, no pool).
func lists_transform_only() -> bool:
	return pool.is_empty() and include_transform_only


## True when card `id` is a transformation-only form (listed only with include_transform_only).
static func is_transform_only(id: int) -> bool:
	return CardDB.has(id) and not CardDB.is_collectible(id)


## Resets the search, every filter to its default ticks (all ticked; the Transformed / Disabled
## dropdown to Transformed alone) and the sort.
func clear_filters() -> void:
	search.text = ""
	for f in _filters().values():
		(f as MultiFilter).reset()
	_select_default_sort()
	refresh()


## The tick-box filters by key: "category", "type", "race", "cost", and "special" (the Transformed /
## Disabled dropdown) when the browser has it.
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


## Puts filter `key` back on its default ticks (every value; "special": Transformed) and refreshes.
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


## True while the transformation-only forms are listed (Transformed ticked). Without the dropdown:
## true (such a browser holds no form).
func shows_transformed() -> bool:
	return special_filter == null or special_filter.values().has(SPECIAL_TRANSFORMED)


## True while the disabled cards are listed (Disabled ticked). Without the dropdown: true (the reward
## pools never hold one).
func shows_disabled() -> bool:
	return special_filter == null or special_filter.values().has(SPECIAL_DISABLED)


## Puts the sort selector on `default_sort` (B8).
func _select_default_sort() -> void:
	if sort_opt == null:
		return
	for i in sort_opt.item_count:
		if String(sort_opt.get_item_metadata(i)) == default_sort:
			sort_opt.select(i)


## Number of cards currently shown.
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


## The footer slot under card `id` (empty Control of footer_h; null without footers).
func footer(id: int) -> Control:
	return _cells[id]["footer"] if _cells.has(id) else null


## Shows or hides the soft gold glow behind card `id` (e.g. "in the deck").
func set_marked(id: int, on: bool) -> void:
	if _cells.has(id):
		(_cells[id]["glow"] as Control).visible = on


## Selects card `id` (selection brackets on its card). `notify` emits card_selected.
func select(id: int, notify: bool = true) -> void:
	if _cells.has(selected_id):
		(_cells[selected_id]["widget"] as CardWidget).set_marks(false, false)
	selected_id = id
	if _cells.has(id):
		(_cells[id]["widget"] as CardWidget).set_marks(false, true)
	if notify:
		card_selected.emit(id)


## Glides the scroll view so card `id` is fully visible.
func reveal(id: int) -> void:
	if not _cells.has(id) or scroll == null or not is_shown(id):
		return   # a parked (filtered-out) cell has no place in the view
	var c: Control = _cells[id]["cell"]
	var top := c.position.y
	var bottom := top + c.size.y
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


## Moves the selection `step` visible cards (keyboard navigation); returns the new id.
func move_selection(step: int) -> int:
	var ids := visible_ids()
	if ids.is_empty():
		return -1
	var at := ids.find(selected_id)
	var to := 0 if at < 0 else clampi(at + step, 0, ids.size() - 1)
	select(int(ids[to]))
	reveal(int(ids[to]))
	return int(ids[to])


## Number of grid columns at the current width.
func columns() -> int:
	return grid_columns(grid.size.x)


## Columns of CELL_W cells (GRID_MIN_GAP apart) that fit `width` px (at least one).
static func grid_columns(width: float) -> int:
	return maxi(1, int(floor((width + GRID_MIN_GAP) / float(CELL_W + GRID_MIN_GAP))))


## Left inset of the centred grid at `width` px: the leftover width split equally either side.
static func grid_inset(width: float) -> float:
	var cols := grid_columns(width)
	return floorf((width - cols * CELL_W - (cols - 1) * GRID_MIN_GAP) / 2.0)


## Re-applies search, filters and sort. Only cells whose state changes are touched: a filtered-out
## cell is parked by the grid (still drawn once, off screen), never hidden, so bringing it back costs
## no redraw (playtest 2 Dec: showing ~200 hidden cards again redrew every card face, 0.6 s).
func refresh() -> void:
	if search == null:
		return
	if _search_timer != null:
		_search_timer.stop()
	# A filter with nothing ticked lets no card through; one with everything ticked filters nothing.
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
	_no_match.visible = n == 0 and not _cells.is_empty()
	_empty_lib.visible = _cells.is_empty()
	filters_changed.emit()


# ------------------------------------------------------------ construction

## Empty / no-results state (design review #79): no box, an engraved emblem (`glyph`, a
## magnifier by default) breathing on the leather, a SCREEN title, the hint and an optional 44 px
## secondary action button (EngravedIcon.empty_state).
static func empty_state(title: String, hint: String, action: String, on_action: Callable, glyph: String = "magnifier") -> Control:
	return EngravedIcon.empty_state(glyph, title, hint, action, on_action, 340.0)


## Gives a LineEdit the house look (ink fill, bronze rim, gold when focused; red rim for errors).
static func style_edit(le: LineEdit, err: bool = false) -> void:
	# F3 ink well (design review #78): engraved dark top edge, 12 px text inset.
	var n := UIStyle.flat(UIStyle.PANEL_INK, UIStyle.BAD if err else Color(UIStyle.BRONZE, 0.85), 2 if err else 1, 6)
	var f := UIStyle.flat(UIStyle.PANEL_INK, UIStyle.BAD if err else UIStyle.GOLD, 2, 6)
	for sb in [n, f]:
		UIStyle.pad(sb, "md", "sm")
		if not err:
			sb.border_width_top = 2
	if not err:
		n.border_color = Color(UIStyle.BRONZE, 0.85)
	# 2026-12-03 (owner: shadows make content stand out): the soft DEPTH_RAISED drop shadow (was a 6 %
	# 1 px gold glow).
	UIStyle.lift(n, UIStyle.DEPTH_RAISED)
	f.shadow_color = Color(UIStyle.GOLD, 0.22)
	f.shadow_size = 6
	le.add_theme_stylebox_override("normal", n)
	le.add_theme_stylebox_override("focus", f)
	le.add_theme_color_override("font_color", UIStyle.TEXT)
	le.add_theme_color_override("font_placeholder_color", Color(UIStyle.TEXT_DIM, 0.7))
	le.add_theme_color_override("caret_color", UIStyle.GOLD_HI)
	le.add_theme_color_override("selection_color", Color(UIStyle.GOLD, 0.35))
	le.add_theme_font_size_override("font_size", 15)


func _build_filters() -> void:
	search = LineEdit.new()
	search.placeholder_text = "Search name, rules, race or type..."
	search.clear_button_enabled = true
	style_edit(search)
	search.text_changed.connect(func(_t): _on_search_typed())
	_search_timer = Timer.new()
	_search_timer.one_shot = true
	_search_timer.timeout.connect(_search_now)
	add_child(_search_timer)
	search.custom_minimum_size.y = SEARCH_H
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The search field's row (an owner's control can end it: set_filter_tail).
	_search_row = HBoxContainer.new()
	_search_row.name = "SearchRow"
	_search_row.add_theme_constant_override("separation", 8)
	add_child(_search_row)
	_search_row.add_child(search)
	var filters := HFlowContainer.new()
	UIStyle.pad(filters, "sm")
	add_child(filters)
	var cats: Array = []
	for k in UIStyle.CATEGORY_NAMES:
		cats.append([UIStyle.CATEGORY_NAMES[k], k])
	# Closed labels (FB-4): "Any cost" (all ticked), the one ticked value, "Multiple costs", "No costs".
	cat_filter = MultiFilter.new("Any category", "categories", cats)
	type_filter = MultiFilter.new("Any Type", "Types", _pairs(CardDB.ELEMENTS))
	race_filter = MultiFilter.new("Any Race", "Races", _pairs(CardDB.RACES))
	cost_filter = MultiFilter.new("Any cost", "costs", COST_OPTIONS)
	cat_filter.name = "CategoryFilter"
	type_filter.name = "TypeFilter"
	race_filter.name = "RaceFilter"
	cost_filter.name = "CostFilter"
	var all_f: Array = [cat_filter, type_filter, race_filter, cost_filter]
	if lists_transform_only():
		special_filter = MultiFilter.new(SPECIAL_BOTH_TEXT, "", SPECIAL_OPTIONS, SPECIAL_DEFAULT)
		special_filter.name = "SpecialFilter"
		special_filter.set_labels(SPECIAL_BOTH_TEXT, SPECIAL_BOTH_TEXT, SPECIAL_NONE_TEXT)
		all_f.append(special_filter)
	for f in all_f:
		f.custom_minimum_size.y = FILTER_H
		f.changed.connect(refresh)
		filters.add_child(f)
	var opts := []
	if with_sort:
		sort_opt = OptionButton.new()
		for c in SORT_OPTIONS:
			sort_opt.add_item(c[0])
			sort_opt.set_item_metadata(sort_opt.item_count - 1, c[1])
		_select_default_sort()
		opts.append(sort_opt)
	for o in opts:
		o.item_selected.connect(func(_i): refresh())
		o.focus_mode = Control.FOCUS_NONE
		o.custom_minimum_size.y = FILTER_H
		SettingsForm.style_dropdown(o)
		filters.add_child(o)
	var reset := UIStyle.button("Clear filters", 14)
	reset.custom_minimum_size = Vector2(0, FILTER_H)
	reset.pressed.connect(clear_filters)
	filters.add_child(reset)


## The owner's control at the right end of the search row (rewards v2: Add a card's Add button),
## so it never wraps onto a row of its own however narrow the list is.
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


## A keystroke in the search field: refreshes at once when the last search refresh is
## SEARCH_THROTTLE_MS old, otherwise once that much time has passed since it (the latest text wins).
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


## [label, value] pairs of the names in `items` (label = value).
static func _pairs(items: Array) -> Array:
	return items.map(func(it): return [String(it), String(it)])


func _sel(o: OptionButton) -> String:
	return String(o.get_item_metadata(o.selected)) if o != null and o.selected >= 0 else ""


func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


## One cell: soft glow (marked), the card, an implementation-status chip and an optional footer.
## 2026-11-10: greys card widget `w` of a disabled card (CardDB.DISABLED) and lays a "Disabled" ribbon
## across it; the tooltip says why. Used by the catalogue cells and the deck builder's deck tiles.
static func mark_disabled(w: CardWidget) -> void:
	w.modulate = Color(0.72, 0.72, 0.72, 0.85)
	w.tooltip_text += "

" + DeckStore.DISABLED_REASON
	var band := PanelContainer.new()
	band.name = "DisabledBand"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := UIStyle.flat(Color(0.06, 0.05, 0.05, 0.88), UIStyle.BAD, 1, 3)
	bs.content_margin_top = 3
	bs.content_margin_bottom = 3
	band.add_theme_stylebox_override("panel", bs)
	var lab := UIStyle.label("DISABLED", 12, UIStyle.BAD)
	lab.add_theme_font_override("font", UIStyle.font_bold())
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(lab)
	band.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	band.offset_top = -12
	band.offset_bottom = 12
	w.add_child(band)


func _make_cell(d: Dictionary) -> Control:
	var id := int(d["id"])
	var sm := _summary(id)
	var status := String(sm["support"])
	var c := Control.new()
	c.set_meta("card_id", id)
	c.custom_minimum_size = Vector2(CELL_W, CELL_PAD * 2 + CARD_H + footer_h)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var glow := Panel.new()
	var gs := UIStyle.flat(Color(UIStyle.GOLD, 0.0), UIStyle.GOLD_HI, 2, 8)
	gs.shadow_color = Color(UIStyle.GOLD, 0.55)
	gs.shadow_size = 9
	glow.add_theme_stylebox_override("panel", gs)
	glow.position = Vector2(CELL_PAD, CELL_PAD)
	glow.size = Vector2(CARD_W, CARD_H)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.visible = false
	c.add_child(glow)
	var w := CardWidget.new().setup(MatchView.summary_view(sm), "hand")
	w.position = Vector2(CELL_PAD, CELL_PAD)
	if status != "full":
		w.tooltip_text += "\n\nImplementation: %s" % status
	w.pressed.connect(func(_w): _on_click(id))
	w.right_pressed.connect(func(_w): card_inspected.emit(id))
	w.mouse_entered.connect(func():
		w.ease_hover(true)
		card_hovered.emit(id))
	w.mouse_exited.connect(func(): w.ease_hover(false))
	w.hover_sound = true
	c.add_child(w)
	if CardDB.is_disabled(id):
		mark_disabled(w)
	if lists_transform_only() and is_transform_only(id):
		mark_transform_only(w)
	if status != "full":
		var warn := PanelContainer.new()
		var ws := UIStyle.flat(Color(0, 0, 0, 0.6), UIStyle.BAD, 1, 9)
		ws.content_margin_left = 6
		ws.content_margin_right = 6
		warn.add_theme_stylebox_override("panel", ws)
		var wl := UIStyle.label("!", 12, UIStyle.BAD)
		wl.add_theme_font_override("font", UIStyle.font_bold())
		warn.add_child(wl)
		warn.tooltip_text = "Implementation: %s" % status
		warn.position = Vector2(2, 2)
		c.add_child(warn)
	var foot: Control = null
	if footer_h > 0:
		foot = Control.new()
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.position = Vector2(0, CELL_PAD + CARD_H + 3)
		foot.size = Vector2(CELL_W, footer_h)
		c.add_child(foot)
	_cells[id] = {"cell": c, "widget": w, "glow": glow, "footer": foot}
	return c


func _on_click(id: int) -> void:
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
	w.scale = Vector2(0.95, 0.95)
	var tw := w.create_tween()
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Puts the grid's cells in the selected sort's order; nothing to do while the sort is unchanged
## (a search or filter only parks and returns cells).
func _apply_sort() -> void:
	var mode := _sel(sort_opt) if sort_opt != null else ""
	if mode == "":
		mode = "index"
	if mode == _sorted_mode:
		return
	_sorted_mode = mode
	var defs := _def_list.duplicate()
	if mode != "index":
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
	var step := 0
	match ke.keycode:
		KEY_LEFT: step = -1
		KEY_RIGHT: step = 1
		KEY_UP: step = -columns()
		KEY_DOWN: step = columns()
		KEY_ENTER, KEY_KP_ENTER:
			if selected_id >= 0 and not ke.echo:
				card_activated.emit(selected_id)
				get_viewport().set_input_as_handled()
			return
		_:
			return
	move_selection(step)
	get_viewport().set_input_as_handled()


## Playtest 2 Dec 2026: marks card widget `w` as a transformation-only form (the card list lists them
## with include_transform_only): a muted, faintly violet face, a thin Transform-coloured frame and the
## Transform blossom in a medallion on its top edge (TransformMark). No text: the details pane links
## the card it transforms from. Used by the card list's cells and its large preview.
static func mark_transform_only(w: CardWidget) -> void:
	if w.get_node_or_null("TransformOnlyMark") != null:
		return
	w.modulate = TRANSFORM_ONLY_TINT
	var m := TransformMark.new()
	m.name = "TransformOnlyMark"
	# The frame and the medallion keep their full colour under the card's tint.
	m.modulate = Color(1.0 / TRANSFORM_ONLY_TINT.r, 1.0 / TRANSFORM_ONLY_TINT.g, 1.0 / TRANSFORM_ONLY_TINT.b)
	w.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The tint of a transformation-only card (muted, a little toward the Transform violet).
const TRANSFORM_ONLY_TINT := Color(0.8, 0.76, 0.86)


## The transform-only mark drawn over a card widget (it follows the card's hover lift as its child):
## a rounded frame in the Transform colour and a dark medallion holding the blossom, centred on the
## card's top edge (between the cost coin and the Type icon). It ignores the mouse.
class TransformMark extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x / 120.0, size.y / 180.0)
		if s <= 0.0:
			return
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.border_color = Color(TransformGlyph.COLOR, 0.85)
		frame.set_border_width_all(maxi(2, int(round(2.0 * s))))
		frame.set_corner_radius_all(int(round(7.0 * s)))
		frame.anti_aliasing = true
		draw_style_box(frame, Rect2(Vector2.ZERO, size))
		var r := 12.0 * s
		var c := Vector2(size.x / 2.0, r * 0.55)
		draw_circle(c, r + 1.5 * s, Color(0, 0, 0, 0.55), true, -1.0, true)
		draw_circle(c, r, Color(0.13, 0.07, 0.17, 1.0), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 40, TransformGlyph.COLOR, maxf(1.5, 1.6 * s), true)
		TransformGlyph.draw_glyph(self, c + Vector2(0, r * 0.1), r * 0.62, TransformGlyph.COLOR)


## Playtest 2 Dec 2026: the browser's grid. Lays its cells out like the centred HFlowContainer it
## replaces (columns of equal cells, the leftover width split either side; a lone short row centred),
## but a filtered-out cell is parked far outside the scroll view instead of hidden: it keeps its drawn
## face, so a filter change that brings back 200 cards moves them instead of redrawing every face.
class CardGrid extends Container:
	## Where parked cells wait (outside any scroll view's clip: never drawn on screen, never hit).
	const PARK := Vector2(-200000, -200000)
	var _parked: Dictionary = {}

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

	func _cell_size() -> Vector2:
		for c in get_children():
			if c is Control:
				return (c as Control).get_combined_minimum_size()
		return Vector2(CardBrowser.CELL_W, CardBrowser.CELL_W)

	func _get_minimum_size() -> Vector2:
		var n := shown_count()
		if n <= 0:
			return Vector2.ZERO
		var cs := _cell_size()
		var cols := maxi(1, int(floor(size.x / cs.x)))
		return Vector2(cs.x, ceilf(float(n) / cols) * cs.y)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			update_minimum_size()
		elif what == NOTIFICATION_SORT_CHILDREN:
			_layout()

	func _layout() -> void:
		var cs := _cell_size()
		var cols := maxi(1, int(floor(size.x / cs.x)))
		var n := shown_count()
		var used := mini(cols, n)
		var inset := floorf((size.x - used * cs.x) / 2.0)
		var i := 0
		for ch in get_children():
			var c := ch as Control
			if c == null or c.top_level:
				continue
			if _parked.has(c):
				fit_child_in_rect(c, Rect2(PARK, cs))
				continue
			fit_child_in_rect(c, Rect2(Vector2(inset + (i % cols) * cs.x, floorf(float(i) / cols) * cs.y), cs))
			i += 1

	func _on_child_exiting(n: Node) -> void:
		_parked.erase(n)

	func _init() -> void:
		child_exiting_tree.connect(_on_child_exiting)


## The popup check box icons of a MultiFilter (UIStyle's check box at the popup's row size). Cached.
static var _box_icons := {}


static func box_icon(on: bool) -> Texture2D:
	if not _box_icons.has(on):
		var img := UIStyle._check_icon(on).get_image()
		img.resize(MultiFilter.BOX_PX, MultiFilter.BOX_PX, Image.INTERPOLATE_LANCZOS)
		_box_icons[on] = ImageTexture.create_from_image(img)
	return _box_icons[on]


## 2026-12-03 (owner: "the filters need to be multi-select"; batch 2 FB-1 / FB-4: "just tickboxes
## with them all selected by default, and a button at the bottom to clear all/select all"): a filter in
## the house dropdown look whose list is one tick box per value, all ticked by default (or `defaults`),
## then a separator and a button row: "Clear all" while every value is ticked, "Select all" otherwise.
## The list stays open while ticking and on the button. Closed label: every value ticked = any_text
## ("Any cost"), one = its name, several = multi_text ("Multiple costs"), none = none_text ("No costs").
## It is as wide as its longest label, so ticking never moves the row.
##
##     var f := CardBrowser.MultiFilter.new("Any Race", "Races", [["Mage", "Mage"], ["God", "God"]])
##     f.changed.connect(refresh)   # the player ticked, unticked, cleared or selected all
##     f.set_values(["God"])        # in code: no signal
class MultiFilter extends MenuButton:
	## The player ticked or unticked a value, or pressed the button row (not emitted by set_values()).
	signal changed

	## Popup check box size (px).
	const BOX_PX := 18
	## Popup index of the first value row.
	const FIRST := 0
	## The button row's labels.
	const CLEAR_ALL := "Clear all"
	const SELECT_ALL := "Select all"

	## Label with every value ticked ("Any Type").
	var any_text: String
	## Label with several (not all) values ticked ("Multiple Types").
	var multi_text: String
	## Label with nothing ticked ("No Types").
	var none_text: String
	## [label, value] per value row, in list order.
	var options: Array
	## The values ticked on reset() (every value unless given).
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
		SettingsForm.style_dropdown_button(self)
		var p := get_popup()
		p.hide_on_checkable_item_selection = false
		p.hide_on_item_selection = false   # the button row keeps the list open too
		for i in opts.size():
			p.add_check_item(String(opts[i][0]))
			p.set_item_metadata(FIRST + i, String(opts[i][1]))
		p.add_separator()
		p.add_item(CLEAR_ALL)
		p.add_theme_icon_override("checked", CardBrowser.box_icon(true))
		p.add_theme_icon_override("unchecked", CardBrowser.box_icon(false))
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
		notification(NOTIFICATION_THEME_CHANGED)

	## Popup index of the button row ("Clear all" / "Select all").
	func button_index() -> int:
		return FIRST + options.size() + 1

	## The ticked values, in list order.
	func values() -> Array:
		return _ticked.duplicate()

	## True while every value is ticked (the filter lets every card through).
	func all_ticked() -> bool:
		return _ticked.size() == options.size()

	## True while no value is ticked.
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

	## The button's label for the current ticks.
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

	## The button row's label: "Clear all" while every value is ticked, "Select all" otherwise.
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

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED:
			# The house dropdown arrow, and room for the longest label beside it.
			icon = get_theme_icon("arrow", "OptionButton")
			var f := get_theme_font("font")
			var fs := get_theme_font_size("font_size")
			var labels: Array = [any_text, multi_text, none_text]
			for o in options:
				labels.append(String(o[0]))
			var w := 0.0
			for t in labels:
				w = maxf(w, f.get_string_size(String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			var sb := get_theme_stylebox("normal")
			var iw := icon.get_width() if icon != null else 0
			custom_minimum_size.x = ceilf(w + sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) + iw + get_theme_constant("h_separation"))
