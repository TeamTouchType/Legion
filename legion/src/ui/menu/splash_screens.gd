class_name SplashScreens
extends Control
## The boot splashes (owner, 11 Dec 2026, group L), shown once at game start before the main menu:
##   1. "legion": the LEGION wordmark nice and big (GiltLogo's block: Cinzel, gilded gradient, the "RISE OF THE ORDER"
##      tagline and rule as the menu shows them) on the leather page backdrop; it fades in, a short shimmer of light
##      crosses the gilding, it holds about HOLD_LEGION seconds and fades out.
##   2. "ttt": the Team Touch Type keycaps (assets/art/brand, tools/gen_ttt_splash_keys.py); the three keys press one
##      after another (KEY_GAP apart), each with the "key_click" sound at its own pitch, then the "TEAM TOUCH TYPE"
##      wordmark (Space Grotesk bold, the logo's face, in a light grey) fades in under them; a hold, then the whole
##      screen fades to black.
## Then `finished`: Main builds the menu under this screen and calls reveal(), which fades the black away (the same
## out / in times as ScreenFader) and frees the screen.
##
## A click anywhere (any mouse button), Esc, Space, Enter or a gamepad's accept / cancel moves on at once: the shown
## splash's content fades out in SKIP_FADE while the next one starts (Legion -> Team Touch Type), or the last one goes
## straight to its fade to black (Team Touch Type -> menu).
##
## Every animation is a function of the page clock `t`, advanced by `advance(dt)` (from _process, or by a test or a
## screenshot driver with processing off), so the timeline is deterministic. Under reduce motion nothing moves (no
## settle, no key travel, no rise, no shimmer): the fades are short and a key's press shows as a brief dim of its cap,
## its click still sounding.
##
## Who sees them: SplashScreens.wanted (a normal launch only; never a scripted run, a test, a dev driver's arguments
## or a launch that starts a mode or joins a lobby).

## A splash began: 0 Legion, 1 Team Touch Type.
signal page_started(index: int)
## The last splash has faded to black (`skipped`: any splash was skipped by the player).
signal finished(skipped: bool)

const PAGES := ["legion", "ttt"]
## Launch arguments (after `--`) that still show the splashes: Steam off, the dev margin overlay, reduced motion.
## Any other argument is a dev driver, a screenshot run or a mode started at launch, which skip them.
const NEUTRAL_ARGS := ["--no-steam", "--calm", "--debug-margins"]
## The longest step of the clock per frame: the first frames of a launch can be long, and the fade-in must still show.
const MAX_STEP := 1.0 / 30.0

# ---- the Legion splash (seconds on its page clock)
## The backdrop comes up out of black over BACKDROP_IN (from the first splash's start).
const BACKDROP_IN := 0.5
## How strongly the leather grain shows through (GiltBackdrop "page": 0.22).
const BACKDROP_GRAIN := 0.36
const LOGO_IN_AT := 0.25
const LOGO_IN := 0.8
## The logo settles from this scale to 1 while it fades in (not under reduce motion).
const LOGO_FROM_SCALE := 0.965
## The shimmer: starts SHIMMER_AT, crosses the wordmark in SHIMMER_DUR.
const SHIMMER_AT := 1.1
const SHIMMER_DUR := 1.0
const SHIMMER_PEAK := 0.4
const SHIMMER_WIDTH := 85.0
## Seconds the logo holds once it is in.
const HOLD_LEGION := 1.8
const LOGO_OUT := 0.5
## Size of the wordmark (the main menu's is 112 px, tagline 21, tracking 14: the same proportions, larger).
const LOGO_PX := 176
const TAGLINE_PX := 33
const LOGO_TRACK := 22.0
const LOGO_GAP := 14

