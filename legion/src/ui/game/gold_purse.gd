class_name GoldPurse
extends HBoxContainer
## The gold left to spend on rewards (owner, 8 Dec 2026: reward points became gold, in every mode; it replaces
## the PICKS LEFT gems): a gold coins icon and the amount. A hovered reward previews its cost (owner, 9 Dec 2026,
## batch 4): the gold now, an arrow, and what would be left in the dimmer gold, while the pointer is on it. Same API as PickPips (left, spend,
## pop_in) so the rewards page drives either.

## How long the preview stays after the pointer leaves a reward (owner, 10 Dec 2026, batch b #51: "delay the updated
## coin value disappearing so swapping options doesn't flicker"): moving to the next reward within it keeps the
## figure up and only its value changes.
const HOLD_S := 0.3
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
		_hold += 1   # a new preview (or none) cancels a release still waiting
		if v != spend:
			spend = v
			_sync()

## Counts the previews, so a release that waited (release_spend) only clears the one it was for.
var _hold := 0
var _amount: Label
var _arrow: TextureRect
var _after: Label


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
	_arrow = Gilt.icon_rect("arrow-right", ICON_PX * 0.8, Color(Gilt.GOLD, 0.7))
	_arrow.name = "Arrow"
	_arrow.visible = false
	add_child(_arrow)
	_after = Gilt.heading("0", FONT_PX, Color(Gilt.GOLD, 0.7), 2.0, true)
	_after.name = "After"
	_after.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_after.visible = false
	add_child(_after)
	_sync()


## The pointer left the hovered reward: the preview clears after `hold` seconds (HOLD_S), unless another reward is
## hovered first (batch b #51). At once when `hold` is 0 or the purse is not in the tree.
func release_spend(hold: float = HOLD_S) -> void:
	if spend == 0:
		return
	if hold <= 0.0 or not is_inside_tree():
		spend = 0
		return
	_hold += 1
	var mine := _hold
	get_tree().create_timer(hold).timeout.connect(func():
		if is_instance_valid(self) and _hold == mine:
			spend = 0)


## What a hovered reward would leave (the gold left when none is hovered).
func shown() -> int:
	return maxi(0, left - spend) if spend > 0 else left


func _sync() -> void:
	if _amount == null:
		return
	_amount.text = GemBank.text(left)
	_after.text = GemBank.text(shown())
	_arrow.visible = spend > 0
	_after.visible = spend > 0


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
