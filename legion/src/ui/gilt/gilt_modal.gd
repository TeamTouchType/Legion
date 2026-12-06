class_name GiltModal
extends Control
## The Gilt modal (giltlib `modal`): a full-rect dim scrim and a framed panel (double trim, ornaments, big
## soft shadow) with a header (italic eyebrow, Cinzel title, optional sub line, round close button), a
## Gilt Rule, a body and an optional footer row. Escape or the close button closes it (unless `locked`).
##
##   var m := GiltModal.new("Your piles", "Draw Pile", Vector2(1040, 860))
##   m.body.add_child(...)
##   m.footer.add_child(GiltButton.new("Close"))
##   m.open(parent)            # tweens in; `closed` fires after it is gone

signal closed

var panel: GiltPanel
var head: HBoxContainer
var eyebrow_label: Label
var title_label: Label
var sub_label: Label
var close_button: GiltRoundButton
var rule: GiltRule
var body: VBoxContainer
var footer: HBoxContainer
## Escape and the scrim do nothing while true (a decision the player must make).
var locked := false
## Clicking the dim scrim closes the modal.
var scrim_closes := false
var scrim := true
var panel_size := Vector2(920, 680)
## Panel top-left in the 1600x1000 frame; (-1, -1) centres it.
var panel_pos := Vector2(-1, -1)
var _closing := false


func _init(p_eyebrow: String = "", p_title: String = "", p_size: Vector2 = Vector2(920, 680), p_close: bool = true,
		p_sub: String = "") -> void:
	name = "GiltModal"
	panel_size = p_size
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	panel = GiltPanel.new(Vector4(36, 28, 36, 28))
	GiltPanel.modal_style(panel)
	panel.name = "Panel"
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	head = HBoxContainer.new()
	head.name = "Head"
	v.add_child(head)
	var hl := VBoxContainer.new()
	hl.add_theme_constant_override("separation", 6)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	eyebrow_label = Gilt.eyebrow(p_eyebrow.to_upper(), 13, Gilt.GOLD, 4.0)
	eyebrow_label.name = "Eyebrow"
	eyebrow_label.visible = p_eyebrow != ""
	hl.add_child(eyebrow_label)
	title_label = Gilt.heading(p_title, 30, Gilt.IVORY, 3.0)
	title_label.name = "Title"
	hl.add_child(title_label)
	sub_label = Gilt.body(p_sub, 15, Gilt.MUTED)
	sub_label.name = "Sub"
	sub_label.visible = p_sub != ""
	hl.add_child(sub_label)
	close_button = GiltChips.round_button("x")
	close_button.name = "Close"
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.visible = p_close
	close_button.pressed.connect(close)
	head.add_child(close_button)
	rule = GiltRule.new(true, true)
	v.add_child(rule)
	body = VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	footer = HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 16)
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.visible = false
	v.add_child(footer)
	footer.child_entered_tree.connect(func(_n): footer.visible = true)
	resized.connect(_place)


func set_title(t: String) -> void:
	title_label.text = t


func set_eyebrow(t: String) -> void:
	eyebrow_label.text = t.to_upper()
	eyebrow_label.visible = t != ""


func set_sub(t: String) -> void:
	sub_label.text = t
	sub_label.visible = t != ""


## Adds this modal to `parent` (full rect) and tweens it in.
func open(parent: Node) -> GiltModal:
	parent.add_child(self)
	_place()
	modulate.a = 0.0
	panel.scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.16))
	tw.tween_property(panel, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return self


func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.12))
	tw.tween_callback(func():
		closed.emit()
		queue_free())


func _place() -> void:
	var p := panel_pos
	if p.x < 0.0:
		p = (size - panel_size) / 2.0
	panel.position = p.round()
	panel.size = panel_size
	panel.pivot_offset = panel_size / 2.0


func _gui_input(e: InputEvent) -> void:
	if scrim_closes and not locked and e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if not panel.get_global_rect().has_point((e as InputEventMouseButton).global_position):
			close()
			accept_event()


func _unhandled_input(e: InputEvent) -> void:
	if not locked and close_button.visible and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if scrim:
		draw_rect(Rect2(Vector2.ZERO, size), Gilt.DIM_SCRIM)