# ---- the Team Touch Type splash
const KEYS_IN_AT := 0.1
const KEYS_IN := 0.4
## Key n presses at KEY_FIRST + n * KEY_GAP: down in KEY_DOWN, back up in KEY_UP.
const KEY_FIRST := 0.62
const KEY_GAP := 0.15
const KEY_DOWN := 0.05
const KEY_UP := 0.12
## How far a key travels (share of its height), how much it squashes and how dark its cap gets at the bottom.
const KEY_TRAVEL := 0.055
const KEY_SQUASH := 0.035
const KEY_DIM := 0.84
## The click: one per key, at its own pitch (a little random on top), this loud.
const CLICK_SFX := "key_click"
const KEY_PITCH := [1.0, 1.07, 0.94]
const PITCH_JITTER := 0.025
const CLICK_DB := -3.0
## Owner, 14 Dec 2026 ("the team touch type click sound effect is too late, the keypress happens before the sound"): the
## click's strike sits about 89 ms into key_click.wav after a soft lead-in, and a key reaches the bottom of its press
## KEY_DOWN (50 ms) after it starts. Playback starts CLICK_FROM in, so the strike sounds as the key bottoms out (with the
## device's own output delay on top).
const CLICK_FROM := 0.07
## Where key_click.wav's strike (its loudest sample) sits, measured from the source file (tests check it).
const CLICK_STRIKE := 0.089
const WORD_IN_AT := 1.2
const WORD_IN := 0.45
## The wordmark rises this far as it fades in (not under reduce motion).
const WORD_RISE := 10.0
const HOLD_TTT := 1.4
## px per SVG unit of the logo (design/art/team-touch-type/logo.svg, viewBox 260 214 1255 496).
const K := 0.6
const LOGO_BOX := Rect2(260, 214, 1255, 496)
## Each key's canvas in SVG units (printed by tools/gen_ttt_splash_keys.py; both its layers share it).
const KEY_BOXES := [Rect2(311.5, 223.0, 418.2, 370.5), Rect2(685.5, 223.0, 403.6, 370.5),
	Rect2(1043.6, 223.0, 419.5, 370.5)]
const KEY_ART := "res://assets/art/brand/ttt_key_%d_%s.png"
## The wordmark as the logo sets it: centred on x WORD_CX, baseline WORD_BASE, WORD_PX tall, spread to WORD_W.
const WORD := "TEAM TOUCH TYPE"
const WORD_CX := 886.0
const WORD_BASE := 693.5
const WORD_PX := 83.0
const WORD_W := 1198.0
const WORD_FONT := "res://assets/fonts/SpaceGrotesk-Variable.ttf"
const WORD_COLOR := Color("e3e5e4")

# ---- fades
## The skipped splash's content fades out in SKIP_FADE while the next one starts.
const SKIP_FADE := 0.12
## Reduce motion: every fade in and out of a splash's content takes this.
const REDUCED_FADE := 0.25

## The splash showing: 0 Legion, 1 Team Touch Type, 2 the fade to black / done.
var page := 0
## The page clock (seconds since the page started) and the whole sequence's clock.
var t := 0.0
var total_t := 0.0
## True once `finished` was sent; true once reveal() started.
var done := false
var revealing := false
var skipped := false
## Every key press so far this run: [key index, page clock] (tests and the screenshot driver).
var presses: Array = []

var _reduced := false
var _black: ColorRect
var backdrop: GiltBackdrop
## The current splash's content (a full-rect Control) and the skipped one fading out.
var content: Control
var _leaving: Control
## Legion: the wordmark's shimmer material. TTT: each key's rim and cap, and the wordmark.
var _shimmer: ShaderMaterial
var _shimmer_w := 0.0
var _shimmer_h := 0.0
var rims: Array[TextureRect] = []
var caps: Array[TextureRect] = []
var wordmark: Control
var _word_y := 0.0
var _pressed := [false, false, false]
## The fade to black at the end: its clock (-1 not started) and its length.
var _out_t := -1.0
var _out_dur := ScreenFader.OUT_TIME
var _reveal_t := 0.0
var _reveal_dur := ScreenFader.IN_TIME


## True when a launch with user arguments `args` (OS.get_cmdline_user_args) shows the splashes: never in a scripted
## main loop (dev drivers, the test runner: `scripted`), never with an argument outside NEUTRAL_ARGS (dev drivers'
## `--*-shots=`, `--bot`, `--host=`, ...). A Steam invite at launch is Main's own check (it skips them too).
static func wanted(args: PackedStringArray, scripted: bool) -> bool:
	if scripted:
		return false
	for a in args:
		if not (String(a) in NEUTRAL_ARGS):
			return false
	return true


