class_name GemShopScreen
extends Control
## The gem shop (owner, 10 Dec 2026, batch b, #35; design gems.png, "Gilt Gem Shop", 1600 x 1000): opened by
## clicking the gem count at the top right of the main menu (MainMenu.gem_shop_requested). The game's own top bar
## (GiltTopBar: "< MAIN MENU", "GEM SHOP" between diamonds, the live gem count and the menu button) over the menu
## painting (GiltBackdrop "menu_page", as the menu's pages), then on a 1600 x 1000 stage scaled to fit the window:
## "THE TREASURY" over the gilded GEMS title and a Gilt rule, and the packs of GemShop.packs() side by side (PackCard:
## the ruby pile on the panel, the amount, GEMS, the bonus pill, the price plate; MOST POPULAR / BEST VALUE ribbons;
## the featured pack taller with a gold edge and a red glow), and the footer line.
##
## For now a pack is not paid for (owner: "for now just make clicking on the gem should for now instantly award you
## the gems"): clicking it (or Enter / Space / the gamepad's accept on a focused pack) adds its gems to GemBank at
## once (GemShop.buy), plays the "gem_purchase" cue and opens the success screen over the shop
## (GemPurchaseOverlay); a click there comes back here. Back, Esc and the gamepad's cancel go to the main menu
## (`closed`). The packs rise in one by one as the screen opens and lift and light on hover or focus (still under
## Reduce motion: no lift, no rise).

## Emitted once when the screen is closed (Back, Esc).
signal closed

const STAGE := Vector2(1600, 1000)
## The title stack (design: top 104, 10 px apart): THE TREASURY, GEMS, the rule.
const KICKER_TOP := 104.0
const KICKER_PX := 15
const KICKER_TRACK := 6.0
const TITLE_TOP := 128.0
const TITLE_PX := 64
const TITLE_TRACK := 22.0
const TITLE_GRAD := [Color("a87b3e"), Color("e9c77a"), Color("fff4cf")]
const RULE_RECT := Rect2(590, 228, 420, 10)
## The packs' row: centred on the stage at this height (design "Gem Bundles": top 296, 600 tall), 40 px apart.
const ROW_CENTRE_Y := 596.0
const CARD_GAP := 40.0
## "Treasury Glow": a soft red-gold radial behind the packs.
const GLOW_RECT := Rect2(300, 180, 1000, 760)
const FOOTER_TOP := 950.0
## The packs' rise as the screen opens: each this much later than the one before, from this far below.
const RISE_STAGGER_S := 0.08
const RISE_PX := 26.0

var header: GiltTopBar
## The scaled design stage and its parts (tests and dev drivers read them).
var stage: Control
var cards: Array[PackCard] = []
## The success screen while it shows, else null.
var overlay: GemPurchaseOverlay

var _leaving := false


func _init() -> void:
	name = "GemShopScreen"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(GiltBackdrop.new("menu_page"))
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	_build_stage()
	header = GiltTopBar.new("Main menu", "Gem shop", true)
	add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = GiltTopBar.H
	header.back_pressed.connect(_on_back)
	resized.connect(_fit)
	_fit()
	_intro()


