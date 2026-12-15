class_name OwnershipUi
extends RefCounted
## Card ownership in the collection screens (owner, 10 Dec 2026, evening; design/card-collection.md): "all cards
## should be locked by default for a custom deck, you must purchase them to unlock them, and you must purchase
## multiple copies to use multiple in a deck". The shared pieces of the Collection, the deck builder, the variant
## picker and the deck previews:
## - is_locked(id): a collectible, non-free card with no copy owned. A locked card is dimmed with a lock badge
##   (set_locked) and stays inspectable. Basic Units (free) and transformation-only forms never lock.
## - PriceLabel: the gem price under a locked card in the grids, plain (the gem and the number, no box, not a button;
##   owner, 11 Dec 2026). A click on the locked card buys its first copy at once (buy(); owner, 11 Dec 2026: "we
##   don't need the confirmation dialog for unlocking a card, just unlock it with one click").
## - Prices are per card (owner, 11 Dec 2026: "the price of a unit should go up by 50 for every copy you have"):
##   price(id) / can_afford(id) read CardCollection.buy_price, and every price widget takes its card's id.
## - buy(id, host, target): the purchase through CardCollection.buy_copy with its feedback: gems fly from the top
##   bar's count to the card, the count rolls down (GiltTopBar.GemCount), the lock badge pops off and the card flashes.
##   Not enough gems: the deny sound and GemShortDialog (owner, 14 Dec 2026, #13). (The Missing strip's per-card buy
##   chips went on 11 Dec 2026.)
## - variant_name(key) / variant_view(view, key): a variant's label and a card view wearing it (CardCollection's
##   view keys "finish" / "alt_art" / "alt_rarity" / "border", drawn by the card renderer); FinishChip: a variant as a small badge.

## The modulate of a locked card (dimmed and cooled, still readable).
const LOCK_TINT := Color(0.5, 0.48, 0.46, 1.0)
## The lock badge's size against the card's width (clamped to LOCK_MIN..LOCK_MAX px) and its centre on the card.
const LOCK_K := 0.19
const LOCK_MIN := 22.0
const LOCK_MAX := 64.0
const LOCK_AT := Vector2(0.5, 0.4)
## Meta on a card widget whose purchase's gems are in flight (its lock lifts as they land).
const UNLOCK_PENDING := &"unlock_pending"
## Sound of a copy bought (missing file: FALLBACKS borrows the gem pouch's rattle).
const BUY_SFX := "card_buy"
## Owner, 11 Dec 2026: "a more fancy unlock sound when you unlock a card for the first time ... a sparkle clink sound
## too and a little unlock icon animation". The clink, layered on BUY_SFX, starts with the unlock (UnlockFx); its
## strike (~0.14 s into the file) lands as the shackle springs open (UNLOCK_SNAP).
const UNLOCK_SFX := "card_unlock"
## The unlock's length (s; UnlockFx), the moment the shackle has sprung open and the Reduce motion fade.
const UNLOCK_TIME := 0.8
const UNLOCK_SNAP := 0.18
const UNLOCK_FADE := 0.2
## Owner, 11 Dec 2026 (after 0.8.23): "when the card is hovered and they click it the darkening effect and lock should
## quickly fade in then unlock then fade out". A hovered card shows its rules back (no dim, no seal): the unlock first
## turns it to its front with the dim and seal fading back in (UNLOCK_TURN; UNLOCK_LEAD when it was only part turned).
const UNLOCK_LEAD := 0.12
const UNLOCK_TURN := 0.2
## Gems flying from the purse to a bought card: how many, the stagger between them and each one's flight (s).
const FLY_GEMS := 5
const FLY_STAGGER := 0.045
const FLY_TIME := 0.42
const FLY_PX := 18.0

## The variants' names (CardCollection variant keys).
const VARIANT_NAMES := {
	"common": "Common", "foil": "Foil", "gilded": "Gilded", "holo": "Holographic",
	"alt_rare": "Alt art · Rare", "alt_super": "Alt art · Super", "alt_ultra": "Alt art · Ultra",
}
## A variant's badge colour (FinishChip; holo and ultra are drawn as a rainbow).
const VARIANT_COLORS := {
	"common": Color("a89a82"), "foil": Color("cfdbe8"), "gilded": Color("e8b45a"), "holo": Color("c9a0ff"),
	"alt_rare": Color("cfdbe8"), "alt_super": Color("e8b45a"), "alt_ultra": Color("c9a0ff"),
}


