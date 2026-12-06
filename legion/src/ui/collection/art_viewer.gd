class_name ArtViewer
extends Control
## The Card Details modal's art view (a click on its big card): the card's full illustration, as large as
## the screen allows, in a thin gold frame over a deep scrim, with the round close button. A click
## anywhere, the button or Esc closes it. Display only.

signal closed

var card_id := -1
var _tex: Texture2D
var _closing := false
var _close: GiltRoundButton


## Opens the art of card view `v` over `parent` (null when the card has no art).
static func open(parent: Node, v: Dictionary) -> ArtViewer:
	var t := CardArt.texture_for(v)
	if parent == null or t == null:
		return null
	var a := ArtViewer.new()
	a.card_id = int(v.get("id", -1))
	a._tex = t
	parent.add_child(a)
	a._appear()
	return a


func _init() -> void:
	name = "ArtViewer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.CARD_INSPECTOR + 1
	z_as_relative = false
	_close = GiltChips.round_button("x")
	_close.name = "Close"
	_close.pressed.connect(close)
	add_child(_close)
	resized.connect(_place)


## The rect the art is drawn in (fitted, keeping its proportions).
func art_rect() -> Rect2:
	if _tex == null:
		return Rect2()
	var room := size - Vector2(160, 120)
	var ts := Vector2(_tex.get_size())
	var k := minf(room.x / ts.x, room.y / ts.y)
	var sz := (ts * k).floor()
	return Rect2(((size - sz) / 2.0).floor(), sz)


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	if not is_inside_tree() or UIStyle.reduce_motion:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.12))
	tw.tween_callback(queue_free)


func _appear() -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.16))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		close()
		accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	var ke := e as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.016, 0.014, 0.93))
	var r := art_rect()
	if r.size.x <= 0.0:
		return
	GiltDraw.shadow(self, r, Color(0, 0, 0, 0.85), 40.0, 18.0, 4.0)
	draw_texture_rect(_tex, r, false)
	GiltDraw.box(self, r.grow(6.0), Color.TRANSPARENT, Gilt.LINE, 4.0)
	GiltDraw.box(self, r, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.7), 2.0)
	GiltDraw.ornaments(self, r.grow(6.0), 10.0)


func _place() -> void:
	var r := art_rect()
	_close.position = Vector2(r.end.x + 22.0, r.position.y)
	queue_redraw()
