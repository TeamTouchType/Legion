class_name DeckBuilder
extends Control
## The deck builder (Gilt redesign, owner 5 Dec 2026, deck-builder.png; owner feedback 6 Dec 2026, D8-D10,
## D12; 7 Dec 2026, DS1 / DS2). The top bar with the DECKS tab active and the "< DECKS" crumb back to the deck
## list; the shared CardBrowser (search, filters, pages of Gilt cards that flip to their rules on hover, each
## with its "N in deck" pips) filling the width the deck panel leaves; and the thin deck panel on the right:
## DECK, the card count and the composition button (a bar chart: shows and hides the DeckCompositionCharts
## over the deck's cards), the deck's name and its description as DeckInlineEdits (DS1: an edit button each;
## while editing, confirm and cancel; a confirmed edit changes the working deck, Save Deck stores it), then
## the deck as small card fronts in a tight grid, one per copy, Main Deck and Extra Deck as two sections, and
## Save Deck (B4, owner 7 Dec 2026: a save that succeeds returns to the deck list, which opens on the saved deck;
## B6: a click on the name or the description opens its editor, as its edit button). Hovering a deck card
## floats its rules back beside the panel. The deck is a flat id list; Fusion / Arcane / Spirit cards go to
## the Extra Deck automatically. Size is capped by DeckStore (99 combined, 15 Extra, F16) with no visible
## limit: Add simply becomes unavailable. Presentation only: persists through DeckStore.
##
## Input (no drag and drop): left-click a grid card to add a copy (it flies to its place in the deck), a
## deck card to remove one copy; right-click opens the Card Details (with Add To Deck). Keyboard: arrows move
## the grid selection, Enter or + adds the shown card (the last one hovered or picked), - removes one, Esc =
## Back (with the unsaved-changes question) unless the details, a question, the composition or an editor is
## open (Esc cancels the editor). Edits update `counts` at once; the fly and sound (F24) are presentation on
## top and never gate input. Unsaved changes (DS2) are the difference between the working deck (name, cards,
## description, a name or description still being typed included) and the deck as last loaded or saved: an
## edit undone, or an untouched copy, leaves nothing to ask about.
## The deck list (DeckListScreen) holds the deck operations around editing: new, copy, delete, rename.
##
## Card collection (owner, 10 Dec 2026, evening; design/card-collection.md): a custom deck holds a card at most as many
## times as copies are owned (CardCollection.deck_limit; Basic Units too since 11 Dec 2026). A card with no copy is
## locked in the list (dimmed, the lock, its gem price under it as plain text; still inspectable); each card's line
## reads "×2" (owned), "1/2 in deck", in pale gold once every copy is in. Owner, 11 Dec 2026 ("unlock behaviour
## should be the same on deck builder, but customisation should not be available there"; later: "we don't need the
## confirmation dialog for unlocking a card, just unlock it with one click"): a click on a locked card buys its first
## copy at once (buy_card: the gems fly to the card, the lock lifts; short of gems: deny, a shake and the reason), and
## a click on a card whose every owned copy is already in the deck opens BuyCardDialog as "Buy another copy" (a
## further copy costs more for a Unit, so it is still confirmed); Buy buys the copy and the next click adds it. Deck caps still refuse with the deny sound, a shake and the
## reason. No Customise here. Each copy in the deck wears one of the player's variants (`variants`: card id ->
## keys, one per copy, kept in variant order; saved with the deck, DeckStore "variants"): adding a card of which more
## than one variant has a copy not yet in the deck opens the VariantPicker (one: it is added directly); the deck's
## small cards wear their variant with a finish badge and a click removes that very copy. A deck saved before
## (or copied) that holds more copies than are owned opens intact: the extra copies show locked, "Buy missing" under
## the deck buys them all, and the deck saves as it is (it cannot start a game until complete: DeckStore).

## Back (to the deck list).
signal closed
## The COLLECTION tab (after the unsaved-changes question).
signal collection_requested

## The deck panel's least width (D8, owner 6 Dec 2026: 316 px). Owner, 8 Dec 2026: the panel takes the page's width
## beside the card list (much wider; ~560 px at 1600 x 1000).
const PANEL_W := 316
## The deck's cards (D9): columns of the tight grid and the gap between the small cards (DeckCardGrid). Owner, 8 Dec
## 2026: six to a row in the wider panel, each a bit bigger than the four of the old 316 px panel.
const TILE_COLS := 6
## The card list (owner, 8 Dec 2026): four cards across at the size the pages had (216 px), at the page's left, one
## scrolling list (it was pages of four by two, centred in the room the panel left).
const CATALOGUE_COLS := 4
const CATALOGUE_W := 966.0
const TILE_GAP := DeckCardGrid.GAP
## Gap between the status toast and the bottom edge of the page.
const TOAST_GAP := 24
## Fly animation (F24): seconds, and how many ghost cards may be in flight at once.
const FLY_TIME := 0.34
const MAX_GHOSTS := 6
## The remove animation (owner, 11 Dec 2026: the add's fly in reverse, "fading and growing to the left"): the removed
## copy grows to LEAVE_SCALE while it drifts LEAVE_DRIFT px left, towards the card list, and fades, over FLY_TIME.
const LEAVE_SCALE := 1.5
const LEAVE_DRIFT := 110.0
## The floating card back a hovered deck card shows beside the panel.
const ROW_PREVIEW := DeckCardGrid.PREVIEW

