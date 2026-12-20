class_name FxPlayer
extends Node
## Presentation-only effects driven by the public `fx` events of NEW log entries
## (art bible section 6). It never sends commands and never owns state: the board is
## already rendered in its final state, effects animate overlays or transient offsets on
## top of it. finish_all() snaps everything back to the final state.
##
## FxBatchPlanner turns a batch of events into an FxPlan; FxPlayer plays it and owns the shared bookkeeping (tweens,
## cleanups, hidden widgets, overlay nodes). The effects themselves live in the parts (FxPart) below, which create
## everything through the public helpers, so finish_all() cleans them all. The screen they play on is an FxHost.

## Seconds one Spell/Trap spotlight occupies the screen (see FxSpotlight.HOLD).
const SPOT_HOLD := FxSpotlight.HOLD
const SHOCKWAVE_SHADER := "res://assets/shaders/canvas_fx_shockwave.gdshader"
## Absolute z of the set-piece vignette and distortion: above the board, below UiLayers.FX_CARD.
const VIGNETTE_Z := 12
const DISTORT_Z := 16
## The z a struck plate is raised to so it reads above its own blast, and the absolute z of every floating damage / HP /
## AP number, above that plate.
const STRUCK_PLATE_Z := UiLayers.FX + 1
const NUMBER_Z := UiLayers.FX + 2
## The status events FxStatus shows (applied, stopped by a ward, paying out, wearing off).
const STATUS_FX := ["status", "status_blocked", "status_tick", "status_expire"]
## Seconds past a batch's planned end after which a batch that still holds the queue (a tween that never ends would be
## a bug) is finished so the views behind it are shown.
const STALL_GRACE := 4.0

## The screen that owns the layers and places the cards.
var screen: FxHost
## Views that arrive while effects play wait in `views` and are shown in order once the effects before them have played
## out (GameScreen._on_view / _pump; see FxViewQueue). Off under the headless display server only (the gdUnit suites act
## and assert within a frame, faster than any animation); the game always runs windowed, and the queue suites turn it on.
static var sequence_views := DisplayServer.get_name() != "headless"
## Views waiting for the running effects (GameScreen fills and drains it).
var views := FxViewQueue.new()
## Playback speed of the current batch (FxViewQueue.speed_for the views waiting behind it); every tween made through
## new_tween() runs at it.
var speed := 1.0

var cards := FxCardEffects.new(self)
var resources := FxResourceEffects.new(self)
var spotlight := FxSpotlight.new(self)
var banner := FxBanner.new(self)
var piles := FxPileEffects.new(self)
var game_end := FxGameEnd.new(self)
var strike := FxStrike.new(self)
var summon := FxSummon.new(self)
var serpent := FxSerpent.new(self)
var transform := FxTransform.new(self)
var status := FxStatus.new(self)
var control := FxControlMove.new(self)

## Test seam: true keeps the schedule of each batch in `last_plan`. Off in an exported game.
static var capture := OS.has_feature("editor")
## Test seam: the schedule of the last play() call, [{t: seconds after the call, tag}].
var last_plan: Array = []
## Test seam: mode of the last killing blow played ("direct", "unit", "effect" or "").
var last_lethal_mode := ""

## Tweens that never hold the queue (floating text, particles, a fading effect arrow): tails.
var _tails: Array = []
## Time (msec) after which the running batch no longer holds the queue (STALL_GRACE past its plan).
var _stall_at := 0
var _tweens: Array = []
var _cleanups: Array = []
var _hidden: Array = []
var _nodes: Array = []
## Ghosts of cards summoned and removed in the same batch, by transient_key().
var _transient := {}
## True from the moment a view that ends the game arrives until its victory / defeat presentation has
## finished (or been skipped): GameSeriesOverlay keeps the result modal back meanwhile.
var game_end_hold := false
var _hold_gen := 0
var _cam_users := 0
var _cam_rest := {}
## The last attack event seen and the game it belongs to. An attack answered in a trap window
## resolves in a later batch, which then carries only the battle damage and game_over.
var _last_attack := {}
var _last_attack_game := -1


