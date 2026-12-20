class_name GameBoardView
extends RefCounted
## The play field: table art, both players' zones (units, Trap/Spell, Power), pile stacks,
## player plates and the opponent's face-down hand. Renders the match view into them and
## answers where things are on screen (FxPlayer host contract).

## Zone geometry at board scale 1 (UI redesign, owner 5 Dec 2026; owner feedback 7 Dec F2 / F12: every zone
## keeps the card's proportions): unit square side, gap between slots, Power slot width, Trap/Spell slot
## height. Positions come from FieldGeo; the board is drawn at `board_scale()` times these (O32).
const UNIT_SIZE := FieldGeo.UNIT
const SLOT_GAP := FieldGeo.GAP
const TRAP_H := FieldGeo.TRAP_H
## Height of the board block at scale 1 (opponent Trap row top to my Trap row bottom).
const BOARD_H := FieldGeo.BOARD_H
const PLATE_W := PlayerPlate.PLATE_W
## Most card backs the opponent's hand fan shows (a larger hand adds its count beside the fan).
const OPP_HAND_MAX := 10
## Slots per zone, in render order.
const ZONE_SLOTS := {"unit": 6, "backrow": 3, "power": 4}
## Action kinds that mark a card as able to act now (F02-11). Owner, 11 Dec 2026 ("mumen is letting me arcane summon but
## doesn't have the blue glow?"): a field unit's own Arcane Summon (tribute it for an Arcane) counts too.
const READY_KINDS := ["summon", "cast", "set", "power", "arcane", "spirit", "ability", "attack", "activate_set", "arcane_tribute"]
## Pile stacks beside the unit zones: [zone, title] (Draw, Extra, Spent, Exhaust).
const PILE_ZONES := [["draw", "Draw"], ["extra", "Extra"], ["spent", "Spent"], ["exhaust", "Exhaust"]]

## The host screen this component works on.
var gs: GameScreen
## Table background root.
var table: Control
## Decorative lines and glow between the two sides.
var deco: BoardDeco
## Table dust motes (#23) and, M13 (owner, 9 Nov), the round light over the middle of the field.
var dust: AmbientMotes
const DUST_COUNT := AmbientMotes.DUST_COUNT
## M13: radii (px) of the overhead glow round the centre of the field (between the two unit grids):
## a soft, nearly round pool a little wider than the zones and piles, so the lamp reads as hanging
## over the table's middle.
const GLOW_RADIUS := Vector2(500.0, 440.0)
## The opponent's plate's top edge (px): the design's top-left HP panel.
const OPP_PLATE_Y := FieldGeo.OPP_PLATE_Y
## Layer the cards of this view live on.
var layer: Control
## [top plate, bottom plate]
var plates: Array = []
## [side][zone] -> PileStack
var piles: Array = [{}, {}]
## "side:zone:slot" -> {zone_node, bg, holder, widget, hash, pidx, label, zone, rot, ring}
var slots: Dictionary = {}
## The opponent's hand (owner 7 Dec, F3): the tips of their face-down cards along the top of the field.
var opp_hand_box: OppHandFan
## The count shown beside the fan only when the hand holds more than OPP_HAND_MAX cards (inside the fan).
var opp_hand_count_label: Label
## Number of opponent hand cards currently shown (-1 until first render).
var opp_hand_n: int = -1
## uid -> true for my cards that can act now (F02-11).
var ready_uids: Dictionary = {}
## Card my current pick belongs to (kept lit while everything else dims), or -1.
var src_uid: int = -1
## J6 / J11 (owner feedback 2026-10-22): the local player's duel controls under their plate
## (Sacrifice Unit, Trap Prompts toggle).
var controls: DuelControls
## J6: the Trap prompts setting last sent for this seat and game ("" none), so it is sent once.
var _prompts_sent := ""
## A2: face-down hand of the bottom player on a spectator's screen (and its caption).
var own_backs_box: Control
var own_backs_label: Label
var _own_backs_key := ""
## D9: field zones ({p, zone, slot}) previewed as the valid targets of the effect button under the
## pointer; empty when no preview is showing.
var preview_refs: Array = []
## Uid of the card whose effect button is hovered (it is not darkened by the preview).
var preview_src: int = -1
## Top-left of the board block in the window (FieldGeo.board_origin) and the board's scale (FieldGeo.board_scale).
var _o: Vector2 = Vector2.ZERO
var _k: float = 1.0
## The field room of the last layout (FieldGeo.field_room; the opponent's hand tips run along its top).
var _room: Rect2 = Rect2()
## O33: the fade of the table art's edges where they end inside the window.
var table_edge: TableEdge
## Darkening over the table art (the design's vignette and the sidebar's rail shade); never shakes.
var shade: FieldShade
## Owner, 10 Dec 2026 b (#33): "the top half should be whatever option your opponent has picked, and the bottom half
## yours", split at the field's centre line: the table ids drawn [top (the opponent's), bottom (mine)] ("" before the
## first render) and each side's card back [top, bottom] (on its piles, set cards, hand and ghosts).
var table_ids: Array = ["", ""]
var side_backs: Array = ["", ""]
## The art's shader (assets/shaders/canvas_board_table_split.gdshader): both halves, their veils and the seam.
var split_mat: ShaderMaterial
## Half-height (px at board scale 1) of the soft crossfade between the two tables, centred on the centre line.
const SEAM_SOFT := 64.0
## How much the very seam darkens (a soft shadow along the join, fading out over the crossfade).
const SEAM_DIP := 0.28
const SPLIT_SHADER := "res://assets/shaders/canvas_board_table_split.gdshader"
## The window size of the last layout (the art is re-placed when a table changes).
var _win := Vector2.ZERO


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the table background (the sidebar column shows the gradient, the field the art).
func build_table() -> void:
	# Brown candle-lit gradient behind everything (the sidebar column shows it) ...
	var base := ColorRect.new()
	base.color = UIStyle.TABLE_WOOD
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/table.gdshader")
	base.material = mat
	gs.add_child(base)
	# ... and the table art (L28: the player's chosen table, Options), covering the whole window (free_room; owner,
	# 8 Dec 2026: behind the right-hand panels too); the window clips it.
	table = UIStyle.table_background()
	table.set_anchors_preset(Control.PRESET_TOP_LEFT)
	table.clip_contents = true
	gs.add_child(table)
	var art := _table_art()
	if art != null:
		art.set_anchors_preset(Control.PRESET_TOP_LEFT)
		art.stretch_mode = TextureRect.STRETCH_SCALE
		# #33: one shader draws both halves with their own veils, so the full-screen veil rects of
		# UIStyle.table_background stand down (same pixels for one table, one layer instead of three).
		split_mat = ShaderMaterial.new()
		split_mat.shader = load(SPLIT_SHADER)
		art.material = split_mat
		for ch in table.get_children():
			if ch is ColorRect:
				(ch as ColorRect).visible = false
		var mine := Customisation.table_id()
		set_tables(mine, mine)
	table_edge = TableEdge.new()
	table.add_child(table_edge)
	table.move_child(table_edge, 1)
	# #23: the table is never perfectly still: a few warm dust motes drift (resting, faint, under
	# reduce motion). M13 (owner, 9 Nov): in a soft round glow centred on the field, as if the lamp
	# hung over the table (it was a cone from the top edge); placed in layout. Under the zones and
	# cards; click-through.
	dust = AmbientMotes.dust(DUST_COUNT)
	dust.glow_color = AmbientMotes.DUST_COLOR
	table.add_child(dust)
	shade = FieldShade.new()
	gs.add_child(shade)


