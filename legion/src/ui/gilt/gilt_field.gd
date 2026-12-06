class_name GiltField
extends LineEdit
## A Gilt text field (the GiltSearch box with any leading icon, or none): 40 px dark box, thin gold
## line that warms on focus, placeholder in dim Cormorant italic, typed text in EB Garamond 16.
## Join LAN's address, Host LAN's port.
##
##   var f := GiltField.new("192.168.1.20:24680", "wifi", 320.0)

var _icon: TextureRect


func _init(p_placeholder: String = "", p_icon: String = "", w: float = 240.0) -> void:
	placeholder_text = p_placeholder
	custom_minimum_size = Vector2(w, 40)
	caret_blink = true
	var pad_l := 40 if p_icon != "" else 14
	for st in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.043, 0.035, 0.031, 0.8 if st != "read_only" else 0.45)
		sb.border_color = Gilt.LINE if st != "focus" else Color(Gilt.GOLD_HI, 0.8)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = pad_l
		sb.content_margin_right = 12
		sb.anti_aliasing = true
		add_theme_stylebox_override(st, sb)
	add_theme_font_size_override("font_size", 16)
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
	text_changed.connect(func(_t): _refont())
	_refont()


## Sets the text from code and keeps the face right (placeholder italic, typed text upright).
func set_value(t: String) -> void:
	text = t
	_refont()


func _refont() -> void:
	add_theme_font_override("font", Gilt.body_font() if text != "" else Gilt.label_font(0.5))