## For each status event of `events` (by index), the kind of the next status event on the same card
## ("status", "status_expire", ...), absent when it is the card's last. Curse / Cleanse clearing
## statuses come from the rules as the application followed by one "status_expire" per cleared status.
static func next_status_kinds(events: Array) -> Dictionary:
	var out := {}
	var last := {}   # card slot key -> index of its latest status event so far
	for i in events.size():
		var e: Dictionary = events[i]
		if not (String(e.get("k", "")) in STATUS_FX):
			continue
		var key := FxPart.slot_key(e.get("at", {}))
		if last.has(key):
			out[int(last[key])] = String(e["k"])
		last[key] = i
	return out


## True while any effect, banner or spotlight is still running, or a view waits to be shown (the bot and
## the dev drivers wait on this).
func busy() -> bool:
	if gating() or not views.is_empty():
		return true
	for t in _tails:
		if t is Tween and t.is_valid() and t.is_running():
			return true
	return false


## True while the board is still being animated in a way the bot must wait for before its next move: views
## waiting to be shown or effects that gate the queue. Fading tails (floating numbers, particles) do not count: an
## attack is over as soon as the unit is back in its place.
func blocking() -> bool:
	return gating() or not views.is_empty()


## True while the running effects must play out before the next waiting view is shown: any effect
## tween (not the tails: floating numbers, particles, a fading effect arrow), a banner, a spotlight or
## the victory / defeat presentation.
func gating() -> bool:
	for t in _tweens:
		if t is Tween and t.is_valid() and t.is_running():
			return true
	return banner.is_active() or spotlight.is_active() or game_end.is_active()


## True when the running batch has held the queue STALL_GRACE seconds past its plan (a safety net).
func stalled() -> bool:
	return _stall_at > 0 and Time.get_ticks_msec() > _stall_at


## Called by the screen with the events of a NEW view before it renders: when they end the game the
## result modal waits for the victory / defeat presentation. Safety net: released after 8 s regardless
## (plus the extra seconds a killing-blow sequence adds).
func expect_game_end(events: Array) -> void:
	for e in events:
		if String(e.get("k", "")) == "game_over":
			game_end_hold = true
			_hold_gen += 1
			var gen := _hold_gen
			var safety := 8.0 + FxStrike.hold_extra(lethal_info(events))
			screen.get_tree().create_timer(safety).timeout.connect(func():
				if gen == _hold_gen:
					release_game_end_hold())
			return


## The killing blow of `events` (FxStrike.detect), with the attack of an earlier batch of this game.
func lethal_info(events: Array) -> Dictionary:
	return _lethal(stage_attacks(events))


## When each attack strikes. The rules write "attack" when an attack is
## declared and "battle" when it resolves; between the two the defender may be asked whether to use a
## Trap, and that prompt arrives in the same view as the declaration. So the strike plays at "battle",
## in whichever batch it comes: "battle" becomes the "attack" every effect below plays (the lunge, its
## sounds, a killing blow), and its declaration is dropped. A declaration whose battle is not in this
## batch (it waits for a Trap prompt, or a Trap stopped it) becomes a "declare" cue only: the attacker
## rears back, and never lunges. Pure: returns a new array.
static func stage_attacks(events: Array) -> Array:
	var out := []
	for i in events.size():
		var e: Dictionary = events[i]
		match String(e.get("k", "")):
			"attack":
				var resolves := false   # its battle follows in this batch, before any other declaration
				for j in range(i + 1, events.size()):
					var kj := String(events[j].get("k", ""))
					if kj == "attack":
						break
					if kj == "battle":
						resolves = true
						break
				if not resolves:
					var d := e.duplicate()
					d["k"] = "declare"
					out.append(d)
			"battle":
				var s := e.duplicate()
				s["k"] = "attack"
				out.append(s)
			_:
				out.append(e)
	return out


func _lethal(events: Array) -> Dictionary:
	var prior := {}
	if not _last_attack.is_empty() and screen != null and int(screen.view.get("game_no", -1)) == _last_attack_game:
		prior = _last_attack
	return FxStrike.detect(events, prior)


