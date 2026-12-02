class_name FitCard
extends Control
## A card that takes whatever room its slot gets (rewards v2, 24 Nov 2026): the CardWidget inside is
## kept 2:3, as large as fits the rect (with `room` left for a hover lift) up to `max_size`, centred.
## Its own minimum is small, so a pane of any height lays out without overflowing; the card follows.
##
##     var fc := FitCard.new(view, Vector2(224, 336))
##     fc.card.pressed.connect(...)

## The card shown.
var card: CardWidget
## Largest card size (2:3).
var max_size := Vector2(224, 336)
## Share of the rect the card may use (the rest is room for its hover lift).
var room := 0.94


func _init(view: Dictionary = {}, largest: Vector2 = Vector2(224, 336), smallest: Vector2 = Vector2(80, 120)) -> void:
	max_size = largest
	custom_minimum_size = smallest
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	card = CardWidget.new().setup(view if not view.is_empty() else null, "big")
	add_child(card)
	_fit()


## Shows another card view (same size and place).
func show_view(view: Dictionary) -> void:
	card.setup(view if not view.is_empty() else null, "big")
	_fit()


## The card size that fits a rect `avail` at `k` of it, capped at `largest`: 2:3, whole pixels.
static func fit_size(avail: Vector2, largest: Vector2, k: float = 1.0) -> Vector2:
	var w := minf(minf(avail.x * k, avail.y * k * 2.0 / 3.0), largest.x)
	w = maxf(floorf(w), 1.0)
	return Vector2(w, floorf(w * 1.5))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()


func _fit() -> void:
	if card == null:
		return
	var sz := fit_size(size if size != Vector2.ZERO else custom_minimum_size, max_size, room)
	if not card.custom_minimum_size.is_equal_approx(sz) or card.view.is_empty():
		GameUi.resize_card(card, sz)
	if is_equal_approx(card.lift_k, 1.0):
		card.position = ((size - sz) / 2.0).floor()
