class_name Toast
extends PanelContainer
## A message that shows for a while and goes by itself. Each `say` starts its time again, the same text too; under reduce
## motion it comes and goes at once. How it looks (`box`, the label) and where it sits (`place`) belong to the screen.
##
##     toast = Toast.new(Toast.pill(Color("c9a15e99"), 48.0, 22.0, 22.0, 8.0))
##     toast.place = func(sz: Vector2) -> Vector2: return Vector2((size.x - sz.x) / 2.0, size.y - 28.0 - sz.y)
##     add_child(toast)
##     toast.say("Saved \"Dragons\".")

## It is gone: its time ran out, or `hush` was called while it showed.
signal gone

var label: Label
## Seconds a message stays, and its fades in and out (before UIStyle.dur).
var hold := 3.0
var fade_in := 0.16
var fade_out := 0.6
## Its top left for its size: func(size: Vector2) -> Vector2, in its parent's px. Not set: the screen places it.
var place: Callable = Callable()
var _tw: Tween


func _init(box: StyleBox = null, text_px: int = 15) -> void:
	name = "Toast"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if box != null:
		add_theme_stylebox_override("panel", box)
	label = Gilt.body("", text_px, Gilt.PARCH)
	label.name = "Message"
	add_child(label)


## Shows `text` for `secs` (`hold` when not given).
func say(text: String, secs: float = -1.0) -> void:
	label.text = text
	visible = true
	reset_size()
	if place.is_valid():
		position = place.call(get_combined_minimum_size())
	if not is_inside_tree():
		return
	var stay := hold if secs < 0.0 else secs
	_tw = UIStyle.retween(self, _tw)
	if UIStyle.reduce_motion:
		modulate.a = 1.0
		_tw.tween_interval(stay)
	else:
		if fade_in > 0.0 and modulate.a >= 1.0:
			modulate.a = 0.0
		_tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(fade_in))
		_tw.tween_interval(stay)
		_tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(fade_out))
	_tw.tween_callback(hush)


## Takes the message away at once.
func hush() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var was := visible
	visible = false
	modulate.a = 1.0
	if was:
		gone.emit()


## The dark pill of the toasts at the bottom of a screen, `height` px tall with a line of colour `line`: `left` and
## `right` px of room at its ends and `inset` above and below.
static func pill(line: Color, height: float, left: float, right: float, inset: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("100d0bf2")
	sb.border_color = line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(height / 2.0))
	sb.content_margin_left = left
	sb.content_margin_right = right
	sb.content_margin_top = inset
	sb.content_margin_bottom = inset
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	return sb