func _build_stage() -> void:
	var glow := PostGameScreen._radial("TreasuryGlow", GLOW_RECT,
		[Color("e8564a1f"), Color("f0c06a10"), Color("f0c06a00")], [0.0, 0.5, 1.0])
	stage.add_child(glow)
	var k := Gilt._label("THE TREASURY", KICKER_PX, Gilt.GOLD, Gilt.font("l", 600, KICKER_TRACK))
	k.name = "Kicker"
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.position = Vector2(-KICKER_TRACK / 2.0, KICKER_TOP)
	k.size = Vector2(STAGE.x, 0)
	stage.add_child(k)
	var t := PostGameText.new("GEMS", Gilt.font("h", 600, TITLE_TRACK), TITLE_PX)
	t.name = "Title"
	t.grad = TITLE_GRAD
	t.grad_mid = 0.45
	t.shadows = [{"offset": Vector2(0, 4), "blur": 7.0, "color": Color(0, 0, 0, 1.0)},
		{"offset": Vector2.ZERO, "blur": 17.0, "color": Color("e8564a44")}]
	t.trail = TITLE_TRACK
	t.refresh()
	t.position = Vector2(0, TITLE_TOP)
	t.size = Vector2(STAGE.x, t.line_size().y)
	stage.add_child(t)
	var rule := RuleLine.new()
	rule.name = "Rule"
	rule.position = RULE_RECT.position
	rule.size = RULE_RECT.size
	stage.add_child(rule)
	var packs := GemShop.packs()
	var w := packs.size() * PackCard.W + maxf(0.0, packs.size() - 1) * CARD_GAP
	var x := (STAGE.x - w) / 2.0
	for i in packs.size():
		var c := PackCard.new(packs[i])
		c.name = "Pack%d" % i
		c.position = Vector2(x, ROW_CENTRE_Y - c.size.y / 2.0)
		c.base_y = c.position.y
		c.pressed.connect(buy.bind(i))
		stage.add_child(c)
		cards.append(c)
		x += PackCard.W + CARD_GAP
	var foot_text := GemShop.footer()
	if foot_text != "":
		var foot := HBoxContainer.new()
		foot.name = "Footer"
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		foot.add_theme_constant_override("separation", 10)
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lock := Gilt.icon_rect("lock", 12.0, Gilt.DIM)
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(lock)
		var fl := Gilt.body(foot_text, 14, Gilt.DIM)
		fl.name = "Text"
		foot.add_child(fl)
		foot.position = Vector2(0, FOOTER_TOP)
		foot.size = Vector2(STAGE.x, 20)
		stage.add_child(foot)


## The stage fills the window's height or width (whichever is reached first), centred; the bar spans the window.
func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()


## Buys pack `i` (GemShop.buy: its gems are the player's now) and shows the success screen. Returns it (null while one
## already shows, or for no such pack).
func buy(i: int) -> GemPurchaseOverlay:
	if overlay_open() or i < 0 or i >= cards.size() or _leaving:
		return null
	var res := GemShop.buy(cards[i].pack)
	Sfx.play("gem_purchase")
	overlay = GemPurchaseOverlay.open(self, int(res["gems"]), int(res["before"]), int(res["total"]), cards[i].pack)
	var card := cards[i]
	var keyed := card.has_focus()
	overlay.finished.connect(func():
		if keyed and is_instance_valid(card):
			card.grab_focus.call_deferred())   # back on the pack a keyboard or gamepad bought
	return overlay


## True while the success screen shows.
func overlay_open() -> bool:
	return overlay != null and is_instance_valid(overlay) and not overlay.is_queued_for_deletion()


func _on_back() -> void:
	if _leaving:
		return
	Sfx.play("back")
	_leaving = true
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or overlay_open():
		return   # the success screen takes its own keys
	var ke := event as InputEventKey
	if (ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")):
		if header != null and header.cog != null and header.cog.menu_open():
			return   # the menu's dropdown closes itself first
		get_viewport().set_input_as_handled()
		_on_back()


## A gamepad or the arrow keys with nothing focused focus the featured pack (the packs then move with left / right).
func _unhandled_input(event: InputEvent) -> void:
	if overlay_open() or cards.is_empty() or get_viewport().gui_get_focus_owner() != null:
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down") \
			or event.is_action_pressed("ui_up"):
		var f := 0
		for i in cards.size():
			if bool(cards[i].pack.get("featured", false)):
				f = i
		cards[f].grab_focus()
		get_viewport().set_input_as_handled()


func _intro() -> void:
	if UIStyle.reduce_motion:
		return
	var parts := [[stage.get_node("Kicker"), 0.0], [stage.get_node("Title"), 0.06], [stage.get_node("Rule"), 0.12]]
	for p in parts:
		var c := p[0] as Control
		var to := c.position
		c.position = to + Vector2(0, -8)
		c.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.45)).set_delay(UIStyle.dur(float(p[1])))
		tw.tween_property(c, "position", to, UIStyle.dur(0.55)).set_delay(UIStyle.dur(float(p[1]))) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in cards.size():
		var c := cards[i]
		c.modulate.a = 0.0
		c.rise = RISE_PX
		var d := UIStyle.dur(0.15 + RISE_STAGGER_S * i)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.45)).set_delay(d)
		tw.tween_property(c, "rise", 0.0, UIStyle.dur(0.7)).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The Gilt rule under the title: hairlines fading out from the centre diamond (420 x 10).
