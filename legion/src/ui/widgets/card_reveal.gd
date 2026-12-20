class_name CardReveal
extends RefCounted
## The one-by-one reveal of a big list of cards (owner, 9 Dec 2026, batch 4: "looking at a pile the cards all animate
## in one by one, I like this animation, it should be for every time you view a big list of cards ... everywhere
## except the deck builder / card list"). It began as the pile browser's opening deal (design review #90) and is
## shared by every card list viewer: the pile browser and the side panel's pile list, the View deck modals (series,
## draft, campaign map), the rewards' deck grids and the big options modal.
##
## Each card of the list appears in turn, STEP apart: a CardWidget glides from `from` (a global point, e.g. the pile
## on the board; default: RISE px below its place) into its slot, growing from START_SCALE with a soft overshoot; any
## other Control (a list row) fades in while settling from ROW_SCALE. One soft card_draw cue plays for the whole list
## (through Sfx, the audio event system). Only the cards in sight are staggered: the ones scrolled out of view show at
## once, and the stagger shrinks for a long list so the last card starts by MAX_SPREAD (40 cards never drag).
## Under reduce motion nothing animates: the list shows at once.
##
##     CardReveal.play(self, grid.get_children())             # rise into place
##     CardReveal.play(self, widgets, pile.get_global_rect().get_center())   # deal out of the pile
##     CardReveal.cancel(self)                                 # before rebuilding the list: settles it at once
##
## The reveal is keyed on `host` (the viewer that owns the list): a new play() or cancel() on the same host ends the
## previous one first, and freeing the host ends it.

## Gap (s) between two cards' starts, at most (#90's deal).
const STEP := 0.03
## The last card in sight starts at most this long (s) after the first: a long list staggers more tightly.
const MAX_SPREAD := 0.45
## A card's start scale, and how far (px) below its place it rises from when there is no source point.
const START_SCALE := 0.4
const RISE := 60.0
## A list row's start scale (it fades in as it settles).
const ROW_SCALE := 0.96
## Level (dB) of the one card_draw cue.
const SOUND_DB := -8.0

const _GEN := &"card_reveal_gen"
const _ITEMS := &"card_reveal_items"
const _TWEEN := &"card_reveal_tween"


## Gap (s, before the fast-animations option) between two cards' starts in a reveal of `n` cards in sight.
static func step_for(n: int) -> float:
	if n <= 1:
		return 0.0
	return minf(STEP, MAX_SPREAD / float(n - 1))


## Start delay (s, before the fast-animations option) of card `i` of `n` in sight.
static func delay_for(i: int, n: int) -> float:
	return step_for(n) * float(clampi(i, 0, maxi(n - 1, 0)))


## How long (s) one card takes to land (the card_move motion token).
static func card_time() -> float:
	return UIStyle.motion("card_move")


## How long (s) one list row takes to settle (the slide motion token).
static func row_time() -> float:
	return UIStyle.motion("slide")


## Time (s) from the start until the last of `n` cards in sight has landed (fast-animations option applied).
static func total_for(n: int) -> float:
	if n <= 0:
		return 0.0
	return UIStyle.dur(delay_for(n - 1, n)) + card_time()


## Reveals `items` (Controls in list order) one by one; returns true when a reveal was started. The items are hidden
## at once and start moving two frames later, once their containers have placed them. Under reduce motion, or with
## nothing to show, nothing is hidden and false is returned. `sound` false leaves the card_draw cue out.
static func play(host: Node, items: Array, from: Vector2 = Vector2.INF, sound: bool = true) -> bool:
	if host == null or not is_instance_valid(host):
		return false
	cancel(host)
	var list: Array = items.filter(func(x): return x is Control and is_instance_valid(x) and not (x as Node).is_queued_for_deletion())
	if list.is_empty() or not host.is_inside_tree() or UIStyle.reduce_motion:
		return false
	for c in list:
		(c as Control).modulate.a = 0.0
	var gen := int(host.get_meta(_GEN, 0)) + 1
	host.set_meta(_GEN, gen)
	host.set_meta(_ITEMS, list)
	var tree := host.get_tree()
	# Two frames: a frame without a physics step runs process_frame before the containers' deferred sort, so the
	# items would not be in place yet after one.
	var start := _start.bind(host.get_instance_id(), gen, from, sound)   # by id: the host may be freed meanwhile
	var arm := func() -> void:
		if not tree.process_frame.is_connected(start):   # the first frame can reach this twice in one emission
			tree.process_frame.connect(start, CONNECT_ONE_SHOT)
	tree.process_frame.connect(arm, CONNECT_ONE_SHOT)
	return true


