class_name FxSummon
extends FxPart
## Fusion / Arcane / Spirit summon set pieces. Each one is a staged
## sequence (Fusion and Arcane about 3 s, Spirit 2.3 s, each with a long build) with its own look and sound:
##   anticipation: the board dims under a vignette, the materials are drawn in (Fusion: they spiral into
##                 a vortex that twists the board; Arcane: a rune circle inscribes itself and the runes are
##                 drawn out of the tributed units as they burn away; Spirit: the spent materials rise as
##                 spectral shards and assemble into a crystalline lattice) while a charge gathers;
##   climax:       a flash, a refracting shockwave, a camera shake, light rays and particles (Arcane: a
##                 pillar of light; Spirit: the lattice bursts; Fusion: the core implodes and explodes);
##   resolution:   the card drops into its slot with a squash-and-stretch slam, dust and a fading glow.
## Reduced motion plays a calm variant (no shake, distortion, particles or flight: fades and glows).
##
## Presentation only. Everything is created through FxPlayer, so finish_all() snaps it away and
## the board shows its real state. FxBatchPlanner schedules it and holds the rest of the batch for
## length_for(kind), so the events after the summon (its triggers, a trap) wait for the landing.

## Seconds of each set piece and of its climax (before UIStyle.dur). Arcane's and Spirit's climax is on
## the impact of their one long cue (SOUND_FULL, measured on the mastered files: Arcane 1.95 s, Spirit 1.40 s). Fusion's
## build lasts about as long as theirs, and its resolution as long as its impact cue rings.
const LEN := {"fusion": 2.97, "arcane": 2.97, "spirit": 2.33}
const CLIMAX := {"fusion": 1.45, "arcane": 1.95, "spirit": 1.4}
## The charge cue's crest (s into fusion_vortex.wav, 1.22 s long, measured as the centre of its loudest 50 ms; design/audio/sfx-timing-2026-12-07.md).
## charge_cue() starts it CLIMAX - CHARGE_PEAK into the build so the crest meets the impact, then it lets go
## under fusion_impact.
const CHARGE_PEAK := {"fusion": 0.93}
## A Fusion's build also plays fusion_buildup.wav (BUILDUP_LEN s) from its first moment, so it ends on the climax under
## the charge cue's crest.
const SOUND_BUILDUP := {"fusion": "fusion_buildup"}
const BUILDUP_LEN := 1.41
## Spiral turns of a Fusion material per second of its spiral (never fewer than 1.15 turns in all).
const SPIRAL_TURNS_PER_S := 1.25
## Seconds of the calm (reduced motion) variant.
const CALM_LEN := 0.75
## The resolution (before UIStyle.dur): at the climax the card appears high above its slot and fades in
## over FADE_IN, waits DROP_DELAY, falls for DROP_TIME and slams down (land_time), squashes (SQUASH),
## stretches (STRETCH) and settles (SETTLE) while its flash (FLASH_FADE) and glow (glow_fade) fade.
const FADE_IN := 0.05
const DROP_DELAY := 0.04
const DROP_TIME := 0.16
const SQUASH := 0.05
const STRETCH := 0.09
const SETTLE := 0.16
const FLASH_FADE := 0.22
## The longest the landed card's glow takes to fade; glow_fade() shortens it to end within LEN.
const GLOW_FADE := 0.7
## The vignette: fades in over VIGNETTE_IN, holds until VIGNETTE_PAST after the climax, then fades out
## over at most VIGNETTE_OUT (vignette_out() shortens it to end within LEN).
const VIGNETTE_IN := 0.28
const VIGNETTE_PAST := 0.15
const VIGNETTE_OUT := 0.6
## The climax blast's longest life (blast_life() shortens it to end within LEN).
const BLAST_LIFE := 1.05
## Sounds: the anticipation layer, the climax hit and the landing slam.
const SOUND_CHARGE := {"fusion": "fusion_vortex", "arcane": "arcane_choir", "spirit": "spirit_shimmer"}
const SOUND_CLIMAX := {"fusion": "fusion_impact", "arcane": "arcane_impact", "spirit": "spirit_impact"}
## Kinds with one long cue (build, impact on CLIMAX, a tail that rings on after the
## landing) played from the start instead of the charge and climax layers. The calm variant keeps the
## short climax cue.
const SOUND_FULL := {"arcane": "arcane_full", "spirit": "spirit_full"}
const SOUND_SLAM := "card_slam"
const DUST := Color("d8c7a0")
## Set-piece colours per kind, [main, accent], keeping the category themes (G9, 7 Dec 2026: Fusion purple,
## Arcane blue): Fusion violet and orchid, Arcane royal blue with gold light, Spirit spectral silver-cyan (the
## Spirit category grey would read flat).
const PALETTE := {
	"fusion": [Color("a35cff"), Color("e08bff")],
	"arcane": [Color("7fd8ff"), Color("ffcf6b")],
	"spirit": [Color("46b4ff"), Color("bfe6ff")],
}


