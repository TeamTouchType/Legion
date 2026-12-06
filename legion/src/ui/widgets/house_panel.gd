class_name HousePanel
extends PanelContainer
## The house plate for every modal, popover and prompt (F06-01), in the Gilt look since the UI redesign
## (owner 5 Dec 2026; giltlib `modal`): a dark textured surface (#100D0Bf2 with the leather grain), a thin
## gold line, a fainter inner trim 6 px inside, the top and bottom ornament diamonds and a big soft shadow.
## The optional header row carries an italic Cormorant eyebrow (gold, 4 px tracking) and a tag at its right.
##
## Content goes into `body` (a VBoxContainer under the header). The panel sizes to its content
## like any PanelContainer; `fit(w)` settles wrapped text at a fixed width. `appear()` pops it in;
## `attend()` adds the prompt's breathing attention loop (the line warms to gold with a soft gold glow).
## Both are static under reduced motion.
##
##     var p := HousePanel.new("Confirm", "")       # header eyebrow, optional tag
##     p.add_headline("Concede this game?", 26, true)
##     p.body.add_child(some_content)
##     parent.add_child(p)
##     p.appear()

## Height of the header row (the eyebrow line).
const HEAD_H := 22.0
## Line width and corner radius.
const BORDER := 1
const RADIUS := 4
## Kept for callers: the old accent bar's room (the Gilt plate has none).
const ACCENT_W := 0.0
## Surface fill (giltlib modal #100D0Bf2) and its leather grain.
const BODY_TOP := Gilt.MODAL_FILL
const BODY_BOTTOM := Gilt.MODAL_FILL
const GRAIN := 0.16
## Pop-in: start scale and the flare that settles (attention and appear).
const POP_SCALE := 0.96
const POP_TIME := 0.3
const FLARE_TIME := 0.7
const FADE_TIME := 0.15
## Breathing period (s) of the attention loop.
const BREATH := 1.6
## Shadow at rest (dark) and the gold glow of the flare.
const GLOW_REST_A := 0.6
const GLOW_REST_SIZE := 22
const GLOW_FLARE_SIZE := 28

## Header row: the pip, `title_label` and `tag_label` (null without a header).
var head_row: HBoxContainer
## Header strip title (small caps, bright gold).
var title_label: Label
## Optional tag at the right of the header strip (hidden while empty).
var tag_label: Label
## Content column under the header; add the panel's content here.
var body: VBoxContainer
## Corner flourish arm length (px); the header row keeps its tag clear of the flourish.
var arm: float = 14.0:
	set(v):
		arm = v
		_fit_head_end()
		queue_redraw()
## Draw the faint diagonal weave over the body.
var weave: bool = true
## appear() plays the panel_open cue.
var open_sound: bool = true

var _box: StyleBoxFlat
var _col: VBoxContainer
var _head_end: Control
var _header: bool = true
var _tween: Tween
## True while dismiss() plays the closing motion (the panel is still visible until it ends).
var dismissing: bool = false
var _gen := 0


## `title` and `tag` fill the header strip (`header` false leaves it out). `pad` is the content
## padding: x on the left (plus the accent bar) and right, y at the bottom (and at the top
## without a header). `gap` separates the header from the body and the body's children.
func _init(title: String = "", tag: String = "", pad: Vector2 = Vector2(22, 18), gap: int = 10, header: bool = true) -> void:
	_header = header
	_box = StyleBoxFlat.new()
	_box.bg_color = Color(0, 0, 0, 0)
	_box.draw_center = true
	_box.border_color = Gilt.LINE
	_box.set_border_width_all(0)   # the line is drawn in _draw (over the surface), in border_color
	_box.set_corner_radius_all(RADIUS)
	_box.anti_aliasing = true
	_box.content_margin_left = pad.x + ACCENT_W
	_box.content_margin_right = pad.x
	_box.content_margin_top = pad.y
	_box.content_margin_bottom = pad.y
	_box.shadow_color = _rest_shadow()
	_box.shadow_size = GLOW_REST_SIZE
	_box.shadow_offset = Vector2(0, 8)
	add_theme_stylebox_override("panel", _box)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", gap)
	add_child(_col)
	if header:
		head_row = HBoxContainer.new()
		head_row.add_theme_constant_override("separation", 8)
		head_row.custom_minimum_size = Vector2(40, HEAD_H)
		head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_col.add_child(head_row)
		title_label = Gilt.eyebrow(title.to_upper(), 13, Gilt.GOLD, 4.0)
		title_label.clip_text = true
		title_label.custom_minimum_size = Vector2(40, 0)
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head_row.add_child(title_label)
		tag_label = Gilt.eyebrow(tag.to_upper(), 12, Gilt.MUTED, 2.0)
		tag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag_label.visible = tag != ""
		head_row.add_child(tag_label)
		_head_end = Control.new()
		_head_end.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head_row.add_child(_head_end)
		_fit_head_end()
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", gap)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(body)