## True when card `id` is locked for custom decks: a collectible card that is not free and has no copy owned (Basic
## Units too since the owner's 11 Dec 2026 "Do not unlock the basics by default").
static func is_locked(id: int) -> bool:
	if not CardDB.has(id) or CardBrowser.is_transform_only(id) or CardCollection.is_free(id):
		return false
	return CardCollection.owned_count(id) <= 0


## The gem price of the next copy of card `id` (CardCollection.buy_price: a Unit's rises with the copies owned).
static func price(id: int) -> int:
	return CardCollection.buy_price(id)


## True when the player has the gems for the next copy of card `id`.
static func can_afford(id: int) -> bool:
	return GemBank.total() >= price(id)


## Variant `key`'s name ("Common", "Holographic", "Alt art · Super"...).
static func variant_name(key: String) -> String:
	return String(VARIANT_NAMES.get(key, "Common"))


## Card view `view` wearing variant `key` (and border `border`, "" keeps the view's own): the default keys dropped,
## the variant's set. A copy; `view` is not changed.
static func variant_view(view: Dictionary, key: String, border: String = "") -> Dictionary:
	var v := view.duplicate()
	for k in ["finish", "alt_art", "alt_rarity"]:   # "art" is the card's art itself: never touched
		v.erase(k)
	var p := CardCollection.variant_parts(key)
	var b := border if border != "" else String(view.get("border", "standard"))
	v.erase("border")
	v.merge(CardCollection.view_keys(String(p["finish"]), String(p["art"]), String(p["alt_rarity"]), b), true)
	return v


## Card view `view` with card `id`'s chosen border (CardCollection.border_of; the standard one leaves it out).
static func bordered_view(view: Dictionary, id: int) -> Dictionary:
	var v := view.duplicate()
	var b := CardCollection.border_of(id)
	if b != "standard":
		v["border"] = b
	else:
		v.erase("border")
	return v


# ---------------------------------------------------------------------------------------------------- lock state

## Card widget `w`'s modulate locked ([0]) and at rest ([1]); a disabled card (DisabledBand) keeps its own dim.
static func lock_tints(w: Control) -> Array:
	if w != null and w.get_node_or_null("DisabledBand") != null:
		return [Color(0.45, 0.44, 0.43, 0.92), Color(0.62, 0.62, 0.62, 0.92)]
	return [LOCK_TINT, Color.WHITE]


## Dims card widget `w` and lays the lock badge on it (`on`), or lifts both. `animate` (a purchase): the unlock
## (UnlockFx, with the UNLOCK_SFX clink): the shackle springs open, the seal bounces with a gold glint, floats up and
## fades, the dim lifts and gold glints burst over the card; under Reduce motion the open lock and the dim just fade
## (UNLOCK_FADE). The dim and the badge belong to the card's face: when the
## card turns to its rules back (CardWidget flip_t) they turn away with the face and come back with it (LockBadge).
static func set_locked(w: CardWidget, on: bool, animate: bool = false) -> void:
	if w == null or (w.has_meta(UNLOCK_PENDING) and not on):
		return   # a purchase's gems are still flying to it: the lock lifts as they land
	var badge := w.get_node_or_null("LockBadge") as LockBadge
	if on:
		w.set_meta("locked", true)
		if badge == null:
			badge = LockBadge.new()
			badge.name = "LockBadge"
			w.add_child(badge)
		badge.follow_flip()
		return
	if not w.has_meta("locked"):
		return
	w.remove_meta("locked")
	var rest: Color = lock_tints(w)[1]
	if badge == null:
		w.modulate = rest
		return
	badge.gone = true
	badge.name = "LockBadgeGone"
	if not animate or not w.is_inside_tree():
		w.modulate = rest
		badge.queue_free()
		return
	UnlockFx.start(w, badge, rest)   # it plays the UNLOCK_SFX clink as the lock begins to open


## True while card widget `w` shows as locked.
static func shows_locked(w: CardWidget) -> bool:
	return w != null and w.has_meta("locked") and w.get_node_or_null("LockBadge") != null


# ---------------------------------------------------------------------------------------------------- buying

