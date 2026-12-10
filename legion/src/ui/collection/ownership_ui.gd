class_name OwnershipUi
extends RefCounted
## Card ownership in the collection screens (owner, 10 Dec 2026, evening; design/card-collection.md): "all cards
## should be locked by default for a custom deck, you must purchase them to unlock them, and you must purchase
## multiple copies to use multiple in a deck". The shared pieces of the Collection, the deck builder, the variant
## picker and the deck previews:
## - is_locked(id): a collectible, non-free card with no copy owned. A locked card is dimmed with a lock badge
##   (set_locked) and stays inspectable. Basic Units (free) and transformation-only forms never lock.
## - BuyChip: the gem price of a copy as a small button ("◆ 150"); buy() makes the purchase through
##   CardCollection.buy_copy with its feedback: gems fly from the top bar's count to the card, the count rolls down
##   (GiltTopBar.GemCount), the lock badge pops off and the card flashes. Not enough gems: the deny sound and a shake.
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


## True when card `id` is locked for custom decks: a collectible card that is not free and has no copy owned.
static func is_locked(id: int) -> bool:
	if not CardDB.has(id) or CardBrowser.is_transform_only(id) or CardCollection.is_free(id):
		return false
	return CardCollection.owned_count(id) <= 0


## The gem price of a copy.
static func price() -> int:
	return int(CardCollection.prices().get("buy", 150))


## True when the player has the gems for a copy.
static func can_afford() -> bool:
	return GemBank.total() >= price()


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