## The table's art (the first child of UIStyle.table_background), or null.
func _table_art() -> TextureRect:
	if table == null or table.get_child_count() == 0:
		return null
	return table.get_child(0) as TextureRect


## #33: draws table `top_id` on the field's top half (the opponent's) and `bottom_id` on the bottom half (mine),
## each under its own veil, recede and loss of colour (Customisation.TABLES; an unknown id is the default table).
## The same id twice is the single table of before. Nothing happens when they are already drawn.
func set_tables(top_id: String, bottom_id: String) -> void:
	var tb := Customisation.table(bottom_id)
	var tt := Customisation.table(top_id)
	var want := [String(tt["id"]), String(tb["id"])]
	if want == table_ids:
		return
	table_ids = want
	var art := _table_art()
	if art == null or split_mat == null:
		return
	art.texture = UIStyle.background_texture(String(tb["path"]))
	table.name = "Table_" + String(tb["id"])
	var split: bool = want[0] != want[1]
	split_mat.set_shader_parameter("split", split)
	split_mat.set_shader_parameter("top_tex", UIStyle.background_texture(String(tt["path"])) if split else null)
	split_mat.set_shader_parameter("desat", Vector2(float(tt.get("desat", 0.0)), float(tb.get("desat", 0.0))))
	split_mat.set_shader_parameter("keep", Vector2(table_keep(tt), table_keep(tb)))
	split_mat.set_shader_parameter("dip", SEAM_DIP if split else 0.0)
	if _win != Vector2.ZERO:
		_place_art()


## The brightness a table keeps in the match: under its veil and then its recede (both black, 0..1).
static func table_keep(t: Dictionary) -> float:
	return (1.0 - float(t.get("veil", 0.0))) * (1.0 - float(t.get("recede", 0.0)))


## The seam in the art's UV space for an art rect `ar` and a centre line at window y `mid_y` with a crossfade
## `soft` px either side: Vector2(seam v, half-band v).
static func seam_uv(ar: Rect2, mid_y: float, soft: float) -> Vector2:
	if ar.size.y <= 0.0:
		return Vector2(0.5, 0.0)
	return Vector2((mid_y - ar.position.y) / ar.size.y, soft / ar.size.y)


## The sub-rect (offset, scale in UV) of a `tex`-sized texture that covers an `art`-sized rect without stretching
## (centred), as a vec4 for the shader's top_uv: the opponent's art fills the same rect as mine.
static func cover_uv(tex: Vector2, art: Vector2) -> Vector4:
	var reg := CardBack.cover_region(tex, art)
	if tex.x <= 0.0 or tex.y <= 0.0:
		return Vector4(0.0, 0.0, 1.0, 1.0)
	return Vector4(reg.position.x / tex.x, reg.position.y / tex.y, reg.size.x / tex.x, reg.size.y / tex.y)


## Seat `p`'s table and card back, {"table", "back"} (#33): my own seat (not spectating) is this player's choice
## (Customisation); any other seat is the series view's "cosmetics" (an online player's choice, a bot deck's, the
## tutorial opponent's), else this player's choice (an old save).
func cosmetics_of(p: int) -> Dictionary:
	if p == gs.me() and not gs.is_spectator():
		return Customisation.local_cosmetics()
	var cosmetics = gs.view.get("cosmetics", null)
	if cosmetics is Array and p >= 0 and p < (cosmetics as Array).size():
		var c := Customisation.valid_cosmetics(cosmetics[p])
		if not c.is_empty():
			return c
	return Customisation.local_cosmetics()


## The card back player `p`'s face-down cards show (#33).
func back_of(p: int) -> String:
	return String(cosmetics_of(p)["back"])


## Draws the current seats' tables and backs (#33): the opponent's on the top half, mine on the bottom.
func apply_cosmetics() -> void:
	var p := gs.me()
	var top := cosmetics_of(1 - p)
	var bottom := cosmetics_of(p)
	set_tables(String(top["table"]), String(bottom["table"]))
	var backs := [String(top["back"]), String(bottom["back"])]
	if backs == side_backs:
		return
	side_backs = backs
	for side in 2:
		for zt in PILE_ZONES:
			var ps: PileStack = piles[side].get(zt[0])
			if ps != null:
				ps.back_id = backs[side]
	if opp_hand_box != null:
		opp_hand_box.back_id = backs[0]
	_own_backs_key = ""   # the spectator's view of the bottom player's hand redraws in the new back