## card id -> copies in the working deck
var counts: Dictionary = {}
## card id -> the variant key of each copy (CardCollection variant keys), in variant order; as long as counts[id].
var variants: Dictionary = {}
## The deck's name: the editor field of the name's DeckInlineEdit (its text is the name at rest too).
var deck_name_edit: LineEdit
## True while the working deck differs from the deck as last loaded or saved (DS2, owner 7 Dec 2026: a
## sticky flag asked about edits that had been undone). Setting false takes the working deck as saved;
## setting true marks it changed until the next load or save.
var dirty: bool:
	get:
		return _forced_dirty or (deck_name_edit != null and _desc != null and _state() != _baseline)
	set(v):
		_forced_dirty = v
		if not v and deck_name_edit != null and _desc != null:
			_baseline = _state()
		_update_actions()
## The shared catalogue browser (filters + grid).
var browser: CardBrowser
## The top bar (crumb, tabs, coins).
var header: GiltTopBar

var _loaded_name: String = ""
## The deck as last loaded or saved ({name, cards, description}: see _state()).
var _baseline: Dictionary = {}
var _forced_dirty := false
var _panel: GiltPanel
var _count_label: Label
## The name and the description as inline edits (DS1); _desc is the description's editor box.
var _title: DeckInlineEdit
var _desc_edit: DeckInlineEdit
var _desc: DeckDescription
## The composition (D10, DL2): hidden until the chart button shows it over the deck's cards.
var _stats: DeckCompositionCharts
var _stats_box: VBoxContainer
## The undo toast of the last removal (owner, 9 Dec 2026, batch 4).
var undo_toast: DeckUndoToast
var _stats_btn: ChartButton
var _deck_scroll: SmoothScroll
## The deck's cards: the shared tight grid (DeckCardGrid), Main Deck and Extra Deck.
var _grid: DeckCardGrid
var _deck_box: VBoxContainer
var _empty_note: Control
## "main" / "extra" -> {box, list (the GridContainer of tiles), value (the header's count Label)}: the grid's.
var _sections: Dictionary = {}
## card id -> its deck cards, one DeckCardTile per copy (the grid's; reused so hover and scroll survive).
var _deck_tiles: Dictionary = {}
var _main_n := 0
var _extra_n := 0
var _save_btn: GiltButton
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
## The variant picker while it is open (null otherwise).
var _picker: VariantPicker
## The removed copies' variant keys the undo toast would put back (card id -> keys, last removed last).
var _undo_keys: Dictionary = {}
## The strip under the deck naming the copies the deck lacks, with Buy missing (hidden when complete).
var _missing: MissingStrip


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh_deck()
	dirty = false
	SteamBridge.set_presence("deck_building")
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
	return DeckCardGrid.sorted_ids(ids, index_of)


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
	var own := own_block_reason(id)
	if own != "":
		return own
	return DeckStore.add_block_reason(_main_n, _extra_n, id)


## Why the copies owned stop one more copy of `id` joining the deck ("" when they do not): none owned, or every
## owned copy already in (owner, 10 Dec 2026, evening).
func own_block_reason(id: int) -> String:
	if not CardDB.has(id) or CardCollection.is_free(id):
		return ""
	var have := CardCollection.owned_count(id)
	if have <= 0:
		return NOT_OWNED_REASON
	if int(counts.get(id, 0)) >= have:
		return ALL_IN_REASON % have if have > 1 else ONE_IN_REASON
	return ""


## own_block_reason(): no copy owned, every copy (several, one) already in.
const NOT_OWNED_REASON := "Buy a copy to add this card."
const ALL_IN_REASON := "All %d copies you own are in the deck."
const ONE_IN_REASON := "The one copy you own is in the deck."


## The variants of card `id` with a copy not yet in the deck: [{"key", "owned", "free" (-1: unlimited)}] in variant
## order. A free card's Common is always there (unlimited).
func free_variants(id: int) -> Array:
	var used := {}
	for k in variants.get(id, []):
		used[k] = int(used.get(k, 0)) + 1
	var out := []
	var free_card := CardCollection.is_free(id)
	for v in CardCollection.variants(id):
		var k := String(v["key"])
		if free_card and k == "common":
			out.append({"key": k, "owned": int(v["count"]), "free": -1})
			continue
		var left := int(v["count"]) - int(used.get(k, 0))
		if left > 0:
			out.append({"key": k, "owned": int(v["count"]), "free": left})
	return out


## The keys of `keys` in variant order (Common first, then Foil, Gilded, Holographic, the alt arts).
static func sorted_variants(keys: Array) -> Array:
	var order := CardCollection.variant_order()
	var out := keys.duplicate()
	out.sort_custom(func(a, b): return order.find(String(a)) < order.find(String(b)))
	return out


## The deck's variant choices as DeckStore saves them ({"<id>": [keys]}).
func variants_map() -> Dictionary:
	var out := {}
	for id in variants:
		if int(counts.get(id, 0)) > 0:
			out[str(id)] = (variants[id] as Array).duplicate()
	return out


## The copies a deck may hold of each card in it (card id -> limit; free cards left out): the deck grid locks the rest.
func _limits() -> Dictionary:
	var out := {}
	for id in counts:
		if not CardCollection.is_free(int(id)):
			out[id] = CardCollection.owned_count(int(id))
	return out


## add_block_reason() of a transformation-only form (never shown: the card's look says it).
const TRANSFORM_ONLY_REASON := "A transformed form is not put in a deck."


