class_name DeckListTile
extends BaseButton
## A deck tile of the Decks page (D11, owner 6 Dec 2026; DL5, 7 Dec 2026: square with more padding at the
## bottom; B2, 7 Dec 2026: the description), shared with the deck select screen before a game (B33: DeckTile
## extends it with View full list). 262 x 262: the cover band (the showcase card's art fading into the panel),
## the name, a one-line excerpt of the description (only when the deck has one; a structure deck's theme) and,
## under a faint rule, the Main / Extra counts with the record or why the deck cannot be played.
## Selected: a pale gold line and glow, the name in gold. Hover warms the line and lifts the art a little,
## eased (at once under Reduce motion). `dimmed`: a veil over the art and a dim name (a deck that cannot be
## chosen there). pulse(): a gold flash of the line (the deck just saved, B4).
## Emits `pressed` (BaseButton) and `double_clicked`.
## Owner, 10 Dec 2026 (evening; card collection): a saved deck holding cards not owned often enough is incomplete
## (DeckStore.deck_problems): an ember INCOMPLETE badge sits on its cover and the counts line reads "N missing".
## Structure decks are the game's and never incomplete.

signal double_clicked

## Tile size (D11: four to a row; DL5: square) and the cover band's height.
const TILE := Vector2(262, 262)
const COVER_H := 176.0
## Padding under the counts line (DL5) and at the sides.
const BOTTOM_PAD := 20.0
const SIDE_PAD := 16.0
## Where the name starts: a little up into the art's dark fade, so the description has its line (B2).
const NAME_TOP := COVER_H - 20.0
## Description excerpt: font size and the most characters taken from it (one line, then an ellipsis).
const DESC_SIZE := 14
const DESC_CHARS := 90
## Seconds of the hover ease and of the pulse.
const HOVER_TIME := 0.16
const PULSE_TIME := 0.9

## {name, cards (ids), description, structure, ...} as the Decks page lists it.
var deck: Dictionary = {}
## The deck's record from the player's statistics ({} when none).
var stats: Dictionary = {}
var selected := false:
	set(v):
		selected = v
		_apply()
## A veil over the art and a dim name: the deck cannot be chosen where it shows.
var dimmed := false:
	set(v):
		dimmed = v
		_apply()
## Height under the counts line kept free for a subclass's footer (DeckTile: View full list).
var foot_h := 0.0:
	set(v):
		foot_h = v
		custom_minimum_size = TILE + Vector2(0, foot_h)
		if _info != null:
			_info.offset_bottom = -BOTTOM_PAD - foot_h

var _art: Texture2D
var _art_id := -1
var _hover := 0.0
var _hover_tw: Tween
var _pulse := 0.0
var _pulse_tw: Tween
var _info: VBoxContainer
var _name: Label
var _desc: Label
## Copies the deck lacks (0: complete, or a structure deck).
var missing := 0


func _init(d: Dictionary = {}, st: Dictionary = {}) -> void:
	deck = d
	stats = st
	name = "Deck_" + String(d.get("name", "")).validate_node_name()
	custom_minimum_size = TILE
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var cards: Array = d.get("cards", [])
	if not bool(d.get("structure", false)):
		missing = DeckStore.missing_copies(cards)
	var show := DeckFacts.showcase(cards, 1)
	if not show.is_empty():
		_art_id = int(show[0])
		_art = CardArt.texture_for({"id": _art_id})
	_info = VBoxContainer.new()
	_info.name = "Info"
	_info.add_theme_constant_override("separation", 3)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.anchor_right = 1.0
	_info.anchor_bottom = 1.0
	_info.offset_left = SIDE_PAD
	_info.offset_right = -SIDE_PAD
	_info.offset_top = NAME_TOP
	_info.offset_bottom = -BOTTOM_PAD
	add_child(_info)
	_name = Gilt.heading(String(d.get("name", "")).to_upper(), 15, Gilt.IVORY, 1.5)
	_name.name = "Name"
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info.add_child(_name)
	var ex := excerpt(String(d.get("description", "")))
	_desc = Gilt.body(ex, DESC_SIZE, Gilt.MUTED)
	_desc.name = "Description"
	_desc.clip_text = true
	_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc.visible = ex != ""
	_desc.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_desc.add_theme_constant_override("shadow_offset_y", 1)
	_info.add_child(_desc)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_child(sp)
	var meta := Meta.new(cards, st)
	if meta.warn == "" and missing > 0:
		meta.warn = "%d missing" % missing
	_info.add_child(meta)
	mouse_entered.connect(func(): _ease_hover(1.0))
	mouse_exited.connect(func(): _ease_hover(0.0))


