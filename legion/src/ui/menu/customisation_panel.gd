class_name CustomisationPanel
extends VBoxContainer
## Options > Customisation (customisation.png, Gilt redesign 5 Dec 2026): the player's cosmetic choices.
##   TABLE      every table as a 116 px thumbnail in a row of four, its name in Cinzel and a one-line
##              italic description. All tables are open (no unlock system).
##   CARD BACK  every back as a 78 x 110 thumbnail with its short name, spread across the row.
## The chosen tile has a 2 px pale-gold rim, a gold glow and (tables) the gold check badge; hover lifts
## a tile 2 px and warms its rim. Picking saves at once (Customisation) and plays "customise_select";
## the board uses the table from the next game, every face-down card the back from its next redraw.
## The panel's Preview Table button (MainMenu) shows the chosen table full screen.
## Presentation only: it reads and writes Customisation and nothing else.
##
##     leaf.body.add_child(CustomisationPanel.new())

## Emitted after the player picks a table (its id).
signal table_picked(id: String)
## Emitted after the player picks a card back (its id).
signal card_back_picked(id: String)

## Table thumbnails: height (the width shares the row), gap between tiles, tables per row.
const THUMB_H := 116.0
const TILE_GAP := 16
const PER_ROW := 4
## Card back thumbnail size. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (78 x 110 before).
const BACK_SIZE := Vector2(78, 117)

## The table tiles and card back tiles by id.
var tiles: Dictionary = {}
var back_tiles: Dictionary = {}


func _init() -> void:
	name = "CustomisationPanel"
	add_theme_constant_override("separation", 14)
	var ts := GiltSection.new("Table")
	ts.name = "TableSection"
	add_child(ts)
	var current := Customisation.table_id()
	var row: HBoxContainer = null
	var n := 0
	for t in Customisation.TABLES:
		if n % PER_ROW == 0:
			row = HBoxContainer.new()
			row.name = "TableRow%d" % (n / PER_ROW)
			row.add_theme_constant_override("separation", TILE_GAP)
			add_child(row)
		var id := String(t["id"])
		var tile := TableTile.new(t, id == current)
		tile.name = "Tile_" + id
		tile.pressed.connect(func(): pick_table(id))
		row.add_child(tile)
		tiles[id] = tile
		n += 1
	while n % PER_ROW != 0:   # keep the last row's tiles the same width
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(fill)
		n += 1
	var g := Control.new()
	g.custom_minimum_size = Vector2(4, 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)
	var bs := GiltSection.new("Card back")
	bs.name = "CardBackSection"
	add_child(bs)
	var backs := HBoxContainer.new()
	backs.name = "CardBackPicker"
	backs.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(backs)
	var cur_back := Customisation.card_back_id()
	var first := true
	for b in Customisation.CARD_BACKS:
		if not first:   # justify-between: equal flexible gaps
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			backs.add_child(sp)
		first = false
		var id := String(b["id"])
		var tile := BackTile.new(b, id == cur_back)
		tile.name = "Back_" + id
		tile.pressed.connect(func(): pick_card_back(id))
		backs.add_child(tile)
		back_tiles[id] = tile


## Chooses table `id` (saved at once), marks its tile and emits `table_picked`. A pick of the
## table already chosen changes nothing.
func pick_table(id: String) -> void:
	if id == Customisation.table_id() or not Customisation.set_table(id):
		return
	for k in tiles:
		(tiles[k] as TableTile).chosen = k == id
	table_picked.emit(id)


## Chooses card back `id` (saved at once), marks its tile and emits `card_back_picked`. A pick of
## the back already in use changes nothing.
func pick_card_back(id: String) -> void:
	if id == Customisation.card_back_id() or not Customisation.set_card_back(id):
		return
	for k in back_tiles:
		(back_tiles[k] as BackTile).chosen = k == id
	card_back_picked.emit(id)


## Draws the gold check badge (24 px gradient disc, dark edge, dark check) centred at `c`.
static func draw_check_badge(ci: CanvasItem, c: Vector2, px: float = 24.0) -> void:
	var r := px / 2.0
	ci.draw_circle(c + Vector2(0, 1.5), r + 1.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	var n := 40
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := c + Vector2(cos(a), sin(a)) * r
		pts.append(p)
		var k := clampf((p.y - (c.y - r)) / (2.0 * r), 0.0, 1.0)
		cols.append(Gilt.GOLD_GRAD[0].lerp(Gilt.GOLD_GRAD[1], k / 0.55) if k < 0.55 else Gilt.GOLD_GRAD[1].lerp(Gilt.GOLD_GRAD[2], (k - 0.55) / 0.45))
	ci.draw_polygon(pts, cols)
	ci.draw_arc(c, r - 0.5, 0.0, TAU, 48, Color("2a1c0c"), 1.0, true)
	var ic := Gilt.icon("check")
	if ic != null:
		var s := px * 0.58
		ci.draw_texture_rect(ic, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color("2a1c0c"))


## Shared tile behaviour: an eased hover amount and the customise_select click.
class _Tile extends Button:
	const LIFT := 2.0
	## True for the choice in use.
	var chosen := false:
		set(v):
			chosen = v
			queue_redraw()
	## Hover amount 0..1 (eased).
	var hover := 0.0:
		set(v):
			hover = v
			queue_redraw()

	func _setup() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(Sfx.BUTTON_META, "customise_select")
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func(): _ease_hover(1.0))
		mouse_exited.connect(func(): _ease_hover(0.0))

	func _ease_hover(to: float) -> void:
		var tw := UIStyle.restart_tween(self, &"hover_tw")
		if UIStyle.reduce_motion or not is_inside_tree():
			hover = to
			tw.kill()
			return
		UIStyle.tween_token(tw, self, "hover", to, "hover" if to > hover else "hover_out")

	func _lift() -> float:
		return 0.0 if UIStyle.reduce_motion else LIFT * hover

	## The thumbnail frame: shadow, the chosen glow, then (after the art) the rim.
	func _under(r: Rect2, rad: float) -> void:
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 14.0 if not chosen else 0.0, 6.0, rad)
		if chosen:
			GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.4), 18.0, 0.0, rad)

	func _rim(r: Rect2, rad: float) -> void:
		if chosen:
			GiltDraw.box(self, r.grow(-1.0), Color.TRANSPARENT, Gilt.GOLD_L, rad, 2.0)
		else:
			GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.85), hover), rad)


