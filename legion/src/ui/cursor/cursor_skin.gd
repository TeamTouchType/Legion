class_name CursorSkin
extends RefCounted
## L22 (owner feedback 2026-11-05): the game's own mouse cursors, in the gilded house style, in
## place of the system cursor. A static service like UIStyle and Sfx; main calls `install()` once.
##
## Shapes. Every Control picks its Input.CursorShape (`mouse_default_cursor_shape`); this service
## gives each shape the game's image (SHAPES): the gilded arrow (ARROW), the gauntlet (POINTING_HAND,
## for anything clickable), the rune reticle (CROSS), the barred arrow (FORBIDDEN) and the
## magnifier arrow (HELP, hover to read). The text I-beam and the resize shapes stay the system's.
##
## Modes. A game state can re-skin the arrow everywhere: `set_mode(&"knife")` (sacrifice mode),
## `set_mode(&"target")` (picking a target), then `clear_mode(&"knife")`, or `clear_mode()` for all.
## While a mode is active, ARROW, POINTING_HAND and HELP all show the mode's image (MODE_SHAPES);
## FORBIDDEN, CROSS and the system shapes keep theirs. Modes stack: the most recently set active
## mode shows, and clearing it uncovers the one below (target picking inside sacrifice mode shows
## the reticle, then the knife again). `set_suspended(true)` hides every mode without forgetting it
## (a menu or modal over the board).
##
## Size. M batch (owner, 9 Nov: "the cursor is good but too big"): the cursor follows the operating
## system's display scaling, like the system pointer, and no longer the window size. The art is baked
## at every SIZES px (src/dev/cursor_bake.gd, from the SVGs, so each size is crisp); `install()` picks
## the baked size nearest BASE_PX x the screen's DPI scale (ui_scale / size_for_scale) and picks again
## when the window moves to a screen with another DPI. BASE_PX 28 gives a 28 px cursor at 100%, 36 at
## 125%, 42 at 150%, 56 at 200%: the gilded arrow is then 25 px tall at 100%, a little above the
## Windows arrow (about 19 px of a 32 px cursor), which keeps its jewel and facets legible; 24 is
## baked too if it should match exactly. (L22 grew it with the window instead: 40 px at 1080p, 80 at
## 4K.)
##
## Setting. "Custom cursor" (Settings > Interface, default on) is saved in the UI settings file
## (TEST_SETTINGS_PATH in automated runs). Off: every custom shape is cleared at once and the system
## cursor is back; on: the images are applied again.
##
## Press tilt (owner B14, 7 Dec 2026). Pressing the left mouse button tilts the shown cursor a little
## about its tip (the hotspot, so the click point never moves): it eases to PRESS_DEG over PRESS_IN,
## stays tilted while the button is held and eases back over PRESS_OUT on release, on every screen and
## in the match (modes too). The tilt runs in PRESS_STEPS frames; each is a rotated copy of the baked
## image (made once per art, size and step, then cached) applied with its hotspot moved so the tip stays
## on the same pixel. Only the shape on screen is tilted (another shape shown while held is tilted when
## it appears). Reduce motion: the tilt snaps instead of easing. The system cursor (setting off) does
## not tilt. `install()` adds a small node (PressDriver) to the root that follows the left button.
##
## Pointer shapes. `install()` also watches buttons entering the tree (like Sfx's click hook): a
## dropdown or check box that still has the default arrow gets the pointer, and a button that shows
## the pointer shows the plain arrow while it is disabled (and the pointer again once enabled).

