class_name FxFizzle
extends Control
## Owner feedback of 14 Dec 2026 (#23): "a sound effect for an effect being activated but not resolving, i.e. snow
## tiger paladin prevents contracted sweeper, or plan B prevents a battle from resolving ... like a shutdown/fizzle".
## The look of a "fizzle" event (EffectEngine.fizzle_fx) on the card it fizzles on: the card drains to a cold grey
## and recovers, a few sparks gutter out, and a short wisp of grey smoke curls up off it. About LENGTH seconds,
## presentation only and click-through. Under reduce motion: the grey drain only (no smoke, no sparks).
## FxPlayer schedules it (and the "effect_fizzle" cue, Sfx.for_fx) and frees it through finish_all().

## Seconds of the whole look.
const LENGTH := 0.8
## The card's colour at the bottom of the drain (a cold, desaturated grey) and when it is reached (fraction of LENGTH).
const DRAIN := Color(0.4, 0.42, 0.48)
const DRAIN_AT := 0.22
## Smoke: puffs, their rise (fraction of the card height) and colour.
const PUFFS := 10
const RISE_K := 0.95
## Rings that make one wisp's soft edge.
const SMOKE_RINGS := 4
const SMOKE := Color(0.6, 0.61, 0.66)
## Sparks that gutter out in the first part of the look (fraction of LENGTH).
const SPARKS := 6
const SPARK_END := 0.45
const SPARK := Color(1.0, 0.86, 0.55)

## Animation progress 0 -> 1; redraws on every change.
var t: float = 0.0: set = _set_t
## Size of the card the look sits on (the node is placed over it).
var card_size := Vector2(100, 140)
var _seeds: Array[float] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in PUFFS * 3 + SPARKS * 2:
		_seeds.append(randf())


func _set_t(v: float) -> void:
	t = v
	queue_redraw()


## Plays the fizzle look on the board card at `at` ({"p", "zone", "slot"}) through FxPlayer `fx`. Nothing when the
## slot is empty or not on screen.
static func play(fx: FxPlayer, at: Dictionary) -> void:
	if at.is_empty() or fx.screen == null:
		return
	var it: Dictionary = fx.screen.fx_slot_item(int(at.get("p", 0)), String(at.get("zone", "unit")), int(at.get("slot", 0)))
	if it.is_empty():
		return
	var w: CardWidget = it["widget"]
	if not w.visible:
		return
	# The drain: the card loses its colour, then comes back.
	# Colour channels only: the card's alpha may belong to another effect running on it.
	fx.add_cleanup_on(w, func(c: CardWidget) -> void:
		c.modulate = Color(1, 1, 1, c.modulate.a)
		c.fx_glow = FxCardEffects.NO_GLOW)
	w.fx_glow = Color(SMOKE, 0.55)
	var glow := fx.new_tween()
	glow.tween_property(w, "fx_glow", Color(SMOKE, 0.0), UIStyle.dur(LENGTH * 0.6))
	var drain := fx.new_tween().set_parallel(true)
	for pair in [["r", DRAIN.r], ["g", DRAIN.g], ["b", DRAIN.b]]:
		var ch: String = pair[0]
		var down: float = pair[1]
		drain.tween_property(w, "modulate:" + ch, down, UIStyle.dur(LENGTH * DRAIN_AT)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		drain.tween_property(w, "modulate:" + ch, 1.0, UIStyle.dur(LENGTH * (1.0 - DRAIN_AT))).set_delay(UIStyle.dur(LENGTH * DRAIN_AT)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if UIStyle.reduce_motion:
		return
	var rect := w.get_global_rect()
	var art := FxFizzle.new()
	art.card_size = rect.size
	var a := fx.fx_pos(rect.position)
	art.position = a
	art.size = fx.fx_pos(rect.end) - a
	art.z_as_relative = false
	art.z_index = UiLayers.FX
	fx.add_node(art)
	var tw := fx.tail_tween()
	tw.tween_property(art, "t", 1.0, UIStyle.dur(LENGTH))
	tw.tween_callback(fx.free_node.bind(art))


func _draw() -> void:
	var sz := size
	var centre := Vector2(sz.x * 0.5, sz.y * 0.42)
	var base := minf(sz.x, sz.y)
	# Sparks: short streaks falling inward and dimming to nothing (the effect losing its power).
	var ks := clampf(t / SPARK_END, 0.0, 1.0)
	if ks < 1.0:
		for i in SPARKS:
			var ang := TAU * float(i) / float(SPARKS) + _seeds[PUFFS * 3 + i] * 0.8
			var dir := Vector2(cos(ang), sin(ang))
			var r0 := base * (0.5 - 0.26 * ks)
			var p0 := centre + dir * r0 + Vector2(0, ks * ks * base * 0.12)
			var p1 := p0 - dir * base * 0.09 * (1.0 - ks)
			var col := SPARK.lerp(Color(0.45, 0.45, 0.5), ks)
			draw_line(p0, p1, Color(col, 0.9 * (1.0 - ks)), 2.2 * (1.0 - ks) + 0.6, true)
	# Smoke: soft grey wisps that rise from the card's middle past its top edge, swaying and swelling as they fade.
	for i in PUFFS:
		var delay := _seeds[i] * 0.35
		var k := clampf((t - delay) / (1.0 - delay), 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var e := 1.0 - pow(1.0 - k, 2.0)
		var sx := (_seeds[PUFFS + i] - 0.5) * sz.x * 0.6
		var drift := sin(k * PI * 1.6 + _seeds[PUFFS * 2 + i] * TAU) * base * 0.12
		var p := Vector2(centre.x + sx * (0.5 + 0.5 * e) + drift, centre.y + base * 0.1 - e * base * RISE_K)
		var r := base * (0.06 + 0.13 * e)
		var alpha := 0.4 * sin(k * PI) * (0.6 + 0.4 * _seeds[PUFFS * 2 + i])
		# A soft edge from stacked rings (no hard disc), lighter at the core.
		for j in SMOKE_RINGS:
			var q := float(j) / float(SMOKE_RINGS)
			draw_circle(p, r * (1.6 - q), Color(SMOKE.lightened(0.2 * q), alpha * 0.32), true, -1.0, true)
