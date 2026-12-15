class_name CustomiseParts
extends RefCounted
## The pieces of the Customise Card screen (CustomiseCardScreen; owner, 10 Dec 2026 evening, design/card-collection.md,
## design card-customisation.png): the finish swatches, the variant tiles of YOUR COLLECTION, the gem price buttons
## (SPIN, BUY A COPY), the ORIGINAL ART / ALT ART pill, the border chooser's framed chips and the twinkling sparkles.
## Display and input only: the screen owns the flow and calls CardCollection; nothing here changes game state.

## The finish swatch colours (design: the 11-16 px diagonal swatches; Common is flat).
const SWATCH := {
	"common": [Color("6e6353")],
	"foil": [Color("8a96a8"), Color("f2f6ff"), Color("8a96a8")],
	"gilded": [Color("a87b3e"), Color("ffe9a0"), Color("a87b3e")],
	"holo": [Color("ff5a7a"), Color("ffb25a"), Color("f8f07a"), Color("6af0a0"), Color("5ad0ff"), Color("8a7aff"),
		Color("ff6ae0")],
}
## A variant tile's outline by its finish look (design: Common the house line, Foil frost, Gilded gold, Holo lilac).
const OUTLINE := {"common": Color(0.788, 0.631, 0.369, 0.4), "foil": Color("dde6f0"), "gilded": Color("f3c95a"),
	"holo": Color("c9a6f5")}
## The spin odds' names (design "SPIN ODDS").
const FINISH_NAMES := {"common": "Common", "foil": "Foil", "gilded": "Gilded", "holo": "Holographic"}
## The tiles' short names, by variant key.
const TILE_NAMES := {"common": "Common", "foil": "Foil", "gilded": "Gilded", "holo": "Holo", "alt_rare": "Rare",
	"alt_super": "Super", "alt_ultra": "Ultra"}
## The border chooser's names.
const BORDER_NAMES := {"standard": "Standard", "bronze": "Bronze", "silver": "Silver", "gold": "Gold",
	"elemental": "Elemental"}
## Each metal border's gradient (dark, light, dark) for the chooser's chips and the mastery track's icons.
const METAL := {
	"standard": [Color("6e5532"), Color("d4af6a"), Color("7a5f34")],
	"bronze": [Color("6b3d1f"), Color("e3a172"), Color("7a4524")],
	"silver": [Color("6f7886"), Color("f2f6ff"), Color("8a96a8")],
	"gold": [Color("9c6f2e"), Color("fff0b0"), Color("b8862e")],
}
## The mastery rewards' accent (track icons): the metal's light tone; the icon and the placeholder get their own.
const REWARD_TINT := {"border_bronze": Color("d99a64"), "icon": Color("f3dda4"), "border_silver": Color("dde6f0"),
	"border_gold": Color("f3c95a"), "summon_anim": Color("d9a8f0")}
## The gem art of the price buttons.
const GEM_ART := "res://assets/art/ui/gem_small.png"

static var _tex_cache := {}


## A diagonal gradient texture of finish `finish` (the design's -135deg swatch), cached.
static func swatch_texture(finish: String) -> Texture2D:
	if _tex_cache.has(finish):
		return _tex_cache[finish]
	var cols: Array = SWATCH.get(finish, SWATCH["common"])
	var g := Gradient.new()
	if cols.size() == 1:
		g.colors = PackedColorArray([cols[0], cols[0]])
		g.offsets = PackedFloat32Array([0.0, 1.0])
	else:
		var cs := PackedColorArray()
		var os := PackedFloat32Array()
		# The design's stops sit between 14.6 % and 85.4 % of the diagonal.
		for i in cols.size():
			cs.append(cols[i])
			os.append(lerpf(0.146, 0.854, float(i) / float(cols.size() - 1)))
		g.colors = cs
		g.offsets = os
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill_from = Vector2(1, 0)
	t.fill_to = Vector2(0, 1)
	_tex_cache[finish] = t
	return t


## The points of a rounded rectangle (`seg` segments per corner).
static func rounded(rect: Rect2, r: float, seg: int = 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	r = minf(r, minf(rect.size.x, rect.size.y) / 2.0)
	var cs := [rect.position + Vector2(rect.size.x - r, r), rect.position + Vector2(rect.size.x - r, rect.size.y - r),
		rect.position + Vector2(r, rect.size.y - r), rect.position + Vector2(r, r)]
	var a0 := [-PI / 2.0, 0.0, PI / 2.0, PI]
	for k in 4:
		for i in seg + 1:
			var a: float = a0[k] + PI / 2.0 * float(i) / float(seg)
			pts.append(cs[k] + Vector2(cos(a), sin(a)) * r)
	return pts


## Draws a finish swatch (the gradient in a rounded square with the design's faint white rim) into `rect`.
static func draw_swatch(ci: CanvasItem, rect: Rect2, finish: String, alpha: float = 1.0, radius: float = 3.0) -> void:
	var pts := rounded(rect, radius, 3)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - rect.position) / rect.size)
	ci.draw_colored_polygon(pts, Color(1, 1, 1, alpha), uvs, swatch_texture(finish))
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	ci.draw_polyline(closed, Color(1, 1, 1, 0.33 * alpha), 1.0, true)


