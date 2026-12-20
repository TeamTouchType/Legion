class_name GiltPress
extends BaseButton
## What every Gilt button shares: the pointing hand, the hover light (`hover_k`, 0 at rest to 1 lit), the press (`down`),
## `held` (its popup is open) and an enlarged hit area. A subclass draws itself from `hover_k`, `down` and `is_lit()`, sets
## its timings and whether the keyboard focus lights it, and overrides `_lit_changed` to move more than its own drawing.
##
##   class Tile extends GiltPress:
##       func _init() -> void:
##           super()
##           hover_in = 0.14     # seconds before UIStyle.dur; 0 = at once
##           hover_out = 0.14
##           focus_lights = true

## How long the light takes to come and go (s, before UIStyle.dur). 0: it switches at once.
var hover_in := 0.0
var hover_out := 0.0
## The keyboard focus lights the button like the pointer does.
var focus_lights := false
## The light, 0 at rest .. 1 lit.
var hover_k := 0.0
## Held down by the pointer or a key.
var down := false
## Shown lit whatever the pointer does (its popup is open: GiltDropdown sets it).
var held := false:
	set(v):
		held = v
		queue_redraw()
## Extra click and hover area around the button, px each side (x, y): it looks the same size but takes the pointer from
## further out. The parent must not clip its children.
var hit_margin := Vector2.ZERO
var _light_tw: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_pointer.bind(true))
	mouse_exited.connect(_pointer.bind(false))
	focus_entered.connect(_focus.bind(true))
	focus_exited.connect(_focus.bind(false))
	button_down.connect(_press.bind(true))
	button_up.connect(_press.bind(false))
	toggled.connect(func(_on: bool): queue_redraw())


func _has_point(p: Vector2) -> bool:
	return Rect2(-hit_margin, size + hit_margin * 2.0).has_point(p)


## True while the button shows its lit look: under the pointer, focused (with `focus_lights`) or held.
func is_lit() -> bool:
	return hover_k > 0.0 or held


## Lights the button or lets it go out, eased by hover_in / hover_out.
func light(on: bool) -> void:
	var to := 1.0 if on else 0.0
	var secs := hover_in if on else hover_out
	if secs <= 0.0:
		_set_light(to)
		return
	_light_tw = UIStyle.ease_to(self, _light_tw, _set_light, hover_k, to, UIStyle.dur(secs))


## Puts the light out at once, or leaves it on under the pointer (a menu shown again).
func settle_light() -> void:
	if _light_tw != null and _light_tw.is_valid():
		_light_tw.kill()
	_set_light(1.0 if is_hovered() else 0.0)


func _set_light(k: float) -> void:
	hover_k = k
	_lit_changed()
	queue_redraw()


## Called whenever `hover_k` changed, before the redraw.
func _lit_changed() -> void:
	pass


func _pointer(inside: bool) -> void:
	if not inside:
		down = false
	light(inside or (focus_lights and has_focus()))


func _focus(on: bool) -> void:
	if focus_lights:
		light(on or is_hovered())
	else:
		queue_redraw()


func _press(on: bool) -> void:
	down = on
	queue_redraw()


## True for a press of any mouse button. The wheel is none of them, though Godot reports it as a button: turning it
## beside a popup must not count as the click outside that closes one.
static func is_click(e: InputEvent) -> bool:
	return e is InputEventMouseButton and (e as InputEventMouseButton).pressed and not is_wheel(e)


## True for a turn of the mouse wheel, either way.
static func is_wheel(e: InputEvent) -> bool:
	return e is InputEventMouseButton and (e as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP,
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]


## For a lit control that is not a BaseButton (a lobby seat, the gem count): handles `e` as a button would, the left
## button let go over `c` or the accept key, and takes the event. True when that activated it.
static func activated(c: Control, e: InputEvent) -> bool:
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		c.accept_event()
		return Rect2(Vector2.ZERO, c.size).has_point(mb.position)
	if e.is_action_pressed("ui_accept"):
		c.accept_event()
		return true
	return false