## Folder of the baked images (<key>_<size>.png); the SVG sources are in DIR/src.
const DIR := "res://assets/cursors"
## Baked sizes (px, square), smallest first: the nearest one to BASE_PX at each common Windows
## scaling step (100, 125, 150, 175, 200, 250, 300%) plus neighbours.
const SIZES := [24, 28, 32, 36, 42, 48, 56, 64, 72]
## Cursor size (px) at 100% display scaling (96 DPI); the baked size nearest BASE_PX x scale is used
## (ties: smaller). The one knob for the cursor's size.
const BASE_PX := 28.0
## The screen DPI of 100% display scaling.
const BASE_DPI := 96.0
## The art: hotspot in the 64-unit design grid of the SVG (the pixel the click lands on), and an
## optional glow baked around it.
const ART := {
	&"normal": {"hot": Vector2(3, 3)},
	&"pointer": {"hot": Vector2(23, 3)},
	&"target": {"hot": Vector2(32, 32)},
	&"target_lock": {"hot": Vector2(32, 32), "glow": Color(1.0, 0.85, 0.29, 0.75)},
	&"target_no": {"hot": Vector2(32, 32)},
	&"knife": {"hot": Vector2(4.5, 4.5)},
	&"knife_hot": {"hot": Vector2(4.5, 4.5), "glow": Color(1.0, 0.93, 0.7, 0.85)},
	&"forbidden": {"hot": Vector2(3, 3)},
	&"help": {"hot": Vector2(3, 3)},
	# Owner, 10 Dec 2026 (b #29): the waiting arrow's stopwatch frames (ANIMATED "wait").
	&"wait_0": {"hot": Vector2(3, 3)}, &"wait_1": {"hot": Vector2(3, 3)}, &"wait_2": {"hot": Vector2(3, 3)},
	&"wait_3": {"hot": Vector2(3, 3)}, &"wait_4": {"hot": Vector2(3, 3)}, &"wait_5": {"hot": Vector2(3, 3)},
	&"wait_6": {"hot": Vector2(3, 3)}, &"wait_7": {"hot": Vector2(3, 3)}, &"wait_8": {"hot": Vector2(3, 3)},
	&"wait_9": {"hot": Vector2(3, 3)}, &"wait_10": {"hot": Vector2(3, 3)}, &"wait_11": {"hot": Vector2(3, 3)},
}
## Input.CursorShape -> art, with no mode active. Shapes not listed keep the system cursor.
const SHAPES := {
	Input.CURSOR_ARROW: &"normal",
	Input.CURSOR_POINTING_HAND: &"pointer",
	Input.CURSOR_CROSS: &"target",
	Input.CURSOR_FORBIDDEN: &"forbidden",
	Input.CURSOR_HELP: &"help",
}
## The shapes a mode re-skins.
const MODE_SHAPES := [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_HELP]
## Mode -> the art it shows. `knife`: sacrifice mode (L5), `knife_hot` over a unit a click would
## sacrifice, `deny` over any other card. `target`: picking a target, `target_lock` over a legal
## target, `target_no` over a card that is not one. GameCursor sets these on the game screen.
const MODES := {
	&"knife": &"knife",
	&"knife_hot": &"knife_hot",
	&"deny": &"forbidden",
	&"target": &"target",
	&"target_lock": &"target_lock",
	&"target_no": &"target_no",
	&"wait": &"wait_0",
}
## Owner, 10 Dec 2026 (b #29): modes whose art is animated: mode -> {"base": the frames' key prefix ("<base>_<i>"),
## "frames": how many, "fps": frames a second}. `wait` (the opponent is choosing): the gilded arrow with a gold
## stopwatch whose hand sweeps round once a second. Reduce motion: the first frame, still.
const ANIMATED := {&"wait": {"base": "wait", "frames": 12, "fps": 12.0}}
## Modes that re-skin only the arrow: the pointing hand and the magnifier keep their own art (b #29: buttons still
## show they can be pressed while the opponent chooses).
const ARROW_ONLY_MODES := [&"wait"]
## Press tilt (B14): the angle when fully pressed (degrees; negative = anticlockwise on screen: the
## arrow dips and the gauntlet leans into the press about their tip), the eased frames and the ease in /
## out (s).
const PRESS_DEG := -12.0
const PRESS_STEPS := 6
const PRESS_IN := 0.1
const PRESS_OUT := 0.18
## Settings file key ([ui] custom_cursor) and the automated-run file.
const SETTINGS_KEY := "custom_cursor"
const TEST_SETTINGS_PATH := "user://test_ui_cursor.cfg"

## Custom cursor on (the setting). Read through is_enabled() so the setting is loaded first.
static var enabled: bool = true
## Tests: a settings file to use instead of settings_path()'s choice ("" = none).
static var settings_path_override: String = ""