## Adds up to `n` copies of card `id`, stopping at the deck caps and the copies owned. Each copy takes variant `key`
## while one of it is free, else the first free variant. Returns the copies added.
func add_card(id: int, n: int = 1, key: String = "") -> int:
	var added := 0
	for i in n:
		if add_block_reason(id) != "":
			break
		var free := free_variants(id)
		var k := "common"
		if not free.is_empty():
			k = String(free[0]["key"])
			for f in free:
				if String(f["key"]) == key:
					k = key
		var keys: Array = variants.get(id, [])
		keys.append(k)
		variants[id] = sorted_variants(keys)
		counts[id] = int(counts.get(id, 0)) + 1
		if DeckStore.is_extra(id):
			_extra_n += 1
		else:
			_main_n += 1
		added += 1
	if added > 0:
		_refresh_deck()
		_update_cell(id)
	return added


## Removes one copy of card `id` (no-op when absent; never goes below zero): the copy at `index` among its copies
## (variant order; -1: the last one).
func remove_card(id: int, index: int = -1) -> bool:
	if int(counts.get(id, 0)) <= 0:
		return false
	var keys: Array = variants.get(id, [])
	var at := index if index >= 0 and index < keys.size() else keys.size() - 1
	if at >= 0 and at < keys.size():
		_last_removed_key = String(keys[at])
		keys.remove_at(at)
	counts[id] = int(counts[id]) - 1
	if int(counts[id]) <= 0:
		counts.erase(id)
		variants.erase(id)
	_recount()
	_refresh_deck()
	_update_cell(id)
	return true


## Sets the search text and refreshes the catalogue.
func set_filters(query: String) -> void:
	browser.set_query(query)


## The variant key of the copy remove_card() took out last.
var _last_removed_key := "common"


## Starts an empty, unnamed deck.
func new_deck() -> void:
	counts = {}
	variants = {}
	_title.set_value("")
	_desc_edit.set_value("")
	_loaded_name = ""
	_clear_name_error()
	_after_replace()
	dirty = false


## Replaces the working deck with `cards` under `name`, described by `description`, its copies wearing `vmap`
## (DeckStore "variants"; resolved against the copies owned) (not dirty). Never trims: a deck saved before the caps
## (or holding more copies than are owned) opens intact and can only shrink until it is legal again.
func load_cards(name: String, cards: Array, description: String = "", vmap: Dictionary = {}) -> void:
	counts = {}
	variants = {}
	for id in cards:
		if CardDB.has(int(id)):
			counts[int(id)] = int(counts.get(int(id), 0)) + 1
	var deck := {"cards": cards, "variants": vmap}
	for id in counts:
		variants[id] = sorted_variants(DeckStore.variants_for(deck, int(id)))
	_title.set_value(name)
	_desc_edit.set_value(description)
	_loaded_name = name
	_clear_name_error()
	_after_replace()
	dirty = false


## Opens saved deck `n` (the deck list's Edit Deck); false when there is no such deck.
func open_saved(n: String) -> bool:
	for dk in DeckStore.list():
		if dk["name"] == n:
			load_cards(n, dk["cards"], String(dk.get("description", "")), dk.get("variants", {}))
			return true
	return false


## An unsaved copy of `cards` named `n` (a structure deck's Copy Deck, the deck list's copies). Save Deck is
## available (the copy is not saved yet), but leaving an untouched copy asks nothing (DS2: nothing changed).
func start_copy(n: String, cards: Array) -> void:
	load_cards(n, cards)
	_loaded_name = ""
	_refresh_deck()


## The working deck as compared for unsaved changes: name (trimmed), cards (sorted ids), description; a
## name or description still being typed counts as typed.
func _state() -> Dictionary:
	return {"name": deck_name_edit.text.strip_edges(), "cards": counts_to_cards(counts), "description": _desc.text,
		"variants": DeckStore.clean_variants(variants_map(), counts_to_cards(counts))}


## True when leaving now would lose something: the working deck differs from what was loaded or saved.
func has_unsaved_changes() -> bool:
	return dirty and not counts.is_empty()


## Takes a name or description still being edited (Save Deck applies what is typed).
func _apply_open_edits() -> void:
	if _title.is_editing():
		_title.confirm()
	if _desc_edit.is_editing():
		_desc_edit.confirm()


## Saves the working deck under its name; false (with an inline message by the name field) when
## unnamed or over the deck caps.
func save() -> bool:
	_apply_open_edits()
	var n := deck_name_edit.text.strip_edges()
	if n == "":
		_title.begin_edit()
		_say("Give the deck a name before saving.", true)
		return false
	var cards := counts_to_cards(counts)
	var err := DeckStore.validate(cards)
	if err != "":
		_say(err, true)
		return false
	DeckStore.save_deck(n, cards, _desc.text, 0, variants_map())
	_loaded_name = n
	_title.set_value(n)
	_clear_name_error()
	dirty = false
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
	DeckStore.rename_deck(_loaded_name, n, counts_to_cards(counts), _desc.text, variants_map())
	_say("Renamed \"%s\" to \"%s\"." % [_loaded_name, n])
	_loaded_name = n
	_title.set_value(n)
	_clear_name_error()
	dirty = false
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


## The first deck card of card `id` (null when it is not in the deck): emit its `pressed` /
## `right_pressed`, hover it (`mouse_entered`).
func deck_widget(id: int) -> DeckCardTile:
	var t := deck_tiles_of(id)
	return t[0] if not t.is_empty() and counts.has(id) else null


## The deck cards of card `id`, one per copy.
func deck_tiles_of(id: int) -> Array:
	return (_deck_tiles.get(id, []) as Array).filter(func(t): return is_instance_valid(t) and not t.is_queued_for_deletion())


## Every deck card in display order (Main, then Extra; catalogue order, copies side by side).
func deck_tiles() -> Array:
	var out: Array = []
	for key in ["main", "extra"]:
		for r in (_sections[key]["list"] as GridContainer).get_children():
			if not r.is_queued_for_deletion():
				out.append(r)
	return out


## The deck's description as typed.
func description() -> String:
	return _desc.text


