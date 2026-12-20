class_name FxPart
extends RefCounted
## Base of the FxPlayer components (spotlight, banners, effect handlers). A part keeps a
## back-reference to its FxPlayer and creates every tween, node and cleanup through it, so
## FxPlayer.finish_all() kills and frees everything a part started.

## Outline colour of the pill titles (spotlight caption, turn banner).
const TITLE_OUTLINE := Color(0, 0, 0, 0.8)
## Shadow colour of the pills.
const PILL_SHADOW := Color(0, 0, 0, 0.5)
## Dark fill of the pills (before the per-pill alpha).
const PILL_FILL := Color(0.05, 0.04, 0.035)

var _fx: FxPlayer


## A card on the board and the slot that holds it.
class SlotCard extends RefCounted:
	var w: CardWidget
	var holder: Control


## A big card shown front and centre over a dimmed board, with a caption pill above it.
class Stage extends RefCounted:
	var layer: Control
	var card: CardWidget
	var backdrop: TextureRect
	var pill: PanelContainer
	## Where the card rests (its top left), and the middle of the stage, in `layer` coordinates.
	var home: Vector2
	var centre: Vector2


func _init(fx: FxPlayer) -> void:
	_fx = fx


## Dark rounded pill style with a border, a soft shadow and the given horizontal / vertical padding.
func _pill_style(fill_alpha: float, border: Color, corner: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := UIStyle.flat(Color(PILL_FILL, fill_alpha), border, 2, corner)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = PILL_SHADOW
	sb.shadow_size = 6
	return sb


## Outlined display-font title label used inside the pills (click-through).
func _title_label(text: String, size: int, col: Color, outline: int) -> Label:
	var lbl := UIStyle.label(text, size, col, false, true)
	lbl.add_theme_font_override("font", UIStyle.font_display(700))
	lbl.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
	lbl.add_theme_constant_override("outline_size", outline)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


## Soft radial dark vignette behind the card.
func _make_backdrop(centre: Vector2, area: Rect2) -> TextureRect:
	var bd := RadialTexture.rect(RadialTexture.of([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.0)], [0.0, 1.0], 128))
	var bsz := Vector2(area.size.x * 1.1, area.size.y * 1.2)
	bd.size = bsz
	bd.position = centre - bsz / 2.0
	bd.modulate.a = 0.0
	bd.z_index = UiLayers.SPOTLIGHT_DIM   # above lifted board cards, status glows and floating effect text
	return bd


## The key of the board slot `at` ({p, zone, slot}).
static func slot_key(at: Dictionary) -> String:
	return FxPlayer.transient_key(int(at.get("p", 0)), String(at.get("zone", "")), int(at.get("slot", 0)))


## Scales a card built at the base "board" size to the size the field draws its cards now (`k` times the base:
## FxHost.field_scale) and returns that size. A smaller size is only taken a frame later (Godot refreshes a Control's
## minimum size deferred), so place the card by the returned size or by its pivot, which is the middle of it.
static func fit_field(g: CardWidget, k: float) -> Vector2:
	if absf(k - 1.0) < 0.001 or k <= 0.0:
		g.pivot_offset = g.size / 2.0
		return g.size
	var sz := (g.size * k).round()
	g.custom_minimum_size = sz
	g.size = sz
	g.set_deferred("size", sz)
	g.pivot_offset = sz / 2.0
	return sz


## Global point a card of player `p` leaves for event `e`: the board slot it names (`at`), else its pile or hand (`from`).
func _origin_of(e: Dictionary, p: int) -> Vector2:
	var at: Variant = e.get("at", {})
	if at is Dictionary:
		var r := _fx.slot_rect(at)
		if r.size != Vector2.ZERO:
			return r.get_center()
	return _anchor(p, String(e.get("from", "spent")))


## Where cards fly to and from for a pile of player `p` (a pile name or "hand").
func _anchor(p: int, pile: String) -> Vector2:
	return _fx.screen.hand_anchor(p) if pile == "hand" else _fx.screen.pile_anchor(p, pile)


