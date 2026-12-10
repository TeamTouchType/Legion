class_name DeckUndoToast
extends PanelContainer
## The deck builder's undo toast (owner, 9 Dec 2026, batch 4: "when you remove a card from your deck in the deck
## builder there should be a little toast at the bottom with an undo button in it"). A dark gold-lined pill at the
## bottom centre of the screen naming the card taken out (and how many copies, when the same card is taken out again
## while it shows), with an Undo button that puts them back. It fades out after LIFE_S (the clock restarts on each
## removal and stops while the pointer rests on it); Undo, or a removal of another card, replaces it.
## Owner, 10 Dec 2026 (b): #47 the Undo button is a pill whose right end is concentric with the toast's, BUTTON_INSET in
## from its edges, so it sits inside the curved border; #48 while the pointer is over the toast (its Undo button too)
## the clock stands still and a fade already under way turns back; it runs on when the pointer leaves, with at least
## RESUME_S left.

## Emitted by Undo with the card id and the copies to put back.
signal undo_requested(id: int, n: int)

const HEIGHT := 52.0
## Gap between the toast and the bottom of the screen.
const BOTTOM := 28.0
## Seconds it stays after the last removal.
const LIFE_S := 5.0
const FADE_S := 0.18
## The Undo button's height and its inset from the toast's top, bottom and right edges ((HEIGHT - UNDO_H) / 2).
const UNDO_H := 36.0
const BUTTON_INSET := (HEIGHT - UNDO_H) / 2.0
## Seconds left at least when the pointer leaves the toast (it never vanishes the moment the pointer goes).
const RESUME_S := 1.5

var card_id := -1
var copies := 0
var _name_label: Label
var _count_label: Label
var _undo: GiltButton
var _left := 0.0
var _hover := false
var _closing := false
var _fade: Tween
## The pointer is over the toast or its Undo button, by their mouse_entered / mouse_exited.
var _gui_over := 0
## Whether the pointer is over the toast (tests swap it): its rect holds the pointer, or the toast or its Undo button
## has it (the button takes the pointer itself; going onto it must not count as leaving the toast).
var pointer_over: Callable = func() -> bool:
	return _gui_over > 0 or get_global_rect().has_point(get_global_mouse_position())


func _init() -> void:
	name = "UndoToast"
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("100d0bf2")
	sb.border_color = Color("c9a15e99")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(HEIGHT / 2.0))
	sb.content_margin_left = 20
	sb.content_margin_right = BUTTON_INSET
	sb.content_margin_top = BUTTON_INSET
	sb.content_margin_bottom = BUTTON_INSET
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(0, HEIGHT)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	var minus := Gilt.icon_rect("minus", 16.0, Color("e0605a"))
	minus.name = "RemovedIcon"
	minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(minus)
	_name_label = Label.new()
	_name_label.name = "CardName"
	_name_label.add_theme_font_override("font", Gilt.heading_font(1.0, 600))
	_name_label.add_theme_font_size_override("font_size", 17)
	_name_label.add_theme_color_override("font_color", Gilt.IVORY)
	_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_name_label)
	_count_label = Label.new()
	_count_label.name = "Copies"
	_count_label.add_theme_font_override("font", Gilt.heading_font(1.0, 700))
	_count_label.add_theme_font_size_override("font_size", 17)
	_count_label.add_theme_color_override("font_color", Gilt.GOLD_L)
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_count_label)
	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(gap)
	_undo = GiltButton.new("Undo", "secondary", "undo-2")
	_undo.name = "UndoButton"
	_undo.height = UNDO_H
	_undo.corner = UNDO_H / 2.0
	_undo.custom_minimum_size.x = 112.0
	_undo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_undo.pressed.connect(func(): undo_requested.emit(card_id, copies))
	h.add_child(_undo)
	for c: Control in [self, _undo]:
		c.mouse_entered.connect(func(): _gui_over += 1)
		c.mouse_exited.connect(func(): _gui_over = maxi(0, _gui_over - 1))


## Shows the removal of one copy of card `id` named `card_name`: a further copy of the card already shown adds to its
## count, another card starts afresh. The clock restarts.
func show_removed(id: int, card_name: String) -> void:
	if id == card_id and visible and not _closing:
		copies += 1
	else:
		card_id = id
		copies = 1
	_name_label.text = card_name
	_count_label.text = "×%d" % copies
	_count_label.visible = copies > 1
	_left = LIFE_S
	_closing = false
	visible = true
	reset_size()
	_place()
	_fade_to(1.0, FADE_S)


## Hides it at once (after Undo, or when the deck is replaced).
func dismiss() -> void:
	_kill_fade()
	_gui_over = 0
	visible = false
	modulate.a = 0.0
	card_id = -1
	copies = 0
	_closing = false


## The Undo button.
func undo_button() -> BaseButton:
	return _undo


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	var p := get_parent() as Control
	if p != null:
		p.resized.connect(_place)


func _place() -> void:
	var p := get_parent() as Control
	if p == null:
		return
	size = get_combined_minimum_size()
	position = Vector2(roundf((p.size.x - size.x) / 2.0), roundf(p.size.y - BOTTOM - size.y))


## True while the pointer rests on the toast (its clock stands still).
func hovered() -> bool:
	return _hover


## Seconds left before it fades out.
func time_left() -> float:
	return _left


func _process(delta: float) -> void:
	if not visible:
		return
	var over := bool(pointer_over.call())
	if over != _hover:
		_hover = over
		if over and _closing:
			# The pointer caught it fading: it comes back and waits.
			_closing = false
			_fade_to(1.0, FADE_S)
		if not over:
			_left = maxf(_left, RESUME_S)
	if _closing or _hover:
		return
	_left -= delta
	if _left > 0.0:
		return
	_closing = true
	_fade_to(0.0, FADE_S * 1.5, func():
		if _closing:
			dismiss())


func _kill_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null


## Fades to alpha `to` over `secs` (at once with reduce motion), then calls `done` if valid.
func _fade_to(to: float, secs: float, done: Callable = Callable()) -> void:
	_kill_fade()
	if is_equal_approx(modulate.a, to) and not done.is_valid():
		return
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", to, 0.0 if UIStyle.reduce_motion else secs)
	if done.is_valid():
		_fade.tween_callback(done)