# Room at the right end of the header row so the tag never runs under the corner flourish.
func _fit_head_end() -> void:
	if _head_end != null:
		_head_end.custom_minimum_size.x = 0.0


## The rim style (border colour, glow, content margins).
func box() -> StyleBoxFlat:
	return _box


## Sets the header strip title (shown in capitals).
func set_title(text: String) -> void:
	if title_label != null:
		title_label.text = text.to_upper()


## Sets the header strip tag ("" hides it).
func set_tag(text: String) -> void:
	if tag_label != null:
		tag_label.text = text.to_upper()
		tag_label.visible = text != ""


## Size the panel adds around `body`: margins, the header row and the gap under it.
func chrome_size() -> Vector2:
	var gap := float(_col.get_theme_constant("separation"))
	var h := _box.content_margin_top + _box.content_margin_bottom
	if head_row != null:
		h += head_row.custom_minimum_size.y + gap
	return Vector2(_box.content_margin_left + _box.content_margin_right, h)


## Headlines at or above this size are screen titles (TitleText SCREEN, T2); smaller ones are
## section headers (SECTION, T3). Design review 1.4.1 / D3.
const HEADLINE_SCREEN_PX := 22


## Adds the house headline to the body: a display-face title with depth (TitleText, D3) over a
## fading gold rule. Returns the title label (its TitleText overlay draws it; set `text` and the
## font size on the label as before). `tier` -1 picks SCREEN for `font_size` >= HEADLINE_SCREEN_PX,
## else SECTION (whose own underline is left to the house rule). `wrap` word-wraps it: use it only
## on a panel with a set width (a wrapped label in a content-sized panel measures itself one word
## wide and makes the panel tall).
func add_headline(text: String, font_size: int = 21, centred: bool = false, rule_h: float = 8.0, wrap: bool = true, tier: int = -1) -> Label:
	var t := Gilt.heading(text, font_size, Gilt.IVORY, 2.0 if font_size >= HEADLINE_SCREEN_PX else 1.5)
	t.custom_minimum_size = Vector2(40, 0)
	if wrap:
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centred:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(t)
	var rule := GiltRule.new(true, true, 7.0)
	rule.custom_minimum_size.y = maxf(6.0, rule_h)
	body.add_child(rule)
	return t


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size / 2.0
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 4.0 or r.size.y <= 4.0:
		return
	GiltDraw.panel(self, r, BODY_TOP, GRAIN if weave else 0.0, Color.TRANSPARENT, RADIUS)
	GiltDraw.box(self, r.grow(-6.0), Color.TRANSPARENT, Gilt.LINE_FAINT, 2.0)
	GiltDraw.box(self, r, Color.TRANSPARENT, _box.border_color, RADIUS)
	GiltDraw.ornaments(self, r, 10.0)


## Sizes the panel to its content at width `w`. Wrapped labels report a minimum height measured at
## whatever width they had when last laid out, so the panel is resized in passes, one frame apart,
## until the measured height stops changing (usually two passes).
func fit(w: float) -> void:
	_gen += 1
	var gen := _gen
	custom_minimum_size.x = w
	size = Vector2(w, 0)
	size = Vector2(w, get_combined_minimum_size().y)
	if not is_inside_tree():
		return
	_settle(w, gen)


