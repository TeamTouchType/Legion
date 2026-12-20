class_name PromptButtons
extends RefCounted
## Builds the prompt pane's answer buttons: declines, list rows, stances, Types and statuses. Each returns a Button with
## its look only; the pane wires what it answers.

## Height of an ordinary answer.
const OPTION_H := 34
## The plain Skip (No, Pass), and "Skip for the rest of this turn" under it: heights and label sizes.
const SKIP_H := 40.0
const SKIP_PX := 14
const PASS_TURN_H := 34.0
const PASS_TURN_PX := 15
## Every gold answer (Confirm, Transform, Yes, Activate) and the Sacrifice: height and Confirm's label size.
const CONFIRM_H := 52.0
const CONFIRM_PX := 15
## A stance answer's height.
const STANCE_H := 44.0
## A Type button: the icon box's left inset and its largest side, the label size, and the compact label size and left
## margin (which still clears the icon box).
const TYPE_ICON_X := 9.0
const TYPE_ICON_MAX := 28.0
const TYPE_PX := 15
const TYPE_COMPACT_PX := 13
const TYPE_COMPACT_LEFT := 38


## The card face's own ATK / DEF badge (grey with gold trim), fitted to the glyph's rect with its aspect kept.
class StanceGlyph extends Control:
	var defense := false

	func _init(def: bool) -> void:
		defense = def
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## The texture drawn: the card face's DEF or ATK badge.
	func badge() -> Texture2D:
		return Gilt.part("def_badge" if defense else "atk_badge")

	func _draw() -> void:
		var tex := badge()
		if tex == null:
			return
		var ts := tex.get_size()
		var k := minf(size.x / ts.x, size.y / ts.y)
		var dst := ts * k
		draw_texture_rect(tex, Rect2((size - dst) / 2.0, dst), false)


