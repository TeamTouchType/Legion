class_name CampaignIntroScreen
extends Control
## The boss / elite intro (owner, 10 Dec 2026 b, #7): between the map and an elite or boss fight, the opponent's cutout
## rises out of the dark with a glow, says its line in a speech bubble at the bottom of the screen (typed in, a soft tick
## per letter or two), then waits for the player (owner, 14 Dec 2026, #9: "should make you click to progress not auto
## progress to the duel"): once the line is complete the small Skip button in the bottom right gives way to the Fight
## button, and a click anywhere, Enter or Space (or Fight) sends `finished` (Main fades to the battle). Skip (and Esc,
## at any time) goes to the battle at once; a click, Enter or Space while the line is typing shows it whole. What it
## shows comes from CampaignIntro.for_room.
##
## Every animation is a function of the screen's own clock `t`, advanced by `advance(dt)` (from _process, or by a test
## or a screenshot driver with processing off), so the whole timeline is deterministic. Under reduce motion the cutout
## and the bubble fade in quickly with no movement, the line shows whole, and the Fight button comes after the line's
## typing time (the reading time the typewriter would have given; a click brings it at once).

## The intro is over: the battle comes next (`skipped`: the Skip button or Esc; else the player went on from the
## complete line).
signal finished(skipped: bool)

const STAGE := Vector2(1600, 1000)
## The timeline (seconds on the screen's clock): the cutout enters at ENTER_AT over ENTER_DUR, the bubble at BUBBLE_AT
## over BUBBLE_DUR, the line types from TYPE_AT at CPS characters a second; once it is complete the screen waits.
const ENTER_AT := 0.25
const ENTER_DUR := 0.85
const BUBBLE_AT := 1.0
const BUBBLE_DUR := 0.28
const TYPE_AT := 1.3
const CPS := 38.0
## A click, Enter or Space this soon after the line completed does not go on yet (a double click that completed the line,
## or one the player meant for the typing, never skips the line unread). The Fight button fades in over FIGHT_FADE.
const GO_GUARD := 0.3
const FIGHT_FADE := 0.25
## Reduce motion: the cutout and the bubble fade in over this, the line shows at REDUCED_TYPE_AT.
const REDUCED_FADE := 0.15
const REDUCED_TYPE_AT := 0.3
## The tick sound: one every TICK_EVERY letters (spaces skipped), this soft.
const TICK_EVERY := 2
const TICK_DB := -12.0
## The cutout: its height on the stage, where its feet stand (it bleeds under the bubble), how far it rises from and
## how large it starts.
const CUTOUT_H := 820.0
const CUTOUT_FOOT := Vector2(800, 1060)
const ENTER_RISE := 140.0
const ENTER_SCALE := 1.14
## The speech bubble (stage rect), its tail's tip and the line's size.
const BUBBLE := Rect2(310, 772, 980, 168)
const TAIL_X := 760.0
const LINE_PX := 27
## The Skip and Fight buttons' corner margin.
const SKIP_MARGIN := 40.0
## The Fight button's least width.
const FIGHT_W := 200.0
## The colour of each kind: the aura, the rim glow, the badge.
const KIND_COL := {"elite": Color("e0605a"), "boss": Color("f0703a")}
const KIND_ICON := {"elite": "skull", "boss": "skull-crossbones"}

## What the intro shows (CampaignIntro.for_room): kind, name, texture, line.
var info: Dictionary = {}
## The screen's clock (seconds since it opened).
var t := 0.0
## When the line is complete on the clock (-1 until known), and whether `finished` was sent.
var text_done_at := -1.0
var done := false
var stage: Control
var aura: Aura
var embers: Embers
var vignette: Vignette
var cutout: TextureRect
var halo: Halo
var bubble: Bubble
var line: Label
var skip: GiltButton
## The screen's main button once the line is complete (Enter presses it): to the battle.
var fight: GiltButton
var _ticks := 0
var _entered := false
var _bubbled := false
var _reduced := false


## An intro screen for `p_info` (CampaignIntro.for_room).
func _init(p_info: Dictionary = {}) -> void:
	info = p_info
	name = "CampaignIntro"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_reduced = UIStyle.reduce_motion


