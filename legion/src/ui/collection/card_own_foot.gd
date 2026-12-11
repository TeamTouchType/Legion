class_name CardOwnFoot
extends Control
## The line under a card in the collection grids (the Collection, the deck builder): the card's CardPips label
## ("×2", "1/2 in deck") or, for a locked card, its gem price, centred. Nothing on it is a button.
## Owner, 11 Dec 2026: "the gem price underneath a card should not be a button and not have the border/background,
## just the number and the icon"; "Do not allow buying additional copies from the main card list". So:
## - A locked card (no copy owned): the price alone (OwnershipUi.PriceLabel: the gem and the number); a click on the
##   card buys its first copy at once (owner, 11 Dec 2026: one click unlocks). An older deck holding copies of it
##   shows its "2/0 in deck" (ember) beside the price.
## - An owned card: the label alone (no "+ ◆ 150" any more).
## - A transformation-only form: its label alone.

## Gap between the label and the price.
const GAP := 8.0

var pips: CardPips
var price: OwnershipUi.PriceLabel
## No copy owned (and the card can be bought): the price shows.
var locked := false
## The card can be bought at all (false: a form, a card that is not collectible: never a price).
var buyable := true


func _init() -> void:
	name = "OwnFoot"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips = CardPips.new()
	pips.name = "Pips"
	pips.dots = false   # owner D1 (6 Dec 2026): the label alone
	pips.compact = true
	add_child(pips)
	price = OwnershipUi.PriceLabel.new()
	add_child(price)
	resized.connect(_layout)
	_layout()


## Sets what the line shows: `p_locked` (none owned: the price), `p_buyable` (a price at all), `id` the card priced
## (its next copy's CardCollection.buy_price; -1 keeps the card set before). Call after the pips' set_* (the label's
## width places the price).
func set_state(p_locked: bool, p_buyable: bool = true, id: int = -1) -> void:
	locked = p_locked and p_buyable
	buyable = p_buyable
	if id >= 0:
		price.set_card(id)
	elif locked:
		price.refresh()
	_layout()


## True when the price shows.
func price_shown() -> bool:
	return price.visible


## Lays the line out again (its label changed size).
func relayout() -> void:
	_layout()


## Places the label and the price, centred together.
func _layout() -> void:
	if pips == null:
		return
	var h := size.y
	price.visible = locked
	var pw := price.label_width() if locked else 0.0
	price.size = Vector2(pw, h)
	var lw := pips.content_width() if pips.label() != "" else 0.0
	pips.visible = lw > 0.0
	var gap := GAP if lw > 0.0 and pw > 0.0 else 0.0
	var x := roundf((size.x - lw - gap - pw) / 2.0)
	pips.position = Vector2(x, 0)
	pips.size = Vector2(maxf(lw, 1.0), h)
	price.position = Vector2(roundf(x + lw + gap), 0)
	price.queue_redraw()
	pips.queue_redraw()