## The description's editor box (under the name; its text is the description at rest too).
func description_box() -> DeckDescription:
	return _desc


## The name as an inline edit (DS1).
func title_edit() -> DeckInlineEdit:
	return _title


## The description as an inline edit (DS1).
func description_edit() -> DeckInlineEdit:
	return _desc_edit


## The floating card a hovered deck card shows (its rules back), or null when none is shown.
func hover_preview() -> CardWidget:
	return _row_preview if _row_preview.visible else null


## The composition charts, shown or not.
func stats() -> DeckCompositionCharts:
	return _stats


## True while the composition shows above the deck's cards.
func stats_shown() -> bool:
	return _stats_box.visible


## Shows or hides the composition (the chart button).
func set_stats_shown(on: bool) -> void:
	_stats_box.visible = on
	_empty_note.visible = not on and _main_n + _extra_n == 0
	_deck_scroll.visible = on or _main_n + _extra_n > 0
	if on:
		_deck_scroll.scroll_vertical = 0
	_stats_btn.set_pressed_no_signal(on)
	_stats_btn.queue_redraw()


## The chart button by the deck's name.
func stats_button() -> BaseButton:
	return _stats_btn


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


## The AP curve (copies per cost 0, 1, 2, 3, 4+) of the composition.
func curve_values() -> Array:
	return _stats.curve.duplicate()


## The composition's Types as [[type, copies], ...].
func type_values() -> Array:
	return _stats.types.duplicate()


## Ghost cards currently flying: adds (F24) and removed copies leaving (dev/test helper).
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
	var src := CardInspector.source_rect(w) if w != null else Rect2()
	return CardInspector.open(self, MatchView.summary_view(_summary(id)), Callable(), src, {
		"owned": true,
		"add": func(cid: int) -> bool: return _add_from_details(cid),
		"can_add": func(cid: int) -> bool: return add_block_reason(cid) == "",
		"count": func(cid: int) -> int: return int(counts.get(cid, 0)),
		"deck_name": deck_name_edit.text.strip_edges(),
	})


func _add_from_details(id: int) -> bool:
	_show(id)
	if add_block_reason(id) == "" and free_variants(id).size() > 1:
		# The variant picker takes over from the details (it never opens under them).
		CardInspector.close_all()
		open_variant_picker(id)
		return true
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
	if own_block_reason(_preview_id) != "" and CardDB.is_collectible(_preview_id):
		# Owner, 11 Dec 2026: a locked card unlocks with one click (its first copy, no confirmation); every owned copy
		# already in: "Buy another copy" asks first (the price of a further copy rises for a Unit).
		if OwnershipUi.is_locked(_preview_id):
			if buy_card(_preview_id).is_empty():
				var why := CardCollection.buy_block_reason(_preview_id)
				if why != "" and not GemShortDialog.is_short(why):   # short of gems: GemShortDialog asks instead
					_say(why)
		else:
			confirm_buy(_preview_id)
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
	var free := free_variants(id)
	if free.size() > 1:
		open_variant_picker(id, free)
		return true
	_add_copy(id, String(free[0]["key"]) if not free.is_empty() else "", from)
	return true


## Adds one copy of `id` in variant `key` with the add sound and the fly from `from` (F24).
func _add_copy(id: int, key: String, from: Rect2) -> void:
	add_card(id, 1, key)
	Sfx.play("deck_add", 0.0, 0.04)
	_pop(_cell_tag(id))
	_queue_fly(id, from, key)


## Opens the variant picker for card `id` over its variants with a free copy `opts` (free_variants); the picked one is
## added, flying from its card in the picker. Returns the picker.
func open_variant_picker(id: int, opts: Array = []) -> VariantPicker:
	if _picker != null and is_instance_valid(_picker):
		_picker.queue_free()
	_picker = VariantPicker.create(id, opts if not opts.is_empty() else free_variants(id))
	_picker.picked.connect(func(key: String, r: Rect2):
		if add_block_reason(id) == "":
			_add_copy(id, key, r))
	_picker.closed.connect(func(): _picker = null)
	_picker.open(self)
	return _picker


## The variant picker while it is open (null otherwise).
func variant_picker() -> VariantPicker:
	return _picker if _picker != null and is_instance_valid(_picker) and _picker.is_open() else null


## Opens BuyCardDialog for card `id`: "Buy another copy" when copies are owned (every one already in the deck; a
## locked card is bought in one click by ui_add, but this still asks "Buy this card" when called for one). Buy buys a
## copy (buy_card). Returns the dialog (the open one when one already shows).
func confirm_buy(id: int) -> BuyCardDialog:
	if buy_dialog_open():
		return _overlay as BuyCardDialog
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	var d := BuyCardDialog.open_for(self, id, func(): buy_card(id), "Deck builder", CardCollection.owned_count(id) > 0)
	_overlay = d
	return d


## True while the "Buy this card" dialog is open.
func buy_dialog_open() -> bool:
	return is_instance_valid(_overlay) and _overlay is BuyCardDialog and not _overlay.is_queued_for_deletion()


## Buys a copy of card `id` (a click on a locked card; Buy in "Buy another copy"): OwnershipUi.buy, the gems flying to its card (or `target`),
## then its line and the deck's locks follow. Returns the new copy ({} when nothing was bought: the card shakes).
func buy_card(id: int, target: Control = null) -> Dictionary:
	var w := browser.cell_widget(id)
	if target == null and w != null and w.is_visible_in_tree():
		target = w
	var copy := OwnershipUi.buy(id, self, target, browser.cell(id))
	if not copy.is_empty():
		_update_cell(id, true)
		_refresh_deck()
		_pop(_cell_tag(id))
	return copy


