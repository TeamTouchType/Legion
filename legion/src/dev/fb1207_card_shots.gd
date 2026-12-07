extends SceneTree
## Dev-only evidence of the card items of the owner feedback of 7 Dec 2026 (design/ui-feedback-2026-12-07.md):
## CA1-CA3 (the name and spacing of the front and the rules back), F1 (the stronger "can act" glow), F9 (larger
## ATK / DEF / cost / type icons), G3 (the greyed cost gem of a card that cannot be paid for), G9 (Fusion purple,
## Arcane blue), O10 (statuses clear of the name in the right-click details modal), O13 (a face-down trap shows
## its name to its owner), O20 (the Arcane stone rune gem), O21 / O23 (centred Warrior, the new God icon), O22
## (the grey race pennant) and the CardIcons contract.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_card_shots.gd -- <absolute output dir>
## Writes fronts.png, fronts_hand.png, backs.png, backs_small.png, field.png, inspector.png, icons.png (1600 x 1000).

## Every category, the many-effect cards (Akiramari 146, Solomon 181) and long names.
const ROW_A := [3, 21, 222, 59, 171, 99]           # Basic Warrior, Shen (God), Noble Arthur (Arcane), Abysslord (Fusion), Flying Sandworm (Spirit), Anduras (long)
const ROW_B := [81, 47, 89, 181, 146, 223]         # Fog of War (Spell), Dimensional Conversion (Trap), Fusion Laboratory (Power), Solomon, Akiramari, Tiger Mage (long)
const ROW_SMALL := [3, 21, 222, 59, 171, 81, 47, 89, 181, 146]

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_card"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name))
	print("SHOT ", name)


func _clear() -> void:
	CardInspector.close_all()
	for c in root.get_children():
		if c is Control or c is CanvasLayer:
			c.queue_free()
	await _frames(3)


func _page() -> Control:
	var page := Control.new()
	page.size = Vector2(1600, 1000)
	root.add_child(page)
	page.add_child(GiltBackdrop.new("page"))
	return page


func _view(id: int, extra: Dictionary = {}) -> Dictionary:
	var v := MatchView.def_view(id)
	for k in extra:
		v[k] = extra[k]
	return v


func _card(parent: Control, id: int, kind: String, pos: Vector2, extra: Dictionary = {}) -> CardWidget:
	var w := CardWidget.new()
	w.auto_hover = false
	parent.add_child(w)
	w.setup(_view(id, extra), kind)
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
	await _fronts(false)
	await _shot("fronts.png")
	await _clear()
	await _fronts(true)
	await _shot("backs.png")
	await _clear()
	await _small(false)
	await _shot("fronts_hand.png")
	await _clear()
	await _small(true)
	await _shot("backs_small.png")
	await _clear()
	await _field()
	await _shot("field.png")
	await _clear()
	await _inspector()
	await _shot("inspector.png")
	await _clear()
	await _icons()
	await _shot("icons.png")
	quit()


## Big (240 px) fronts or backs of every category.
func _fronts(back: bool) -> void:
	var page := _page()
	var x := 22.0
	for id in ROW_A:
		var w := _card(page, id, "big", Vector2(x, 24))
		w.flip_t = 1.0 if back else 0.0
		x += 262.0
	x = 22.0
	for id in ROW_B:
		var w := _card(page, id, "big", Vector2(x, 388))
		w.flip_t = 1.0 if back else 0.0
		x += 262.0
	# A row of mini cards under them.
	x = 22.0
	for id in [3, 222, 59, 171, 81, 47, 89, 181, 146, 99, 21, 223, 62]:
		var w := _card(page, id, "mini", Vector2(x, 752 + 30))
		w.size = Vector2(110, 155.5)
		w.custom_minimum_size = w.size
		w.flip_t = 1.0 if back else 0.0
		x += 120.0
		if x > 1500.0:
			break
	await _frames(10)


## Hand-size (152.8 px) and mini (110 px) cards.
func _small(back: bool) -> void:
	var page := _page()
	var x := 18.0
	for id in ROW_SMALL:
		var w := _card(page, id, "hand", Vector2(x, 30))
		w.flip_t = 1.0 if back else 0.0
		x += 158.0
	x = 18.0
	for id in [99, 223, 62, 224, 197, 176, 185, 205, 64, 183]:
		var w := _card(page, id, "hand", Vector2(x, 290))
		w.flip_t = 1.0 if back else 0.0
		x += 158.0
	x = 18.0
	for id in ROW_SMALL + [99, 223, 62]:
		var w := _card(page, id, "mini", Vector2(x, 560))
		w.flip_t = 1.0 if back else 0.0
		x += 120.0
		if x > 1500.0:
			break
	x = 18.0
	for id in [224, 197, 176, 185, 205, 64, 183, 21, 22, 23, 161, 201, 203]:
		var w := _card(page, id, "mini", Vector2(x, 750))
		w.flip_t = 1.0 if back else 0.0
		x += 120.0
		if x > 1500.0:
			break
	await _frames(10)


