extends SceneTree
## Every card look on fixed pages, as PNGs: each card of the game as a hand front, a rules back and a field token, then
## every size, orientation, state, finish, border, status, stamp, card back and empty zone. Two versions of the card code
## that look alike give the same files (compare them pixel for pixel): a refactor's proof for src/ui/card.
##   tools/godot_bg.sh --path legion -s res://tests/visual/card_sheet.gd -- <absolute output dir> --no-steam
## Run it with GODOT_BG_HOME set to an empty folder, so the player's own files are neither read nor written. Nothing on
## the pages animates: reduce motion is on and the cosmetic shaders show one fixed time.

const PAGE := Vector2i(1600, 1000)
const FINISHES := ["", "foil", "gilded", "holo"]
const BORDERS := ["", "bronze", "silver", "gold", "elemental"]
const KINDS := ["board", "power", "trap", "hand", "mini", "big", "back"]

var out_dir := ""
var _page: Control
var _at := Vector2.ZERO
var _row_h := 0.0
var _page_name := ""
var _page_no := 0
var _pages := 0


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_size(PAGE)
	create_timer(280.0).timeout.connect(func(): print("SHEET TIMEOUT"); quit(9))
	_run.call_deferred()


func _run() -> void:
	UIStyle.reduce_motion = true
	Sfx._muted = true
	PlayerProgress.persist = false
	CardCosmetics.set_fixed_time(1.3)
	CardLayouts.clock_ms = func() -> float: return 12345.0
	for i in 5:
		await process_frame
	UIStyle.reduce_motion = true
	await _every_card()
	await _kinds()
	await _states()
	await _cosmetics()
	await _statuses_and_stamps()
	await _backs()
	await _zones()
	await _details()
	print("SHEET DONE pages=", _pages)
	quit(0)


# ---------------------------------------------------------------- pages

func _begin(n: String) -> void:
	_page_name = n
	_page_no = 0
	_new_page()


func _new_page() -> void:
	_page = Control.new()
	_page.size = Vector2(PAGE)
	var bg := ColorRect.new()
	bg.color = Color("3a3028")
	bg.size = Vector2(PAGE)
	_page.add_child(bg)
	root.add_child(_page)
	_at = Vector2(12, 12)
	_row_h = 0.0


func _flush() -> void:
	for i in 4:
		Engine.max_fps = 0
		await process_frame
	RenderingServer.force_draw(false)
	_page_no += 1
	_pages += 1
	root.get_texture().get_image().save_png(out_dir.path_join("%s_%02d.png" % [_page_name, _page_no]))
	_page.queue_free()
	await process_frame


## Adds `c` (`sz` px) at the next free place, on a new page when this one is full.
func _put(c: Control, sz: Vector2, gap: float = 14.0) -> void:
	if _at.x + sz.x + 12.0 > PAGE.x:
		_at = Vector2(12, _at.y + _row_h + gap)
		_row_h = 0.0
	if _at.y + sz.y + 12.0 > PAGE.y:
		await _flush()
		_new_page()
	c.position = _at
	_page.add_child(c)
	_at.x += sz.x + gap
	_row_h = maxf(_row_h, sz.y)


func _card(v: Dictionary, kind: String, rot: bool = false, prepare: Callable = Callable()) -> void:
	var w := CardWidget.new()
	w.auto_hover = false
	w.setup(v, kind, "", rot)
	if prepare.is_valid():
		prepare.call(w)
	await _put(w, w.size)


# ---------------------------------------------------------------- views

func _view(id: int, more: Dictionary = {}) -> Dictionary:
	var v := MatchView.def_view(id).duplicate(true)
	v.merge(more, true)
	return v


## A view as the Field shows it: in a unit zone, with a live copy's uid.
func _field(id: int, more: Dictionary = {}) -> Dictionary:
	var v := _view(id, {"uid": 500 + id, "zone": "unit", "statuses": {}, "runes": 0, "face_up": true})
	v.merge(more, true)
	return v


## One card of each category, and the units of every Type.
func _samples() -> Array:
	var seen := {}
	var out: Array = []
	for d in CardDB.all():
		var unit := CardDB.is_unit_category(String(d["category"]))
		var key := "%s|%s" % [d["category"], d["type"] if unit else ""]
		if not seen.has(key):
			seen[key] = true
			out.append(int(d["id"]))
	return out


func _first(cat: String) -> int:
	for d in CardDB.all():
		if String(d["category"]) == cat:
			return int(d["id"])
	return 1


# ---------------------------------------------------------------- content

