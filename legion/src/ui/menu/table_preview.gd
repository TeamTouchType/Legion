class_name TablePreview
extends Control
## Customisation's Preview Table: the chosen table full screen, as the board shows it (UIStyle's match
## table with its veil), with a face-down card in the chosen back at either side of the table and a
## Close button at the foot. A click anywhere, Close or Esc returns to the menu.

## Emitted once the preview is closed (it frees itself).
signal closed

## The preview's cards: the resting hand card. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (110 x 155.5 before).
const CARD := FieldGeo.HAND_REST


func _init() -> void:
	name = "TablePreview"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.CONFIRM_DIALOG
	var bg := UIStyle.table_background()
	bg.name = "Table"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var cards := Cards.new()
	cards.name = "Cards"
	cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cards)
	var close_btn := GiltButton.new("Close", "secondary")
	close_btn.name = "Close"
	close_btn.set_meta(Sfx.BUTTON_META, "back")
	close_btn.pressed.connect(close)
	add_child(close_btn)
	resized.connect(func():
		close_btn.size = close_btn.custom_minimum_size
		close_btn.position = Vector2((size.x - close_btn.size.x) / 2.0, size.y - 48.0 - close_btn.size.y).round())


## Fades in over `parent` (full rect).
func open(parent: Node) -> TablePreview:
	parent.add_child(self)
	if not UIStyle.reduce_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.2))
	return self


func close() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("panel_close")
	closed.emit()
	queue_free()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		accept_event()
		close()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## A face-down card in the chosen back on each side, where the draw piles sit.
class Cards extends Control:
	func _draw() -> void:
		var k := size.y / 1000.0
		var sz := CARD * k
		for x in [size.x * 0.2 - sz.x / 2.0, size.x * 0.8 - sz.x / 2.0]:
			var r := Rect2(Vector2(x, size.y * 0.5 - sz.y / 2.0), sz)
			GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 14.0, 6.0, 6.0)
			var tex := CardBack.texture()
			if tex != null:
				GiltDraw.tex_cover(self, tex, r)
			else:
				var b := StyleBoxFlat.new()
				b.bg_color = CardBack.body_color()
				b.set_corner_radius_all(6)
				draw_style_box(b, r)
				CardBack.draw_art(self, r, r.size.x / 90.0)
			GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE, 5.0)
