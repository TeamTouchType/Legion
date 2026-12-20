class_name ApGemRow
extends Control
## The AP gems of a player plate (Gilt field, owner 5 Dec 2026; fieldlib `hpBar` AP row): one gold cost gem
## (card part cost_gem, 24 x 28) per Action Point, 6 px apart. F4 (owner, 7 Dec 2026): a spent AP is the
## owner's empty gem (card part empty_cost_gem: the gold setting around a dark, empty socket), not a dimmed
## gold gem. Before the first turn (capacity 0) two empty gems show. Keeps the same
## fields (ap, ap_start, ap_peak), set_values(ap, start, peak, snap) and the F02-06 slot policy
## (capacity_for / filled_for / spent_for), so the plate keeps its inputs.
## No "x / y AP" text: the lit and dim gems already show it (CLAUDE.md, show don't tell); the count is the
## row's tooltip.
## Gaining: the gem pops into its empty setting (scale 0 -> 1.15 -> 1, 260 ms BACK OUT, 60 ms stagger) with a
## gold ring, `gem_gained`. Spending: the gold gem shrinks a little and fades out of its setting (200 ms),
## leaving the empty gem, with a 3-particle puff, `gem_spent`.
## Reduce motion: changes snap (no pop or puff) but the signals still fire, so the sounds play. A `snap`
## update (a new player / game) is silent. Time comes from `clock`.

## A gem was gained at slot `index` (the moment its pop starts: the chime hook, D6).
signal gem_gained(index: int)
## A gem was spent at slot `index` (the crack hook, D6).
signal gem_spent(index: int)

## Gem width (the slot pitch's base), gem height and the gap between gems (px).
const SOCKET := 24.0
const GEM := 28.0
const GAP := 6.0
## Opacity of the empty gem of a spent AP (full: the owner's empty gem art), and of the idle sockets shown
## before the first turn.
const SPENT_A := 1.0
const IDLE_A := 0.75
## Card part of the empty gem (F4).
const EMPTY_PART := "empty_cost_gem"
## Sockets shown before the first turn.
const IDLE_SLOTS := 2
## Width budget for the gem row; above it the gems shrink (never below MIN_SCALE).
const MAX_ROW_W := 210.0
const MIN_SCALE := 0.35
const GAIN_T := 0.26
const SPEND_T := 0.2
const STAGGER := 0.06
const PUFF_T := 0.35
const POP_PEAK := 1.15
## The topaz palette (kept for the card painters that draw an AP jewel).
const TOPAZ_HI := Color("fff1b0")
const TOPAZ := Color("f2b544")
const TOPAZ_LO := Color("9a6416")
## Alpha of the ghost gem of a pending (next-turn) AP, drawn in a smaller empty setting.
const PENDING_A := 0.4

var ap: int = 0
var ap_start: int = 0
var ap_peak: int = 0
## N batch (16 Nov): AP promised for next turn (Delayed Gratification and the like), drawn as extra
## pending sockets after the row (a dim ghost gem in each) instead of a "next turn +1 AP" text.
var ap_bonus: int = 0
## Seconds clock (tests and the gallery inject a frozen one).
var clock: Callable = func() -> float: return float(Time.get_ticks_usec()) / 1000000.0

## Per-slot animation start times (clock s, stagger included).
var _gain_t0: Dictionary = {}
var _spend_t0: Dictionary = {}
## Puff particles: [pos, vel, t0].
var _puffs: Array = []
var _emitted: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(0, GEM)
	# PASS: the tooltip (the count, since the "AP x/y" label is gone) without taking the plate's clicks.
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(false)


## Slots shown: max(ap_start, ap_peak, ap), never negative (F02-06).
static func capacity_for(p_ap: int, p_start: int, p_peak: int) -> int:
	return maxi(0, maxi(p_ap, maxi(p_start, p_peak)))


## Filled (unspent) slots: ap clamped to the capacity.
static func filled_for(p_ap: int, p_start: int, p_peak: int) -> int:
	return clampi(p_ap, 0, capacity_for(p_ap, p_start, p_peak))


## Spent (cracked socket) slots: capacity - filled.
static func spent_for(p_ap: int, p_start: int, p_peak: int) -> int:
	return capacity_for(p_ap, p_start, p_peak) - filled_for(p_ap, p_start, p_peak)


## Sockets drawn: the capacity, or IDLE_SLOTS dark sockets before the first turn.
static func slots_for(p_ap: int, p_start: int, p_peak: int) -> int:
	var cap := capacity_for(p_ap, p_start, p_peak)
	return cap if cap > 0 else IDLE_SLOTS


## Gem scale for `slots` sockets inside MAX_ROW_W (1 = full size).
static func row_scale(slot_count: int) -> float:
	var full := float(slot_count) * SOCKET + float(maxi(0, slot_count - 1)) * GAP
	return clampf(MAX_ROW_W / maxf(full, 1.0), MIN_SCALE, 1.0)


