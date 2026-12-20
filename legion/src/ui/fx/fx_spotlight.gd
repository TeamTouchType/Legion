class_name FxSpotlight
extends FxPart
## Spell/Trap spotlight: a big centred view of a card that was cast or activated (fx event
## "spotlight"). Spotlights run one at a time from their own queue, never overlapping and never
## compressed by FxPlayer.play()'s 3 s batch rule.

## The phases of a spotlight (seconds before UIStyle.dur): the card flies in (FLY_IN), lands with its
## glint and cue and its glow settles (ARRIVE, the longest of the arrival tweens), breathes out and back
## (BREATH each way) and leaves (EXIT).
const FLY_IN := 0.34
const ARRIVE := 0.4
const BREATH := 0.5
const EXIT := 0.24
## The calm (reduced motion) variant: fades in and out over CALM_FADE and holds CALM_HOLD between.
const CALM_FADE := 0.12
const CALM_HOLD := 1.0
## How long a spotlight occupies the screen (fly-in + hold + exit, before UIStyle.dur scaling);
## later effects of the same batch start once it has gone: the sum of its phases. The calm variant takes
## CALM_FADE * 2 + CALM_HOLD (1.24 s) and fits inside it.
const HOLD := FLY_IN + ARRIVE + 2.0 * BREATH + EXIT
## Spotlights waiting behind the one on screen; the oldest is dropped beyond this.
const MAX_QUEUED := 4
## The cue of each presentation, played once as the card lands in the
## centre (its glint): an arcane cast for a Spell (cast from the hand or a set Spell activated), a snap
## and reveal for a Trap. In the mix they sit over the board sounds and under the set-piece climaxes
## (tools/gen_sfx.py PEAK); the calm (reduced motion) variant plays the cue as the card fades in, a
## little softer, like the calm set pieces. Nothing else in the batch sounds while the card is shown
## (FxPlayer holds the rest until it has gone).
const SOUND_SPELL := "spell_cast"
const SOUND_TRAP := "trap_spring"
const CALM_DB := -3.0
## The moment of each cue that lands with the card (s into its file; 0 = its first sample). The
## spell_cast builds for 0.33 s to its crest (measured, the centre of its loudest 50 ms;
## design/audio/sfx-timing-2026-12-07.md), so it starts during the fly-in and crests as the card lands.
const CUE_PEAK := {"spell_cast": 0.33}

## Test seam: plays a sound (name, volume dB, seconds into the file); tests swap it to count the cues.
var play_sfx: Callable = func(n: String, db: float, from_sec: float) -> void: Sfx.play_from(n, db, from_sec)

var _queue: Array = []
var _active: bool = false


## The cue of the spotlight for fx event `e`: SOUND_TRAP for a Trap, else SOUND_SPELL.
static func sound_for(e: Dictionary) -> String:
	return SOUND_TRAP if String(e.get("how", "cast")) == "trap" else SOUND_SPELL


## When to start cue `snd` (FxPlayer.cue_start: real seconds after the fly-in starts, seconds into the
## file) so its CUE_PEAK lands on the card's landing at `scale` real seconds per animation second.
static func cue_for(snd: String, scale: float) -> Vector2:
	return FxPlayer.cue_start(FLY_IN, float(CUE_PEAK.get(snd, 0.0)), scale)


## True while a spotlight is on screen (or about to be).
func is_active() -> bool:
	return _active


## Drops the queue and forgets the running spotlight (its nodes and tween are freed by FxPlayer).
func reset() -> void:
	_queue.clear()
	_active = false


## Queues the spotlight for fx event `e` and starts it at once when none is running.
func enqueue(e: Dictionary) -> void:
	if _queue.size() >= MAX_QUEUED:
		_queue.pop_front()
	_queue.append(e)
	if not _active:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_active = false
		return
	_active = true
	_show(_queue.pop_front())


## The whole window in global coordinates (the game screen fills it), where a spotlight is centred (not
## on the board area).
static func window_rect(screen: Control) -> Rect2:
	return screen.get_global_rect()


func _caption(e: Dictionary) -> String:
	match String(e.get("how", "cast")):
		"activate": return "Spell activated"
		"trap": return "Trap activated"
	var p := int(e.get("p", -1))
	var players: Array = _fx.screen.mv.get("players", [])
	if p >= 0 and p < players.size() and players[p] is Dictionary and String(players[p].get("name", "")) != "":
		return "%s casts" % String(players[p]["name"])
	return "Spell cast"