## The swatch finish of variant key `key` (an alt key wears its rarity's look).
static func look_of(key: String) -> String:
	return String(CardCollection.variant_parts(key)["finish"])


## The colour of card `id`'s Elemental border: its Type's colour for a unit, its category's for a Spell / Trap /
## Power (design finishes-borders.png "Spells, Traps & Powers").
static func elemental_color(id: int) -> Color:
	if not CardDB.has(id):
		return Gilt.GOLD
	var d := CardDB.get_def(id)
	var cat := String(d.get("category", ""))
	if cat in ["spell", "trap", "power"]:
		return Gilt.category_color(cat)
	var t := String(d.get("type", "")) if d.get("type") != null else ""
	return Gilt.TYPE_COLORS.get(t, Gilt.GOLD)


## "Play this card 5 times" / "Win 1 game with it in your deck" lines of mastery tier `def` (CardCollection.tiers()).
static func tier_needs_text(def: Dictionary) -> String:
	var lines := []
	var p := int(def.get("plays", 0))
	var w := int(def.get("wins", 0))
	if p > 0:
		lines.append("Play this card %d time%s" % [p, "" if p == 1 else "s"])
	if w > 0:
		lines.append("Win %d game%s with it in your deck" % [w, "" if w == 1 else "s"])
	return "\n".join(lines)


## The mastery tier definition whose reward is `reward` ({} when none).
static func tier_of_reward(reward: String) -> Dictionary:
	for d in CardCollection.tiers():
		if String(d["reward"]) == reward:
			return d
	return {}


## A four-pointed sparkle (the design's twinkles) centred at `c`, `r` from centre to tip, with a soft glow.
static func draw_sparkle(ci: CanvasItem, c: Vector2, r: float, col: Color, glow: Color) -> void:
	if r <= 0.2 or col.a <= 0.0:
		return
	ci.draw_circle(c, r * 0.9, Color(glow, glow.a * 0.25))
	ci.draw_circle(c, r * 0.45, Color(glow, glow.a * 0.4))
	var w := r * 0.2
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, -w), c + Vector2(r, 0), c + Vector2(w, w),
		c + Vector2(0, r), c + Vector2(-w, w), c + Vector2(-r, 0), c + Vector2(-w, -w)])
	ci.draw_colored_polygon(pts, col)


# ------------------------------------------------------------------------------------------------------------ swatch

## A finish swatch (`px` square): the odds rows, the tile labels and the PREVIEWING line.
class Swatch extends Control:
	var finish := "common":
		set(v):
			finish = v
			queue_redraw()
	var alpha := 1.0:
		set(v):
			alpha = v
			queue_redraw()

	func _init(p_finish: String = "common", px: float = 11.0) -> void:
		finish = p_finish
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		CustomiseParts.draw_swatch(self, Rect2(Vector2.ZERO, size), finish, alpha, minf(4.0, size.x * 0.3))


# ------------------------------------------------------------------------------------------------------ variant tile