static var _loaded := false
static var _modes: Array[StringName] = []
static var _suspended := false
static var _size: int = int(BASE_PX)
## Shape -> "<art>@<size>" currently applied ("" = system cursor).
static var _applied: Dictionary = {}
static var _textures: Dictionary = {}
static var _hook: Hook = null
static var _driver: PressDriver = null
## Press tilt state (B14): held now, the eased 0..1 tilt, the ease's start and progress, the frame shown
## (0 = upright) and the shape it is shown on.
static var _pressed := false
static var _press_k := 0.0
static var _press_from := 0.0
static var _press_t := 1.0
static var _press_step := 0
static var _press_shape: int = Input.CURSOR_ARROW
## "<art>_<size>_<step>" -> {"tex": ImageTexture, "hot": Vector2i} (a tilted frame).
static var _tilted: Dictionary = {}
## b #29: the shown frame of an animated mode, and the time into the current frame (s).
static var _anim_frame := 0
static var _anim_t := 0.0


## Tree and window hooks (static functions cannot own signal connections).
class Hook extends RefCounted:
	func on_added(n: Node) -> void:
		CursorSkin.wire_button(n)

	func on_window_changed() -> void:
		CursorSkin.refresh_size()

	func on_button_draw(b: BaseButton) -> void:
		CursorSkin.sync_disabled(b)