## Buys a copy of card `id` for the player (CardCollection.buy_copy) with its feedback on `host` (a screen):
## the purchase sound, gems flying from the top bar's count to `target` (the card's widget; none: no flight) and the
## card's lock lifting. Not enough gems: the deny sound and GemShortDialog over `host` (owner, 14 Dec 2026, #13: "would
## you like to purchase more gems?"); any other block: the deny sound and a shake of `chip`. Returns the new copy ({}
## when nothing was bought).
static func buy(id: int, host: Control, target: Control = null, chip: Control = null) -> Dictionary:
	var why := CardCollection.buy_block_reason(id)
	if GemShortDialog.offer_if_short(why, host):
		return {}
	if why != "":
		Sfx.play("deny")
		shake(chip)
		return {}
	var before := GemBank.total()
	var was_locked := is_locked(id)
	var copy := CardCollection.buy_copy(id)
	if copy.is_empty():
		Sfx.play("deny")
		shake(chip)
		return {}
	Sfx.play(BUY_SFX)
	if was_locked and not is_locked(id) and not (target is CardWidget and target.has_meta("locked") and target.is_inside_tree()):
		Sfx.play(UNLOCK_SFX)   # no locked card on screen to open: the clink still marks the first copy
	var counter := gem_counter(host)
	if counter != null and counter.has_method("count_from"):
		counter.call("count_from", before)
	var land := 0.0
	if host != null and target != null:
		land = fly_gems(host, target)
	if target is CardWidget:
		var w := target as CardWidget
		if land > 0.0 and w.has_meta("locked"):
			# The lock pops off as the gems land.
			w.set_meta(UNLOCK_PENDING, true)
			w.get_tree().create_timer(land).timeout.connect(func():
				if is_instance_valid(w):
					w.remove_meta(UNLOCK_PENDING)
					set_locked(w, is_locked(id), true))
		else:
			set_locked(w, is_locked(id), true)
	return copy


## A short horizontal shake of `c` (a refused action). Static under Reduce motion.
static func shake(c: Control) -> void:
	if c == null or UIStyle.reduce_motion or not c.is_inside_tree():
		return
	var x0 := c.position.x
	var tw := c.create_tween()
	for dx in [-5.0, 5.0, -3.0, 3.0, 0.0]:
		tw.tween_property(c, "position:x", x0 + dx, 0.035)


## The top bar gem count on screen under `host` (null when none).
static func gem_counter(host: Node) -> Control:
	if host == null:
		return null
	var root: Node = host.get_tree().current_scene if host.is_inside_tree() and host.get_tree().current_scene != null else host
	for n in [host, root]:
		for c in n.find_children("Gems", "", true, false):
			if c is GiltTopBar.GemCount and (c as Control).is_visible_in_tree():
				return c
	return null