## The room the table art fills in a `w` x `h` window: the whole window (owner, 8 Dec 2026: "fill the whole screen
## including behind the right panes"; D15 of 7 Dec stopped it at the right-hand panels' edge).
static func free_room(w: float, h: float) -> Rect2:
	return Rect2(0.0, 0.0, maxf(1.0, w), maxf(1.0, h))


## D15: the rect (screen px) the table art covers: its own aspect, scaled to cover `room` (free_room), its right
## edge on the room's right edge (the panels' edge, so none of the art is lost under them; any spare width runs
## off the window's left) and centred on the room's height. Not centred on the field (it was, O33).
static func art_rect(room: Rect2, tex_size: Vector2) -> Rect2:
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return room
	var k := maxf(room.size.x / tex_size.x, room.size.y / tex_size.y)
	var sz := tex_size * k
	return Rect2(Vector2(room.end.x - sz.x, room.get_center().y - sz.y / 2.0), sz)


## Builds the decoration, every zone slot, the plates, piles and the opponent hand.
func build() -> void:
	deco = BoardDeco.new()
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gs.add_child(deco)
	layer = gs.passive_layer()
	for side in 2:
		for zone in ZONE_SLOTS:
			for slot in ZONE_SLOTS[zone]:
				_make_slot(side, zone, slot)
	for side in 2:
		var pl := PlayerPlate.new()
		layer.add_child(pl)
		pl.effects.opened.connect(func(uid: int, id: int): gs.details.show_effect_card(uid, id))   # owner, 10 Dec 2026
		var s := side
		plates.append(pl)
		for zt in PILE_ZONES:
			var ps := PileStack.new()
			ps.zone = zt[0]
			ps.title = zt[1]
			ps.pressed.connect(func(z): if s == 1: gs.selection.open_pile(z))   # L21: one selection at a time
			layer.add_child(ps)
			piles[side][zt[0]] = ps
	controls = DuelControls.new()
	controls.visible = false
	controls.sacrifice_pressed.connect(_on_sacrifice_pressed)
	controls.prompts_toggled.connect(_on_prompts_toggled)
	layer.add_child(controls)
	opp_hand_box = OppHandFan.new()
	opp_hand_box.name = "OppHand"
	layer.add_child(opp_hand_box)
	opp_hand_count_label = opp_hand_box.count_label


## A board zone: `zone_node` covers the zone rect (square unit slot, landscape Trap/Spell
## zone, portrait Power zone) and holds `bg`, the drawn empty zone. The card itself lives in
## `holder`, a box sized to the displayed 2:3 card (rotated 3:2 for Defense units and set
## cards) and centred in the zone, so cards are never stretched to the zone shape (F02-03).
func _make_slot(side: int, zone: String, slot: int) -> void:
	var zone_node := Control.new()
	zone_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := ""
	match zone:
		"unit": label = "%s %d" % ["Front" if slot < 3 else "Back", slot % 3 + 1]
		"backrow": label = "Trap / Spell %d" % (slot + 1)
		"power": label = "Power %d" % (slot + 1)
	var bg := CardWidget.new()
	bg.auto_hover = false
	bg.setup(null, Zones.KIND[zone], label)
	bg.pressed.connect(gs.selection.on_widget_pressed)
	bg.double_pressed.connect(gs.selection.on_widget_double)   # b #25: an empty zone's double click is one click
	bg.right_pressed.connect(gs.selection.on_widget_right)
	zone_node.add_child(bg)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone_node.add_child(holder)
	var ring := ZoneRing.new()
	var w := CardWidget.new()
	w.auto_hover = false
	w.setup(null, Zones.KIND[zone], label)
	w.visible = false
	CardShadow.attach(w, 10.0, 4.0, Color(0, 0, 0, 0.7))
	w.pressed.connect(gs.selection.on_widget_pressed)
	w.double_pressed.connect(gs.selection.on_widget_double)   # b #25
	w.right_pressed.connect(gs.selection.on_widget_right)
	holder.add_child(w)
	zone_node.add_child(ring)   # above the card: a zone pick outlines the whole zone
	layer.add_child(zone_node)
	slots[key(side, zone, slot)] = {"zone_node": zone_node, "bg": bg, "holder": holder, "widget": w, "hash": -1, "pidx": -1,
		"label": label, "zone": zone, "rot": false, "ring": ring}


## Sizes and places a slot's card box for the card it shows (or the zone when empty). A unit stands centred
## in its zone (a Defense unit lies across it, turned). A card in a Trap / Spell zone is the landscape card
## fitted to the zone's height (owner 7 Dec, F12: the zone is exactly the card on its side, so it fills it):
## `holder.scale` fits it, so its global rect (FX, hover, arrows) is the card as drawn.
static func place_card(it: Dictionary) -> void:
	var zr: Control = it["zone_node"]
	var w: CardWidget = it["widget"]
	var holder: Control = it["holder"]
	var csz: Vector2 = w.size if w.visible else zr.size
	holder.size = csz
	if w.visible and String(it.get("zone", "")) == "backrow":
		var k := minf(zr.size.y, zr.size.x) / maxf(1.0, minf(csz.x, csz.y))
		holder.pivot_offset = Vector2.ZERO
		holder.scale = Vector2(k, k)
		holder.position = Vector2((zr.size.x - csz.x * k) / 2.0, FieldGeo.SET_TOP)
		return
	holder.scale = Vector2.ONE
	holder.pivot_offset = csz / 2.0
	holder.position = ((zr.size - csz) / 2.0).round()


## Slot key "side:zone:slot" (side 1 = my half, at the bottom).
static func key(side: int, zone: String, slot: int) -> String:
	return "%d:%s:%d" % [side, zone, slot]


