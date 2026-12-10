class_name GemPurchaseOverlay
extends Control
## The gem shop's success screen (owner, 10 Dec 2026, batch b, #35; design gems-successful.png, "Gilt Gem Shop · Success
## FX · A · Gem Burst", 1600 x 1000 stage scaled to fit): over the dimmed shop, a red-gold burst glow, two layers of
## gold light rays turning slowly (the fine ones the other way), the shock ring and the dashed outer ring, the three
## hero rubies in their core glow, rubies flying out of the centre and then floating, twinkling sparkles, "+5,000"
## in gilded Cinzel counting up, GEMS ADDED, and the balance line ("Balance", the gem, the total ticking from the
## total before to the total after), then the continue hint.
##
## Timeline (s), set to the "gem_purchase" cue the shop plays as this opens (a jingle rising over about 1.2 s that
## resolves on a fanfare chord): 0 the dim and the glow fade in, the ring bursts out from the centre (it then pulses
## every PULSE_S); 0.1 the hero rubies pop in (the centre one first); 0.15 the flying rubies burst out (BURST_S) and
## then float; COUNT_AT the amount starts counting (COUNT_S, ease out) and the balance with it, landing with the chord
## (about 1.2 s): the amount pops and the core glow and ring flare; 0.5 GEMS ADDED and the balance line rise in;
## HINT_AT the hint fades in and breathes. The rays turn all the while. Continuing plays "gem_pouch" (a coin bag).
## The purchase is already paid (GemShop.buy) when this opens: a click anywhere (after GUARD_S, so the click that
## bought does not also close it), Enter, Space, Esc or the gamepad's accept or cancel fades it out (FADE_OUT_S) and
## emits `finished`; it then frees itself. Reduce motion: everything shows at once, still, after a plain fade.

## The screen has faded out (it frees itself next).
signal finished

const STAGE := Vector2(1600, 1000)
const CENTRE := Vector2(800, 400)
## The dim over the shop: #070605b3 and a vignette (clear to 30 %, #070605f2 at the edge of a 55 % x 60 % ellipse at
## 50 % 43 %).
const DIM := Color("070605b3")
const DIM_EDGE := Color("070605f2")
## The vignette layer's alpha at the ellipse edge so that over DIM the two make DIM_EDGE: 1 - (1 - .949) / (1 - .702).
const VIG_A := 0.83
const BURST_RECT := Rect2(200, -80, 1200, 960)
const CORE_RECT := Rect2(630, 250, 340, 300)
## Rays: count, angular width (deg), reach (stage px), colour, alpha, a turn (s; the fine layer turns the other way).
const RAYS_WIDE := 36
const RAYS_FINE := 72
const RAY_WIDE_DEG := 1.4
const RAY_FINE_DEG := 0.45
const RAY_REACH := 1100.0
const RAY_COLOR := Color("f3dda4")
const RAY_TURN_S := 140.0
## The shock ring (radius 210, 2 px, #F3DDA499, a 20 px gold glow) and the dashed outer ring (radius 330).
const RING_R := 210.0
const RING_OUTER_R := 330.0
const PULSE_S := 2.4
## Hero rubies: [x, y, size, rotation deg] (design Hero Gem), back to front.
const HEROES := [[625, 325, 170, 8.0], [805, 325, 170, -8.0], [690, 255, 220, 0.0]]
## Flying rubies: [x, y, size, rotation deg, opacity] (design Flying Gem).
const FLYERS := [[298, 198, 64, 25, 0.9], [394, 514, 52, -20, 0.85], [220, 420, 40, 40, 0.6], [1195, 175, 70, -30, 0.9],
	[1292, 462, 56, 15, 0.85], [1138, 588, 44, -35, 0.7], [577, 77, 46, -15, 0.75], [1010, 70, 40, 30, 0.7],
	[125, 145, 30, -10, 0.45], [1463, 303, 34, 20, 0.5], [512, 682, 36, 10, 0.6], [1395, 645, 30, -25, 0.45]]