## Gems fly from the top bar's count (else the top right of `host`) into `target`, staggered along a soft arc,
## shrinking as they land. Nothing under Reduce motion. Returns the seconds until the first gem lands (0: no flight).
static func fly_gems(host: Control, target: Control) -> float:
	if UIStyle.reduce_motion or host == null or target == null or not host.is_inside_tree() or not target.is_inside_tree():
		return 0.0
	var tex: Texture2D = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
	if tex == null:
		return 0.0
	var layer := Control.new()
	layer.name = "GemFly"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.z_index = UiLayers.CARD_INSPECTOR + 2
	layer.z_as_relative = false
	host.add_child(layer)
	var origin := layer.get_global_rect().position
	var counter := gem_counter(host)
	var from := (counter.get_global_rect().get_center() if counter != null else
		Vector2(host.get_global_rect().end.x - 120.0, host.get_global_rect().position.y + 40.0)) - origin
	var to := target.get_global_rect().get_center() - origin
	var last := 0.0
	for i in FLY_GEMS:
		var g := TextureRect.new()
		g.texture = tex
		g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g.size = Vector2(FLY_PX, FLY_PX)
		g.pivot_offset = g.size / 2.0
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.position = from - g.size / 2.0
		g.modulate.a = 0.0
		layer.add_child(g)
		var delay := UIStyle.dur(FLY_STAGGER * i)
		var t := UIStyle.dur(FLY_TIME)
		last = maxf(last, delay + t)
		# Each gem bows out to its own side of the straight line (a fan of arcs), then lands at the card's centre.
		var side := (float(i) - (FLY_GEMS - 1) / 2.0) * 34.0
		var mid := (from + to) / 2.0 + (to - from).orthogonal().normalized() * side + Vector2(0, -40)
		var tw := g.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(g, "modulate:a", 1.0, UIStyle.dur(0.06))
		tw.parallel().tween_method(func(k: float):
			var a := from.lerp(mid, k)
			var b := mid.lerp(to, k)
			g.position = a.lerp(b, k) - g.size / 2.0
			g.scale = Vector2.ONE * lerpf(1.15, 0.55, k)
			g.rotation = k * 1.4, 0.0, 1.0, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(g, "modulate:a", 0.0, UIStyle.dur(0.08))
	layer.get_tree().create_timer(last + 0.2).timeout.connect(func():
		if is_instance_valid(layer):
			layer.queue_free())
	return UIStyle.dur(FLY_TIME)


# ---------------------------------------------------------------------------------------------------- pieces

## The lock badge on a locked card: a dark round seal ringed in gold with the gold lock, over the art. It and the
## card's dim are part of the face (owner, 11 Dec 2026: "when a card flips to show the effect, the locked icon and
## dark overlay should flip with it so they can see the effects clearly"): as the card turns (CardWidget.flip_changed)
## the seal narrows with the face and the dim eases off, gone by the time the card is edge on; the rules back shows
## clear and undimmed, and both come back as the front turns back into view.
class LockBadge extends Control:
	## The dim fades over this last stretch of the front's half turn (flip_t), so it is off when the card is edge on.
	const DIM_FROM := 0.3
	## Set as the lock lifts (a purchase): the flip no longer drives it.
	var gone := false
	## The unlock (UnlockFx drives them): the shackle's opening (0 shut .. 1 sprung; overshoots a little), the gold
	## glint (0..1), the rise above its place (px) and the seal's opacity.
	var open_k := 0.0
	var glint := 0.0
	var rise := 0.0
	var alpha := 1.0
	## The icon's cut between shackle and body, and the left leg (the shackle's hinge) in the 16-unit icon.
	const CUT := 6.29 / 16.0
	const LEG_L := 4.1 / 16.0
	const LEG_R := 5.34 / 16.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var p := get_parent() as Control
		if p != null and not p.resized.is_connected(place):
			p.resized.connect(place)
		if p is CardWidget and not (p as CardWidget).flip_changed.is_connected(_on_flip):
			(p as CardWidget).flip_changed.connect(_on_flip)
		follow_flip()

	func _on_flip(_t: float) -> void:
		if not gone:
			follow_flip()

	## How much of the lock shows for flip progress `t` (1 front .. 0 from edge on through the rules back).
	static func lock_k(t: float) -> float:
		return 1.0 - smoothstep(DIM_FROM, 0.5, t)

	## Dims the card and turns the seal for the card's flip now (front: full lock; back: none).
	func follow_flip() -> void:
		var w := get_parent() as Control
		if w == null:
			return
		var t := float((w as CardWidget).flip_t) if w is CardWidget else 0.0
		var tints := OwnershipUi.lock_tints(w)
		w.modulate = (tints[1] as Color).lerp(tints[0], lock_k(t))
		place()
		visible = t < 0.5
		scale = Vector2(absf(cos(t * PI)), 1.0)   # printed on the face: it narrows as the face turns

	## Sizes and centres the badge for its card's size.
	func place() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var px := clampf(p.size.x * OwnershipUi.LOCK_K, OwnershipUi.LOCK_MIN, OwnershipUi.LOCK_MAX)
		size = Vector2(px, px)
		position = Vector2(p.size.x * OwnershipUi.LOCK_AT.x, p.size.y * OwnershipUi.LOCK_AT.y) - size / 2.0 - Vector2(0, rise)
		pivot_offset = size / 2.0
		# The card's dimming tint reaches its children: the badge undoes it, so the seal reads at full strength.
		var pm := p.modulate
		modulate = Color(1.0 / maxf(pm.r, 0.05), 1.0 / maxf(pm.g, 0.05), 1.0 / maxf(pm.b, 0.05), alpha)
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0
		if glint > 0.0:   # the unlock's gold glint: a warm bloom behind the seal (the spin's soft radial glow)
			var g := r * 4.2
			draw_texture_rect(CardSpinFx.radial(Gilt.GOLD), Rect2(c - Vector2(g, g) / 2.0, Vector2(g, g)), false,
				Color(1, 1, 1, 0.9 * glint))
		GiltDraw.shadow(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55), r * 0.6, r * 0.12, r)
		draw_circle(c, r, Color(0.051, 0.039, 0.035, 0.92))
		draw_arc(c, r - 1.0, 0.0, TAU, 48, Color(Gilt.GOLD, 0.9).lerp(Gilt.GOLD_L, glint), 1.5 + 1.0 * glint, true)
		draw_arc(c, r - 4.0, 0.0, TAU, 48, Color(Gilt.GOLD, 0.25 + 0.4 * glint), 1.0, true)
		var ic := Gilt.icon("lock")
		if ic == null:
			return
		var s := r * 0.95
		var at := c - Vector2(s, s) / 2.0
		var col: Color = Gilt.GOLD_L.lerp(Gilt.IVORY, glint * 0.6)
		if open_k <= 0.0:
			draw_texture_rect(ic, Rect2(at, Vector2(s, s)), false, col)
			return
		# Open: the icon drawn in two pieces, the body where it was and the shackle lifted and swung up about its left
		# leg (the hinge), a gold stub keeping that leg seated in the body.
		var ts := ic.get_size()
		draw_texture_rect_region(ic, Rect2(at + Vector2(0, s * CUT), Vector2(s, s * (1.0 - CUT))),
			Rect2(0, ts.y * CUT, ts.x, ts.y * (1.0 - CUT)), col)
		var lift := s * 0.13 * open_k
		var hinge := at + Vector2(s * (LEG_L + LEG_R) / 2.0, s * CUT)
		draw_rect(Rect2(at.x + s * LEG_L, hinge.y - lift, s * (LEG_R - LEG_L), lift + 1.0), col)
		var xf := Transform2D(-0.55 * open_k, hinge - Vector2(0, lift)) * Transform2D(0.0, -hinge)
		draw_set_transform_matrix(xf)
		draw_texture_rect_region(ic, Rect2(at, Vector2(s, s * CUT)), Rect2(0, 0, ts.x, ts.y * CUT), col)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if glint > 0.0:   # a star glint catching the seal's rim as the shackle springs
			CardSpinFx.sparkle(self, c + Vector2(r, -r) * 0.72, r * 0.75 * glint, glint, Gilt.GOLD_L)