## Follows the left mouse button for the press tilt (B14). Polls the button state, so a click that a
## popup or the board consumes still tilts the cursor.
class PressDriver extends Node:
	func _init() -> void:
		name = "CursorPress"
		process_mode = Node.PROCESS_MODE_ALWAYS

	var _last_y := -1.0

	func _process(delta: float) -> void:
		CursorSkin.set_pressed(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		CursorSkin.tick(delta)
		CursorSkin.tick_anim(delta)
		if not CursorSkin.is_pressed():
			CursorSkin.warm_one()
		var vp := get_viewport()
		if vp != null:
			var y := vp.get_mouse_position().y
			if y != _last_y and CursorSkin.reassert_wanted(y, OS.get_name(), DisplayServer.window_get_mode()):
				CursorSkin.reassert()
			_last_y = y


# ---------------------------------------------------------------- macOS full screen (owner, 9 Dec 2026)

## Height (viewport units, from the top) where the cursor is set again as the mouse moves: the top bar.
const TOP_REASSERT_H := 80.0


## True when the cursor should be set again at viewport height `y`. In macOS full screen the system keeps a strip at
## the top of the screen (the hidden title and menu bar) and shows its own arrow there; moving down out of it over a
## control that wants the same shape, Godot does not set the shape again, so the system arrow stayed (owner, 9 Dec
## 2026: the top half of the profile block, moving from the top to the bottom).
static func reassert_wanted(y: float, os_name: String, window_mode: int) -> bool:
	return os_name == "macOS" and y >= 0.0 and y < TOP_REASSERT_H \
		and window_mode in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## Sets the shown shape again (through another shape, as the display server ignores setting the same one), so the
## game's art replaces a cursor the system put up.
static func reassert() -> void:
	var shape := DisplayServer.cursor_get_shape()
	var other := DisplayServer.CURSOR_ARROW if shape != DisplayServer.CURSOR_ARROW else DisplayServer.CURSOR_POINTING_HAND
	DisplayServer.cursor_set_shape(other)
	DisplayServer.cursor_set_shape(shape)


# ---------------------------------------------------------------- setup

## Loads the setting, applies the cursors and starts following the window (size, DPI) and new
## buttons. Idempotent; main calls it at start-up.
static func install() -> void:
	load_settings()
	var tree := Engine.get_main_loop() as SceneTree
	if _hook == null and tree != null and tree.root != null:
		_hook = Hook.new()
		tree.node_added.connect(_hook.on_added)
		tree.root.size_changed.connect(_hook.on_window_changed)
		if tree.root.has_signal("dpi_changed"):
			tree.root.connect("dpi_changed", _hook.on_window_changed)
		_wire_tree(tree.root)
		_driver = PressDriver.new()
		tree.root.add_child.call_deferred(_driver)
	_size = size_for_scale(live_scale())
	apply()


## Tests: drops every hook, mode and applied image and restores the system cursor.
static func uninstall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _hook != null and tree != null:
		if tree.node_added.is_connected(_hook.on_added):
			tree.node_added.disconnect(_hook.on_added)
		if tree.root != null:
			if tree.root.size_changed.is_connected(_hook.on_window_changed):
				tree.root.size_changed.disconnect(_hook.on_window_changed)
			if tree.root.has_signal("dpi_changed") and tree.root.is_connected("dpi_changed", _hook.on_window_changed):
				tree.root.disconnect("dpi_changed", _hook.on_window_changed)
	_hook = null
	if _driver != null and is_instance_valid(_driver):
		_driver.queue_free()
	_driver = null
	_pressed = false
	_press_k = 0.0
	_press_from = 0.0
	_press_t = 1.0
	_press_step = 0
	_press_shape = Input.CURSOR_ARROW
	_modes.clear()
	_suspended = false
	_anim_frame = 0
	_anim_t = 0.0
	for shape in SHAPES:
		if String(_applied.get(shape, "")) != "":
			Input.set_custom_mouse_cursor(null, shape)
	_applied.clear()
	_loaded = false
	enabled = true
	_size = int(BASE_PX)


# ---------------------------------------------------------------- the setting

## Where the setting is saved: the UI settings file, or a test file in automated runs.
static func settings_path() -> String:
	if settings_path_override != "":
		return settings_path_override
	return TEST_SETTINGS_PATH if DeckStore.PATH == DeckStore.TEST_PATH else UIStyle.SETTINGS_PATH


## Reads the setting once (later calls are no-ops). Missing: on.
static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	enabled = true
	if cf.load(settings_path()) == OK:
		enabled = bool(cf.get_value("ui", SETTINGS_KEY, true))


## True while the custom cursor is on.
static func is_enabled() -> bool:
	load_settings()
	return enabled


## Turns the custom cursor on or off, saves it (keeping the file's other settings) and applies it at
## once: off restores the system cursor for every shape.
static func set_enabled(on: bool) -> void:
	load_settings()
	enabled = on
	var cf := ConfigFile.new()
	cf.load(settings_path())
	cf.set_value("ui", SETTINGS_KEY, on)
	cf.save(settings_path())
	apply()


# ---------------------------------------------------------------- modes

## Shows mode `mode` (a MODES key) in place of the arrow, pointer and help shapes until cleared.
## Setting an active mode again changes nothing. Unknown modes are ignored.
static func set_mode(mode: StringName) -> void:
	if not MODES.has(mode) or _modes.has(mode):
		return
	_modes.append(mode)
	apply()


## Clears mode `mode`, or every mode when empty. The mode below it (if any) shows again.
static func clear_mode(mode: StringName = &"") -> void:
	if mode == &"":
		if _modes.is_empty():
			return
		_modes.clear()
	else:
		if not _modes.has(mode):
			return
		_modes.erase(mode)
	apply()


## True while `mode` is set (even when suspended or covered by a later mode).
static func has_mode(mode: StringName) -> bool:
	return _modes.has(mode)


## The mode shown now: the most recent one, or &"" with none (or while suspended).
static func active_mode() -> StringName:
	if _suspended or _modes.is_empty():
		return &""
	return _modes[_modes.size() - 1]


## Hides every mode while `on` (a menu or modal over the board) without clearing them.
static func set_suspended(on: bool) -> void:
	if _suspended == on:
		return
	_suspended = on
	apply()


## True while the modes are suspended.
static func is_suspended() -> bool:
	return _suspended


# ---------------------------------------------------------------- mapping

## The art shape `shape` shows under mode `mode` (&"" = none): the mode's art for the shapes a mode
## re-skins, else SHAPES' art; &"" for a shape that keeps the system cursor.
static func art_for(shape: int, mode: StringName = &"") -> StringName:
	if mode != &"" and MODES.has(mode) and shape in MODE_SHAPES:
		if mode in ARROW_ONLY_MODES and shape != Input.CURSOR_ARROW:
			return SHAPES.get(shape, &"")
		if ANIMATED.has(mode):
			return frame_art(mode, _anim_frame)
		return MODES[mode]
	return SHAPES.get(shape, &"")


## b #29: the art of frame `frame` of animated mode `mode` (it wraps round).
static func frame_art(mode: StringName, frame: int) -> StringName:
	var a: Dictionary = ANIMATED[mode]
	return StringName("%s_%d" % [a["base"], posmod(frame, int(a["frames"]))])


## b #29: the frame an animated mode shows now (0 while none is shown).
static func anim_frame() -> int:
	return _anim_frame


## b #29: advances the shown animated mode by `delta` seconds (PressDriver every frame; tests) and shows its next frame
## when one is due. No animated mode shown, or reduce motion: back to (and stays at) the first frame.
static func tick_anim(delta: float) -> void:
	var m := active_mode()
	if not ANIMATED.has(m) or UIStyle.reduce_motion or not is_enabled():
		_anim_t = 0.0
		if _anim_frame != 0:
			_anim_frame = 0
			if ANIMATED.has(m):
				apply()
		return
	var a: Dictionary = ANIMATED[m]
	var per := 1.0 / maxf(float(a["fps"]), 0.001)
	_anim_t += delta
	if _anim_t < per:
		return
	var steps := floori(_anim_t / per)
	_anim_t -= float(steps) * per
	_anim_frame = posmod(_anim_frame + steps, int(a["frames"]))
	apply()


## The art shape `shape` shows right now (&"" when the system cursor shows, e.g. the setting is off).
static func current_art(shape: int) -> StringName:
	if not is_enabled():
		return &""
	return art_for(shape, active_mode())


## The baked size (px) for UI scale `s`: the one nearest BASE_PX x s (a tie takes the smaller).
static func size_for_scale(s: float) -> int:
	var want := BASE_PX * s
	var best: int = SIZES[0]
	for n in SIZES:
		if absf(float(n) - want) < absf(float(best) - want) - 0.001:
			best = n
	return best


## The cursor's scale: the operating system's display scaling, read as the screen's DPI over 96
## (Windows reports 144 at 150%), in logical pixels (divided by `screen_scale`, 2.0 on a macOS Retina
## screen, where the system scales the cursor itself). Never below 1 (an unknown DPI reads as 0).
## The window's size plays no part (M batch).
static func ui_scale(dpi: int, screen_scale: float = 1.0) -> float:
	var ss := maxf(screen_scale, 1.0)
	var ds := float(dpi) / BASE_DPI / ss if dpi > 0 else 1.0
	return maxf(1.0, ds)


## ui_scale() of the main window's current screen.
static func live_scale() -> float:
	if DisplayServer.get_name() == "headless":
		return 1.0
	var scr := DisplayServer.window_get_current_screen()
	return ui_scale(DisplayServer.screen_get_dpi(scr), DisplayServer.screen_get_scale(scr))


## The size in use (px).
static func current_size() -> int:
	return _size


## Picks the size again (window resized or moved to another screen, DPI changed) and re-applies
## when it changed.
static func refresh_size() -> void:
	var n := size_for_scale(live_scale())
	if n != _size:
		_size = n
		apply()


## Tests and the gallery: uses size `n` (one of SIZES) and re-applies.
static func force_size(n: int) -> void:
	_size = n
	apply()


## Hotspot of art `key` in the 64-unit design grid.
static func hotspot_units(key: StringName) -> Vector2:
	return ART.get(key, {}).get("hot", Vector2.ZERO)


## The hotspot pixel of a design point `units` at size `n`: the pixel the point falls in.
static func hotspot_px(units: Vector2, n: int) -> Vector2i:
	var p := units * float(n) / 64.0
	return Vector2i(floori(p.x + 0.0001), floori(p.y + 0.0001))


## How far (design units) the bake shifts the art at size `n` so the design point `units` lands on
## the centre of its hotspot pixel: the tip of the arrow is then sharp at every size.
static func snap_shift(units: Vector2, n: int) -> Vector2:
	var p := units * float(n) / 64.0
	var h := hotspot_px(units, n)
	return (Vector2(h) + Vector2(0.5, 0.5) - p) * 64.0 / float(n)


## The baked image of `key` at size `n` (null when missing).
static func texture(key: StringName, n: int) -> Texture2D:
	var k := "%s_%d" % [key, n]
	if not _textures.has(k):
		var path := "%s/%s.png" % [DIR, k]
		_textures[k] = load(path) if ResourceLoader.exists(path) else null
	return _textures[k]


# ---------------------------------------------------------------- press tilt (B14)

## The left button went down (`on`) or up: the tilt eases toward pressed or back upright.
static func set_pressed(on: bool) -> void:
	if on == _pressed:
		return
	_pressed = on
	_press_from = _press_k
	_press_t = 0.0
	if UIStyle.reduce_motion:
		_press_t = 1.0
		_press_k = 1.0 if on else 0.0
		_sync_press()


## True while the left button is held (as last seen).
static func is_pressed() -> bool:
	return _pressed


## Advances the tilt's ease by `delta` seconds and shows the frame it reaches (PressDriver, tests).
static func tick(delta: float) -> void:
	if _press_t < 1.0:
		var d := UIStyle.dur(PRESS_IN if _pressed else PRESS_OUT)
		_press_t = minf(1.0, _press_t + delta / maxf(d, 0.001))
		var e := 1.0 - pow(1.0 - _press_t, 3.0)   # cubic ease out
		_press_k = lerpf(_press_from, 1.0 if _pressed else 0.0, e)
	_sync_press()


## The tilt now, 0 upright .. 1 fully pressed (eased).
static func press_k() -> float:
	return _press_k


## The tilt frame shown now (0 = upright .. PRESS_STEPS).
static func press_step() -> int:
	return _press_step


## The tilt (degrees) of frame `step`.
static func step_angle(step: int) -> float:
	return PRESS_DEG * float(clampi(step, 0, PRESS_STEPS)) / float(PRESS_STEPS)


## Shows the frame the tilt has reached on the shape now on screen (re-applies only on a change).
static func _sync_press() -> void:
	var step := roundi(_press_k * float(PRESS_STEPS))
	var shape := _press_shape
	if step > 0 and DisplayServer.get_name() != "headless":
		shape = Input.get_current_cursor_shape()
	if step == _press_step and shape == _press_shape:
		return
	_press_step = step
	_press_shape = shape
	apply()


## Tests: the shape the tilt is shown on.
static func set_press_shape(shape: int) -> void:
	_press_shape = shape


## Makes one not yet cached tilt frame of the arrow or the gauntlet at the size in use (PressDriver calls
## it while the button is up, one per frame, so the first click finds its frames ready). False when all
## are made.
static func warm_one() -> bool:
	for key in [&"normal", &"pointer"]:
		for step in range(1, PRESS_STEPS + 1):
			if not _tilted.has("%s_%d_%d" % [key, _size, step]):
				tilted(key, _size, step)
				return true
	return false


## Frame `step` of art `key` at size `n`: {"tex": the tilted image, "hot": its hotspot pixel}, made once
## and cached ({} when the art is missing).
static func tilted(key: StringName, n: int, step: int) -> Dictionary:
	var k := "%s_%d_%d" % [key, n, step]
	if _tilted.has(k):
		return _tilted[k]
	var tex := texture(key, n)
	var src: Image = tex.get_image() if tex != null else null
	if src == null:
		_tilted[k] = {}
		return {}
	var r := rotate_about(src, hotspot_px(hotspot_units(key), n), step_angle(step))
	var out := {"tex": ImageTexture.create_from_image(r["image"]), "hot": r["hot"]}
	_tilted[k] = out
	return out


## `src` rotated by `deg` (clockwise on screen when positive) about the centre of pixel `hot`, on a canvas grown to
## hold every corner: {"image": the RGBA8 image, "hot": the pixel the hotspot is now at}. Bilinear,
## with premultiplied alpha so the edges keep no dark fringe.
static func rotate_about(src: Image, hot: Vector2i, deg: float) -> Dictionary:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var c := Vector2(hot) + Vector2(0.5, 0.5)
	var a := deg_to_rad(deg)
	var ca := cos(a)
	var sa := sin(a)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]:
		var d: Vector2 = p - c
		var q := c + Vector2(d.x * ca - d.y * sa, d.x * sa + d.y * ca)
		lo = lo.min(q)
		hi = hi.max(q)
	var ox := floori(lo.x)
	var oy := floori(lo.y)
	var nw := mini(ceili(hi.x) - ox, 256)
	var nh := mini(ceili(hi.y) - oy, 256)
	var sd := img.get_data()
	var od := PackedByteArray()
	od.resize(nw * nh * 4)
	for y in nh:
		for x in nw:
			# The source point under this pixel's centre (rotated back by -deg about c).
			var dx := float(x + ox) + 0.5 - c.x
			var dy := float(y + oy) + 0.5 - c.y
			var sx := c.x + dx * ca + dy * sa - 0.5
			var sy := c.y - dx * sa + dy * ca - 0.5
			if sx <= -1.0 or sy <= -1.0 or sx >= float(w) or sy >= float(h):
				continue
			var x0 := floori(sx)
			var y0 := floori(sy)
			var fx := sx - float(x0)
			var fy := sy - float(y0)
			var acc := [0.0, 0.0, 0.0, 0.0]
			for j in 2:
				var yy := y0 + j
				if yy < 0 or yy >= h:
					continue
				var wy := fy if j == 1 else 1.0 - fy
				for i in 2:
					var xx := x0 + i
					if xx < 0 or xx >= w:
						continue
					var wt := wy * (fx if i == 1 else 1.0 - fx)
					var o := (yy * w + xx) * 4
					var al := float(sd[o + 3]) * wt
					acc[0] += float(sd[o]) * al
					acc[1] += float(sd[o + 1]) * al
					acc[2] += float(sd[o + 2]) * al
					acc[3] += al
			if acc[3] <= 0.0:
				continue
			var t := (y * nw + x) * 4
			od[t] = clampi(roundi(acc[0] / acc[3]), 0, 255)
			od[t + 1] = clampi(roundi(acc[1] / acc[3]), 0, 255)
			od[t + 2] = clampi(roundi(acc[2] / acc[3]), 0, 255)
			od[t + 3] = clampi(roundi(acc[3]), 0, 255)
	return {"image": Image.create_from_data(nw, nh, false, Image.FORMAT_RGBA8, od), "hot": hot - Vector2i(ox, oy)}


