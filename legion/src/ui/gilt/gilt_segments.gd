class_name GiltSegments
extends HBoxContainer
## A segmented choice row of the Gilt designs (host-game.png "Series length" / "Decks"): equal-width
## segment tiles 8 px apart, exactly one lit (warm gold with a soft glow, GiltButton "segment").
##
##   var seg := GiltSegments.new(["Single game", "Best of 3", "Best of 5"], 1)
##   seg.chosen.connect(func(i): ...)

## Emitted when the player picks segment `index` (not when set from code).
signal chosen(index: int)

var buttons: Array[GiltButton] = []
var selected := -1
var _group := ButtonGroup.new()


func _init(labels: Array, p_selected: int = 0, gap: int = 8) -> void:
	add_theme_constant_override("separation", gap)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_group.allow_unpress = false
	var w := 0.0
	for i in labels.size():
		var b := GiltButton.segment(String(labels[i]), i == p_selected)
		b.name = "Segment%d" % i
		b.button_group = _group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func():
			if selected != idx:
				selected = idx
				chosen.emit(idx))
		add_child(b)
		buttons.append(b)
		w = maxf(w, b.custom_minimum_size.x)
	# Equal widths: every tile at least as wide as the widest label needs.
	for b in buttons:
		b.custom_minimum_size.x = w
	selected = p_selected


## Lights segment `i` without emitting `chosen`.
func select(i: int) -> void:
	if i < 0 or i >= buttons.size():
		return
	selected = i
	buttons[i].set_pressed_no_signal(true)
	for k in buttons.size():
		if k != i:
			buttons[k].set_pressed_no_signal(false)
		buttons[k].queue_redraw()