## Page clock time at which key `i` (0..2) starts its press.
static func press_at(i: int) -> float:
	return KEY_FIRST + i * KEY_GAP


## Seconds the Legion splash lasts unskipped (its content is gone by then).
static func legion_length(reduced: bool) -> float:
	return LOGO_IN_AT + (REDUCED_FADE if reduced else LOGO_IN) + HOLD_LEGION + (REDUCED_FADE if reduced else LOGO_OUT)


## Page clock time at which the Team Touch Type splash starts its fade to black, unskipped.
static func ttt_out_at(reduced: bool) -> float:
	return WORD_IN_AT + (REDUCED_FADE if reduced else WORD_IN) + HOLD_TTT


func _init() -> void:
	name = "SplashScreens"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_reduced = UIStyle.reduce_motion
	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	backdrop = GiltBackdrop.new("page")
	backdrop.name = "Backdrop"
	backdrop.modulate.a = 0.0
	# The leather grain a little stronger than on the pages (0.22): the splash is all background, and a texture.
	(backdrop.material as ShaderMaterial).set_shader_parameter("img_alpha", BACKDROP_GRAIN)
	add_child(backdrop)
	_start_page(0)


func _ready() -> void:
	# Owner, 11 Dec 2026 ("the key press sound only plays twice? it should play three times"): the splash's first key
	# click was the game's first sound, which the sound pool drops while it is being created; create it (and load the
	# click) now, a second and more before the first key presses.
	Sfx.warm_up([CLICK_SFX])
	GiltCardFace.warm_grey_gems()
	page_started.emit(0)
	advance(0.0)


func _process(delta: float) -> void:
	advance(minf(delta, MAX_STEP))


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		skip()
		get_viewport().set_input_as_handled()


## The player moves on: the Legion splash gives way to Team Touch Type at once, Team Touch Type starts its fade to
## black. Ignored during that fade and the reveal.
func skip() -> void:
	if done or revealing or _out_t >= 0.0:
		return
	skipped = true
	if page == 0:
		_leave_content()
		_start_page(1)
		page_started.emit(1)
		advance(0.0)
	else:
		_start_out(REDUCED_FADE if _reduced else ScreenFader.OUT_TIME)


# ---------------------------------------------------------------- the clock

## Moves every clock on by `dt` seconds and lays the frame out.
func advance(dt: float) -> void:
	if revealing:
		_reveal_t += dt
		var k := clampf(_reveal_t / maxf(_reveal_dur, 0.001), 0.0, 1.0)
		modulate.a = 1.0 - _ease_in_out(k)
		if k >= 1.0:
			set_process(false)
			queue_free()
		return
	if done:
		return
	t += dt
	total_t += dt
	backdrop.modulate.a = minf(1.0, total_t / (REDUCED_FADE if _reduced else BACKDROP_IN))
	if _leaving != null:
		_leaving.modulate.a -= dt / SKIP_FADE
		if _leaving.modulate.a <= 0.0:
			_leaving.queue_free()
			_leaving = null
	if page == 0:
		_lay_legion()
		if t >= legion_length(_reduced):
			_leave_content()
			_start_page(1)
			page_started.emit(1)
			_lay_ttt()
	else:
		_lay_ttt()
		if _out_t < 0.0 and t >= ttt_out_at(_reduced):
			_start_out(REDUCED_FADE if _reduced else ScreenFader.OUT_TIME)
	if _out_t >= 0.0:
		_out_t += dt
		var k := clampf(_out_t / maxf(_out_dur, 0.001), 0.0, 1.0)
		var a := 1.0 - _ease_in_out(k)
		backdrop.modulate.a = minf(backdrop.modulate.a, a)
		if content != null:
			content.modulate.a = minf(content.modulate.a, a)
		if k >= 1.0:
			page = 2
			done = true
			if content != null:
				content.visible = false
			finished.emit(skipped)


## After `finished`, with the menu built under this screen: fades the black away (ScreenFader's fade in) and frees it.
func reveal() -> void:
	if revealing:
		return
	revealing = true
	_reveal_t = 0.0
	_reveal_dur = ScreenFader.IN_TIME_REDUCED if _reduced else ScreenFader.IN_TIME
	advance(0.0)