## Sparkles: [x, y, size] (design Sparkle).
const SPARKLES := [[609, 239, 22], [977, 217, 26], [1031, 461, 18], [550, 510, 20], [693, 163, 14], [923, 593, 14],
	[412, 352, 16], [1171, 321, 18], [294, 194, 12], [1294, 554, 12], [791, 141, 18]]
## The shop behind is softly blurred (design "Shop Backdrop": blur 3.5 px; stage px, scaled with the window).
const BLUR_SHADER := "res://assets/shaders/canvas_ui_backdrop_blur.gdshader"
const BLUR_PX := 5.0
## The amount (120 px Cinzel, 6 px tracking, #FFFBEA / #F3D28A 50 % / #B07A3A), GEMS ADDED, the balance line.
const AMOUNT_TOP := 596.0
const AMOUNT_PX := 120
const AMOUNT_GRAD := [Color("b07a3a"), Color("f3d28a"), Color("fffbea")]
const ADDED_PX := 22
const BALANCE_GAP := 14.0
const HINT_TOP := 926.0
const HINT_TEXT := "Click anywhere to continue"
## Motion (s).
const FADE_IN_S := 0.3
const FADE_OUT_S := 0.3
const BURST_S := 0.95
const COUNT_AT := 0.25
const COUNT_S := 0.95
const HINT_AT := 1.6
const GUARD_S := 0.35
const FLOAT_PX := 7.0

var gems := 0
var before := 0
var total := 0
## The count shown now (0 .. gems) and the balance shown now (before .. total).
var shown := 0
var shown_balance := 0
var stage: Control
var amount: PostGameText
var added: Label
var balance_label: Label
var balance_row: HBoxContainer
var hint: HBoxContainer
var fx: Fx
var blur: ColorRect
var dim: Control
var closing := false

var _life := 0.0
var _count_k := 0.0
var _gem: Texture2D


## Opens the success screen over `parent` (full window) for a purchase of `p_gems` that took the total from `p_before`
## to `p_total`, and returns it.
static func open(parent: Node, p_gems: int, p_before: int, p_total: int, _pack: Dictionary = {}) -> GemPurchaseOverlay:
	var o := GemPurchaseOverlay.new()
	o.gems = maxi(0, p_gems)
	o.before = maxi(0, p_before)
	o.total = maxi(o.before, p_total)
	parent.add_child(o)
	return o


