class_name ConfirmDialog
extends Control
## The one confirmation dialog of the game (in-game menu, concede, deck builder, menu screens), built on
## the Gilt modal (`modal`): a dim scrim, the framed panel with the tag as its italic eyebrow, the question as the
## Cinzel title, the Gilt rule, the message, then the choices. Clicking the scrim, Esc or a cancel
## choice closes it; any other choice closes it, then runs its action.
##
## Two choices (`open`) sit in the footer at the right, the cancel before the confirm (the designs'
## Cancel / Host Lobby order); a single choice sits centred (owner, 9 Dec 2026, batch 4: GiltModal centres a
## footer's lone button). Three or more (`open_choices`: Save and quit / Forfeit and quit / Keep
## playing) stack as one column of equal buttons in the order given.
##
## Button families (design review #69-#71): a "primary" choice is the gold banner, a "danger" choice
## (Concede, Delete, Forfeit: cannot be undone) the ember secondary, every other choice (Cancel, Keep
## playing) the Gilt secondary. When a danger choice is offered the cancel holds the keyboard focus, so
## Enter keeps the player safe; otherwise the confirm does. The focused button wears a pale-gold ring.

const PANEL_W := 520.0
## Width of each stacked button in a dialog with three or more choices.
const STACK_W := 320.0
## Footer buttons: minimum width and height (the Gilt secondary).
const BUTTON_W := 160.0
const BUTTON_H := 48.0

## Emitted when the dialog closes (any way).
signal closed

## The choices as built: [{text, style, action}] (dev drivers and tests read it).
var choices: Array = []
## The Gilt modal it is built on (scrim, panel, header, body, footer).
var modal: GiltModal

var _focus_button: BaseButton
var _message: Label


## Opens a dialog as a full-rect child of `parent` (above its other content) and returns it.
## `tag` is the dialog's eyebrow. `style` is the confirm's family: "primary", or "danger" for a step
## that cannot be undone (the cancel then holds the focus).
static func open(parent: Node, title: String, text: String, confirm: String, on_yes: Callable,
		cancel: String = "Keep playing", tag: String = "Confirm", style: String = "primary") -> ConfirmDialog:
	return open_choices(parent, title, text, [choice(confirm, on_yes, style), choice(cancel)], tag)


## Opens a dialog with any number of `choices` (made with `choice`). A choice without an action
## only closes the dialog; clicking the scrim does the same.
static func open_choices(parent: Node, title: String, text: String, list: Array, tag: String = "Confirm") -> ConfirmDialog:
	var d := ConfirmDialog.new()
	d._build(tag, title, text, list)
	parent.add_child(d)
	d.modal.open(d)
	return d


## One dialog choice. `style`: "primary" (gold), "danger" (ember) or "" (plain). An empty
## `action` closes the dialog and does nothing else (the cancel choice).
static func choice(text: String, action: Callable = Callable(), style: String = "") -> Dictionary:
	return {"text": text, "action": action, "style": style}


## Closes the dialog without running any action. `cue` plays panel_close (a dismissal: the scrim or a
## cancel choice); a choice with an action closes silently and keeps its own click.
func close(cue: bool = true) -> void:
	if is_queued_for_deletion():
		return
	if cue:
		Sfx.play("panel_close")
	closed.emit()
	queue_free()


## Presses choice `text` as a click would (dev drivers); returns false when there is none.
func press(text: String) -> bool:
	var b := button_for(text)
	if b == null:
		return false
	b.pressed.emit()
	return true


## The button holding the default keyboard focus (the cancel when a danger choice is offered).
func focus_button() -> BaseButton:
	return _focus_button


## The button of choice `text`, or null.
func button_for(text: String) -> BaseButton:
	for b in find_children("*", "GiltButton", true, false):
		if (b as GiltButton).text == text:
			return b
	return null


