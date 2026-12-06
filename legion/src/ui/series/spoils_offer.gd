class_name SpoilsOffer
extends Control
## The offered cards of "Choose your spoils" (draft-rewards.png), shared by the rewards' Draft a card offer,
## the pre-series draft and the draft bonus card: big Gilt cards side by side (320.9 x 453.6, 64 px apart,
## shrinking to fit), the chosen one raised 20 px in a warm glow, the others at 82 %; under each its kind
## line ("UNIT · WARRIOR", "FUSION · EXTRA DECK"). Hovering a card flips it to its rules (CardWidget
## flip_on_hover). A click chooses a card; a double click (or a click on the chosen one) claims it.
## A new offer can flip in card by card (reveal).

signal selection_changed(index: int)
signal activated(index: int)

const CARD := Vector2(320.9, 453.6)
const GAP := 64.0
const RAISE := 20.0
const CAPTION_GAP := 22.0
const CAPTION_H := 24.0
const REST_ALPHA := 0.82
const FLIP := 0.12

var views: Array = []
var selected := -1
var cards: Array = []
var captions: Array = []
var card_size := CARD
var _raise: Array = []
var _glow_tex: GradientTexture2D
var _last_click := {}


## `views`: card views to offer; `sel`: the card chosen at first (-1 none).
func _init(p_views: Array = [], sel: int = -1) -> void:
	name = "Offer"
	views = p_views
	selected = sel
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_tex = GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.941, 0.753, 0.416, 0.33), Color(0.941, 0.753, 0.416, 0.0)])
	_glow_tex.gradient = g
	_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	_glow_tex.fill_from = Vector2(0.5, 0.5)
	_glow_tex.fill_to = Vector2(1.0, 0.5)
	_glow_tex.width = 128
	_glow_tex.height = 128
	for i in views.size():
		var w := CardWidget.new().setup(views[i], "big")
		w.flip_on_hover = true
		w.hover_sound = true
		w.auto_hover = false
		var idx := i
		w.pressed.connect(func(_w): _click(idx))
		add_child(w)
		cards.append(w)
		var cap := Gilt.eyebrow(kind_line(views[i]), 13, Gilt.MUTED, 3.5)
		cap.name = "Kind%d" % i
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(cap)
		captions.append(cap)
		_raise.append(1.0 if i == sel else 0.0)
	resized.connect(_layout)
	_apply()


## The kind line under an offered card: its category, then the Race of a unit or "Extra Deck" for a Fusion,
## Arcane or Spirit card (owner, 5 Dec 2026: no rarity).
static func kind_line(v: Dictionary) -> String:
	var cat := String(v.get("category", ""))
	var word := String({"fusion": "Fusion", "arcane": "Arcane", "spirit": "Spirit"}.get(cat, UIStyle.CATEGORY_NAMES.get(cat, cat.capitalize())))
	if cat in ["fusion", "arcane", "spirit"]:
		return ("%s · Extra Deck" % word).to_upper()
	var race := String(v.get("race", ""))
	if cat in ["unit", "basic_unit"] and race != "":
		return ("%s · %s" % [word, race]).to_upper()
	return word.to_upper()


func select(i: int, notify: bool = true) -> void:
	if i == selected:
		return
	selected = i
	for k in cards.size():
		_ease_raise(k, 1.0 if k == i else 0.0)
	_apply()
	if notify:
		selection_changed.emit(i)


func _click(i: int) -> void:
	var now := Time.get_ticks_msec()
	var again := i == selected and now - int(_last_click.get(i, -100000)) < 450
	_last_click[i] = now
	if again:
		activated.emit(i)
		return
	if i != selected:
		select(i)