func _init() -> void:
	name = "GemPurchaseOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.POST_GAME
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gem = load(PostGameScreen.GEM_ART) if ResourceLoader.exists(PostGameScreen.GEM_ART) else null
	blur = ColorRect.new()
	blur.name = "Blur"
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	bm.shader = load(BLUR_SHADER)
	blur.material = bm
	add_child(blur)
	dim = Control.new()
	dim.name = "Dim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.draw.connect(_draw_dim)
	add_child(dim)
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	fx = Fx.new(self)
	fx.name = "Fx"
	fx.size = STAGE
	stage.add_child(fx)
	amount = PostGameText.new("+0", Gilt.font("h", 600, 6.0), AMOUNT_PX)
	amount.name = "Amount"
	amount.grad = AMOUNT_GRAD
	amount.grad_mid = 0.5
	amount.shadows = [{"offset": Vector2(0, 6), "blur": 9.0, "color": Color(0, 0, 0, 1.0)},
		{"offset": Vector2.ZERO, "blur": 25.0, "color": Color("ff6a4a88")}]
	amount.trail = 6.0
	amount.refresh()
	amount.position = Vector2(0, AMOUNT_TOP)
	amount.size = Vector2(STAGE.x, amount.line_size().y)
	amount.pivot_offset = Vector2(STAGE.x / 2.0, amount.size.y * 0.55)
	stage.add_child(amount)
	added = Gilt._label("GEMS ADDED", ADDED_PX, Gilt.GOLD_L, Gilt.font("h", 600, 14.0))
	added.name = "Added"
	added.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	added.position = Vector2(-7.0, AMOUNT_TOP + amount.size.y - 6.0)
	added.size = Vector2(STAGE.x, 0)
	stage.add_child(added)
	balance_row = HBoxContainer.new()
	balance_row.name = "Balance"
	balance_row.alignment = BoxContainer.ALIGNMENT_CENTER
	balance_row.add_theme_constant_override("separation", 10)
	balance_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bl := Gilt._label("Balance", 16, Gilt.MUTED, Gilt.font("l", 600, 1.5))
	bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	balance_row.add_child(bl)
	var bg := TextureRect.new()
	bg.name = "Gem"
	bg.texture = load(PostGameScreen.GEM_SMALL_ART) if ResourceLoader.exists(PostGameScreen.GEM_SMALL_ART) else _gem
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bg.custom_minimum_size = Vector2(26, 26)
	bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_row.add_child(bg)
	balance_label = Gilt._label("", 20, Gilt.GOLD_L, Gilt.font("h", 600, 1.0))
	balance_label.name = "Count"
	balance_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	balance_row.add_child(balance_label)
	balance_row.position = Vector2(0, added.position.y + 30.0 + BALANCE_GAP)
	balance_row.size = Vector2(STAGE.x, 30)
	stage.add_child(balance_row)
	hint = HBoxContainer.new()
	hint.name = "Hint"
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.add_theme_constant_override("separation", 12)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_child(_diamond())
	var hl := Gilt._label(HINT_TEXT.to_upper(), 13, Gilt.PARCH, Gilt.font("l", 600, 5.0))
	hl.name = "Text"
	hint.add_child(hl)
	hint.add_child(_diamond())
	hint.position = Vector2(0, HINT_TOP)
	hint.size = Vector2(STAGE.x, 20)
	stage.add_child(hint)
	resized.connect(_fit)
	_fit()
	if UIStyle.reduce_motion:
		_set_count(1.0)
		fx.settle()
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_IN_S))
		hint.modulate.a = 0.8
	else:
		_set_count(0.0)
		_intro()
	grab_focus.call_deferred()


static func _diamond() -> Control:
	var d := Control.new()
	d.custom_minimum_size = Vector2(7, 7)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.draw.connect(func(): GiltDraw.diamond(d, Vector2(3.5, 3.5), 7.0))
	return d


func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()
	if blur != null and blur.material != null:
		(blur.material as ShaderMaterial).set_shader_parameter("radius", BLUR_PX * k)
	if dim != null:
		dim.queue_redraw()


## The dim over the whole window: the flat wash and the vignette over the stage's frame.
func _draw_dim() -> void:
	var full := Rect2(Vector2.ZERO, size)
	dim.draw_rect(full, DIM)
	var k := stage.scale.x if stage != null else 1.0
	var frame := Rect2(stage.position if stage != null else Vector2.ZERO, STAGE * k)
	var c := frame.position + frame.size * Vector2(0.5, 0.43)
	var r := frame.size * Vector2(0.55, 0.6)
	var n := 48
	var inner := 0.3
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var d0 := Vector2(cos(a0) * r.x, sin(a0) * r.y)
		var d1 := Vector2(cos(a1) * r.x, sin(a1) * r.y)
		var big := maxf(size.x, size.y) * 2.0 / maxf(1.0, minf(r.x, r.y))
		var e := Color(DIM_EDGE, VIG_A)
		var clear := Color(DIM_EDGE, 0.0)
		dim.draw_polygon(PackedVector2Array([c + d0 * inner, c + d1 * inner, c + d1, c + d0]), PackedColorArray([clear, clear, e, e]))
		dim.draw_polygon(PackedVector2Array([c + d0, c + d1, c + d1 * big, c + d0 * big]), PackedColorArray([e, e, e, e]))