func _ready() -> void:
	var kind := String(info.get("kind", "elite"))
	var col: Color = KIND_COL.get(kind, KIND_COL["elite"])
	var bg := ColorRect.new()
	bg.name = "Dark"
	bg.color = Color("0b0908")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	aura = Aura.new(col)
	aura.name = "Aura"
	aura.size = STAGE
	stage.add_child(aura)
	embers = Embers.new(col, hash(String(info.get("cutout", ""))))
	embers.name = "Embers"
	embers.size = STAGE
	embers.visible = not _reduced
	stage.add_child(embers)
	var tex: Texture2D = load(String(info.get("texture", ""))) if ResourceLoader.exists(String(info.get("texture", ""))) else null
	var csz := Vector2(CUTOUT_H * 0.7, CUTOUT_H)
	if tex != null:
		csz = Vector2(CUTOUT_H * float(tex.get_width()) / float(tex.get_height()), CUTOUT_H)
	# The rim glow: the cutout's silhouette in the kind's colour, spread round it (Halo), behind it.
	halo = Halo.new(tex, col)
	halo.name = "Rim"
	halo.size = csz
	halo.pivot_offset = Vector2(csz.x / 2.0, csz.y)
	halo.position = CUTOUT_FOOT - halo.pivot_offset
	halo.modulate.a = 0.0
	stage.add_child(halo)
	cutout = _figure(tex, csz, "Cutout")
	cutout.modulate.a = 0.0
	stage.add_child(cutout)
	vignette = Vignette.new()
	vignette.name = "Vignette"
	vignette.size = STAGE
	stage.add_child(vignette)
	bubble = Bubble.new(String(info.get("name", "")), String(KIND_ICON.get(kind, "skull")), col)
	bubble.name = "Bubble"
	bubble.position = BUBBLE.position
	bubble.size = BUBBLE.size
	bubble.tail_x = TAIL_X - BUBBLE.position.x
	bubble.pivot_offset = Vector2(bubble.tail_x, 0)
	bubble.modulate.a = 0.0
	stage.add_child(bubble)
	line = Gilt.body(String(info.get("line", "")), LINE_PX, Gilt.IVORY, true)
	line.name = "Line"
	line.add_theme_font_override("font", Gilt.font("bi", 400))
	line.add_theme_constant_override("line_spacing", 2)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	line.visible_characters = 0
	line.position = Vector2(56, 34)
	line.size = Vector2(BUBBLE.size.x - 112, BUBBLE.size.y - 52)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(line)
	skip = GiltButton.new("Skip", "secondary", "skip-forward")
	skip.name = "Skip"
	skip.font_size = 12
	skip.height = 38.0
	skip.pad_x = 18.0
	skip.set_meta(Sfx.BUTTON_META, "click_secondary")
	skip.pressed.connect(skip_now)
	stage.add_child(skip)
	fight = GiltButton.new("Fight", "primary", "swords")
	fight.name = "Fight"
	fight.min_width = FIGHT_W
	fight.set_meta(Sfx.FAMILY_META, "primary")
	fight.pressed.connect(go_on)
	fight.visible = false
	stage.add_child(fight)
	# The screen's main button for Enter (owner, 14 Dec 2026, #21: EnterKey); its own Enter handling comes first anyway.
	EnterKey.scope(self)
	EnterKey.flag(fight)
	resized.connect(_fit)
	_fit()
	advance(0.0)
	grab_focus.call_deferred()


## A figure (the cutout or its rim) standing with its feet at CUTOUT_FOOT, its pivot at its feet.
func _figure(tex: Texture2D, sz: Vector2, nm: String) -> TextureRect:
	var r := TextureRect.new()
	r.name = nm
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = sz
	r.pivot_offset = Vector2(sz.x / 2.0, sz.y)
	r.position = CUTOUT_FOOT - r.pivot_offset
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The stage fills the window's width or height, centred across it and standing on its foot (the figure rises from the
## window's bottom edge). The embers, the vignette and the buttons take the whole window (owner, 18 Dec 2026, #17: on the
## stage alone they left a lighter border each side of a wide one).
func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = Vector2(floorf((size.x - STAGE.x * k) / 2.0), floorf(size.y - STAGE.y * k))
	# The window in stage px.
	var win := Rect2(-stage.position / k, (size / k).max(STAGE))
	for c in [embers, vignette]:
		(c as Control).position = win.position
		(c as Control).size = win.size
	for b in [skip, fight]:
		if b != null:
			var ss := (b as Control).get_combined_minimum_size()
			b.size = ss
			b.position = win.end - ss - Vector2(SKIP_MARGIN, SKIP_MARGIN)


func _process(delta: float) -> void:
	advance(delta)


# ---------------------------------------------------------------- the timeline (pure)

## The characters of a `n`-letter line shown at time `at` (typing from `type_at`; all at once under reduce motion).
static func chars_at(at: float, n: int, type_at: float = TYPE_AT, reduced: bool = false) -> int:
	if at < type_at:
		return 0
	if reduced:
		return n
	return mini(n, int(floor((at - type_at) * CPS)))


