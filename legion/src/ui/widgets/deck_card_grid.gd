class_name DeckCardGrid
extends VBoxContainer
## A deck as small card fronts in a tight grid, one tile per copy (owner feedback 6 Dec 2026, D9 / P5): the
## Main Deck and the Extra Deck as two groups, each under a small GiltSection header with its count. Shared by
## the deck builder's right panel and the series draft's "Your draft" panel.
##
## `sync(counts)` lays the grid out from card id -> copies: tiles are reused and only reordered (canonical
## catalogue order, F17; copies side by side), so a hover and the scroll survive every edit. A group with no
## card hides. Tiles fit the grid's width: `columns` to a row, `gap` apart, at the card's aspect.
##
## Hovering a tile floats its rules back (`preview`, a big card turned to its back) beside `preview_anchor`, on
## `preview_layer` (attach_preview); without a layer nothing floats. Tiles emit through the grid:
## `tile_entered` / `tile_exited` (hover), `tile_pressed` (left click) and `tile_right_pressed` (details).
##
##     var grid := DeckCardGrid.new()
##     grid.attach_preview(fx_layer, panel)
##     grid.tile_right_pressed.connect(func(t): inspect(t))
##     grid.sync({36: 2, 56: 1})

signal tile_entered(tile: Tile)
signal tile_exited(tile: Tile)
signal tile_pressed(tile: Tile)
signal tile_right_pressed(tile: Tile)

## Columns of the grid and the gap between the small cards (px).
const COLS := 4
const GAP := 5
## The floating rules back of a hovered tile, and its gap to the anchor's left edge. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (240 x 339.3 before).
## Owner, 8 Dec 2026: bigger on the deck list and the draft list (240 x 360 before).
const PREVIEW := Vector2(300, 450)
const PREVIEW_GAP := 18.0
## Seconds the floating rules back stays after the pointer leaves its tile (owner, 18 Dec 2026, #6: it flickered while
## moving between cards). The next tile takes it over at once.
const PREVIEW_HOLD := 0.2
## Group keys in display order.
const KEYS := ["main", "extra"]

var columns := COLS
var gap := GAP
## Tiles take clicks (the builder removes a copy): a pointing hand; false leaves the arrow (right-click
## still opens the details).
var clickable := true
## "main" / "extra" -> {box (the group), list (the GridContainer of tiles), value (the header's count Label)}.
var sections: Dictionary = {}
## card id -> its tiles, one per copy. Mutated in place by sync (never reassigned: callers may hold it).
var tiles_by_id: Dictionary = {}
var tile_size := Vector2(64, 96)
## Creates a tile (the builder makes its own subclass); default: a plain Tile.
var tile_factory: Callable
## Owner, 10 Dec 2026 (evening): the tiles wear the variant of their copy (sync's `variants`) and the player's chosen
## border, with a small finish badge; copies past the ones owned (sync's `limits`) are dimmed with a lock. The deck
## builder sets it; the draft's panel leaves plain cards.
var cosmetics := false
## The floating rules back (null until attach_preview), the layer it floats on and the control it sits beside.
var preview: CardWidget
var preview_layer: Control
var preview_anchor: Control
var _hold: Tween
## Card id -> its index in the catalogue (the order of the tiles).
var _order: Dictionary = {}
var _views: Dictionary = {}


func _init(p_columns: int = COLS, p_gap: int = GAP, header_px: int = 12) -> void:
	name = "DeckList"
	columns = p_columns
	gap = p_gap
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order = CardBrowser.catalogue_index()
	for key in KEYS:
		var box := VBoxContainer.new()
		box.name = "MainDeck" if key == "main" else "ExtraDeck"
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.visible = false
		add_child(box)
		var sec := GiltSection.new("Main deck" if key == "main" else "Extra deck", header_px)
		sec.name = "Header"
		var val := Gilt.heading("0", header_px + 1, DeckView.COUNT_INK, 1.0, false, 700)
		val.name = "Value"
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sec.add_child(val)
		box.add_child(sec)
		var list := GridContainer.new()
		list.name = "Cards"
		list.columns = columns
		list.add_theme_constant_override("h_separation", gap)
		list.add_theme_constant_override("v_separation", gap)
		list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(list)
		sections[key] = {"box": box, "list": list, "value": val}
	resized.connect(fit_tiles)


# ------------------------------------------------------------ queries

## Every tile in display order (Main, then Extra; catalogue order, copies side by side).
func tiles() -> Array:
	var out: Array = []
	for key in KEYS:
		for t in (sections[key]["list"] as GridContainer).get_children():
			if not t.is_queued_for_deletion():
				out.append(t)
	return out


## The tiles of card `id`, one per copy (empty when it is not shown).
func tiles_of(id: int) -> Array:
	return (tiles_by_id.get(id, []) as Array).filter(func(t): return is_instance_valid(t) and not t.is_queued_for_deletion())