## A card's first copy unlocking (owner, 11 Dec 2026: "a more fancy unlock sound ... and a little unlock icon
## animation"; OwnershipUi.set_locked with `animate`), laid over the card (`w`) for UNLOCK_TIME and then freed with the
## lock badge. One clock (set_t) drives the whole piece, in the Gilt gold:
## - the seal tenses (0..0.07 s), then the shackle springs open about its hinge with a bounce of the seal and a gold
##   glint (open by UNLOCK_SNAP, as the clink strikes); the seal settles, floats up and fades (0.42..0.8 s);
## - the card's dim lifts with a soft fade (0.12..0.55 s) and a light flash;
## - a few gold glints burst out over the card from the lock (CardSpinFx.sparkle, the spin's glint) and twinkle out.
## Reduce motion: the lock shows open, then it and the dim just fade over UNLOCK_FADE (no movement, no glints).
## A hovered card (turned to its rules back, no dim or seal; owner, 11 Dec 2026, after 0.8.23): first a lead-in
## (`lead`: UNLOCK_TURN, UNLOCK_LEAD if only part turned) turns it to its front as the dim and the seal fade back in,
## then the unlock above runs (the clink with it), and if the pointer is still on the card it turns back to its rules
## (its hover kept). Under Reduce motion the card turns at once and the seal and dim only fade in, then out.
class UnlockFx extends Control:
	## The glints: [angle (rad), reach (x the card's width), size (px at a 200 px card), delay (s)]. Fixed, so every
	## unlock is the same tasteful burst.
	const GLINTS := [[-1.75, 0.34, 16.0, 0.0], [-0.55, 0.40, 12.0, 0.03], [0.35, 0.33, 14.0, 0.06], [1.2, 0.42, 10.0, 0.02],
		[2.05, 0.36, 15.0, 0.05], [2.85, 0.41, 11.0, 0.01], [-2.6, 0.30, 13.0, 0.07]]
	const GLINT_FROM := 0.12
	const GLINT_LIFE := 0.55
	var card: Control
	var badge: LockBadge
	var dim_from := Color.WHITE
	var rest := Color.WHITE
	var still := false
	## The clock (s on the UNLOCK_TIME scale; set_t).
	var t := 0.0
	## The hovered card's lead-in before the unlock proper (s; 0: the lock was showing), the card's turn and modulate
	## when it began, and its dimmed tint.
	var lead := 0.0
	var turned := 0.0
	var start_mod := Color.WHITE
	var locked := Color.WHITE
	var _clinked := false

	## Starts the unlock of card `w` whose lock `p_badge` is lifting to modulate `p_rest`. Returns the piece.
	static func start(w: Control, p_badge: LockBadge, p_rest: Color) -> UnlockFx:
		var fx := UnlockFx.new()
		fx.name = "UnlockFx"
		fx.card = w
		fx.badge = p_badge
		fx.dim_from = w.modulate
		fx.start_mod = w.modulate
		fx.locked = OwnershipUi.lock_tints(w)[0]
		fx.rest = p_rest
		fx.still = UIStyle.reduce_motion
		if w is CardWidget and (w as CardWidget).flip_t > 0.001:
			# Hovered (turned to its rules): take the turn over from the hover's flip and bring the lock back first.
			fx.turned = (w as CardWidget).flip_t
			fx.lead = OwnershipUi.UNLOCK_TURN if fx.turned > 0.5 else OwnershipUi.UNLOCK_LEAD
			fx.dim_from = fx.locked
			fx.stop_turn()
			if fx.still:
				(w as CardWidget).flip_t = 0.0
		w.add_child(fx)
		fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var end := fx.lead + (OwnershipUi.UNLOCK_FADE if fx.still else OwnershipUi.UNLOCK_TIME)
		var tw := fx.create_tween()
		tw.tween_method(fx.set_t, 0.0, end, UIStyle.dur(end))
		tw.tween_callback(fx.finish)
		fx.set_t(0.0)
		return fx

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Stops the card's own hover turn (CardWidget's "flip_tw" tween), so the unlock drives flip_t.
	func stop_turn() -> void:
		if card == null or not is_instance_valid(card):
			return
		var ft = card.get_meta(&"flip_tw", null)
		if ft is Tween and (ft as Tween).is_valid():
			(ft as Tween).kill()

	## How far `x` is through [a, b] (0..1, clamped).
	static func phase(x: float, a: float, b: float) -> float:
		return clampf((x - a) / (b - a), 0.0, 1.0)

	## A spring's ease out with a little overshoot (Tween.TRANS_BACK, EASE_OUT) at `k` (0..1).
	static func back_out(k: float) -> float:
		var c := 1.70158
		var u := k - 1.0
		return 1.0 + (c + 1.0) * u * u * u + c * u * u

	## Sets the clock to `p_t` seconds and poses the card, the seal and the glints for it.
	func set_t(p_t: float) -> void:
		t = p_t
		if card == null or not is_instance_valid(card):
			return
		var b := badge if badge != null and is_instance_valid(badge) else null
		if b != null:
			b.visible = true   # a hovered card's flip had hidden it with the face
		if t < lead:
			_lead_in(b)
			return
		if lead > 0.0 and card is CardWidget:
			stop_turn()   # the pointer left and came back meanwhile: the face stays up until the end
			(card as CardWidget).flip_t = 0.0
		if not _clinked:
			_clinked = true
			Sfx.play(OwnershipUi.UNLOCK_SFX)   # its strike lands on the shackle's snap (UNLOCK_SNAP)
		var u := t - lead
		if still:
			var k := phase(u, 0.0, OwnershipUi.UNLOCK_FADE)
			card.modulate = dim_from.lerp(rest, k)
			if b != null:
				b.open_k = 1.0
				b.alpha = 1.0 - k
				b.place()
			queue_redraw()
			return
		card.modulate = dim_from.lerp(rest, smoothstep(0.12, 0.55, u))
		if b != null:
			var spring := phase(u, 0.07, OwnershipUi.UNLOCK_SNAP)
			b.open_k = back_out(spring) if spring > 0.0 else 0.0
			b.glint = phase(u, 0.08, 0.18) * (1.0 - phase(u, 0.2, 0.5))
			# Tense, bounce up past full size, settle, then shrink a touch as it floats away.
			var sc := 1.0 - 0.06 * phase(u, 0.0, 0.07)
			sc += 0.22 * back_out(spring) * (1.0 - 0.55 * phase(u, 0.2, 0.4)) if spring > 0.0 else 0.0
			sc -= 0.12 * phase(u, 0.42, 0.8)
			b.scale = Vector2(sc, sc)
			var away := phase(u, 0.42, 0.8)
			b.rise = card.size.y * 0.08 * away * away
			b.alpha = 1.0 - smoothstep(0.45, 0.8, u)
			b.place()
		if u >= 0.12 and card is CardWidget:
			(card as CardWidget).fx_flash = 0.3 * (1.0 - phase(u, 0.14, 0.5)) * phase(u, 0.12, 0.14)
		queue_redraw()

	## The hovered card's lead-in at clock t (< lead): it turns to its front (at once under Reduce motion) and the dim
	## and the shut seal fade back in as the face comes into view.
	func _lead_in(b: LockBadge) -> void:
		var k := phase(t, 0.0, lead)
		var ft := 0.0
		if not still and card is CardWidget:
			var e := 0.5 - 0.5 * cos(k * PI)   # sine in-out, as the hover's own turn
			ft = lerpf(turned, 0.0, e)
			(card as CardWidget).flip_t = ft
		var show := smoothstep(0.0, 1.0, k) * LockBadge.lock_k(ft)
		card.modulate = start_mod.lerp(locked, show)
		if b != null:
			b.open_k = 0.0
			b.glint = 0.0
			b.rise = 0.0
			b.visible = ft < 0.5
			b.scale = Vector2.ONE if still else Vector2(absf(cos(ft * PI)), 1.0)   # printed on the face: turns with it
			b.alpha = show
			b.place()
		queue_redraw()

	## Ends the unlock: the card at rest, the seal and the piece gone; a hovered card the pointer is still on turns
	## back to its rules (its hover kept).
	func finish() -> void:
		if card != null and is_instance_valid(card):
			card.modulate = rest
			if card is CardWidget:
				var cw := card as CardWidget
				cw.fx_flash = 0.0
				if lead > 0.0 and cw.flip_on_hover and cw.pointer_inside():
					if UIStyle.reduce_motion:
						stop_turn()
						cw.flip_t = 1.0
					else:
						UIStyle.restart_tween(cw, &"flip_tw").tween_property(cw, "flip_t", 1.0, UIStyle.dur(0.32)) \
							.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if badge != null and is_instance_valid(badge):
			badge.queue_free()
		queue_free()

	## The lock's centre on the card.
	func origin() -> Vector2:
		return Vector2(size.x * OwnershipUi.LOCK_AT.x, size.y * OwnershipUi.LOCK_AT.y)

	func _draw() -> void:
		if still or card == null or not is_instance_valid(card):
			return
		# The card's tint reaches this layer too: undo it so the gold stays bright while the dim lifts.
		var pm := card.modulate
		var undo := Color(1.0 / maxf(pm.r, 0.05), 1.0 / maxf(pm.g, 0.05), 1.0 / maxf(pm.b, 0.05), 1.0)
		var o := origin()
		var u := size.x / 200.0
		for g in GLINTS:
			var lt := (t - lead - GLINT_FROM - float(g[3])) / GLINT_LIFE
			if lt <= 0.0 or lt >= 1.0:
				continue
			var out := 1.0 - pow(1.0 - lt, 3.0)
			var pos := o + Vector2.from_angle(float(g[0])) * Vector2(1.0, 1.15) * size.x * float(g[1]) * (0.25 + 0.75 * out)
			var pop := sin(lt * PI)   # grows in, twinkles out
			var col := Color("f3c95a") * undo
			col.a = 1.0
			CardSpinFx.sparkle(self, pos, float(g[2]) * u * (0.4 + 0.8 * pop), pop, col)