## When an `n`-letter line is complete (typing from `type_at`).
static func typed_at(n: int, type_at: float = TYPE_AT) -> float:
	return type_at + float(n) / CPS


## When an `n`-letter line is complete and the screen starts to wait: under reduce motion the line shows whole at once
## but the wait (the Fight button) comes after the time the line would have taken to type.
static func wait_at(n: int, reduced: bool = false) -> float:
	if reduced:
		return REDUCED_TYPE_AT + float(n) / CPS
	return typed_at(n)


## Ease out (cubic) of `k` in 0..1.
static func _out(k: float) -> float:
	var c := clampf(k, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


## Moves the screen's clock on by `dt` seconds and shows that moment (sounds play as their moment passes). It never
## ends the screen: the player does (go_on, skip_now).
func advance(dt: float) -> void:
	if done:
		return
	t += maxf(0.0, dt)
	var n := line.get_total_character_count() if line != null else 0
	var type_at := REDUCED_TYPE_AT if _reduced else TYPE_AT
	# The figure.
	var ke := (t - ENTER_AT) / (REDUCED_FADE if _reduced else ENTER_DUR)
	if t >= ENTER_AT and not _entered:
		_entered = true
		Sfx.play("card_slam")
		if String(info.get("kind", "")) == "boss":
			Sfx.play("boom", -8.0)
	if cutout != null:
		var e := _out(ke)
		cutout.modulate.a = clampf(ke * 2.2, 0.0, 1.0) if not _reduced else clampf(ke, 0.0, 1.0)
		var breathe := 0.0 if _reduced else sin(maxf(0.0, t - ENTER_AT - ENTER_DUR) * 1.6) * 0.006
		var sc := (1.0 if _reduced else lerpf(ENTER_SCALE, 1.0, _out(ke * 0.9 + 0.1 * e))) + breathe
		cutout.scale = Vector2(sc, sc)
		cutout.position = CUTOUT_FOOT - cutout.pivot_offset + Vector2(0, 0.0 if _reduced else ENTER_RISE * (1.0 - e))
		halo.scale = cutout.scale
		halo.position = cutout.position
		# The rim flares as the figure lands, then breathes faintly.
		var flare := clampf(ke, 0.0, 1.0)
		var glow := 0.0
		if ke > 0.0:
			glow = 0.55 * (1.0 - _out(maxf(0.0, ke - 0.6) * 1.2)) + 0.22
			if not _reduced:
				glow += 0.05 * sin(t * 2.3)
		halo.modulate.a = clampf(glow * flare * 1.6, 0.0, 1.0)
		aura.power = clampf(ke, 0.0, 1.0) * (1.0 + (0.0 if _reduced else 0.06 * sin(t * 1.7)))
	if embers != null:
		embers.t = t
		embers.queue_redraw()
	# The bubble.
	var bubble_at := ENTER_AT + REDUCED_FADE if _reduced else BUBBLE_AT
	var kb := (t - bubble_at) / (REDUCED_FADE if _reduced else BUBBLE_DUR)
	if t >= bubble_at and not _bubbled:
		_bubbled = true
		Sfx.play("panel_open")
	if bubble != null:
		bubble.modulate.a = clampf(kb, 0.0, 1.0)
		var bs := 1.0 if _reduced else lerpf(0.94, 1.0, _out(kb))
		bubble.scale = Vector2(bs, bs)
		bubble.position = BUBBLE.position + Vector2(0, 0.0 if _reduced else 14.0 * (1.0 - _out(kb)))
	# The line.
	var shown := chars_at(t, n, type_at, _reduced)
	if text_done_at >= 0.0:
		shown = n
	if line != null:
		if shown > line.visible_characters and not _reduced:
			_tick_to(shown)
		line.visible_characters = shown
	if text_done_at < 0.0 and shown >= n and t >= type_at:
		text_done_at = minf(t, typed_at(n, type_at)) if not _reduced else wait_at(n, true)   # when its last letter showed
	# The wait: Skip gives way to Fight (faded in).
	var waiting := text_done_at >= 0.0 and t >= text_done_at
	if fight != null:
		fight.visible = waiting
		fight.modulate.a = 1.0 if _reduced or not waiting else clampf((t - text_done_at) / FIGHT_FADE, 0.0, 1.0)
		skip.visible = not waiting


## The tick of the letters typed up to `shown` (one every TICK_EVERY letters, spaces not counted).
func _tick_to(shown: int) -> void:
	var text := line.text
	for i in range(line.visible_characters, mini(shown, text.length())):
		if text[i] == " ":
			continue
		_ticks += 1
		if _ticks % TICK_EVERY == 1:
			Sfx.play("slider_tick", TICK_DB, 0.12)


## Shows the whole line now (a click, Enter or Space while it types); the wait starts from here.
func complete_line() -> void:
	if done or line == null:
		return
	if text_done_at >= 0.0:
		if t < text_done_at:
			text_done_at = t   # reduce motion: its reading time cut short, the Fight button now
			advance(0.0)
		return
	if t < TYPE_AT and not _reduced:
		# Before the bubble is up: bring the figure and the bubble to rest first.
		t = TYPE_AT
	text_done_at = t
	advance(0.0)


## Skip (the button, Esc): straight to the battle.
func skip_now() -> void:
	_finish(true)


## A click, Enter or Space (or Fight): completes the line while it types; once the screen waits (and GO_GUARD after the
## line completed), on to the battle.
func accept() -> void:
	if done:
		return
	if phase() != "waiting":
		complete_line()
	elif t >= text_done_at + GO_GUARD:
		go_on()


## On to the battle from the complete line (Fight; a click, Enter or Space while the screen waits).
func go_on() -> void:
	if phase() == "waiting":
		_finish(false)


func _finish(skipped: bool) -> void:
	if done:
		return
	done = true
	set_process(false)
	finished.emit(skipped)


## The phase the screen is in: "enter", "bubble", "typing", "waiting" (the line complete, for the player) or "done".
func phase() -> String:
	if done:
		return "done"
	if text_done_at >= 0.0:
		return "waiting" if t >= text_done_at else "typing"
	if t >= (REDUCED_TYPE_AT if _reduced else TYPE_AT):
		return "typing"
	if t >= (ENTER_AT + REDUCED_FADE if _reduced else BUBBLE_AT):
		return "bubble"
	return "enter"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if done or not event.is_pressed():
		return
	if event.is_action_pressed("ui_cancel"):
		skip_now()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		accept()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- the parts

## The glow behind the figure: a wide radial bloom in the kind's colour rising from the floor, and a pool of light at
## its feet. `power` 0..1 (the figure's entrance).
class Aura extends Control:
	var col: Color
	var power := 0.0:
		set(v):
			power = v
			queue_redraw()
	var _bloom: GradientTexture2D

	func _init(c: Color) -> void:
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bloom = GradientTexture2D.new()
		_bloom.fill = GradientTexture2D.FILL_RADIAL
		_bloom.fill_from = Vector2(0.5, 0.5)
		_bloom.fill_to = Vector2(0.5, 0.0)
		_bloom.width = 256
		_bloom.height = 256
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_bloom.gradient = g

	func _draw() -> void:
		if power <= 0.0:
			return
		var c := Color(col.r, col.g, col.b, 0.34 * power)
		draw_texture_rect(_bloom, Rect2(800 - 620, 120, 1240, 1000), false, c)
		draw_texture_rect(_bloom, Rect2(800 - 330, 300, 660, 640), false, Color(col.r, col.g, col.b, 0.3 * power))
		# The floor: a flat pool of warm light under the feet.
		draw_texture_rect(_bloom, Rect2(800 - 420, 860, 840, 220), false, Color(1.0, 0.78, 0.5, 0.16 * power))


## The figure's glow: its silhouette (the texture's alpha) filled with the kind's colour, drawn in rings of offsets
## round it, fainter outward, added over the dark: a soft halo that hugs the outline.
class Halo extends Control:
	const RINGS := [[5.0, 0.32], [11.0, 0.2], [19.0, 0.11], [30.0, 0.06]]
	const STEPS := 12
	const SHADER := "shader_type canvas_item;\nrender_mode blend_add;\nuniform vec4 glow : source_color;\n" \
		+ "void fragment() { COLOR = vec4(glow.rgb, COLOR.a * glow.a); }"
	var tex: Texture2D

	func _init(t: Texture2D, c: Color) -> void:
		tex = t
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("glow", Color(c.r, c.g, c.b, 1.0))
		material = m

	func _draw() -> void:
		if tex == null:
			return
		for ring in RINGS:
			for i in STEPS:
				var a := TAU * float(i) / float(STEPS)
				var off := Vector2(cos(a), sin(a)) * float(ring[0])
				draw_texture_rect(tex, Rect2(off, size), false, Color(1, 1, 1, float(ring[1]) / 3.0))


## Embers drifting up through the dark (drawn from the clock `t`; a fixed set per cutout).
class Embers extends Control:
	const N := 46
	var col: Color
	var t := 0.0
	var _p: Array = []

	func _init(c: Color, seed: int) -> void:
		col = c.lerp(Color("ffc27a"), 0.5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for i in N:
			_p.append([rng.randf_range(160, 1440), rng.randf_range(28, 70), rng.randf_range(0, 1100), rng.randf_range(1.0, 2.6),
				rng.randf_range(0, TAU), rng.randf_range(10, 34)])

	func _draw() -> void:
		var fade := clampf((t - 0.2) / 1.2, 0.0, 1.0)
		if fade <= 0.0:
			return
		for p in _p:
			# From just under the window's foot, spread over its width.
			var foot := size.y + 40.0
			var y := foot - fmod(float(p[2]) + t * float(p[1]), 1120.0)
			var x := float(p[0]) * size.x / CampaignIntroScreen.STAGE.x + sin(t * 0.7 + float(p[4])) * float(p[5])
			var life := clampf((foot - y) / 900.0, 0.0, 1.0)
			var a := (1.0 - life) * (0.55 + 0.45 * sin(t * 5.0 + float(p[4]))) * fade
			draw_circle(Vector2(x, y), float(p[3]) * 2.6, Color(col.r, col.g, col.b, 0.08 * a))
			draw_circle(Vector2(x, y), float(p[3]), Color(col.r, col.g, col.b, 0.75 * a))


## The dark vignette over the scene (the bubble and Skip stay above it).
class Vignette extends Control:
	var _tex: GradientTexture2D
	var _floor: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex = GradientTexture2D.new()
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.45)
		_tex.fill_to = Vector2(0.5, -0.25)
		_tex.width = 256
		_tex.height = 256
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.25), Color(0, 0, 0, 0.96)])
		_tex.gradient = g
		_floor = GradientTexture2D.new()
		_floor.fill_from = Vector2(0, 0)
		_floor.fill_to = Vector2(0, 1)
		_floor.width = 4
		_floor.height = 256
		var g2 := Gradient.new()
		g2.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g2.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.2), Color(0, 0, 0, 0.75)])
		_floor.gradient = g2

	func _draw() -> void:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
		# The floor fades to black under the bubble.
		draw_texture_rect(_floor, Rect2(0, size.y - 280.0, size.x, 280.0), false)