# ---------------------------------------------------------------- applying

## Sets every SHAPES cursor to its current art at the current size (only the shapes that changed),
## or clears them all when the setting is off. The shape on screen shows the press tilt's frame (B14).
static func apply() -> void:
	for shape in SHAPES:
		var key := current_art(shape)
		var step := _press_step if (key != &"" and shape == _press_shape) else 0
		var tag := "" if key == &"" else "%s@%d" % [key, _size]
		if step > 0:
			tag += "r%d" % step
		if String(_applied.get(shape, "")) == tag:
			continue
		var tex: Texture2D = null if key == &"" else texture(key, _size)
		var hot := Vector2i.ZERO if key == &"" else hotspot_px(hotspot_units(key), _size)
		if key != &"" and tex == null:
			push_warning("CursorSkin: missing %s_%d" % [key, _size])
			tag = ""
		elif step > 0:
			var f := tilted(key, _size, step)
			if not f.is_empty():
				tex = f["tex"]
				hot = f["hot"]
		if tex == null:
			Input.set_custom_mouse_cursor(null, shape)
		else:
			Input.set_custom_mouse_cursor(tex, shape, Vector2(hot))
		_applied[shape] = tag


## Shape -> "<art>@<size>" now applied ("" or missing = the system cursor). Tests and drivers.
static func applied() -> Dictionary:
	return _applied.duplicate()


