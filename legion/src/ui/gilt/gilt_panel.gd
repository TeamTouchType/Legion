class_name GiltPanel
extends Container
## Framed Gilt panel (giltlib `panel` / `modal`): a dark fill with the leather grain, a 1 px gold line,
## optional inner trim 6 px inside, top and bottom ornament diamonds and a drop shadow.
## Works like a PanelContainer: every child fills the padded content rect (add one VBox/HBox for layout).

## Content padding: left, top, right, bottom (px).
var padding := Vector4(20, 18, 20, 18):
	set(v):
		padding = v
		_relayout()
var fill := Gilt.PANEL_FILL:
	set(v):
		fill = v
		queue_redraw()
var grain := 0.14:
	set(v):
		grain = v
		queue_redraw()
var border := Gilt.LINE:
	set(v):
		border = v
		queue_redraw()
var radius := 4.0
var ornament_top := true:
	set(v):
		ornament_top = v
		queue_redraw()
var ornament_bottom := true:
	set(v):
		ornament_bottom = v
		queue_redraw()
## The second, fainter outline 6 px inside the frame (modals).
var inner_trim := false:
	set(v):
		inner_trim = v
		queue_redraw()
## Drop shadow: blur px (0 = none), vertical offset, colour (modals: 60, 24, #000000cc).
var shadow_blur := 0.0
var shadow_dy := 0.0
var shadow_color := Color(0, 0, 0, 0.8)
## Accent glow around the frame (selected deck tile, active reward): colour with alpha, 0 = none.
var glow := Color(0, 0, 0, 0):
	set(v):
		glow = v
		queue_redraw()


func _init(pad: Vector4 = Vector4(20, 18, 20, 18), orn: bool = true) -> void:
	padding = pad
	ornament_top = orn
	ornament_bottom = orn
	mouse_filter = Control.MOUSE_FILTER_STOP


## A modal surface: denser fill, inner trim, big soft shadow (giltlib `modal`).
static func modal_style(p: GiltPanel) -> GiltPanel:
	p.fill = Gilt.MODAL_FILL
	p.grain = 0.16
	p.inner_trim = true
	p.shadow_blur = 48.0
	p.shadow_dy = 24.0
	p.shadow_color = Color(0, 0, 0, 0.8)
	return p


func _relayout() -> void:
	update_minimum_size()
	queue_sort()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var r := content_rect()
		for c in get_children():
			if c is Control and (c as Control).visible and not (c as Control).top_level:
				fit_child_in_rect(c, r)


## The padded rect children are laid out in.
func content_rect() -> Rect2:
	return Rect2(Vector2(padding.x, padding.y), size - Vector2(padding.x + padding.z, padding.y + padding.w))


func _get_minimum_size() -> Vector2:
	var m := Vector2.ZERO
	for c in get_children():
		if c is Control and (c as Control).visible and not (c as Control).top_level:
			var cm := (c as Control).get_combined_minimum_size()
			m.x = maxf(m.x, cm.x)
			m.y = maxf(m.y, cm.y)
	return m + Vector2(padding.x + padding.z, padding.y + padding.w)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if shadow_blur > 0.0:
		GiltDraw.shadow(self, r, shadow_color, shadow_blur, shadow_dy, radius)
	if glow.a > 0.0:
		GiltDraw.shadow(self, r, glow, 18.0, 0.0, radius)
	GiltDraw.panel(self, r, fill, grain, border, radius)
	if inner_trim:
		GiltDraw.box(self, r.grow(-6.0), Color.TRANSPARENT, Gilt.LINE_FAINT, 2.0)
	GiltDraw.ornaments(self, r, 10.0, ornament_top, ornament_bottom)