## Copies shown in group `key` ("main" / "extra").
func total(key: String) -> int:
	return (sections[key]["list"] as GridContainer).get_child_count()


## The group header of `key` (its GiltSection, with the count Label "Value" in it).
func header(key: String) -> GiltSection:
	return (sections[key]["box"] as Node).get_node("Header") as GiltSection


# ------------------------------------------------------------ sync

## Lays the grid out from `counts` (card id -> copies): one tile per copy, reused and reordered. With `cosmetics`,
## `variants` (card id -> variant keys, one per copy in order) dresses each copy and `limits` (card id -> copies the
## deck may hold) locks the copies past it.
func sync(counts: Dictionary, variants: Dictionary = {}, limits: Dictionary = {}) -> void:
	for id in tiles_by_id.keys():
		var have: Array = tiles_by_id[id]
		var want := int(counts.get(id, 0))
		while have.size() > want:
			var gone: Control = have.pop_back()
			hide_preview(gone as Tile)
			if gone.get_parent() != null:
				gone.get_parent().remove_child(gone)
			gone.queue_free()
		if have.is_empty():
			tiles_by_id.erase(id)
	var groups := {"main": [], "extra": []}
	var totals := {"main": 0, "extra": 0}
	for id in counts.keys():
		if int(counts[id]) <= 0:
			continue
		var key := "extra" if DeckStore.is_extra(int(id)) else "main"
		groups[key].append(int(id))
		totals[key] += int(counts[id])
	for key in KEYS:
		var sec: Dictionary = sections[key]
		var list: GridContainer = sec["list"]
		var ids := sorted_ids(groups[key], _order)
		var at := 0
		for id in ids:
			if not tiles_by_id.has(id):
				tiles_by_id[id] = []
			var have: Array = tiles_by_id[id]
			while have.size() < int(counts[id]):
				have.append(_make_tile(id))
			for ci in have.size():
				var t: Tile = have[ci]
				if cosmetics:
					var vkeys: Array = variants.get(id, [])
					var vkey := String(vkeys[ci]) if ci < vkeys.size() else "common"
					t.set_variant(vkey, OwnershipUi.variant_view(view_of(id), vkey, CardCollection.border_of(id)))
					t.set_unowned(limits.has(id) and ci >= int(limits[id]))
				if t.get_parent() != list:
					if t.get_parent() != null:
						t.get_parent().remove_child(t)
					list.add_child(t)
				if t.get_index() != at:
					list.move_child(t, at)
				at += 1
		(sec["value"] as Label).text = str(totals[key])
		(sec["box"] as Control).visible = not ids.is_empty()


## Card ids in canonical catalogue order (F17): by `index_of` (card id -> catalogue index), unknown ids last
## by id.
static func sorted_ids(ids: Array, index_of: Dictionary) -> Array:
	var out := ids.duplicate()
	out.sort_custom(func(a, b):
		var ia: int = index_of.get(int(a), 1 << 30)
		var ib: int = index_of.get(int(b), 1 << 30)
		if ia != ib:
			return ia < ib
		return int(a) < int(b))
	return out


## The card view of card `id` (cached; a series card summary as a view).
func view_of(id: int) -> Dictionary:
	if not _views.has(id):
		_views[id] = MatchView.summary_view(Series.card_summary(id))
	return _views[id]


func _make_tile(id: int) -> Tile:
	var t: Tile = tile_factory.call() if tile_factory.is_valid() else Tile.new()
	t.bind(view_of(id), tile_size)
	if not clickable:
		t.mouse_default_cursor_shape = Control.CURSOR_ARROW
	t.mouse_entered.connect(func():
		show_preview(t)
		tile_entered.emit(t))
	t.mouse_exited.connect(func():
		release_preview(t)
		tile_exited.emit(t))
	t.pressed.connect(func(_w): tile_pressed.emit(t))
	t.right_pressed.connect(func(_w): tile_right_pressed.emit(t))
	return t


## Sizes every tile to the grid's width: `columns` to a row, `gap` apart, the card's aspect.
func fit_tiles() -> void:
	var sz := tile_size_for(size.x, columns, gap)
	if sz == Vector2.ZERO or sz.is_equal_approx(tile_size):
		return
	tile_size = sz
	for id in tiles_by_id:
		for t in tiles_by_id[id]:
			if is_instance_valid(t):
				GameUi.resize_card(t, sz)


## The tile size for a grid `w` px wide with `cols` columns `gap_px` apart (ZERO for no width).
static func tile_size_for(w: float, cols: int, gap_px: int) -> Vector2:
	if w <= 0.0:
		return Vector2.ZERO
	var tw := floorf((w - (cols - 1) * gap_px) / cols)
	return Vector2(tw, roundf(tw / GiltCardFace.ASPECT * 10.0) / 10.0)


# ------------------------------------------------------------ hover preview