## True while `host` has a reveal waiting to start or running.
static func is_playing(host: Node) -> bool:
	return host != null and is_instance_valid(host) and host.has_meta(_ITEMS)


## The running reveal's tween on `host` (null when none is running; tests).
static func tween_of(host: Node) -> Tween:
	if host == null or not is_instance_valid(host) or not host.has_meta(_TWEEN):
		return null
	var tw = host.get_meta(_TWEEN)
	return tw if tw is Tween and (tw as Tween).is_valid() else null


## Ends `host`'s reveal (if any) at once: every card shown in its place.
static func cancel(host: Node) -> void:
	if host == null or not is_instance_valid(host):
		return
	if not host.has_meta(_ITEMS):
		return
	var tw := tween_of(host)
	if tw != null:
		tw.kill()
	host.set_meta(_GEN, int(host.get_meta(_GEN, 0)) + 1)   # a reveal still waiting for its frames never starts
	_settle(host)


static func _start(host_id: int, gen: int, from: Vector2, sound: bool) -> void:
	var host := instance_from_id(host_id) as Node
	if host == null or not host.is_inside_tree() or int(host.get_meta(_GEN, 0)) != gen:
		return
	var shown: Array = []
	for c in _items(host):
		if _in_sight(c):
			shown.append(c)
		else:
			c.modulate.a = 1.0
	if shown.is_empty():
		_settle(host)
		return
	if sound:
		Sfx.play("card_draw", SOUND_DB)
	var tw := host.create_tween().set_parallel(true)
	host.set_meta(_TWEEN, tw)
	var n := shown.size()
	for i in n:
		var at := UIStyle.dur(delay_for(i, n))
		if shown[i] is CardWidget:
			_deal_card(tw, shown[i] as CardWidget, at, from)
		else:
			_fade_row(tw, shown[i] as Control, at)
	tw.chain().tween_callback(func():
		if is_instance_valid(host) and int(host.get_meta(_GEN, 0)) == gen:
			_settle(host))


## A card glides from `from` (or RISE below) into its slot and grows from START_SCALE, starting after `at` s.
static func _deal_card(tw: Tween, w: CardWidget, at: float, from: Vector2) -> void:
	var off := (from - w.get_global_rect().get_center()) if from.is_finite() else Vector2(0, RISE)
	var parent := w.get_parent() as CanvasItem
	if parent != null:
		off = parent.get_global_transform().basis_xform_inv(off)
	var d := card_time()
	w.pivot_offset = w.size / 2.0
	tw.tween_callback(func() -> void:
		if is_instance_valid(w):
			w.fx_offset = off
			w.scale = Vector2(START_SCALE, START_SCALE)
			w.modulate.a = 1.0).set_delay(at)
	tw.tween_property(w, "fx_offset", Vector2.ZERO, d).from(off).set_delay(at).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2.ONE, d).from(Vector2(START_SCALE, START_SCALE)).set_delay(at) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A list row fades in while it settles from ROW_SCALE, starting after `at` s.
static func _fade_row(tw: Tween, c: Control, at: float) -> void:
	var d := row_time()
	c.pivot_offset = c.size / 2.0
	tw.tween_property(c, "modulate:a", 1.0, d).from(0.0).set_delay(at).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, d).from(Vector2(ROW_SCALE, ROW_SCALE)).set_delay(at) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


## True when `c` is (at least partly) in sight: inside its nearest ScrollContainer, else inside the viewport.
static func _in_sight(c: Control) -> bool:
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return r.intersects((p as Control).get_global_rect())
		p = p.get_parent()
	return r.intersects(c.get_viewport_rect())


static func _items(host: Node) -> Array:
	var list: Array = host.get_meta(_ITEMS, [])
	return list.filter(func(x): return is_instance_valid(x))


## Every card shown, full size, in its place (its container sorts it again), and the host's reveal state cleared.
static func _settle(host: Node) -> void:
	var parents := {}
	for c in _items(host):
		var ctl := c as Control
		ctl.modulate.a = 1.0
		ctl.scale = Vector2.ONE
		if ctl is CardWidget:
			(ctl as CardWidget).fx_offset = Vector2.ZERO
		var p := ctl.get_parent()
		if p is Container:
			parents[p] = true
	for p in parents:
		if is_instance_valid(p):
			(p as Container).queue_sort()
	host.remove_meta(_ITEMS)
	if host.has_meta(_TWEEN):
		host.remove_meta(_TWEEN)