func _intro() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_IN_S)).set_trans(Tween.TRANS_SINE)
	var ct := create_tween()
	ct.tween_interval(UIStyle.dur(COUNT_AT))
	ct.tween_method(_set_count, 0.0, 1.0, UIStyle.dur(COUNT_S)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ct.tween_callback(_landed)
	for p in [[added, 0.5, Vector2(0, 10)], [balance_row, 0.6, Vector2(0, 10)]]:
		var c := p[0] as Control
		var to := c.position
		c.position = to + (p[2] as Vector2)
		c.modulate.a = 0.0
		var t := create_tween().set_parallel(true)
		t.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.45)).set_delay(UIStyle.dur(float(p[1])))
		t.tween_property(c, "position", to, UIStyle.dur(0.55)).set_delay(UIStyle.dur(float(p[1]))) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	amount.modulate.a = 0.0
	amount.scale = Vector2(0.82, 0.82)
	var a := create_tween().set_parallel(true)
	a.tween_property(amount, "modulate:a", 1.0, UIStyle.dur(0.35)).set_delay(UIStyle.dur(0.25))
	a.tween_property(amount, "scale", Vector2.ONE, UIStyle.dur(0.6)).set_delay(UIStyle.dur(0.25)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hint.modulate.a = 0.0
	create_tween().tween_property(hint, "modulate:a", 0.8, UIStyle.dur(0.6)).set_delay(UIStyle.dur(HINT_AT))


## The amount and the balance at count progress `k` (0..1).
func _set_count(k: float) -> void:
	_count_k = k
	shown = roundi(gems * k)
	shown_balance = before + roundi((total - before) * k)
	amount.text = "+" + GemBank.text(shown)
	balance_label.text = GemBank.text(shown_balance)


## The count has landed: the amount pops and the gem in the balance line kicks.
func _landed() -> void:
	if UIStyle.reduce_motion or closing:
		return
	var t := create_tween()
	t.tween_property(amount, "scale", Vector2(1.06, 1.06), UIStyle.dur(0.09)).set_trans(Tween.TRANS_SINE)
	t.tween_property(amount, "scale", Vector2.ONE, UIStyle.dur(0.28)).set_trans(Tween.TRANS_SINE)
	fx.kick = 1.0


func _process(delta: float) -> void:
	_life += delta
	if hint != null and _life > HINT_AT + 0.6 and not closing and not UIStyle.reduce_motion:
		hint.modulate.a = 0.62 + 0.18 * sin((_life - HINT_AT) * TAU / 2.6)


## True once a click may close it (the click that bought it never does).
func can_close() -> bool:
	return _life >= GUARD_S and not closing


## Fades out, emits `finished` and frees itself. Safe to call more than once.
func close() -> void:
	if closing:
		return
	closing = true
	Sfx.play("gem_pouch")   # the gems go into the bag
	_set_count(1.0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(FADE_OUT_S)).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		finished.emit()
		queue_free())


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and not mb.pressed and can_close():
		accept_event()
		close()
	elif mb != null:
		accept_event()


func _input(e: InputEvent) -> void:
	if closing or not is_visible_in_tree():
		return
	var ke := e as InputEventKey
	var key_close := ke != null and ke.pressed and not ke.echo and ke.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var pad_close := e is InputEventJoypadButton and (e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel"))
	if key_close or pad_close:
		get_viewport().set_input_as_handled()
		if can_close():
			close()


## A four-point star sparkle (design Sparkle: #FFF1C8 with a 4 px #F0C06A glow) centred at `c`, `px` across, at `alpha`.
static func sparkle(ci: CanvasItem, c: Vector2, px: float, alpha: float) -> void:
	if px < 1.0 or alpha <= 0.0:
		return
	var h := px / 2.0
	var w := px * 0.094
	var glow := Color(0.941, 0.753, 0.416, 0.35 * alpha)
	for g in [2.2, 1.6]:
		var gh := h * float(g) * 0.6
		ci.draw_circle(c, gh * 0.5, Color(glow, glow.a * 0.5), true, -1.0, true)
	var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(w, -w), c + Vector2(h, 0), c + Vector2(w, w),
		c + Vector2(0, h), c + Vector2(-w, w), c + Vector2(-h, 0), c + Vector2(-w, -w)])
	ci.draw_colored_polygon(pts, Color(1.0, 0.945, 0.784, alpha))