## The description as one line for a tile: its lines joined, spaces collapsed, at most DESC_CHARS characters
## ("" when it has none). The label trims what does not fit with an ellipsis.
static func excerpt(text: String) -> String:
	var t := text.replace("\r", " ").replace("\n", " ").replace("\t", " ").strip_edges()
	while t.contains("  "):
		t = t.replace("  ", " ")
	return t.left(DESC_CHARS)


func deck_name() -> String:
	return String(deck.get("name", ""))


func set_selected(on: bool) -> void:
	selected = on


## The card whose art the cover shows (-1: none, an empty deck).
func cover_id() -> int:
	return _art_id


## The cover's art (null: none).
func cover_art() -> Texture2D:
	return _art


## True when the deck shows as incomplete (its INCOMPLETE badge).
func incomplete() -> bool:
	return missing > 0


## The description excerpt as shown ("" when none).
func description_text() -> String:
	return _desc.text if _desc.visible else ""


## Shows `text` as the deck's description (its excerpt; "" hides the line).
func set_description(text: String) -> void:
	deck["description"] = text
	var ex := excerpt(text)
	_desc.text = ex
	_desc.visible = ex != ""


## The tile's texts (tests: what a tile shows).
func texts() -> Array:
	var out: Array = []
	for l in find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree() or ((l as Label).visible and not is_inside_tree()):
			if (l as Label).text != "":
				out.append((l as Label).text)
	return out


## A gold flash of the line that fades over PULSE_TIME (the deck just saved, B4). Nothing under Reduce motion
## (the selection shows it).
func pulse() -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
	_pulse_tw = create_tween()
	_pulse_tw.tween_method(_set_pulse, 1.0, 0.0, PULSE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _set_pulse(v: float) -> void:
	_pulse = v
	queue_redraw()


func _ease_hover(to: float) -> void:
	if _hover_tw != null and _hover_tw.is_valid():
		_hover_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		_hover = to
		queue_redraw()
		return
	_hover_tw = create_tween()
	_hover_tw.tween_method(func(k: float): _hover = k; queue_redraw(), _hover, to, HOVER_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply() -> void:
	if _name == null:
		return
	var col := Gilt.GOLD_L if selected else Gilt.IVORY
	if dimmed and not selected:
		col = Gilt.MUTED
	_name.add_theme_color_override("font_color", col)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
		double_clicked.emit()
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if selected:
		GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.27), 12.0, 0.0, 4.0)
	else:
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 12.0, 8.0, 4.0)
	if _pulse > 0.0:
		GiltDraw.shadow(self, r, Color(0.95, 0.8, 0.5, 0.45 * _pulse), 18.0, 0.0, 4.0)
	GiltDraw.panel(self, r, Gilt.PANEL_FILL, 0.14, Color.TRANSPARENT, 4.0)
	var cover := Rect2(0, 0, size.x, COVER_H)
	draw_rect(cover.grow(-1.0), Color("0f0c0b"))
	if _art != null:
		# Hover lifts the art a touch (brighter); a veil dims a deck that cannot be chosen.
		var lit := 1.0 + 0.08 * _hover
		var tint := Color(lit, lit, lit) if not (dimmed and not selected) else Color(0.5, 0.48, 0.45)
		GiltDraw.tex_cover(self, _art, cover.grow(-1.0), tint, Vector2(0.5, 0.22))
	var c0 := Color(0.067, 0.055, 0.047, 0.0)
	var c1 := Color(0.067, 0.055, 0.047, 0.96)
	var y0 := cover.size.y * 0.28
	draw_polygon(PackedVector2Array([Vector2(1, y0), Vector2(size.x - 1, y0), Vector2(size.x - 1, cover.end.y), Vector2(1, cover.end.y)]),
		PackedColorArray([c0, c0, c1, c1]))
	if foot_h > 0.0:
		# The footer (DeckTile): a darker well under a gold hairline fading out to both sides.
		var fy := size.y - foot_h
		draw_rect(Rect2(1, fy, size.x - 2, foot_h - 1), Color(0.031, 0.025, 0.02, 0.45))
		var mid := Vector2(size.x / 2.0, fy + 0.5)
		var gl := Color(0.788, 0.631, 0.369, 0.32)
		GiltDraw.hline(self, mid, Vector2(1, fy + 0.5), gl, Color(gl, 0.0))
		GiltDraw.hline(self, mid, Vector2(size.x - 1, fy + 0.5), gl, Color(gl, 0.0))
	if missing > 0:
		_draw_incomplete()
	var edge := Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.7), _hover * (0.4 if dimmed and not selected else 1.0))
	var w := 1.0
	if selected:
		edge = Gilt.GOLD_HI
		w = 1.5
	if _pulse > 0.0:
		edge = edge.lerp(Gilt.GOLD_L, _pulse)
	GiltDraw.box(self, r, Color.TRANSPARENT, edge, 4.0, w)
	GiltDraw.ornaments(self, r, 7.0)