## Pop scale of a gained gem `t` s into its GAIN_T pop: 0 -> POP_PEAK -> 1 (BACK OUT), 1 after.
static func pop_scale(t: float, d: float = GAIN_T) -> float:
	if t <= 0.0:
		return 0.0
	if t >= d:
		return 1.0
	var k := t / d
	if k < 0.55:
		var u := k / 0.55
		return POP_PEAK * (1.0 - pow(1.0 - u, 3.0))
	var v := (k - 0.55) / 0.45
	return lerpf(POP_PEAK, 1.0, 1.0 - pow(1.0 - v, 2.0))


func capacity() -> int:
	return capacity_for(ap, ap_start, ap_peak)


func filled() -> int:
	return filled_for(ap, ap_start, ap_peak)


## Sockets drawn now.
func slots() -> int:
	return slots_for(ap, ap_start, ap_peak)


## Sockets drawn including the pending next-turn sockets (ap_bonus).
func total_slots() -> int:
	return slots() + maxi(0, ap_bonus)


## Sets the next-turn AP bonus `n` (net; only a gain adds pending sockets) and redraws.
func set_bonus(n: int) -> void:
	if n == ap_bonus:
		return
	ap_bonus = n
	_update_tooltip()
	queue_redraw()


## Count text: "AP 1/2"; before the first turn "AP 0/2" (IDLE_SLOTS). Used for the tooltip.
func ap_text() -> String:
	return "AP %d/%d" % [ap, capacity() if capacity() > 0 else IDLE_SLOTS]


## Sets the AP fields and animates: gained gems pop in, spent gems dim with a puff. `snap` (or
## reduce motion / not in the tree) = no animation.
func set_values(p_ap: int, p_start: int, p_peak: int, snap: bool = false) -> void:
	var old_filled := filled()
	ap = p_ap
	ap_start = p_start
	ap_peak = p_peak
	_update_tooltip()
	var new_filled := filled()
	if UIStyle.reduce_motion and not snap and is_inside_tree():
		# No motion, but the sound hooks still fire (sound is not motion).
		for i in range(old_filled, new_filled):
			gem_gained.emit(i)
		for i in range(old_filled - 1, new_filled - 1, -1):
			gem_spent.emit(i)
	if snap or not is_inside_tree() or UIStyle.reduce_motion:
		_gain_t0.clear()
		_spend_t0.clear()
		_puffs.clear()
		set_process(false)
		queue_redraw()
		return
	var t := _now()
	var k := 0
	for i in range(old_filled, new_filled):
		_spend_t0.erase(i)
		_gain_t0[i] = t + UIStyle.dur(STAGGER) * k
		_emitted.erase("g%d" % i)
		k += 1
	k = 0
	for i in range(old_filled - 1, new_filled - 1, -1):
		_gain_t0.erase(i)
		_spend_t0[i] = t + UIStyle.dur(STAGGER) * k
		_emitted.erase("s%d" % i)
		k += 1
	set_process(true)
	step()


func _update_tooltip() -> void:
	tooltip_text = "Action Points: %d of %d" % [ap, capacity() if capacity() > 0 else IDLE_SLOTS]
	if ap_bonus != 0:
		tooltip_text += "\n%+d AP at the start of your next turn" % ap_bonus


## True while a gem animation runs.
func animating() -> bool:
	return not _gain_t0.is_empty() or not _spend_t0.is_empty() or not _puffs.is_empty()


## Advances to the clock's time (each frame while animating; tests call it after moving the clock).
func step() -> void:
	var t := _now()
	for i in _gain_t0.keys():
		var e: float = t - float(_gain_t0[i])
		if e >= 0.0 and not _emitted.has("g%d" % i):
			_emitted["g%d" % i] = true
			gem_gained.emit(int(i))
		if e >= UIStyle.dur(GAIN_T):
			_gain_t0.erase(i)
	for i in _spend_t0.keys():
		var e: float = t - float(_spend_t0[i])
		if e >= 0.0 and not _emitted.has("s%d" % i):
			_emitted["s%d" % i] = true
			gem_spent.emit(int(i))
			var c := _slot_centre(int(i))
			for j in 3:
				var a := -PI / 2.0 + (float(j) - 1.0) * 0.8
				_puffs.append([c, Vector2(cos(a), sin(a)) * 16.0, t])
		if e >= UIStyle.dur(SPEND_T):
			_spend_t0.erase(i)
	var keep: Array = []
	for p in _puffs:
		if t - float(p[2]) < UIStyle.dur(PUFF_T):
			keep.append(p)
	_puffs = keep
	if not animating():
		set_process(false)
	queue_redraw()


func _process(_d: float) -> void:
	step()


func _now() -> float:
	return float(clock.call())


func _pitch() -> float:
	return (SOCKET + GAP) * row_scale(total_slots())


func _slot_centre(i: int) -> Vector2:
	var s := row_scale(total_slots())
	return Vector2(SOCKET * s / 2.0 + 1.0 + float(i) * _pitch(), size.y / 2.0)