## Board side a player is drawn on (1 = bottom, me).
func side_of(p: int) -> int:
	return 1 if p == gs.me() else 0


func _slot_rect(side: int, zone: String, slot: int) -> Rect2:
	var mine := side == 1
	var r: Rect2
	match zone:
		"unit": r = FieldGeo.unit_rect(mine, slot)
		"backrow": r = FieldGeo.trap_rect(mine, slot)
		_: r = FieldGeo.power_rect(mine, power_cell(side, slot))
	return to_screen(r)


## F03-07: displayed (column, row) of authoritative Power slot `slot` in the 2x2 Power block of
## board side `side` (1 = my half, 0 = the opponent's). My own block shows slot s at column
## s % 2, row s / 2. The opponent's block is that arrangement rotated 180 degrees (both axes
## mirrored), so the slot nearest an owner's front unit row stays nearest that row from either
## seat: slot 0 top-left -> bottom-right, 1 top-right -> bottom-left, 2 -> top-right, 3 -> top-left.
## Display only: slot ids and the cards in them never change.
static func power_cell(side: int, slot: int) -> Vector2i:
	var col := slot % 2
	var row := int(slot / 2.0)
	if side == 0:
		return Vector2i(1 - col, 1 - row)
	return Vector2i(col, row)


## Lays the field out on the window (w x h): the board block scaled to fill the field room between the left
## column and the sidebar (FieldGeo.board_scale / board_origin, owner 7 Dec F6 / O32), the plates on the left
## edge, the table art over the free room (D15) and the opponent's hand tips along the top (F3).
func layout(w: float, h: float) -> void:
	_k = FieldGeo.board_scale(w, h)
	_o = FieldGeo.board_origin(w, h)
	_room = FieldGeo.field_room(w, h)
	_win = Vector2(w, h)
	_place_art()
	shade.position = Vector2.ZERO
	shade.size = Vector2(w, h)
	shade.rail_x = w - (1600.0 - FieldGeo.RAIL_X)
	shade.focus = field_rect()
	shade.queue_redraw()
	for k in slots.keys():
		var parts: PackedStringArray = (k as String).split(":")
		var r := _slot_rect(int(parts[0]), parts[1], int(parts[2]))
		var it: Dictionary = slots[k]
		(it["zone_node"] as Control).position = r.position
		(it["zone_node"] as Control).size = r.size
		(it["bg"] as Control).size = r.size
		(it["ring"] as Control).size = r.size
		_fit_widget(it)
		place_card(it)
	for side in 2:
		for zt in PILE_ZONES:
			var ps: PileStack = piles[side][zt[0]]
			var pr := to_screen(FieldGeo.pile_rect(side == 1, zt[0]))
			ps.position = pr.position
			ps.size = pr.size
	# The plates hug the left edge: the opponent's at the top, mine with the duel controls at the bottom.
	var top := plates[0] as PlayerPlate
	top.position = Vector2(FieldGeo.PLATE_X, OPP_PLATE_Y)
	top.size = Vector2(PLATE_W, 0)
	var ph := (plates[1] as Control).get_combined_minimum_size().y
	var py := own_plate_y(h, ph)
	(plates[1] as Control).position = Vector2(FieldGeo.PLATE_X, py)
	(plates[1] as Control).size = Vector2(PLATE_W, 0)
	controls.position = Vector2(FieldGeo.PLATE_X, py + ph + DuelControls.TOP_GAP)
	dust.set_glow(field_center(), GLOW_RADIUS)
	place_opp_hand_box()
	deco.mid_y = field_center().y
	deco.x0 = _o.x + FieldGeo.CX[0] * _k
	deco.x1 = _o.x + (FieldGeo.CX[2] + UNIT_SIZE) * _k
	deco.top_edge = _o.y + FieldGeo.ROW["ot"] * _k
	deco.bottom_edge = _o.y + (FieldGeo.ROW["mt"] + TRAP_H) * _k
	deco.queue_redraw()


## Places the table art over the window (D15: art_rect of the free room) and the seam between the two tables on the
## field's centre line (#33). Called by layout and when a table changes.
func _place_art() -> void:
	var w := _win.x
	var h := _win.y
	table.position = Vector2.ZERO
	table.size = Vector2(w, h)
	var art := _table_art()
	if art == null:
		return
	var free := free_room(w, h)
	var ar := art_rect(free, art.texture.get_size() if art.texture != null else Vector2.ZERO)
	art.position = ar.position
	art.size = ar.size
	table_edge.art = ar
	table_edge.room = free
	table_edge.position = Vector2.ZERO
	table_edge.size = Vector2(w, h)
	table_edge.queue_redraw()
	if split_mat != null:
		var su := seam_uv(ar, field_center().y, SEAM_SOFT * _k)
		split_mat.set_shader_parameter("seam", su.x)
		split_mat.set_shader_parameter("soft", su.y)
		var top_tex = split_mat.get_shader_parameter("top_tex")
		if top_tex is Texture2D:
			split_mat.set_shader_parameter("top_uv", cover_uv((top_tex as Texture2D).get_size(), ar.size))


## A board-local rect (scale 1, FieldGeo) on screen: placed at the board's origin and scaled by its scale.
func to_screen(r: Rect2) -> Rect2:
	return Rect2(_o + r.position * _k, r.size * _k)


## The board's scale in the current window (FieldGeo.board_scale): every zone and field card is this many
## times its scale-1 size.
func board_scale() -> float:
	return _k


## The board block on screen (every zone, piles and Powers included).
func field_rect() -> Rect2:
	return to_screen(FieldGeo.board_rect())


## The field room on screen (between the left column and the sidebar, the full height).
func field_room() -> Rect2:
	return _room