## Dims card widget `w` and lays the lock badge on it (`on`), or lifts both. `animate`: the badge pops off and the
## card flashes (a purchase); at once under Reduce motion.
static func set_locked(w: CardWidget, on: bool, animate: bool = false) -> void:
	if w == null or (w.has_meta(UNLOCK_PENDING) and not on):
		return   # a purchase's gems are still flying to it: the lock lifts as they land
	var badge := w.get_node_or_null("LockBadge") as LockBadge
	if on:
		w.set_meta("locked", true)
		w.modulate = LOCK_TINT if w.get_node_or_null("DisabledBand") == null else Color(0.45, 0.44, 0.43, 0.92)
		if badge == null:
			badge = LockBadge.new()
			badge.name = "LockBadge"
			w.add_child(badge)
		badge.place()
		return
	if not w.has_meta("locked"):
		return
	w.remove_meta("locked")
	var rest := Color(0.62, 0.62, 0.62, 0.92) if w.get_node_or_null("DisabledBand") != null else Color.WHITE
	if badge == null:
		w.modulate = rest
		return
	badge.name = "LockBadgeGone"
	if not animate or UIStyle.reduce_motion or not w.is_inside_tree():
		w.modulate = rest
		badge.queue_free()
		return
	var tw := w.create_tween().set_parallel(true)
	tw.tween_property(w, "modulate", rest, UIStyle.dur(0.35)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	badge.pivot_offset = badge.size / 2.0
	tw.tween_property(badge, "scale", Vector2(1.6, 1.6), UIStyle.dur(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(badge, "modulate:a", 0.0, UIStyle.dur(0.3)).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(badge.queue_free)
	w.fx_flash = 0.9
	w.create_tween().tween_property(w, "fx_flash", 0.0, UIStyle.dur(0.5))


## True while card widget `w` shows as locked.
static func shows_locked(w: CardWidget) -> bool:
	return w != null and w.has_meta("locked") and w.get_node_or_null("LockBadge") != null


# ---------------------------------------------------------------------------------------------------- buying

## Buys a copy of card `id` for the player (CardCollection.buy_copy) with its feedback on `host` (a screen):
## the purchase sound, gems flying from the top bar's count to `target` (the card's widget; none: no flight) and the
## card's lock lifting. Not enough gems (or any other block): the deny sound and a shake of `chip`. Returns the new
## copy ({} when nothing was bought).
static func buy(id: int, host: Control, target: Control = null, chip: Control = null) -> Dictionary:
	var why := CardCollection.buy_block_reason(id)
	if why != "":
		Sfx.play("deny")
		shake(chip)
		return {}
	var before := GemBank.total()
	var copy := CardCollection.buy_copy(id)
	if copy.is_empty():
		Sfx.play("deny")
		shake(chip)
		return {}
	Sfx.play(BUY_SFX)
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

## The lock badge on a locked card: a dark round seal ringed in gold with the gold lock, over the art.
class LockBadge extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var p := get_parent() as Control
		if p != null and not p.resized.is_connected(place):
			p.resized.connect(place)
		place()

	## Sizes and centres the badge for its card's size.
	func place() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var px := clampf(p.size.x * OwnershipUi.LOCK_K, OwnershipUi.LOCK_MIN, OwnershipUi.LOCK_MAX)
		size = Vector2(px, px)
		position = Vector2(p.size.x * OwnershipUi.LOCK_AT.x, p.size.y * OwnershipUi.LOCK_AT.y) - size / 2.0
		pivot_offset = size / 2.0
		# The card's dimming tint reaches its children: the badge undoes it, so the seal reads at full strength.
		var pm := p.modulate
		modulate = Color(1.0 / maxf(pm.r, 0.05), 1.0 / maxf(pm.g, 0.05), 1.0 / maxf(pm.b, 0.05), 1.0)
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0
		GiltDraw.shadow(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55), r * 0.6, r * 0.12, r)
		draw_circle(c, r, Color(0.051, 0.039, 0.035, 0.92))
		draw_arc(c, r - 1.0, 0.0, TAU, 48, Color(Gilt.GOLD, 0.9), 1.5, true)
		draw_arc(c, r - 4.0, 0.0, TAU, 48, Color(Gilt.GOLD, 0.25), 1.0, true)
		var ic := Gilt.icon("lock")
		if ic != null:
			var s := r * 0.95
			draw_texture_rect(ic, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Gilt.GOLD_L)


## The price of a copy as a small button: the gem and the price in Cinzel inside a dark pill with a thin gold line
## (`plus`: a "+" before the gem: one more copy of a card already owned). Hovered: a gold wash and pale gold text.
## Without the gems for it the price reads in ember red and a press is refused (the screen's buy() shakes it).
class BuyChip extends BaseButton:
	const H := 24.0
	const FONT_PX := 13
	var plus := false:
		set(v):
			plus = v
			_refit()
	var price := 150
	var _hover := 0.0
	var _tw: Tween
	var _gem: Texture2D

	func _init(p_plus: bool = false) -> void:
		name = "BuyChip"
		plus = p_plus
		price = OwnershipUi.price()
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Buy a copy"
		_gem = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
		set_meta(Sfx.BUTTON_META, "none")   # the purchase plays its own sound
		mouse_entered.connect(func(): _ease(1.0))
		mouse_exited.connect(func(): _ease(0.0))
		_refit()

	func _refit() -> void:
		custom_minimum_size = Vector2(chip_width(), H)
		size = custom_minimum_size
		queue_redraw()

	## The chip's width for its content.
	func chip_width() -> float:
		var f := Gilt.heading_font(1.0, 700)
		var w := 10.0 + 14.0 + 5.0 + f.get_string_size(str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x + 10.0
		if plus:
			w += 12.0
		return ceilf(w)

	func _ease(to: float) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			_hover = to
			queue_redraw()
			return
		_tw = create_tween()
		_tw.tween_method(func(k: float): _hover = k; queue_redraw(), _hover, to, UIStyle.dur(0.14))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var afford := OwnershipUi.can_afford()
		var fill := Color(0.043, 0.035, 0.031, 0.86).lerp(Color(0.22, 0.16, 0.08, 0.92), _hover * (1.0 if afford else 0.3))
		var line := Color(Gilt.GOLD, 0.45 + 0.45 * _hover) if afford else Color(Gilt.BAD, 0.45)
		GiltDraw.box(self, r, fill, line, H / 2.0)
		var x := 10.0
		var cy := size.y / 2.0
		var txt := Gilt.GOLD_L.lerp(Gilt.IVORY, _hover) if afford else Color(Gilt.BAD, 0.9)
		var f := Gilt.heading_font(1.0, 700)
		if plus:
			draw_line(Vector2(x, cy), Vector2(x + 7.0, cy), txt, 1.5, true)
			draw_line(Vector2(x + 3.5, cy - 3.5), Vector2(x + 3.5, cy + 3.5), txt, 1.5, true)
			x += 12.0
		if _gem != null:
			draw_texture_rect(_gem, Rect2(x, cy - 7.0, 14, 14), false, Color(1, 1, 1, 1.0 if afford else 0.6))
		x += 14.0 + 5.0
		var asc := f.get_ascent(FONT_PX)
		var y := cy + (asc - f.get_descent(FONT_PX)) / 2.0
		draw_string(f, Vector2(x, y), str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, txt)


## A variant as a small round badge (the deck builder's deck cards, the variant picker): Common draws nothing; Foil
## a silver gem, Gilded a gold one, Holographic a turning rainbow; alt art adds a small star.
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


## The gem price of a copy, larger (the Card Details' footer, beside Buy a copy): the gem and the price in Cinzel;
## in ember red without the gems for it.
class PriceTag extends Control:
	const PX := 22.0
	const FONT_PX := 19
	var price := 150
	var _gem: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		price = OwnershipUi.price()
		_gem = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
		var f := Gilt.heading_font(1.5, 700)
		custom_minimum_size = Vector2(PX + 8.0 + f.get_string_size(str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x + 4.0, 30)

	func _draw() -> void:
		var cy := size.y / 2.0
		var afford := OwnershipUi.can_afford()
		if _gem != null:
			draw_texture_rect(_gem, Rect2(0, cy - PX / 2.0, PX, PX), false, Color(1, 1, 1, 1.0 if afford else 0.6))
		var f := Gilt.heading_font(1.5, 700)
		var y := cy + (f.get_ascent(FONT_PX) - f.get_descent(FONT_PX)) / 2.0
		GiltDraw.text(self, f, Vector2(PX + 8.0, y), str(price), FONT_PX, Gilt.GOLD_L if afford else Color(Gilt.BAD, 0.95), 0.6)
