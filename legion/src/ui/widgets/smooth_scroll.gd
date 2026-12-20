class_name SmoothScroll
extends ScrollContainer
## Vertical scroll container with eased mouse-wheel scrolling and the themed gold scroll bar.
## The wheel moves a target position and the view glides to it; dragging the bar or any other
## programmatic scroll takes over immediately. Reduced motion jumps straight to the target.
## It works per frame only while it glides.

## Pixels one wheel notch moves.
const WHEEL_STEP := 96.0
## Ease speed (higher = snappier).
const EASE_K := 16.0
## Closer to the target than this (px), the glide lands on it.
const LAND := 0.5

var _target: float = 0.0
## Where the glide is, in fractions of a pixel: a step smaller than half a pixel still counts.
var _pos: float = 0.0
var _last: int = 0


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	theme = Ornate.scroll_theme()


func _ready() -> void:
	set_process(_pos != _target)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		if _range() <= 0.0:
			return
		_sync()
		var dir := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
		_glide(_target + dir * WHEEL_STEP * maxf(event.factor, 1.0))
		accept_event()   # the built-in instant jump must not also run


## How far the view can scroll (px).
func _range() -> float:
	return maxf(0.0, get_v_scroll_bar().max_value - get_v_scroll_bar().page)


## Re-reads the position when something else moved the view (scroll bar drag, focus, code).
func _sync() -> void:
	if scroll_vertical != _last:
		_target = float(scroll_vertical)
		_pos = _target
		_last = scroll_vertical


func _glide(to: float) -> void:
	_target = clampf(to, 0.0, _range())
	set_process(true)


func _process(delta: float) -> void:
	_sync()
	_pos = _target if UIStyle.reduce_motion else lerpf(_pos, _target, 1.0 - exp(-EASE_K * delta))
	if absf(_target - _pos) < LAND:
		_pos = _target
		set_process(false)
	scroll_vertical = roundi(_pos)
	_last = scroll_vertical


## Eases so that `y` becomes the top of the view.
func scroll_to(y: float) -> void:
	_sync()
	_glide(y)
