class_name MenuCardFan
extends Control
## The main menu's showcase (main-menu.png): three Gilt cards fanned on the right over a warm glow,
## the left one turned -10 degrees, the right one +10 (about their top-left corners), the centre one
## upright on top. The cards stay face up on hover (owner C4, 6 Dec 2026: no hover flip on the menu).
##
## Which cards: the three strongest units of the saved series' deck (yours), else of your saved decks,
## else a fixed trio (FIXED_TRIO, the design's cards).

## Card size at the design's scale (764:1080).
const CARD := Vector2(320.9, 453.6)
## [top-left position, rotation in degrees] of the left, right and centre cards, in draw order.
const PLACES := [[Vector2(768, 274), -10.0], [Vector2(1176, 219), 10.0], [Vector2(970, 213), 0.0]]
## The warm radial glow behind the cards.
const GLOW_RECT := Rect2(740, 120, 800, 700)
const GLOW := Color(0.878, 0.659, 0.353, 0.25)
## Left, centre, right when nothing better is known.
const FIXED_TRIO := ["Chaos Witch", "The Legendary Swordsman", "Wukong, Monk of Agility"]
const UNIT_CATS := ["unit", "fusion", "arcane", "spirit", "basic_unit"]

## The card widgets [left, centre, right].
var cards: Array[CardWidget] = []


## `ids` = [left, centre, right] card ids (see showcase_ids()).
func _init(ids: Array = []) -> void:
	name = "CardFan"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := TextureRect.new()
	glow.name = "Glow"
	var g := Gradient.new()
	g.colors = PackedColorArray([GLOW, Color(GLOW, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	glow.texture = gt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.position = GLOW_RECT.position
	glow.size = GLOW_RECT.size
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	if ids.size() < 3:
		ids = MenuCardFan.showcase_ids("")
	# Draw order: left, right, centre (the centre card sits on top).
	var order := [ids[0], ids[2], ids[1]]
	var widgets := {}
	for i in 3:
		var holder := FanCard.new(int(order[i]), PLACES[i][0], PLACES[i][1])
		holder.name = ["CardLeft", "CardRight", "CardCentre"][i]
		add_child(holder)
		widgets[i] = holder.card
	cards = [widgets[0], widgets[2], widgets[1]]


## [left, centre, right] showcase card ids: the strongest units of saved series `save_id`'s deck (seat
## 0), topped up from the saved decks, then from FIXED_TRIO.
static func showcase_ids(save_id: String) -> Array:
	CardDB.ensure_loaded()
	var pool: Array = []
	var sv := MenuSeriesPanel.read_save(save_id)
	if sv.get("decks") is Array and (sv["decks"] as Array).size() > 0 and sv["decks"][0] is Array:
		pool.append_array(sv["decks"][0])
	var picked := MenuCardFan.strongest(pool, 3)
	if picked.size() < 3:
		var more: Array = []
		for d in DeckStore.list():
			more.append_array(d.get("cards", []))
		for id in MenuCardFan.strongest(more, 3):
			if picked.size() < 3 and not picked.has(id):
				picked.append(id)
	if picked.is_empty():
		var trio := FIXED_TRIO.map(func(n): return MenuCardFan.find_card(n))
		if not trio.has(0):
			return trio
	for n in FIXED_TRIO:
		var id := MenuCardFan.find_card(n)
		if picked.size() < 3 and id > 0 and not picked.has(id):
			picked.append(id)
	while picked.size() < 3:
		picked.append(int(CardDB.collectible()[picked.size()]["id"]))
	# Strongest in the centre.
	return [picked[1], picked[0], picked[2]]


## Up to `n` distinct unit ids from `ids`, strongest (ATK + DEF) first; ties by id.
static func strongest(ids: Array, n: int) -> Array:
	var seen := {}
	var units: Array = []
	for v in ids:
		var id := int(v)
		if seen.has(id) or not CardDB.has(id) or not CardDB.is_collectible(id):
			continue
		seen[id] = true
		var d := CardDB.get_def(id)
		if String(d.get("category", "")) in UNIT_CATS:
			units.append([int(d.get("atk", 0) if d.get("atk") != null else 0) + int(d.get("def", 0) if d.get("def") != null else 0), id])
	units.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array = []
	for u in units.slice(0, n):
		out.append(u[1])
	return out


## The id of the card named `n` (0 when none).
static func find_card(n: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == n:
			return int(c["id"])
	return 0


## One fanned card: a holder turned about its top-left corner with the card's soft drop shadow
## (0 18px 40px #000000cc) under the CardWidget.
class FanCard extends Control:
	var card: CardWidget

	func _init(id: int, pos: Vector2, deg: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = pos
		size = CARD
		rotation_degrees = deg
		card = CardWidget.new()
		card.flip_on_hover = false   # owner C4 (6 Dec 2026)
		card.hover_sound = true
		add_child(card)
		card.setup(MatchView.def_view(id), "big")
		card.custom_minimum_size = CARD
		card.size = CARD
		card.pivot_offset = CARD / 2.0

	func _draw() -> void:
		GiltDraw.shadow(self, Rect2(Vector2(6, 4), CARD - Vector2(12, 8)), Color(0, 0, 0, 0.8), 40.0, 18.0, 10.0)