## The main colour of the set piece of `kind`.
static func color_of(kind: String) -> Color:
	return (PALETTE.get(kind, PALETTE["fusion"]) as Array)[0]


## The accent colour of the set piece of `kind`.
static func accent_of(kind: String) -> Color:
	return (PALETTE.get(kind, PALETTE["fusion"]) as Array)[1]


## Seconds the set piece of `kind` holds the rest of its batch (reduced motion: the calm variant).
static func length_for(kind: String) -> float:
	if UIStyle.reduce_motion:
		return CALM_LEN
	return float(LEN.get(kind, 1.7))


## The build-up layer of `kind` at `scale` (FxPlayer.cue_start): its end on the climax, the file's start skipped when
## the build is shorter than it (sped up). Vector2.ZERO for a kind without one.
static func buildup_cue(kind: String, scale: float = 1.0) -> Vector2:
	if not SOUND_BUILDUP.has(kind):
		return Vector2.ZERO
	return FxPlayer.cue_start(float(CLIMAX.get(kind, 0.8)), BUILDUP_LEN, scale)


## The charge cue of `kind` at `scale` (FxPlayer.cue_start): (real seconds to wait, seconds into the cue to start from),
## its peak on the climax. Kinds without a timed charge cue start it at once from its beginning.
static func charge_cue(kind: String, scale: float = 1.0) -> Vector2:
	if not CHARGE_PEAK.has(kind):
		return Vector2.ZERO
	return FxPlayer.cue_start(float(CLIMAX.get(kind, 0.8)), float(CHARGE_PEAK[kind]), scale)


## The one long cue of a SOUND_FULL kind at `scale` (FxPlayer.cue_start): its impact sits CLIMAX seconds
## into the file, so when the animation is sped up the cue starts that much further in and its impact still
## lands on the visual climax (the sound is never pitched).
static func full_cue(kind: String, scale: float = 1.0) -> Vector2:
	var climax := float(CLIMAX.get(kind, 0.8))
	return FxPlayer.cue_start(climax, climax, scale)


## Seconds (before UIStyle.dur) from the start to the slam of the landing card (and its card_slam cue):
## the card fades in at the climax, waits, then falls.
static func land_time(kind: String) -> float:
	return float(CLIMAX.get(kind, 0.8)) + FADE_IN + DROP_DELAY + DROP_TIME


## Seconds the landed card's glow takes to fade (the last of the resolution): GLOW_FADE, shortened so the
## resolution ends within LEN,
## never shorter than the settle itself.
static func glow_fade(kind: String) -> float:
	var room := float(LEN.get(kind, 1.7)) - (land_time(kind) + SQUASH + STRETCH)
	return clampf(room, maxf(SETTLE, FLASH_FADE), GLOW_FADE)


## Seconds the vignette takes to fade out: VIGNETTE_OUT, shortened to end within LEN.
static func vignette_out(kind: String) -> float:
	var room := float(LEN.get(kind, 1.7)) - (VIGNETTE_IN + float(CLIMAX.get(kind, 0.8)) + VIGNETTE_PAST)
	return clampf(room, 0.2, VIGNETTE_OUT)


## Seconds the climax blast lives: BLAST_LIFE, shortened to end within LEN.
static func blast_life(kind: String) -> float:
	return clampf(float(LEN.get(kind, 1.7)) - float(CLIMAX.get(kind, 0.8)), 0.4, BLAST_LIFE)