func _every_card() -> void:
	_begin("all_hand")
	for d in CardDB.all():
		await _card(_view(int(d["id"])), "hand")
	await _flush()
	_begin("all_rules")
	for d in CardDB.all():
		await _card(_view(int(d["id"])), "hand", false, func(w): w.flip_t = 1.0)
	await _flush()
	_begin("all_field")
	for d in CardDB.all():
		await _card(_field(int(d["id"])), "board")
	await _flush()


func _kinds() -> void:
	_begin("kinds")
	for id in _samples():
		for kind in KINDS:
			if kind == "big":
				continue
			await _card(_view(id), kind)
	await _flush()
	_begin("kinds_turned")
	for id in _samples():
		for kind in ["board", "trap", "hand", "back"]:
			await _card(_field(id), kind, true)
	await _flush()
	_begin("big")
	for id in _samples():
		await _card(_view(id), "big")
		await _card(_view(id), "big", false, func(w): w.flip_t = 1.0)
	await _flush()


func _states() -> void:
	_begin("states")
	var marks := {
		"rest": func(_w): pass,
		"unaffordable": func(w): w.set_unaffordable(true),
		"blocked": func(w): w.set_blocked(true),
		"ready": func(w): w.set_ready(true),
		"selected": func(w): w.set_marks(false, true),
		"target": func(w): w.set_marks(true, false),
		"dimmed": func(w): w.set_marks(false, false, true),
		"soft_dim": func(w): w.set_marks(false, false, false, true),
		"picked": func(w): w.set_picked(true),
		"preview_target": func(w): w.set_preview_target(true),
		"hovered": func(w): w.hovered = true,
		"order": func(w): w.order_no = 3,
		"flash": func(w): w.fx_flash = 0.6,
		"glow": func(w): w.fx_glow = Color(0.4, 0.8, 1.0, 0.8),
		"lifted": func(w): w.lift_k = 1.13; w.lift_offset = Vector2(0, -6),
		"shrunk": func(w): w.scale = Vector2(0.7, 0.7),
		"turning_a": func(w): w.flip_t = 0.2,
		"turning_b": func(w): w.flip_t = 0.8,
		"pv_atk_up": func(w): w.set_preview("atk", 34, 6),
		"pv_atk_down": func(w): w.set_preview("atk", 4, -4),
		"pv_def": func(w): w.set_preview("def", 120, 0),
	}
	for cat in ["basic_unit", "fusion", "arcane", "spirit", "spell"]:
		var id := _first(cat)
		for n in marks:
			await _card(_field(id) if cat != "spell" else _view(id), "board", false, marks[n])
		for n in marks:
			await _card(_view(id), "hand", false, marks[n])
	for n in marks:
		await _card(_field(_first("unit")), "board", true, marks[n])
	await _flush()
	_begin("values")
	for cat in ["basic_unit", "arcane", "spirit", "spell"]:
		var id := _first(cat)
		var printed := int(CardDB.get_def(id)["cost"])
		for dc in [-1, 0, 1, 12]:
			for grey in [false, true]:
				await _card(_view(id, {"uid": 9, "cost": printed + dc, "printed_cost": printed}), "hand", false,
					func(w): w.set_unaffordable(grey))
	for st in [[30, 8], [2, 8], [8, 8], [100, 8], [1234, 8]]:
		await _card(_field(_first("unit"), {"atk": st[0], "printed_atk": st[1], "def": st[0], "printed_def": st[1]}), "board")
		await _card(_field(_first("unit"), {"atk": st[0], "printed_atk": st[1], "def": st[0], "printed_def": st[1]}), "board", true)
		await _card(_field(_first("unit"), {"atk": st[0], "base_atk": 20, "printed_atk": 8, "def": st[0], "base_def": 20, "printed_def": 8}), "hand")
	await _card(_view(_first("trap"), {"cost": null}), "hand")
	await _card(_view(_first("unit"), {"neutral_frame": true}), "hand")
	await _card({"name": "A card with no art and quite a long name indeed", "category": "unit", "type": "Fire", "race": "Mage",
		"cost": 2, "printed_cost": 2, "atk": 5, "def": 6}, "hand")
	await _flush()


func _cosmetics() -> void:
	_begin("cosmetics")
	for id in [_first("basic_unit"), _first("fusion"), _first("spell"), _first("trap"), _first("power")]:
		for f in FINISHES:
			for b in BORDERS:
				await _card(_view(id, {"finish": f, "border": b}), "mini")
	for d in CardDB.ELEMENTS:
		for x in CardDB.all():
			if String(x["type"]) == d:
				await _card(_view(int(x["id"]), {"finish": "holo", "border": "elemental"}), "hand")
				break
	for r in ["rare", "super", "ultra"]:
		await _card(_view(38, {"alt_art": true, "alt_rarity": r}), "hand")
		await _card(_view(38, {"alt_art": true, "alt_rarity": r, "border": "gold"}), "hand", false, func(w): w.flip_t = 1.0)
		await _card(_field(38, {"alt_art": true, "alt_rarity": r, "border": "silver"}), "board", true)
	await _flush()


