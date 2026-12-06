class_name BasicUnitPicker
extends VBoxContainer
## The basic-unit Type x Race choice of "Change basic units" (basic-units.png), shared by the rewards and the
## pre-series draft: a TYPE row of seven tiles (the type ring with its icon, the name), a RACE row of tiles
## (the race icon, the name; God when the rules allow it), the tile of the deck's current Type / Race tagged
## "current", and under them the change as two Gilt cards: now (faded) » after (lit in the new Type's
## colour), with the number of basic units it applies to ("×6 cards").
##
##     var p := BasicUnitPicker.new(types, races, options, "Water", "Mage")
##     p.copies = 6
##     p.changed.connect(func(t, r): ...)

signal changed(type: String, race: String)

const TYPE_H := 92.0
const RACE_H := 52.0
const GAP := 10
const CARD := Vector2(206.3, 291.6)

var type: String = ""
var race: String = ""
## Card summaries of every basic unit.
var options: Array = []
## The deck's current Type and Race (the "current" tags and the "now" card).
var current_type := ""
var current_race := ""
## How many basic units the change applies to (0 hides the count).
var copies := 0:
	set(v):
		copies = v
		_sync()
## Show the now / after cards (false: the tiles only).
var show_preview := true:
	set(v):
		show_preview = v
		if _preview_row != null:
			_preview_row.visible = v
var _type_tiles: Dictionary = {}
var _race_tiles: Dictionary = {}
var _preview_row: HBoxContainer
var _now: CardWidget
var _after: CardWidget
var _now_cap: Label
var _after_cap: Label
var _count: Label
var _card := CARD


## `types` / `races`: the choices in display order; `opts`: card summaries of every basic unit;
## `cur_type` / `cur_race`: the current basic unit (and the first choice). `marked` and `narrow` are kept
## for older callers (unused).
func _init(types: Array, races: Array, opts: Array, cur_type: String, cur_race: String, marked: Array = [], narrow: bool = false) -> void:
	name = "BasicUnitPicker"
	options = opts
	type = cur_type
	race = cur_race
	current_type = cur_type
	current_race = cur_race
	if narrow:
		_card = CARD * 0.82
	add_theme_constant_override("separation", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tg := VBoxContainer.new()
	tg.name = "GroupType"
	tg.add_theme_constant_override("separation", 10)
	add_child(tg)
	tg.add_child(GiltSection.new("Type", 13))
	var trow := HBoxContainer.new()
	trow.name = "Types"
	trow.add_theme_constant_override("separation", GAP)
	tg.add_child(trow)
	for t in types:
		var tv := String(t)
		var tile := OptionTile.new(tv, "type", tv == current_type)
		tile.name = "Type_" + tv
		tile.custom_minimum_size.y = TYPE_H
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(func(): choose(tv, race))
		_type_tiles[tv] = tile
		trow.add_child(tile)
	var rg := VBoxContainer.new()
	rg.name = "GroupRace"
	rg.add_theme_constant_override("separation", 10)
	add_child(rg)
	rg.add_child(GiltSection.new("Race", 13))
	var rrow := HBoxContainer.new()
	rrow.name = "Races"
	rrow.add_theme_constant_override("separation", GAP)
	rg.add_child(rrow)
	for r in races:
		var rv := String(r)
		var tile := OptionTile.new(rv, "race", rv == current_race)
		tile.name = "Race_" + rv
		tile.custom_minimum_size.y = RACE_H
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(func(): choose(type, rv))
		_race_tiles[rv] = tile
		rrow.add_child(tile)
	_preview_row = HBoxContainer.new()
	_preview_row.name = "Preview"
	_preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_preview_row.add_theme_constant_override("separation", 28)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_child(_preview_row)
	add_child(pad)
	var now_col := _card_column()
	_now = now_col[1]
	_now_cap = now_col[2]
	(now_col[0] as Control).modulate.a = 0.6
	_preview_row.add_child(now_col[0])
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 8)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chev := Gilt.icon_rect("chevrons-right", 28.0, Gilt.GOLD)
	chev.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(chev)
	_count = Gilt.eyebrow("", 13, Gilt.MUTED, 1.0)
	_count.name = "Copies"
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_count)
	_preview_row.add_child(mid)
	var after_col := _card_column()
	_after = after_col[1]
	_after_cap = after_col[2]
	_preview_row.add_child(after_col[0])
	_sync()


## [column, card, caption] of one preview card.
func _card_column() -> Array:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := GlowHolder.new()
	holder.custom_minimum_size = _card
	col.add_child(holder)
	var w := CardWidget.new()
	w.flip_on_hover = true
	w.auto_hover = false
	holder.add_child(w)
	var cap := Gilt.eyebrow("", 13, Gilt.DIM, 2.0)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size.x = _card.x
	col.add_child(cap)
	return [col, w, cap]


## The card summary of the chosen variant ({} when no basic unit has this Type and Race).
func chosen() -> Dictionary:
	return _find(type, race)


## The card summary of the deck's current basic unit ({} when unknown).
func current() -> Dictionary:
	return _find(current_type, current_race)


func _find(t: String, r: String) -> Dictionary:
	for c in options:
		if String(c["type"]) == t and String(c["race"]) == r:
			return c
	return {}