## Buys every copy the deck lacks (Buy missing under the deck), one purchase each. Short of the strip's total: nothing is
## bought, the deny sound and GemShortDialog (owner, 14 Dec 2026, #13). Returns the copies bought.
func buy_missing() -> int:
	var bought := 0
	var before := GemBank.total()
	var problems := DeckStore.deck_problems(counts_to_cards(counts))
	if not problems.is_empty() and before < MissingStrip.price_of(problems):
		GemShortDialog.ask(self)
		return 0
	for p in problems:
		var id := int(p["id"])
		for i in int(p["need"]) - int(p["have"]):
			if CardCollection.buy_copy(id).is_empty():
				break
			bought += 1
			_update_cell(id, true)
	if bought > 0:
		Sfx.play(OwnershipUi.BUY_SFX)
		var counter := OwnershipUi.gem_counter(self)
		if counter != null and counter.has_method("count_from"):
			counter.call("count_from", before)
		if _missing != null:
			OwnershipUi.fly_gems(self, _deck_scroll)
		_refresh_deck()
	else:
		Sfx.play("deny")
		if _missing != null:
			OwnershipUi.shake(_missing.buy_button)
	return bought


## The strip under the deck naming the copies it lacks (hidden while the deck is complete).
func missing_strip() -> MissingStrip:
	return _missing


## Remove (- or a deck-row click) one copy of the shown card, with sound: the copy at `index` among its copies (a
## deck card's click: that very copy), else the last.
func ui_remove(index: int = -1) -> bool:
	if _preview_id < 0 or int(counts.get(_preview_id, 0)) <= 0:
		Sfx.play("deny")
		return false
	var id := _preview_id
	var leaving := _leaving_snapshot(id, index)
	remove_card(id, index)
	Sfx.play("deck_remove", 0.0, 0.04)
	_pop(_cell_tag(id))
	_leave(leaving)
	if undo_toast != null:
		if undo_toast.card_id != id or not undo_toast.visible:
			_undo_keys = {}
		var ks: Array = _undo_keys.get(id, [])
		ks.append(_last_removed_key)
		_undo_keys[id] = ks
		undo_toast.show_removed(id, String(CardDB.get_def(id).get("name", "")))
	return true


## Undo (the toast's button, or Cmd/Ctrl+Z while it shows): puts back the `n` copies of card `id` the toast names, in
## the variants they wore.
func undo_remove(id: int, n: int) -> void:
	if id < 0 or n <= 0:
		return
	var keys: Array = _undo_keys.get(id, [])
	var back := 0
	for i in n:
		var k := String(keys[keys.size() - 1 - i]) if i < keys.size() else ""
		back += add_card(id, 1, k)
	_undo_keys.erase(id)
	if undo_toast != null:
		undo_toast.dismiss()
	if back > 0:
		Sfx.play("deck_add", 0.0, 0.04)
		_select(id)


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
	# 7 Dec 2026: the left margin matches the 20 px gap to the deck panel on the right, so the centred card
	# grid has equal room on both sides (it was 38, which pushed the cards right of centre).
	body.add_theme_constant_override("margin_left", 20)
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
	_row_preview = _grid.attach_preview(_fx_layer, _panel)


func _build_catalogue(row: HBoxContainer) -> void:
	browser = CardBrowser.new(true, CardBrowser.FOOT_H)   # with Sort (owner, 9 Dec 2026, batch 4)
	browser.name = "Browser"
	# 2026-12-03 batch 2 (owner FB-5): the transformation-only forms are listed while Transformed is
	# ticked (the default), marked, view and inspect only: never added.
	browser.include_transform_only = true
	browser.hide_basics = true   # owner D1 (7 Dec 2026): Basic Units hidden until Basic is lit
	browser.pips_mode = "deck"
	# Owner, 8 Dec 2026: five cards to a row filling the list's width, one scrolling list (pages of 4 x 2 before).
	browser.fit_columns = CATALOGUE_COLS
	# Owner, 8 Dec 2026: the list keeps its width at the left; the deck panel takes the rest.
	browser.custom_minimum_size.x = CATALOGUE_W
	browser.size_flags_horizontal = Control.SIZE_FILL
	browser.card_selected.connect(func(id): _select(id, false))
	browser.card_inspected.connect(func(id): inspect_card(id))
	browser.card_activated.connect(func(_id): ui_add())
	browser.click_sound = false
	browser.card_clicked.connect(_on_catalogue_clicked)
	browser.card_hovered.connect(_on_hover)
	browser.ownership_changed.connect(func():
		for id in browser._cells:
			_update_cell(int(id))
		_refresh_deck())
	row.add_child(browser)
	browser.build()


