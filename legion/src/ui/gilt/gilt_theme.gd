class_name GiltTheme
extends RefCounted
## The Gilt look on the game-wide Theme (UIStyle.make_theme calls apply()): plain Buttons become the Gilt
## secondary box (dark fill, thin gold line, Cinzel), scroll bars a hairline track with a slim gold thumb,
## popups / dropdowns the Gilt list, LineEdits the Gilt field, tooltips (status names) a small Gilt panel.
## The bespoke Gilt controls (src/ui/gilt) draw themselves and ignore this.


static func _box(fill: Color, border: Color, radius: int = 3, pad_x: int = 20, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	return sb


static func apply(th: Theme) -> Theme:
	# Buttons: the Gilt secondary.
	var normal := _box(Color(0.051, 0.043, 0.039, 0.8), Gilt.LINE)
	var hover := _box(Color(0.12, 0.095, 0.06, 0.9), Color(Gilt.GOLD_HI, 0.85))
	var pressed := _box(Color(0.165, 0.122, 0.071, 0.95), Gilt.GOLD_HI)
	var disabled := _box(Color(0.051, 0.043, 0.039, 0.5), Color(Gilt.LINE, 0.25))
	th.set_stylebox("normal", "Button", normal)
	th.set_stylebox("hover", "Button", hover)
	th.set_stylebox("pressed", "Button", pressed)
	th.set_stylebox("hover_pressed", "Button", pressed)
	th.set_stylebox("disabled", "Button", disabled)
	th.set_font("font", "Button", Gilt.heading_font(2.5))
	th.set_font_size("font_size", "Button", 14)
	th.set_color("font_color", "Button", Gilt.PARCH)
	th.set_color("font_hover_color", "Button", Gilt.GOLD_L)
	th.set_color("font_pressed_color", "Button", Gilt.GOLD_L)
	th.set_color("font_hover_pressed_color", "Button", Gilt.GOLD_L)
	th.set_color("font_disabled_color", "Button", Gilt.DIM)
	# OptionButton: the Gilt select.
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := _box(Gilt.INK, Gilt.LINE if st in ["normal", "disabled"] else Color(Gilt.GOLD_HI, 0.85), 3, 14, 8)
		th.set_stylebox(st, "OptionButton", sb)
	th.set_font("font", "OptionButton", Gilt.body_font())
	th.set_font_size("font_size", "OptionButton", 16)
	th.set_color("font_color", "OptionButton", Gilt.PARCH)
	th.set_color("font_hover_color", "OptionButton", Gilt.IVORY)
	var arrow := Gilt.icon_tex("chevron-down", 15, Gilt.GOLD)
	if arrow != null:
		th.set_icon("arrow", "OptionButton", arrow)
	# LineEdit: the Gilt field.
	for st in ["normal", "focus", "read_only"]:
		var sb := _box(Color(0.043, 0.035, 0.031, 0.7), Gilt.LINE if st != "focus" else Color(Gilt.GOLD_HI, 0.8), 3, 14, 8)
		th.set_stylebox(st, "LineEdit", sb)
	th.set_font("font", "LineEdit", Gilt.body_font())
	th.set_font_size("font_size", "LineEdit", 16)
	th.set_color("font_color", "LineEdit", Gilt.PARCH)
	th.set_color("font_placeholder_color", "LineEdit", Gilt.DIM)
	th.set_color("caret_color", "LineEdit", Gilt.GOLD_L)
	th.set_color("selection_color", "LineEdit", Color(0.831, 0.686, 0.416, 0.3))
	# Scroll bars: a hairline track and a slim gold thumb.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.227, 0.18, 0.133, 0.55)
	track.content_margin_left = 1
	track.content_margin_right = 1
	track.set_corner_radius_all(1)
	var thumbs := []
	for c in [Color(Gilt.GOLD, 0.55), Color(Gilt.GOLD_HI, 0.9), Gilt.GOLD_L]:
		var g := StyleBoxFlat.new()
		g.bg_color = c
		g.set_corner_radius_all(2)
		g.content_margin_left = 2
		g.content_margin_right = 2
		g.content_margin_top = 16
		g.content_margin_bottom = 16
		thumbs.append(g)
	th.set_stylebox("scroll", "VScrollBar", track)
	th.set_stylebox("scroll_focus", "VScrollBar", track)
	th.set_stylebox("grabber", "VScrollBar", thumbs[0])
	th.set_stylebox("grabber_highlight", "VScrollBar", thumbs[1])
	th.set_stylebox("grabber_pressed", "VScrollBar", thumbs[2])
	th.set_stylebox("scroll", "HScrollBar", track)
	th.set_stylebox("grabber", "HScrollBar", thumbs[0])
	th.set_stylebox("grabber_highlight", "HScrollBar", thumbs[1])
	th.set_stylebox("grabber_pressed", "HScrollBar", thumbs[2])
	th.set_constant("scrollbar_v_separation", "ScrollContainer", 14)
	# Popups.
	var pm := PopupMenu.new()
	GiltPopup.style(pm)
	for k in ["panel", "hover", "separator"]:
		th.set_stylebox(k, "PopupMenu", pm.get_theme_stylebox(k))
	th.set_font("font", "PopupMenu", Gilt.body_font())
	th.set_font_size("font_size", "PopupMenu", 15)
	th.set_color("font_color", "PopupMenu", Gilt.PARCH)
	th.set_color("font_hover_color", "PopupMenu", Gilt.GOLD_L)
	th.set_color("font_separator_color", "PopupMenu", Gilt.GOLD)
	for k in ["checked", "unchecked", "radio_checked", "radio_unchecked"]:
		var ic := pm.get_theme_icon(k)
		th.set_icon(k, "PopupMenu", ic)
		th.set_icon(k + "_disabled", "PopupMenu", ic)
	pm.free()
	# Tooltips (status names): a small Gilt panel.
	var tip := _box(Color(0.063, 0.051, 0.043, 0.97), Gilt.LINE, 3, 10, 7)
	tip.shadow_color = Color(0, 0, 0, 0.6)
	tip.shadow_size = 10
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_font("font", "TooltipLabel", Gilt.body_font())
	th.set_font_size("font_size", "TooltipLabel", 15)
	th.set_color("font_color", "TooltipLabel", Gilt.PARCH)
	# Check boxes: the Gilt box and diamond.
	var on := Gilt.icon_tex("_check_on", 20)
	var off := Gilt.icon_tex("_check_off", 20)
	if on != null:
		th.set_icon("checked", "CheckBox", on)
		th.set_icon("checked_disabled", "CheckBox", on)
	if off != null:
		th.set_icon("unchecked", "CheckBox", off)
		th.set_icon("unchecked_disabled", "CheckBox", off)
	th.set_font("font", "CheckBox", Gilt.body_font())
	th.set_font_size("font_size", "CheckBox", 16)
	th.set_color("font_color", "CheckBox", Gilt.PARCH)
	th.set_color("font_pressed_color", "CheckBox", Gilt.PARCH)
	th.set_color("font_hover_color", "CheckBox", Gilt.IVORY)
	th.set_color("font_hover_pressed_color", "CheckBox", Gilt.IVORY)
	th.set_color("default_color", "RichTextLabel", Gilt.PARCH)
	th.set_color("font_color", "Label", Gilt.PARCH)
	return th
