class_name GoldPurse
extends HBoxContainer
## The gold left to spend on rewards (owner, 8 Dec 2026: reward points became gold, in every mode; it replaces
## the PICKS LEFT gems): a gold coins icon and the amount. A hovered reward previews its cost: the amount shows
## what would be left, in the dimmer gold, while the pointer is on it. Same API as PickPips (left, spend,
## pop_in) so the rewards page drives either.

## Icon and figure sizes.
const ICON_PX := 22.0
const FONT_PX := 24

## Gold left.
var left: int = 0:
	set(v):
		left = v
		_sync()
## Kept for PickPips' callers (the most gold shown); unused.
var total: int = 0
## Gold a hovered reward would spend (0: none): the figure shows what would be left.
var spend: int = 0:
	set(v):
		if v != spend:
			spend = v
			_sync()

var _amount: Label


func _init() -> void:
	name = "GoldPurse"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := Gilt.icon_rect("coins", ICON_PX, Gilt.GOLD_L)
	ic.name = "Coin"
	add_child(ic)
	_amount = Gilt.heading("0", FONT_PX, Gilt.GOLD_L, 2.0, true)
	_amount.name = "Amount"
	_amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_amount)
	_sync()


## The figure shown: the gold left, or what a hovered reward would leave.
func shown() -> int:
	return maxi(0, left - spend) if spend > 0 else left


func _sync() -> void:
	if _amount == null:
		return
	_amount.text = GemBank.text(shown())
	_amount.add_theme_color_override("font_color", Color(Gilt.GOLD, 0.7) if spend > 0 else Gilt.GOLD_L)


## The rewards opening (design review #63): the purse pops in (scale 0.8 -> 1, BACK OUT) after `delay`.
func pop_in(delay: float = 0.0, _step: float = 0.0) -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	pivot_offset = size / 2.0
	scale = Vector2(0.8, 0.8)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, UIStyle.motion("panel_in")).set_delay(UIStyle.dur(delay)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.motion("panel_in")).set_delay(UIStyle.dur(delay))
