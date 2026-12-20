class_name CardListScreen
extends ScreenPage
## The Collection (card-list.png): the top bar with its DECKS · CARDS tabs, and the shared CardBrowser (sort, search, the
## Filters button, Clear filters) over the whole page: six columns of cards, each with its owned line, and "148 of 235 cards
## collected" at the foot. Browsing only: nothing here edits a deck.
##
## Cards are owned copy by copy (design/card-collection.md). A left click (or the arrow keys and Enter) on a locked card buys
## its first copy at once (buy_card; short of gems it offers the gem shop), on an owned card opens its Customise Card screen
## over the list, and on a transformation-only form does nothing. Extra copies are bought only in the Customise Card screen.
## Hovering a card flips it to its rules; right-click (or I) opens the Card Details modal.
## Esc closes what is open over the page first (each handles the key itself), else it is the Back crumb. Emits `closed` once
## on Back, `decks_requested` for the DECKS tab.

## The DECKS tab was chosen.
signal decks_requested

## Cards per row: they fill the page width between its 48 px margins.
const COLUMNS := 6
## The page's right edge for the grid: the cards end at the design's 48 px margin, the thin scroll bar
## (4 px, 12 px from the cells) in the margin beyond them.
const RIGHT := 22

## The shared browser (filters + grid).
var browser: CardBrowser
## "148 of 235 cards collected".
var collected_label: Label

var _summaries: Dictionary = {}
## The Customise Card screen open over the list (null when none): CustomiseCardScreen, from a click on an owned card.
var customise: CustomiseCardScreen


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header = CollectionUi.frame(self, CollectionUi.TAB_COLLECTION)
	header.back_pressed.connect(back)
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
	browser.hide_basics = true   # until Basic is lit
	browser.pips_mode = "owned"
	browser.fit_columns = COLUMNS
	browser.click_selects = false
	browser.scroll_pad = 96
	browser.default_sort = "index"   # the card sheet's order
	browser.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	browser.card_inspected.connect(func(id): inspect_card(id))
	browser.card_activated.connect(func(id): click_card(id))
	browser.card_clicked.connect(func(id): click_card(id))
	browser.ownership_changed.connect(func(): collected_label.text = collected_text())
	body.add_child(browser)
	browser.build()
	# A click on a transformation-only form does nothing: it keeps the plain pointer.
	for d in CardDB.all():
		var w := browser.cell_widget(int(d["id"]))
		if w != null and CardQuery.is_transform_only(int(d["id"])):
			w.mouse_default_cursor_shape = Control.CURSOR_ARROW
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


## "148 of 235 cards collected": the collectable cards the player has (a copy owned, or free) of all of them.
static func collected_text() -> String:
	return "%d of %d cards collected" % [collected_count(), CardDB.collectible().size()]


## The collectable cards the player has: at least one copy owned, or free (Basic Units).
static func collected_count() -> int:
	var n := 0
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardCollection.owned_count(id) > 0:
			n += 1
	return n


## A left click (or Enter) on card `id`: a locked card is bought at once (buy_card), an owned card opens its Customise Card
## screen (customise_card), a transformation-only form does nothing.
func click_card(id: int) -> void:
	if not CardDB.has(id) or _leaving or CardQuery.is_transform_only(id):
		return
	if OwnershipUi.is_locked(id):
		buy_card(id)
	elif CardDB.is_collectible(id):
		customise_card(id)


## Buys the first copy of locked card `id` (a click on it): OwnershipUi.buy with the gems flying to its card.
## Returns the new copy ({} when nothing was bought: not enough gems opens GemShortDialog). Never one more copy of a card
## already owned (the Customise Card screen sells those).
## `target`: where the gems fly (default: the card's grid cell).
func buy_card(id: int, target: Control = null) -> Dictionary:
	if not OwnershipUi.is_locked(id):
		return {}
	var w := browser.cell_widget(id)
	if target == null and w != null and w.is_visible_in_tree():
		target = w
	var copy := OwnershipUi.buy(id, self, target, browser.cell(id))
	if not copy.is_empty():
		browser.sync_owned(id, true)
		var p := browser.pips(id)
		UIStyle.pop(p, 1.25, 0.3)
		collected_label.text = collected_text()
	return copy


func _summary(id: int) -> Dictionary:
	if not _summaries.has(id):
		_summaries[id] = Series.card_summary(id)
	return _summaries[id]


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
	return CardInspector.open(self, OwnershipUi.bordered_view(MatchView.summary_view(_summary(id)), id), Callable(),
		CardInspector.source_rect(w), {"owned": true})


## Opens card `id`'s Customise Card screen over the list: any open details close, the list stays as it was underneath
## (scroll, filters, the arrow keys' card) and takes no input until the screen's Back returns to it. Returns the screen (the
## open one when one already shows; null for an unknown card).
func customise_card(id: int) -> CustomiseCardScreen:
	if customise != null and is_instance_valid(customise):
		return customise
	if not CardDB.has(id) or _leaving:
		return null
	CardInspector.close_all()
	customise = CustomiseCardScreen.open(self, id)
	if customise == null:
		return null
	browser.process_mode = Node.PROCESS_MODE_DISABLED
	customise.closed.connect(func():
		customise = null
		browser.process_mode = Node.PROCESS_MODE_INHERIT
		_set_list_shown(true)
		if browser.cell(id) != null:
			browser.select(id))
	# Once the screen covers the page, the list underneath stops drawing (six columns of cards).
	get_tree().create_timer(0.4).timeout.connect(func():
		if customise != null and is_instance_valid(customise):
			_set_list_shown(false))
	return customise


func _set_list_shown(on: bool) -> void:
	for n in [header, get_node_or_null("Body")]:
		if n != null:
			(n as CanvasItem).visible = on


func _go_decks() -> void:
	if _leaving:
		return
	_leaving = true
	decks_requested.emit()


func popup_open() -> bool:
	return customise != null or browser.filters_open() or super()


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