func _settle(w: float, gen: int) -> void:
	var last := -1.0
	for i in 4:
		await get_tree().process_frame
		if gen != _gen or not is_instance_valid(self):
			return
		size = Vector2(w, 0)
		var h := get_combined_minimum_size().y
		size = Vector2(w, h)
		if is_equal_approx(h, last):
			return
		last = h


## Opening animation of a modal: fades in and pops from 92 % with a gold flare that settles, with
## the panel_open cue (design review #106). Nothing moves under reduced motion (the panel simply
## shows at rest); the cue still plays.
func appear() -> void:
	_kill()
	_rest()
	dismissing = false
	if is_inside_tree() and open_sound:
		Sfx.play("panel_open")
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	modulate.a = 0.0
	_pop()
	_tween.tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_TIME))


## Closing motion of a popover (final review 2026-11-05: every in-game panel closes the same way as
## the in-game menu, L13): the panel_close cue, then UIStyle.tween_out (fade and 0.97 scale; a short
## fade under reduced motion) and hidden, left at rest for the next appear(). A second call while it
## closes, or on a hidden panel, does nothing; appear() during the motion takes it back.
func dismiss() -> void:
	if not visible or dismissing:
		return
	_kill()
	_rest()
	if not is_inside_tree():
		visible = false
		return
	Sfx.play("panel_close")
	dismissing = true
	_tween = UIStyle.tween_out(self)
	_tween.tween_callback(func() -> void:
		dismissing = false
		_rest())


## True while the panel is shown and not on its way out.
func is_open() -> bool:
	return visible and not dismissing


## Attention treatment of the input prompt (F03-25): a pop and gold flare when `fresh` (a new
## choice), then a gentle breathing border and glow. Static (bright rim) under reduced motion.
func attend(fresh: bool) -> void:
	_kill()
	_rest()
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	if not fresh:
		_breathe()
		return
	_pop()
	_tween.chain().tween_callback(_breathe)


## Stops any animation and leaves the panel at rest.
func calm() -> void:
	_kill()
	_rest()


func _rest() -> void:
	_box.border_color = Gilt.LINE
	_box.shadow_color = _rest_shadow()
	_box.shadow_size = GLOW_REST_SIZE
	scale = Vector2.ONE
	modulate.a = 1.0


func _pop() -> void:
	scale = Vector2(POP_SCALE, POP_SCALE)
	_box.border_color = Gilt.GOLD_HI
	_box.shadow_color = _glow(0.55)
	_box.shadow_size = GLOW_FLARE_SIZE
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2.ONE, UIStyle.dur(POP_TIME)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_box, "shadow_size", GLOW_REST_SIZE, UIStyle.dur(FLARE_TIME)).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_box, "shadow_color", _rest_shadow(), UIStyle.dur(FLARE_TIME)).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_box, "border_color", Gilt.LINE, UIStyle.dur(FLARE_TIME)).set_trans(Tween.TRANS_SINE)


func _breathe() -> void:
	_kill()
	_tween = create_tween().set_loops()
	var half := UIStyle.dur(BREATH) / 2.0
	_tween.tween_property(_box, "border_color", Gilt.LINE, half).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_box, "shadow_color", _glow(0.08), half).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_box, "border_color", Color(Gilt.GOLD_HI, 0.9), half).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_box, "shadow_color", _glow(0.28), half).set_trans(Tween.TRANS_SINE)


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


static func _glow(a: float) -> Color:
	return Color(Gilt.GOLD, a)


## The panel's dark resting shadow.
static func _rest_shadow() -> Color:
	return Color(0, 0, 0, GLOW_REST_A)


## Kept for callers: a small gold diamond (the Gilt eyebrow carries no pip).
class Pip extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(9, 9)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GiltDraw.diamond(self, size / 2.0, 8.0)