func _ease_raise(k: int, to: float) -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		_raise[k] = to
		_layout()
		return
	var tw := create_tween()
	tw.tween_method(func(v):
		_raise[k] = v
		_layout(), float(_raise[k]), to, UIStyle.dur(0.16)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _apply() -> void:
	for k in cards.size():
		var on := k == selected
		(cards[k] as CardWidget).modulate.a = 1.0 if on or selected < 0 else REST_ALPHA
		(captions[k] as Label).add_theme_color_override("font_color", Gilt.GOLD_L if on else Gilt.MUTED)
	queue_redraw()


## Size of each card for this rect: the design size, shrunk to fit the width and the height.
func _fit_size() -> Vector2:
	var n := maxi(1, cards.size())
	var room_w := (size.x - GAP * (n - 1)) / n
	var room_h := size.y - RAISE - CAPTION_GAP - CAPTION_H
	var k := minf(1.0, minf(room_w / CARD.x, room_h / CARD.y))
	return (CARD * maxf(k, 0.3)).round()


func _layout() -> void:
	if cards.is_empty():
		return
	card_size = _fit_size()
	var n := cards.size()
	var total := card_size.x * n + GAP * (n - 1)
	var x0 := (size.x - total) / 2.0
	for k in n:
		var w: CardWidget = cards[k]
		GameUi.resize_card(w, card_size)
		var r: float = _raise[k]
		w.position = Vector2(x0 + k * (card_size.x + GAP), RAISE - RAISE * r).round()
		w.pivot_offset = card_size / 2.0
		var cap: Label = captions[k]
		cap.position = Vector2(w.position.x - 20.0, RAISE + card_size.y + CAPTION_GAP - RAISE * r)
		cap.size = Vector2(card_size.x + 40.0, CAPTION_H)
	queue_redraw()


func _draw() -> void:
	if selected < 0 or selected >= cards.size():
		return
	var w: CardWidget = cards[selected]
	var c := w.position + card_size / 2.0
	var gs := Vector2(card_size.x * 1.56, card_size.y * 1.27)
	draw_texture_rect(_glow_tex, Rect2(c - gs / 2.0, gs), false)
	# box-shadow: 0 0 28px #F0C06Aaa around the chosen card, and its drop shadow.
	GiltDraw.shadow(self, Rect2(w.position, card_size), Color(0, 0, 0, 0.55), 22.0, 14.0, 10.0)
	GiltDraw.shadow(self, Rect2(w.position, card_size), Color(0.941, 0.753, 0.416, 0.42), 24.0, 0.0, 10.0)


## A new offer's reveal: each card flips open (its width grows from a sliver) FLIP s after the one before,
## with a card_flip each, after `wait` s; under reduce motion they fade in together.
func reveal(wait: float = 0.0) -> void:
	if cards.is_empty() or not is_inside_tree():
		return
	for i in cards.size():
		var cw: CardWidget = cards[i]
		cw.modulate.a = 0.0
		var rest := 1.0 if i == selected or selected < 0 else REST_ALPHA
		var tw := cw.create_tween()
		if wait > 0.0:
			tw.tween_interval(wait)
		if UIStyle.reduce_motion:
			if i == 0:
				tw.tween_callback(func(): Sfx.play("card_flip"))
			tw.tween_property(cw, "modulate:a", rest, UIStyle.motion("reduced"))
			continue
		tw.tween_interval(UIStyle.dur(FLIP * i))
		tw.tween_callback(func():
			if not is_instance_valid(cw):
				return
			cw.pivot_offset = cw.size / 2.0
			cw.scale = Vector2(0.04, 1.0)
			cw.modulate.a = rest
			Sfx.play("card_flip"))
		tw.tween_property(cw, "scale", Vector2.ONE, UIStyle.dur(FLIP * 2.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The other cards fade away once one is claimed (`idx`); the claimed one stays lit.
func fold_others(idx: int, sec: float) -> void:
	for k in cards.size():
		if k == idx:
			continue
		var cw: CardWidget = cards[k]
		var cap: Label = captions[k]
		if UIStyle.reduce_motion or not is_inside_tree():
			cw.modulate.a = 0.0
			cap.modulate.a = 0.0
			continue
		var tw := create_tween().set_parallel(true)
		tw.tween_property(cw, "modulate:a", 0.0, sec).set_trans(Tween.TRANS_SINE)
		tw.tween_property(cw, "scale", Vector2(0.92, 0.92), sec).set_trans(Tween.TRANS_SINE)
		tw.tween_property(cap, "modulate:a", 0.0, sec)
