class_name CardPainter
extends RefCounted
## Per-widget drawing context for a CardWidget: the canvas to draw on, a snapshot of the card state
## taken at the start of each _draw (view, kind, rotation, scale, card rect) and the scaled drawing
## primitives every card part uses. The part painters (GiltCardFace, CardRulesBack, CardLayouts, CardOverlays) are
## static functions that take one of these.
##
## Card-face parts draw in portrait face space; set_face_transform() maps it onto the widget.

## Smallest font size (px) a status count is drawn at.
const MIN_FS := 6
## draw_string's default justification flags (the parameter has to be given to reach `oversampling`).
const _JUST := TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND

## One reusable style box: StyleBoxFlat.draw emits its commands immediately, so sharing is safe
## and avoids allocating a StyleBoxFlat for every ring/plate on every redraw.
static var _sb := StyleBoxFlat.new()

## Canvas every part draws on (the owning CardWidget).
var ci: CanvasItem
## Redacted card view being drawn (shared with the widget; never modified while drawing).
var view: Dictionary = {}
## Card size kind ("board", "hand", "big" ...).
var size_kind: String = "board"
## Drawn turned sideways (Defense).
var rotated: bool = false
## Hover glow on (externally driven or self-managed hover).
var hover: bool = false
## Combat preview: "atk" / "def" / "" (none), the value to show and its +/- bonus tag.
var pv_stat: String = ""
## Preview value shown.
var pv_value: int = 0
## Preview bonus tag.
var pv_bonus: int = 0
## G3 (owner, 7 Dec 2026): the card cannot be paid for now; the cost gem is drawn greyed out.
var unaffordable: bool = false
## P2 (10 Dec 2026): the card art is drawn by the widget's finish layer (CardCosmeticLayers), not on the face: the
## face draws everything else (foot gradient, frame, name, badges) exactly as on a plain card.
var art_external: bool = false
## Scale of the base-unit geometry.
var s: float = 1.0
## Drawn card rect in widget space and the unrotated portrait size.
var cr := Rect2()
## Unrotated portrait size.
var ps := Vector2(85, 128)
## Draw scale (F05-03 hover lift): the face is laid out at its RESTING size (s, cr, ps and every font
## size come from it) and every command is drawn scaled by `k` about the widget origin, so a lifted
## card shows exactly its resting line breaks and proportions, only bigger.
var k: float = 1.0
## Raster oversampling for every text draw (0.0 = the viewport's own). Set by the widget to the
## viewport oversampling times the card's on-screen scale (lift and any `scale` above it), so the
## glyphs drawn under `k` are rasterised at their final pixel size and stay sharp.
var text_os: float = 0.0
## Status / Rune icons drawn by the last draw: {"rect": widget-space Rect2, "label": tooltip text}
## (CardStatusIcons fills it; the widget shows StatusTip over them).
var hits: Array = []
## Tests: when true every text draw appends a record of its layout (text, size, face-space position).
var tracing := false
## The records of the last draw while `tracing`.
var trace: Array = []


func _init(canvas: CanvasItem) -> void:
	ci = canvas


## Horizontal squash of the hover flip (1 = flat, 0 = edge-on), about the card's vertical centre line.
var flip_sx: float = 1.0


## Resting-layout space -> widget space: the lift scale `k` about the widget origin (and the flip squash
## about the card's centre line).
func base_xform() -> Transform2D:
	if flip_sx < 0.999:
		var cx := cr.get_center().x
		return Transform2D(0.0, Vector2(k * flip_sx, k), 0.0, Vector2(cx * k * (1.0 - flip_sx), 0.0))
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)


## Card-face (portrait) space -> widget space: the face is turned 90 degrees clockwise when `rotated`.
func face_xform() -> Transform2D:
	if rotated:
		return base_xform() * Transform2D(PI / 2.0, Vector2(cr.end.x, cr.position.y))
	return base_xform() * Transform2D(0.0, cr.position)


## Draw subsequent commands in card-face space.
func set_face_transform() -> void:
	_set_xf(face_xform())


## Draw subsequent commands in plain (resting-layout) widget space.
func reset_transform() -> void:
	_set_xf(base_xform())


## While a rotated face is drawn, the parts drawn next (centred on face point `c`) stay upright in
## screen space at the same spot on the card: ATK/DEF badges, cost gem, type pip. Pair with upright_end().
func upright_begin(c: Vector2) -> void:
	if rotated:
		_set_xf(Transform2D(0.0, Vector2(k, k), 0.0, face_xform() * c - c * k))


## Ends an upright-drawing section started by upright_begin().
func upright_end() -> void:
	if rotated:
		_set_xf(face_xform())