func _build_deck(row: HBoxContainer) -> void:
	_panel = GiltPanel.new(Vector4(20, 24, 20, 22))
	_panel.name = "DeckPanel"
	_panel.custom_minimum_size.x = PANEL_W
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	# Head: DECK, the card count and the chart button; the name (pencil); the description.
	var head := HBoxContainer.new()
	head.name = "DeckHead"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var eb := Gilt.eyebrow("DECK", 13, Gilt.GOLD, 4.0)
	eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eb.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(eb)
	var cnt := HBoxContainer.new()
	cnt.add_theme_constant_override("separation", 5)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(cnt)
	_count_label = Gilt.heading("0", 22, Gilt.GOLD_L, 2.0, false, 700)
	_count_label.name = "Count"
	cnt.add_child(_count_label)
	var cards_l := Gilt.eyebrow("cards", 15, Gilt.MUTED, 1.0)
	cards_l.size_flags_vertical = Control.SIZE_SHRINK_END
	cnt.add_child(cards_l)
	var csp := Control.new()
	csp.custom_minimum_size.x = 6
	csp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(csp)
	_stats_btn = ChartButton.new()
	_stats_btn.name = "StatsButton"
	_stats_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats_btn.toggled.connect(func(on: bool): set_stats_shown(on))
	head.add_child(_stats_btn)
	# DS1: the name and the description, each with its edit button (confirm / cancel while editing).
	_title = DeckInlineEdit.new("title", 17, Gilt.IVORY, false)
	_title.name = "DeckName"
	_title.placeholder = "Unnamed deck"
	deck_name_edit = _title.input as LineEdit
	deck_name_edit.placeholder_text = "Unnamed deck"
	deck_name_edit.text_changed.connect(func(_t):
		_clear_name_error()
		_update_actions())
	_title.editing_changed.connect(func(_on): _update_actions())
	v.add_child(_title)
	_name_err = Gilt.eyebrow("", 13, Color("f08a7a"), 0.5)
	_name_err.name = "NameError"
	_name_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_err.visible = false
	v.add_child(_name_err)
	_desc_edit = DeckInlineEdit.new("description", 15, Gilt.PARCH, false, 4)
	_desc_edit.placeholder = "Description"
	_desc = _desc_edit.input as DeckDescription
	_desc_edit.edited.connect(func(_t): _update_actions())
	_desc_edit.editing_changed.connect(func(_on): _update_actions())
	v.add_child(_desc_edit)
	v.add_child(GiltRule.new(true, true))
	# The deck's cards: the Main Deck, then the Extra Deck, each under its count; the composition overlays
	# them when shown.
	var stack := Control.new()
	stack.name = "DeckStack"
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stack)
	_deck_scroll = SmoothScroll.new()
	_deck_scroll.name = "DeckScroll"
	_deck_scroll.theme = CollectionUi.scroll_theme()
	_deck_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(_deck_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 4)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_scroll.add_child(pad)
	_grid = DeckCardGrid.new(TILE_COLS, TILE_GAP)
	_grid.tile_factory = func(): return DeckCardTile.new()
	_grid.cosmetics = true
	_grid.tile_entered.connect(func(t): _on_hover((t as DeckCardTile).card_id))
	_grid.tile_pressed.connect(func(t): _on_tile_clicked((t as DeckCardTile).card_id, t))
	_grid.tile_right_pressed.connect(func(t): inspect_card((t as DeckCardTile).card_id, t))
	_deck_box = _grid
	_sections = _grid.sections
	_deck_tiles = _grid.tiles_by_id
	# The composition (D10; owner, 9 Dec 2026, batch 4: inline, not a popup): above the deck's cards in the same
	# scroll, hidden by default; the cards flow on below it.
	var content := VBoxContainer.new()
	content.name = "DeckContent"
	content.add_theme_constant_override("separation", 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(content)
	_stats = DeckCompositionCharts.new()
	_stats_box = DeckCompositionCharts.inline_block(_stats)
	content.add_child(_stats_box)
	content.add_child(_grid)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(cc)
	_empty_note = CollectionUi.empty_state("layers", "The deck is empty")
	cc.add_child(_empty_note)
	# The copies the deck lacks (an older deck, a copied structure deck), with Buy missing.
	_missing = MissingStrip.new()
	_missing.buy_pressed.connect(func(): buy_missing())
	v.add_child(_missing)
	# Save Deck.
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot)
	_save_btn = GiltButton.new("Save deck", "primary")
	_save_btn.name = "SaveDeck"
	_save_btn.custom_minimum_size.x = 260
	_save_btn.height = 54.0
	_save_btn.pressed.connect(_on_save_pressed)
	foot.add_child(_save_btn)
	undo_toast = DeckUndoToast.new()
	undo_toast.undo_requested.connect(undo_remove)
	add_child(undo_toast)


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
	if undo_toast != null:
		undo_toast.dismiss()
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


## Pointer entered a grid card: it becomes the shown card once the pointer has rested a moment.
func _on_hover(id: int) -> void:
	_hover_want = id
	if not is_inside_tree():
		hover_card(id)
		return
	await get_tree().create_timer(0.05).timeout
	if _hover_want == id and is_inside_tree():
		_show(id)


## Card `id`'s line in the list: copies in the deck of those owned (a locked card: its gem price) and its lock.
## `animate`: a purchase (the lock lifts with a flash).
func _update_cell(id: int, animate: bool = false) -> void:
	var p := _cell_tag(id)
	if p == null:
		return
	var free := CardCollection.is_free(id)
	var have := CardCollection.owned_count(id)
	var n := int(counts.get(id, 0))
	p.set_in_deck(n, have, free)
	var foot := browser.own_foot(id)
	if foot != null:
		foot.set_state(OwnershipUi.is_locked(id), not free and CardDB.is_collectible(id), id)
	OwnershipUi.set_locked(browser.cell_widget(id), OwnershipUi.is_locked(id), animate)


## A deck-card click: selects the card and removes that copy (the remove sound replaces the select).
func _on_tile_clicked(id: int, t: DeckCardTile = null) -> void:
	if DevCardReset.try_click(id, self):
		return   # owner, 11 Dec 2026: dev build, backtick held: the card was reset (DevCardReset); no copy removed
	_select(id)
	browser.reveal(id)
	ui_remove(deck_tiles_of(id).find(t) if t != null else -1)
	if not counts.has(id):
		_row_preview.visible = false


## Grid click: the browser has already selected it; add one copy flying from the clicked card.
func _on_catalogue_clicked(id: int) -> void:
	var w := browser.cell_widget(id)
	ui_add(w.get_global_rect() if w != null and w.is_inside_tree() else Rect2())


