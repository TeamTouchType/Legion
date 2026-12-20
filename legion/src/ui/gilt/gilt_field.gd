class_name GiltField
extends LineEdit
## A Gilt text field: a 40 px dark box with any leading icon (or none), a thin gold line that warms on focus, the
## placeholder in dim Cormorant italic and typed text in EB Garamond. GiltSearch is the search field built on it.
##
##   var f := GiltField.new("Name", "user", 320.0)

var _icon: TextureRect


## `px` is the typed text's size, `fill` the box's opacity and `pad_r` the room at its right end.
func _init(p_placeholder: String = "", p_icon: String = "", w: float = 240.0, px: int = 16, fill: float = 0.8,
		pad_r: float = 12.0) -> void:
	placeholder_text = p_placeholder
	custom_minimum_size = Vector2(w, 40)
	caret_blink = true
	var pad_l := 40 if p_icon != "" else 14
	for st in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.043, 0.035, 0.031, fill if st != "read_only" else 0.45)
		sb.border_color = Gilt.LINE if st != "focus" else Color(Gilt.GOLD_HI, 0.8)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = pad_l
		sb.content_margin_right = pad_r
		sb.anti_aliasing = true
		add_theme_stylebox_override(st, sb)
	add_theme_font_size_override("font_size", px)
	add_theme_color_override("font_color", Gilt.PARCH)
	add_theme_color_override("font_uneditable_color", Gilt.MUTED)
	add_theme_color_override("font_placeholder_color", Gilt.DIM)
	add_theme_color_override("caret_color", Gilt.GOLD_L)
	add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
	if p_icon != "":
		_icon = Gilt.icon_rect(p_icon, 16.0, Gilt.GOLD)
		_icon.position = Vector2(14, 12)
		add_child(_icon, false, Node.INTERNAL_MODE_FRONT)
		resized.connect(func(): _icon.position = Vector2(14, (size.y - 16.0) / 2.0))
	text_changed.connect(func(_t): refont())
	refont()


## Sets the text from code and keeps the face right (placeholder italic, typed text upright).
func set_value(t: String) -> void:
	text = t
	refont()


## The placeholder is Cormorant italic, typed text EB Garamond: call it after writing `text` from code.
func refont() -> void:
	add_theme_font_override("font", Gilt.body_font() if text != "" else Gilt.label_font(0.5))