## One variant of the card in YOUR COLLECTION (design "Common Tile" ...): the card drawn with that finish (and art),
## the owned count in a pill at its foot (×N), and under it the finish swatch and its name. An unowned variant is
## dim behind a veil with a lock. The previewed tile wears a brighter 2 px line and a soft gold glow. Hovering an
## owned tile lifts it and lights its line; a click asks to preview it (`pressed`). pulse() is the purchase beat.
class VariantTile extends BaseButton:
	## The card's default size inside the tile (2:3; set_card_size changes it) and the gap to the label row.
	const CARD := Vector2(96, 144)
	const LABEL_GAP := 7.0
	const LABEL_H := 15.0

	var key := "common"
	var card_size := CARD
	var count := 0
	var owned := false
	## A free card's Common (Basic Units): owned without limit, its pill reads ∞.
	var unlimited := false
	var selected := false:
		set(v):
			selected = v
			_overlay_redraw()
	## The card in the tile, the glow layer under it and the layer over it (veil, lock, count, line).
	var card: CardWidget
	var holder: Control
	var under: Control
	var overlay: Control
	var name_label: Label
	var swatch: Swatch
	## Animated: hover 0..1, the veil 0..1 (1 = locked), the purchase flash 0..1, the count pill's pop scale.
	var hover_k := 0.0
	var veil_k := 1.0
	var flash_k := 0.0
	var count_pop := 1.0
	var _tw: Tween
	var _pulse_tw: Tween

	func _init(p_key: String) -> void:
		key = p_key
		name = "Tile_" + p_key
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(card_size.x, card_size.y + LABEL_GAP + LABEL_H)
		size = custom_minimum_size
		holder = Control.new()
		holder.name = "Holder"
		holder.size = card_size
		holder.pivot_offset = card_size / 2.0
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)
		under = Control.new()
		under.name = "Under"
		under.size = card_size
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		under.draw.connect(_draw_under)
		holder.add_child(under)
		card = CardWidget.new()
		card.name = "Card"
		card.auto_hover = false
		card.show_tooltip = false
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(card)
		overlay = Control.new()
		overlay.name = "Overlay"
		overlay.size = card_size
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.draw.connect(_draw_overlay)
		holder.add_child(overlay)
		var row := HBoxContainer.new()
		row.name = "LabelRow"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position = Vector2(0, card_size.y + LABEL_GAP)
		row.size = Vector2(card_size.x, LABEL_H)
		add_child(row)
		swatch = Swatch.new(CustomiseParts.look_of(key), 11.0)
		row.add_child(swatch)
		name_label = Gilt.eyebrow(String(CustomiseParts.TILE_NAMES.get(key, key)).to_upper(), 11, Gilt.PARCH, 1.5)
		name_label.name = "Name"
		row.add_child(name_label)
		mouse_entered.connect(func(): _hover(true))
		mouse_exited.connect(func(): _hover(false))

	## Resizes the tile for a card of `sz` (the larger single row of a Main Deck card).
	func set_card_size(sz: Vector2) -> void:
		card_size = sz
		custom_minimum_size = Vector2(sz.x, sz.y + LABEL_GAP + LABEL_H)
		size = custom_minimum_size
		holder.size = sz
		holder.pivot_offset = sz / 2.0
		under.size = sz
		overlay.size = sz
		var row: Control = get_node("LabelRow")
		row.position = Vector2(0, sz.y + LABEL_GAP)
		row.size = Vector2(sz.x, LABEL_H)
		if card.view.size() > 0:
			GameUi.resize_card(card, sz)

	## Shows the card view `v` (already carrying this variant's finish / art and the chosen border), `n` copies;
	## `p_unlimited` for a free card's Common.
	func set_state(v: Dictionary, n: int, p_unlimited: bool = false) -> void:
		count = n
		unlimited = p_unlimited
		owned = n > 0 or unlimited
		card.setup(v, "mini")
		card.flip_on_hover = false
		GameUi.resize_card(card, card_size)
		card.position = Vector2.ZERO
		veil_k = 0.0 if owned else 1.0
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if owned else Control.CURSOR_ARROW
		name_label.add_theme_color_override("font_color", Gilt.PARCH if owned else Gilt.DIM)
		swatch.alpha = 1.0 if owned else 0.55
		_overlay_redraw()

	func _hover(on: bool) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if on and owned:
			Sfx.hover_card()
		_tw = create_tween()
		_tw.tween_method(func(k: float):
			hover_k = k
			holder.position.y = -3.0 * k * (1.0 if owned and not UIStyle.reduce_motion else 0.0)
			_overlay_redraw(), hover_k, 1.0 if on else 0.0, UIStyle.motion("hover" if on else "hover_out"))

	func _overlay_redraw() -> void:
		if overlay != null:
			overlay.queue_redraw()
			under.queue_redraw()

	## The glows behind the card: the previewed tile's, the hover's and the purchase flash's.
	func _draw_under() -> void:
		var r := Rect2(Vector2.ZERO, card_size)
		var rad := GiltCardFace.radius_for(card_size.x)
		if selected:
			GiltDraw.shadow(under, r, Color(0.953, 0.788, 0.353, 0.55), 16.0, 0.0, rad)
		elif hover_k > 0.0 and owned:
			GiltDraw.shadow(under, r, Color(0.953, 0.788, 0.353, 0.35 * hover_k), 12.0, 0.0, rad)
		if flash_k > 0.0:
			GiltDraw.shadow(under, r, Color(1.0, 0.85, 0.45, 0.8 * flash_k), 24.0, 0.0, rad)

	## The purchase beat: the tile swells and settles with a gold flash, the veil lifts when it was locked, and the
	## count pill pops from `from` to the new count. Under Reduce motion only the flash fades.
	func pulse(from: int) -> void:
		if _pulse_tw != null and _pulse_tw.is_valid():
			_pulse_tw.kill()
		var was_locked := from <= 0
		veil_k = 1.0 if was_locked else 0.0
		var target := count
		count = from
		_pulse_tw = create_tween().set_parallel(true)
		flash_k = 1.0
		_pulse_tw.tween_method(func(k: float): flash_k = k; _overlay_redraw(), 1.0, 0.0, UIStyle.dur(0.7)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if was_locked:
			_pulse_tw.tween_method(func(k: float): veil_k = k; _overlay_redraw(), 1.0, 0.0, UIStyle.dur(0.35))
		if UIStyle.reduce_motion:
			count = target
			count_pop = 1.0
			return
		holder.scale = Vector2.ONE
		_pulse_tw.tween_property(holder, "scale", Vector2.ONE * 1.1, UIStyle.dur(0.14)).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
		_pulse_tw.chain().tween_property(holder, "scale", Vector2.ONE, UIStyle.dur(0.32)).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		# The count ticks over as the swell peaks, its pill popping.
		_pulse_tw.parallel().tween_callback(func():
			count = target
			count_pop = 1.45
			_overlay_redraw())
		_pulse_tw.parallel().tween_method(func(k: float): count_pop = k; _overlay_redraw(), 1.45, 1.0, UIStyle.dur(0.3)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	## A short refusal wiggle (an unowned tile clicked).
	func wiggle() -> void:
		if UIStyle.reduce_motion:
			return
		var tw := create_tween()
		for dx in [-4.0, 4.0, -2.5, 2.5, 0.0]:
			tw.tween_property(holder, "position:x", dx, UIStyle.dur(0.045))

	func _draw_overlay() -> void:
		var r := Rect2(Vector2.ZERO, card_size)
		var rad := GiltCardFace.radius_for(card_size.x)
		var look := CustomiseParts.look_of(key)
		if veil_k > 0.0:
			GiltDraw.box(overlay, r, Color(0.043, 0.035, 0.031, 0.78 * veil_k), Color.TRANSPARENT, rad)
			var lk := Gilt.icon("lock")
			if lk != null:
				var s := 18.0 * (0.6 + 0.4 * veil_k)
				overlay.draw_texture_rect(lk, Rect2(r.get_center() - Vector2(s, s) / 2.0, Vector2(s, s)), false,
					Color(Gilt.MUTED, 0.9 * veil_k))
		# The line: the finish's colour; brighter and 2 px for the previewed tile; lit on hover.
		var line: Color = CustomiseParts.OUTLINE.get(look, Gilt.LINE)
		if not owned and veil_k >= 1.0:
			line = Color(line, line.a * 0.45)
		var w := 1.2
		if selected:
			line = Gilt.GOLD_L
			w = 2.0
		elif hover_k > 0.0 and owned:
			line = line.lerp(Gilt.GOLD_L, 0.6 * hover_k)
		GiltDraw.box(overlay, r, Color.TRANSPARENT, line, rad, w)
		if flash_k > 0.0:
			GiltDraw.box(overlay, r, Color(1.0, 0.93, 0.7, 0.4 * flash_k), Color(1.0, 0.95, 0.8, flash_k), rad, 2.0)
		if count > 0 or unlimited:
			# The count pill (design: 24 x 20 at the card's foot, right).
			var txt := "×%d" % count if count > 0 else "∞"
			var f := Gilt.heading_font(0.0, 600)
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var pw := maxf(24.0, tw + 12.0)
			var pr := Rect2(Vector2(card_size.x - pw - 4.0, card_size.y - 26.0), Vector2(pw, 20.0))
			if count_pop != 1.0:
				var c := pr.get_center()
				pr = Rect2(c - pr.size * count_pop / 2.0, pr.size * count_pop)
			GiltDraw.box(overlay, pr, Color(0.051, 0.043, 0.039, 0.9), Gilt.GOLD, pr.size.y / 2.0)
			GiltDraw.text_centered(overlay, f, pr, txt, int(round(11.0 * count_pop)), Gilt.IVORY, 0.0)


# ----------------------------------------------------------------------------------------------------- price button

## A gem-priced action (design "Button SPIN" / "Button BUY A COPY"): the label, a thin divider, the gem art and the
## price. `primary` is the warm bronze fill with a light gold line and glow (SPIN); otherwise the dark box with the
## gold line (BUY A COPY). Hover lifts the light, a press dips; disabled fades (its tooltip says why). set_price()
## changes the price (a Unit's copy costs more with every copy owned): the new number pops in with a gold glint.
class PriceButton extends BaseButton:
	var label := ""
	var price := 0
	var primary := false
	## The price's pop after a change (1 at the change, easing to 0).
	var price_pop := 0.0
	var _pop_tw: Tween
	var _hover_k := 0.0
	var _down := false
	var _tw: Tween
	var _gem: Texture2D

	func _init(p_label: String, p_price: int, p_primary: bool) -> void:
		label = p_label
		price = p_price
		primary = p_primary
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 54.0 if primary else 46.0)
		_gem = load(CustomiseParts.GEM_ART) if ResourceLoader.exists(CustomiseParts.GEM_ART) else Gilt.icon("gem")
		set_meta(Sfx.BUTTON_META, "click_primary" if primary else "click_secondary")
		mouse_entered.connect(func(): _ease(true))
		mouse_exited.connect(func(): _ease(false))
		button_down.connect(func(): _down = true; queue_redraw())
		button_up.connect(func(): _down = false; queue_redraw())

	## Shows price `p`; a change pops the number (static under Reduce motion or off screen).
	func set_price(p: int) -> void:
		if p == price:
			return
		price = p
		if _pop_tw != null and _pop_tw.is_valid():
			_pop_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			price_pop = 0.0
			queue_redraw()
			return
		_pop_tw = create_tween()
		_pop_tw.tween_method(func(k: float): price_pop = k; queue_redraw(), 1.0, 0.0, UIStyle.dur(0.45)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	## Short of gems (owner, 14 Dec 2026, #13): the button stays clickable (the click offers the gem shop,
	## GemShortDialog) and its price reads ember red, like every short price.
	var short := false

	## Disables the button with `why` as its tooltip ("" enables it). The purse being short
	## (GemShortDialog.is_short) keeps it enabled and `short` instead.
	func set_disabled_reason(why: String) -> void:
		short = GemShortDialog.is_short(why)
		disabled = why != "" and not short
		tooltip_text = "" if short else why
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		queue_redraw()

	func _ease(on: bool) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(k: float): _hover_k = k; queue_redraw(), _hover_k, 1.0 if on and not disabled else 0.0,
			UIStyle.motion("hover" if on else "hover_out"))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _down and not disabled:
			r = r.grow(-1.0)
		var a := 0.45 if disabled else 1.0
		var k := _hover_k
		if primary:
			GiltDraw.shadow(self, r, Color(0.941, 0.753, 0.416, (0.33 + 0.25 * k) * a), 18.0 + 6.0 * k, 0.0, 3.0)
			var top := Color("6a4418").lerp(Color("845620"), k)
			var bot := Color("2a1c0c").lerp(Color("3a2610"), k)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
				PackedColorArray([Color(top, a), Color(top, a), Color(bot, a), Color(bot, a)]))
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD_L.lerp(Color.WHITE, 0.3 * k), a), 3.0, 1.5)
		else:
			GiltDraw.box(self, r, Color(Color("100d0b").lerp(Color("1e160e"), k), 0.93 * a),
				Color(Gilt.GOLD.lerp(Gilt.GOLD_L, k), a), 3.0, 1.0)
			if k > 0.0:
				GiltDraw.shadow(self, r, Color(0.941, 0.753, 0.416, 0.2 * k), 12.0, 0.0, 3.0)
		var lc := Color("fff1c8") if primary else Gilt.GOLD_L
		var lf := Gilt.heading_font(4.0, 600)
		var lpx := 17 if primary else 15
		var pf := Gilt.heading_font(1.0, 600)
		var ppx := 18 if primary else 16
		var ptxt := GemBank.text(price)
		var lw := lf.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, lpx).x
		var pw := pf.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx).x
		var gem_px := 26.0
		var total := lw + 12.0 + 1.0 + 12.0 + gem_px + 6.0 + pw
		var x := r.position.x + (r.size.x - total) / 2.0
		var cy := r.get_center().y
		GiltDraw.text(self, lf, Vector2(x, cy + lf.get_ascent(lpx) / 2.0 - lf.get_descent(lpx) / 2.0 + 1.0), label, lpx,
			Color(lc, a), 0.6 * a)
		x += lw + 12.0
		draw_rect(Rect2(x, cy - 11.0, 1.0, 22.0), Color(Color("f3dda4"), 0.33 * a))
		x += 13.0
		if _gem != null:
			draw_texture_rect(_gem, Rect2(x, cy - gem_px / 2.0, gem_px, gem_px), false, Color(1, 1, 1, a))
		x += gem_px + 6.0
		var pc := Color("fff1c8").lerp(Gilt.GOLD_L.lightened(0.35), price_pop)
		if short:
			pc = Color(Gilt.BAD, 0.95).lerp(Gilt.GOLD_L.lightened(0.35), price_pop * 0.5)
		var py := cy + pf.get_ascent(ppx) / 2.0 - pf.get_descent(ppx) / 2.0 + 1.0 - 3.0 * price_pop
		GiltDraw.text(self, pf, Vector2(x, py), ptxt, ppx, Color(pc, a), 0.6 * a)