## The gem price under a locked card in the collection grids (owner, 11 Dec 2026: "the gem price underneath a card
## should not be a button and not have the border/background, just the number and the icon"): the gem and the price
## in Cinzel, pale gold, in ember red without the gems for a copy. Takes no input (a click on the card buys).
## `card_id` (set_card): the card it prices.
class PriceLabel extends Control:
	const GEM := 14.0
	const GAP := 5.0
	const FONT_PX := 14
	var card_id := -1
	var price := 150
	var _gem: Texture2D
	## Whether it was last drawn affordable (the grids redraw it when the gems change).
	var drawn_afford := true

	func _init() -> void:
		name = "Price"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		price = OwnershipUi.price(card_id)
		_gem = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
		custom_minimum_size = Vector2(label_width(), 20)
		size = custom_minimum_size

	## Prices card `id` (its next copy) and refits.
	func set_card(id: int) -> void:
		card_id = id
		refresh()

	## Reads its card's price again (after a purchase).
	func refresh() -> void:
		price = OwnershipUi.price(card_id)
		custom_minimum_size.x = label_width()
		queue_redraw()

	## The width the gem and the number take.
	func label_width() -> float:
		var f := Gilt.heading_font(1.0, 700)
		return ceilf(GEM + GAP + f.get_string_size(GemBank.text(price), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x)

	## True when it shows in ember red (the gems are short).
	func short() -> bool:
		return GemBank.total() < price

	## Redraws when the purse crossed the price since the last draw.
	func sync_afford() -> void:
		if drawn_afford != (GemBank.total() >= price):
			queue_redraw()

	func _draw() -> void:
		var afford := GemBank.total() >= price
		drawn_afford = afford
		var cy := size.y / 2.0
		if _gem != null:
			draw_texture_rect(_gem, Rect2(0, cy - GEM / 2.0, GEM, GEM), false, Color(1, 1, 1, 1.0 if afford else 0.6))
		var f := Gilt.heading_font(1.0, 700)
		var y := cy + (f.get_ascent(FONT_PX) - f.get_descent(FONT_PX)) / 2.0
		GiltDraw.text(self, f, Vector2(GEM + GAP, y), GemBank.text(price), FONT_PX, Gilt.GOLD_L if afford else Color(Gilt.BAD, 0.95), 0.5)


## A variant as a small round badge beside its name (the variant picker's labels; never on a card, owner 11 Dec
## 2026): Common draws nothing; Foil a silver gem, Gilded a gold one, Holographic a turning rainbow; alt art adds a
## small star.
class FinishChip extends Control:
	var key := "common":
		set(v):
			key = v
			visible = v != "common" and v != ""
			queue_redraw()

	func _init(p_key: String = "common", px: float = 16.0) -> void:
		name = "FinishChip"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(px, px)
		size = custom_minimum_size
		key = p_key
		tooltip_text = ""

	func _draw() -> void:
		if key == "common" or key == "":
			return
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		draw_circle(c + Vector2(0, 1), r, Color(0, 0, 0, 0.5))
		draw_circle(c, r, Color(0.051, 0.039, 0.035, 0.95))
		var inner := r - 2.5
		if key == "holo" or key == "alt_ultra":
			var n := 6
			var cols := [Color("ff7a8a"), Color("ffc46b"), Color("f6f08a"), Color("7be0a0"), Color("7ab8ff"), Color("c9a0ff")]
			for i in n:
				var a0 := TAU * i / n - PI / 2.0
				var pts := PackedVector2Array([c])
				for s in 5:
					pts.append(c + Vector2.from_angle(a0 + TAU / n * s / 4.0) * inner)
				draw_colored_polygon(pts, cols[i])
		else:
			var col: Color = OwnershipUi.VARIANT_COLORS.get(key, Gilt.MUTED)
			draw_circle(c, inner, col.darkened(0.25))
			draw_circle(c + Vector2(-inner * 0.25, -inner * 0.25), inner * 0.55, col.lightened(0.25))
		draw_arc(c, r - 0.75, 0.0, TAU, 32, Color(Gilt.GOLD_L, 0.85), 1.2, true)
		if key.begins_with("alt_"):
			var s := r * 0.55
			var pts := PackedVector2Array()
			for i in 10:
				var rr := s if i % 2 == 0 else s * 0.45
				pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * rr)
			draw_colored_polygon(pts, Color(1, 1, 1, 0.95))


