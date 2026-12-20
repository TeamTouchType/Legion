class_name FxCardEffects
extends FxPart
## Effects that animate a card in a board slot: arrive (summon / play), attack, destroy ghost,
## status gain, stat change, stance change and effect trigger. Each handler is bound into the
## FxPlayer schedule; everything transient is undone by FxPlayer.finish_all() through the
## cleanups registered here.

## Glow colour meaning "no glow".
const NO_GLOW := Color(1, 1, 1, 0)
## Dust puff at a card's foot when it lands.
const DUST_COLOR := Color("c8b896")
## Sparks of an ordinary hit, and the colours of a turn to Defense and to Attack.
const HIT_SPARK := Color("ffe08a")
const TO_DEFENSE := Color("8ec5ff")
const TO_ATTACK := Color("ff9a7a")
## Effect-target arrow: seconds fading in, shown (long enough to be noticed), then fading out.
const EFFECT_ARROW_IN := 0.12
const EFFECT_ARROW_HOLD := 1.4
const EFFECT_ARROW_FADE := 0.45
## Seconds (before UIStyle.dur) the targeting arrow of a stat change shows before the card's glow starts
## (FxPlayer schedules the glow, and its buff / debuff cue, this long after the arrow).
const STAT_ARROW_LEAD := 0.35
## Unit attack (before UIStyle.dur): wind-up, lunge to the impact, the beat on the target, the return.
const ATTACK_WIND := 0.08
const ATTACK_LUNGE := 0.11
const ATTACK_HOLD := 0.04
const ATTACK_RETURN := 0.13
## A unit moving zone (Nimble) slides from its old zone to its new one over MOVE_S (before UIStyle.dur), lifted a little
## and glowing in Nimble's colour; reduced motion: the glow alone.
const MOVE_S := 0.45
const MOVE_GLOW := Color("6ff0e0")
## Seconds (before UIStyle.dur) an arriving card (summon, play, and the ghost of a summon already gone) flies from the
## hand to its slot and lands (its dust puff and glow).
const ARRIVE_FLY := 0.22
## The hit of each arrival cue (s into its file; design/audio/sfx-timing-2026-12-07.md), which FxPlayer
## lands on the card's landing: summon's deep thump at its loudest 50 ms (the 0.18 s peak, not the 0.07 s
## slap), card_play's snap and tap and card_set's muffled thud at their loudest 5 ms.
const ARRIVE_HIT := {"summon": 0.18, "card_play": 0.10, "card_set": 0.02}


## Seconds (before UIStyle.dur) from the start of an arrival to the card's landing. Reduced motion: the
## card is there at once (it only fades in).
static func arrive_land_at() -> float:
	return 0.0 if UIStyle.reduce_motion else ARRIVE_FLY


## Arrival cue `snd` at `scale` real seconds per animation second (FxPlayer.cue_start): its hit
## (ARRIVE_HIT) lands on the card's landing; when the landing comes sooner it starts further in.
static func arrive_cue(snd: String, scale: float) -> Vector2:
	return FxPlayer.cue_start(arrive_land_at(), float(ARRIVE_HIT.get(snd, 0.0)), scale)


## Seconds (before UIStyle.dur) from the start of a unit attack to its impact on the target (the hit
## flash and shake): FxPlayer plays the impact / block cue then. Reduced motion: the impact is at once.
static func attack_impact_at() -> float:
	return 0.0 if UIStyle.reduce_motion else ATTACK_WIND + ATTACK_LUNGE