# --------------------------------------------------------------------------------------------------------- art pill

## The ORIGINAL ART / ALT ART pill (design "Art Toggle"): a dark rounded well holding two italic segments; the
## chosen one is a warm bronze lozenge with a gold line, sliding across when the choice changes. A disabled segment
## (no alt art copy owned) is dim and names why in its tooltip. Emits `chosen` on a click of the other segment.
class ArtToggle extends Control:
	signal chosen(index: int)

	const SEG_H := 32.0
	const PAD := 4.0
	const GAP := 4.0
	const SEG_PAD := 16.0
	const PX := 13

	var labels: Array = ["Original art", "Alt art"]
	var selected := 0
	var disabled_index := -1
	var disabled_tip := ""
	## The lozenge's position, 0 (first) .. 1 (second), animated.
	var pos_k := 0.0
	var _hot := -1
	var _widths: Array = []
	var _tw: Tween

	func _init() -> void:
		name = "ArtToggle"
		mouse_filter = Control.MOUSE_FILTER_STOP
		var f := Gilt.label_font(2.5, 600)
		var w := 0.0
		for l in labels:
			var tw := f.get_string_size(String(l).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + SEG_PAD * 2.0
			_widths.append(tw)
			w = maxf(w, tw)
		# Equal segments, as wide as the widest.
		_widths = [w, w]
		custom_minimum_size = Vector2(PAD * 2.0 + w * 2.0 + GAP, SEG_H + PAD * 2.0)
		size = custom_minimum_size

	## Lights segment `i` (no signal); slides there unless `instant`.
	func select(i: int, instant: bool = false) -> void:
		selected = i
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if instant or UIStyle.reduce_motion or not is_inside_tree():
			pos_k = float(i)
			queue_redraw()
			return
		_tw = create_tween()
		_tw.tween_method(func(k: float): pos_k = k; queue_redraw(), pos_k, float(i), UIStyle.motion("slide")) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	func _seg_rect(i: int) -> Rect2:
		return Rect2(PAD + i * (float(_widths[0]) + GAP), PAD, float(_widths[0]), SEG_H)

	func _seg_at(p: Vector2) -> int:
		for i in 2:
			if _seg_rect(i).grow(2.0).has_point(p):
				return i
		return -1

	func _gui_input(e: InputEvent) -> void:
		var mm := e as InputEventMouseMotion
		if mm != null:
			var h := _seg_at(mm.position)
			if h != _hot:
				_hot = h
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h >= 0 and h != selected and h != disabled_index \
					else Control.CURSOR_ARROW
				queue_redraw()
			return
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var i := _seg_at(mb.position)
			accept_event()
			if i < 0 or i == selected:
				return
			if i == disabled_index:
				Sfx.play("deny")
				return
			Sfx.play("tab")
			select(i)
			chosen.emit(i)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _hot != -1:
			_hot = -1
			queue_redraw()

	func _get_tooltip(at: Vector2) -> String:
		return disabled_tip if _seg_at(at) == disabled_index and disabled_index >= 0 else ""

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8), Gilt.LINE, r.size.y / 2.0)
		var a := _seg_rect(0)
		var b := _seg_rect(1)
		var lr := Rect2(a.position.lerp(b.position, pos_k), a.size)
		var pts := CustomiseParts.rounded(lr, SEG_H / 2.0, 6)
		var top := Color("5a3a16")
		var bot := Color("2a1c0c")
		var cols := PackedColorArray()
		for p in pts:
			cols.append(top.lerp(bot, clampf((p.y - lr.position.y) / lr.size.y, 0.0, 1.0)))
		draw_polygon(pts, cols)
		GiltDraw.box(self, lr, Color.TRANSPARENT, Gilt.GOLD, SEG_H / 2.0)
		var f := Gilt.label_font(2.5, 600)
		for i in 2:
			var sr := _seg_rect(i)
			var on := 1.0 - absf(pos_k - float(i))
			var col := Gilt.MUTED.lerp(Gilt.GOLD_L, clampf(on, 0.0, 1.0))
			if i == _hot and i != selected and i != disabled_index:
				col = col.lerp(Gilt.PARCH, 0.6)
			if i == disabled_index:
				col = Color(Gilt.DIM, 0.8)
			GiltDraw.text_centered(self, f, sr, String(labels[i]).to_upper(), PX, col, 0.0)