## A FxSigil drawing at a global point, played over `life` s.
func _sigil(kind: String, col: Color, radius: float, global_centre: Vector2, life: float) -> void:
	var s := FxSigil.new()
	s.kind = kind
	s.col = col
	s.radius = radius
	s.position = _fx.fx_pos(global_centre)
	_fx.play_t(s, life)


## An expanding rune ring at a global point.
func _rune_ring(col: Color, radius: float, global_centre: Vector2, life: float, delay: float = 0.0) -> void:
	var ring := FxRuneRing.new()
	ring.col = col
	ring.radius = radius
	ring.position = _fx.fx_pos(global_centre)
	_fx.play_t(ring, life, null, false, delay)


## A FxBlast of `look` at a global point. A `tail` blast never holds the next view back. None under reduced motion.
func _blast(look: FxBlast.Look, global_c: Vector2, col: Color, radius: float, life: float, tail: bool = false) -> void:
	if UIStyle.reduce_motion:
		return
	var b := FxBlast.new()
	b.look = look
	b.col = col
	b.radius = radius
	b.position = _fx.fx_pos(global_c)
	_fx.play_t(b, life, null, tail)


## A mote of light that carries a consumed card on to its pile and sparks there (`from_g`, `to_g`: global points).
func _mote_to(from_g: Vector2, to_g: Vector2, col: Color, radius: float, secs: float, spark: Color, spark_radius: float = 30.0) -> void:
	var m := FxSigil.new()
	m.kind = "mote"
	m.col = col
	m.radius = radius
	m.position = _fx.fx_pos(from_g)
	_fx.add_node(m)
	var tw := _fx.new_tween()
	tw.tween_property(m, "position", _fx.fx_pos(to_g), UIStyle.dur(secs)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_fx.burst(FxBurst.Kind.SPARK, to_g, spark, 8, spark_radius, 0.3)
		_fx.free_node(m))


## Stages `card` in the middle of `area` (global) with `caption` in a pill bordered in `border` above it. Card, backdrop
## and pill start wherever the caller puts them; the last two are invisible.
func _stage(card: CardWidget, area: Rect2, caption: Control, border: Color) -> Stage:
	var s := Stage.new()
	s.layer = _fx.screen.top_layer()
	s.centre = s.layer.get_global_transform().affine_inverse() * area.get_center()
	s.home = s.centre - card.size / 2.0
	s.backdrop = _make_backdrop(s.centre, area)
	_fx.add_node(s.backdrop, s.layer)
	s.card = card
	card.z_index = UiLayers.SPOTLIGHT_CARD
	_fx.add_node(card, s.layer)
	s.pill = PanelContainer.new()
	s.pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.pill.add_theme_stylebox_override("panel", _pill_style(0.94, border, 16, 18, 3))
	s.pill.add_child(caption)
	_fx.add_node(s.pill, s.layer)
	s.pill.size = s.pill.get_combined_minimum_size()
	s.pill.pivot_offset = s.pill.size / 2.0
	s.pill.position = Vector2(s.centre.x - s.pill.size.x / 2.0, s.home.y - s.pill.size.y - 12.0)
	s.pill.modulate.a = 0.0
	s.pill.z_index = UiLayers.SPOTLIGHT_PILL
	return s


func _clear_stage(s: Stage) -> void:
	_fx.free_node(s.backdrop)
	_fx.free_node(s.card)
	_fx.free_node(s.pill)


## Reduced motion: the stage fades in, holds and fades out where it stands, then `done` runs.
func _calm_stage(s: Stage, fade_in: float, hold: float, fade_out: float, done: Callable) -> void:
	s.card.position = s.home
	s.card.modulate.a = 0.0
	var tw := _fx.new_tween()
	tw.set_parallel(true)
	for n in [s.card, s.backdrop, s.pill]:
		tw.tween_property(n, "modulate:a", 1.0, fade_in)
	tw.chain().tween_interval(hold)
	tw.chain()
	for n in [s.card, s.backdrop, s.pill]:
		tw.tween_property(n, "modulate:a", 0.0, fade_out)
	tw.chain().tween_callback(done)
