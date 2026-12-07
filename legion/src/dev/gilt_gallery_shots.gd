extends SceneTree
## Dev-only windowed gallery of the Gilt kit and the Gilt card (UI redesign, owner 5 Dec 2026), for design
## reviews against ~/Pictures/legion/screens. Run NOT headless:
##   godot --path legion -s res://src/dev/gilt_gallery_shots.gd -- <absolute output dir>
## Writes kit.png (controls), cards.png (fronts, tokens, backs) and flip.png (rules backs).

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://gilt_gallery"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name))
	print("SHOT ", name)


func _clear() -> void:
	for c in root.get_children():
		if c is Control or c is CanvasLayer:
			c.queue_free()
	await _frames(2)


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	await _kit()
	await _shot("kit.png")
	await _clear()
	await _cards()
	await _shot("cards.png")
	await _clear()
	await _flips()
	await _shot("flip.png")
	quit()


func _kit() -> void:
	var page := Control.new()
	page.size = Vector2(1600, 1000)
	root.add_child(page)
	page.add_child(GiltBackdrop.new("page"))
	var tb := GiltTopBar.new("Main menu", "Card List")
	page.add_child(tb)
	tb.size = Vector2(1600, 72)
	var col := VBoxContainer.new()
	col.position = Vector2(48, 100)
	col.add_theme_constant_override("separation", 16)
	page.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	row.add_child(GiltSearch.new())
	var types := HBoxContainer.new()
	types.add_theme_constant_override("separation", 4)
	for t in ["Fire", "Water", "Earth", "Lightning", "Light", "Dark", "Physical"]:
		types.add_child(GiltChips.type_chip(t, t == "Fire"))
	row.add_child(types)
	var costs := HBoxContainer.new()
	costs.add_theme_constant_override("separation", 2)
	for c in ["0", "1", "2", "3", "4+"]:
		costs.add_child(GiltChips.cost_chip(c, c == "1"))
	row.add_child(costs)
	var sel := GiltSelect.new(140)
	sel.italic = true
	sel.add_item("All Categories")
	row.add_child(sel)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 16)
	col.add_child(row2)
	row2.add_child(GiltButton.new("Host Lobby", "primary"))
	row2.add_child(GiltButton.new("Cancel"))
	row2.add_child(GiltButton.new("View Art", "secondary", "image"))
	row2.add_child(GiltButton.new("Delete", "danger", "trash-2"))
	row2.add_child(GiltButton.new("View full list", "ghost", "list"))
	var segs := HBoxContainer.new()
	segs.add_theme_constant_override("separation", 8)
	for t in ["Single game", "Best of 3", "Best of 5"]:
		segs.add_child(GiltButton.segment(t, t == "Best of 3"))
	col.add_child(segs)
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 24)
	col.add_child(row3)
	row3.add_child(GiltCheck.new("Reduced motion", false))
	row3.add_child(GiltCheck.new("Custom cursor", true))
	var sl := GiltSlider.new(170)
	sl.value = 0.8
	row3.add_child(sl)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	tags.add_child(GiltTag.new("Unit"))
	tags.add_child(GiltTag.new("3 AP", "gem"))
	tags.add_child(GiltTag.new("Mage", "", Gilt.GOLD, Gilt.race_icon("Mage")))
	tags.add_child(GiltTag.new("Light", "", Gilt.GOLD, Gilt.type_icon("Light")))
	row3.add_child(tags)
	row3.add_child(GiltPips.new(3, 2))
	var row4 := HBoxContainer.new()
	row4.add_theme_constant_override("separation", 16)
	col.add_child(row4)
	row4.add_child(GiltMedallion.new(3))
	var sb := VBoxContainer.new()
	sb.custom_minimum_size = Vector2(300, 0)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	stats.add_child(GiltStatBox.new("ATK", 24, 24))
	stats.add_child(GiltStatBox.new("DEF", 12, 8))
	sb.add_child(stats)
	sb.add_child(GiltRulesBlock.new([{"title": "On Summon", "text": "If you have another Unit in this Column: you can draw a card and gain +1 AP."},
		{"title": "Once Per Turn", "text": "You can lose -1 AP to Summon a Unit with 20 ATK or less from Spent in this Column."}], 13.5, 300))
	row4.add_child(sb)
	var av := GiltAvatar.new(PlayerProfile.avatar(), 44)
	row4.add_child(av)
	var m := GiltModal.new("Options · This device", "Settings", Vector2(560, 380))
	m.panel_pos = Vector2(980, 560)
	m.scrim = false
	m.body.add_child(GiltSection.new("Display"))
	var s2 := GiltSelect.new(210)
	s2.add_item("Fullscreen")
	s2.add_item("Windowed")
	m.body.add_child(s2)
	m.footer.add_child(GiltButton.new("Defaults", "secondary", "rotate-ccw"))
	m.footer.add_child(GiltButton.new("Close"))
	m.open(page)
	var logo := GiltLogo.block(72, 14, 360.0)
	logo.position = Vector2(48, 560)
	page.add_child(logo)
	await _frames(20)