# ----------------------------------------------------------------------------------------------------- border chip

## One border of the chooser (owner: "a way to choose which border is used once you've unlocked them"): a small
## portrait frame holding the card's art, drawn in that border's metal (Standard the house gold hairline, Bronze a
## riveted copper rim, Silver a frosted rim with corner brackets, Gold a rich rim with a crest, Elemental the card's
## Type colour as a living glow), and its name under it. The worn border is lit (gold glow, a diamond under the
## name). A locked border is dim with a lock; its tooltip says what unlocks it. `pressed` on any click (the screen
## refuses a locked one).
class BorderChip extends BaseButton:
	const FRAME := Vector2(58, 82)
	const LABEL_GAP := 8.0
	const LABEL_H := 14.0
	const MARK_H := 10.0

	var border := "standard"
	var unlocked := true
	var worn := false:
		set(v):
			worn = v
			queue_redraw()
	var art: Texture2D
	var element := Gilt.GOLD
	var hover_k := 0.0
	## The equip pop 1 -> 0.
	var pop_k := 0.0
	var _t := 0.0
	var _tw: Tween

	func _init(p_border: String) -> void:
		border = p_border
		name = "Border_" + p_border
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(FRAME.x + 18.0, FRAME.y + LABEL_GAP + LABEL_H + MARK_H)
		mouse_entered.connect(func(): _ease(true))
		mouse_exited.connect(func(): _ease(false))
		set_process(border == "elemental")

	func set_state(p_art: Texture2D, p_element: Color, p_unlocked: bool, p_worn: bool, tip: String) -> void:
		art = p_art
		element = p_element
		unlocked = p_unlocked
		worn = p_worn
		tooltip_text = tip
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked and not worn else Control.CURSOR_ARROW
		queue_redraw()

	func _ease(on: bool) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if on and unlocked and not worn:
			Sfx.hover(self)
		_tw = create_tween()
		_tw.tween_method(func(k: float): hover_k = k; queue_redraw(), hover_k, 1.0 if on else 0.0,
			UIStyle.motion("hover" if on else "hover_out"))

	## The equip beat: the chip swells and settles.
	func pop() -> void:
		var tw := create_tween()
		tw.tween_method(func(k: float): pop_k = k; queue_redraw(), 1.0, 0.0, UIStyle.dur(0.45)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	## A refusal wiggle (a locked border clicked).
	func wiggle() -> void:
		if UIStyle.reduce_motion:
			return
		var x0 := position.x
		var tw := create_tween()
		for dx in [-4.0, 4.0, -2.5, 2.5, 0.0]:
			tw.tween_property(self, "position:x", x0 + dx, UIStyle.dur(0.045))

	func _process(dt: float) -> void:
		_t += dt
		if is_visible_in_tree() and not UIStyle.reduce_motion:
			queue_redraw()

	func frame_rect() -> Rect2:
		var lift := (-2.0 * hover_k if unlocked and not worn and not UIStyle.reduce_motion else 0.0)
		var s := 1.0 + 0.08 * sin(pop_k * PI)
		var sz := FRAME * s
		return Rect2(Vector2((size.x - sz.x) / 2.0, (FRAME.y - sz.y) / 2.0 + lift), sz)

	func _draw() -> void:
		var r := frame_rect()
		var a := 1.0 if unlocked else 0.42
		var rad := 4.0
		if worn:
			GiltDraw.shadow(self, r, Color(0.953, 0.788, 0.353, 0.45), 14.0, 0.0, rad)
		elif hover_k > 0.0 and unlocked:
			GiltDraw.shadow(self, r, Color(0.953, 0.788, 0.353, 0.25 * hover_k), 10.0, 0.0, rad)
		if border == "elemental" and unlocked:
			var br := 0.5 + 0.5 * sin(_t * 2.4)
			GiltDraw.shadow(self, r, Color(element, 0.45 + 0.25 * br), 10.0 + 4.0 * br, 0.0, rad)
		# The art, inset inside the rim.
		var inner := r.grow(-3.0)
		var pts := CustomiseParts.rounded(inner, 2.5, 3)
		if art != null:
			var ts := Vector2(art.get_size())
			var k := maxf(inner.size.x / ts.x, inner.size.y / ts.y)
			var src := Rect2((ts - inner.size / k) * Vector2(0.5, 0.3), inner.size / k)
			var uvs := PackedVector2Array()
			for p in pts:
				uvs.append((src.position + (p - inner.position) / k) / ts)
			draw_colored_polygon(pts, Color(a, a, a, 1.0), uvs, art)
		else:
			draw_colored_polygon(pts, Color(0.06, 0.05, 0.04))
		_draw_rim(r, a)
		if not unlocked:
			GiltDraw.box(self, inner, Color(0.043, 0.035, 0.031, 0.45), Color.TRANSPARENT, 2.5)
			var lk := Gilt.icon("lock")
			if lk != null:
				draw_texture_rect(lk, Rect2(r.get_center() - Vector2(8, 8), Vector2(16, 16)), false, Color(Gilt.PARCH, 0.85))
		var f := Gilt.label_font(1.5, 600)
		var col := Gilt.GOLD_L if worn else (Gilt.PARCH.lerp(Gilt.IVORY, hover_k) if unlocked else Gilt.DIM)
		var ly := FRAME.y + LABEL_GAP
		GiltDraw.text_centered(self, f, Rect2(0, ly, size.x, LABEL_H), String(CustomiseParts.BORDER_NAMES[border]).to_upper(),
			11, col, 0.0)
		if worn:
			GiltDraw.diamond(self, Vector2(size.x / 2.0, ly + LABEL_H + 6.0), 6.0)

	func _draw_rim(r: Rect2, a: float) -> void:
		var rad := 4.0
		match border:
			"standard":
				GiltDraw.box(self, r.grow(-1.5), Color.TRANSPARENT, Color(Gilt.GOLD, 0.85 * a), rad, 1.0)
			"elemental":
				var c := element
				GiltDraw.box(self, r.grow(-1.0), Color.TRANSPARENT, Color(c.lerp(Color.WHITE, 0.25), a), rad, 2.0)
				if unlocked and not UIStyle.reduce_motion:
					# A spark running round the rim.
					var per := 2.0 * (r.size.x + r.size.y)
					var d := fmod(_t * 70.0, per)
					var p := _rim_point(r.grow(-1.0), d)
					CustomiseParts.draw_sparkle(self, p, 4.0, Color(1, 1, 1, 0.9), c)
			_:
				var g: Array = CustomiseParts.METAL[border]
				_metal_rim(r, g, 3.0, a)
				if border == "bronze":
					for c in [r.position + Vector2(4, 4), Vector2(r.end.x - 4, r.position.y + 4), r.end - Vector2(4, 4),
							Vector2(r.position.x + 4, r.end.y - 4)]:
						draw_circle(c, 1.3, Color(Color("f2c39a"), a))
				elif border == "silver":
					var bc := Color(Color("f2f6ff"), a)
					for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
						var c0: Vector2 = r.get_center() + Vector2(r.size.x / 2.0 - 1.5, r.size.y / 2.0 - 1.5) * -s
						draw_line(c0, c0 + Vector2(9.0 * s.x, 0), bc, 1.2, true)
						draw_line(c0, c0 + Vector2(0, 9.0 * s.y), bc, 1.2, true)
				elif border == "gold":
					GiltDraw.diamond(self, Vector2(r.get_center().x, r.position.y + 1.0), 8.0, 8.0, a,
						[Color("ff8a7a"), Color("c0392b"), Color("6a1010")], Color("2a1c0c"))
					GiltDraw.diamond(self, Vector2(r.get_center().x, r.end.y - 1.0), 6.0, 6.0, a)

	func _metal_rim(r: Rect2, g: Array, w: float, a: float) -> void:
		# A gradient rim: the outer rounded rect minus the inner one, coloured light at the top left, dark below.
		var outer := CustomiseParts.rounded(r, 4.0, 3)
		var inner := CustomiseParts.rounded(r.grow(-w), 2.5, 3)
		for i in outer.size():
			var j := (i + 1) % outer.size()
			var t0 := _shade(outer[i], r)
			var t1 := _shade(outer[j], r)
			var c0 := _grad(g, t0)
			var c1 := _grad(g, t1)
			c0.a = a
			c1.a = a
			draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), PackedColorArray([c0, c1, c1, c0]))
		var closed := PackedVector2Array(outer)
		closed.append(outer[0])
		draw_polyline(closed, Color(0, 0, 0, 0.5 * a), 0.8, true)

	static func _shade(p: Vector2, r: Rect2) -> float:
		var q := (p - r.position) / r.size
		return clampf((q.x * 0.35 + q.y * 0.65), 0.0, 1.0)

	static func _grad(g: Array, t: float) -> Color:
		# dark -> light (at 0.3) -> dark
		if t < 0.3:
			return (g[0] as Color).lerp(g[1], t / 0.3)
		return (g[1] as Color).lerp(g[2], (t - 0.3) / 0.7)

	static func _rim_point(r: Rect2, d: float) -> Vector2:
		if d < r.size.x:
			return r.position + Vector2(d, 0)
		d -= r.size.x
		if d < r.size.y:
			return Vector2(r.end.x, r.position.y + d)
		d -= r.size.y
		if d < r.size.x:
			return Vector2(r.end.x - d, r.end.y)
		d -= r.size.x
		return Vector2(r.position.x, r.end.y - d)