## Remembers the last attack of a batch for lethal_info(); a new turn or the end of a game forgets it.
func _note_attacks(events: Array) -> void:
	for e in events:
		match String(e.get("k", "")):
			"attack":
				_last_attack = e
				_last_attack_game = int(screen.view.get("game_no", -1)) if screen != null else -1
			"turn", "game_over":
				_last_attack = {}


## The card back player `p`'s face-down ghosts show.
func back_of(p: int) -> String:
	return screen.card_back_of(p) if screen != null else ""


## Lets the result modal appear (idempotent).
func release_game_end_hold() -> void:
	if not game_end_hold:
		return
	game_end_hold = false
	_hold_gen += 1
	if screen != null:
		screen.show_result()


## Skips everything running: kills tweens, runs cleanups (resets transient offsets) and
## frees overlay nodes. Idempotent.
func finish_all() -> void:
	for t in _tweens + _tails:
		if t is Tween and t.is_valid():
			t.kill()
	_tweens.clear()
	_tails.clear()
	speed = 1.0
	_stall_at = 0
	for c in _cleanups:
		if c is Callable and c.is_valid():
			c.call()
	_cleanups.clear()
	for w in _hidden:
		if is_instance_valid(w):
			w.modulate.a = 1.0
	_hidden.clear()
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	_transient.clear()
	banner.reset()
	spotlight.reset()
	game_end.reset()
	release_game_end_hold()


# ---------------------------------------------------------------- scheduling

## Plays the events of the newly seen log entries in order (FxBatchPlanner decides what plays when). `prev_mv` is the
## match view before this update (used to draw cards that are already gone).
##
## Holds (never compressed): a spotlight, a special-summon set piece, a transform, a control move, the Divine Serpents'
## strike and the arrival of a unit that leaves the field again in the same batch each delay everything after them by
## their full length, so what follows always plays after them, in log order.
func play(events: Array, prev_mv: Dictionary) -> void:
	if events.is_empty():
		return
	events = stage_attacks(events)
	if not gating():
		_tweens.clear()
		_cleanups.clear()
	_tails = _tails.filter(func(tw): return tw is Tween and tw.is_valid() and tw.is_running())
	# A backlog plays a little faster; a killing blow or a game's end never.
	var ends := events.any(func(ev): return String(ev.get("k", "")) == "game_over")
	speed = 1.0 if ends else FxViewQueue.speed_for(views.size())
	var lethal := _lethal(events)
	_note_attacks(events)
	if not lethal.is_empty():
		last_lethal_mode = String(lethal["mode"])
	_run(FxBatchPlanner.new(self, events, prev_mv, lethal).plan())


## Plays `plan` from now.
func _run(plan: FxPlan) -> void:
	var times := plan.times(UIStyle.dur(1.0))
	var end := 0.0
	last_plan = []
	for i in times.size():
		end = maxf(end, times[i])
		if capture:
			last_plan.append({"t": times[i], "tag": plan.steps[i].tag})
		_later(times[i], plan.steps[i].play)
	_stall_at = Time.get_ticks_msec() + int((end / speed + SPOT_HOLD * 2.0 + STALL_GRACE) * 1000.0)