## A declining answer: a full-width Gilt box on its own line. The plain Skip (and No, Pass) is the bigger one; "Skip for
## the rest of this turn" is a shorter box in the italic label face (it reads on one line in the pane).
static func decline_button(label: String) -> Button:
	var turn := label == EffectEngine.TRAP_PASS_TURN
	var b := FieldButton.secondary(label, PASS_TURN_PX if turn else SKIP_PX)
	b.custom_minimum_size = Vector2(0, PASS_TURN_H if turn else SKIP_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if turn:
		b.add_theme_font_override("font", Gilt.label_font(0.5))
		b.add_theme_font_size_override("font_size", PASS_TURN_PX)
	b.set_meta("skip_turn" if turn else "skip", true)
	return b


## Makes `b` a full-width row of the option list: its label wraps instead of widening the pane.
static func list_button(b: Button) -> void:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.tooltip_text = ""


## A stance answer: `label` on a full-width plate with the card's stance badge (the ATK sword-diamond or the DEF shield,
## as drawn on the card face) on the left. `option` is the option's own label.
static func stance_button(label: String, option: String) -> Button:
	var b := FieldButton.secondary(label, 13)
	b.custom_minimum_size = Vector2(0, STANCE_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if b.has_theme_stylebox_override(st):
			b.get_theme_stylebox(st).content_margin_left = 38
	var g := StanceGlyph.new(PromptRules.stance_of(option) == "def")
	g.anchor_top = 0.5
	g.anchor_bottom = 0.5
	g.offset_left = 9
	g.offset_right = 33
	g.offset_top = -13
	g.offset_bottom = 13
	b.add_child(g)
	return b


## A Type declaration button: the Type icon on the left and the Type name as text, so the Type is never told by colour
## alone. Every Type has the same filled disc, readable on its own fill.
static func type_button(type_name: String, size: int = TYPE_PX) -> Button:
	var ty := "" if type_name == "No type" else type_name
	var badge := TypeIcons.TypeBadge.new(ty, icon_box(size))
	badge.pip = true
	badge.set_meta("type_icon", true)
	return tinted_button(type_name, UIStyle.type_color(ty), badge, size)


## A status option ("1 Burn") styled like a Type button, in the status's accent colour with its badge where the Type
## icon sits. Its tooltip explains the status, as every status word does on hover.
static func status_button(label: String, size: int = TYPE_PX) -> Button:
	var key := PromptRules.status_key_of(label)
	var tok := CardStatusIcons.Token.new(key, CardStatusIcons.kind_of(key), icon_box(size))
	tok.set_meta("status_icon", key)
	var b := tinted_button(label, CardStatusIcons.accent(key), tok, size)
	b.tooltip_text = StatusHelp.describe(key)
	return b


## The Type / status button body: `text` on a dark ink tile with a thin line in `col`, warming with a soft wash of it on
## hover, and `icon` (a square Control) on the left, vertically centred.
static func tinted_button(text: String, col: Color, icon: Control, size: int = TYPE_PX) -> Button:
	var b := FieldButton.secondary(text, size - 2)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fills := {"normal": Color(col.darkened(0.82), 0.92), "hover": Color(col.darkened(0.68), 0.95), "pressed": Color(col.darkened(0.86), 0.95)}
	for k in fills:
		var fill: Color = fills[k]
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = Color(col.lightened(0.15), 0.75 if k == "normal" else 1.0)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.anti_aliasing = true
		sb.content_margin_left = 42
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		if k == "hover":
			sb.shadow_color = Color(col, 0.35)
			sb.shadow_size = 8
		b.add_theme_stylebox_override(k, sb)
		b.add_theme_color_override("font_color" if k == "normal" else "font_%s_color" % k, type_text_color(fill))
	b.add_theme_color_override("font_focus_color", type_text_color(col))
	if b is JuicyButton:
		(b as JuicyButton).hover_inner_glow = Color(col.lightened(0.2), 0.24)
	# A fixed square icon box, centred on the button's vertical middle; it scales with the label size, not with the
	# button's height. The bottom anchor is set before the top one: Godot clamps a top anchor (0.5) above a bottom anchor
	# still at 0 back to 0, which would stretch the box from the button's top.
	var px := icon_box(size)
	icon.anchor_bottom = 0.5
	icon.anchor_top = 0.5
	icon.anchor_left = 0.0
	icon.anchor_right = 0.0
	icon.offset_top = -px / 2.0
	icon.offset_bottom = px / 2.0
	icon.offset_left = TYPE_ICON_X
	icon.offset_right = TYPE_ICON_X + px
	b.add_child(icon)
	return b


## Every Type button in `row` as wide as the widest, so the rows read as an even grid.
static func even_type_widths(row: Control) -> void:
	var w := 0.0
	for b in row.get_children():
		if b is Button and b.has_meta("type_choice"):
			(b as Button).custom_minimum_size.x = 0.0
			w = maxf(w, (b as Button).get_combined_minimum_size().x)
	for b in row.get_children():
		if b is Button and b.has_meta("type_choice"):
			(b as Button).custom_minimum_size.x = w


## Restyles a Type button between its regular look and the compact one (smaller label, tighter margins, shorter) used
## when the side column is short; the icon box keeps its size and place.
static func compact_type_button(b: Button, compact: bool) -> void:
	b.add_theme_font_size_override("font_size", TYPE_COMPACT_PX if compact else TYPE_PX)
	for k in ["normal", "hover", "pressed"]:
		var sb := b.get_theme_stylebox(k) as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = TYPE_COMPACT_LEFT if compact else 42
			sb.content_margin_right = 8 if compact else 14
			sb.content_margin_top = 4 if compact else 6
			sb.content_margin_bottom = 4 if compact else 6
	b.custom_minimum_size.y = OPTION_H + (0 if compact else 6)


## Side of the icon box of a Type button whose label is `font_px` (fits the left margin).
static func icon_box(font_px: int) -> float:
	return clampf(roundf(font_px * 1.6), 18.0, TYPE_ICON_MAX)


## Readable text colour (white or near-black, whichever contrasts more) on a fill.
static func type_text_color(fill: Color) -> Color:
	var dark := Color(0.06, 0.05, 0.05)
	return dark if contrast(fill, dark) >= contrast(fill, Color.WHITE) else Color.WHITE


## WCAG contrast ratio of two colours.
static func contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)