# -------------------------------------------------------------------------------------------------------- sparkles

## Twinkling four-pointed sparkles at fixed points (design "Sparkle", #FFE9A0 glow): each breathes in size and light on
## its own phase. Still under Reduce motion. `burst()` throws a short ring of sparks from a point (the purchase and
## border equip beats).
class Sparkles extends Control:
	## [Vector2 position, float radius]
	var points: Array = []
	var color := Color("fff6d8")
	var glow := Color("ffe9a0")
	var _t := 0.0
	var _bursts: Array = []

	func _init() -> void:
		name = "Sparkles"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		for i in range(_bursts.size() - 1, -1, -1):
			_bursts[i]["t"] = float(_bursts[i]["t"]) + dt
			if float(_bursts[i]["t"]) > float(_bursts[i]["d"]):
				_bursts.remove_at(i)
		if not UIStyle.reduce_motion or not _bursts.is_empty():
			queue_redraw()

	## Throws `n` sparks outwards from `at` (local px) over about 0.7 s, in `col`.
	func burst(at: Vector2, n: int = 10, spread: float = 70.0, col: Color = Color("ffe9a0")) -> void:
		if UIStyle.reduce_motion:
			return
		var parts := []
		for i in n:
			var a := TAU * float(i) / float(n) + randf_range(-0.25, 0.25)
			parts.append({"dir": Vector2(cos(a), sin(a)), "dist": spread * randf_range(0.6, 1.0), "r": randf_range(3.0, 6.0)})
		_bursts.append({"at": at, "t": 0.0, "d": UIStyle.dur(0.75), "parts": parts, "col": col})

	func _draw() -> void:
		for i in points.size():
			var p: Vector2 = points[i][0]
			var r: float = points[i][1]
			var k := 1.0 if UIStyle.reduce_motion else 0.55 + 0.45 * sin(_t * (1.3 + 0.17 * i) + i * 1.7)
			CustomiseParts.draw_sparkle(self, p, r * (0.75 + 0.25 * k), Color(color, 0.55 + 0.45 * k), Color(glow, 0.8 * k))
		for b in _bursts:
			var u := float(b["t"]) / float(b["d"])
			var e := 1.0 - pow(1.0 - u, 3.0)
			for q in b["parts"]:
				var pos: Vector2 = b["at"] + (q["dir"] as Vector2) * float(q["dist"]) * e
				CustomiseParts.draw_sparkle(self, pos, float(q["r"]) * (1.0 - u * 0.6), Color(1, 1, 1, 1.0 - u),
					Color(b["col"], 1.0 - u))