## The INCOMPLETE badge at the cover's top left: a dark pill with an ember line, the lock and the word.
func _draw_incomplete() -> void:
	var f := Gilt.label_font(2.5, 700)
	var fs := 11
	var tw := f.get_string_size("INCOMPLETE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(10, 10, 10 + 12 + 6 + tw + 10, 24)
	var ember := Color("f07a6a")
	GiltDraw.shadow(self, r, Color(0, 0, 0, 0.5), 8.0, 2.0, 12.0)
	GiltDraw.box(self, r, Color(0.07, 0.035, 0.03, 0.9), Color(ember, 0.75), 12.0)
	var ic := Gilt.icon("lock")
	if ic != null:
		draw_texture_rect(ic, Rect2(r.position.x + 10, r.position.y + 6, 12, 12), false, ember)
	var asc := f.get_ascent(fs)
	draw_string(f, Vector2(r.position.x + 28, r.position.y + (r.size.y + asc - f.get_descent(fs)) / 2.0), "INCOMPLETE",
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ember)


## The counts line of a tile: "12 main  3 extra" and, at the right, the record (crossed swords) or why
## the deck cannot be played (ember triangle). Drawn.
class Meta extends Control:
	var main := 0
	var extra := 0
	var record := ""
	var warn := ""

	func _init(cards: Array, st: Dictionary) -> void:
		name = "Meta"
		var c := DeckFacts.counts(cards)
		main = c["main"]
		extra = c["extra"]
		warn = DeckFacts.problem(cards)
		if not st.is_empty() and int(st.get("w", 0)) + int(st.get("l", 0)) > 0:
			record = "%d – %d" % [int(st["w"]), int(st["l"])]
		custom_minimum_size = Vector2(0, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GiltDraw.hline(self, Vector2(0, 0.5), Vector2(size.x, 0.5), Color(0.788, 0.631, 0.369, 0.25), Color(0.788, 0.631, 0.369, 0.0))
		var hf := Gilt.heading_font(2.0)
		var lf := Gilt.label_font(0.5)
		var y := 24.0
		var x := 0.0
		var main_col := Color("f07a6a") if warn == "Empty" else Gilt.GOLD_L
		GiltDraw.text(self, hf, Vector2(x, y), str(main), 16, main_col, 0.0)
		x += hf.get_string_size(str(main), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4.0
		draw_string(lf, Vector2(x, y), "main", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.DIM)
		x += lf.get_string_size("main", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		GiltDraw.text(self, hf, Vector2(x, y), str(extra), 16, Color("9fb0ff"), 0.0)
		x += hf.get_string_size(str(extra), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4.0
		draw_string(lf, Vector2(x, y), "extra", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.DIM)
		var right := warn if warn != "" else record
		if right == "":
			return
		var f := Gilt.label_font(1.0 if warn == "" else 0.5)
		var tw := f.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var rx := size.x - tw
		var col := Color("f07a6a") if warn != "" else Gilt.PARCH
		draw_string(f, Vector2(rx, y - 1.0), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		var ic := Gilt.icon("triangle-alert" if warn != "" else "swords")
		if ic != null:
			draw_texture_rect(ic, Rect2(rx - 19.0, y - 13.0, 13, 13), false, col if warn != "" else Gilt.GOLD)
