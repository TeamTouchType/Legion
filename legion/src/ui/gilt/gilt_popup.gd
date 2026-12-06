class_name GiltPopup
extends RefCounted
## Styles a PopupMenu in the Gilt look: dark modal fill with a thin gold line, EB Garamond rows, gold
## hover wash, diamond check and radio marks. Used by GiltSelect and any context menu.


static func style(pm: PopupMenu, font_size: int = 15) -> PopupMenu:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.063, 0.051, 0.043, 0.98)
	panel.border_color = Gilt.LINE
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(3)
	panel.content_margin_left = 6
	panel.content_margin_right = 6
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	panel.shadow_color = Color(0, 0, 0, 0.6)
	panel.shadow_size = 14
	panel.shadow_offset = Vector2(0, 6)
	pm.add_theme_stylebox_override("panel", panel)
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(0.831, 0.686, 0.416, 0.14)
	hov.border_color = Color(0.831, 0.686, 0.416, 0.35)
	hov.border_width_left = 2
	hov.set_corner_radius_all(2)
	pm.add_theme_stylebox_override("hover", hov)
	var sep := StyleBoxLine.new()
	sep.color = Gilt.LINE_SOFT
	sep.thickness = 1
	pm.add_theme_stylebox_override("separator", sep)
	pm.add_theme_font_override("font", Gilt.body_font())
	pm.add_theme_font_size_override("font_size", font_size)
	pm.add_theme_color_override("font_color", Gilt.PARCH)
	pm.add_theme_color_override("font_hover_color", Gilt.GOLD_L)
	pm.add_theme_color_override("font_disabled_color", Gilt.DIM)
	pm.add_theme_color_override("font_separator_color", Gilt.GOLD)
	pm.add_theme_font_override("font_separator", Gilt.label_font(3.0))
	pm.add_theme_constant_override("v_separation", 8)
	pm.add_theme_constant_override("h_separation", 10)
	pm.add_theme_constant_override("item_start_padding", 10)
	pm.add_theme_constant_override("item_end_padding", 14)
	var on := Gilt.icon_tex("_check_on", 18)
	var off := Gilt.icon_tex("_check_off", 18)
	var ron := Gilt.icon_tex("_radio_on", 16)
	var roff := Gilt.icon_tex("_radio_off", 16)
	if on != null:
		pm.add_theme_icon_override("checked", on)
		pm.add_theme_icon_override("checked_disabled", on)
	if off != null:
		pm.add_theme_icon_override("unchecked", off)
		pm.add_theme_icon_override("unchecked_disabled", off)
	if ron != null:
		pm.add_theme_icon_override("radio_checked", ron)
		pm.add_theme_icon_override("radio_checked_disabled", ron)
	if roff != null:
		pm.add_theme_icon_override("radio_unchecked", roff)
		pm.add_theme_icon_override("radio_unchecked_disabled", roff)
	return pm