# --------------------------------------------------------------------------------------------------------- progress

## A thin gold progress bar (design NEXT UNLOCK rows: 220 x 6, #2A221A track, the gold gradient fill).
class Bar extends Control:
	## The empty track's colour.
	const TRACK := Color("47433e")
	var k := 0.0:
		set(v):
			k = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _init(w: float = 220.0, h: float = 6.0) -> void:
		custom_minimum_size = Vector2(w, h)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Owner, 11 Dec 2026: "the progress bar for a tier when it's empty blends into the background too much, it should be
		# a darker grey": a neutral grey track (was the design's warm #2A221A, too close to the panel).
		GiltDraw.box(self, r, TRACK, Color.TRANSPARENT, size.y / 2.0)
		if k <= 0.0:
			return
		var fr := Rect2(r.position, Vector2(maxf(size.y, r.size.x * k), r.size.y))
		var pts := CustomiseParts.rounded(fr, size.y / 2.0, 4)
		var cols := PackedColorArray()
		for p in pts:
			var t := clampf(p.y / size.y, 0.0, 1.0)
			cols.append((Gilt.GOLD_GRAD[0] as Color).lerp(Gilt.GOLD_GRAD[1], minf(1.0, t / 0.55)) if t < 0.55 \
				else (Gilt.GOLD_GRAD[1] as Color).lerp(Gilt.GOLD_GRAD[2], (t - 0.55) / 0.45))
		draw_polygon(pts, cols)