func _start_out(dur: float) -> void:
	_out_t = 0.0
	_out_dur = dur


func _leave_content() -> void:
	if content == null:
		return
	if _leaving != null:
		_leaving.queue_free()
	_leaving = content
	content = null
	if _leaving.modulate.a <= 0.0:
		_leaving.queue_free()
		_leaving = null


func _start_page(i: int) -> void:
	page = i
	t = 0.0
	content = Control.new()
	content.name = "Legion" if i == 0 else "TeamTouchType"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.modulate.a = 0.0
	add_child(content)
	if i == 0:
		_build_legion()
	else:
		_build_ttt()


# ---------------------------------------------------------------- Legion

func _build_legion() -> void:
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(center)
	# The block's box runs a letter's tracking past the last letter: a left margin of the same centres the ink.
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", roundi(LOGO_TRACK))
	center.add_child(m)
	var block := GiltLogo.block(LOGO_PX, TAGLINE_PX, 0.0, LOGO_TRACK, LOGO_GAP)
	MenuIdentity.seat_logo(block, LOGO_PX)
	m.add_child(block)
	var logo := block.get_node("Logo") as GiltLogo
	var fill := logo.fill
	var shine := fill.duplicate() as Label
	shine.name = "Shimmer"
	_shimmer = ShaderMaterial.new()
	_shimmer.shader = load("res://assets/shaders/canvas_gilt_text_shimmer.gdshader")
	_shimmer.set_shader_parameter("width", SHIMMER_WIDTH)
	shine.material = _shimmer
	logo.add_child(shine)
	_shimmer_w = logo.size.x
	_shimmer_h = float(LOGO_PX)
	content.resized.connect(func(): content.pivot_offset = content.size / 2.0)
	content.pivot_offset = content.size / 2.0


func _lay_legion() -> void:
	var fin := REDUCED_FADE if _reduced else LOGO_IN
	var fout := REDUCED_FADE if _reduced else LOGO_OUT
	var a_in := clampf((t - LOGO_IN_AT) / fin, 0.0, 1.0)
	var out_at := LOGO_IN_AT + fin + HOLD_LEGION
	var a_out := 1.0 - clampf((t - out_at) / fout, 0.0, 1.0)
	content.modulate.a = _ease_in_out(a_in) * _ease_in_out(a_out)
	var s := 1.0 if _reduced else lerpf(LOGO_FROM_SCALE, 1.0, _ease_out(a_in))
	content.scale = Vector2(s, s)
	# The shimmer: a slanted band from beyond the left edge to beyond the right (its lean included).
	var k := -1.0 if _reduced else (t - SHIMMER_AT) / SHIMMER_DUR
	if k < 0.0 or k > 1.0:
		_shimmer.set_shader_parameter("strength", 0.0)
		return
	var lean := 0.4 * _shimmer_h
	var from := -SHIMMER_WIDTH * 2.0
	var to := _shimmer_w + lean + SHIMMER_WIDTH * 2.0
	_shimmer.set_shader_parameter("pos", lerpf(from, to, _ease_in_out(k)))
	_shimmer.set_shader_parameter("strength", SHIMMER_PEAK * sin(PI * k))


# ---------------------------------------------------------------- Team Touch Type

func _build_ttt() -> void:
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(center)
	var mark := Control.new()
	mark.name = "Mark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.custom_minimum_size = LOGO_BOX.size * K
	center.add_child(mark)
	# All three rims under all three caps, as the logo draws them (each key's cap covers its neighbour's rim).
	var rim_layer := Control.new()
	rim_layer.name = "Rims"
	var cap_layer := Control.new()
	cap_layer.name = "Caps"
	for l in [rim_layer, cap_layer]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_child(l)
	rims.clear()
	caps.clear()
	for i in 3:
		var box: Rect2 = KEY_BOXES[i]
		for part in ["rim", "cap"]:
			var tween := TextureRect.new()
			tween.name = "Key%d%s" % [i + 1, part.capitalize()]
			tween.texture = load(KEY_ART % [i + 1, part])
			tween.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tween.stretch_mode = TextureRect.STRETCH_SCALE
			tween.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			tween.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tween.position = (box.position - LOGO_BOX.position) * K
			tween.size = box.size * K
			# The key squashes onto its base: the pivot is its bottom centre.
			tween.pivot_offset = Vector2(tween.size.x / 2.0, tween.size.y)
			if part == "rim":
				rim_layer.add_child(tween)
				rims.append(tween)
			else:
				cap_layer.add_child(tween)
				caps.append(tween)
	var w := Wordmark.new(WORD, roundi(WORD_PX * K), WORD_W * K, WORD_COLOR, _word_font())
	w.name = "Wordmark"
	mark.add_child(w)
	_word_y = (WORD_BASE - LOGO_BOX.position.y) * K - w.ascent()
	w.position = Vector2((WORD_CX - LOGO_BOX.position.x) * K - WORD_W * K / 2.0, _word_y)
	wordmark = w
	_pressed = [false, false, false]