func _card(parent: Control, id: int, kind: String, pos: Vector2, extra: Dictionary = {}, rot: bool = false) -> CardWidget:
	var v := MatchView.def_view(id)
	for k in extra:
		v[k] = extra[k]
	var w := CardWidget.new()
	parent.add_child(w)
	w.setup(v, kind, "", rot)
	w.position = pos
	return w


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return 1


func _cards() -> void:
	var page := Control.new()
	page.size = Vector2(1600, 1000)
	root.add_child(page)
	page.add_child(GiltBackdrop.new("page"))
	var names := ["Draconic Outcast", "Chaos Witch", "Mithral Dome", "Fog of War", "Owlbear Druid",
		"The Legendary Swordsman", "Soul of Just Balance", "Basic Mage"]
	var x := 30.0
	for n in names:
		_card(page, _find(n), "big" if n == "Draconic Outcast" else "mini", Vector2(x, 30))
		x += 260.0 if n == "Draconic Outcast" else 125.0
	# A power, an Akiramari (no race, no type), a God.
	_card(page, _find("Chains of Binding"), "mini", Vector2(30, 400))
	_card(page, _find("Akiramari"), "mini", Vector2(155, 400))
	_card(page, _find("Zorath, Shadow of the World"), "mini", Vector2(280, 400))
	# Field tokens: attack, defence (rotated), statuses, upgrades.
	var zx := 430.0
	_card(page, _find("Corrupted Narzyl"), "board", Vector2(zx, 400), {"zone": "unit", "statuses": {"paralyse": 1, "burn": 2}, "runes": 3})
	_card(page, _find("Battle Komodo"), "board", Vector2(zx + 110, 420), {"zone": "unit"}, true)
	_card(page, _find("Wukong, Monk of Agility"), "board", Vector2(zx + 260, 400), {"zone": "unit", "atk": 32, "printed_atk": 16, "upgrades": [{"key": "empower", "used": false}]})
	_card(page, _find("Chains of Binding"), "power", Vector2(zx + 370, 400))
	var set := _card(page, _find("Mithral Dome"), "trap", Vector2(zx + 480, 420), {"zone": "backrow", "face_up": false}, true)
	set.size = Vector2(134, 76)
	_card(page, _find("Fog of War"), "board", Vector2(zx + 640, 400), {"hidden": true})
	# Hand cards.
	var hx := 30.0
	for n in ["Fledgling Drake", "Tag Team - X", "Fog of War", "Mithral Dome", "Draconic Outcast"]:
		_card(page, _find(n), "hand", Vector2(hx, 640))
		hx += 165.0
	var r := _card(page, _find("Sparky"), "hand", Vector2(hx + 20, 640))
	r.set_ready(true)
	await _frames(20)


func _flips() -> void:
	var page := Control.new()
	page.size = Vector2(1600, 1000)
	root.add_child(page)
	page.add_child(GiltBackdrop.new("page"))
	var x := 40.0
	for n in ["Courageous Soldier", "Chaos Witch", "Owlbear Druid", "The Legendary Swordsman", "Mithral Dome", "Basic Mage"]:
		var w := _card(page, _find(n), "big", Vector2(x, 40))
		w.flip_t = 1.0
		x += 255.0
	x = 40.0
	for n in ["Corrupted Narzyl", "Symbiote Spawn", "Zorath, Shadow of the World", "Wukong, Monk of Agility", "Abysslord"]:
		var w := _card(page, _find(n), "mini", Vector2(x, 420))
		w.flip_t = 1.0
		x += 130.0
	var half := _card(page, _find("Tag Team - J"), "big", Vector2(760, 420))
	half.flip_t = 0.35
	await _frames(20)
