class_name SeriesDeckModal
extends RefCounted
## The View deck modal over the match screen: the player's deck between games, the cards drafted so far, or a deck
## tile's full list, one card per copy in the shared deck layout (DeckView), near the whole window.

## How far in from the window's edges the modal stays (x, y).
const MARGIN := Vector2(28, 22)
## The host screen this component works on.
var gs: GameScreen
## The layer the modal opens on (visible while it is open), and the modal itself (rebuilt per opening).
var host: Control
var modal: GiltModal


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the hidden layer.
func build() -> void:
	host = Control.new()
	host.name = "DeckModalHost"
	host.visible = false
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.z_index = UiLayers.PILE_POPUP
	gs.add_child(host)


## True while a deck shows.
func is_open() -> bool:
	return host.visible


## Hides the deck at once; true when one was showing.
func close() -> bool:
	if not host.visible:
		return false
	host.visible = false
	return true


## The layer fills the window, and an open deck is fitted to it again.
func layout() -> void:
	var fit := is_instance_valid(modal) and modal.find_child("EmptyState", true, false) == null and modal.panel_size != size_for(gs.size)
	if fit:
		modal.panel_size = size_for(gs.size)   # before the layer: the modal places its panel as the layer resizes it
	host.position = Vector2.ZERO
	host.size = gs.size
	if fit:
		var card := DeckView.modal_card(modal.panel_size.x - DeckView.MODAL_CHROME)
		for w in modal.find_children("*", "CardWidget", true, false):
			GameUi.resize_card(w as CardWidget, card)


## Shows the player's deck with each copy's stamps; in the opening draft the cards drafted so far (the empty deck's
## modal before the first).
func show_own() -> void:
	var cards: Array = gs.view.get("deck", [])
	if gs.view.has("draft"):
		cards = DeckView.run_cards(drafted_ids())
		if cards.is_empty():
			_clear()
			var empty := CampaignMapScreen.empty_deck_modal()
			empty.open(host)
			_hold(empty)
			return
	show_list(cards, "Your deck", "Deck · %d" % cards.size())


## The ids of the cards drafted so far, one per copy ([] outside a draft): the picks, the basic unit's copies and the
## bonus card, as the Your draft panel counts them.
func drafted_ids() -> Array:
	var out := []
	if gs.view.has("draft"):
		var counts := DraftView.draft_counts(gs.overlays.draft.with_pick(gs.view["draft"]))
		for id in counts:
			for i in int(counts[id]):
				out.append(int(id))
	return out


## Opens the modal on `cards` (series card summaries with deck_index / upgrades): the Main deck and Extra deck sections,
## plainer copies first, revealed one by one; a right-click inspects a card.
func show_list(cards: Array, title: String, eyebrow: String) -> GiltModal:
	_clear()
	_hold(DeckView.open_modal(host, cards, title, eyebrow, size_for(gs.size), gs.inspect.inspect_widget))
	return modal


func _clear() -> void:
	for c in host.get_children():
		c.queue_free()
	host.visible = true


## Keeps `m` as the open modal; the layer hides as it closes.
func _hold(m: GiltModal) -> void:
	modal = m
	m.closed.connect(func():
		if modal == m:
			host.visible = false)


## The modal's panel for a window of `view` px: the whole window but MARGIN at each edge.
static func size_for(view: Vector2) -> Vector2:
	return (view - MARGIN * 2.0).max(DeckView.CARD + Vector2(DeckView.MODAL_CHROME, 0.0)).floor()