class RuleLine extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GiltDraw.rule(self, Rect2(Vector2.ZERO, size), true, true, 9.0, 6.0)


## One pack (design "Gem Bundle", 380 x 520; the featured one 560 tall): the panel with its leather grain and
## ornament diamonds, the ruby pile with its soft red glow, shadow and twinkling sparkles, the amount and GEMS, the
## bonus pill, the price plate and the ribbon. A button: hovered or focused it lifts a little, its edge lights gold
## and a warm glow rises behind it; pressed it dips.
class PackCard extends BaseButton:
	const W := 380.0
	const H := 520.0
	const H_FEATURED := 560.0
	const PILE_H := 250.0
	const PILE_H_FEATURED := 280.0
	const PLATE_ART := "res://assets/art/gem_shop/price_plate.png"
	const PLATE_SIZE := Vector2(280, 58)
	const PAD_BOTTOM := 30.0
	const LIFT_PX := 8.0
	## [x, y, size] of each ruby of a pile, from the card's top left (design Gem Pile), back to front.
	const PILES := {
		1: [[130, 135, 140]],
		3: [[90, 125, 120], [175, 125, 120], [123, 95, 140]],
		5: [[60, 120, 105], [215, 120, 105], [100, 80, 115], [175, 80, 115], [125, 91, 140]],
	}
	## [x, y, size] of each sparkle (design Sparkle, 16 px).
	const SPARKLES := {
		1: [[40, 40, 16], [320, 70, 16]],
		3: [[40, 50, 16], [320, 80, 16], [300, 200, 16]],
		5: [[40, 40, 16], [320, 70, 16], [300, 190, 16], [60, 200, 16]],
	}
	const RIBBON_SIZE := Vector2(160, 30)
	## Ribbon looks: [top, bottom, outline] (design Badge: crimson for MOST POPULAR, gold for BEST VALUE).
	const RIBBON_LOOKS := {"popular": [Color("b8402f"), Color("5a1414"), Color("f3c9a0")],
		"value": [Color("8a6a2a"), Color("3a2a10"), Color("d4af6a")]}

	var pack: Dictionary
	var featured := false
	## The card's resting y on the stage; `rise` (intro) and the hover lift move it from there.
	var base_y := 0.0
	var rise := 0.0:
		set(v):
			rise = v
			_place()
	var hover_k := 0.0
	var press_k := 0.0
	var amount: PostGameText
	var unit: Label
	var _tw: Tween
	var _ptw: Tween
	var _gem: Texture2D
	var _plate: Texture2D
	var _life := 0.0

	func _init(p_pack: Dictionary) -> void:
		pack = p_pack
		featured = bool(pack.get("featured", false))
		size = Vector2(W, H_FEATURED if featured else H)
		custom_minimum_size = size
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(Sfx.BUTTON_META, "none")   # the purchase has its own cue (gem_purchase)
		_gem = load(PostGameScreen.GEM_ART) if ResourceLoader.exists(PostGameScreen.GEM_ART) else null
		_plate = load(PLATE_ART) if ResourceLoader.exists(PLATE_ART) else null
		var top := (PILE_H_FEATURED if featured else PILE_H) + 14.0
		amount = PostGameText.new(GemBank.text(int(pack["gems"])), Gilt.font("h", 600, 3.0), 46)
		amount.name = "Amount"
		amount.grad = [Color("a87b3e"), Color("e9c77a"), Color("fff4cf")]
		amount.grad_mid = 0.4
		amount.shadows = [{"offset": Vector2(0, 2), "blur": 2.0, "color": Color(0, 0, 0, 0.85)}]
		amount.trail = 3.0
		amount.refresh()
		amount.position = Vector2(0, top)
		amount.size = Vector2(W, amount.line_size().y)
		add_child(amount)
		unit = Gilt._label("GEMS", 15, Gilt.GOLD, Gilt.font("l", 600, 8.0))
		unit.name = "Unit"
		unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unit.position = Vector2(-4.0, top + amount.line_size().y + 2.0)
		unit.size = Vector2(W, 0)
		add_child(unit)
		mouse_entered.connect(func(): _hover(true))
		mouse_exited.connect(func(): _hover(has_focus()))
		focus_entered.connect(func(): _hover(true))
		focus_exited.connect(func(): _hover(is_hovered()))
		button_down.connect(func(): _press(true))
		button_up.connect(func(): _press(false))

	func _ready() -> void:
		set_process(not UIStyle.reduce_motion)

	func _process(delta: float) -> void:
		_life += delta
		queue_redraw()

	func _hover(on: bool) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(k: float):
			hover_k = k
			_place()
			queue_redraw(), hover_k, 1.0 if on else 0.0, UIStyle.dur(0.16 if on else 0.22)) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _press(on: bool) -> void:
		if _ptw != null and _ptw.is_valid():
			_ptw.kill()
		_ptw = create_tween()
		_ptw.tween_method(func(k: float):
			press_k = k
			_place(), press_k, 1.0 if on else 0.0, UIStyle.dur(0.08 if on else 0.14))

	func _place() -> void:
		var lift := 0.0 if UIStyle.reduce_motion else LIFT_PX * hover_k - 3.0 * press_k
		position.y = base_y + rise - lift

	## Bonus pill's rect ("" bonus: none).
	func bonus_rect() -> Rect2:
		var t := GemShop.bonus_text(pack)
		if t == "":
			return Rect2()
		var f := Gilt.font("l", 600, 0.5)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0
		var y := unit.position.y + unit.get_combined_minimum_size().y + 14.0
		return Rect2(Vector2(roundf((W - w) / 2.0), y), Vector2(roundf(w), 26))

	func plate_rect() -> Rect2:
		return Rect2(Vector2((W - PLATE_SIZE.x) / 2.0, size.y - PAD_BOTTOM - PLATE_SIZE.y), PLATE_SIZE)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var k := hover_k
		# Shadows: the featured card's red glow, the drop shadow, and the hover's warm gold glow.
		if featured:
			GiltDraw.shadow(self, r, Color(0.91, 0.337, 0.29, 0.25 + 0.1 * k), 20.0, 0.0, 4.0)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.7), 22.0, 20.0 + 6.0 * k, 4.0)
		if k > 0.0:
			GiltDraw.shadow(self, r, Color(0.94, 0.75, 0.42, 0.22 * k), 18.0, 0.0, 4.0)
		GiltDraw.panel(self, r, Color("100d0bf2"), 0.16, Color.TRANSPARENT, 4.0)
		# The pile's glow (radial, 50 % x 50 % at 50 % 55 %).
		var ph := PILE_H_FEATURED if featured else PILE_H
		_radial(Vector2(W * 0.5, ph * 0.55), Vector2(W * 0.5, ph * 0.5), Color(0.91, 0.337, 0.29, (0.227 if featured else 0.149) + 0.1 * k))
		# The pile's shadow and rubies (they swell a touch on hover).
		var pile: Array = PILES.get(int(pack.get("pile", 1)), PILES[1])
		var sy := 220.0 if featured else 195.0
		_ellipse(Rect2(90, sy, 200, 30), Color(0, 0, 0, 0.6))
		var pc := Vector2(W * 0.5, sy - 40.0)
		var bob := 0.0 if UIStyle.reduce_motion else sin(_life * TAU / 3.6) * 2.0
		for g in pile:
			var gr := Rect2(float(g[0]), float(g[1]) + bob, float(g[2]), float(g[2]))
			var gs := 1.0 + 0.04 * k
			gr = Rect2(pc + (gr.position - pc) * gs, gr.size * gs)
			if _gem != null:
				GiltDraw.tex_fit(self, _gem, gr, Color(1.0 + 0.12 * k, 1.0 + 0.08 * k, 1.0 + 0.08 * k))
		for s in SPARKLES.get(int(pack.get("pile", 1)), SPARKLES[1]):
			var ph2 := float(s[0]) * 0.037 + float(s[1]) * 0.021
			var tw := 1.0 if UIStyle.reduce_motion else 0.55 + 0.45 * sin(_life * TAU / 2.2 + ph2 * TAU)
			GemPurchaseOverlay.sparkle(self, Vector2(float(s[0]), float(s[1])) + Vector2(8, 8), float(s[2]) * (0.85 + 0.25 * tw),
				clampf(0.5 + 0.5 * tw + 0.3 * k, 0.0, 1.0))
		# The bonus pill.
		var br := bonus_rect()
		if br.size.x > 0.0:
			GiltDraw.box(self, br, Color("e8564a1f"), Color("e8564a88"), 13.0)
			var bf := Gilt.font("l", 600, 0.5)
			GiltDraw.text_centered(self, bf, br.grow_individual(0, -1, 0, 1), GemShop.bonus_text(pack), 13, Color("f3c9a0"), 0.0)
		# The price plate and its price.
		var pr := plate_rect()
		if _plate != null:
			draw_texture_rect(_plate, pr, false, Color(1, 1, 1, 0.92 + 0.08 * k))
		var hf := Gilt.font("h", 600, 4.0)
		GiltDraw.text_centered(self, hf, Rect2(pr.position + Vector2(2, 2), pr.size), String(pack.get("price", "")), 22,
			Gilt.IVORY.lerp(Gilt.GOLD_L, k))
		# The edge (featured: 1.5 px gold) and the ornaments.
		var edge := Color("d4af6a") if featured else Gilt.LINE
		edge = edge.lerp(Gilt.GOLD_HI, k)
		GiltDraw.box(self, r, Color.TRANSPARENT, edge, 4.0, 1.5 if featured else 1.0)
		GiltDraw.ornaments(self, r, 10.0)
		_ribbon()

	## The ribbon (design Badge, 160 x 30 straddling the top edge): a pill with a vertical gradient, a 1 px light
	## outline, a soft shadow and the label in bold spaced Cinzel.
	func _ribbon() -> void:
		var kind := String(pack.get("ribbon", ""))
		if not RIBBON_LOOKS.has(kind):
			return
		var look: Array = RIBBON_LOOKS[kind]
		var rr := Rect2(Vector2((W - RIBBON_SIZE.x) / 2.0, -RIBBON_SIZE.y / 2.0), RIBBON_SIZE)
		GiltDraw.shadow(self, rr, Color(0, 0, 0, 0.67), 10.0, 4.0, 15.0)
		var n := 24
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var rad := RIBBON_SIZE.y / 2.0
		for i in n + 1:   # the right cap, top to bottom
			var a := -PI / 2.0 + PI * float(i) / float(n)
			var p := Vector2(rr.end.x - rad, rr.position.y + rad) + Vector2(cos(a), sin(a)) * rad
			pts.append(p)
			cols.append((look[0] as Color).lerp(look[1], (p.y - rr.position.y) / rr.size.y))
		for i in n + 1:   # the left cap, bottom to top
			var a := PI / 2.0 + PI * float(i) / float(n)
			var p := Vector2(rr.position.x + rad, rr.position.y + rad) + Vector2(cos(a), sin(a)) * rad
			pts.append(p)
			cols.append((look[0] as Color).lerp(look[1], (p.y - rr.position.y) / rr.size.y))
		draw_polygon(pts, cols)
		GiltDraw.box(self, rr, Color.TRANSPARENT, look[2], rad)
		var f := Gilt.font("h", 700, 3.0)
		GiltDraw.text_centered(self, f, Rect2(rr.position + Vector2(1.5, 0), rr.size), String(GemShop.RIBBONS[kind]).to_upper(), 12,
			Color("fff1c8"), 0.5)

	func _radial(c: Vector2, radii: Vector2, col: Color) -> void:
		var n := 40
		var pts := PackedVector2Array([c])
		var cols := PackedColorArray([col])
		for i in n + 1:
			var a := TAU * float(i) / float(n)
			pts.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
			cols.append(Color(col, 0.0))
		for i in n:
			draw_polygon(PackedVector2Array([pts[0], pts[i + 1], pts[i + 2]]), PackedColorArray([cols[0], cols[i + 1], cols[i + 2]]))

	func _ellipse(rect: Rect2, col: Color) -> void:
		_radial(rect.get_center(), rect.size / 2.0, col)