## Syncs the persistent Main / Extra grids (DeckCardGrid) with `counts`: one card per copy, reused and only
## reordered (canonical catalogue order, F17; copies side by side), so hover and scroll survive every edit.
func _refresh_deck() -> void:
	_grid.sync(counts, variants, _limits())
	if _missing != null:
		_missing.show_problems(DeckStore.deck_problems(counts_to_cards(counts)))
	var total: int = _grid.total("main") + _grid.total("extra")
	_count_label.text = str(total)
	_stats.set_cards(counts_to_cards(counts))
	_empty_note.visible = total == 0 and not _stats_box.visible
	_deck_scroll.visible = total > 0 or _stats_box.visible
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
## `key`: the variant of the copy added (the ghost wears it and lands on that copy's card).
func _queue_fly(id: int, from: Rect2, key: String = "") -> void:
	if UIStyle.reduce_motion or from.size == Vector2.ZERO or not is_inside_tree():
		_reveal_row(id)
		return
	var go := _fly_to_row.bind(id, from, key)
	if not get_tree().process_frame.is_connected(go):   # the same card added twice in one frame flies once
		get_tree().process_frame.connect(go, CONNECT_ONE_SHOT)


func _fly_to_row(id: int, from: Rect2, key: String = "") -> void:
	var tiles := deck_tiles_of(id)
	if not is_inside_tree() or tiles.is_empty():
		return
	_reveal_row(id)
	var r: Control = _landing_tile(id, key)
	var to := r.get_global_rect()
	var clip := _deck_scroll.get_global_rect()
	to.position.y = clampf(to.position.y, clip.position.y, clip.end.y - to.size.y)
	_fly(id, from, to, key)


## The deck card a new copy of `id` in variant `key` lands on: the last copy wearing it (else the last copy).
func _landing_tile(id: int, key: String) -> Control:
	var tiles := deck_tiles_of(id)
	if tiles.is_empty():
		return null
	var keys: Array = variants.get(id, [])
	var at := keys.rfind(key) if key != "" else -1
	return tiles[at] if at >= 0 and at < tiles.size() else tiles.back()


## Scrolls the deck's cards so the last copy of card `id` is in view.
func _reveal_row(id: int) -> void:
	var tiles := deck_tiles_of(id)
	if tiles.is_empty() or not _deck_scroll.is_inside_tree():
		return
	var r: Control = tiles.back()
	var top := r.get_global_rect().position.y - _deck_box.get_global_rect().position.y
	var bottom := top + r.size.y
	var cur := float(_deck_scroll.scroll_vertical)
	var view_h := _deck_scroll.size.y
	if top < cur:
		_deck_scroll.scroll_to(top)
	elif bottom > cur + view_h:
		_deck_scroll.scroll_to(bottom - view_h)