## Camera-shake equivalent: jolts the play area (table, board, hand, arrows and effects:
## FxHost.camera_nodes) with a decaying wobble, scaled up about the play-area centre just enough
## that its edge never shows. The sidebar, top strip, input panel and modals stay still, so the
## Game Log and the Menu never move. Skipped under reduced motion.
func camera_shake(amp: float, secs: float) -> void:
	if UIStyle.reduce_motion or screen == null:
		return
	var nodes: Array = screen.camera_nodes()
	var pivot: Vector2 = screen.play_area.get_center()
	var span: float = maxf(screen.play_area.size.x, 1.0)
	if _cam_users == 0:
		_cam_rest = {}
		for n in nodes:
			var c: Control = n
			_cam_rest[c] = {"pos": c.position, "scale": c.scale, "pivot": c.pivot_offset}
			c.pivot_offset = pivot - c.position      # every node scales about the same point
	_cam_users += 1
	var restore := func():
		for c in _cam_rest:
			if is_instance_valid(c):
				var r: Dictionary = _cam_rest[c]
				c.position = r["pos"]
				c.scale = r["scale"]
				c.pivot_offset = r["pivot"]
		_cam_rest = {}
	add_cleanup(func():
		_cam_users = 0
		restore.call())
	var wobble := func(p: float):
		var k := pow(1.0 - p, 2.0) * amp
		var off := Vector2(sin(p * 97.0) * k, cos(p * 83.0) * k * 0.8)
		var sc: float = 1.0 + 2.4 * k / span
		for c in _cam_rest:
			if is_instance_valid(c):
				var r: Dictionary = _cam_rest[c]
				c.position = (r["pos"] as Vector2) + off
				c.scale = Vector2(sc, sc) * (r["scale"] as Vector2)
	var tw := new_tween()
	tw.tween_method(wobble, 0.0, 1.0, UIStyle.dur(secs))
	tw.tween_callback(func():
		_cam_users = maxi(_cam_users - 1, 0)
		if _cam_users == 0:
			restore.call())