func _statuses_and_stamps() -> void:
	_begin("marks")
	var id := _first("unit")
	var all := {}
	for s in CardDB.STATUS_ORDER:
		all[s] = 2
		await _card(_field(id, {"statuses": {s: 1}}), "board")
		await _card(_field(id, {"statuses": {s: 3}}), "hand")
	for n in [1, 4]:
		await _card(_field(id, {"runes": n}), "board")
	for kind in ["board", "hand"]:
		for rot in [false, true]:
			await _card(_field(id, {"statuses": all, "runes": 2}), kind, rot)
	var keys := CardStamps.keys()
	for k in keys:
		for used in [false, true]:
			await _card(_view(id, {"upgrades": [{"key": k, "used": used}]}), "mini")
	for n in [2, 4, 8, keys.size()]:
		var ups := keys.slice(0, n)
		await _card(_view(id, {"upgrades": ups}), "hand")
		await _card(_view(id, {"upgrades": ups}), "hand", false, func(w): w.flip_t = 1.0)
		await _card(_field(id, {"upgrades": ups}), "board")
		await _card(_field(id, {"upgrades": ups}), "board", true)
		await _card(_view(_first("spell"), {"upgrades": ups}), "hand")
	await _flush()


func _backs() -> void:
	_begin("backs")
	for b in CardBack.STYLES:
		for kind in ["back", "board", "hand"]:
			await _card({"hidden": true, "card_back": b}, kind)
		await _card({"hidden": true, "card_back": b}, "board", true)
		await _card({"hidden": true, "zone": "backrow", "card_back": b}, "trap", true)
		for id in [_first("trap"), _first("spell"), _long_named("trap")]:
			await _card(_view(id, {"zone": "backrow", "face_up": false, "card_back": b}), "trap", true)
			await _card(_view(id, {"zone": "backrow", "face_up": false, "card_back": b}), "trap", false)
	await _flush()
	_begin("fan")
	for n in [1, 5, 8, 12]:
		var f := OppHandFan.new()
		f.size = Vector2(1500, 180)
		f.set_count(n)
		f.set_mid(750.0)
		await _put(f, f.size)
	for n in [0, 1, 12, 40]:
		var p := PileStack.new()
		p.size = Vector2(120, 170)
		p.set_pile(n, true)
		await _put(p, p.size)
	await _flush()


func _long_named(cat: String) -> int:
	var best := _first(cat)
	for d in CardDB.all():
		if String(d["category"]) == cat and String(d["name"]).length() > String(CardDB.get_def(best)["name"]).length():
			best = int(d["id"])
	return best


## The empty zones in every mark: plain, dimmed, gently dimmed, to be picked, and picked under the pointer.
func _zones() -> void:
	_begin("zones")
	for kind in ["board", "trap", "power"]:
		for sz in [CardWidget.EMPTY_SIZES[kind], Vector2(101.3, 77.7), Vector2(212, 160)]:
			for state in 5:
				var w := CardWidget.new()
				w.auto_hover = false
				w.setup({}, kind)
				w.size = sz
				match state:
					1: w.set_marks(false, false, true)
					2: w.set_marks(false, false, false, true)
					3: w.set_marks(true, false)
					4:
						w.set_marks(true, false)
						w._mouse_in = true
				await _put(w, sz)
	await _flush()


## The match sidebar's Card details pane.
func _details() -> void:
	_begin("details")
	var loud := {"cost": 9, "atk": 30, "def": 1, "statuses": {"poison": 2, "retain": 1}, "runes": 2, "controlled_until": 7,
		"stat_parts": ["Base 8/6", "Krakeshin +6/+0"], "cost_parts": ["Magical Council -1 AP"]}
	for id in _samples():
		for more in [{}, loud]:
			var host := Control.new()
			host.custom_minimum_size = Vector2(300, 480)
			host.size = Vector2(300, 480)
			host.clip_contents = true
			var p := CardDetailsPanel.new()
			if &"gilt" in p:
				p.set(&"gilt", true)
			p.art_crop = true
			host.add_child(p)
			p.size = Vector2(290, 0)
			p.show_card(_field(id, more))
			await _put(host, host.size)
	await _flush()