## A non-interactive card flying from `from` into the deck card rect `to` (global rects), shrinking and fading.
func _fly(id: int, from: Rect2, to: Rect2, key: String = "") -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	ghost_count()
	while _ghosts.size() >= MAX_GHOSTS:
		var old: Control = _ghosts.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var gv := MatchView.summary_view(_summary(id))
	if key != "":
		gv = OwnershipUi.variant_view(gv, key, CardCollection.border_of(id))
	var g := CardWidget.new().setup(gv, "mini")
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.auto_hover = false
	GameUi.resize_card(g, from.size)
	_fx_layer.add_child(g)
	_ghosts.append(g)
	var origin := _fx_layer.get_global_rect().position
	g.pivot_offset = Vector2.ZERO
	g.position = from.position - origin
	var k := to.size.y / maxf(1.0, from.size.y)
	var end := to.position - origin
	var t := UIStyle.dur(FLY_TIME)
	var tw := g.create_tween()
	tw.set_parallel(true)
	tw.tween_property(g, "position", end, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "scale", Vector2(k, k), t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "modulate:a", 0.0, t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.finished.connect(func():
		var land := _landing_tile(id, key)
		if land != null:
			(land as DeckCardTile).flash()
		g.queue_free())


## What the remove animation needs of the copy of card `id` at `index` among its copies (-1: the last), read before
## the grid drops it: {rect (global, kept within the deck's scroll like a landing), view (its variant), locked}.
## Empty under reduced motion or while the copy is not laid out.
func _leaving_snapshot(id: int, index: int = -1) -> Dictionary:
	if UIStyle.reduce_motion or not is_inside_tree():
		return {}
	var tiles := deck_tiles_of(id)
	var at := index if index >= 0 and index < tiles.size() else tiles.size() - 1
	if at < 0:
		return {}
	var t := tiles[at] as DeckCardGrid.Tile
	if t == null or not t.is_visible_in_tree() or t.size == Vector2.ZERO:
		return {}
	var r := t.get_global_rect()
	var clip := _deck_scroll.get_global_rect()
	r.position.y = clampf(r.position.y, clip.position.y, maxf(clip.position.y, clip.end.y - r.size.y))
	return {"rect": r, "view": t.view, "locked": t.unowned()}


## The removed copy leaving (snapshot from _leaving_snapshot): a non-interactive card over its old place that grows,
## drifts left and fades, then frees itself. The deck itself has already dropped the copy, so a quick run of
## removals or an Undo never meets a half-gone card. Nothing under reduced motion (the removal is instant).
func _leave(snap: Dictionary) -> void:
	if snap.is_empty() or UIStyle.reduce_motion or not is_inside_tree():
		return
	ghost_count()
	while _ghosts.size() >= MAX_GHOSTS:
		var old: Control = _ghosts.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var from: Rect2 = snap["rect"]
	var g := CardWidget.new().setup(snap["view"], "mini")
	g.name = "LeavingCard"
	g.set_meta("leaving", true)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.auto_hover = false
	g.flip_on_hover = false
	_fx_layer.add_child(g)
	# Sized in the tree: out of it a stale minimum (the mini card's 110 x 165) keeps a smaller size from taking.
	GameUi.resize_card(g, from.size)
	if bool(snap.get("locked", false)):
		OwnershipUi.set_locked(g, true)
	_ghosts.append(g)
	g.position = from.position - _fx_layer.get_global_rect().position
	var t := UIStyle.dur(FLY_TIME)
	var tw := g.create_tween()
	tw.set_parallel(true)
	tw.tween_property(g, "position:x", g.position.x - LEAVE_DRIFT, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(g, "scale", Vector2(LEAVE_SCALE, LEAVE_SCALE), t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(g, "modulate:a", 0.0, t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.finished.connect(g.queue_free)


## Removed copies still leaving (the remove animation; dev/test helper).
func leaving_cards() -> Array:
	ghost_count()
	return _ghosts.filter(func(g): return g.has_meta("leaving") and not g.is_queued_for_deletion())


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
	_title.set_error(true)


func _clear_name_error() -> void:
	if _name_err == null or not _name_err.visible:
		return
	_name_err.visible = false
	_name_err.text = ""
	_title.set_error(false)


## Save Deck: a renamed saved deck is renamed (with its cards); a name another saved deck has asks before
## replacing it; otherwise it saves. B4 (owner, 7 Dec 2026): once saved, back to the deck list (on the saved
## deck); a save that fails (no name, over the caps) stays here with the reason by the name.
func _on_save_pressed() -> void:
	_apply_open_edits()
	var n := deck_name_edit.text.strip_edges()
	if has_saved_deck_loaded() and n != "" and n != _loaded_name and not _saved_exists(n):
		if rename_loaded():
			_return_after_save()
			return
	if n != "" and n != _loaded_name and _saved_exists(n):
		_confirm("Replace deck", "A saved deck named \"%s\" already exists. Replace it?" % n, "Replace", func():
			if save():
				_return_after_save())
	elif save():
		_return_after_save()


## B4: leaves for the deck list after a save, which opens on the saved deck (DeckListScreen.focus_on_open);
## emits `closed` once, after the click's frame. Nothing is unsaved, so nothing is asked.
func _return_after_save() -> void:
	if _leaving:
		return
	_leaving = true
	DeckListScreen.focus_on_open(_loaded_name)
	if _status_tw != null and _status_tw.is_valid():
		_status_tw.kill()
	_status_panel.visible = false
	closed.emit.call_deferred()


## True once the builder is leaving (Back, the Collection tab, or after Save deck: B4).
func is_leaving() -> bool:
	return _leaving


## Quit to desktop from the top bar's menu (owner, 11 Dec 2026, #4; MenuCog.quit_to_desktop): the unsaved-changes
## question first, as Back.
func guard_quit(proceed: Callable) -> void:
	_guard_unsaved(proceed)


## Runs `proceed` immediately, or after confirmation if there are unsaved edits.
func _guard_unsaved(proceed: Callable) -> void:
	if has_unsaved_changes():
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
	if ke.keycode == KEY_Z and ke.is_command_or_control_pressed() and not ke.echo and undo_toast != null \
			and undo_toast.visible and not (get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		undo_remove(undo_toast.card_id, undo_toast.copies)
		return
	if ke.keycode == KEY_ESCAPE:
		if ke.echo or CardInspector.open_count() > 0:
			return
		get_viewport().set_input_as_handled()
		if _overlay != null and is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion():
			_overlay.close()
			return
		if variant_picker() != null:
			_picker.close()
			return
		if _title.is_editing():
			_title.cancel()
			return
		if _desc_edit.is_editing():
			_desc_edit.cancel()
			return
		if stats_shown():
			set_stats_shown(false)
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
	return (_overlay != null and is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion()) \
		or variant_picker() != null or GemShortDialog.find(self) != null


## Asks `text` in the shared ConfirmDialog; `on_yes` runs when `yes_text` is pressed. Every question
## asked here (replace, discard) loses work if confirmed, so the confirm is the danger family.
func _confirm(title: String, text: String, yes_text: String, on_yes: Callable) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = ConfirmDialog.open(self, title, text, yes_text, on_yes, "Cancel", "Deck builder", "danger")


# ------------------------------------------------------------ pieces

## One deck card (D9, owner 6 Dec 2026): the shared DeckCardGrid tile (a small card front, no turn on hover; the
## rules back floats beside the panel). A click removes a copy, a right-click opens the details.
class DeckCardTile extends DeckCardGrid.Tile:
	pass


## The composition button by the deck's name (D10): a round Gilt button drawing a small bar chart, lit while
## the composition shows.
class ChartButton extends GiltRoundButton:
	func _init() -> void:
		super._init("", 30.0, 14.0)
		toggle_mode = true

	func _draw() -> void:
		super._draw()
		var hot := _hover or button_pressed
		var col := Gilt.GOLD.lerp(Gilt.GOLD_L, 1.0 if hot else 0.0)
		var c := size / 2.0
		var base := c.y + 6.0
		for b in [[-5.0, 6.0], [0.0, 11.0], [5.0, 8.0]]:
			draw_rect(Rect2(c.x + float(b[0]) - 1.5, base - float(b[1]), 3.0, float(b[1])), col)
		draw_line(Vector2(c.x - 8.0, base + 0.5), Vector2(c.x + 8.0, base + 0.5), Color(col, 0.7), 1.0)
