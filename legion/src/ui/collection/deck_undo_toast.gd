class_name DeckUndoToast
extends PanelContainer
## The deck builder's undo toast (owner, 9 Dec 2026, batch 4: "when you remove a card from your deck in the deck
## builder there should be a little toast at the bottom with an undo button in it"). A dark gold-lined pill at the
## bottom centre of the screen naming the card taken out (and how many copies, when the same card is taken out again
## while it shows), with an Undo button that puts them back. It fades out after LIFE_S (the clock restarts on each
## removal and stops while the pointer rests on it); Undo, or a removal of another card, replaces it.

## Emitted by Undo with the card id and the copies to put back.
signal undo_requested(id: int, n: int)

const HEIGHT := 52.0
## Gap between the toast and the bottom of the screen.
const BOTTOM := 28.0
## Seconds it stays after the last removal.
const LIFE_S := 5.0
const FADE_S := 0.18

var card_id := -1
var copies := 0
var _name_label: Label
var _count_label: Label
var _undo: GiltButton
var _left := 0.0
var _hover := false
var _closing := false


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
	sb.content_margin_right = 8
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
	_undo.height = 36.0
	_undo.custom_minimum_size.x = 112.0
	_undo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_undo.pressed.connect(func(): undo_requested.emit(card_id, copies))
	h.add_child(_undo)
	mouse_entered.connect(func(): _hover = true)
	mouse_exited.connect(func(): _hover = false)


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
	if modulate.a < 1.0:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 1.0, 0.0 if UIStyle.reduce_motion else FADE_S)


## Hides it at once (after Undo, or when the deck is replaced).
func dismiss() -> void:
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


func _process(delta: float) -> void:
	if not visible or _closing or _hover:
		return
	_left -= delta
	if _left > 0.0:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.0 if UIStyle.reduce_motion else FADE_S * 1.5)
	tw.tween_callback(func():
		if _closing:
			dismiss())