func _build(tag: String, title: String, text: String, list: Array) -> void:
	name = "ConfirmDialog"
	choices = list
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = UiLayers.CONFIRM_DIALOG
	mouse_filter = Control.MOUSE_FILTER_STOP
	modal = GiltModal.new(tag, title, Vector2(PANEL_W, 200), false)
	modal.mouse_filter = Control.MOUSE_FILTER_PASS   # a click on the scrim reaches _gui_input (closes)
	var body := modal.body
	var footer := modal.footer
	modal.title_label.add_theme_font_size_override("font_size", 26)
	Sfx.install_button_sounds()
	_message = Gilt.body(text, 16, Gilt.PARCH, true)
	_message.name = "Message"
	_message.custom_minimum_size.x = PANEL_W - 72.0   # wraps at the panel's content width
	_message.add_theme_constant_override("line_spacing", 5)
	_message.visible = text != ""   # a dialog may be its title alone ("Are you sure?")
	body.add_child(_message)
	var stacked := list.size() > 2
	var has_danger := list.any(func(c): return String(c.get("style", "")) == "danger")
	var built: Array = []
	for c in list:
		built.append(_button(c, stacked))
	if stacked:
		var col := VBoxContainer.new()
		col.name = "Choices"
		col.add_theme_constant_override("separation", 10)
		col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(col)
		for b in built:
			col.add_child(b)
	else:
		# Cancel first, then the confirm at the right. Owner, 11 Dec 2026 ("Why does it feel like these buttons are not
		# centered correctly"): the pair sits centred under the body (the modal's footer is right-aligned by default)
		# and both buttons take the same width, so the boxed Cancel and the line-art confirm balance.
		var order := built.duplicate()
		order.sort_custom(func(a, b): return int(not _is_cancel(a)) < int(not _is_cancel(b)))
		var w := 0.0
		for b in order:
			w = maxf(w, (b as Control).custom_minimum_size.x)
		for b in order:
			(b as Control).custom_minimum_size.x = w
			footer.add_child(b)
		footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var first_confirm: BaseButton = null
	for i in built.size():
		var cancel := _is_cancel(built[i])
		if has_danger and cancel and _focus_button == null:
			_focus_button = built[i]
		if not has_danger and not cancel and first_confirm == null:
			first_confirm = built[i]
	if _focus_button == null:
		_focus_button = first_confirm
	# Owner, 14 Dec 2026 (#21): Enter presses the confirm (EnterKey) even when the focus has gone; a danger dialog names
	# no main button, so Enter never concedes, forfeits or deletes (its focused Cancel still answers a focused Enter).
	if not has_danger and first_confirm != null:
		EnterKey.flag(first_confirm)
	# Fit the panel to its content.
	var h := 28.0 + 59.0 + 18.0 + 10.0 + 18.0 + _message_h() + 28.0
	if stacked:
		h += 16.0 + built.size() * BUTTON_H + (built.size() - 1) * 10.0
	else:
		h += 18.0 + 57.0 if list.any(func(c): return String(c.get("style", "")) == "primary") else 18.0 + BUTTON_H
	modal.panel_size = Vector2(PANEL_W, ceilf(h))


func _message_h() -> float:
	if _message.text == "":
		return 0.0   # a dialog that is its title alone keeps no blank line above its choices
	var f := Gilt.body_font()
	var w := PANEL_W - 72.0
	var lines := 0
	for para in _message.text.split("\n"):
		var tw := f.get_string_size(para, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		lines += maxi(1, ceili(tw / w * 1.08))
	return lines * (f.get_height(16) + 5.0)


static func _is_cancel(b: BaseButton) -> bool:
	return bool(b.get_meta(&"is_cancel", false))


func _ready() -> void:
	if _focus_button != null:
		_focus_button.grab_focus.call_deferred()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if not modal.panel.get_global_rect().has_point((e as InputEventMouseButton).global_position):
			accept_event()
			close()


func _button(c: Dictionary, stacked: bool) -> BaseButton:
	var style := String(c.get("style", ""))
	var kind := "secondary"
	match style:
		"primary":
			kind = "primary"
		"danger":
			kind = "danger"
	var b := DialogButton.new(String(c["text"]), kind)
	b.name = "Choice_" + String(c["text"]).replace(" ", "")
	b.set_meta(Sfx.FAMILY_META, style if style != "" else "secondary")
	b.focus_mode = Control.FOCUS_ALL   # keyboard: Tab / arrows move, Enter presses (cancel by default)
	if stacked:
		if kind == "primary":   # a column of equal buttons: the gold label marks the primary
			b.kind = "secondary"
			b.font_size = 14
			b.track = 3.0
			b.height = BUTTON_H
			b.text_color = Gilt.GOLD_L
		b.custom_minimum_size = Vector2(STACK_W, BUTTON_H)
	elif kind == "primary":
		b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 220.0)
	else:
		b.custom_minimum_size = Vector2(maxf(BUTTON_W, b.custom_minimum_size.x), BUTTON_H)
	var act: Callable = c.get("action", Callable())
	b.set_meta(&"is_cancel", not act.is_valid())
	b.pressed.connect(func():
		close(not act.is_valid())
		if act.is_valid():
			act.call())
	return b


## A dialog button: the Gilt button with a pale-gold focus ring while it holds the keyboard focus.
class DialogButton extends GiltButton:
	func _init(p_text: String = "", p_kind: String = "secondary") -> void:
		super(p_text, p_kind)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		super()
		if has_focus():
			var r := Rect2(Vector2.ZERO, size).grow(3.0)
			if kind == "primary":
				r = Rect2(Vector2(8, 6), size - Vector2(16, 12)).grow(3.0)
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD_L, 0.55), 4.0)
