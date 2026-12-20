class_name GiltSearch
extends GiltField
## The Gilt search field: a GiltField with the search icon and a clear button.


func _init(p_placeholder: String = "Search cards…", w: float = 230.0) -> void:
	super(p_placeholder, "search", w, 15, 0.7, 10.0)
	clear_button_enabled = true
	add_theme_color_override("clear_button_color", Gilt.MUTED)
	add_theme_color_override("clear_button_color_pressed", Gilt.GOLD_L)
	var x := Gilt.icon_tex("x", 14, Color.WHITE)
	if x != null:
		add_theme_icon_override("clear", x)
