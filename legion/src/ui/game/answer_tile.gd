class_name AnswerTile
extends Button
## One answer of a Trap or reaction prompt as a framed Gilt tile: the responding card on the left, its name and effect
## text on the right (clipped to the tile; the full text is the hover peek and the right-click inspection). The tile is
## the answer's button: a pointing hand, and a gold frame that warms and glows on hover over GiltButton's ease. Nothing
## inside it takes the mouse: hovering anywhere on it peeks its card, a right click anywhere inspects it.

## Inner padding (12 px at the sides: the tile cards line up with the triggering card in its well), and the gap between
## the card and its text.
const PAD := Vector2(12, 7)
const GAP := 10.0
## The card's largest and smallest height (its width follows the card's aspect). A tile shrinks to fit the column, the
## card first and its effect lines with it; at the smallest, five triggered effects still fit, each its name and a line.
const CARD_MAX_H := 108.0
const CARD_MIN_H := 40.0
## The least and the most height one tile may be given (the most lets a lone Trap's effect read in full).
const MIN_ROOM := CARD_MIN_H + 2.0 * PAD.y
const MAX_ROOM := 240.0
## The name's size (it steps down to NAME_MIN_PX so its longest word fits; two lines at most), the effect text's size (a
## step smaller beside a card under SMALL_CARD_H), its line spacing and the most lines of it shown.
const NAME_PX := 14
const NAME_MIN_PX := 11
const EFFECT_PX := 13
const SMALL_CARD_H := 72.0
const EFFECT_SPACING := 0
const EFFECT_LINES := 9

## A right click on the tile: inspect its card.
signal inspect

## The tile's card, its name and its effect text.
var card: CardWidget
var name_label: Label
var effect_label: Label
var _text_col: VBoxContainer
## 0 at rest .. 1 hovered (eased), and whether it is held down.
var _k := 0.0
var _down := false
var _tw: Tween
## A tile to read, never pressed (an optional pick's reacting card: the pick is made on the board).
var passive := false


## A tile for the card `view` (shown face up) named `card_name` with effect `effect`; `option_label` is its option's
## label ("Activate <card>"), the tile's accessible name.
func _init(view: Dictionary, card_name: String, effect: String, option_label: String = "") -> void:
	name = "AnswerTile"
	text = ""
	tooltip_text = ""
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	set_meta("trap_tile", true)
	if option_label != "" and has_method("set_accessibility_name"):
		call("set_accessibility_name", option_label)   # Godot 4.5+ screen readers (no visible text on the tile)
	var body := HBoxContainer.new()
	body.name = "TileBody"
	body.anchor_right = 1.0
	body.anchor_bottom = 1.0
	body.offset_left = PAD.x
	body.offset_right = -PAD.x
	body.offset_top = PAD.y
	body.offset_bottom = -PAD.y
	body.add_theme_constant_override("separation", int(GAP))
	add_child(body)
	card = CardWidget.new().setup(view, "mini")
	card.auto_hover = false
	card.tooltip_text = ""
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.set_meta("mention", true)
	card.set_meta("response", true)
	body.add_child(card)
	CardShadow.attach(card, 8.0, 3.0, Color(0, 0, 0, 0.7))
	_text_col = VBoxContainer.new()
	_text_col.add_theme_constant_override("separation", 2)
	_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(_text_col)
	name_label = Gilt.heading(card_name, NAME_PX, Gilt.GOLD_L, 1.0)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD   # between words only
	name_label.max_lines_visible = 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.custom_minimum_size = Vector2(40, 0)
	name_label.set_meta("name", true)
	_text_col.add_child(name_label)
	effect_label = Gilt.body(effect, EFFECT_PX, Gilt.PARCH, true)
	effect_label.add_theme_constant_override("line_spacing", EFFECT_SPACING)
	effect_label.custom_minimum_size = Vector2(40, 0)
	effect_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	effect_label.set_meta("effect_text", true)
	effect_label.visible = effect != ""
	_text_col.add_child(effect_label)
	GameUi.ignore_mouse(body)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	button_down.connect(func(): _down = true; queue_redraw())
	button_up.connect(func(): _down = false; queue_redraw())
	gui_input.connect(_on_gui_input)