## A field card widget at the board's scale (O32): CardWidget sizes itself to its kind's scale-1 size on
## setup; the board then grows it by `board_scale()` (the face scales with its widget).
func _fit_widget(it: Dictionary) -> void:
	var w: CardWidget = it["widget"]
	if w.view.is_empty():
		return
	var sz: Vector2 = CardWidget.SIZES[w.size_kind]
	if w.rotated:
		sz = Vector2(sz.y, sz.x)
	sz *= _k
	if w.custom_minimum_size.is_equal_approx(sz):
		return
	w.custom_minimum_size = sz
	w.size = sz
	w.pivot_offset = sz / 2.0


## Top (px) of my plate (height `ph`) in a window `h` tall: the design's plate block (field.png "Player
## Block") ends on the same bottom margin whatever the window, the duel controls under the plate.
func own_plate_y(h: float, ph: float) -> float:
	var block := ph + DuelControls.TOP_GAP + DuelControls.block_size().y
	return roundf(h - (1000.0 - FieldGeo.MY_BLOCK_Y) - maxf(0.0, block - (1000.0 - FieldGeo.MY_BLOCK_Y - 18.0)))


## The x of the field's centre line in the window (both hands fan about it).
func mid_x() -> float:
	return _o.x + FieldGeo.MID * _k


## Top-left of the board block in the window.
func origin() -> Vector2:
	return _o


## M13: the centre of the playing field (between the two players' unit grids), screen-local.
func field_center() -> Vector2:
	return _o + Vector2(FieldGeo.MID, (FieldGeo.ROW["of"] + UNIT_SIZE + FieldGeo.ROW["mf"]) / 2.0) * _k


## F3: the opponent's hand tips run along the top edge of the field room, fanned about the board's centre line.
func place_opp_hand_box() -> void:
	opp_hand_box.position = Vector2(_room.position.x, 0.0)
	opp_hand_box.size = Vector2(_room.size.x, FieldGeo.OPP_TIP)
	opp_hand_box.set_mid(mid_x() - _room.position.x)


## Shows the opponent's hand count on the fan (up to OPP_HAND_MAX backs; their count beside a larger hand).
func place_opp_hand() -> void:
	opp_hand_box.set_count(maxi(opp_hand_n, 0), not gs.mv.is_empty())
	opp_hand_box.tooltip_text = opp_hand_text(maxi(opp_hand_n, 0), String(gs.pv(1 - gs.me())["name"]), gs.is_spectator()) if not gs.mv.is_empty() else ""


## Text of the opponent hand chip.
static func opp_hand_text(n: int, name: String, spectator: bool) -> String:
	if spectator:
		return "%s hand · %d" % [GameCore.possessive(name), n]
	return "%d card%s" % [n, "" if n == 1 else "s"]


## Renders both halves of the board, the plates, piles, my hand and the opponent hand count.
func render() -> void:
	var mv := gs.mv
	var have := not mv.is_empty()
	var p := gs.me()
	var o := 1 - p
	gs.sacrifice.sync()   # L5: the mode ends once it can no longer apply
	apply_cosmetics()     # #33: before the slots, so face-down cards paint in their owner's back
	var targeting := gs.selection.board_targeting()
	src_uid = gs.targeting.source_uid() if targeting else -1
	ready_uids = _compute_ready()
	for side in 2:
		var pidx := p if side == 1 else o
		for zone in ZONE_SLOTS:
			for slot in ZONE_SLOTS[zone]:
				_set_slot(side, zone, slot, pidx, have, targeting)
		var pl: PlayerPlate = plates[side]
		pl.visible = have
		if have:
			var pv := gs.pv(pidx)
			var active: bool = mv["active"] == pidx and mv["winner"] == -1
			# N batch 16 Nov: no "next turn +1 AP" text; the plate's gem row shows the promised AP as
			# extra pending sockets (PlayerPlate.next_ap reads pv["ap_next"]).
			pl.begin_game("%s:%d" % [String(gs.view.get("save_id", "local")), int(gs.view.get("game_no", 0))])
			pl.update_from(pv, active, pidx == p and not gs.is_spectator(), "", "")
			pl.set_tag(seat_tag(pidx))
			_update_piles(side, pidx, pv)
	_render_controls(have)
	deco.glow_side = -1   # active player is shown by the plate's turn marker, not a table band
	deco.queue_redraw()
	gs.hand.render(targeting or gs.sacrifice.active)   # L5: the Hand dims in sacrifice mode
	var on: int = gs.pv(o)["counts"]["hand"] if have else -1
	if on != opp_hand_n:
		opp_hand_n = on
		place_opp_hand()
	_render_hidden_own_hand(have)


## The seat tag on player `pidx`'s plate (field.png "Bot"): "Bot" on the bot's, nothing on anyone else's.
## D10 (owner, 7 Dec 2026): no "You" on the player's own plate (its place on the field already says so).
## A bot already named "Bot" gets no tag (the plate would read "BOT ... Bot"; CLAUDE.md: no duplicated information).
func seat_tag(pidx: int) -> String:
	if String(gs.view.get("mode", "")) == "bot" and pidx != gs.me():
		return "" if String(gs.pv(pidx).get("name", "")).strip_edges().to_lower() == "bot" else "Bot"
	return ""


# ---------------------------------------------------------------- J6 / J11 duel controls

## Left edge (px, play-area x) the hand keeps clear of: the duel controls' right side plus a gap,
## or 0 while they are hidden.
func hand_left_min() -> float:
	if controls == null or not controls.visible:
		return 0.0
	return controls.position.x + DuelControls.block_size().x + HAND_CLEAR


## Gap (px) between the duel controls and the first hand card.
const HAND_CLEAR := 14.0


## True while this screen shows a seat's own game (not a spectator's, the tutorial's or a menu).
func _controls_shown(have: bool) -> bool:
	return have and not gs.is_spectator() and String(gs.view.get("stage", "")) == "game"


## The viewer's settings key for the Trap prompts choice (one per profile).
func prompts_pref_key() -> String:
	return DuelControls.PREF_KEY


## True in the tutorial: its scripted lessons keep the default prompts and send no setting.
func _tutorial() -> bool:
	return gs.view.has("tutorial") or String(gs.view.get("mode", "")) == "tutorial"