func _draw() -> void:
	var t := _now()
	var n := slots()
	var cap := capacity()
	var full := filled()
	var s := row_scale(total_slots())
	for i in n:
		var c := _slot_centre(i)
		if i < full:
			var g := 1.0
			if _gain_t0.has(i):
				g = pop_scale(t - float(_gain_t0[i]), UIStyle.dur(GAIN_T))
				var e := clampf((t - float(_gain_t0[i])) / UIStyle.dur(GAIN_T), 0.0, 1.0)
				_draw_empty_gem(c, s, SPENT_A)
				if e > 0.0 and e < 1.0:
					draw_arc(c, GEM * s * (0.4 + 0.4 * e), 0.0, TAU, 28, Color(Gilt.GOLD_HI, 0.7 * (1.0 - e)), 1.5, true)
			if g > 0.0:
				_draw_gold_gem(c, s * g, 1.0, 1.0)
		elif _spend_t0.has(i):
			# F4: the gold gem shrinks and fades out of its setting, uncovering the empty gem.
			var k := clampf((t - float(_spend_t0[i])) / UIStyle.dur(SPEND_T), 0.0, 1.0)
			_draw_empty_gem(c, s, SPENT_A * k)
			_draw_gold_gem(c, s * lerpf(1.0, 0.86, k), 1.0 - k, 1.0 - k)
		else:
			_draw_empty_gem(c, s, SPENT_A if cap > 0 else IDLE_A)
	# N batch: next turn's promised AP, as extra ghost gems in smaller empty settings after the row.
	for i in range(n, total_slots()):
		var pc := _slot_centre(i)
		_draw_empty_gem(pc, s * 0.82, IDLE_A)
		_draw_gold_gem(pc, s * 0.82, PENDING_A, 0.0)
	for p in _puffs:
		var e: float = (t - float(p[2])) / UIStyle.dur(PUFF_T)
		var pos: Vector2 = p[0] + (p[1] as Vector2) * e
		draw_circle(pos, 1.5 + 2.5 * e, Color(0.85, 0.62, 0.3, 0.45 * (1.0 - e)), true, -1.0, true)


## One gold cost gem centred on `c` at scale `s`, at opacity `alpha`; `glow` 0..1 adds a soft warm halo
## behind a lit gem.
func _draw_gold_gem(c: Vector2, s: float, alpha: float, glow: float) -> void:
	if s <= 0.01 or alpha <= 0.0:
		return
	var sz := Vector2(SOCKET, GEM) * s
	var r := Rect2(c - sz / 2.0, sz)
	if glow > 0.0:
		draw_circle(c, sz.x * 0.62, Color(Gilt.GOLD_HI, 0.1 * glow), true, -1.0, true)
	var tex := Gilt.part("cost_gem")
	if tex != null:
		draw_texture_rect(tex, r, false, Color(1, 1, 1, alpha))
	else:
		GiltDraw.diamond(self, c, sz.x, sz.y, alpha)


## F4: the empty gem (the owner's empty_cost_gem art: the gold setting, a dark empty socket) centred on `c`
## at scale `s` and opacity `alpha`, in the same box as the gold gem so the two line up exactly.
func _draw_empty_gem(c: Vector2, s: float, alpha: float) -> void:
	if s <= 0.01 or alpha <= 0.0:
		return
	var sz := Vector2(SOCKET, GEM) * s
	var tex := empty_texture()
	if tex != null:
		draw_texture_rect(tex, Rect2(c - sz / 2.0, sz), false, Color(1, 1, 1, alpha))
	else:
		var dark := Color("1a1512")
		GiltDraw.diamond(self, c, sz.x, sz.y, alpha, [dark, dark, dark], Gilt.GOLD_D)


## The empty gem texture (card part EMPTY_PART), or null when the asset is missing.
static func empty_texture() -> Texture2D:
	return Gilt.part(EMPTY_PART)


## Kept for subclasses drawing their own rows (PreviewFacts.CopyGems): an empty slot at scale `s` (F4: the
## empty gem; `lit` slots fully opaque, others at the idle opacity).
func _draw_socket(c: Vector2, s: float, _cracked: bool, lit: bool, _crack_a: float = 1.0) -> void:
	_draw_empty_gem(c, s, SPENT_A if lit else IDLE_A)


## Kept for subclasses: a gem of half-height `r` dimmed by `dim` (0..1) at opacity `alpha`: the gold gem
## fading out of its empty setting as `dim` rises.
func _draw_gem(c: Vector2, r: float, dim: float, alpha: float) -> void:
	var s := r * 2.0 / GEM
	if dim > 0.0:
		_draw_empty_gem(c, s, alpha * dim)
	_draw_gold_gem(c, s, alpha * (1.0 - dim), 1.0 - dim)


## X (local px) where the gem row ends: the free space for the "+N AP" floater starts here.
func row_end_x() -> float:
	var s := row_scale(total_slots())
	return float(total_slots()) * _pitch() - GAP * s + 1.0
