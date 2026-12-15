class_name CardSpinScreen
extends Control
## The Treasure Spin and its result (owner, 10 Dec 2026, evening; design/card-collection.md; designs card-spin.png,
## card-result-common.png, card-result-holographic.png): "screens for the card-spin card-result-common and
## card-result-holographic ... with fancy appropriate animations ... the card spin wheel should have a small ding every
## time it ticks over into a new section and we should play that ding manually rather than relying on a full long
## sound effect."
##
## Opened over the Customise Card screen (dimmed and blurred behind). The spin is paid and decided FIRST
## (CardCollection.spin); the strip of finished card backs is then built around that result (build_strip: random by
## the odds, a few rarer cards guaranteed in the run-up, sometimes a rarer card waiting right beside the landing) so it
## lands exactly on a card of the won finish. First the wind-up (owner, 11 Dec 2026, #3: "more of a wind up to the spin
## animation with a wind up sound ... the spin should take longer and slow down slower"): the strip eases backwards
## against the pointer, which glows and draws in tight under a climbing shimmer while "spin_windup" ratchets up to its
## peak, then it is let go ("spin_start") into the fast run. The run is a wheel slowed by drag and friction (run_curve
## over SPIN_S): fast, a long gentle slow-down, the last cards crawling past; it stops a little past or short of the
## card's centre and settles onto it. Every card crossing the centre pointer plays the short "spin_tick" ding once
## (computed from the strip's offset each frame; its pitch rises as it slows). SKIP (or Esc / Enter / the pad's
## accept) jumps to the result, from the wind-up too.
##
## The result: the landed back lifts out of the strip to the centre and flips into the card face wearing its finish;
## the light show escalates by finish (CardSpinFx: Common calm, Foil a silver shimmer, Gilded golden rays and sparks,
## Holographic the full rainbow show), the title's letters drop in, the count ticks up; a first copy of a variant gets
## the red NEW tab; an alt art copy gets an extra beat (the title turns to ALT ART, the rarity sash stamps onto the card
## and the card takes the rarity's look). DONE (Common) / CLAIM (left) leaves and emits `finished` with the last copy
## won; SPIN AGAIN (right, its gem price under it, red when it can't be paid; disabled with the reason) spends again in
## place. Reduce motion: no spin, the result
## shows still after a plain fade.
##
##     var s := CardSpinScreen.open(self, card_id)     # null when the spin can't be paid (nothing spent)
##     if s: s.finished.connect(func(copy): _refresh())

## The player has left (Done / Claim / Esc): `copy` is the last copy won (every copy of the visit is in `copies`).
signal finished(copy: Dictionary)

enum Phase { WINDUP, SPIN, LANDED, LIFT, RESULT, CLOSING }

const STAGE := Vector2(1600, 1000)
## The strip: card size, the distance between card centres, the cards' centre line, the pointer's x.
const CARD := Vector2(150, 225)
const PITCH := 176.0
const STRIP_Y := 500.0
const CENTRE_X := 800.0
## The band behind the strip (design: fine gold lines at 368 and 632).
const BAND_TOP := 368.0
const BAND_BOTTOM := 632.0
## The card under the pointer when the spin starts, and where it lands: LAND_MIN + 0..LAND_SPREAD cards later.
const START_INDEX := 5
const LAND_MIN := 50
const LAND_SPREAD := 6
## Cards built past the landing (the strip never runs out on screen).
const TAIL := 9
## The wind-up (s, px): its whole length (the release ends it), the pull-back's share of it, how far the strip is
## drawn back (under half a card, so no card changes under the pointer) and its tremble at full tension.
const WINDUP_S := 0.9
const WIND_PULL_S := 0.72
const WIND_PULL := 0.34 * PITCH
const WIND_TREMBLE := 2.5
## The wind-up cue: it ends on the release (started WINDUP_S - its length in; owner's take is 0.6 s).
const WINDUP_SFX := "spin_windup"
## The pointer's flash as the strip is let go, fading over RELEASE_S.
const RELEASE_S := 0.3
## Motion (s): the run, a breath at the stop, the settle onto the card's centre. DRAG_K shapes the run (run_curve):
## higher keeps it fast for longer before the crawl; 0 would be an even slow-down.
const SPIN_S := 6.4
const DRAG_K := 3.0
const HOLD_S := 0.16
const SETTLE_S := 0.5
## Where the run stops inside the landed card (a fraction of PITCH from its centre; always < 0.5, so the settle never
## crosses into a neighbour): past the centre (an overshoot) OVERSHOOT_CHANCE of the time, else just short of it.
const STOP_MIN := 0.1
const STOP_MAX := 0.36
const OVERSHOOT_CHANCE := 0.7
## How often a rarer card waits right beside the landing (the near miss; the result itself is never changed).
const NEAR_MISS_CHANCE := 0.35
## The run-up (the last RUNUP cards before the landing) always shows at least one Holographic and two Gilded backs.
const RUNUP := 14
## The landed card's pause before it lifts, the lift, the flip (in and out).
const LANDED_S := 0.5
const LIFT_S := 0.55
const FLIP_IN_S := 0.15
const FLIP_OUT_S := 0.34
## The alt art beat, after the flip.
const ALT_BEAT_S := 1.3
## The result card on the stage (design: 321 x 454 at 640, 232; the game's 2:3 card).
const RESULT_CARD := Rect2(649, 232, 302, 453)
## The manual tick: its cue, the shortest gap between two (s; the count is never throttled, only the sound), its
## pitch and level from full speed to the crawl.
const TICK_SFX := "spin_tick"
const TICK_MIN_S := 0.028
const TICK_PITCH_FAST := 0.94
const TICK_PITCH_SLOW := 1.2
const TICK_DB_FAST := -10.0
const TICK_DB_SLOW := -4.0
## The reveal cue by look, and the alt art beat's.
const REVEAL_SFX := {"common": "reveal_common", "foil": "reveal_foil", "gilded": "reveal_gilded", "holo": "reveal_holo"}
const ALT_SFX := "reveal_alt"
## Motion blur: px of trail per px/s of strip speed, and its cap.
const SMEAR_K := 0.009
const SMEAR_MAX := 44.0
## Slot pool (enough for a very wide window).
const MAX_SLOTS := 26
## The blur behind (like the gem shop's success screen).
const BLUR_SHADER := "res://assets/shaders/canvas_ui_backdrop_blur.gdshader"
const BLUR_PX := 5.0
const DIM := Color("070605c8")
const FADE_S := 0.25
## The names a variant takes in the result's lines ("" = plain Common).
const VARIANT_WORDS := {"common": "", "foil": "Foil", "gilded": "Gilded", "holo": "Holographic",
	"alt_rare": "Rare Alt Art", "alt_super": "Super Alt Art", "alt_ultra": "Ultra Alt Art"}