## Flies a big card from its origin (hand for a cast, else its slot) to the centre of the whole window (window_rect) over
## a soft dark backdrop, holds ~1 s with a caption pill above it, then shrinks and fades. The card has no coloured border:
## it lands with a white glint and wears the neutral gold frame instead of its category's edge (NEUTRAL_FRAME).
## Click-through; everything is removed by finish_all().
func _show(e: Dictionary) -> void:
	var screen := _fx.screen
	var area := window_rect(screen)
	var p := int(e.get("p", 0))
	var origin_g := screen.hand_anchor(p)
	if e.get("at") is Dictionary:   # one that has already left the field comes from its player's first Trap slot
		var at: Dictionary = e["at"]
		var sr := screen.fx_slot_global_rect(int(at.get("p", p)), String(at.get("zone", "backrow")), int(at.get("slot", 0)))
		if sr.size != Vector2.ZERO:
			origin_g = sr.get_center()
	var v: Dictionary = MatchView.summary_view(Series.card_summary(int(e["id"])))
	v[GiltCardFace.NEUTRAL_FRAME] = true
	var accent: Color = UIStyle.CATEGORY_COLORS.get(String(v.get("category", "spell")), UIStyle.GOLD)
	var c := CardWidget.new()
	c.auto_hover = false
	c.setup(v, "big")
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.pivot_offset = c.size / 2.0
	var cap := _title_label(_caption(e), 20, UIStyle.TEXT, 4)
	TitleText.apply(cap, TitleText.Tier.HERO, 20)
	var st := _stage(c, area, cap, accent.lightened(0.15))
	var done := func() -> void:
		_clear_stage(st)
		_next()
	var snd := sound_for(e)
	if UIStyle.reduce_motion:
		play_sfx.call(snd, CALM_DB, 0.0)
		_calm_stage(st, CALM_FADE, CALM_HOLD, CALM_FADE, done)
		return
	var tw := _fx.new_tween()
	var home := st.home
	var bd := st.backdrop
	var pill := st.pill
	var origin := st.layer.get_global_transform().affine_inverse() * origin_g
	c.position = origin - c.size / 2.0
	c.scale = Vector2(0.32, 0.32)
	c.rotation = deg_to_rad(-10.0 if origin.x < st.centre.x else 10.0)
	c.modulate.a = 0.0
	pill.scale = Vector2(0.7, 0.7)
	# Fly in. The cue starts so its peak lands with the card (a Spell builds during the flight, a Trap
	# snaps on the landing). The tween runs at the batch speed: cue.x real seconds is cue.x * speed.
	tw.set_parallel(true)
	var cue := cue_for(snd, _fx.time_scale())
	tw.tween_callback(func() -> void: play_sfx.call(snd, 0.0, cue.y)).set_delay(cue.x * _fx.speed)
	tw.tween_property(bd, "modulate:a", 1.0, UIStyle.dur(0.22))
	tw.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.1))
	tw.tween_property(c, "position", home, UIStyle.dur(FLY_IN)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, UIStyle.dur(FLY_IN)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "rotation", 0.0, UIStyle.dur(FLY_IN)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	# Arrival: glint and sparks (no glow border round the card); the caption pops in. The empty
	# interval keeps the arrival ARRIVE long, as HOLD counts it.
	tw.chain().tween_callback(func():
		_fx.burst(FxBurst.Kind.SPARK, area.get_center(), accent.lightened(0.4), 12, 170.0, 0.45)
		c.fx_flash = 0.5)
	tw.parallel().tween_property(c, "fx_flash", 0.0, UIStyle.dur(0.25))
	tw.parallel().tween_interval(UIStyle.dur(ARRIVE))
	tw.parallel().tween_property(pill, "modulate:a", 1.0, UIStyle.dur(0.14))
	tw.parallel().tween_property(pill, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Hold ~1 s with a slow breath so it never sits static.
	tw.chain().tween_property(c, "scale", Vector2(1.03, 1.03), UIStyle.dur(BREATH)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_property(c, "scale", Vector2.ONE, UIStyle.dur(BREATH)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Out: shrink, drop slightly and fade.
	tw.chain().tween_property(c, "scale", Vector2(0.6, 0.6), UIStyle.dur(EXIT)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(c, "modulate:a", 0.0, UIStyle.dur(EXIT))
	tw.parallel().tween_property(c, "position:y", home.y + 24.0, UIStyle.dur(EXIT)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bd, "modulate:a", 0.0, UIStyle.dur(EXIT))
	tw.parallel().tween_property(pill, "modulate:a", 0.0, UIStyle.dur(0.16))
	tw.chain().tween_callback(done)