func _lay_ttt() -> void:
	var fin := REDUCED_FADE if _reduced else KEYS_IN
	content.modulate.a = _ease_in_out(clampf((t - KEYS_IN_AT) / fin, 0.0, 1.0))
	for i in 3:
		var p := key_press(i, t)
		if p > 0.0 and not _pressed[i]:
			_pressed[i] = true
			_click(i)
		var travel := 0.0 if _reduced else p * KEY_TRAVEL * caps[i].size.y
		var sq := 0.0 if _reduced else p * KEY_SQUASH
		for n in [rims[i], caps[i]]:
			var box: Rect2 = KEY_BOXES[i]
			n.position = (box.position - LOGO_BOX.position) * K + Vector2(0.0, travel)
			n.scale = Vector2(1.0 + sq * 0.4, 1.0 - sq)
		var dim := lerpf(1.0, KEY_DIM, p)
		caps[i].modulate = Color(dim, dim, dim, 1.0)
	var wf := REDUCED_FADE if _reduced else WORD_IN
	var wk := clampf((t - WORD_IN_AT) / wf, 0.0, 1.0)
	wordmark.modulate.a = _ease_in_out(wk)
	wordmark.position.y = _word_y + (0.0 if _reduced else (1.0 - _ease_out(wk)) * WORD_RISE)


## How far down key `i` is at page clock `at`: 0 at rest, 1 at the bottom of its press.
static func key_press(i: int, at: float) -> float:
	var s := at - press_at(i)
	if s < 0.0 or s >= KEY_DOWN + KEY_UP:
		return 0.0
	if s < KEY_DOWN:
		return _ease_out(s / KEY_DOWN)
	return 1.0 - _ease_in_out((s - KEY_DOWN) / KEY_UP)


func _click(i: int) -> void:
	presses.append([i, t])
	Sfx.play_pitched(CLICK_SFX, CLICK_DB, float(KEY_PITCH[i]) * (1.0 + randf_range(-PITCH_JITTER, PITCH_JITTER)), CLICK_FROM)


static func _word_font() -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(WORD_FONT)
	fv.variation_opentype = {Gilt.WGHT: 700}
	return fv


static func _ease_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c) * (1.0 - c)


static func _ease_in_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## A line of capitals spread to an exact width (the logo's textLength): the spare space is shared between the letters,
## the first glyph at x 0 and the last ending at `width`.
class Wordmark extends Control:
	var text := ""
	var px := 40
	var width := 600.0
	var color := Color.WHITE
	var font: Font

	func _init(p_text: String, p_px: int, p_width: float, p_color: Color, p_font: Font) -> void:
		text = p_text
		px = p_px
		width = p_width
		color = p_color
		font = p_font
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(width, font.get_height(px))
		size = custom_minimum_size

	## Distance from the box's top to the baseline.
	func ascent() -> float:
		return font.get_ascent(px)

	## The x of every glyph so the line spans `width`.
	func glyph_xs() -> PackedFloat32Array:
		var xs := PackedFloat32Array()
		var n := text.length()
		var adv := 0.0
		for i in n:
			adv += font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var gap := (width - adv) / float(maxi(1, n - 1))
		var x := 0.0
		for i in n:
			xs.append(x)
			x += font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + gap
		return xs

	func _draw() -> void:
		var xs := glyph_xs()
		for i in text.length():
			draw_string(font, Vector2(xs[i], ascent()), text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