const RARITY_WORDS := {"rare": "RARE", "super": "SUPER RARE", "ultra": "ULTRA RARE"}

var card_id := 0
## The copy being shown (the last won) and every copy won in this visit.
var copy: Dictionary = {}
var copies: Array = []
var phase := Phase.WINDUP
## The strip's finishes, the landing index, the run's start / stop / final offsets (px along the strip).
var strip: Array = []
var land := 0
var stop_x := 0.0
## Cards that have crossed the pointer in this spin (one tick each).
var ticks := 0
## True when the result is the first copy of its variant (the NEW tab).
var is_new := false

var stage: Control
var blur: ColorRect
var dim: ColorRect
var spin_root: Control
var band: Control
var slots_root: Control
var pointer: CardSpinFx.Pointer
var spin_eyebrow: Label
var spin_title: PostGameText
var legend: HBoxContainer
var skip_button: GiltButton
var lift: CardSpinFx.Slot
var result_root: Control
var fx: CardSpinFx.ResultFx
var card_widget: CardWidget
var gloss: Control
var eyebrow: Label
var title: CardSpinFx.TitleLetters
var name_label: Label
var count_label: Label
var new_ribbon: CardSpinFx.Ribbon
var alt_ribbon: CardSpinFx.Ribbon
var spin_again: GiltButton
## The gem price under SPIN AGAIN (CardSpinFx.price_tag).
var spin_price: HBoxContainer
var done_button: GiltButton
## The result's button row (DONE / CLAIM left, SPIN AGAIN with its price right).
var buttons: HBoxContainer

var _rng: RandomNumberGenerator
var _slots: Array = []
var _t := 0.0
## Seconds into the wind-up, and whether its cue has started.
var _wind_t := 0.0
var _wind_cue := false
var _x := 0.0
var _last_idx := 0
var _stopped := false
var _clock := 0.0
var _tick_age := 1.0
var _flare := 0.0
var _gloss_k := -1.0
var _tweens: Array = []
var _alt_done := false


## Opens the spin for card `card_id` over `parent` (full window): spends the spin through CardCollection.spin (with
## `rng`, a fresh random one when null) and plays it. Returns null, with nothing spent and the deny cue, when the spin
## can't be paid (CardCollection.spin_block_reason) or saved.
static func open(parent: Control, p_card_id: int, rng: RandomNumberGenerator = null) -> CardSpinScreen:
	if parent == null or CardCollection.spin_block_reason(p_card_id) != "":
		Sfx.play("deny")
		return null
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var c := CardCollection.spin(p_card_id, rng)
	if c.is_empty():
		Sfx.play("deny")
		return null
	var s := CardSpinScreen.new()
	s.card_id = CardDB.current_id(p_card_id)
	s._rng = rng
	s._take(c)
	parent.add_child(s)
	return s


func _init() -> void:
	name = "CardSpinScreen"
	EnterKey.scope(self)   # owner, 14 Dec 2026 (#21): on the result Enter claims (Done), never spends on Spin again
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.POST_GAME
	focus_mode = Control.FOCUS_ALL


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	_build()
	resized.connect(_fit)
	_fit()
	modulate.a = 0.0
	_tw().tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_S)).set_trans(Tween.TRANS_SINE)
	_begin()
	grab_focus.call_deferred()


# ---------------------------------------------------------------------------------------------------- pure strip math

## The finish a roll `r` (0..1) picks by `odds` ({"common": 0.5, ...}).
static func pick_finish(r: float, odds: Dictionary) -> String:
	var acc := 0.0
	for f in CardCollection.FINISHES:
		acc += float(odds.get(f, 0.0))
		if r < acc:
			return f
	return CardCollection.FINISHES[CardCollection.FINISHES.size() - 1]


## The strip's finishes, `length` cards, landing on `result` at index `land` (always exactly; nothing else is forced
## onto that card). Every card is drawn by `odds`, then the run-up (the RUNUP cards before the landing) is given at
## least one Holographic and two Gilded backs, and NEAR_MISS_CHANCE of the time a rarer card than the result waits
## right beside it. Pure: draws only from `rng`.
static func build_strip(result: String, p_land: int, length: int, rng: RandomNumberGenerator, odds: Dictionary) -> Array:
	length = maxi(length, p_land + 2)
	var out: Array = []
	for i in length:
		out.append(pick_finish(rng.randf(), odds))
	var lo := maxi(START_INDEX + 2, p_land - RUNUP)
	var hi := p_land - 2
	if hi > lo:
		if _count(out, "holo", lo, p_land) < 1:
			out[rng.randi_range(lo, hi)] = "holo"
		var guard := 0
		while _count(out, "gilded", lo, p_land) < 2 and guard < 20:
			var i := rng.randi_range(lo, hi)
			if out[i] != "holo":
				out[i] = "gilded"
			guard += 1
	var rank := CardSpinFx.tier_of(result)
	if rank < 3 and rng.randf() < NEAR_MISS_CHANCE:
		var side := 1 if rng.randf() < 0.6 else -1
		out[p_land + side] = "holo" if rng.randf() < 0.45 else CardCollection.FINISHES[mini(rank + 1, 3)]
	out[p_land] = result
	return out