# ---------------------------------------------------------------- buttons

static func _wire_tree(n: Node) -> void:
	wire_button(n)
	for c in n.get_children():
		_wire_tree(c)


## Gives button `n` the pointer where it lacks one (dropdowns and check boxes left on the default
## arrow) and keeps a disabled button off the pointer. No-op for other nodes; once per button.
static func wire_button(n: Node) -> void:
	if not (n is BaseButton) or n.has_meta(&"_cursor_wired"):
		return
	var b := n as BaseButton
	b.set_meta(&"_cursor_wired", true)
	if (b is OptionButton or b is CheckBox or b is CheckButton) and b.mouse_default_cursor_shape == Control.CURSOR_ARROW:
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _hook != null:
		b.draw.connect(_hook.on_button_draw.bind(b))
	sync_disabled(b)


## A disabled button shows the arrow instead of the pointer; enabled again, the pointer. Buttons that
## chose another shape are left alone. (Disabling redraws a button, which calls this.)
static func sync_disabled(b: BaseButton) -> void:
	if not is_instance_valid(b):
		return
	if b.disabled and b.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		b.set_meta(&"_cursor_off", true)
	elif not b.disabled and b.has_meta(&"_cursor_off"):
		b.remove_meta(&"_cursor_off")
		if b.mouse_default_cursor_shape == Control.CURSOR_ARROW:
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
