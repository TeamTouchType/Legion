extends SceneTree
## Dev-only evidence of the card feedback of 6 Dec 2026 (design/ui-feedback-2026-12-06.md C1-C3): every
## category's border at field (94.7), mini (110), hand (152.8) and big (240) widths; the thin hover, selected
## and "can act" halos (alone and combined) at hand, mini and field size; short- and long-text rules backs.
## Run NOT headless:
##   godot --path legion -s res://src/dev/card_feedback_shots.gd -- <absolute output dir>
## Writes borders.png, borders_big.png, glows.png, backs.png, piles.png and scroll.png (1600 x 1000; piles: the field's pile
## stacks plain / ready / selected / both, the opponent's hand fan and the draft slots, all rounded; scroll:
## D6, a clipped list scrolled so the top row's top-left corners are out of view, its cards still drawn). Glows are shot under reduced
## motion so the breathing halos hold still at full strength.

const CATS := ["Draconic Outcast", "Fog of War", "Mithral Dome", "Chains of Binding", "Owlbear Druid",
	"The Legendary Swordsman", "Soul of Just Balance"]

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://card_feedback"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name))
	print("SHOT ", name)


func _clear() -> void:
	for c in root.get_children():
		if c is Control or c is CanvasLayer:
			c.queue_free()
	await _frames(2)


func _page() -> Control:
	var page := Control.new()
	page.size = Vector2(1600, 1000)
	root.add_child(page)
	page.add_child(GiltBackdrop.new("page"))
	return page


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return 1


func _card(parent: Control, name: String, kind: String, pos: Vector2, extra: Dictionary = {}) -> CardWidget:
	var v := MatchView.def_view(_find(name))
	for k in extra:
		v[k] = extra[k]
	var w := CardWidget.new()
	w.auto_hover = false
	parent.add_child(w)
	w.setup(v, kind)
	w.position = pos
	return w


func _label(parent: Control, text: String, pos: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Gilt.MUTED)
	parent.add_child(l)


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = true
	await _borders()
	await _shot("borders.png")
	await _clear()
	await _borders_big()
	await _shot("borders_big.png")
	await _clear()
	await _glows()
	await _shot("glows.png")
	await _clear()
	await _backs()
	await _shot("backs.png")
	await _clear()
	await _piles()
	await _shot("piles.png")
	await _clear()
	await _scroll()
	await _shot("scroll.png")
	quit()


## Every category at hand, mini and field size.
func _borders() -> void:
	var page := _page()
	var x := 30.0
	for n in CATS:
		_card(page, n, "hand", Vector2(x, 30))
		_card(page, n, "mini", Vector2(x + 20, 290))
		_card(page, n, "board", Vector2(x + 28, 490), {"zone": "unit"} if GiltCardFace.is_unit(MatchView.def_view(_find(n))) else {})
		x += 220.0
	_label(page, "hand 152.8", Vector2(30, 250))
	_label(page, "mini 110", Vector2(30, 450))
	_label(page, "field 94.7", Vector2(30, 630))
	# Face-down: a pile / opponent card back and a set card in a trap zone.
	_card(page, "Fog of War", "board", Vector2(58, 700), {"hidden": true})
	var set := _card(page, "Mithral Dome", "trap", Vector2(200, 720), {"zone": "backrow", "face_up": false})
	set.set_rotated(true)
	set.size = Vector2(134, 76)
	await _frames(10)


func _borders_big() -> void:
	var page := _page()
	var x := 20.0
	for i in 6:
		_card(page, CATS[i], "big", Vector2(x, 30))
		x += 262.0
	_card(page, CATS[6], "big", Vector2(20, 400))
	await _frames(10)