static func _count(a: Array, f: String, from: int, to: int) -> int:
	var n := 0
	for i in range(maxi(0, from), mini(to, a.size())):
		if a[i] == f:
			n += 1
	return n


## The card under the pointer at strip offset `x` (px; card i is centred at x = i * PITCH).
static func index_at(x: float) -> int:
	return floori(x / PITCH + 0.5)


## The whole run's length (s) after the release: the run, the breath, the settle.
static func spin_length() -> float:
	return SPIN_S + HOLD_S + SETTLE_S


## The strip's offset when the run starts: drawn back by the wind-up.
static func run_start() -> float:
	return START_INDEX * PITCH - WIND_PULL


## How far the strip is drawn back (px) at time `t` of the wind-up: it eases back over WIND_PULL_S, then holds at
## full tension, trembling (deterministic), until the release at WINDUP_S. Always under half a card.
static func windup_pull(t: float) -> float:
	if t <= 0.0:
		return 0.0
	var k := clampf(t / WIND_PULL_S, 0.0, 1.0)
	var pull := WIND_PULL * k * k * (3.0 - 2.0 * k)
	var shake := WIND_TREMBLE * windup_tension(t) * sin(t * 95.0)
	return clampf(pull + shake, 0.0, WIND_PULL + WIND_TREMBLE)


## The wind-up's tension 0..1 at time `t` (the pointer's draw-in and glow): rising ever faster to the release.
static func windup_tension(t: float) -> float:
	var k := clampf(t / WINDUP_S, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k) * (0.6 + 0.4 * k)