## Full-window colour flash: rises to `peak` alpha, holds, then fades (capped and slowed under reduced motion).
func screen_flash(col: Color, peak: float, hold: float, fade: float, origin: Vector2 = Vector2(-1.0e6, 0.0)) -> void:
	var layer := screen.top_layer()
	# A radial flash from `origin` (global; the window centre by default), never fully opaque.
	var win: Rect2 = screen.get_global_rect()
	var o: Vector2 = win.get_center() if origin.x < -1.0e5 else origin
	var r := RadialTexture.rect(RadialTexture.of([Color(col, 1.0), Color(col, 0.55), Color(col, 0.0)], [0.0, 0.3, 1.0]))
	var rad := win.size.length() * 0.9
	r.size = Vector2(rad, rad) * 2.0
	r.material = FxGfx.additive()
	r.z_index = UiLayers.SCREEN_FLASH
	r.modulate.a = 0.0
	add_node(r, layer)
	r.position = layer.get_global_transform().affine_inverse() * o - r.size / 2.0
	var reduced := UIStyle.reduce_motion
	peak = minf(peak, 0.68)
	var tw := new_tween()
	tw.tween_property(r, "modulate:a", minf(peak, 0.3) if reduced else peak, 0.2 if reduced else UIStyle.dur(0.03))
	tw.tween_interval(UIStyle.dur(hold))
	tw.tween_property(r, "modulate:a", 0.0, UIStyle.dur(fade) * (1.5 if reduced else 1.0)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(free_node.bind(r))


## Screen-space distortion (canvas_fx_shockwave): a refracting ring expanding from `global_c` to
## `max_radius` px over `life` s with a crest push of `strength` px, plus an optional `swirl` (radians at the
## centre, easing out over `life`). It bends the board and the effects under it (it sits just under the
## other overlays). Returns the node (null under reduced motion: no distortion at all).
func distort(global_c: Vector2, max_radius: float, life: float, strength: float, swirl: float = 0.0, glint: Color = Color(1, 1, 1, 0.0)) -> ColorRect:
	if UIStyle.reduce_motion or screen == null:
		return null
	var win: Rect2 = screen.get_global_rect()
	var h := maxf(win.size.y, 1.0)
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = load(SHOCKWAVE_SHADER)
	mat.set_shader_parameter("centre", (global_c - win.position) / win.size)
	mat.set_shader_parameter("aspect", win.size.x / h)
	mat.set_shader_parameter("width", 0.05)
	mat.set_shader_parameter("swirl_radius", max_radius * 0.6 / h)
	mat.set_shader_parameter("glint", glint)
	r.material = mat
	# Over the table and the resting cards, under the card in flight (FX_CARD) and every effect drawing.
	r.z_as_relative = false
	r.z_index = DISTORT_Z
	add_node(r)
	r.position = fx_pos(win.position)
	r.size = win.size
	var tw := new_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): mat.set_shader_parameter("radius", v), 0.0, max_radius / h, UIStyle.dur(life)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("strength", v), strength / h, 0.0, UIStyle.dur(life)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float): mat.set_shader_parameter("width", v), 0.03, 0.09, UIStyle.dur(life))
	if swirl != 0.0:
		tw.tween_method(func(v: float): mat.set_shader_parameter("swirl", v), swirl, 0.0, UIStyle.dur(life)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(free_node.bind(r))
	return r


## A dark radial vignette over the whole window that fades in over `fade_in`, holds `hold` and fades out
## over `fade_out` (all seconds before UIStyle.dur). `strength` is the edge darkness (0..1); `tint` its colour.
func vignette(strength: float, fade_in: float, hold: float, fade_out: float, tint: Color = Color(0.02, 0.0, 0.03)) -> void:
	if screen == null:
		return
	var win: Rect2 = screen.get_global_rect()
	var v := RadialTexture.rect(RadialTexture.of([Color(tint, strength * 0.25), Color(tint, strength * 0.45), Color(tint, strength)],
		[0.0, 0.5, 1.0], 256, 0.55))
	v.z_as_relative = false
	v.z_index = VIGNETTE_Z   # dims the board; the summoned card (FX_CARD) and the effects stay bright
	add_node(v)
	v.position = fx_pos(win.position)
	v.size = win.size
	v.modulate.a = 0.0
	var reduced := UIStyle.reduce_motion
	var tw := new_tween()
	tw.tween_property(v, "modulate:a", 0.6 if reduced else 1.0, UIStyle.dur(fade_in)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(UIStyle.dur(hold))
	tw.tween_property(v, "modulate:a", 0.0, UIStyle.dur(fade_out)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(free_node.bind(v))


## A ghost standing in for a card that was summoned and left the field in the same batch (the board
## already shows its slot empty). `key` is transient_key(p, zone, slot); the destruction takes it back.
func hold_transient(key: String, ghost: CardWidget) -> void:
	_transient[key] = ghost


## Takes (and forgets) the ghost held for `key`, or null.
func take_transient(key: String) -> CardWidget:
	var g = _transient.get(key, null)
	_transient.erase(key)
	return g if g != null and is_instance_valid(g) else null


## The key of a board slot in the transient registry.
static func transient_key(p: int, zone: String, slot: int) -> String:
	return "%d:%s:%d" % [p, zone, slot]


## Runs `fn` after `delay` seconds (at once when the delay is negligible), on a tracked tween.
func _later(delay: float, fn: Callable) -> void:
	if delay <= 0.001:
		fn.call()
		return
	var t := new_tween()
	t.tween_interval(delay)
	t.tween_callback(fn)


## Real seconds per animation second of the current batch: the "fast animations" option (UIStyle.dur)
## and the catch-up speed (`speed`, FxViewQueue.speed_for) together. Every tween made by new_tween() runs
## at this scale; sounds play at normal speed, so a cue timed against an animation uses it (cue_start).
func time_scale() -> float:
	return UIStyle.dur(1.0) / maxf(speed, 0.001)


## When to start a cue so the moment `sync_in_sound` seconds into its file (its peak
## or impact, unscaled: sounds are never sped up or pitched) lands on the animation moment `visual_at`
## seconds (before scaling) from now, at `scale` real seconds per animation second (time_scale). Returns
## (real seconds to wait, seconds into the file to start from): when the scaled moment comes sooner than
## the sync point, the cue starts at once from far enough into its file.
static func cue_start(visual_at: float, sync_in_sound: float, scale: float) -> Vector2:
	var real := visual_at * scale - sync_in_sound
	return Vector2(maxf(real, 0.0), maxf(-real, 0.0))


## Plays `name` at `volume_db` (no pitch jitter) per `cue` (cue_start: real seconds to wait, seconds into
## the file to start from), on a tracked tween so a click (finish_all) cancels a cue still waiting.
func cue_at(sfx_name: String, cue: Vector2, volume_db: float = 0.0) -> void:
	var fire := func() -> void: Sfx.play_from(sfx_name, volume_db, cue.y)
	if cue.x <= 0.001:
		fire.call()
		return
	var t := new_tween()
	t.tween_interval(cue.x * speed)   # the tween runs at `speed`: cue.x real seconds
	t.tween_callback(fire)


## Hides the card in player p's zone slot until its arrival plays (which calls unhide); finish_all() shows it again.
func hide_until_played(p: int, zone: String, slot: int) -> void:
	var it := screen.fx_slot_item(p, zone, slot)
	if it.is_empty():
		return
	var w: CardWidget = it["widget"]
	w.modulate.a = 0.0
	_hidden.append(w)


# ---------------------------------------------------------------- helpers for the components

## A tween on the host screen that finish_all() will kill. It runs at the batch's `speed` and holds the
## queue of waiting views until it ends.
func new_tween() -> Tween:
	var t := screen.create_tween()
	t.set_speed_scale(speed)
	_tweens.append(t)
	return t


## A tween for an effect's tail that may outlive its batch (floating numbers and labels, particles, a
## fading effect arrow): finish_all() kills it, but it never holds the queue of waiting views.
func tail_tween() -> Tween:
	var t := screen.create_tween()
	t.set_speed_scale(speed)
	_tails.append(t)
	return t


## Registers `fn` to run from finish_all() (resets transient widget offsets).
func add_cleanup(fn: Callable) -> void:
	_cleanups.append(fn)


## Registers `fn(obj)` to run from finish_all() while `obj` is still alive. `obj` is held weakly and
## `fn` must not capture it: Godot logs "Lambda capture ... was freed" when a lambda whose captured
## object was freed is called, even if the lambda checks is_instance_valid() itself.
func add_cleanup_on(obj: Object, fn: Callable) -> void:
	var ref: WeakRef = weakref(obj)
	_cleanups.append(func() -> void:
		var o: Object = ref.get_ref()
		if o != null:
			fn.call(o))


## Forgets that `w` was pre-hidden (its arrival effect now owns its alpha).
func unhide(w: CardWidget) -> void:
	_hidden.erase(w)


## Converts a global position into fx_layer coordinates.
func fx_pos(global: Vector2) -> Vector2:
	return screen.fx_layer.get_global_transform().affine_inverse() * global


## Adds an overlay node to `layer` (default: the fx layer); finish_all() frees it.
func add_node(n: Control, layer: Control = null) -> void:
	(layer if layer != null else screen.fx_layer).add_child(n)
	_nodes.append(n)


## Adds a floating number or caption to the fx layer above every struck plate; finish_all() frees it.
func add_text(n: Control) -> void:
	n.z_as_relative = false
	n.z_index = NUMBER_Z
	add_node(n)


## Frees an overlay node added with add_node().
func free_node(n: Node) -> void:
	_nodes.erase(n)
	if is_instance_valid(n):
		n.queue_free()


## Adds `node` (a drawing with a `t` from 0 to 1) to `layer` (default: the fx layer), plays it over `life` s after
## `delay` s, then frees it. A `tail` never holds the next view back.
func play_t(node: Control, life: float, layer: Control = null, tail: bool = false, delay: float = 0.0) -> void:
	add_node(node, layer)
	var tw := tail_tween() if tail else new_tween()
	if delay > 0.0:
		tw.tween_interval(UIStyle.dur(delay))
	tw.tween_property(node, "t", 1.0, UIStyle.dur(life))
	tw.tween_callback(free_node.bind(node))


## The card drawn in the board slot `at` ({p, zone, slot}; a unit zone when it names none), or null when there is none.
func slot_card(at: Dictionary) -> FxPart.SlotCard:
	if at.is_empty() or screen == null:
		return null
	var it := screen.fx_slot_item(int(at.get("p", 0)), String(at.get("zone", "unit")), int(at.get("slot", 0)))
	if it.is_empty() or not it.get("widget") is CardWidget:
		return null
	var c := FxPart.SlotCard.new()
	c.w = it["widget"]
	c.holder = it["holder"]
	return c


## Global rect of the board slot `at`, empty when there is none.
func slot_rect(at: Dictionary) -> Rect2:
	if at.is_empty() or screen == null:
		return Rect2()
	return screen.fx_slot_global_rect(int(at.get("p", 0)), String(at.get("zone", "unit")), int(at.get("slot", 0)))


## Raises the struck `plate` above its own blast for `secs`.
func raise_plate(plate: Control, secs: float) -> void:
	var rest := plate.z_index
	var lower := func(p: Control) -> void: p.z_index = rest
	plate.z_index = STRUCK_PLATE_Z
	add_cleanup_on(plate, lower)
	var ref: WeakRef = weakref(plate)   # the plate can be freed before the tween ends
	var tw := tail_tween()
	tw.tween_interval(UIStyle.dur(secs))
	tw.tween_callback(func() -> void:
		var p: Control = ref.get_ref()
		if p != null:
			lower.call(p))


## Floating outlined label at a global position: pops, rises `rise` px over `life` s and fades.
func float_text(text: String, col: Color, global_pos: Vector2, fs: int, rise: float, life: float, display: bool = true, pop: bool = true) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UIStyle.font_display(700) if display else UIStyle.font_bold())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sz := UIStyle.font_display(700).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	l.size = Vector2(sz.x + 4, fs * 1.4)
	l.pivot_offset = l.size / 2.0
	var p0 := fx_pos(global_pos) - l.size / 2.0
	l.position = p0
	add_text(l)
	var reduced := UIStyle.reduce_motion
	if not reduced and pop:
		l.scale = Vector2(1.3, 1.3)
	var tw := tail_tween()
	if reduced:
		tw.tween_interval(life * 0.7)
		tw.tween_property(l, "modulate:a", 0.0, life * 0.3)
	else:
		tw.set_parallel(true)
		tw.tween_property(l, "scale", Vector2.ONE, UIStyle.dur(0.09))
		tw.tween_property(l, "position:y", p0.y - rise, UIStyle.dur(life)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 0.0, UIStyle.dur(0.25)).set_delay(UIStyle.dur(life - 0.25))
	tw.chain().tween_callback(free_node.bind(l))


## Particle burst of `kind` centred on a global position, animated over `life` s (skipped under reduced motion).
func burst(kind: FxBurst.Kind, global_center: Vector2, col: Color, count: int, radius: float, life: float) -> void:
	if UIStyle.reduce_motion:
		return
	var b := FxBurst.new()
	b.kind = kind
	b.col = col
	b.count = count
	b.radius = radius
	b.size = Vector2(4, 4)
	b.position = fx_pos(global_center)
	play_t(b, life, null, true)


## Puts a slot widget and its holder back to their rest state (no offset, scale, glow or lift).
func reset_widget(w: CardWidget, holder: Control) -> void:
	if is_instance_valid(w):
		w.fx_offset = Vector2.ZERO
		w.position = Vector2.ZERO   # the slot anchor; a hovered card re-applies its lift about it
		w.scale = Vector2.ONE
		w.rotation = 0.0
		w.modulate = Color.WHITE
		w.fx_flash = 0.0
		w.fx_glow = FxCardEffects.NO_GLOW
	if is_instance_valid(holder):
		holder.z_index = 0


## Damped horizontal shake of `node` about its current position (skipped under reduced motion).
func shake(node: Control, amp: float) -> void:
	if UIStyle.reduce_motion:
		return
	var rest := node.position
	add_cleanup_on(node, func(n: Control) -> void: n.position = rest)
	var tw := new_tween()
	for dx in [amp, -amp, amp * 0.6, -amp * 0.3, 0.0]:
		tw.tween_property(node, "position:x", rest.x + dx, UIStyle.dur(0.03))
	var node_ref: WeakRef = weakref(node)   # the node can be freed before the shake ends
	tw.tween_callback(func() -> void:
		var n: Control = node_ref.get_ref()
		if n != null:
			n.position = rest)