## Hover / selected / ready halos alone and combined, at hand, mini and field size.
func _glows() -> void:
	var page := _page()
	var states := [["plain", false, false, false], ["hover", true, false, false], ["selected", false, true, false],
		["ready", false, false, true], ["ready + hover", true, false, true], ["ready + selected", false, true, true]]
	var x := 40.0
	for st in states:
		var a := _card(page, "Sparky", "hand", Vector2(x, 40))
		var b := _card(page, "Fog of War", "mini", Vector2(x + 20, 300))
		var c := _card(page, "Corrupted Narzyl", "board", Vector2(x + 28, 500), {"zone": "unit"})
		for w in [a, b, c]:
			(w as CardWidget).hovered = bool(st[1])
			(w as CardWidget).set_marks(false, bool(st[2]))
			(w as CardWidget).set_ready(bool(st[3]))
		_label(page, String(st[0]), Vector2(x, 660))
		x += 255.0
	# A turned (defence) field token, ready; collection-size (205 px) cards hovered and selected.
	var d := _card(page, "Battle Komodo", "board", Vector2(40, 720), {"zone": "unit"})
	d.set_rotated(true)
	d.set_ready(true)
	var e := _card(page, "Owlbear Druid", "big", Vector2(300, 690))
	e.custom_minimum_size = Vector2(205, 205 / GiltCardFace.ASPECT)
	e.size = e.custom_minimum_size
	e.hovered = true
	var f := _card(page, "Mithral Dome", "big", Vector2(560, 690))
	f.custom_minimum_size = Vector2(205, 205 / GiltCardFace.ASPECT)
	f.size = f.custom_minimum_size
	f.set_marks(false, true)
	await _frames(10)


## Short- and long-text rules backs at hand, mini and big size (C3: no ATK / DEF, the text fills the back).
func _backs() -> void:
	var page := _page()
	var x := 30.0
	for n in ["Basic Mage", "Kamikaze Krew", "Chaos Witch", "Wukong, Monk of Agility", "Akiramari", "Demented Apparition"]:
		var w := _card(page, n, "big", Vector2(x, 30))
		w.flip_t = 1.0
		x += 258.0
	x = 30.0
	for n in ["Kamikaze Krew", "Chaos Witch", "Wukong, Monk of Agility", "Akiramari"]:
		var w := _card(page, n, "hand", Vector2(x, 400))
		w.flip_t = 1.0
		x += 165.0
	for n in ["Kamikaze Krew", "Chaos Witch", "Wukong, Monk of Agility", "Akiramari", "Basic Mage"]:
		var w := _card(page, n, "mini", Vector2(x, 400))
		w.flip_t = 1.0
		x += 122.0
	await _frames(10)


## Card-shaped field pieces (owner, 6 Dec 2026: cards rounded everywhere, thin halos): pile stacks in each
## mark state, the opponent's hand fan, the draft slots.
func _piles() -> void:
	var page := _page()
	var states := [["plain", false, false], ["ready", true, false], ["selected", false, true], ["ready + selected", true, true]]
	var x := 60.0
	for st in states:
		var p := PileStack.new()
		p.zone = "extra"
		p.title = "Extra"
		p.count = 3
		p.shown_count = 3.0
		p.ready_mark = bool(st[1])
		p.selected = bool(st[2])
		p.position = Vector2(x, 60)
		page.add_child(p)
		p.size = Vector2(98, 134) * 1.5
		_label(page, String(st[0]), Vector2(x, 280))
		x += 220.0
	var fan := OppHandFan.new()
	fan.position = Vector2(60, 360)
	fan.size = Vector2(200, 60)
	page.add_child(fan)
	fan.set_count(6)
	_label(page, "opponent hand", Vector2(60, 430))
	var slots := DraftSlots.new()
	slots.position = Vector2(400, 360)
	page.add_child(slots)
	var picks := ["Fog of War", "Chaos Witch", "Mithral Dome", "Basic Mage", "Sparky"].map(func(n): return MatchView.def_view(_find(n)))
	picks.append("trap")   # a pick known only by its kind
	slots.setup(12, picks)
	await _frames(10)


## D6: a clipped scrolling list scrolled 150 px: the top row's cards, their top-left corners out of view, must
## still draw their lower part (the face is no longer culled by a zero-size rect at the corner).
func _scroll() -> void:
	var page := _page()
	var frame := Panel.new()
	frame.position = Vector2(60, 60)
	frame.size = Vector2(760, 420)
	page.add_child(frame)
	var sc := ScrollContainer.new()
	sc.position = Vector2(80, 80)
	sc.size = Vector2(720, 380)
	page.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	sc.add_child(grid)
	for n in ["Fog of War", "Chaos Witch", "Mithral Dome", "Sparky", "Owlbear Druid", "Wukong, Monk of Agility",
			"Basic Mage", "Akiramari", "Kamikaze Krew", "Draconic Outcast", "Hydra", "Abraxus Terrormane"]:
		var w := CardWidget.new()
		w.setup(MatchView.def_view(_find(n)), "hand")
		grid.add_child(w)
	await _frames(4)
	sc.scroll_vertical = 150
	_label(page, "scrolled 150 px: the top row, its top corners clipped, still draws", Vector2(60, 500))
	await _frames(10)