## Floats a hovered tile's rules back on `layer`, beside `anchor` (left of it, level with the tile, kept
## within the anchor's height). Returns the preview card.
func attach_preview(layer: Control, anchor: Control) -> CardWidget:
	preview_layer = layer
	preview_anchor = anchor
	if preview == null or not is_instance_valid(preview):
		preview = CardWidget.new()
		preview.name = "RowPreview"
		preview.auto_hover = false
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.visible = false
	if preview.get_parent() != layer:
		if preview.get_parent() != null:
			preview.get_parent().remove_child(preview)
		layer.add_child(preview)
	return preview


## The preview card while it shows, else null.
func shown_preview() -> CardWidget:
	return preview if preview != null and is_instance_valid(preview) and preview.visible else null


## Shows tile `t`'s rules back beside the anchor (nothing without a preview layer).
func show_preview(t: Tile) -> void:
	if preview == null or not is_instance_valid(preview) or preview_layer == null or not is_instance_valid(preview_layer):
		return
	if t == null or not t.is_inside_tree() or t.is_queued_for_deletion():
		return
	_end_hold()
	preview.setup(t.view, "big")
	preview.flip_on_hover = false
	preview.flip_t = 1.0
	GameUi.resize_card(preview, PREVIEW)
	var rr := t.get_global_rect()
	var pr := preview_anchor.get_global_rect() if preview_anchor != null and is_instance_valid(preview_anchor) else rr
	var origin := preview_layer.get_global_rect().position
	var y := clampf(rr.get_center().y - PREVIEW.y / 2.0, pr.position.y, maxf(pr.position.y, pr.end.y - PREVIEW.y))
	preview.position = Vector2(pr.position.x - PREVIEW.x - PREVIEW_GAP, y) - origin
	preview.visible = true
	preview.set_meta("tile", t.get_instance_id())


## #6: the pointer left tile `t`: its preview goes PREVIEW_HOLD s later, unless a tile shows it again first.
func release_preview(t: Tile) -> void:
	if shown_preview() == null or t == null or int(preview.get_meta("tile", 0)) != t.get_instance_id():
		return
	_end_hold()
	if not is_inside_tree():
		hide_preview(t)
		return
	_hold = create_tween()
	_hold.tween_interval(PREVIEW_HOLD)
	_hold.tween_callback(hide_preview.bind(t))


func _end_hold() -> void:
	if _hold != null and _hold.is_valid():
		_hold.kill()
	_hold = null


## Hides the preview at once when it shows tile `t`.
func hide_preview(t: Tile) -> void:
	if preview == null or not is_instance_valid(preview) or t == null:
		return
	if preview.has_meta("tile") and int(preview.get_meta("tile")) == t.get_instance_id():
		_end_hold()
		preview.visible = false


func _exit_tree() -> void:
	# The preview floats on another layer: it goes with the grid.
	if preview != null and is_instance_valid(preview) and preview.get_parent() != null and preview.get_parent() != self:
		preview.visible = false


## One deck card (D9, owner 6 Dec 2026): the card's front at the grid's size, no turn on hover (the rules
## back floats beside the panel instead). A disabled card (a game plays without it) is dimmed. Emits
## CardWidget's `pressed(widget)` and `right_pressed(widget)`.
class Tile extends CardWidget:
	var card_id := -1

	## Shows card view `v` at size `sz`.
	func bind(v: Dictionary, sz: Vector2) -> Tile:
		setup(v, "mini")
		card_id = int(v.get("id", -1))
		name = "Tile%d" % card_id
		flip_on_hover = false
		auto_hover = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		GameUi.resize_card(self, sz)
		if CardDB.is_disabled(card_id):
			set_marks(false, false, true)
		return self

	## The variant this copy wears (cosmetics grids; "common" by default).
	var variant := "common"

	## Dresses the tile as variant `key` with card view `v` (rebinds only when it changed). The card's own finish
	## and art show the variant: nothing is drawn over it (owner, 11 Dec 2026: no finish dot on the card).
	func set_variant(key: String, v: Dictionary) -> void:
		if key != variant or v.hash() != view.hash():
			variant = key
			var sz: Vector2 = size
			setup(v, "mini")
			card_id = int(v.get("id", card_id))
			if sz != Vector2.ZERO:
				GameUi.resize_card(self, sz)

	## Copies past the ones owned: dimmed with the lock (the deck cannot be played until it is fixed).
	func set_unowned(on: bool) -> void:
		OwnershipUi.set_locked(self, on)

	## True while the copy shows as not owned.
	func unowned() -> bool:
		return OwnershipUi.shows_locked(self)

	## A short warm flash when a copy lands (F24).
	func flash() -> void:
		if UIStyle.reduce_motion or not is_inside_tree():
			return
		var tw := create_tween()
		tw.tween_property(self, "fx_flash", 0.0, UIStyle.dur(0.4)).from(0.8)
