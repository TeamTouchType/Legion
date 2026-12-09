class_name CardListScreen
extends Control
## The Collection (F14 card list; Gilt redesign, owner 5 Dec 2026, card-list.png; owner feedback 6 Dec 2026,
## D4-D6; 7 Dec 2026, DL1, CO1, B3): the top bar with "< MAIN MENU", the CARDS · DECKS tabs and the coin placeholder; the
## shared CardBrowser (Sort, search, the Filters button and its popup, Clear filters: owner, 9 Dec 2026, batch 4)
## over the whole page: six columns of Gilt cards filling its width (no preview pane, no selection glow), each
## with its "3 owned" line; "148 of 235 cards collected" (placeholder, PlayerProfile.COLLECTED) at the foot.
## Browsing only: nothing here edits a deck.
##
## Hovering a card flips it to its rules; a left click does nothing (owner Q4); right-click (or the arrow
## keys and Enter) opens the Card Details modal, which holds the transformation line. The list also holds
## the transformation-only forms (playtest 2 Dec 2026), looking like every other card (D3).
## Esc closes an open details modal or the Filters popup first (each handles the key itself), otherwise it
## is the Back crumb. Emits `closed` once on Back, `decks_requested` for the DECKS tab. A hovered card of the
## top row lifts into the room the browser keeps over its grid (CardBrowser.HOVER_ROOM): nothing is clipped.

## Emitted when the screen is closed (Back).
signal closed
## The DECKS tab was chosen.
signal decks_requested

## Cards per row (owner B3, 7 Dec 2026: six, filling the page width between its 48 px margins).
const COLUMNS := 6
## The page's right edge for the grid: the cards end at the design's 48 px margin, the thin scroll bar
## (4 px, 12 px from the cells) in the margin beyond them.
const RIGHT := 22

## The top bar (back crumb, tabs, coins).
var header: GiltTopBar
## The shared browser (filters + grid).
var browser: CardBrowser
## "148 of 235 cards collected".
var collected_label: Label

var _summaries: Dictionary = {}
var _leaving := false


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header = CollectionUi.frame(self, CollectionUi.TAB_COLLECTION)
	header.back_pressed.connect(_on_back)
	header.tab_selected.connect(func(i: int):
		if i == CollectionUi.TAB_DECKS:
			_go_decks())
	var body := Control.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The grid's cells overhang its cards by CardBrowser.CELL_PAD: the cards sit at the design's x 48.
	body.offset_left = CollectionUi.LEFT - CardBrowser.CELL_PAD
	body.offset_right = -RIGHT
	body.offset_top = CollectionUi.TOP
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	browser = CardBrowser.new(true, CardBrowser.FOOT_H)
	browser.include_transform_only = true
	browser.hide_basics = true   # owner D1 (7 Dec 2026): Basic Units hidden until Basic is lit
	browser.pips_mode = "owned"
	browser.fit_columns = COLUMNS
	browser.click_selects = false
	browser.scroll_pad = 96
	browser.default_sort = "index"   # owner, 24 Nov: the sheet's index orders the lists
	browser.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	browser.card_inspected.connect(func(id): inspect_card(id))
	browser.card_activated.connect(func(id): inspect_card(id))
	body.add_child(browser)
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
	body.add_child(fade)
	collected_label = Gilt.eyebrow(collected_text(), 14, Gilt.MUTED, 1.5)
	collected_label.name = "Collected"
	collected_label.offset_left = CardBrowser.CELL_PAD
	collected_label.anchor_top = 1.0
	collected_label.anchor_bottom = 1.0
	collected_label.offset_top = -42
	collected_label.offset_bottom = -20
	body.add_child(collected_label)


## "148 of 235 cards collected": the placeholder owned count (PlayerProfile) of the collectable cards.
static func collected_text() -> String:
	return "%d of %d cards collected" % [PlayerProfile.COLLECTED, CardDB.collectible().size()]


func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


## The card transformation-only form `id` transforms from (the card whose `transforms_into` is it;
## Symbiote Larva for Siphonophore), -1 for any other card.
static func transforms_from(id: int) -> int:
	if not CardBrowser.is_transform_only(id):
		return -1
	for d in CardDB.all():
		if CardDB.transforms_into(int(d["id"])) == id:
			return int(d["id"])
	return -1


## Brings card `id` into view as the arrow keys' card; filters that hide it are cleared first.
func go_to_card(id: int) -> void:
	if browser.cell(id) == null:
		return
	if not browser.is_shown(id):
		browser.clear_filters()
		if not browser.is_shown(id) and String(CardDB.get_def(id).get("category", "")) == CardBrowser.BASIC_CATEGORY:
			# A Basic Unit is hidden by default (D1): light Basic to reach it.
			browser.set_filter("category", browser.filter_values("category") + [CardBrowser.BASIC_CATEGORY])
		if not browser.is_shown(id) and CardDB.is_disabled(id):
			# A disabled card is hidden by default (FB-5): tick Disabled to reach it.
			browser.set_filter("special", browser.filter_values("special") + [CardBrowser.SPECIAL_DISABLED])
		await get_tree().process_frame   # the grid lays the returned cells out
	browser.select(id)
	browser.reveal(id)


## Opens the Card Details modal for card `id`. `from_widget` is the card that was clicked; the zoom
## starts from it (M7). Without one it starts from the card's grid cell when that cell is on screen.
func inspect_card(id: int, from_widget: Control = null) -> CardInspector:
	if not CardDB.has(id):
		return null
	var w: Control = from_widget if from_widget != null else browser.cell_widget(id)
	return CardInspector.open(self, MatchView.summary_view(_summary(id)), Callable(), CardInspector.source_rect(w), {"owned": true})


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
	if CardInspector.open_count() > 0 or browser.filters_open():
		return   # the modal / the popup closes itself on this key; nothing else happens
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