func _render_controls(have: bool) -> void:
	var shown := _controls_shown(have)
	var was := controls.visible
	controls.visible = shown
	if shown != was:
		gs.hand.layout([], true)          # the hand keeps clear of the controls
	if not shown:
		return
	# J11: enabled only while a sacrifice is legal (the tooltip says why not).
	var ok := false
	var tip := "Not your move."
	for a in gs.mv.get("actions", []):
		if String(a["t"]) == "sacrifice_pick":
			ok = bool(a["ok"]) and not gs.locked()
			tip = String(a["full"]) if ok else String(a["reason"])
	if gs.mv["winner"] != -1:
		tip = "The duel is over."
	if ok:
		tip = DuelControls.SACRIFICE_TIP
	controls.set_sacrifice(ok, tip, gs.sacrifice.active)   # L5: latched while sacrifice mode is on
	# J6: the toggle shows the viewer's saved choice; the seat's setting follows it.
	var tut := _tutorial()
	controls.prompts_btn.visible = not tut
	if tut:
		return
	var mode := DuelControls.load_prompts(prompts_pref_key())
	if mode != controls.prompts_mode():
		controls.set_prompts(mode)
	_sync_prompts(mode)


## J6: sends the seat's Trap prompts setting when the authority's (own-seat only) differs from the
## viewer's choice: at the start of every game, after a resume or reconnect, and on a toggle. Sent
## once per seat, game and value, so a refused command is not repeated every frame.
func _sync_prompts(want: String) -> void:
	var have := String(gs.pv(gs.me()).get("trap_prompts", ""))
	if have == want:
		return
	var cache_key := "%d|%s|%d|%s" % [gs.me(), String(gs.view.get("save_id", "")), int(gs.view.get("game_no", 0)), want]
	if cache_key == _prompts_sent:
		return
	_prompts_sent = cache_key
	# A seat setting, not a game action: straight to the seat (no toast, not counted as a move).
	if gs.client != null:
		gs.client.send({"t": "trap_prompts", "mode": want})


func _on_prompts_toggled(mode: String) -> void:
	DuelControls.store_prompts(prompts_pref_key(), mode)
	if not gs.mv.is_empty():
		_sync_prompts(mode)


## J11 / L5: the Sacrifice Unit button toggles sacrifice mode (GameSacrificeMode).
func _on_sacrifice_pressed() -> void:
	gs.sacrifice.toggle()


## A2: a spectator who may not see the bottom player's hand gets its card backs along the bottom
## (fanned like the hand), with "<name>'s hand · N cards", so the count is still readable.
func _render_hidden_own_hand(have: bool) -> void:
	var n := 0
	if have and gs.is_spectator() and not gs.pv(gs.me()).has("hand"):
		n = int(gs.pv(gs.me())["counts"]["hand"])
	if own_backs_box == null:
		own_backs_box = Control.new()
		own_backs_box.name = "SpectatorHandBacks"
		own_backs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(own_backs_box)
		own_backs_label = UIStyle.label("", 13, UIStyle.MUTED, false, true)
		own_backs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(own_backs_label)
	var cache_key := "%d:%s:%s" % [n, gs.pv(gs.me())["name"] if have else "", str(gs.size)]
	if cache_key == _own_backs_key:
		return
	_own_backs_key = cache_key
	for ch in own_backs_box.get_children():
		ch.queue_free()
	own_backs_label.visible = n > 0
	own_backs_box.visible = n > 0
	if n == 0:
		return
	var shown := mini(n, OPP_HAND_MAX)
	var bw: float = FieldGeo.HAND_REST.x
	var step := minf(FieldGeo.HAND_SPREAD, (520.0 - bw) / maxf(1.0, float(shown - 1)))
	var span := step * (shown - 1) + bw
	var x0 := mid_x() - span / 2.0
	var top := FieldGeo.hand_top(gs.size.y)
	for i in shown:
		var b := CardWidget.new().setup({"hidden": true, "zone": "hand"}, "mini")
		b.back_id = side_backs[1]   # #33: the bottom player's own back
		b.auto_hover = false
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := 0.0 if shown == 1 else (float(i) - float(shown - 1) / 2.0) / (float(shown - 1) / 2.0)
		b.position = Vector2(x0 + i * step, top + t * t * 6.0)
		b.pivot_offset = Vector2(bw / 2.0, 0.0)
		b.rotation = deg_to_rad(t * 2.0) if not UIStyle.reduce_motion else 0.0
		own_backs_box.add_child(b)
	own_backs_label.text = "%s hand · %d card%s" % [GameCore.possessive(String(gs.pv(gs.me())["name"])), n, "" if n == 1 else "s"]
	own_backs_label.size = Vector2(400, 20)
	own_backs_label.position = Vector2(mid_x() - 200.0, FieldGeo.hand_top(gs.size.y) - 24.0)


## Pile stacks: counts for both players; only your own piles open for inspection. Your Extra
## pile carries the "can act" ring while an Arcane/Spirit summon is available from it, or a
## Fusion method can be activated now with a summonable Fusion unit (F03-08, `extra_avail`).
func _update_piles(side: int, pidx: int, pv: Dictionary) -> void:
	# A spectator opens the bottom player's piles only when that player lets them see their cards.
	var mine := pidx == gs.me() and (not gs.is_spectator() or pv.has("spent"))
	var extra_ready := false
	if mine:
		for c in pv.get("extra", []):
			if ready_uids.has(int(c.get("uid", -1))):
				extra_ready = true
		if not gs.locked() and not gs.sacrifice.active and bool(gs.mv.get("extra_avail", {}).get("any", false)):
			extra_ready = true
	for zt in PILE_ZONES:
		var ps: PileStack = piles[side][zt[0]]
		ps.visible = not gs.mv.is_empty()
		ps.set_pile(int(pv["counts"][zt[0]]), mine, mine and zt[0] == "extra" and extra_ready)
		ps.set_selected(mine and gs.piles.zone == zt[0])


