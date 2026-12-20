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
##
## Owner, 9 Dec 2026, batch 4 ("If there's one button on a modal it should be centered"): while the footer's
## only visible content is one GiltButton (flexible spacers aside), the button sits centred under the panel
## and the spacers fold away; add a second button (or any other content) and the footer takes back the
## alignment it was given (the right by default). `center_single` false opts a modal out.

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
## A lone footer button sits centred (batch 4, see above).
var center_single := true:
	set(v):
		center_single = v
		_queue_footer_sync()
var _closing := false
## The footer's alignment while it holds more than one thing (restored when a lone button gains company).
var _footer_align := BoxContainer.ALIGNMENT_END
var _footer_centred := false


func _init(p_eyebrow: String = "", p_title: String = "", p_size: Vector2 = Vector2(920, 680), p_close: bool = true,
		p_sub: String = "") -> void:
	name = "GiltModal"
	EnterKey.scope(self)   # owner, 14 Dec 2026 (#21): Enter presses the modal's main button (EnterKey.flag)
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
	footer.child_entered_tree.connect(func(n: Node) -> void:
		footer.visible = true
		if n is CanvasItem and not (n as CanvasItem).visibility_changed.is_connected(_queue_footer_sync):
			(n as CanvasItem).visibility_changed.connect(_queue_footer_sync)
		_queue_footer_sync())
	footer.child_exiting_tree.connect(func(_n): _queue_footer_sync())
	resized.connect(_place)


## The header centred (owner, 9 Dec 2026, batch 4: the campaign panels): eyebrow, title and sub line centred
## over the panel, no close button (Esc, the crumb or the scrim still close it, as the owner of the modal
## decides).
func center_head() -> void:
	close_button.visible = false
	for l in [eyebrow_label, title_label, sub_label]:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## True while the footer's lone button is centred (batch 4).
func footer_centred() -> bool:
	_sync_footer()
	return _footer_centred


## Re-checks the footer on the next frame (several changes coalesce; a modal freed before then is skipped: the
## one-shot connection goes with it). Outside the tree open() checks it instead.
func _queue_footer_sync() -> void:
	if footer == null or not is_inside_tree() or is_queued_for_deletion():
		return
	if not get_tree().process_frame.is_connected(_sync_footer):
		get_tree().process_frame.connect(_sync_footer, CONNECT_ONE_SHOT)


## Centres a lone footer button (folding the spacers away) or puts the footer back as it was given.
func _sync_footer() -> void:
	if footer == null or not is_instance_valid(footer):
		return
	var buttons := 0
	var other := 0
	for c in footer.get_children():
		if c.is_queued_for_deletion() or not (c is Control):
			continue
		if GiltModal._is_spacer(c):
			continue
		if not (c as Control).visible:
			continue
		if c is GiltButton:
			buttons += 1
		else:
			other += 1
	var lone := center_single and buttons == 1 and other == 0
	if lone != _footer_centred:
		if lone:
			_footer_align = footer.alignment
			footer.alignment = BoxContainer.ALIGNMENT_CENTER
		else:
			footer.alignment = _footer_align
		_footer_centred = lone
	for c in footer.get_children():
		if not GiltModal._is_spacer(c):
			continue
		if lone and (c as Control).visible:
			c.set_meta(&"folded", true)   # folded by the centring, shown again when company arrives
			(c as Control).visible = false
		elif not lone and c.has_meta(&"folded"):
			c.remove_meta(&"folded")
			(c as Control).visible = true


## A footer spacer: a bare Control (no script, no children) that only pushes the buttons along.
static func _is_spacer(n: Node) -> bool:
	return n is Control and n.get_script() == null and n.get_class() == "Control" and n.get_child_count() == 0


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
	_sync_footer()
	_place()
	GiltModal.play_open(self, panel)
	return self


## The opening every modal shares: `root` (the modal and its scrim) fades in and `p` settles from a hair smaller. Under
## reduce motion only the fade.
static func play_open(root: Control, p: Control) -> void:
	root.modulate.a = 0.0
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 1.0, UIStyle.dur(0.16))
	if UIStyle.reduce_motion:
		return
	p.scale = Vector2(0.97, 0.97)
	tw.tween_property(p, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## True once close() has begun (the fade out): the modal no longer takes Enter (EnterKey).
func is_closing() -> bool:
	return _closing


func close() -> void:
	if _closing:
		return
	_closing = true
	# Its buttons take nothing more while it fades (a double click on Save saves once); the scrim still holds the clicks.
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f != null and is_ancestor_of(f):
		f.release_focus()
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
	if scrim_closes and not locked and GiltPress.is_click(e):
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
