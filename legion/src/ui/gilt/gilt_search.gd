class_name GiltSearch
extends LineEdit
## Gilt search field (giltlib Search): 40 px dark box, thin gold line, a gold search icon, placeholder in
## Cormorant italic (dim), typed text in EB Garamond. Emits LineEdit's text_changed as usual.

var _icon: TextureRect


func _init(p_placeholder: String = "Search cards…", w: float = 230.0) -> void:
	placeholder_text = p_placeholder
	custom_minimum_size = Vector2(w, 40)
	clear_button_enabled = true
	caret_blink = true
	for st in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.043, 0.035, 0.031, 0.7)
		sb.border_color = Gilt.LINE if st != "focus" else Color(Gilt.GOLD_HI, 0.8)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 40
		sb.content_margin_right = 10
		sb.anti_aliasing = true
		add_theme_stylebox_override(st, sb)
	add_theme_font_override("font", Gilt.body_font())
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", Gilt.PARCH)
	add_theme_color_override("font_placeholder_color", Gilt.DIM)
	add_theme_color_override("caret_color", Gilt.GOLD_L)
	add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
	add_theme_color_override("clear_button_color", Gilt.MUTED)
	add_theme_color_override("clear_button_color_pressed", Gilt.GOLD_L)
	var x := Gilt.icon_tex("x", 14, Color.WHITE)
	if x != null:
		add_theme_icon_override("clear", x)
	_icon = Gilt.icon_rect("search", 16.0, Gilt.GOLD)
	_icon.position = Vector2(14, 12)
	add_child(_icon, false, Node.INTERNAL_MODE_FRONT)
	resized.connect(func(): _icon.position = Vector2(14, (size.y - 16.0) / 2.0))
	text_changed.connect(func(_t): _refont())
	_refont()


## The placeholder is Cormorant italic, typed text EB Garamond: swap the face with the content.
func _refont() -> void:
	add_theme_font_override("font", Gilt.body_font() if text != "" else Gilt.label_font(0.5))