## The run's shape: the share of the distance covered at `u` (0..1 of SPIN_S). A wheel let go and slowed by drag and
## friction (dv/dt = -a - b v, stopping exactly at u = 1): fast at first, a long gentle slow-down, then an even crawl
## to the stop with no dead creep at the end. Rises from 0 to 1, never backwards.
static func run_curve(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	var ek := exp(DRAG_K)
	return ((ek - exp(DRAG_K * (1.0 - u))) / DRAG_K - u) / ((ek - 1.0) / DRAG_K - 1.0)


## run_curve's slope at `u` (the speed as a multiple of the run's average; 0 at u = 1).
static func run_slope(u: float) -> float:
	if u < 0.0 or u >= 1.0:
		return 0.0
	return (exp(DRAG_K * (1.0 - u)) - 1.0) / ((exp(DRAG_K) - 1.0) / DRAG_K - 1.0)


## The strip's offset at time `t` of a run from `s0` that stops at `stop` and settles on `final`: run_curve over
## SPIN_S, a breath, then a smooth settle.
static func offset_at(t: float, s0: float, stop: float, final: float) -> float:
	if t <= 0.0:
		return s0
	if t < SPIN_S:
		return s0 + (stop - s0) * run_curve(t / SPIN_S)
	var k := clampf((t - SPIN_S - HOLD_S) / SETTLE_S, 0.0, 1.0)
	return lerpf(stop, final, k * k * (3.0 - 2.0 * k))


## The strip's speed (px/s) at time `t` of the run (0 once stopped).
static func speed_at(t: float, s0: float, stop: float) -> float:
	if t < 0.0 or t >= SPIN_S:
		return 0.0
	return (stop - s0) * run_slope(t / SPIN_S) / SPIN_S


## The variant key of copy `c`.
static func key_of(c: Dictionary) -> String:
	return CardCollection.variant_key(String(c.get("finish", "common")), String(c.get("art", "original")), String(c.get("alt_rarity", "")))


## The result's name line for copy `c` of a card named `card_name` ("Holographic Myth Wukong", "Myth Wukong").
static func variant_title(c: Dictionary, card_name: String) -> String:
	var w := String(VARIANT_WORDS.get(key_of(c), ""))
	return card_name if w == "" else "%s %s" % [w, card_name]


# ------------------------------------------------------------------------------------------------------------- state

## Takes copy `c` as the result to show: its strip is built now.
func _take(c: Dictionary) -> void:
	copy = c
	copies.append(c)
	var n := 0
	var k := key_of(c)
	for v in CardCollection.variants(card_id):
		if String(v["key"]) == k:
			n = int(v["count"])
	is_new = n == 1
	land = LAND_MIN + _rng.randi_range(0, LAND_SPREAD)
	strip = build_strip(String(c.get("finish", "common")), land, land + TAIL, _rng, CardCollection.odds())
	var off := _rng.randf_range(STOP_MIN, STOP_MAX) * PITCH
	stop_x = land * PITCH + (off if _rng.randf() < OVERSHOOT_CHANCE else -off)
	_t = 0.0
	_wind_t = 0.0
	_wind_cue = false
	_x = START_INDEX * PITCH
	_last_idx = START_INDEX
	_stopped = false
	_alt_done = false
	ticks = 0


## Starts showing the current copy: the wind-up and the spin, or (Reduce motion) the result at once.
func _begin() -> void:
	if UIStyle.reduce_motion:
		spin_root.visible = false
		_reveal(true)
		return
	phase = Phase.WINDUP
	spin_root.visible = true
	spin_root.modulate.a = 1.0
	spin_root.position = Vector2.ZERO
	result_root.visible = false
	lift.visible = false
	_flare = 0.0
	pointer.flare = 0.0
	pointer.wind = 0.0
	pointer.queue_redraw()
	_layout_strip()
	_wind_step(0.0)
	set_process(true)


## Advances the wind-up and the spin by `dt` seconds (the frame clock; tests drive it with fake time): winds the
## strip back and lets it go, moves it, ticks once for every card that crossed the pointer, lands at the end.
func advance(dt: float) -> void:
	if phase == Phase.WINDUP:
		_wind_t += dt
		if _wind_t < WINDUP_S:
			_wind_step(_wind_t)
			return
		dt = _wind_t - WINDUP_S
		_release()
	if phase != Phase.SPIN:
		return
	_t += dt
	_tick_age += dt
	if _t < RELEASE_S:
		var r := 1.0 - _t / RELEASE_S
		pointer.wind = r * r
		pointer.flare = 0.9 * r
		pointer.queue_redraw()
	elif pointer.wind > 0.0 or pointer.flare > 0.0:
		pointer.wind = 0.0
		pointer.flare = 0.0
		pointer.queue_redraw()
	_x = offset_at(_t, run_start(), stop_x, land * PITCH)
	var n := index_at(_x)
	if n > _last_idx:
		ticks += n - _last_idx
		_last_idx = n
		_tick_sound()
	if not _stopped and _t >= SPIN_S:
		_stopped = true
		Sfx.play("spin_land")
	if _t >= spin_length():
		_x = land * PITCH
		_landed()
	_layout_strip()


## The wind-up at `t` s: the strip drawn back, the pointer's tension, the cue timed to end on the release.
func _wind_step(t: float) -> void:
	_x = START_INDEX * PITCH - windup_pull(t)
	pointer.wind = windup_tension(t)
	pointer.queue_redraw()
	if not _wind_cue and t >= WINDUP_S - Sfx.length_of(WINDUP_SFX):
		_wind_cue = true
		# A cue longer than the wind-up starts further in, so its peak still lands on the release.
		Sfx.play_from(WINDUP_SFX, 0.0, maxf(0.0, Sfx.length_of(WINDUP_SFX) - WINDUP_S))
	_layout_strip()


## The strip is let go: the run starts from where the wind-up drew it back.
func _release() -> void:
	phase = Phase.SPIN
	_t = 0.0
	_x = run_start()
	Sfx.play("spin_start")


func _tick_sound() -> void:
	if _tick_age < TICK_MIN_S:
		return
	_tick_age = 0.0
	var v0 := maxf(1.0, speed_at(0.0, run_start(), stop_x))
	var k := clampf(speed_at(_t, run_start(), stop_x) / v0, 0.0, 1.0)
	Sfx.play_pitched(TICK_SFX, lerpf(TICK_DB_SLOW, TICK_DB_FAST, k), lerpf(TICK_PITCH_SLOW, TICK_PITCH_FAST, k))


## The strip has settled on the result: the slot and pointer flare, then the card lifts out.
func _landed() -> void:
	phase = Phase.LANDED
	var t := _tw()
	t.tween_method(func(k): _flare = k; pointer.flare = k; pointer.queue_redraw(), 0.0, 1.0, UIStyle.dur(0.16))
	t.tween_method(func(k): _flare = k; pointer.flare = k; pointer.queue_redraw(), 1.0, 0.35, UIStyle.dur(0.3))
	t.tween_interval(UIStyle.dur(maxf(0.0, LANDED_S - 0.46)))
	t.tween_callback(_lift)


## The landed back rises out of the strip to the centre, grows to the result card's size and flips.
func _lift() -> void:
	if phase != Phase.LANDED:
		return
	phase = Phase.LIFT
	lift.set_finish(String(copy.get("finish", "common")))
	lift.visible = true
	var s := CARD.x / RESULT_CARD.size.x
	lift.scale = Vector2(s, s)
	lift.position = Vector2(CENTRE_X, STRIP_Y) - RESULT_CARD.size / 2.0
	lift.rotation = 0.0
	_slot_for(land).visible = false
	var t := _tw().set_parallel(true)
	t.tween_property(lift, "position", RESULT_CARD.position, UIStyle.dur(LIFT_S)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(lift, "scale", Vector2.ONE, UIStyle.dur(LIFT_S)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(spin_root, "modulate:a", 0.0, UIStyle.dur(LIFT_S * 0.8))
	t.tween_property(spin_root, "position:y", 26.0, UIStyle.dur(LIFT_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_property(lift, "scale:x", 0.0, UIStyle.dur(FLIP_IN_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func(): _reveal(false))


## Jumps straight to the landing and the result (SKIP).
func skip() -> void:
	if phase == Phase.RESULT or phase == Phase.CLOSING:
		return
	if phase == Phase.WINDUP:
		Sfx.stop(WINDUP_SFX)
	_kill_tweens()
	pointer.wind = 0.0
	pointer.flare = 0.0
	_x = land * PITCH
	_last_idx = land
	_stopped = true
	lift.visible = false
	_reveal(false, true)


## Shows the result. `still` (Reduce motion): everything at once after a plain fade; `quick` (skipped): the card
## pops in without the flip.
func _reveal(still: bool, quick: bool = false) -> void:
	phase = Phase.RESULT
	spin_root.visible = false
	lift.visible = false
	result_root.visible = true
	result_root.modulate.a = 1.0
	var look := String(copy.get("finish", "common"))
	_set_card_look(false)
	fx.alt_at = ALT_BEAT_S
	fx.start(CardSpinFx.tier_of(look), _is_alt(), still)
	title.still = still
	title.set_word(String(CardSpinFx.LABELS.get(look, "Common")).to_upper(), look)
	_set_count(false)
	_refresh_buttons()
	alt_ribbon.visible = false
	new_ribbon.visible = is_new
	if still:
		card_widget.scale = Vector2.ONE
		if _is_alt():
			_alt_beat(true)
		result_root.modulate.a = 0.0
		_tw().tween_property(result_root, "modulate:a", 1.0, UIStyle.motion("reduced"))
		_set_count(true)
		for c in [eyebrow, name_label, count_label, buttons]:
			(c as Control).modulate.a = 1.0
		done_button.grab_focus.call_deferred()
		return
	Sfx.play(String(REVEAL_SFX.get(look, "reveal_common")))
	# The card turns face up (or pops in when skipped).
	card_widget.pivot_offset = RESULT_CARD.size / 2.0
	if quick:
		card_widget.scale = Vector2(0.9, 0.9)
		card_widget.modulate.a = 0.0
		var q := _tw().set_parallel(true)
		q.tween_property(card_widget, "scale", Vector2.ONE, UIStyle.dur(0.35)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		q.tween_property(card_widget, "modulate:a", 1.0, UIStyle.dur(0.18))
	else:
		card_widget.modulate.a = 1.0
		card_widget.scale = Vector2(0.0, 1.0)
		_tw().tween_property(card_widget, "scale:x", 1.0, UIStyle.dur(FLIP_OUT_S)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# One glint across the card.
	_gloss_k = 0.0
	var g := _tw()
	g.tween_interval(UIStyle.dur(0.2))
	g.tween_method(func(k): _gloss_k = k; gloss.queue_redraw(), 0.0, 1.0, UIStyle.dur(0.75)).set_trans(Tween.TRANS_SINE)
	# The words: YOU GOT, the title's letters, the name and the count, then the buttons.
	title.play()
	_rise(eyebrow, 0.0)
	_rise(name_label, 0.35)
	_rise(count_label, ALT_BEAT_S + 0.3 if _is_alt() else 0.45)
	_rise(buttons, 0.75)
	var c := _tw()
	c.tween_interval(UIStyle.dur(0.85))
	if not _is_alt():
		c.tween_callback(func(): _set_count(true))
	if is_new:
		_stamp(new_ribbon, 0.7, deg_to_rad(9.0))
	if _is_alt():
		var a := _tw()
		a.tween_interval(UIStyle.dur(ALT_BEAT_S))
		a.tween_callback(func(): _alt_beat(false))
	var f := _tw()
	f.tween_interval(UIStyle.dur(0.8))
	f.tween_callback(func(): if is_instance_valid(done_button): done_button.grab_focus())


func _is_alt() -> bool:
	return String(copy.get("art", "")) == "alt"


## The alt art beat: the card takes the rarity's look, the title turns to ALT ART, the rarity sash stamps on.
func _alt_beat(still: bool) -> void:
	if _alt_done or phase != Phase.RESULT:
		return
	_alt_done = true
	var look := String(CardCollection.variant_parts(key_of(copy))["finish"])
	_set_card_look(true)
	title.set_word("ALT ART", look)
	alt_ribbon.title = String(RARITY_WORDS.get(String(copy.get("alt_rarity", "rare")), "RARE"))
	alt_ribbon.rainbow = look == "holo"
	alt_ribbon.fill = {"foil": Color("3a4656"), "gilded": Color("7a5418"), "holo": Color("5a2a78")}.get(look, Color("3a4656"))
	alt_ribbon.edge = Color(CardSpinFx.edge_color(look, 0.0))
	alt_ribbon.visible = true
	alt_ribbon.queue_redraw()
	fx.escalate(CardSpinFx.tier_of(look))
	_set_count(still)
	if still:
		return
	var cnt := _tw()
	cnt.tween_interval(UIStyle.dur(0.75))
	cnt.tween_callback(func(): _set_count(true))
	Sfx.play(ALT_SFX)
	title.play()
	_stamp(alt_ribbon, 0.0, 0.0)
	card_widget.pivot_offset = RESULT_CARD.size / 2.0
	var t := _tw()
	t.tween_property(card_widget, "scale", Vector2(1.05, 1.05), UIStyle.dur(0.12)).set_trans(Tween.TRANS_SINE)
	t.tween_property(card_widget, "scale", Vector2.ONE, UIStyle.dur(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_gloss_k = 0.0
	var g := _tw()
	g.tween_method(func(k): _gloss_k = k; gloss.queue_redraw(), 0.0, 1.0, UIStyle.dur(0.6)).set_trans(Tween.TRANS_SINE)


## The card face: the rolled finish (before the alt art beat) or the copy's own variant look.
func _set_card_look(own: bool) -> void:
	var key := key_of(copy) if own or not _is_alt() else String(copy.get("finish", "common"))
	var v := OwnershipUi.variant_view(MatchView.def_view(card_id), key, CardCollection.border_of(card_id))
	card_widget.setup(v, "big")
	card_widget.custom_minimum_size = RESULT_CARD.size
	card_widget.size = RESULT_CARD.size
	card_widget.position = RESULT_CARD.position
	card_widget.pivot_offset = RESULT_CARD.size / 2.0


## The copy as shown now: before the alt art beat an alt copy still shows as its rolled finish with the original art.
func _shown_copy() -> Dictionary:
	if _is_alt() and not _alt_done:
		var c := copy.duplicate()
		c["art"] = "original"
		c["alt_rarity"] = ""
		return c
	return copy


## The name and count lines; `final` shows the count after this copy (before: one fewer, so it can tick up).
func _set_count(final: bool) -> void:
	var nm := String(CardDB.get_def(card_id).get("name", ""))
	name_label.text = variant_title(_shown_copy(), nm)
	var n := 0
	for v in CardCollection.variants(card_id):
		if String(v["key"]) == key_of(copy):
			n = int(v["count"])
	var was := int(count_label.get_meta("n", -1))
	var shown := n if final else maxi(0, n - 1)
	count_label.text = "You now own %d %s" % [shown, variant_title(copy, nm)]
	count_label.set_meta("n", shown)
	if final and was >= 0 and was != shown and not UIStyle.reduce_motion and count_label.is_inside_tree():
		count_label.pivot_offset = Vector2(STAGE.x / 2.0, 10.0)
		var t := _tw()
		t.tween_property(count_label, "scale", Vector2(1.06, 1.06), UIStyle.dur(0.1)).set_trans(Tween.TRANS_SINE)
		t.tween_property(count_label, "scale", Vector2.ONE, UIStyle.dur(0.25)).set_trans(Tween.TRANS_SINE)


## SPIN AGAIN: enabled when the spin can be paid; short of gems it stays enabled with its price under it in red (a click
## offers the gem shop: GemShortDialog, owner 14 Dec 2026, #13); any other block disables it with the reason.
func _refresh_buttons() -> void:
	var why := CardCollection.spin_block_reason(card_id)
	var blocked := why != "" and not GemShortDialog.is_short(why)
	spin_again.disabled = blocked
	spin_again.tooltip_text = why if blocked else ""
	spin_again.mouse_default_cursor_shape = Control.CURSOR_ARROW if blocked else Control.CURSOR_POINTING_HAND
	var price := int(CardCollection.prices().get("spin", 800))
	(spin_price.get_node("Amount") as Label).text = GemBank.text(price)
	CardSpinFx.sync_price_tag(spin_price, GemBank.total() < price)
	var claim := String(copy.get("finish", "common")) != "common" or _is_alt()
	done_button.text = "Claim" if claim else "Done"
	done_button.icon_name = "check" if claim else ""


func _on_spin_again() -> void:
	if phase != Phase.RESULT:
		return
	var why := CardCollection.spin_block_reason(card_id)
	if GemShortDialog.offer_if_short(why, self):
		_refresh_buttons()
		return
	if why != "":
		Sfx.play("deny")
		_refresh_buttons()
		return
	var c := CardCollection.spin(card_id, _rng)
	if c.is_empty():
		Sfx.play("deny")
		_refresh_buttons()
		return
	_kill_tweens()
	_take(c)
	count_label.set_meta("n", -1)
	if UIStyle.reduce_motion:
		_begin()
		return
	var t := _tw()
	t.tween_property(result_root, "modulate:a", 0.0, UIStyle.dur(0.2))
	t.tween_callback(func():
		_begin()
		spin_root.modulate.a = 0.0
		_tw().tween_property(spin_root, "modulate:a", 1.0, UIStyle.dur(0.2)))
	phase = Phase.CLOSING   # holds input until the new spin starts
	set_process(false)


## Leaves: fades out, emits `finished` with the last copy and frees itself. Safe to call more than once.
func close() -> void:
	if phase == Phase.CLOSING:
		return
	phase = Phase.CLOSING
	_kill_tweens()
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, UIStyle.dur(FADE_S)).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		finished.emit(copy)
		queue_free())


# ------------------------------------------------------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if not UIStyle.reduce_motion:
		_clock += delta
	if phase == Phase.WINDUP or phase == Phase.SPIN:
		pointer.clock = _clock
		advance(delta)
	elif phase == Phase.LANDED or phase == Phase.LIFT:
		_layout_strip()
	if lift != null and lift.visible:
		lift.set_clock(_clock)
		lift.queue_redraw()



func _half_view() -> float:
	var k := stage.scale.x if stage != null and stage.scale.x > 0.0 else 1.0
	return (size.x / k) / 2.0 + PITCH


## Places the pool's slots on the cards in view at the strip's offset now.
func _layout_strip() -> void:
	if _slots.is_empty():
		return
	var half := _half_view()
	var first := floori((_x - half) / PITCH)
	var v := speed_at(_t, run_start(), stop_x) if phase == Phase.SPIN else 0.0
	for j in _slots.size():
		var s: CardSpinFx.Slot = _slots[j]
		var i := first + j
		var cx := CENTRE_X + i * PITCH - _x
		if i < 0 or i >= strip.size() or absf(cx - CENTRE_X) > half:
			s.visible = false
			s.set_meta("i", -1)
			continue
		s.set_meta("i", i)
		s.visible = not (i == land and phase == Phase.LIFT)
		s.set_finish(String(strip[i]))
		s.position = Vector2(cx - CARD.x / 2.0, STRIP_Y - CARD.y / 2.0)
		var dx := absf(cx - CENTRE_X)
		s.modulate.a = 1.0 - 0.88 * smoothstep(240.0, 800.0, dx)
		s.set_smear(clampf(v * SMEAR_K, 0.0, SMEAR_MAX))
		s.seed = float(i) * 0.137
		if phase == Phase.WINDUP:
			s.flare = pointer.wind * 0.7 if i == START_INDEX else 0.0
		else:
			s.flare = _flare if i == land and phase != Phase.SPIN else 0.0
		s.set_clock(_clock)
		s.queue_redraw()


func _slot_for(i: int) -> CardSpinFx.Slot:
	for s in _slots:
		if int((s as Node).get_meta("i", -1)) == i:
			return s
	return _slots[0]


func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()
	if blur != null and blur.material != null:
		(blur.material as ShaderMaterial).set_shader_parameter("radius", BLUR_PX * k)
	_layout_strip()
	band.queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		accept_event()


## True while "Not enough gems" (GemShortDialog) or the gem shop it opens shows over this screen: they take the keys.
func covered() -> bool:
	for c in get_children():
		if (c is ConfirmDialog or c is GemShopScreen) and not c.is_queued_for_deletion():
			return true
	return false


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or phase == Phase.CLOSING or covered():
		return
	var ke := e as InputEventKey
	var esc := ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE
	var cancel := esc or (e is InputEventJoypadButton and e.is_action_pressed("ui_cancel"))
	var accept := (ke != null and ke.pressed and not ke.echo and ke.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) \
		or (e is InputEventJoypadButton and e.is_action_pressed("ui_accept"))
	if phase in [Phase.WINDUP, Phase.SPIN, Phase.LANDED, Phase.LIFT]:
		if cancel or accept:
			get_viewport().set_input_as_handled()
			skip()
	elif phase == Phase.RESULT and cancel:
		get_viewport().set_input_as_handled()
		close()


# ------------------------------------------------------------------------------------------------------------ build

func _build() -> void:
	blur = ColorRect.new()
	blur.name = "Blur"
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	bm.shader = load(BLUR_SHADER)
	blur.material = bm
	add_child(blur)
	dim = ColorRect.new()
	dim.name = "Dim"
	dim.color = DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	_build_spin()
	lift = CardSpinFx.Slot.new()
	lift.name = "Lift"
	lift.show_pill = false
	lift.size = RESULT_CARD.size
	lift.pivot_offset = RESULT_CARD.size / 2.0
	lift.visible = false
	stage.add_child(lift)
	_build_result()


func _build_spin() -> void:
	spin_root = Control.new()
	spin_root.name = "Spin"
	spin_root.size = STAGE
	spin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(spin_root)
	var nm := String(CardDB.get_def(card_id).get("name", "")).to_upper()
	spin_eyebrow = _centred(Gilt._label("TREASURE SPIN   ·   %s" % nm, 15, Gilt.GOLD, Gilt.label_font(6.0)), 150.0)
	spin_eyebrow.name = "Eyebrow"
	spin_root.add_child(spin_eyebrow)
	spin_title = PostGameText.new("Spinning...", Gilt.font("h", 600, 6.0), 46)
	spin_title.name = "Title"
	spin_title.grad = [Color("fbebc0"), Color("e6c886"), Color("b07a3a")]
	spin_title.grad_mid = 0.5
	spin_title.shadows = [{"offset": Vector2(0, 4), "blur": 7.0, "color": Color(0, 0, 0, 1.0)},
		{"offset": Vector2.ZERO, "blur": 16.0, "color": Color(0.94, 0.75, 0.42, 0.35)}]
	spin_title.trail = 6.0
	spin_title.refresh()
	spin_title.position = Vector2(0, 178)
	spin_title.size = Vector2(STAGE.x, spin_title.line_size().y)
	spin_root.add_child(spin_title)
	band = Control.new()
	band.name = "Band"
	band.size = STAGE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.draw.connect(_draw_band)
	spin_root.add_child(band)
	slots_root = Control.new()
	slots_root.name = "Slots"
	slots_root.size = STAGE
	slots_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spin_root.add_child(slots_root)
	for i in MAX_SLOTS:
		var s := CardSpinFx.Slot.new()
		s.size = CARD
		s.visible = false
		slots_root.add_child(s)
		_slots.append(s)
	pointer = CardSpinFx.Pointer.new()
	pointer.name = "Pointer"
	pointer.size = STAGE
	pointer.slot = Rect2(CENTRE_X - 90.0, STRIP_Y - CARD.y / 2.0 - 15.0, 180.0, CARD.y + 30.0)
	spin_root.add_child(pointer)
	legend = HBoxContainer.new()
	legend.name = "Legend"
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 26)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var odds := CardCollection.odds()
	for f in CardCollection.FINISHES:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 8)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw := Control.new()
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fin := String(f)
		sw.draw.connect(func(): CardSpinFx.swatch(sw, Vector2(7, 7), 14.0, fin))
		item.add_child(sw)
		item.add_child(Gilt._label("%s  %s" % [CardSpinFx.LABELS[f], _pct(float(odds.get(f, 0.0)))], 16, Gilt.PARCH, Gilt.body_font()))
		legend.add_child(item)
	legend.position = Vector2(0, 758)
	legend.size = Vector2(STAGE.x, 24)
	spin_root.add_child(legend)
	skip_button = GiltButton.new("Skip", "secondary", "skip-forward")
	skip_button.name = "Skip"
	skip_button.focus_mode = Control.FOCUS_ALL
	skip_button.pressed.connect(skip)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(skip_button)
	row.position = Vector2(0, 878)
	row.size = Vector2(STAGE.x, 48)
	spin_root.add_child(row)


## A chance as a short percentage ("50%", "5%", "2.5%").
static func _pct(p: float) -> String:
	var v := p * 100.0
	return ("%d%%" % roundi(v)) if absf(v - roundf(v)) < 0.05 else ("%.1f%%" % v)


## The band behind the strip: a darker wash between two fine gold lines, running the window's full width.
func _draw_band() -> void:
	var half := _half_view() + 400.0
	var l := CENTRE_X - half
	var r := CENTRE_X + half
	band.draw_rect(Rect2(l, BAND_TOP, r - l, BAND_BOTTOM - BAND_TOP), Color(0.02, 0.016, 0.012, 0.55))
	for y in [BAND_TOP, BAND_BOTTOM]:
		GiltDraw.hline(band, Vector2(l, y), Vector2(CENTRE_X, y), Color(Gilt.GOLD, 0.0), Color(Gilt.GOLD, 0.45))
		GiltDraw.hline(band, Vector2(CENTRE_X, y), Vector2(r, y), Color(Gilt.GOLD, 0.45), Color(Gilt.GOLD, 0.0))


func _build_result() -> void:
	result_root = Control.new()
	result_root.name = "Result"
	result_root.size = STAGE
	result_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_root.visible = false
	stage.add_child(result_root)
	fx = CardSpinFx.ResultFx.new()
	fx.name = "Fx"
	fx.card = RESULT_CARD
	result_root.add_child(fx)
	eyebrow = _centred(Gilt._label("YOU GOT", 15, Gilt.GOLD, Gilt.label_font(6.0)), 90.0)
	eyebrow.name = "YouGot"
	result_root.add_child(eyebrow)
	title = CardSpinFx.TitleLetters.new(56, 12.0)
	title.name = "Title"
	title.position = Vector2(0, 108)
	title.size = Vector2(STAGE.x, 84)
	result_root.add_child(title)
	card_widget = CardWidget.new()
	card_widget.name = "Card"
	card_widget.auto_hover = false
	card_widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_root.add_child(card_widget)
	gloss = Control.new()
	gloss.name = "Gloss"
	gloss.position = RESULT_CARD.position
	gloss.size = RESULT_CARD.size
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gloss.draw.connect(_draw_gloss)
	result_root.add_child(gloss)
	new_ribbon = CardSpinFx.Ribbon.new("NEW")
	new_ribbon.name = "New"
	new_ribbon.size = Vector2(78, 26)
	new_ribbon.position = Vector2(RESULT_CARD.end.x - 46.0, RESULT_CARD.position.y - 12.0)
	new_ribbon.pivot_offset = new_ribbon.size / 2.0
	new_ribbon.rotation = deg_to_rad(9.0)
	new_ribbon.visible = false
	result_root.add_child(new_ribbon)
	alt_ribbon = CardSpinFx.Ribbon.new("RARE", 18, 6.0)
	alt_ribbon.name = "Rarity"
	alt_ribbon.size = Vector2(184, 40)
	alt_ribbon.position = Vector2(RESULT_CARD.get_center().x - 92.0, RESULT_CARD.position.y - 20.0)
	alt_ribbon.pivot_offset = alt_ribbon.size / 2.0
	alt_ribbon.visible = false
	result_root.add_child(alt_ribbon)
	name_label = _centred(Gilt.heading("", 22, Gilt.IVORY, 2.0), 704.0)
	name_label.name = "Name"
	result_root.add_child(name_label)
	count_label = _centred(Gilt._label("", 16, Gilt.MUTED, Gilt.body_font()), 742.0)
	count_label.name = "Count"
	result_root.add_child(count_label)
	# DONE / CLAIM on the left, SPIN AGAIN on the right with its gem price under it (owner, 11 Dec 2026, #3); the two
	# buttons share a line, the price hangs below.
	buttons = HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.position = Vector2(0, 796)
	buttons.size = Vector2(STAGE.x, 84)
	done_button = GiltButton.new("Done", "secondary")
	done_button.name = "Done"
	EnterKey.flag(done_button)
	done_button.focus_mode = Control.FOCUS_ALL
	done_button.min_width = 150.0
	done_button.pressed.connect(close)
	# Centred on SPIN AGAIN's line (the primary button is taller than the secondary).
	var done_col := VBoxContainer.new()
	done_col.name = "DoneCol"
	done_col.alignment = BoxContainer.ALIGNMENT_CENTER
	done_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	done_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	done_col.add_child(done_button)
	buttons.add_child(done_col)
	var col := VBoxContainer.new()
	col.name = "SpinAgainCol"
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	spin_again = GiltButton.new("Spin again", "primary")
	spin_again.name = "SpinAgain"
	spin_again.focus_mode = Control.FOCUS_ALL
	spin_again.min_width = 190.0
	spin_again.set_meta(Sfx.BUTTON_META, "none")   # the wind-up is its sound
	spin_again.pressed.connect(_on_spin_again)
	col.add_child(spin_again)
	done_col.custom_minimum_size.y = spin_again.get_combined_minimum_size().y
	spin_price = CardSpinFx.price_tag(int(CardCollection.prices().get("spin", 800)))
	col.add_child(spin_price)
	buttons.add_child(col)
	for b in [spin_again, done_button, skip_button]:
		var bb := b as GiltButton
		bb.focus_entered.connect(func(): bb._set_hover(true))
		bb.focus_exited.connect(func(): if not bb.get_global_rect().has_point(bb.get_global_mouse_position()): bb._set_hover(false))
	done_button.focus_neighbor_right = done_button.get_path_to(spin_again)
	spin_again.focus_neighbor_left = spin_again.get_path_to(done_button)
	result_root.add_child(buttons)


## One glint sweeping across the result card (`_gloss_k` 0..1), clipped to the card.
func _draw_gloss() -> void:
	if _gloss_k <= 0.0 or _gloss_k >= 1.0:
		return
	var r := Rect2(Vector2(6, 6), RESULT_CARD.size - Vector2(12, 12))
	var card_poly := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var span := r.size.x + r.size.y * 0.6
	var cx := -r.size.y * 0.6 + span * 1.3 * _gloss_k
	var a := sin(_gloss_k * PI)
	for band_w in [[70.0, 0.08], [36.0, 0.12], [12.0, 0.22]]:
		var w := float(band_w[0])
		var poly := PackedVector2Array([Vector2(cx - w, r.end.y + 10), Vector2(cx + w, r.end.y + 10),
			Vector2(cx + w + r.size.y * 0.6, r.position.y - 10), Vector2(cx - w + r.size.y * 0.6, r.position.y - 10)])
		for clip in Geometry2D.intersect_polygons(poly, card_poly):
			gloss.draw_colored_polygon(clip, Color(1, 0.98, 0.92, float(band_w[1]) * a))


## A label centred across the stage at `y`.
func _centred(l: Label, y: float) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(STAGE.x, 0)
	return l


## Fades `c` in while it rises into place, after `delay` s.
func _rise(c: Control, delay: float) -> void:
	var rest: Vector2 = c.get_meta("rest", c.position)
	c.set_meta("rest", rest)
	c.modulate.a = 0.0
	c.position = rest + Vector2(0, 10)
	var t := _tw().set_parallel(true)
	t.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.4)).set_delay(UIStyle.dur(delay))
	t.tween_property(c, "position", rest, UIStyle.dur(0.5)).set_delay(UIStyle.dur(delay)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Stamps a ribbon on after `delay` s: it drops from larger, slightly turned, and settles at `rot`.
func _stamp(r: Control, delay: float, rot: float) -> void:
	r.modulate.a = 0.0
	r.scale = Vector2(1.8, 1.8)
	r.rotation = rot - deg_to_rad(8.0)
	var t := _tw().set_parallel(true)
	t.tween_property(r, "modulate:a", 1.0, UIStyle.dur(0.12)).set_delay(UIStyle.dur(delay))
	t.tween_property(r, "scale", Vector2.ONE, UIStyle.dur(0.32)).set_delay(UIStyle.dur(delay)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(r, "rotation", rot, UIStyle.dur(0.32)).set_delay(UIStyle.dur(delay)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A tween owned by the screen (killed by skip, spin again and close).
func _tw() -> Tween:
	var t := create_tween()
	_tweens.append(t)
	if _tweens.size() > 40:
		_tweens = _tweens.filter(func(x): return x is Tween and (x as Tween).is_valid())
	return t


func _kill_tweens() -> void:
	for t in _tweens:
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	_tweens.clear()
	modulate.a = 1.0
	if card_widget != null:
		card_widget.scale = Vector2.ONE
		card_widget.modulate.a = 1.0
	for c in [eyebrow, name_label, count_label, buttons if spin_again != null else null]:
		if c != null:
			(c as Control).modulate.a = 1.0
			(c as Control).scale = Vector2.ONE
			if (c as Control).has_meta("rest"):
				(c as Control).position = (c as Control).get_meta("rest")