## F02-11: cards of yours that can act right now (play/summon/set from Hand, manual
## Unit/Power/set-Spell effects, attacks). Stance changes and sacrifices are always
## available in Main 1 and would light up every unit, so they do not count.
func _compute_ready() -> Dictionary:
	var out := {}
	var mv := gs.mv
	if gs.locked() or mv["active"] != gs.me() or gs.sacrifice.active:   # L5: only the sacrificable units glow
		return out
	for a in mv.get("actions", []):
		if a["ok"] and a.has("uid") and String(a["t"]) in READY_KINDS:
			out[int(a["uid"])] = true
	return out


func _set_slot(side: int, zone: String, slot: int, pidx: int, have: bool, targeting: bool) -> void:
	var it: Dictionary = slots[key(side, zone, slot)]
	var w: CardWidget = it["widget"]
	var cv = null
	if have:
		cv = gs.pv(pidx)[Zones.KEY[zone]][slot]
	# The same view drawn again (a selection, a hover) keeps its cards: only a new one is compared by content.
	var hsh: int = it["hash"] if cv != null and is_same(cv, it.get("cv")) else (hash(cv) if cv != null else 0)
	it["cv"] = cv
	var bg: CardWidget = it["bg"]
	w.back_id = side_backs[side]   # #33: a face-down card shows its owner's back (repaints only on a change)
	if it["hash"] != hsh or it["pidx"] != pidx:
		# Defense units and every Trap/Spell-zone card are the 2:3 card turned sideways.
		var rot: bool = cv != null and (zone == "backrow" or (zone == "unit" and cv.get("stance", "atk") == "def"))
		if cv != null:
			w.setup(cv, Zones.KIND[zone], it["label"], rot)
			_fit_widget(it)
		w.visible = cv != null
		it["hash"] = hsh
		it["pidx"] = pidx
		it["rot"] = rot
		place_card(it)
	bg.show_label = have and bool(gs.mv.get("first_turn", false))
	_mark_slot(it, cv, zone, slot, pidx, targeting)


## The marks of one slot showing card view `cv` (null: empty): the target, selection, dim and "can act" states, the zone
## ring, the order badge. Nothing of the card itself.
func _mark_slot(it: Dictionary, cv: Variant, zone: String, slot: int, pidx: int, targeting: bool) -> void:
	var sel := gs.selection
	var w: CardWidget = it["widget"]
	var bg: CardWidget = it["bg"]
	var opt := sel.option_for_ref(pidx, zone, slot)
	var vis: bool = cv != null and not cv.get("hidden", false)
	var uid: int = cv.get("uid", -2) if vis else -2
	var is_sel: bool = vis and uid == gs.selected_uid
	var chosen: bool = opt != -1 and opt in gs.multi
	var dim: bool = targeting and opt == -1 and not (vis and uid == src_uid)
	# D9: while an effect button is hovered, the invalid targets stay darkened and the valid ones get a
	# subtle border (the real targeting highlight only starts once the effect is chosen).
	var previewing: bool = not targeting and not preview_refs.is_empty()
	var pv_hit: bool = previewing and _in_preview(pidx, zone, slot)
	if previewing and not pv_hit and not (vis and uid == preview_src):
		dim = true
	var pd := gs.pending()
	var zone_pick: bool = opt != -1 and String(pd.get("kind", "")) == "slot"
	# The card whose summon / activation a Trap prompt responds to is outlined in red.
	var cause_ref: Dictionary = pd.get("cause", {}).get("card", {}) if pd.get("mine", false) else {}
	var is_cause: bool = not cause_ref.is_empty() and int(cause_ref["p"]) == pidx and String(cause_ref["zone"]) == zone and int(cause_ref["slot"]) == slot
	# L5: in sacrifice mode only my sacrificable units are ringed in ember; everything else dims.
	var sac_on: bool = gs.sacrifice.active
	var sac_ok: bool = sac_on and vis and pidx == gs.me() and zone == "unit" and gs.sacrifice.can_sacrifice(uid)
	if sac_on:
		dim = not sac_ok
		is_sel = vis and uid == gs.sacrifice.kb_uid
	var ring: ZoneRing = it["ring"]
	ring.col = GameSacrificeMode.EMBER if sac_ok else (GameTargeting.HOSTILE_COLOR if is_cause else UIStyle.TARGET)
	ring.set_on((zone_pick or is_cause or sac_ok) and cv != null)
	if ring.on:
		ring.queue_redraw()
	# P batch B5 (owner, 18 Nov): a zone shows the pointer only while a click on it answers my choice;
	# otherwise it is bare table (a click deselects, GameSelection.on_widget_pressed).
	bg.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if opt != -1 else Control.CURSOR_ARROW
	if cv == null:
		bg.set_marks(opt != -1, chosen, dim)
		return
	bg.set_marks(false, false, dim)
	w.set_preview_target(pv_hit)
	w.set_marks(opt != -1 and not zone_pick, is_sel and not chosen, dim)
	w.set_picked(chosen)   # owner, 11 Dec 2026: a multi-pick shows the blue glow, not the corners
	w.set_ready(vis and ready_uids.has(uid))
	w.order_no = sel.order_no(opt)
	w.request_face()   # perf: repaints the face only when it changed (the setters above do the rest)


## D9: shows (refs non-empty) or clears (empty) the target preview of the hovered effect button of card
## `src`. `refs` are the {p, zone, slot} zones the effect's first target choice offers (from the view).
func set_preview(refs: Array, src: int = -1) -> void:
	if refs.is_empty() and preview_refs.is_empty():
		return
	preview_refs = refs.duplicate()
	preview_src = src if not refs.is_empty() else -1
	_render_marks()