## Field pieces: compact tokens of every category, the "can act" glow (F1) at hand and field size, the greyed
## cost gem of unaffordable hand cards (G3), face-down Traps (O13: the owner's shows its name).
func _field() -> void:
	var page := _page()
	var x := 24.0
	for id in [3, 21, 222, 59, 171, 81, 47, 89, 181, 146, 99]:
		var cat := String(_view(id).get("category", ""))
		_card(page, id, "board", Vector2(x, 24), {"zone": "unit"} if GiltCardFace.is_unit(_view(id)) else {"zone": "power"})
		x += 106.0
	_label(page, "field tokens", Vector2(24, 162))
	# F1: can act, at hand and field size (plain for comparison).
	x = 24.0
	for st in [["plain", false], ["can act", true]]:
		var a := _card(page, 222, "hand", Vector2(x, 200))
		a.set_ready(bool(st[1]))
		var b := _card(page, 59, "board", Vector2(x + 170, 240), {"zone": "unit"})
		b.set_ready(bool(st[1]))
		_label(page, String(st[0]), Vector2(x, 424))
		x += 300.0
	# A turned (defence) field token that can act.
	var d := _card(page, 3, "board", Vector2(624, 260), {"zone": "unit"})
	d.set_rotated(true)
	d.set_ready(true)
	# G3: payable vs unaffordable cost gems in hand (AP, Arcane, Spirit).
	x = 820.0
	for st in [[181, false], [181, true], [222, true], [171, true]]:
		var w := _card(page, int(st[0]), "hand", Vector2(x, 200), {"zone": "hand"})
		if w.has_method("set_unaffordable"):
			w.call("set_unaffordable", bool(st[1]))
		_label(page, "cannot pay" if bool(st[1]) else "can pay", Vector2(x, 424))
		x += 190.0
	# O13: face-down Traps in a Trap zone (landscape), the owner's (name shown) and the opponent's (hidden).
	x = 24.0
	for id in [47, 50, 85, 205]:
		var set := _card(page, id, "trap", Vector2(x, 470), {"zone": "backrow", "face_up": false})
		set.set_rotated(true)
		set.size = Vector2(134 * 1.0, 94.7)
		x += 150.0
	var hidden := _card(page, 47, "trap", Vector2(x, 470), {"hidden": true, "zone": "backrow"})
	hidden.set_rotated(true)
	hidden.size = Vector2(134, 94.7)
	_label(page, "face-down Traps: yours (names), the opponent's (hidden)", Vector2(24, 574))
	# Bigger set card (a lifted/hovered trap zone) and a long name.
	var big_set := _card(page, 47, "trap", Vector2(800, 470), {"zone": "backrow", "face_up": false})
	big_set.set_rotated(true)
	big_set.size = Vector2(216, 152.8)
	var long_set := _card(page, 50, "trap", Vector2(1040, 470), {"zone": "backrow", "face_up": false})
	long_set.set_rotated(true)
	long_set.size = Vector2(216, 152.8)
	# O10: a card with many statuses at big size (the details view) and as a field token.
	var many := {"retain": 1, "eternal": 1, "pierce": 1, "burn": 2, "poison": 3, "blind": 1, "curse": 1}
	_card(page, 222, "big", Vector2(24, 620), {"zone": "unit", "statuses": many, "runes": 2})
	_card(page, 146, "big", Vector2(290, 620), {"zone": "unit", "statuses": {"poison": 1, "burn": 1}})
	_card(page, 222, "board", Vector2(560, 640), {"zone": "unit", "statuses": many, "runes": 2})
	_card(page, 3, "hand", Vector2(680, 640), {"zone": "unit", "statuses": {"poison": 2, "eternal": 1}})
	await _frames(10)


## O10: the right-click details modal of a unit with statuses.
func _inspector() -> void:
	var page := _page()
	var v := _view(222, {"uid": 7001, "zone": "unit", "statuses": {"retain": 1, "pierce": 1, "burn": 2, "poison": 3, "blind": 1},
		"runes": 2, "atk": 9, "def": 6})
	CardInspector.open(page, v)
	await _frames(20)


## CardIcons: race, type and category glyphs at 16 / 24 / 32 / 48 / 96 px, plus the pennants on cards.
func _icons() -> void:
	var page := _page()
	var sheet := IconSheet.new()
	sheet.size = Vector2(1600, 1000)
	page.add_child(sheet)
	await _frames(6)


class IconSheet extends Control:
	func _draw() -> void:
		var sizes := [16.0, 24.0, 32.0, 48.0, 96.0]
		var rows: Array = []
		for r in CardIcons.RACES:
			rows.append(["race", r, CardIcons.race(r)])
		for t in CardIcons.TYPES:
			rows.append(["type", t, CardIcons.type(t)])
		for c in CardIcons.CATEGORIES:
			rows.append(["category", c, CardIcons.category(c)])
		var f := Gilt.label_font(1.0)
		var col := 0
		var y := 30.0
		var x0 := 30.0
		for i in rows.size():
			var e: Array = rows[i]
			var x := x0
			draw_string(f, Vector2(x, y + 60), String(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Gilt.MUTED)
			x += 80.0
			for s in sizes:
				var r := Rect2(x, y + 50 - s / 2.0, s, s)
				draw_rect(r, Color(1, 1, 1, 0.06), false, 1.0)
				draw_line(Vector2(r.get_center().x, r.position.y - 3), Vector2(r.get_center().x, r.end.y + 3), Color(0, 1, 0, 0.35))
				if e[2] != null:
					draw_texture_rect(e[2], r, false)
				x += s + 14.0
			y += 104.0
			if y > 900.0:
				y = 30.0
				x0 += 520.0