## Plays the set piece of `kind` for the unit special-summoned into player `p`'s unit `slot`.
## `mats` are the material events of the summon (FxPileEffects.material shapes), `summon_e` the summon
## event (its `id` draws a ghost when the unit has already left the field again), `prev_mv` the view
## before the batch.
func play(kind: String, p: int, slot: int, mats: Array, summon_e: Dictionary, prev_mv: Dictionary) -> void:
	var screen := _fx.screen
	var c := _fx.slot_card({"p": p, "slot": slot})
	if c == null:
		return
	var rect: Rect2 = screen.fx_slot_global_rect(p, "unit", slot)
	var centre := rect.get_center()
	var col := color_of(kind)
	var target := _landing_target(c, p, slot, summon_e)
	var reduced := UIStyle.reduce_motion
	if reduced:
		_calm(kind, mats, target, centre, col, prev_mv)
		return
	var life := float(LEN.get(kind, 1.7))
	var climax := float(CLIMAX.get(kind, 0.8))
	var win: Rect2 = screen.get_global_rect()
	var reach := clampf(minf(win.size.x, win.size.y) * 0.22, 140.0, 250.0)
	# Each cue's sync point (the full cue's impact, the charge cue's peak) lands on
	# the climax at the batch's time scale (fast animations, catch-up speed); the sound keeps its speed.
	if SOUND_FULL.has(kind):
		_fx.cue_at(String(SOUND_FULL[kind]), full_cue(kind, _fx.time_scale()), 0.0)
	else:
		_fx.cue_at(String(SOUND_CHARGE[kind]), charge_cue(kind, _fx.time_scale()), -2.0)
		if SOUND_BUILDUP.has(kind):
			_fx.cue_at(String(SOUND_BUILDUP[kind]), buildup_cue(kind, _fx.time_scale()), -1.0)
	_fx.vignette(0.78, VIGNETTE_IN, climax + VIGNETTE_PAST, vignette_out(kind))
	# The drawn magic: on the table, under the card in flight.
	var art := FxSummonArt.new()
	art.kind = kind
	art.col = col
	art.col2 = accent_of(kind)
	art.radius = reach
	art.life = life
	art.climax = climax
	art.position = _fx.fx_pos(centre)
	art.z_as_relative = false
	art.z_index = FxPlayer.DISTORT_Z + 2
	var srcs := PackedVector2Array()
	for m in mats:
		srcs.append(_origin_of(m, p) - centre)
	art.sources = srcs
	_fx.play_t(art, life)
	# The materials.
	for i in mats.size():
		var m: Dictionary = mats[i]
		match kind:
			"fusion": _spiral_in(m, p, centre, col, climax - 0.08, float(i) * 0.05, prev_mv)
			"arcane": _burn_away(m, p, col, climax, float(i) * 0.06, prev_mv)
			_: _shatter_up(m, p, col, float(i) * 0.05, prev_mv)
	if kind == "fusion":
		# The vortex twists the board around the slot while it winds up, then lets go at the climax.
		var sw := _fx.new_tween()
		sw.tween_interval(UIStyle.dur(0.1))
		sw.tween_callback(func(): _fx.distort(centre, reach * 1.6, climax - 0.1, 0.0, 2.6))
	# Climax and landing.
	var tc := _fx.new_tween()
	tc.tween_interval(UIStyle.dur(climax))
	tc.tween_callback(_climax.bind(kind, centre, col, reach))
	_land(kind, target, centre, rect, col, reach)


## The widget the summoned card lands as: the real slot widget, or a ghost of the summoned card when
## the unit already left the field in this batch; the ghost then waits for its destruction.
func _landing_target(c: SlotCard, p: int, slot: int, summon_e: Dictionary) -> Dictionary:
	var w := c.w
	var holder := c.holder
	if w.visible:
		_fx.unhide(w)
		w.modulate.a = 0.0
		_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
		return {"w": w, "holder": holder, "ghost": false}
	var g := _fx.piles.summon_ghost(p, slot, summon_e)
	if g == null:
		return {}
	g.modulate.a = 0.0
	return {"w": g, "holder": null, "ghost": true}