## One table: the thumbnail (cover-cropped, 3 px corners), its name and its italic description.
class TableTile extends _Tile:
	const NAME_PX := 14
	const BLURB_PX := 13
	## The table entry (Customisation.TABLES).
	var entry: Dictionary
	var _thumb: Texture2D

	func _init(e: Dictionary, is_chosen: bool) -> void:
		entry = e
		_setup()
		_thumb = load(String(e.get("thumb", e["path"]))) as Texture2D
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := THUMB_H + 8.0 + Gilt.heading_font(1.5).get_height(NAME_PX) + 8.0 + Gilt.label_font(0.5).get_height(BLURB_PX)
		custom_minimum_size = Vector2(150, ceilf(h))
		chosen = is_chosen

	func thumb_rect() -> Rect2:
		return Rect2(Vector2(0, LIFT - _lift()), Vector2(size.x, THUMB_H))

	func _draw() -> void:
		var r := thumb_rect()
		_under(r, 3.0)
		GiltDraw.box(self, r, Color("0f0c0b"), Color.TRANSPARENT, 3.0)
		if _thumb != null:
			var m := 1.0 + 0.08 * hover
			GiltDraw.tex_cover(self, _thumb, r.grow(-1.0), Color(m, m, m))
		_rim(r, 3.0)
		if chosen:
			CustomisationPanel.draw_check_badge(self, Vector2(r.end.x - 20.0, r.position.y + 20.0))
		var hf := Gilt.heading_font(1.5)
		var y := LIFT + THUMB_H + 8.0 + hf.get_ascent(NAME_PX)
		var col := Gilt.GOLD_L if chosen else Gilt.IVORY.lerp(Gilt.GOLD_L, hover)
		draw_string(hf, Vector2(0, y), String(entry["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x, NAME_PX, col)
		var lf := Gilt.label_font(0.5)
		var by := y + hf.get_descent(NAME_PX) + 8.0 + lf.get_ascent(BLURB_PX)
		draw_string(lf, Vector2(0, by), String(entry.get("blurb", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x, BLURB_PX, Gilt.DIM)


## One card back: the back drawn into a 78 x 110 card (5 px corners) with its short name under it.
class BackTile extends _Tile:
	const NAME_PX := 13
	## The back entry (Customisation.CARD_BACKS).
	var entry: Dictionary

	func _init(e: Dictionary, is_chosen: bool) -> void:
		entry = e
		_setup()
		var h := LIFT + BACK_SIZE.y + 8.0 + Gilt.label_font(1.5).get_height(NAME_PX)
		custom_minimum_size = Vector2(BACK_SIZE.x, ceilf(h))
		chosen = is_chosen

	func back_rect() -> Rect2:
		return Rect2(Vector2(0, LIFT - _lift()), BACK_SIZE)

	func _draw() -> void:
		var r := back_rect()
		var id := String(entry["id"])
		_under(r, 5.0)
		var tex := CardBack.texture(id)
		if tex != null:
			GiltDraw.box(self, r, Color("0f0c0b"), Color.TRANSPARENT, 5.0)
			GiltDraw.tex_cover(self, tex, r.grow(-1.0))
		else:
			var b := StyleBoxFlat.new()
			b.bg_color = CardBack.body_color(id)
			b.set_corner_radius_all(5)
			b.anti_aliasing = true
			draw_style_box(b, r)
			CardBack.draw_art(self, r, r.size.x / 90.0, id)
		if not chosen and hover < 1.0:
			GiltDraw.box(self, r, Color(0, 0, 0, 0.12 * (1.0 - hover)), Color.TRANSPARENT, 5.0)
		_rim(r, 5.0)
		var lf := Gilt.label_font(1.5)
		var y := LIFT + BACK_SIZE.y + 8.0 + lf.get_ascent(NAME_PX)
		var col := Gilt.GOLD_L if chosen else Gilt.MUTED.lerp(Gilt.GOLD_L, hover)
		draw_string(lf, Vector2(-10, y), String(entry.get("short", entry["name"])), HORIZONTAL_ALIGNMENT_CENTER, size.x + 20.0, NAME_PX, col)