## Lays the tile out `w` wide in at most `room` px of height: the card as tall as the room allows
## (CARD_MIN_H .. CARD_MAX_H), the name on two lines at most, then as many effect lines as fit beside the
## card (or in the room, when it is taller than the card). Returns the tile's height.
func fit(w: float, room: float) -> float:
	var inner := floorf(room - 2.0 * PAD.y)
	var ch := clampf(inner, CARD_MIN_H, CARD_MAX_H)
	var cw := floorf(ch * GiltCardFace.ASPECT)
	if roundf(cw / GiltCardFace.ASPECT) > ch:
		cw -= 1.0                                # the card never outgrows the room
	ch = roundf(cw / GiltCardFace.ASPECT)
	GameUi.resize_card(card, Vector2(cw, ch))
	var tw := maxf(40.0, w - 2.0 * PAD.x - cw - GAP)
	var small := ch < SMALL_CARD_H
	fit_name(name_label, tw, NAME_PX - (1 if small else 0), NAME_MIN_PX)
	# Two name lines only when the card leaves room for them and a line of effect text.
	var name_lines := 2 if inner >= 2.0 * line_h(name_label) + line_h(effect_label) else 1
	name_lines = mini(name_lines, wrapped_lines(name_label, tw))
	name_label.max_lines_visible = name_lines
	var name_h := name_lines * line_h(name_label)
	effect_label.add_theme_font_size_override("font_size", EFFECT_PX - (1 if small else 0))
	var sep := float(_text_col.get_theme_constant("separation"))
	var lh := line_h(effect_label)
	var lines := 0
	if effect_label.text != "":
		lines = floori((maxf(inner, ch) - name_h - sep) / lh)
		lines = clampi(mini(lines, wrapped_lines(effect_label, tw)), 0, EFFECT_LINES)
	effect_label.max_lines_visible = maxi(lines, 1)
	effect_label.visible = lines > 0
	var text_h := name_h + (sep + lines * lh if lines > 0 else 0.0)
	var h := ceilf(maxf(ch, text_h) + 2.0 * PAD.y)
	custom_minimum_size = Vector2(0, h)
	return h


## The height of one line of label `l` at its font size (with the label's line spacing).
static func line_h(l: Label) -> float:
	var px := l.get_theme_font_size("font_size")
	return l.get_theme_font("font").get_height(px) + float(l.get_theme_constant("line_spacing"))


## How many lines label `l`'s text wraps to at width `w` (between words, as the label wraps it).
static func wrapped_lines(l: Label, w: float) -> int:
	var f := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var brk := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var sz := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, w, px, -1, brk)
	return maxi(1, roundi(sz.y / maxf(1.0, f.get_height(px))))


## Makes this a passive tile: no pointing hand, no click or hover sound, no hover glow (still peeked on hover and
## inspected on a right click).
func set_passive() -> void:
	passive = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	button_mask = 0
	set_meta(Sfx.BUTTON_META, "none")
	set_meta(Sfx.HOVER_META, "none")
	queue_redraw()


func _hover(on: bool) -> void:
	if passive:
		return
	if not on:
		_down = false
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if not is_inside_tree():
		_k = 1.0 if on else 0.0
		queue_redraw()
		return
	_tw = create_tween()
	_tw.tween_method(_set_k, _k, 1.0 if on else 0.0, UIStyle.dur(GiltButton.HOVER_IN if on else GiltButton.HOVER_OUT)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_k(v: float) -> void:
	_k = v
	queue_redraw()


## 0 at rest .. 1 hovered (the eased hover state the tile draws).
func hover_k() -> float:
	return _k


func _on_gui_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		inspect.emit()
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var a := 0.5 if disabled else 1.0
	var k := 0.0 if disabled or passive else _k
	if k > 0.0:
		GiltDraw.shadow(self, r, Color(Gilt.GOLD, 0.3 * k), 14.0, 0.0, 4.0)
	GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.92), Color.TRANSPARENT, 3.0)
	# The gold wash of the Gilt boxes, left to right, deeper on hover and while held.
	var a0 := (0.0 if passive else 0.06 + 0.12 * k + (0.06 if _down else 0.0)) * a
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var c0 := Color(Gilt.GOLD, a0)
	var c1 := Color(Gilt.GOLD, 0.015 * a)
	draw_polygon(pts, PackedColorArray([c0, c1, c1, c0]))
	GiltDraw.box(self, r.grow(-3.0), Color.TRANSPARENT, Color(Gilt.LINE_FAINT, Gilt.LINE_FAINT.a * a), 2.0)
	if passive:
		# A tile to read: the plain Gilt line, no gold frame or ornament (nothing to press).
		GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE, 3.0)
		return
	GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD, 0.5 * a).lerp(Color(Gilt.GOLD_HI, 1.0), k), 3.0)
	# The frame's ornament: a gold diamond on the middle of its right edge, brightening on hover.
	GiltDraw.diamond(self, Vector2(r.end.x, r.size.y / 2.0), 9.0, -1.0, (0.6 + 0.4 * k) * a)


## Sets label `l` to the largest size (`start_px` down to `min_px`) at which its longest word fits the width `w`, so a
## name wraps between words instead of being cut.
static func fit_name(l: Label, w: float, start_px: int, min_px: int) -> void:
	var font := l.get_theme_font("font")
	var px := start_px
	var longest := 0.0
	while px > min_px:
		longest = 0.0
		for word in l.text.split(" ", false):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if longest <= w - 2.0:
			break
		px -= 1
	l.add_theme_font_size_override("font_size", px)