## The animated layer: glow, rays, rings, rubies and sparkles, drawn every frame from the overlay's clock.
class Fx extends Control:
	var o: GemPurchaseOverlay
	## The landing's kick 0..1 (decays): the core glow and the ring flare.
	var kick := 0.0
	var _t := 0.0
	var _settled := false
	var _burst_tex: GradientTexture2D
	var _core_tex: GradientTexture2D

	func _init(p_o: GemPurchaseOverlay) -> void:
		o = p_o
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_burst_tex = PostGameScreen.Grade.radial_texture([Color("ff6a4a66"), Color("f0c06a26"), Color("f0c06a00")], [0.0, 0.35, 1.0])
		_core_tex = PostGameScreen.Grade.radial_texture([Color("ff8a6a88"), Color("ff6a4a00")], [0.0, 1.0])

	## Shows the end state at once and holds still (Reduce motion).
	func settle() -> void:
		_settled = true
		_t = 10.0
		set_process(false)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		kick = maxf(0.0, kick - delta / 0.6)
		queue_redraw()

	## 0..1 progress of a phase starting at `at` and lasting `dur` seconds.
	func _ph(at: float, dur: float) -> float:
		return clampf((_t - UIStyle.dur(at)) / maxf(0.001, UIStyle.dur(dur)), 0.0, 1.0)

	static func _out(k: float) -> float:
		return 1.0 - pow(1.0 - k, 3.0)

	static func _back(k: float) -> float:
		var c1 := 1.70158
		var c3 := c1 + 1.0
		return 1.0 + c3 * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)

	func _draw() -> void:
		var still := _settled or UIStyle.reduce_motion
		var appear := 1.0 if still else _out(_ph(0.0, 0.6))
		# The burst glow swells in.
		var bs := 0.7 + 0.3 * appear
		var br := Rect2(BURST_RECT.get_center() - BURST_RECT.size * bs / 2.0, BURST_RECT.size * bs)
		draw_texture_rect(_burst_tex, br, false, Color(1, 1, 1, appear))
		# The rays: the wide ones, soft, one way; the fine ones the other way.
		var turn := 0.0 if still else _t * TAU / RAY_TURN_S
		_rays(RAYS_WIDE, deg_to_rad(RAY_WIDE_DEG), turn, 0.16 * appear)
		_rays(RAYS_FINE, deg_to_rad(RAY_FINE_DEG), -turn * 0.6 + 0.04, 0.2 * appear)
		# The shock ring bursts out, then breathes; the dashed outer ring follows and turns.
		var rk := 1.0 if still else _back(_ph(0.0, 0.7))
		var pulse := 0.0 if still else 0.5 + 0.5 * sin(_t * TAU / PULSE_S)
		var rr := RING_R * (0.35 + 0.65 * rk) * (1.0 + 0.012 * pulse + 0.03 * kick)
		var ra := clampf(rk, 0.0, 1.0)
		for i in 5:
			draw_arc(CENTRE, rr, 0.0, TAU, 128, Color(0.941, 0.753, 0.416, 0.07 * ra * (1.0 + kick)), 2.0 + 4.0 * i, true)
		draw_arc(CENTRE, rr, 0.0, TAU, 128, Color(0.953, 0.867, 0.643, (0.55 + 0.15 * pulse) * ra), 2.0, true)
		var ok := 1.0 if still else _out(_ph(0.15, 0.9))
		var orr := RING_OUTER_R * (0.6 + 0.4 * ok)
		_dashed_ring(orr, Color(0.953, 0.867, 0.643, 0.2 * ok), turn * 0.5)
		# The core glow behind the hero rubies.
		var core := CORE_RECT.grow(18.0 * kick)
		draw_texture_rect(_core_tex, core, false, Color(1, 1, 1, appear * (0.85 + 0.15 * pulse + 0.3 * kick)))
		# The flying rubies: out of the centre, then floating.
		var tex := o._gem
		for i in FLYERS.size():
			var f: Array = FLYERS[i]
			var sz := float(f[2])
			var end := Vector2(float(f[0]), float(f[1])) + Vector2(sz, sz) / 2.0
			var k := 1.0 if still else _out(_ph(0.15 + 0.02 * i, BURST_S))
			var p := CENTRE.lerp(end, k)
			var rot := deg_to_rad(float(f[3]))
			if not still:
				rot += (1.0 - k) * TAU * (0.6 if i % 2 == 0 else -0.6)
				var ph := float(i) * 0.83
				p += Vector2(sin(_t * 0.9 + ph) * 3.0, sin(_t * TAU / (3.0 + 0.3 * (i % 4)) + ph) * FLOAT_PX) * k
				rot += sin(_t * 0.7 + ph) * 0.12 * k
			var s := sz * (0.4 + 0.6 * k)
			_gem_at(tex, p, s, rot, float(f[4]) * clampf(k * 3.0, 0.0, 1.0))
		# The hero rubies pop in, the centre one first, then bob together.
		var order := [2, 0, 1]
		for j in order:
			var h: Array = HEROES[j]
			var hs := float(h[2])
			var hc := Vector2(float(h[0]), float(h[1])) + Vector2(hs, hs) / 2.0
			var at := 0.1 + 0.08 * order.find(j)
			var hk := 1.0 if still else _back(_ph(at, 0.55))
			var bob := 0.0 if still else sin(_t * TAU / 3.4 + float(j)) * 4.0
			_gem_at(tex, hc + Vector2(0, bob), hs * clampf(hk, 0.0, 1.3) * (1.0 + 0.04 * kick), deg_to_rad(float(h[3])),
				clampf(hk * 2.0, 0.0, 1.0))
		# The sparkles twinkle.
		for i in SPARKLES.size():
			var sp: Array = SPARKLES[i]
			var sk := 1.0 if still else _out(_ph(0.3 + 0.05 * i, 0.4))
			var tw := 1.0 if still else 0.5 + 0.5 * sin(_t * TAU / (1.6 + 0.2 * (i % 5)) + float(i) * 1.7)
			var c := Vector2(float(sp[0]), float(sp[1])) + Vector2(float(sp[2]), float(sp[2])) / 2.0
			GemPurchaseOverlay.sparkle(self, c, float(sp[2]) * (0.75 + 0.35 * tw) * sk, sk * (0.45 + 0.55 * tw))

	func _gem_at(tex: Texture2D, c: Vector2, px: float, rot: float, alpha: float) -> void:
		if tex == null or px <= 0.5 or alpha <= 0.0:
			return
		draw_set_transform(c, rot, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-Vector2(px, px) / 2.0, Vector2(px, px)), false, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO)

	func _rays(n: int, w: float, turn: float, alpha: float) -> void:
		if alpha <= 0.0:
			return
		var inner := 60.0
		for i in n:
			var a := turn + TAU * float(i) / float(n)
			var d0 := Vector2(cos(a - w / 2.0), sin(a - w / 2.0))
			var d1 := Vector2(cos(a + w / 2.0), sin(a + w / 2.0))
			var dm := Vector2(cos(a), sin(a))
			draw_polygon(PackedVector2Array([CENTRE + dm * inner, CENTRE + d0 * RAY_REACH, CENTRE + d1 * RAY_REACH]),
				PackedColorArray([Color(RAY_COLOR, alpha), Color(RAY_COLOR, 0.0), Color(RAY_COLOR, 0.0)]))

	func _dashed_ring(r: float, col: Color, turn: float) -> void:
		if col.a <= 0.0:
			return
		var dashes := 160
		for i in dashes:
			var a0 := turn + TAU * float(i) / float(dashes)
			draw_arc(CENTRE, r, a0, a0 + TAU / float(dashes) * 0.55, 3, col, 1.0, true)