## Puts every slot's marks on again without touching the cards, the plates, the piles or the Hand.
func _render_marks() -> void:
	if gs.mv.is_empty():
		return
	var targeting := gs.selection.board_targeting()
	for side in 2:
		var pidx := gs.me() if side == 1 else 1 - gs.me()
		for zone in ZONE_SLOTS:
			for slot in ZONE_SLOTS[zone]:
				_mark_slot(slots[key(side, zone, slot)], gs.pv(pidx)[Zones.KEY[zone]][slot], zone, slot, pidx, targeting)


func _in_preview(pidx: int, zone: String, slot: int) -> bool:
	for r in preview_refs:
		if int(r["p"]) == pidx and String(r["zone"]) == zone and int(r["slot"]) == slot:
			return true
	return false


# ---------------------------------------------------------------- where things are

## Slot item of player p's zone slot, or {}.
func slot_item(p: int, zone: String, slot: int) -> Dictionary:
	return slots.get(key(side_of(p), zone, slot), {})


## Width of the unit block (3 unit zones and their gaps): the unit of normalised board space.
const BLOCK_W := 3.0 * UNIT_SIZE + 2.0 * SLOT_GAP
## Top-left of the normalised board space (board-local, scale 1): the left unit column, the opponent's Trap row.
const NORM_ORIGIN := Vector2(FieldGeo.CX[0], 0.0)


## A2: screen-local point `p` in normalised board space (see CursorTrack): (0, 0) is the top-left
## of the unit block, (1, 1) its bottom-right. The board is drawn at a fixed size, so the same
## normalised point is over the same zone in any window.
func local_to_norm(p: Vector2) -> Vector2:
	return (p - _o - NORM_ORIGIN * _k) / (Vector2(BLOCK_W, BOARD_H) * _k)


## The screen-local point of normalised board position `n` (inverse of local_to_norm).
func norm_to_local(n: Vector2) -> Vector2:
	return _o + (NORM_ORIGIN + n * Vector2(BLOCK_W, BOARD_H)) * _k


## Global rect of the card box in player p's zone slot (Rect2() when there is no such slot).
func slot_global_rect(p: int, zone: String, slot: int) -> Rect2:
	var it: Dictionary = slot_item(p, zone, slot)
	if it.is_empty():
		return Rect2()
	return (it["holder"] as Control).get_global_rect()


## Player p's plate.
func plate_of(p: int) -> PlayerPlate:
	return plates[side_of(p)]


## Global point cards fly to/from for a player's hand.
func hand_anchor(p: int) -> Vector2:
	if p == gs.me():
		return gs.get_global_transform() * Vector2(mid_x(), FieldGeo.hand_top(gs.size.y) + FieldGeo.HAND_REST.y / 2.0)
	return gs.get_global_transform() * Vector2(mid_x(), FieldGeo.OPP_TIP / 2.0)


## Centre of a player's unit block (direct-attack animations aim here).
func side_center(p: int) -> Vector2:
	var y: float = (FieldGeo.ROW["ob"] + FieldGeo.ROW["of"] + UNIT_SIZE) / 2.0 if side_of(p) == 0 else (FieldGeo.ROW["mf"] + FieldGeo.ROW["mb"] + UNIT_SIZE) / 2.0
	return gs.get_global_transform() * (_o + Vector2(FieldGeo.MID, y) * _k)


## Where cards fly to/from for a player's pile (draw animations).
func pile_anchor(p: int, zone: String) -> Vector2:
	var ps: PileStack = piles[side_of(p)].get(zone)
	return ps.top_center() if ps != null else hand_anchor(p)


## The table's dark ground (FieldShade.INK) wherever the art does not reach, and a fade of each art edge that
## ends inside the room the art fills (over EDGE px) so the art never shows a hard border there. D15: the art's
## right edge lies on the right-hand panels' edge, which hides it, so that edge is not faded (no dark band
## beside the panels). Click-through, redrawn on layout only.
class TableEdge extends Control:
	## Fade length (px) at each edge of the art that lies inside `room`.
	const EDGE := 120.0
	## The art's rect (screen px).
	var art: Rect2 = Rect2()
	## The room the art fills (screen px; GameBoardView.free_room). Empty: the whole control.
	var room: Rect2 = Rect2()

	func _init() -> void:
		name = "TableEdge"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if art.size.x <= 0.0:
			return
		var ink := Color(FieldShade.INK, 1.0)
		var clear := Color(FieldShade.INK, 0.0)
		var r := room if room.size.x > 0.0 else Rect2(Vector2.ZERO, size)
		# Bare ground outside the art.
		if art.position.x > 0.0:
			draw_rect(Rect2(0, 0, art.position.x, size.y), ink)
		if art.end.x < size.x:
			draw_rect(Rect2(art.end.x, 0, size.x - art.end.x, size.y), ink)
		if art.position.y > 0.0:
			draw_rect(Rect2(0, 0, size.x, art.position.y), ink)
		if art.end.y < size.y:
			draw_rect(Rect2(0, art.end.y, size.x, size.y - art.end.y), ink)
		# The fades inside the art, only along edges inside the room (half a px of rounding allowed).
		var e := minf(EDGE, art.size.x / 4.0)
		if art.position.x > r.position.x + 0.5:
			_band(Rect2(art.position.x, art.position.y, e, art.size.y), ink, clear, true)
		if art.end.x < r.end.x - 0.5:
			_band(Rect2(art.end.x - e, art.position.y, e, art.size.y), clear, ink, true)
		if art.position.y > r.position.y + 0.5:
			_band(Rect2(art.position.x, art.position.y, art.size.x, e), ink, clear, false)
		if art.end.y < r.end.y - 0.5:
			_band(Rect2(art.position.x, art.end.y - e, art.size.x, e), clear, ink, false)

	func _band(b: Rect2, from: Color, to: Color, horizontal: bool) -> void:
		var pts := PackedVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)])
		var cols := PackedColorArray([from, to, to, from]) if horizontal else PackedColorArray([from, from, to, to])
		draw_polygon(pts, cols)