## Move event `from` -> `at` ({p, zone, slot}): the card now in `at` slides there from `from`'s zone.
func move(from: Dictionary, at: Dictionary) -> void:
	var c := _fx.slot_card(at)
	if c == null:
		return
	var w := c.w
	var holder := c.holder
	_fx.unhide(w)
	_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
	if UIStyle.reduce_motion:
		_glow_once(c, MOVE_GLOW, 0.75, 0.3)
		return
	w.fx_glow = Color(MOVE_GLOW, 0.75)
	var old_c := _fx.slot_rect(from).get_center()
	var new_c := holder.get_global_rect().get_center()
	w.fx_offset = old_c - new_c
	holder.z_index = UiLayers.FX_CARD
	var tw := _fx.new_tween()
	tw.set_parallel(true)
	tw.tween_property(w, "fx_offset", Vector2.ZERO, UIStyle.dur(MOVE_S)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(w, "scale", Vector2(1.06, 1.06), UIStyle.dur(MOVE_S * 0.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(MOVE_S * 0.5)).set_delay(UIStyle.dur(MOVE_S * 0.5)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_property(w, "fx_glow", Color(MOVE_GLOW, 0.0), UIStyle.dur(0.2))
	tw.chain().tween_callback(_fx.reset_widget.bind(w, holder))


## A card arrives in its slot from the owner's hand anchor (summon / play).
func arrive(p: int, zone: String, slot: int) -> void:
	var c := _fx.slot_card({"p": p, "zone": zone, "slot": slot})
	if c == null:
		return
	var w := c.w
	var holder := c.holder
	_fx.unhide(w)
	var rect: Rect2 = holder.get_global_rect()
	_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
	if UIStyle.reduce_motion:
		w.modulate.a = 0.0
		var quick := _fx.new_tween()
		quick.tween_property(w, "modulate:a", 1.0, 0.08)
		quick.tween_callback(_fx.reset_widget.bind(w, holder))
		return
	var origin: Vector2 = _fx.screen.hand_anchor(p)
	w.fx_offset = origin - rect.get_center()
	w.scale = Vector2(1.18, 1.18)
	w.modulate.a = 0.0
	holder.z_index = UiLayers.FX_CARD
	var tw := _fx.new_tween()
	tw.set_parallel(true)
	tw.tween_property(w, "modulate:a", 1.0, UIStyle.dur(0.08))
	tw.tween_property(w, "fx_offset", Vector2.ZERO, UIStyle.dur(ARRIVE_FLY)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(ARRIVE_FLY)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		_dust_puff(Vector2(rect.get_center().x, rect.end.y - 6))
		w.fx_glow = Color(UIStyle.GOLD_HI, 0.7))
	tw.chain().tween_property(w, "scale", Vector2(0.94, 0.94), UIStyle.dur(0.05))
	tw.chain().tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.05))
	tw.parallel().tween_property(w, "fx_glow", Color(UIStyle.GOLD_HI, 0.0), UIStyle.dur(0.15))
	tw.chain().tween_callback(_fx.reset_widget.bind(w, holder))


## Attack event `e`: wind-up, lunge, impact on the target (card flash + shake or player-plate pulse), return.
func attack(e: Dictionary) -> void:
	var c := _fx.slot_card(e["from"])
	if c == null:
		return
	var w := c.w
	var holder := c.holder
	var start_c := holder.get_global_rect().get_center()
	var dir := _target_centre(e["to"]) - start_c
	var impact := _attack_lands.bind(e["to"], start_c + dir * (0.55 if e["to"].get("direct", false) else 0.6))
	_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
	if UIStyle.reduce_motion:
		w.fx_glow = Color(UIStyle.TARGET, 0.8)
		var quick := _fx.new_tween()
		quick.tween_callback(impact)
		quick.tween_property(w, "fx_glow", Color(UIStyle.TARGET, 0.0), 0.15)
		quick.tween_callback(_fx.reset_widget.bind(w, holder))
		return
	var wind := -dir.normalized() * 8.0
	var lunge := dir * 0.6
	holder.z_index = UiLayers.FX_CARD_FRONT
	var tw := _fx.new_tween()
	tw.tween_property(w, "fx_offset", wind, UIStyle.dur(ATTACK_WIND)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "fx_offset", lunge, UIStyle.dur(ATTACK_LUNGE)).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	tw.tween_callback(impact)   # at attack_impact_at()
	tw.tween_interval(UIStyle.dur(ATTACK_HOLD))
	tw.tween_property(w, "fx_offset", Vector2.ZERO, UIStyle.dur(ATTACK_RETURN)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_fx.reset_widget.bind(w, holder))


## Global point an attack on `to` aims at: the target unit, or the middle of the defender's side for a direct attack.
func _target_centre(to: Dictionary) -> Vector2:
	if bool(to.get("direct", false)):
		return _fx.screen.side_center(int(to.get("p", 0)))
	return _fx.slot_rect(to).get_center()


## An attack on `to` lands: the target flashes and shakes (a direct one hits the player's plate), sparks at `spark_at`.
func _attack_lands(to: Dictionary, spark_at: Vector2) -> void:
	if bool(to.get("direct", false)):
		var pl := _fx.screen.plate_of(int(to["p"]))
		pl.pulse()
		_fx.shake(pl, 6.0)
	else:
		_take_hit(_fx.slot_card(to))
	_fx.burst(FxBurst.Kind.SPARK, spark_at, HIT_SPARK, 8, 36.0, 0.25)


func _take_hit(c: SlotCard) -> void:
	if c == null:
		return
	c.w.fx_flash = 0.8
	var fl := _fx.new_tween()
	fl.tween_property(c.w, "fx_flash", 0.0, UIStyle.dur(0.12))
	if UIStyle.reduce_motion:
		return
	var sh := _fx.new_tween()
	for dx in [6.0, -6.0, 4.0, -2.0, 0.0]:
		sh.tween_property(c.w, "fx_offset:x", dx, UIStyle.dur(0.03))
	sh.tween_callback(_fx.reset_widget.bind(c.w, c.holder))
	_fx.add_cleanup(_fx.reset_widget.bind(c.w, c.holder))


## Attack event `e` was declared and waits for a Trap prompt (FxPlayer.stage_attacks): the attacker
## rears back from its target and glows in the target colour, then settles. It never lunges or touches
## the target: the strike plays when the battle resolves. Reduced motion: the glow only.
func declare(e: Dictionary) -> void:
	var c := _fx.slot_card(e.get("from", {}))
	if c == null:
		return
	var w := c.w
	var holder := c.holder
	_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
	var col := Color(UIStyle.TARGET, 0.55)   # softer than the strike's 0.8: the card art stays readable while it waits
	var tw := _fx.new_tween()
	if UIStyle.reduce_motion:
		w.fx_glow = col
		tw.tween_interval(0.35)
		tw.tween_property(w, "fx_glow", Color(UIStyle.TARGET, 0.0), 0.25)
		tw.tween_callback(_fx.reset_widget.bind(w, holder))
		return
	var start_c: Vector2 = holder.get_global_rect().get_center()
	var back := -(_target_centre(e.get("to", {})) - start_c).normalized() * 10.0
	holder.z_index = UiLayers.FX_CARD
	w.pivot_offset = w.size / 2.0
	tw.set_parallel(true)
	tw.tween_property(w, "fx_offset", back, UIStyle.dur(0.18)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2(1.05, 1.05), UIStyle.dur(0.18)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "fx_glow", col, UIStyle.dur(0.14))
	tw.chain().tween_interval(UIStyle.dur(0.32))
	tw.chain().tween_property(w, "fx_offset", Vector2.ZERO, UIStyle.dur(0.26)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.26)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(w, "fx_glow", Color(UIStyle.TARGET, 0.0), UIStyle.dur(0.4)).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(_fx.reset_widget.bind(w, holder))


## The card at `at` changed ATK / DEF: a short gold glow.
func stat(at: Dictionary) -> void:
	var c := _fx.slot_card(at)
	if c == null:
		return
	var w := c.w
	w.fx_glow = Color(UIStyle.GOLD_HI, 0.6)
	_fx.add_cleanup_on(w, func(cw: CardWidget) -> void: cw.fx_glow = NO_GLOW)
	var tw := _fx.new_tween()
	tw.tween_property(w, "fx_glow", Color(UIStyle.GOLD_HI, 0.0), UIStyle.dur(0.3))


## A chosen effect target: the targeting arrow flashes from the source card at `from` to
## the card at `at`, then fades. Shown to both seats; the source is a board position only.
func effect_arrow(from: Dictionary, at: Dictionary) -> void:
	var ra := _fx.slot_rect(from)
	var rb := _fx.slot_rect(at)
	if ra.size == Vector2.ZERO or rb.size == Vector2.ZERO:
		return
	var arrow := ArrowLayer.new()
	arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrow.a = _fx.fx_pos(ra.get_center())
	arrow.b = _fx.fx_pos(rb.get_center())
	arrow.on = true
	arrow.modulate.a = 0.0
	_fx.add_node(arrow)
	arrow.queue_redraw()
	var tw := _fx.tail_tween()   # its long fade never holds the next view back
	tw.tween_property(arrow, "modulate:a", 1.0, UIStyle.dur(EFFECT_ARROW_IN))
	tw.tween_interval(UIStyle.dur(EFFECT_ARROW_HOLD))
	tw.tween_property(arrow, "modulate:a", 0.0, UIStyle.dur(EFFECT_ARROW_FADE))
	tw.tween_callback(_fx.free_node.bind(arrow))


## Stance change (`to` = "def" | "atk"): the widget is already drawn in its final orientation, so it
## turns from the old orientation (-/+90 degrees about its centre) into place with a small scale
## bounce, a glint and a short label.
func stance(p: int, slot: int, to: String) -> void:
	var c := _fx.slot_card({"p": p, "slot": slot})
	if c == null:
		return
	var w := c.w
	var holder := c.holder
	var to_def := to == "def"
	var col := TO_DEFENSE if to_def else TO_ATTACK
	_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
	var rect: Rect2 = holder.get_global_rect()
	_fx.float_text("Defense" if to_def else "Attack", col, rect.get_center() + Vector2(0, -rect.size.y * 0.32), 15, 20.0, 0.7, false, false)
	if UIStyle.reduce_motion:
		_glow_once(c, col, 0.8, 0.25)
		return
	w.pivot_offset = w.size / 2.0
	w.rotation = -PI / 2.0 if to_def else PI / 2.0
	holder.z_index = UiLayers.FX_CARD
	var tw := _fx.new_tween()
	tw.set_parallel(true)
	tw.tween_property(w, "rotation", 0.0, UIStyle.dur(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2(1.1, 1.1), UIStyle.dur(0.14)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.18)).set_delay(UIStyle.dur(0.14)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "fx_flash", 0.45, UIStyle.dur(0.08)).set_delay(UIStyle.dur(0.2))
	tw.tween_property(w, "fx_flash", 0.0, UIStyle.dur(0.18)).set_delay(UIStyle.dur(0.28))
	tw.tween_property(w, "fx_glow", Color(col, 0.75), UIStyle.dur(0.1)).set_delay(UIStyle.dur(0.2))
	tw.tween_property(w, "fx_glow", Color(col, 0.0), UIStyle.dur(0.25)).set_delay(UIStyle.dur(0.3))
	tw.chain().tween_callback(_fx.reset_widget.bind(w, holder))


## A unit / Power effect is used (triggered effect or activated ability): a gold rune ring bursts out
## of the card while it plays the summon-style flourish (pop, then a landing squash with a gold glow
## and a dust puff at its foot) and gives a short horizontal shake (~0.25 s, a few px). Unlike a
## status gain (no label, no colour code). Reduced motion: the glow only. Everything is undone by
## reset_widget, also from finish_all().
func trigger(at: Dictionary) -> void:
	var c := _fx.slot_card(at)
	if c == null:
		return
	var w := c.w
	var holder := c.holder
	var col := UIStyle.GOLD_HI
	_fx.add_cleanup(_fx.reset_widget.bind(w, holder))
	if UIStyle.reduce_motion:
		_glow_once(c, col, 0.9, 0.3)
		return
	var tw := _fx.new_tween()
	var grect := w.get_global_rect()
	var foot := Vector2(grect.get_center().x, grect.end.y - 6.0)
	_rune_ring(col, grect.size.length() * 0.5, grect.get_center(), 0.5)
	holder.z_index = UiLayers.FX_CARD
	w.pivot_offset = w.size / 2.0
	# Opening glint on its own track so it does not hold up the sequence below.
	var fl := _fx.new_tween()
	fl.tween_property(w, "fx_flash", 0.45, UIStyle.dur(0.06))
	fl.tween_property(w, "fx_flash", 0.0, UIStyle.dur(0.18))
	# Pop up, settle, then land like a summon: dust, glow, squash, shake.
	tw.tween_property(w, "scale", Vector2(1.12, 1.12), UIStyle.dur(0.09)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.12)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_callback(_dust_puff.bind(foot))
	tw.set_parallel(true)
	tw.chain().tween_property(w, "scale", Vector2(0.94, 0.94), UIStyle.dur(0.05))
	tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.07)).set_delay(UIStyle.dur(0.05))
	tw.tween_property(w, "fx_glow", Color(col, 0.0), UIStyle.dur(0.32)).from(Color(col, 0.8)).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_shake_x.bind(w, 5.0), 0.0, 1.0, UIStyle.dur(0.25))
	tw.chain().tween_callback(_fx.reset_widget.bind(w, holder))


## Dust puff at a card's landing point (global position).
func _dust_puff(global_foot: Vector2) -> void:
	_fx.burst(FxBurst.Kind.DUST, global_foot, DUST_COLOR, 6, 46.0, 0.35)


## Reduced motion: the card only glows in `col`, fading over `secs`.
func _glow_once(c: SlotCard, col: Color, peak: float, secs: float) -> void:
	c.w.fx_glow = Color(col, peak)
	var tw := _fx.new_tween()
	tw.tween_property(c.w, "fx_glow", Color(col, 0.0), secs)
	tw.tween_callback(_fx.reset_widget.bind(c.w, c.holder))


## Damped horizontal shake of a slot widget about its rest position; `k` runs 0 -> 1. Drives the
## widget's fx_offset, so a lifted (hovered) card is shaken in place and never re-anchored.
func _shake_x(k: float, w: CardWidget, amp: float) -> void:
	if is_instance_valid(w):
		w.fx_offset = Vector2(amp * sin(k * TAU * 3.0) * (1.0 - k), 0.0)