## A gem price, larger (BuyCardDialog under its card; the Missing strip's Buy missing total): the gem and the price
## in Cinzel; in ember red without the gems for it. `p_id`: the card whose next copy it prices; set_price() shows any
## sum (the Missing strip's total).
class PriceTag extends Control:
	const PX := 22.0
	const FONT_PX := 19
	var price := 150
	var _gem: Texture2D

	func _init(p_id: int = -1) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gem = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
		set_price(OwnershipUi.price(p_id))

	## Shows `p` gems, refitted to the number.
	func set_price(p: int) -> void:
		price = p
		custom_minimum_size = Vector2(tag_width(), 30)
		queue_redraw()

	## The width the gem and the number take.
	func tag_width() -> float:
		var f := Gilt.heading_font(1.5, 700)
		return PX + 8.0 + f.get_string_size(GemBank.text(price), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x + 4.0

	## True when the player has the gems for the price it shows.
	func affordable() -> bool:
		return GemBank.total() >= price

	func _draw() -> void:
		var cy := size.y / 2.0
		var afford := affordable()
		if _gem != null:
			draw_texture_rect(_gem, Rect2(0, cy - PX / 2.0, PX, PX), false, Color(1, 1, 1, 1.0 if afford else 0.6))
		var f := Gilt.heading_font(1.5, 700)
		var y := cy + (f.get_ascent(FONT_PX) - f.get_descent(FONT_PX)) / 2.0
		GiltDraw.text(self, f, Vector2(PX + 8.0, y), GemBank.text(price), FONT_PX, Gilt.GOLD_L if afford else Color(Gilt.BAD, 0.95), 0.6)