## The speech bubble: the Gilt modal surface with its gold line, a tail up to the speaker, and the speaker's name plate
## (the kind's badge and the enemy's name) on its top edge.
class Bubble extends Control:
	var who := ""
	var icon := ""
	var col: Color
	var tail_x := 400.0
	var _plate: HBoxContainer

	func _init(p_who: String, p_icon: String, c: Color) -> void:
		who = p_who
		icon = p_icon
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		if who == "":
			return
		_plate = HBoxContainer.new()
		_plate.name = "NamePlate"
		_plate.add_theme_constant_override("separation", 10)
		_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Gilt.icon_rect(icon, 18.0, col)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_plate.add_child(ic)
		var l := Gilt.heading(who.to_upper(), 17, Gilt.GOLD_L, 3.0)
		l.name = "Name"
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_plate.add_child(l)
		add_child(_plate)
		_plate.size = _plate.get_combined_minimum_size()
		_plate.position = Vector2(48, -_plate.size.y / 2.0 - 1.0)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 22, 8, 6)
		# The tail: a notch up toward the speaker, the same surface and line.
		var tip := Vector2(tail_x, -26)
		var a := Vector2(tail_x - 22, 1)
		var b := Vector2(tail_x + 22, 1)
		draw_colored_polygon(PackedVector2Array([a, tip, b]), Gilt.MODAL_FILL)
		GiltDraw.panel(self, r, Gilt.MODAL_FILL, 0.12, Color(Gilt.GOLD, 0.7), 6)
		draw_colored_polygon(PackedVector2Array([a + Vector2(1.5, 1.5), tip + Vector2(0, 2.5), b + Vector2(-1.5, 1.5)]), Gilt.MODAL_FILL)
		draw_polyline(PackedVector2Array([a, tip, b]), Color(Gilt.GOLD, 0.7), 1.0, true)
		GiltDraw.ornaments(self, r, 10.0, false, true)
		if _plate != null:
			# The plate's backing: a dark tab with the kind's colour along its foot.
			var pr := Rect2(_plate.position - Vector2(18, 7), _plate.size + Vector2(36, 14))
			GiltDraw.box(self, pr, Color("0d0b0a"), Color(Gilt.GOLD, 0.75), 4.0)
			draw_line(Vector2(pr.position.x + 10, pr.end.y - 1.5), Vector2(pr.end.x - 10, pr.end.y - 1.5), Color(col, 0.8), 2.0)
