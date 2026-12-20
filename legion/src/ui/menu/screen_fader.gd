class_name ScreenFader
extends RefCounted
## Screen transition: fades a full-screen black rect in, swaps the screen while it is black and
## fades back out (menu -> game, game -> menu and the collection screens). Input is blocked while
## the black rect is up. One transition at a time.
##
## Owner, 9 Dec 2026, batch 4 ("the transition animation between decks and cards should be faster, I like
## the fade but speed it up, same with the animation to that page from the menu"): the collection's pages
## (Decks, Cards, the deck builder), and the moves between them and the main menu, take the quick fade
## (`fade(host, swap, true)`): the same black fade at about 0.4 s in all instead of about 1 s. Every other
## transition (into and out of a game) keeps the full one.

const OUT_TIME := 0.35
const IN_TIME := 0.55
const OUT_TIME_REDUCED := 0.2
const IN_TIME_REDUCED := 0.25
## Time spent fully black after the swap, so the new screen can lay itself out.
const HOLD_TIME := 0.12
## The quick fade (batch 4): the halves the owner asked to be snappy but still smooth.
const QUICK_OUT_TIME := 0.16
const QUICK_IN_TIME := 0.2
const QUICK_HOLD_TIME := 0.04
const QUICK_OUT_TIME_REDUCED := 0.1
const QUICK_IN_TIME_REDUCED := 0.12
## Frames the black rect waits after the swap before the hold starts: the frame that builds the next
## screen (the card list builds ~235 cards) is long, and a tween would spend that frame's delta on the
## fade back in, so the new page would pop in instead of fading (batch 4: the quick fade has little to spare).
const SETTLE_FRAMES := 2

## True while a transition runs.
var busy: bool = false
## True when the running (or last) transition is the quick one.
var quick: bool = false


## [out, hold, in] seconds of a transition: `is_quick` the collection's fade, `reduced` under Reduce motion.
static func durations(is_quick: bool, reduced: bool) -> Array:
	if is_quick:
		return [QUICK_OUT_TIME_REDUCED if reduced else QUICK_OUT_TIME, QUICK_HOLD_TIME,
			QUICK_IN_TIME_REDUCED if reduced else QUICK_IN_TIME]
	return [OUT_TIME_REDUCED if reduced else OUT_TIME, HOLD_TIME, IN_TIME_REDUCED if reduced else IN_TIME]


## Fades `host` to black, calls `swap` (which builds the next screen under `host`), keeps the
## black rect on top and fades back in. `quick`: the collection's shorter fade (batch 4). Ignored while
## a transition is already running.
func fade(host: Control, swap: Callable, p_quick: bool = false) -> void:
	if busy:
		return
	busy = true
	quick = p_quick
	var black := ColorRect.new()
	black.name = "ScreenFade"
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	black.z_index = UiLayers.FADER
	host.add_child(black)
	var d := durations(p_quick, UIStyle.reduce_motion)
	var tw := host.create_tween()
	tw.tween_property(black, "color:a", 1.0, d[0]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		swap.call()
		host.move_child(black, -1)
		@warning_ignore("missing_await")   # fire and forget: it fades back in over the next frames
		_fade_back(host, black, d[1], d[2]))


## After the swap: lets the new screen's first (long) frames pass, holds black for `hold` s and fades
## back in over `in_s` s.
func _fade_back(host: Control, black: ColorRect, hold: float, in_s: float) -> void:
	for i in SETTLE_FRAMES:
		if not is_instance_valid(host) or not host.is_inside_tree():
			break
		await host.get_tree().process_frame
	if not is_instance_valid(host) or not host.is_inside_tree() or not is_instance_valid(black):
		if is_instance_valid(black):
			black.queue_free()
		busy = false
		return
	var tw := host.create_tween()
	tw.tween_interval(hold)
	tw.tween_property(black, "color:a", 0.0, in_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		black.queue_free()
		busy = false)