## Moves keyboard focus to the chosen Type tile.
func focus_first() -> void:
	var t: Control = _type_tiles.get(type, null)
	if t != null and t.is_inside_tree():
		t.grab_focus()


func choose(t: String, r: String) -> void:
	if t == type and r == race:
		return
	type = t
	race = r
	_sync()
	changed.emit(type, race)


func _sync() -> void:
	for k in _type_tiles:
		_type_tiles[k].selected = k == type
	for k in _race_tiles:
		_race_tiles[k].selected = k == race
	if _now == null:
		return
	var c := chosen()
	var cur := current()
	_set_card(_now, cur)
	_set_card(_after, c)
	(_after.get_parent() as GlowHolder).glow = Gilt.type_color(type) if not c.is_empty() else Color(0, 0, 0, 0)
	_now_cap.text = ("Now · %s %s" % [current_type, current_race]).to_upper() if not cur.is_empty() else ""
	_after_cap.text = ("After · %s %s" % [type, race]).to_upper() if not c.is_empty() else "—"
	_after_cap.add_theme_color_override("font_color", Gilt.GOLD_L)
	_count.text = "×%d cards" % copies if copies > 0 else ""


func _set_card(w: CardWidget, c: Dictionary) -> void:
	w.setup(MatchView.summary_view(c) if not c.is_empty() else {}, "big")
	if not c.is_empty():
		GameUi.resize_card(w, _card)
	w.visible = not c.is_empty()


## A preview card's holder: the card fills it; draws the card's drop shadow and the after card's soft glow
## in its new Type's colour.
class GlowHolder extends Container:
	var glow := Color(0, 0, 0, 0):
		set(v):
			glow = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for c in get_children():
				if c is Control:
					fit_child_in_rect(c, Rect2(Vector2.ZERO, size))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.7), 22.0, 10.0, 6.5)
		if glow.a > 0.0:
			GiltDraw.shadow(self, r, Color(glow, 0.5), 22.0, 0.0, 6.5)


## One choice tile of the TYPE / RACE rows: a dark well with a thin gold line (the chosen one warm with a
## pale gold line and a soft glow), the type ring and icon stacked over the name (Type) or the race icon
## beside it (Race), and a small italic "current" tag on the deck's current choice.
class OptionTile extends Control:
	signal pressed
	var value := ""
	var kind := "type"
	var is_current := false
	var selected := false:
		set(v):
			selected = v
			queue_redraw()
	var _hover := 0.0

	func _init(v: String, k: String, cur: bool) -> void:
		value = v
		kind = k
		is_current = cur
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(60, 52)
		mouse_entered.connect(func(): _hover = 1.0; Sfx.hover_item(); queue_redraw())
		mouse_exited.connect(func(): _hover = 0.0; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT) or (has_focus() and event.is_action_pressed("ui_accept")):
			accept_event()
			Sfx.play("select")
			pressed.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if selected:
			GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.25), 14.0, 0.0, 3.0)
			GiltDraw.box(self, r, Color("2a1f12"), Color.TRANSPARENT, 3.0)
			var pts := PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)])
			draw_polygon(pts, PackedColorArray([Color(Gilt.GOLD, 0.2), Color(Gilt.GOLD, 0.08), Color(Gilt.GOLD, 0.08), Color(Gilt.GOLD, 0.2)]))
			GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.GOLD_HI, 3.0)
		else:
			GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), Color(0.788, 0.631, 0.369, 0.4 + 0.35 * _hover), 3.0)
		var name_col := Gilt.GOLD_L if selected else Gilt.PARCH.lerp(Gilt.GOLD_L, _hover * 0.5)
		var f := Gilt.heading_font(1.2 if kind == "type" else 2.0)
		var fs := 12 if value.length() > 8 and size.x < 110.0 else 13
		var label := value.to_upper()
		if kind == "type":
			var ring := Rect2(Vector2((size.x - 40.0) / 2.0, size.y / 2.0 - 32.0), Vector2(40, 40))
			GiltDraw.tex(self, Gilt.part("type_ring"), ring)
			var it := Gilt.type_icon(value)
			GiltDraw.tex_fit(self, it, ring.grow(-10.0))
			GiltDraw.text_centered(self, f, Rect2(0, ring.end.y + 6.0, size.x, 18), label, fs, name_col, 0.0)
		else:
			var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := (size.x - (16.0 + 10.0 + tw)) / 2.0
			var it := Gilt.race_icon(value)
			GiltDraw.tex_fit(self, it, Rect2(Vector2(x, (size.y - 16.0) / 2.0), Vector2(16, 16)), Color(Gilt.GOLD_L if selected else Gilt.GOLD))
			GiltDraw.text_centered(self, f, Rect2(x + 26.0, 0, tw + 4.0, size.y), label, fs, name_col, 0.0)
		if is_current:
			var lf := Gilt.label_font(1.0)
			draw_string(lf, Vector2(8, 5 + lf.get_ascent(11)), "current", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.MUTED)
		if has_focus() and not selected:
			GiltDraw.box(self, r.grow(-2.0), Color.TRANSPARENT, Color(Gilt.GOLD_L, 0.35), 2.0)