## A material's card ghost (identity rule of FxPileEffects.ghost_view), placed centred on `at_g`.
func _mat_ghost(m: Dictionary, prev_mv: Dictionary, at_g: Vector2) -> CardWidget:
	var g := CardWidget.new()
	g.auto_hover = false
	g.setup(_fx.piles.ghost_view(m, prev_mv), "board")
	g.back_id = _fx.back_of(int(m.get("p", 0)))   # a face-down material shows its owner's back
	var sz := fit_field(g, _fx.screen.field_scale())
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.pivot_offset = sz / 2.0
	g.position = _fx.fx_pos(at_g - sz / 2.0)
	_fx.add_node(g)
	return g


## The mote that carries a consumed material on to the pile it really went to (Spent or Exhaust).
func _to_pile(m: Dictionary, p: int, from_g: Vector2, col: Color) -> void:
	var dest := String(m.get("to", "spent"))
	var mote := FxPileEffects.VOID if dest == "exhaust" else col
	_mote_to(from_g, _anchor(p, dest), mote, 10.0, 0.4, mote.lightened(0.25))


## Fusion: the material lifts, glows, then spirals into the vortex (shrinking, spinning) and is consumed.
func _spiral_in(m: Dictionary, p: int, centre: Vector2, col: Color, secs: float, delay: float, prev_mv: Dictionary) -> void:
	var origin := _origin_of(m, p)
	var g := _mat_ghost(m, prev_mv, origin)
	g.fx_glow = Color(col, 0.0)
	var arm := origin - centre
	var turns := maxf(1.15, SPIRAL_TURNS_PER_S * maxf(secs - delay - 0.12, 0.2)) + 0.2 * float(int(delay * 100.0) % 3)
	var path := func(k: float) -> void:
		if not is_instance_valid(g):
			return
		var e := FxMath.ease_in(k, 1.35)
		var ang := e * TAU * turns
		var rad := arm.rotated(ang) * (1.0 - e)
		var pos := centre + Vector2(rad.x, rad.y * (0.62 + 0.38 * (1.0 - e)))
		g.position = _fx.fx_pos(pos - g.size / 2.0)
		var sc := lerpf(1.05, 0.2, e)
		g.scale = Vector2(sc, sc)
		g.rotation = e * 5.5
		g.modulate.a = 1.0 - FxMath.ease_in((k - 0.8) / 0.2, 2.0)
	var tw := _fx.new_tween()
	tw.tween_interval(UIStyle.dur(delay))
	tw.tween_property(g, "fx_glow", Color(col, 0.95), UIStyle.dur(0.12))
	tw.parallel().tween_property(g, "scale", Vector2(1.08, 1.08), UIStyle.dur(0.12)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(path, 0.0, 1.0, UIStyle.dur(maxf(secs - delay - 0.12, 0.2)))
	tw.tween_callback(func():
		_fx.burst(FxBurst.Kind.SPARK, centre, col.lightened(0.4), 10, 46.0, 0.3)
		_to_pile(m, p, centre, col)
		_fx.free_node(g))


## Arcane: the tributed card stands, trembles and burns away in the kind colour while its runes are drawn
## out into the circle (FxSummonArt draws them flying from this card).
func _burn_away(m: Dictionary, p: int, col: Color, climax: float, delay: float, prev_mv: Dictionary) -> void:
	var origin := _origin_of(m, p)
	var from_hand := String(m.get("from", "")) == "hand"
	var g := _mat_ghost(m, prev_mv, origin)
	var base := g.position
	g.fx_glow = Color(col, 0.0)
	var mat := FxPileEffects.burn_material(g, accent_of("arcane"), Color(0.12, 0.03, 0.18), Color(1.0, 0.97, 0.9))
	FxPileEffects.burn_step(0.0, g, mat)
	var lift := Vector2(0, -60.0 if from_hand else -14.0)
	var tw := _fx.new_tween()
	tw.tween_interval(UIStyle.dur(delay))
	tw.tween_property(g, "fx_glow", Color(col, 1.0), UIStyle.dur(0.15))
	tw.parallel().tween_property(g, "position", base + lift, UIStyle.dur(0.3)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(k: float):
		if is_instance_valid(g):
			g.rotation = sin(k * TAU * 5.0) * 0.035 * (1.0 - k), 0.0, 1.0, UIStyle.dur(0.4))
	tw.tween_method(FxPileEffects.burn_step.bind(g, mat), 0.0, 1.0, UIStyle.dur(maxf(climax - delay - 0.4, 0.25))).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(g, "scale", Vector2(0.92, 0.92), UIStyle.dur(maxf(climax - delay - 0.4, 0.25)))
	tw.tween_callback(func():
		_fx.burst(FxBurst.Kind.EMBER, origin + lift, col.lightened(0.2), 14, 60.0, 0.6)
		_to_pile(m, p, origin + lift, col)
		_fx.free_node(g))


## Spirit: the spent card rises spectral and pale from its pile and shatters into shards (FxSummonArt
## flies the shards on into the lattice).
func _shatter_up(m: Dictionary, p: int, col: Color, delay: float, prev_mv: Dictionary) -> void:
	var origin := _origin_of(m, p)
	var g := _mat_ghost(m, prev_mv, origin)
	var base := g.position
	g.scale = Vector2(0.55, 0.55)
	g.modulate = Color(0.75, 0.95, 1.0, 0.0)
	g.fx_glow = Color(col, 0.9)
	var mat := FxGfx.dissolve(col.lightened(0.45))
	g.material = mat
	var tw := _fx.new_tween()
	tw.tween_interval(UIStyle.dur(delay))
	tw.tween_property(g, "modulate:a", 0.85, UIStyle.dur(0.1))
	tw.parallel().tween_property(g, "position", base + Vector2(0, -50.0), UIStyle.dur(0.22)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(g, "scale", Vector2(0.75, 0.75), UIStyle.dur(0.22))
	tw.tween_callback(func(): _fx.burst(FxBurst.Kind.SPARK, origin + Vector2(0, -50.0), col.lightened(0.5), 12, 50.0, 0.3))
	tw.tween_method(FxGfx.set_dissolve.bind(mat), 0.0, 1.0, UIStyle.dur(0.2))
	tw.tween_callback(func():
		_to_pile(m, p, origin + Vector2(0, -50.0), col)
		_fx.free_node(g))


## The climax: flash, refracting shockwave, light rays, particles and a camera shake, per kind.
func _climax(kind: String, centre: Vector2, col: Color, reach: float) -> void:
	if not SOUND_FULL.has(kind):
		Sfx.play(String(SOUND_CLIMAX[kind]), 0.0, 0.0)   # a full-cue kind's impact is already in its cue
	var acc := accent_of(kind)
	_fx.screen_flash(col.lerp(Color.WHITE, 0.35), 0.34, 0.02, 0.25, centre)
	_fx.distort(centre, reach * 2.8, 0.8, 30.0, 0.0, Color(acc, 0.14))
	_fx.camera_shake(13.0, 0.5)
	# Each climax has its own blast: Fusion's rings and streaks, Arcane's rays, Spirit's sharp final burst.
	var look: FxBlast.Look = {"fusion": FxBlast.Look.HIT, "arcane": FxBlast.Look.BLAST, "spirit": FxBlast.Look.FINAL}.get(kind, FxBlast.Look.HIT)
	var blast_r: float = reach * {"fusion": 0.85, "arcane": 0.55, "spirit": 0.6}.get(kind, 0.7)
	_blast(look, centre, acc if kind == "arcane" else col, blast_r, blast_life(kind))
	_fx.burst(FxBurst.Kind.SPARK, centre, acc.lightened(0.2), 32, reach * 1.1, 0.7)
	match kind:
		"arcane":
			_fx.burst(FxBurst.Kind.EMBER, centre, acc, 36, reach * 0.9, 1.2)
			_rune_ring(col, reach * 1.2, centre, 0.8)
		"spirit":
			_fx.burst(FxBurst.Kind.SPARK, centre, Color(0.85, 0.97, 1.0), 24, reach * 1.7, 0.55)
			_sigil("spirit", col, reach * 1.1, centre, 0.75)
		_:
			_fx.burst(FxBurst.Kind.EMBER, centre, acc.lightened(0.2), 28, reach * 0.8, 1.0)
			_sigil("fusion", acc, reach * 1.3, centre, 0.6)


## The resolution: the card appears at the climax high above its slot, falls, slams down with a
## squash-and-stretch, dust and a small shake, and its glow fades.
func _land(kind: String, target: Dictionary, centre: Vector2, rect: Rect2, col: Color, reach: float) -> void:
	if target.is_empty():
		return
	var climax := float(CLIMAX.get(kind, 0.8))
	var w: CardWidget = target["w"]
	var holder = target["holder"]
	if holder != null:   # a ghost already turns about its middle
		w.pivot_offset = w.size / 2.0
		(holder as Control).z_index = UiLayers.FX_CARD_FRONT
	var high := Vector2(0, -reach * 0.85)
	var tw := _fx.new_tween()
	tw.tween_interval(UIStyle.dur(climax))
	tw.tween_callback(func():
		if not is_instance_valid(w):
			return
		w.fx_offset = high
		w.scale = Vector2(1.5, 1.5)
		w.fx_flash = 1.0
		w.fx_glow = Color(col, 1.0))
	tw.tween_property(w, "modulate:a", 1.0, UIStyle.dur(FADE_IN))
	tw.tween_interval(UIStyle.dur(DROP_DELAY))
	tw.tween_property(w, "fx_offset", Vector2.ZERO, UIStyle.dur(DROP_TIME)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(w, "scale", Vector2(1.05, 1.05), UIStyle.dur(DROP_TIME)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(w, "fx_flash", 0.35, UIStyle.dur(DROP_TIME))
	tw.tween_callback(func():
		Sfx.play(SOUND_SLAM, 0.0, 0.03)
		_fx.burst(FxBurst.Kind.DUST, Vector2(centre.x, rect.end.y - 4.0), DUST, 16, rect.size.x * 0.95, 0.55)
		_fx.burst(FxBurst.Kind.DUST, centre, DUST.lightened(0.2), 10, rect.size.x * 0.7, 0.45)
		_fx.burst(FxBurst.Kind.SPARK, centre, col.lightened(0.45), 14, rect.size.length() * 0.7, 0.4)
		_fx.camera_shake(6.0, 0.25))
	# Squash on impact, stretch on the rebound, settle.
	tw.tween_property(w, "scale", Vector2(1.16, 0.82), UIStyle.dur(SQUASH)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2(0.94, 1.07), UIStyle.dur(STRETCH)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(SETTLE)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(w, "fx_flash", 0.0, UIStyle.dur(FLASH_FADE))
	tw.parallel().tween_property(w, "fx_glow", Color(col, 0.0), UIStyle.dur(glow_fade(kind))).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if not bool(target["ghost"]):
		tw.tween_callback(_fx.reset_widget.bind(w, holder))


## Reduced motion: the materials fade where they are, a soft glow of the kind colour fills the slot and
## the card fades in under it. No flight, shake, flash beyond 0.3, distortion or particles.
func _calm(kind: String, mats: Array, target: Dictionary, centre: Vector2, col: Color, prev_mv: Dictionary) -> void:
	Sfx.play(String(SOUND_CLIMAX[kind]), -3.0, 0.0)
	for m in mats:
		var g := _mat_ghost(m, prev_mv, _origin_of(m, int(m.get("p", 0))))
		g.fx_glow = Color(col, 0.8)
		var tg := _fx.new_tween()
		tg.tween_property(g, "modulate:a", 0.0, CALM_LEN * 0.5)
		tg.tween_callback(_fx.free_node.bind(g))
	var sg := FxSigil.new()
	sg.kind = "mote"
	sg.col = col
	sg.radius = 70.0
	sg.position = _fx.fx_pos(centre)
	sg.modulate.a = 0.0
	_fx.add_node(sg)
	var ts := _fx.new_tween()
	ts.tween_property(sg, "modulate:a", 0.6, CALM_LEN * 0.35)
	ts.tween_property(sg, "modulate:a", 0.0, CALM_LEN * 0.5)
	ts.tween_callback(_fx.free_node.bind(sg))
	if target.is_empty():
		return
	var w: CardWidget = target["w"]
	w.fx_glow = Color(col, 0.9)
	var tw := _fx.new_tween()
	tw.tween_interval(CALM_LEN * 0.3)
	tw.tween_property(w, "modulate:a", 1.0, CALM_LEN * 0.3)
	tw.tween_property(w, "fx_glow", Color(col, 0.0), CALM_LEN * 0.4)
	if not bool(target["ghost"]):
		tw.tween_callback(_fx.reset_widget.bind(w, target["holder"]))