## The canvas transform the painter last set (what a local transform must compose onto).
var xf := Transform2D.IDENTITY


func _set_xf(to: Transform2D) -> void:
	xf = to
	ci.draw_set_transform_matrix(to)


## One line of text on canvas item `on`, its left end and baseline at `at`, rasterised at `os` (see text_os).
static func line(on: CanvasItem, font: Font, at: Vector2, text: String, fsz: int, col: Color, os: float) -> void:
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, os)


## The outline `w` px wide of the text line() draws with the same arguments (drawn under it).
static func line_outline(on: CanvasItem, font: Font, at: Vector2, text: String, fsz: int, w: int, col: Color, os: float) -> void:
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, w, col,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, os)


## line() condensed to `xk` (<= 1) of its width from its left end, over a copy `shadow_dy` px lower in `shadow`.
## `base` is the canvas transform the caller draws under: the squeeze composes onto it and it is set again after.
static func line_condensed(on: CanvasItem, base: Transform2D, font: Font, at: Vector2, text: String, fsz: int, col: Color,
		xk: float, os: float, shadow: Color = Color.TRANSPARENT, shadow_dy: float = 0.0) -> void:
	var squeeze := xk < 0.999
	if squeeze:
		on.draw_set_transform_matrix(base * Transform2D(0.0, Vector2(xk, 1.0), 0.0, Vector2(at.x, 0.0)))
		at.x = 0.0
	if shadow.a > 0.0:
		line(on, font, at + Vector2(0, shadow_dy), text, fsz, shadow, os)
	line(on, font, at, text, fsz, col, os)
	if squeeze:
		on.draw_set_transform_matrix(base)


## One line of text centred on `centre`, with an optional dark outline `outline` px wide.
func text_c(font: Font, text: String, centre: Vector2, fsz: int, col: Color, outline: float = 0.0) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
	var pos := Vector2(centre.x - sz.x / 2.0, centre.y + (font.get_ascent(fsz) - font.get_descent(fsz)) / 2.0)
	if tracing:
		trace.append(["centred", text, fsz, pos])
	if outline > 0.0:
		ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, int(ceil(outline)), Color(0, 0, 0, 0.7), _JUST, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, text_os)
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col, _JUST, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, text_os)


## H14 / H19: one line of text centred in a box `width` wide whose top-left is `pos_top_left` and
## `line_h` tall, condensed horizontally by `xk` (<= 1) about its own centre, so a long card name
## keeps every letter on one line. `xk` 1 is a plain centred line.
func text_squeezed(font: Font, text: String, pos_top_left: Vector2, width: float, fsz: int, col: Color, xk: float, line_h: float) -> void:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var base_y := pos_top_left.y + line_h / 2.0 + (font.get_ascent(fsz) - font.get_descent(fsz)) / 2.0
	var left := pos_top_left.x + (width - tw * xk) / 2.0
	if tracing:
		trace.append(["line", text, fsz, Vector2(left, base_y), tw * xk, HORIZONTAL_ALIGNMENT_CENTER, xk])
	line_condensed(ci, xf, font, Vector2(left, base_y), text, fsz, col, xk, text_os)


## A shaped paragraph with its top-left at `pos`, rasterised at `text_os`.
func para(tp: TextParagraph, pos: Vector2, col: Color) -> void:
	if tracing:
		# Every line TextParagraph.draw paints (it ignores max_lines_visible) and their total height.
		var lines := []
		var drawn_h := 0.0
		for i in tp.get_line_count():
			lines.append(tp.get_line_range(i))
			drawn_h += tp.get_line_size(i).y
		trace.append(["para", tp.get_size(), pos, lines, drawn_h])
	tp.draw(ci.get_canvas_item(), pos, col, Color(1, 1, 1), text_os)


## Resets the shared style box to a plain fill/border (no shadow) and returns it.
func sbox(fill: Color, border: Color, bw: int, radius: int, with_center: bool = true) -> StyleBoxFlat:
	var sb := _sb
	sb.bg_color = fill
	sb.draw_center = with_center
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2.ZERO
	return sb


## Unfilled rounded ring of width `width` on `rect`.
func ring(col: Color, width: float, rect: Rect2, radius: float) -> void:
	var sb := sbox(Color.TRANSPARENT, col, maxi(1, roundi(width)), maxi(1, roundi(radius)), false)
	ci.draw_style_box(sb, rect)


## Filled rounded rect with an optional border `bw` px wide.
func round_rect(rect: Rect2, fill: Color, radius: float, border: Color = Color.TRANSPARENT, bw: float = 0.0) -> void:
	var sb := sbox(fill, border, maxi(1, roundi(bw)) if bw > 0.0 else 0, maxi(1, roundi(radius)))
	ci.draw_style_box(sb, rect)
