class_name CardOwnFoot
extends Control
## The line under a card in the collection grids (the Collection, the deck builder; owner, 10 Dec 2026, evening:
## cards are owned copy by copy and bought from the lists): the card's CardPips label ("×2", "1/2 in deck") and the
## buy chip (OwnershipUi.BuyChip: the gem price of one more copy), centred together.
## - A locked card (no copy owned): the chip alone, always shown ("◆ 150").
## - An owned card: the label; while the pointer is on the card the chip ("+ ◆ 150") eases in beside it and the label
##   slides over to make room. `pinned` keeps the chip out (the deck builder: every owned copy is in the deck, so the
##   way to add another is to buy one).
## - A free card or a transformation-only form: the label alone, never a chip.
## Emits `buy_pressed` when the chip is pressed while shown.

signal buy_pressed

## Gap between the label and the chip.
const GAP := 8.0
## Seconds the chip takes to ease in or out.
const EASE_S := 0.16

var pips: CardPips
var chip: OwnershipUi.BuyChip
## No copy owned: the chip alone.
var locked := false
## The chip stays out (see the header).
var pinned := false
## The card can be bought here (false: a free card, a form, a card that is not collectible: never a chip).
var buyable := true
## The pointer is on the card.
var hovering := false
## How far the chip is out, 0..1.
var reveal := 0.0
var _tw: Tween


func _init() -> void:
	name = "OwnFoot"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips = CardPips.new()
	pips.name = "Pips"
	pips.dots = false   # owner D1 (6 Dec 2026): the label alone
	pips.compact = true
	add_child(pips)
	chip = OwnershipUi.BuyChip.new(true)
	chip.pressed.connect(func():
		if chip_shown():
			buy_pressed.emit())
	add_child(chip)
	resized.connect(_layout)
	_layout()


## Sets what the line shows: `p_locked` (none owned), `p_pinned` (keep the chip out), `p_buyable` (a chip at all).
## Call after the pips' set_* (the label's width places the chip).
func set_state(p_locked: bool, p_pinned: bool, p_buyable: bool) -> void:
	locked = p_locked and p_buyable
	pinned = p_pinned and p_buyable
	buyable = p_buyable
	chip.plus = not locked
	chip.queue_redraw()
	_ease(false)


## The pointer entered (`on`) or left the card: an owned card's chip eases in or out.
func set_hover(on: bool) -> void:
	if hovering == on:
		return
	hovering = on
	_ease(true)


## True when the chip is out (shown and pressable).
func chip_shown() -> bool:
	return buyable and chip.visible and reveal >= 0.5


func _target() -> float:
	if not buyable:
		return 0.0
	return 1.0 if locked or pinned or hovering else 0.0


func _ease(animate: bool) -> void:
	var to := _target()
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if not animate or UIStyle.reduce_motion or not is_inside_tree() or is_equal_approx(reveal, to):
		_set_reveal(to)
		return
	_tw = create_tween()
	_tw.tween_method(_set_reveal, reveal, to, UIStyle.dur(EASE_S) * absf(to - reveal)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_reveal(k: float) -> void:
	reveal = k
	_layout()


## Lays the line out again (its label changed size).
func relayout() -> void:
	_layout()


## Places the label and the chip, centred together as the chip comes out.
func _layout() -> void:
	if pips == null:
		return
	var h := size.y
	var cw := chip.chip_width()
	chip.size = Vector2(cw, OwnershipUi.BuyChip.H)
	chip.visible = buyable and reveal > 0.01
	chip.modulate.a = reveal
	chip.mouse_filter = Control.MOUSE_FILTER_STOP if chip_shown() else Control.MOUSE_FILTER_IGNORE
	var lw := pips.content_width() if pips.label() != "" else 0.0
	pips.visible = lw > 0.0
	# A locked card's line is the chip alone, unless the deck holds copies of it ("2/0 in deck", in ember).
	var gap := GAP if lw > 0.0 else 0.0
	var group := lw + (gap + cw) * reveal
	var x := roundf((size.x - group) / 2.0)
	pips.position = Vector2(x, 0)
	pips.size = Vector2(maxf(lw, 1.0), h)
	chip.position = Vector2(roundf(x + lw + gap), roundf((h - chip.size.y) / 2.0))
	pips.queue_redraw()
