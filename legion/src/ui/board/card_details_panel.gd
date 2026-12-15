class_name CardDetailsPanel
extends VBoxContainer
## Structured card-details panel (F02-08 / F02-05). Replaces the old wall of labels in the
## game screen sidebar. Pure display: it renders a redacted card view (MatchView.card_view)
## and never touches game state.
##
## Sections, top to bottom (each only when it has content):
##   identity  - name, category badge, cost badge, (units) Race / Type chips
##   stats     - (units; no heading, the tiles are self-labelled) ATK / DEF tiles with printed-vs-current markers, stance + flag chips,
##               and the "Modifiers" list from stat_parts
##   rules     - one block per text_parts entry, coloured timing caption + body text
##   abilities - activated abilities not already stated in the rules, in the same block style
##               ("Once per turn" / "Activate" caption with the cost, effect below)
##   statuses  - runes and statuses with buff/debuff markers and explanations (nothing when none)
##
## Hierarchy never relies on colour alone: buff/debuff and stat changes carry a drawn
## triangle marker plus text. Text never drops below 13 px; long cards simply grow taller and
## the owning ScrollContainer scrolls. The compact card thumbnail was intentionally skipped to
## keep the rules text above the fold.
##
## Usage: put the panel (size_flags_horizontal = EXPAND_FILL) inside the sidebar ScrollContainer
## and call show_card(view, notes) / show_empty(hint) whenever the inspected card changes.

## Text sizes (px, before compact scaling): body text, captions / chips, notes and the card name.
const BODY := 15
const SMALL := 13
const NOTE := 14
const TITLE := 21
## Left accent-bar width (px) of rule / status blocks.
const BLOCK_BAR_W := 3

## Compact rendering (pile list rows): every text size scaled down, tighter spacing.
var compact: bool = false
## Text size multiplier (the large card inspector reads at a distance: > 1).
var text_scale: float = 1.0
## Deck-construction rendering (F19): ATK / DEF tiles show one prominent printed value with no
## Base / Current split (they cannot differ outside a match). Off everywhere in a match.
var construction: bool = false
## H24 (owner, 21 Oct: "atk/def section should be smaller, text is fine"): construction stat tiles
## drawn slim, the same 17 / 36 px caption and value in a short tile (SLIM_PAD_X / SLIM_PAD_Y
## padding, the value's empty ascent and descent trimmed). The deck builder sets it; off elsewhere.
var slim_stats: bool = false
const SLIM_PAD_X := 12
const SLIM_PAD_Y := 4
## Override of the rule / status blocks' padding (px; -1 = the D5 default). The deck builder
## tightens it when a long card would not otherwise fit its pane.
var block_pad: int = -1
## 2026-12-03 (owner: shadows make content stand out instead of the panel sheen): the stat tiles and the
## rule / status blocks get the soft DEPTH_RAISED drop shadow. The deck builder and the card list set it.
var raised: bool = false
## Section ids in the order they were built by the last show_* call (used by tests).
var sections: Array[String] = []
## L23 follow-up: [name, control] of each named section shown (rule blocks by their timing caption,
## headed sections such as Statuses), so a scroll cue can say which ones lie below the fold.
var _marks: Array = []
## #43: open with a wide crop of the card's art (the match sidebar). Off in the other panels.
var art_crop: bool = false
## Height (px) of that crop (the owner sets `art_crop_h` to fit its panel).
const ART_CROP_H := 150.0
var art_crop_h: float = ART_CROP_H
## Gilt field look (owner 5 Dec 2026; field.png "Card Details", fieldlib `sideDetails`): the art strip
## (112 px, thin gold line), the name in Cinzel 18, Gilt pill tags (category, cost, Race, Type), the ATK /
## DEF boxes with their "Base" line, the rules as titled Gilt sections, statuses under a Gilt section
## header. The match sidebar turns it on; the other panels keep the older look until their screens move.
var gilt: bool = false


## #43: a wide crop of the card art across the panel: rounded, framed in gold, with a soft vignette into
## the leather at the bottom. The crop keeps the art's upper middle; a unit's is taken from the very top
## (`top_aligned`, owner 11 Dec 2026: "align units with the top of the frame to see their head").
class ArtCrop extends Control:
	## Where a unit's band is centred, as a share of the art's height from the top.
	const UNIT_FOCUS := 0.3
	var tex: Texture2D
	## True for a unit: the band starts at the art's top edge (its head), not its upper middle.
	var top_aligned := false

	func _init(t: Texture2D, h: float) -> void:
		tex = t
		custom_minimum_size = Vector2(0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## The texture region shown in a `sz` box: the full width of the art, a band of the box's aspect taken
	## from the upper middle (Spells, Traps, Powers), or from the top edge when `top` (Units).
	static func region(tex_size: Vector2, sz: Vector2, top: bool = false) -> Rect2:
		var w := tex_size.x
		var h := minf(tex_size.y, w * sz.y / maxf(sz.x, 1.0))
		# Owner, 11 Dec 2026 (second look): a unit's band is centred about UNIT_FOCUS of the way down the art (its head
		# and shoulders), not pinned to the top edge.
		var y := clampf(tex_size.y * UNIT_FOCUS - h * 0.5, 0.0, tex_size.y - h) if top \
			else clampf(tex_size.y * 0.3 - h * 0.35, 0.0, tex_size.y - h)
		return Rect2(0, y, w, h)

	func _draw() -> void:
		if tex == null or size.x < 8.0:
			return
		var r := Rect2(Vector2.ZERO, size)
		var rg := region(tex.get_size(), size, top_aligned)
		var pts := UiSurface.round_rect_points(r, 6.0)
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append((rg.position + Vector2(p.x / size.x * rg.size.x, p.y / size.y * rg.size.y)) / tex.get_size())
		draw_colored_polygon(pts, Color.WHITE, uvs, tex)
		# Vignette: the lower third fades into the panel's leather, a light shade along the sides.
		var clear := Color(UIStyle.PANEL, 0.0)
		var dark := Color(UIStyle.PANEL, 0.92)
		var y0 := size.y * 0.55
		draw_polygon(PackedVector2Array([Vector2(1, y0), Vector2(size.x - 1, y0), Vector2(size.x - 1, size.y - 1), Vector2(1, size.y - 1)]),
			PackedColorArray([clear, clear, dark, dark]))
		var side := Color(0, 0, 0, 0.3)
		var sw := minf(28.0, size.x * 0.12)
		draw_polygon(PackedVector2Array([Vector2(1, 1), Vector2(sw, 1), Vector2(sw, size.y - 1), Vector2(1, size.y - 1)]), PackedColorArray([side, clear, clear, side]))
		draw_polygon(PackedVector2Array([Vector2(size.x - sw, 1), Vector2(size.x - 1, 1), Vector2(size.x - 1, size.y - 1), Vector2(size.x - sw, size.y - 1)]), PackedColorArray([clear, side, side, clear]))
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_border_width_all(1)
		ring.set_corner_radius_all(6)
		ring.anti_aliasing = true
		ring.border_color = Color(UIStyle.GOLD, 0.55)
		draw_style_box(ring, r)
		draw_line(Vector2(8, 1.5), Vector2(size.x - 8, 1.5), Color(UIStyle.GOLD_HI, 0.25), 1.0, true)


## Shape marker drawn with primitives so it never depends on font glyph coverage.
class Mark extends Control:
	var shape: String = "up"
	var color: Color = Color.WHITE

	func _init(s: String = "up", c: Color = Color.WHITE, px: int = 12) -> void:
		shape = s
		color = c
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var ctr := Vector2(w, h) / 2.0
		match shape:
			"up":
				draw_colored_polygon(PackedVector2Array([Vector2(w / 2, 0), Vector2(w, h), Vector2(0, h)]), color)
			"down":
				draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w / 2, h)]), color)
			"circle":
				draw_circle(ctr, minf(w, h) / 2.0, color)
			"diamond":
				draw_colored_polygon(PackedVector2Array([Vector2(w / 2, 0), Vector2(w, h / 2), Vector2(w / 2, h), Vector2(0, h / 2)]), color)
			"square":
				draw_rect(Rect2(1, 1, w - 2, h - 2), color)
			"hex":
				var pts := PackedVector2Array()
				for i in 6:
					pts.append(ctr + Vector2(cos(TAU * i / 6.0 + PI / 6.0), sin(TAU * i / 6.0 + PI / 6.0)) * (minf(w, h) / 2.0))
				draw_colored_polygon(pts, color)
			"dot":
				draw_circle(ctr, minf(w, h) / 4.0, color)


func _init() -> void:
	add_theme_constant_override("separation", 5)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ---------------------------------------------------------------- public API

## Shows the empty-state hint (nothing inspected).
func show_empty(hint: String) -> void:
	_reset()
	sections.append("empty")
	add_child(_lbl(hint, NOTE, UIStyle.MUTED))


## Renders a card view. `c` = redacted card view ({} -> generic empty hint); `notes` = reasons
## actions are unavailable, e.g. "Cannot attack: ..." (accepted for callers, not displayed).
func show_card(c: Dictionary, _notes: Array = []) -> void:
	if c.is_empty():
		show_empty("Click a card to read it here.")
		return
	_reset()
	if gilt:
		_show_gilt(c)
		return
	if art_crop and not c.get("hidden", false):
		var tex := CardArt.texture_for(c)
		if tex != null:
			sections.append("art")
			var crop := ArtCrop.new(tex, art_crop_h)
			crop.top_aligned = is_unit_view(c)
			add_child(crop)
	_build_identity(c)
	if is_unit_view(c):
		_build_stats(c)
	else:
		_build_modifiers(c)
	_build_rules(c)
	if not c.get("abilities", []).is_empty():
		_build_abilities(c)
	_build_statuses(c)


## L23 follow-up: names of the shown sections (timing captions such as "Transform", "On Field", and
## headed sections such as "Statuses") whose caption does not show above `fold_y` (px from this
## panel's top, e.g. the scroll offset plus the visible height), in display order.
func sections_below(fold_y: float) -> PackedStringArray:
	var out := PackedStringArray()
	var tops: Array = []
	for mk in _marks:
		var c: Control = mk[1]
		if is_instance_valid(c) and c.get_parent() == self and c.visible:
			tops.append([String(mk[0]), c.position.y])
	for i in tops.size():
		var top: float = tops[i][1]
		var end: float = tops[i + 1][1] if i + 1 < tops.size() else size.y
		if top + minf(MARK_READ_H, end - top) > fold_y and not out.has(String(tops[i][0])):
			out.append(String(tops[i][0]))
	return out


## How much of a section (px) must show above the fold to count as read: its caption and a first
## line (a "Statuses" heading alone does not show the statuses).
const MARK_READ_H := 40.0


## L23 follow-up (the match sidebar): the art crop yields to the text. Sizes the crop so the whole
## card fits `room` px when it can, between `floor_h` and `art_crop_h` (never larger than the crop
## it was built with). No rebuild: the text's height does not depend on the crop's. Returns true
## when the crop changed.
func fit_art_crop(room: float, floor_h: float) -> bool:
	var crop: ArtCrop = null
	for ch in get_children():
		if ch is ArtCrop:
			crop = ch
			break
	if crop == null:
		return false
	var cur := crop.custom_minimum_size.y
	var rest := get_combined_minimum_size().y - cur
	var h := clampf(floorf(room - rest), minf(floor_h, art_crop_h), art_crop_h)
	if absf(h - cur) < 1.0:
		return false
	crop.custom_minimum_size.y = h
	return true


# ---------------------------------------------------------------- Gilt look

## The Gilt art strip: the card's art cover-fitted (a unit's top, else its upper middle) in a rounded box with a thin gold line.
class GiltArt extends ArtCrop:
	## P2 (owner, 10 Dec 2026): the card's finish (CardCosmetics) on the strip, animated like on the card; null: none.
	var finish_mat: ShaderMaterial = null

	func _draw() -> void:
		if tex == null or size.x < 8.0:
			return
		var r := Rect2(Vector2.ZERO, size)
		var rg := ArtCrop.region(tex.get_size(), size, top_aligned)
		if finish_mat != null:
			finish_mat.set_shader_parameter("art_off", rg.position / tex.get_size())
			finish_mat.set_shader_parameter("art_vis", rg.size / tex.get_size())
			finish_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
		var pts := UiSurface.round_rect_points(r, 3.0)
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append((rg.position + Vector2(p.x / size.x * rg.size.x, p.y / size.y * rg.size.y)) / tex.get_size())
		draw_colored_polygon(pts, Color.WHITE, uvs, tex)
		GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE, 3.0)


func _show_gilt(c: Dictionary) -> void:
	add_theme_constant_override("separation", 12)
	if art_crop and not c.get("hidden", false):
		var tex := CardArt.texture_for(c)
		if tex != null:
			sections.append("art")
			var strip := GiltArt.new(tex, minf(art_crop_h, GILT_ART_H))
			strip.top_aligned = is_unit_view(c)
			var fp := CardCosmetics.finish_params(c, 300.0)
			if not fp.is_empty():
				strip.finish_mat = CardCosmetics.new_material(CardCosmetics.FINISH_SHADER, fp, true)
				strip.material = strip.finish_mat
			add_child(strip)
	sections.append("identity")
	var nm := _gilt_name(String(c.get("name", "?")))
	add_child(nm)
	var cost := cost_box_info(c)
	add_child(gilt_tags(c, cost.is_empty()))
	if is_unit_view(c):
		_gilt_stats(c)
	elif not cost.is_empty():
		_gilt_cost_row(c)
	_gilt_rules(c)
	if not c.get("abilities", []).is_empty():
		_gilt_abilities(c)
	_gilt_statuses(c)


## Height of the Gilt art strip (field.png "Detail Art": 112).
const GILT_ART_H := 112.0


## The card name in Cinzel 18 with the soft shadow, shrinking to 15 before it wraps.
func _gilt_name(text: String) -> Label:
	var l := Gilt.heading(text, 18, Gilt.IVORY, 1.0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 40.0
	# Owner, 9 Dec 2026, batch 4: a long name ("Boom, Councillor of The Order") must never ask for more than the
	# pane's width, or the whole column (art, tags, stat boxes) overflows the panel. It starts wrapping and clips
	# when unwrapped, so its minimum width stays small; the fit below then picks the size and the wrap.
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	l.set_meta(&"full_name", text)
	l.resized.connect(func() -> void:
		if not is_instance_valid(l) or l.size.x < 41.0:
			return
		var f := l.get_theme_font("font")
		var fs := 18
		while fs > 15 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x:
			fs -= 1
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x else TextServer.AUTOWRAP_OFF
		if l.get_theme_font_size("font_size") != fs:
			l.add_theme_font_size_override("font_size", fs))
	return l


## Owner D6 / D7 (7 Dec 2026): the pane's tags are bigger (13 px label, 24 px pill before) and its ATK / DEF
## boxes smaller (22 px value, 12 / 7 px padding before), with a Cost box beside them.
const GILT_TAG_PX := 15
const GILT_TAG_H := 28.0
const GILT_STAT_PX := 18
const GILT_STAT_PAD := Vector2i(8, 4)


## The Gilt identity tags of card view `c`: category (its category icon), cost when `with_cost` (gem icon; a changed cost reads in
## red / green with its base; off where the Cost box shows the cost), and for a unit its Race (race icon) and
## Type (type icon, type colour).
func gilt_tags(c: Dictionary, with_cost: bool = true) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 5)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cat := String(c.get("category", "unit")) if c.get("category") != null else "unit"
	# Owner, 10 Dec 2026: the category tag carries the category's own icon, as in the Card Details modal (CardInfo._tags).
	var cat_tag := _gilt_tag(GiltCardFace.category_word(c).capitalize(), "", Gilt.category_color(cat), CardIcons.category(cat))
	cat_tag.name = "CategoryTag"
	f.add_child(cat_tag)
	var kind := String(c.get("cost_kind", "ap"))
	if kind != "fusion" and with_cost:
		var cost = c.get("cost")
		var printed = c.get("printed_cost")
		var txt := ("%s AP" % str(cost)) if kind == "ap" else String(c.get("cost_text", ""))
		var col := Gilt.PARCH
		if cost != null and printed != null and cost != printed and (kind == "ap" or int(c.get("uid", -1)) >= 0):
			txt += " (base %s)" % str(printed)
			col = Color("f08a7a") if cost > printed else Color("8fe0a0")
		var t := _gilt_tag(txt, "gem", Gilt.GOLD)
		t.label_color = col
		f.add_child(t)
	if is_unit_view(c):
		var race := String(c.get("race", ""))
		if race != "":
			f.add_child(_gilt_tag(race, "", Gilt.GOLD, Gilt.race_icon(race)))
		var ty = c.get("type", "")
		var ty_s: String = String(ty) if ty != null else ""
		if ty_s != "":
			f.add_child(_gilt_tag(ty_s, "", Gilt.type_color(ty_s), Gilt.type_icon(ty_s)))
	return f


## A Gilt pill tag whose text is also a (hidden) Label, so all_text() reads it.
func _gilt_tag(text: String, icon: String, accent: Color, tex: Texture2D = null) -> GiltTag:
	var t := GiltTag.new(text, icon, accent, tex)
	t.set_size_px(GILT_TAG_PX, GILT_TAG_H)
	var ghost := Label.new()
	ghost.text = text
	ghost.visible = false
	t.add_child(ghost)
	return t


func _gilt_stats(c: Dictionary) -> void:
	sections.append("stats")
	var row := HBoxContainer.new()
	row.name = "Stats"
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	row.add_child(_gilt_stat("ATK", c.get("atk"), c.get("printed_atk"), c.get("base_atk")))
	row.add_child(_gilt_stat("DEF", c.get("def"), c.get("printed_def"), c.get("base_def")))
	var cost := cost_box_info(c)
	if not cost.is_empty() and cost["caption"] == MATERIAL_CAPTION:
		# Owner, 10 Dec 2026 (b): MATERIAL does not fit a third of the narrow pane beside its gem (the three boxes
		# came out uneven), so an Extra Deck unit's box takes its own row under ATK and DEF, as wide as the pane.
		var mrow := HBoxContainer.new()
		mrow.name = "MaterialRow"
		add_child(mrow)
		mrow.add_child(_gilt_cost(cost))
	elif not cost.is_empty():
		row.add_child(_gilt_cost(cost))
	if c.get("zone", "") == "unit":
		var cu = c.get("controlled_until", -1)
		if cu != null and int(cu) != -1:
			var t := _gilt_tag("Controlled until end of turn %d" % int(cu), "triangle-alert", Gilt.BAD)
			t.label_color = Color("f08a7a")
			add_child(t)
	_gilt_modifiers(c)


## The Gilt list of card view `c`'s changes under its stat / Cost boxes (ChangeSources.entries: ATK / DEF, then cost,
## the same effect's applications merged as "Krakeshin ×2 +12/+0"), a diamond and a muted line each, hovering a line
## shows its source's effect text (owner, 14 Dec 2026, #25); nothing when nothing changed it (F03-22).
func _gilt_modifiers(c: Dictionary) -> void:
	var ents := ChangeSources.entries(c)
	if ents.is_empty():
		return
	var box := VBoxContainer.new()
	box.name = "Modifiers"
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	for e in ents:
		box.add_child(ChangeSources.Row.new(e, 13, Gilt.MUTED))


## The Cost box of card view `c` (owner D6 / D7, 7 Dec 2026), or {} when the card has none (Fusion: its gem
## carries no number and the category says Fusion). {"kind": the gem kind ("ap", "arcane", "spirit"),
## "value": the cost as the gem shows it (null: varies), "base": the printed cost, "changed": true when the
## live cost differs from it, "color": the kind's colour (UIStyle.COST_COLORS), "glyph": the kind's gem,
## "ink": the number's colour inside the gem, as on the card (GiltCardFace.cost_ink), "caption": the box's caption}.
## A 0 AP card shows 0. Owner, 10 Dec 2026 (b): an Extra Deck unit's box is captioned MATERIAL, not COST (an
## Arcane's number is the Runes its Tribute needs, a Spirit's the cost total of the Units it Exhausts); a Fusion
## still has no box (its materials are the Tribute Materials section, word for word).
static func cost_box_info(c: Dictionary) -> Dictionary:
	var gk := GiltCardFace.gem_kind(c)
	if gk == "fusion" or c.is_empty():
		return {}
	var kind := String(c.get("cost_kind", "ap"))
	var cur = c.get("cost")
	var printed = c.get("printed_cost", cur)
	var live := int(c.get("uid", -1)) >= 0
	var value = cur if (kind == "ap" or live) else printed
	var changed: bool = value != null and printed != null and value != printed and (kind == "ap" or live)
	var glyph := Gilt.part("cost_gem" if gk == "ap" else "cost_gem_" + gk)
	return {"kind": gk, "value": value, "base": printed, "changed": changed, "color": UIStyle.COST_COLORS.get(gk, Gilt.GOLD), "glyph": glyph,
		"ink": GiltCardFace.cost_ink(c), "caption": MATERIAL_CAPTION if gk in ["arcane", "spirit"] else COST_CAPTION}


## The Cost box's caption, and an Extra Deck unit's (owner, 10 Dec 2026 (b)).
const COST_CAPTION := "Cost"
const MATERIAL_CAPTION := "Material"


## A Spell, Trap or Power's Cost box alone, across the whole row (owner, 11 Dec 2026: "For spells/traps powers this
## cost section can be wider"; it was a unit's third with empty room beside it).
func _gilt_cost_row(c: Dictionary) -> void:
	sections.append("cost")
	var row := HBoxContainer.new()
	row.name = "Stats"
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	row.add_child(_gilt_cost(cost_box_info(c)))
	_gilt_modifiers(c)


## The Cost box (cost_box_info `info`) in the stat boxes' style: "COST" over its base when the live cost
## changed, and at the right the cost gem of the card's cost kind with the number inside it in the card's ink
## (owner, 8 Dec 2026: "like on the card"; it stood beside the gem before): dark on the gold and silver gems,
## blue on Arcane's stone, green when cheaper than printed, red when dearer.
const GILT_GEM_PX := 34.0
func _gilt_cost(info: Dictionary) -> Control:
	var w := _gilt_well(String(info.get("caption", COST_CAPTION)).to_upper(), ("Base %s" % str(info["base"])) if info["changed"] else "")
	var pc: PanelContainer = w[0]
	pc.name = "CostBox"
	var hb: HBoxContainer = w[1]
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(right)
	var gem := TextureRect.new()
	gem.name = "Gem"
	gem.texture = info["glyph"]
	gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem.custom_minimum_size = Vector2(GILT_GEM_PX, GILT_GEM_PX)
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(gem)
	var v = info["value"]
	var num := Gilt.heading("?" if v == null else str(v), 16, info["ink"], 0.0, false)
	num.name = "Value"
	num.add_theme_font_override("font", Gilt.heading_font(0.0, 700))
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	num.offset_top = -1.0
	num.offset_bottom = -1.0
	if info["changed"] and info["kind"] != "arcane":   # bright green / red on a dark outline, as on the card (9 Dec 2026)
		num.add_theme_color_override("font_outline_color", GiltCardFace.COST_OUTLINE)
		num.add_theme_constant_override("outline_size", 4)
	gem.add_child(num)
	return pc


## Size (px) of a Gilt stat or Cost box's Base line (owner, 9 Dec 2026: a bit bigger; 10 before).
const GILT_BASE_PX := 12


## True when a stat's current value `cur` differs from its base: `set_base` (a base an effect set) when there is
## one, else the `printed` stat. The Base line of the stat boxes (pane and modal) shows only then (owner, 9 Dec 2026).
static func stat_changed(cur: Variant, printed: Variant, set_base: Variant = null) -> bool:
	var ref: Variant = set_base if set_base != null else printed
	if cur == null or ref == null:
		return cur != ref
	return float(cur) != float(ref)


## A stat box's well: [the PanelContainer (ink, thin line, GILT_STAT_PAD), the row inside it]; the row holds the
## caption `cap` in gold italic capitals over `base_txt` in dim italic ("" for none) at the left.
func _gilt_well(cap: String, base_txt: String) -> Array:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Gilt.INK_SOFT
	sb.border_color = Gilt.LINE_SOFT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	sb.content_margin_left = GILT_STAT_PAD.x
	sb.content_margin_right = GILT_STAT_PAD.x
	sb.content_margin_top = GILT_STAT_PAD.y
	sb.content_margin_bottom = GILT_STAT_PAD.y
	pc.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	pc.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(left)
	left.add_child(Gilt.eyebrow(cap, 11, Gilt.GOLD, 2.0))
	if base_txt != "":
		var bl := Gilt.eyebrow(base_txt, GILT_BASE_PX, Gilt.DIM, 0.5)
		bl.name = "Base"
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # three boxes share the narrow pane
		left.add_child(bl)
	return [pc, hb]


## One Gilt stat box (fieldlib sideDetails): an ink well with a thin line, "ATK" in gold italic capitals
## over "Base 24" in dim italic at the left, the value in Cinzel GILT_STAT_PX at the right (green above its
## base, red below; a base an effect set reads "Base 8 → 20"). Owner, 9 Dec 2026: the Base line only shows while
## the value differs from its base (stat_changed), as in the Card Details modal (CardInfo.shows_base), and reads a
## little bigger (GILT_BASE_PX).
func _gilt_stat(cap: String, cur: Variant, printed: Variant, set_base: Variant = null) -> Control:
	var base_txt := ""
	if stat_changed(cur, printed, set_base):
		var bp := base_parts(printed, set_base)
		base_txt = String(bp[0]).replace("Base: ", "Base ").replace("Base:", "Base")
		if String(bp[1]) != "":
			base_txt += " " + String(bp[1])
	var w := _gilt_well(cap, base_txt)
	var pc: PanelContainer = w[0]
	var hb: HBoxContainer = w[1]
	var ref: Variant = set_base if set_base != null else printed
	if set_base != null and set_base != printed:
		pc.tooltip_text = "%s: printed %s, set to %s by an effect." % [cap, "varies" if printed == null else str(printed), str(set_base)]
	var col := Gilt.IVORY
	if cur != null and ref != null and cur != ref:
		col = Color("8fe0a0") if cur > ref else Color("f08a7a")
	var num := Gilt.heading("?" if cur == null else str(cur), GILT_STAT_PX, col, 2.0, false)
	num.add_theme_font_override("font", Gilt.heading_font(2.0, 700))
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(num)
	return pc


func _gilt_rules(c: Dictionary) -> void:
	var parts: Array = c.get("text_parts", [])
	if parts.is_empty() and String(c.get("text", "")) != "":
		parts = [{"k": "", "t": String(c["text"])}]
	if parts.is_empty():
		return
	sections.append("rules")
	for p0 in parts:
		for p in split_timings(p0):
			var k: String = String(p.get("k", ""))
			_gilt_section(k, String(p.get("t", "")))


## One rules section as a Gilt block (icon and italic capitals header, EB Garamond text), a direct child
## so the scroll cue can name it (sections_below).
func _gilt_section(title: String, body: String) -> void:
	var rb := GiltRulesBlock.new([{"title": title, "text": body}], 13.5 * text_scale)
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(rb)
	if title != "":
		_marks.append([title.get_slice(" · ", 0), rb])


func _gilt_abilities(c: Dictionary) -> void:
	var once_stated := false
	for p in c.get("text_parts", []):
		if String(p.get("k", "")) == MatchView.PART_ONCE:
			once_stated = true
	var extra := []
	for a in c["abilities"]:
		if a.get("opt", false) and once_stated:
			continue
		if not _rules_mention(c, String(a.get("label", ""))):
			extra.append(a)
	if extra.is_empty():
		return
	sections.append("abilities")
	for a in extra:
		var cap := MatchView.PART_ONCE if a.get("opt", false) else "Activate"
		var costs := []
		if int(a.get("ap", 0)) > 0:
			costs.append("%d AP" % int(a["ap"]))
		if int(a.get("hp", 0)) > 0:
			costs.append("%d HP" % int(a["hp"]))
		if not costs.is_empty():
			cap += " · " + ", ".join(costs)
		_gilt_section(cap, String(a.get("label", "")))


## The STATUSES section: one row per status or Rune counter, its badge and "Poison ×2" in its accent colour. Owner,
## 10 Dec 2026 (b): just the names and amounts; the effect (and Buff / Debuff) shows in the instant status tooltip
## (StatusTip, as on a card's status badges) while the row is hovered.
func _gilt_statuses(c: Dictionary) -> void:
	var rows: Array = []   # [name, count, kind, help, key]
	if int(c.get("runes", 0)) > 0:
		rows.append(["Rune", int(c["runes"]), "counter", CardDB.STATUS_HELP["rune"], "rune"])
	var st: Dictionary = c.get("statuses", {})
	for s0 in CardDB.STATUS_ORDER:
		var n: int = int(st.get(s0, 0))
		if n > 0:
			rows.append([CardDB.status_name(s0), n, "buff" if CardDB.is_buff(s0) else "debuff", CardDB.STATUS_HELP.get(s0, ""), s0])
	if rows.is_empty():
		return
	sections.append("statuses")
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(Gilt.eyebrow("STATUSES", 12, Gilt.GOLD, 2.5))
	var rule := GiltRule.new(false, true, 0.0)
	rule.plain = true
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(rule)
	_marks.append(["Statuses", head])
	add_child(head)
	var list := VBoxContainer.new()
	list.name = "StatusList"
	list.add_theme_constant_override("separation", 2)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	for r in rows:
		var kind: String = r[2]
		var key := String(r[4])
		var row := StatusRow.new(key, "%s ×%d" % [r[0], r[1]], StatusHelp.describe(key), status_color(key),
			CardStatusIcons.KIND_BUFF if kind == "buff" else (CardStatusIcons.KIND_DEBUFF if kind == "debuff" else CardStatusIcons.KIND_RUNE))
		row.name = "Status_%s" % key
		list.add_child(row)


## One row of the pane's STATUSES list (owner, 10 Dec 2026 (b)): the status's badge and "Poison ×2" in its accent
## colour; hovering the row shows the instant status tooltip (StatusTip: the badge, the name, Buff / Debuff and the
## effect) above it, with a faint wash in the accent colour behind the row. The row passes the wheel and clicks on to the pane.
class StatusRow extends PanelContainer:
	## Badge size and the row's padding (px).
	const BADGE_PX := 18.0
	const PAD := Vector2(6, 3)
	## The status key, the name line ("Poison ×2") and the effect the tooltip shows.
	var key := ""
	var label := ""
	var effect := ""
	var accent := Color.WHITE
	var _wash: StyleBoxFlat

	func _init(p_key: String, p_label: String, p_effect: String, p_accent: Color, kind: int) -> void:
		key = p_key
		label = p_label
		effect = p_effect
		accent = p_accent
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # the hover wash hugs the badge and the name
		_wash = StyleBoxFlat.new()
		_wash.bg_color = Color(accent, 0.0)
		_wash.set_corner_radius_all(3)
		_wash.anti_aliasing = true
		_wash.content_margin_left = PAD.x
		_wash.content_margin_right = PAD.x
		_wash.content_margin_top = PAD.y
		_wash.content_margin_bottom = PAD.y
		add_theme_stylebox_override("panel", _wash)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)
		var tk := CardStatusIcons.Token.new(key, kind, BADGE_PX)
		tk.name = "Badge"
		tk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(tk)
		var nl := Gilt.eyebrow(label, 14, accent, 1.5)
		nl.name = "Name"
		nl.add_theme_font_override("font", Gilt.font("l", 700, 1.5))
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(nl)
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)

	## Shows the status tooltip beside the row (tests call it too).
	func show_tip() -> void:
		StatusTip.show_for(self, label, get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size), effect, key)

	func _on_enter() -> void:
		_wash.bg_color = Color(accent, 0.1)
		queue_redraw()
		show_tip()

	func _on_exit() -> void:
		_wash.bg_color = Color(accent, 0.0)
		queue_redraw()
		StatusTip.hide_for(self)

	func _exit_tree() -> void:
		StatusTip.hide_for(self)


## All label text currently shown, newline separated (test/debug helper).
func all_text() -> String:
	var out := PackedStringArray()
	_collect(self, out)
	return "\n".join(out)


## Number of times `needle` appears in the shown text.
func count_text(needle: String) -> int:
	if needle == "":
		return 0
	return all_text().count(needle)


# ---------------------------------------------------------------- sections

func _reset() -> void:
	sections.clear()
	_marks.clear()
	for ch in get_children():
		remove_child(ch)
		ch.free()   # children are passive display nodes; freeing now keeps min-size and tests exact


## True when `c` is a unit (it has Race / Type and ATK / DEF). Spells, Traps and Powers carry no such
## section at all (D14: no "No race" / "?" placeholders).
static func is_unit_view(c: Dictionary) -> bool:
	return c.has("race") and CardDB.is_unit_category(String(c.get("category", "unit")))


func _build_identity(c: Dictionary) -> void:
	sections.append("identity")
	add_child(_name_title(String(c.get("name", "?"))))
	add_child(identity_badges(c))


## P batch B1 (owner, 18 Nov): a card's identity chips at this panel's scale (category, cost, and for a
## unit its Race and Type with the type icon), in a wrapping row that is not yet added anywhere. The
## card tooltip shows them too (identity_chips), so a pile row's tooltip reads in the same colours.
func identity_badges(c: Dictionary) -> HFlowContainer:
	var cat: String = c.get("category", "unit")
	var cat_col: Color = UIStyle.CATEGORY_COLORS.get(cat, UIStyle.MUTED)
	var badges := _flow()
	badges.add_child(_chip(String(UIStyle.CATEGORY_NAMES.get(cat, cat)), cat_col, "", true))
	if String(c.get("cost_kind", "ap")) != "fusion":   # "Fusion Unit" already says how it is summoned
		badges.add_child(_cost_chip(c))
	if is_unit_view(c):
		var race: String = String(c.get("race", ""))
		badges.add_child(_chip(race if race != "" else "No race", UIStyle.BRONZE.lightened(0.25)))
		var ty = c.get("type", "")
		var ty_s: String = String(ty) if ty != null else ""
		var tc: Color = UIStyle.type_color(ty_s)
		var chip := _chip(ty_s if ty_s != "" else "No type", tc)
		# The type icon leads the Type chip, in its own slot before the text.
		var icon_slot := HBoxContainer.new()
		var hb: HBoxContainer = chip.get_child(0)
		hb.add_child(icon_slot)
		hb.move_child(icon_slot, 0)
		icon_slot.add_child(TypeIcons.TypeBadge.new(ty_s, float(_line_h(SMALL))))
		badges.add_child(chip)
	return badges


## P batch B1: card view `c`'s identity chips (identity_badges) at the compact pile-row scale, for a
## tooltip or other caller outside a details panel.
static func identity_chips(c: Dictionary, compact_scale: bool = true) -> HFlowContainer:
	var p := CardDetailsPanel.new()
	p.compact = compact_scale
	var f := p.identity_badges(c)
	p.free()
	return f


## Cost badge: "N AP" (with the base cost and an up/down marker when changed) or the cost text.
func _cost_chip(c: Dictionary) -> Control:
	var kind: String = c.get("cost_kind", "ap")
	var col: Color = UIStyle.COST_COLORS.get(kind, UIStyle.COST_COLORS["ap"])
	var shape: String = {"ap": "circle", "fusion": "diamond", "arcane": "square", "spirit": "hex"}.get(kind, "circle")
	var txt: String
	if kind == "ap":
		var cost = c.get("cost")
		var printed = c.get("printed_cost")
		txt = "%s AP" % str(cost)
		if cost != null and printed != null and cost != printed:
			txt += " (base %s)" % str(printed)
			col = UIStyle.BAD if cost > printed else UIStyle.GOOD
			return _chip(txt, col, "up" if cost > printed else "down")
		return _chip(txt, col, shape)
	# Arcane / Spirit costs change too (Shimmer Serum, 2026-10-18): same base marker.
	if kind in ["arcane", "spirit"] and int(c.get("uid", -1)) >= 0:
		var rc = c.get("cost")
		var rp = c.get("printed_cost")
		if rc != null and rp != null and rc != rp:
			return _chip("%s (base %s)" % [String(c.get("cost_text", "")), str(rp)], UIStyle.BAD if rc > rp else UIStyle.GOOD, "up" if rc > rp else "down")
	return _chip(String(c.get("cost_text", "")), col, shape)


func _build_stats(c: Dictionary) -> void:
	sections.append("stats")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	row.add_child(_stat_tile("ATK", c.get("atk"), c.get("printed_atk"), c.get("base_atk")))
	row.add_child(_stat_tile("DEF", c.get("def"), c.get("printed_def"), c.get("base_def")))
	var flags := _flow()
	if c.get("zone", "") == "unit":
		# Owner (21 Oct): no Attack / Defense stance tag; the card's rotation on the field shows it.
		# J8 (owner, 22 Oct): no Protected / Protecting tags either.
		var cu = c.get("controlled_until", -1)
		if cu != null and int(cu) != -1:
			flags.add_child(_chip("Controlled until end of turn %d" % int(cu), UIStyle.BAD))
	if flags.get_child_count() > 0:
		add_child(flags)
	else:
		flags.free()
	_build_modifiers(c)


## The "Modifiers" list of card view `c` (change_parts, merged by source and effect); none when nothing changed it
## (F03-22). Hovering a line shows its source's effect text, as in the Gilt pane (owner, 14 Dec 2026, #25).
func _build_modifiers(c: Dictionary) -> void:
	var ents := ChangeSources.entries(c)
	if ents.is_empty():   # F03-22: only real changes; no section when there are none
		return
	add_child(_lbl("Modifiers", SMALL, UIStyle.GOLD, true))
	for e in ents:
		add_child(ChangeSources.Row.new(e, _fs(NOTE), UIStyle.MUTED))


## The stat_parts lines that are real changes (buffs, debuffs, effects): the leading
## "Base a/d" line only restates the printed/base stats shown in the stat tiles (F03-22).
static func modifier_parts(c: Dictionary) -> Array:
	var out := []
	for p in c.get("stat_parts", []):
		var s := String(p)
		if s.begins_with("Base ") and s.substr(5).split("/").size() == 2 and s.substr(5).replace("/", "").is_valid_int():
			continue
		out.append(s)
	return out


## Every change to card view `c` the details list (owner, 11 Dec 2026: the cost's sources as well as ATK / DEF's):
## modifier_parts, then the view's "cost_parts" (GameCore.cost_parts, e.g. "Magical Council -1 AP"). Owner, 14 Dec
## 2026 (#25): one line per source and effect, its applications merged ("Krakeshin ×2 +12/+0"; ChangeSources).
static func change_parts(c: Dictionary) -> Array:
	return ChangeSources.lines(c)


## #45: the stat tiles' edges echo the card badges (ATK red, DEF blue) at STAT_EDGE_A.
const STAT_EDGE := {"ATK": Color("e8605a"), "DEF": Color("5aa2ff")}
const STAT_EDGE_A := 0.4
const BASE_PX := 12


## H11 (owner, 21 Oct): the match tiles are short: one row with the caption over its "Base: N" line on
## the left and the current value on the right, in TILE_PAD_X / TILE_PAD_Y padding.
const TILE_PAD_X := 10
const TILE_PAD_Y := 5
## The current value's size (px) in a match tile (compact rows: 20).
const STAT_PX := 26


## One stat tile (#45): an F3 inset with an ATK-red / DEF-blue edge. In a match (H11) the caption sits
## over "Base: N" at the left and the value (with its up / down marker when changed) at the right,
## in one short row. `set_base` is the base an effect set (Loak / Mimic copying a unit, Roma, ...), or
## null: the tile then reads "Base: printed → set base" (just the set base when the printed stat
## varies), and the up / down marker measures the current value from the set base.
func _stat_tile(cap: String, cur: Variant, printed: Variant, set_base: Variant = null) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UIStyle.inset_style(UIStyle.PANEL_INK, 6)
	sb.base.border_color = Color(STAT_EDGE.get(cap, UIStyle.BRONZE), STAT_EDGE_A)
	sb.base.set_border_width_all(1)
	if raised:
		UIStyle.lift(sb.base, UIStyle.DEPTH_RAISED)
	if compact:
		UIStyle.pad(sb, "sm", "xs")
	elif construction and slim_stats:
		sb.base.content_margin_left = SLIM_PAD_X
		sb.base.content_margin_right = SLIM_PAD_X
		sb.base.content_margin_top = SLIM_PAD_Y
		sb.base.content_margin_bottom = SLIM_PAD_Y
	elif construction:
		UIStyle.pad(sb, "md", "md")   # D5: the construction tile's 36 px number keeps its 12 px
	else:
		sb.base.content_margin_left = TILE_PAD_X
		sb.base.content_margin_right = TILE_PAD_X
		sb.base.content_margin_top = TILE_PAD_Y
		sb.base.content_margin_bottom = TILE_PAD_Y
	sb.base = sb.base
	pc.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	pc.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)
	left.add_child(_lbl(cap, SMALL, UIStyle.GOLD, true, false, false))
	var trend := HBoxContainer.new()
	trend.add_theme_constant_override("separation", 4)
	left.add_child(trend)
	if construction:
		return _plain_stat_tile(pc, hb, left, trend, cap, printed if printed != null or cur == null else cur)
	left.remove_child(trend)
	trend.free()
	var cap_l := left.get_child(0) as Label
	cap_l.add_theme_font_override("font", UIStyle.font_display(700))
	cap_l.add_theme_font_size_override("font_size", _fs(14))
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The base line: "Base: 8", or with a base an effect set "Base: 8 →" and the set base in gold.
	var bp := base_parts(printed, set_base)
	var base_row := HBoxContainer.new()
	base_row.add_theme_constant_override("separation", 3)
	left.add_child(base_row)
	base_row.add_child(_lbl(bp[0], BASE_PX - 1, UIStyle.MUTED, false, false, false))
	if bp[1] != "":
		base_row.add_child(_lbl(bp[1], BASE_PX, UIStyle.GOLD_HI, true, false, false))
	var ref: Variant = set_base if set_base != null else printed
	if set_base != null and set_base != printed:
		pc.tooltip_text = "%s: printed %s, set to %s by an effect." % [cap, "varies" if printed == null else str(printed), str(set_base)]
	var col := UIStyle.TEXT
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", 4)
	nrow.alignment = BoxContainer.ALIGNMENT_END
	nrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if cur != null and ref != null and cur != ref:
		var up: bool = cur > ref
		col = UIStyle.GOOD if up else UIStyle.BAD
		nrow.add_child(Mark.new("up" if up else "down", col, 11))   # beside the resulting value
	var num := Label.new()
	num.text = "?" if cur == null else str(cur)
	num.add_theme_font_override("font", UIStyle.font_display(700))
	num.add_theme_font_size_override("font_size", _fs(STAT_PX) if not compact else 20)
	num.add_theme_color_override("font_color", col)
	num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	num.add_theme_constant_override("outline_size", 3)
	nrow.add_child(num)
	hb.add_child(nrow)
	return pc


## A match stat tile's base line as [muted part, gold part]: ["Base: 8", ""], ["Base: ?", ""] (the
## printed stat varies), or with a base an effect set, ["Base: 8 →", "30"] (printed → set base) or
## ["Base:", "20"] when the printed stat varies. The gold part marks a base an effect set.
static func base_parts(printed: Variant, set_base: Variant = null) -> Array[String]:
	if set_base == null or set_base == printed:
		return ["Base: %s" % ("?" if printed == null else str(printed)), ""]
	if printed == null:
		return ["Base:", str(set_base)]
	return ["Base: %s →" % str(printed), str(set_base)]


## Construction-mode tile body: big caption on the left, large value on the right. A printed
## value of null (dynamic stat, e.g. "copies the target") reads "?" with a "Varies" note.
func _plain_stat_tile(pc: PanelContainer, hb: HBoxContainer, left: VBoxContainer, trend: HBoxContainer, cap: String, value: Variant) -> Control:
	left.remove_child(trend)
	trend.free()
	var cap_l := left.get_child(0) as Label
	cap_l.add_theme_font_override("font", UIStyle.font_display(700))
	cap_l.add_theme_font_size_override("font_size", _fs(17))
	cap_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	if value == null:
		left.add_child(_lbl("Varies", SMALL, UIStyle.MUTED, false, false, false))
	var num := Label.new()
	num.text = "?" if value == null else str(value)
	var num_px := _fs(36) if not compact else 24
	num.add_theme_font_override("font", slim_digits(num_px) if slim_stats else UIStyle.font_display(700))
	num.add_theme_font_size_override("font_size", num_px)
	num.add_theme_color_override("font_color", UIStyle.GOLD_HI if value == null else UIStyle.TEXT)
	num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	num.add_theme_constant_override("outline_size", 4)
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(num)
	# D5: the tile keeps the md padding of _stat_tile (a 6 px override put the 36 px number on the rim).
	return pc


static var _slim_fonts: Dictionary = {}


## H24: the stat value's Cinzel 700 with its line box trimmed to the digits for a `px` px value.
## Cinzel's digits are cap height (about 0.7 em on the baseline), so the 1.39 em line box carries
## about 0.22 em of empty ascent and 0.39 em of empty descent; trimming them keeps the glyphs at
## the same size and shortens the tile.
static func slim_digits(px: int) -> Font:
	if not _slim_fonts.has(px):
		var fv := FontVariation.new()
		fv.base_font = UIStyle.font_display(700)
		fv.set_spacing(TextServer.SPACING_TOP, -roundi(px * 0.2))
		fv.set_spacing(TextServer.SPACING_BOTTOM, -roundi(px * 0.33))
		_slim_fonts[px] = fv
	return _slim_fonts[px]


func _build_rules(c: Dictionary) -> void:
	var parts: Array = c.get("text_parts", [])
	if parts.is_empty() and String(c.get("text", "")) != "":
		parts = [{"k": "", "t": String(c["text"])}]
	if parts.is_empty():
		return   # no effect: no Rules section at all (user feedback)
	sections.append("rules")
	add_child(_heading("Rules"))
	for p0 in parts:
		for p in split_timings(p0):
			var k: String = String(p.get("k", ""))
			var col := _timing_color(k)
			add_child(_rule_block(k, String(p.get("t", "")), col))


## One timing block: coloured caption (e.g. ON SUMMON, ONCE PER TURN) over the effect text.
func _rule_block(caption: String, body: String, col: Color) -> PanelContainer:
	var pc := _block(col, 0.55)
	var vb: VBoxContainer = pc.get_child(0)
	if caption != "":
		vb.add_child(caption_icon(_lbl(caption.to_upper(), SMALL, col, true), caption, _line_h(SMALL)))
	var bl := _lbl(body, BODY, UIStyle.TEXT)
	StatusHelp.watch_label(bl)      # hover a status name: its effect (2026-10-18)
	vb.add_child(bl)
	if caption != "":
		_marks.append([caption.get_slice(" · ", 0), pc])
	return pc


## N batch (16 Nov, Dante): a rules part as its timing blocks. A part that states a "Once per turn:"
## effect among other sentences splits into one block per Once-per-turn sentence and one block (the
## part's own caption) per run of the other sentences, in reading order, so an On Field passive never
## reads under a Once per turn caption (Dante: "ONCE PER TURN" apply Cleanse or Burn, then "ON FIELD"
## +2 ATK for each Burn). Any other part is [split_once_per_turn(part)].
static func split_timings(part: Dictionary) -> Array:
	var t := String(part.get("t", "")).strip_edges()
	var k := String(part.get("k", ""))
	# 2026-12-10 (b) (owner: "\n" in the sheet is a new line, respect it everywhere): a text laid out in lines (the
	# Domain Tesseracts' "●" lists) is shown as written, one block, its line breaks kept (never re-joined with spaces).
	if t.contains("\n"):
		return [{"k": k, "t": t}]
	if k == MatchView.PART_ONCE:
		return split_once_effects(part)
	if not t.to_lower().contains("once per turn"):
		return [split_once_per_turn(part)]
	var out: Array = []
	var run := PackedStringArray()
	for sentence in _SENTENCE_RE.sub(t, "$1\n", true).split("\n", false):
		var s := String(sentence).strip_edges()
		if s == "":
			continue
		if s.to_lower().begins_with("once per turn"):
			if not run.is_empty():
				out.append({"k": k, "t": " ".join(run)})
				run.clear()
			out.append(split_once_per_turn({"k": k, "t": s}))
		else:
			run.append(s)
	if not run.is_empty():
		out.append({"k": k, "t": " ".join(run)})
	return out if not out.is_empty() else [split_once_per_turn(part)]


## Sentence ends inside a rules part (a full stop followed by space): split_timings' cut points.
static var _SENTENCE_RE: RegEx = RegEx.create_from_string("(\\.)\\s+")


## 2026-12-03 batch 2 (owner FB-10: "Cards with multiple once per turn effects should have separate
## sections in the rules list"): a Once Per Turn part as one Once Per Turn block per effect. An effect
## starts at each sentence beginning "You can" (Abysslord the Tidecaller: "You can apply 1 Paralyse to
## a Unit. You can apply 1 Infiltrate to a Unit." -> two blocks); a sentence that does not begin so
## stays with the effect before it. A part with one effect is [part].
static func split_once_effects(part: Dictionary) -> Array:
	var t := String(part.get("t", "")).strip_edges()
	var k := String(part.get("k", ""))
	if t.contains("\n"):
		return [{"k": k, "t": t}]   # 2026-12-10 (b): a text in lines stays as written (split_timings)
	var out: Array = []
	var cur := PackedStringArray()
	for sentence in _SENTENCE_RE.sub(t, "$1\n", true).split("\n", false):
		var s := String(sentence).strip_edges()
		if s == "":
			continue
		if s.begins_with(EFFECT_START) and not cur.is_empty():
			out.append({"k": k, "t": " ".join(cur)})
			cur.clear()
		cur.append(s)
	if not cur.is_empty():
		out.append({"k": k, "t": " ".join(cur)})
	return out if out.size() > 1 else [part]


## The words that begin each effect of a Once Per Turn cell (split_once_effects).
const EFFECT_START := "You can"


## A rules part whose text starts with "Once per turn" gets that as its caption (user feedback:
## every effect reads as caption + effect): {"k": "On Field", "t": "Once per turn: you can ..."}
## -> {"k": "Once per turn", "t": "You can ..."}.
static func split_once_per_turn(part: Dictionary) -> Dictionary:
	var t := String(part.get("t", ""))
	if not t.to_lower().begins_with("once per turn"):
		return part
	var rest := t.substr(13).lstrip(" :,").strip_edges()
	if rest == "":
		return part
	return {"k": MatchView.PART_ONCE, "t": rest.substr(0, 1).to_upper() + rest.substr(1)}


func _build_abilities(c: Dictionary) -> void:
	# Abilities the rules text already states are not repeated; any other one gets a block in the
	# timing style: caption ("Once Per Turn" or "Activate", plus its cost) over the effect.
	# 2026-12-03 (owner: "the same effect shown twice", Bahatia): a once-per-turn ability is never
	# repeated on a card whose rules have a Once Per Turn section; that section states it.
	var once_stated := false
	for p in c.get("text_parts", []):
		if String(p.get("k", "")) == MatchView.PART_ONCE:
			once_stated = true
	var extra := []
	for a in c["abilities"]:
		if a.get("opt", false) and once_stated:
			continue
		if not _rules_mention(c, String(a.get("label", ""))):
			extra.append(a)
	if extra.is_empty():
		return
	sections.append("abilities")
	for a in extra:
		var cap := MatchView.PART_ONCE if a.get("opt", false) else "Activate"
		var costs := []
		if int(a.get("ap", 0)) > 0:
			costs.append("%d AP" % int(a["ap"]))
		if int(a.get("hp", 0)) > 0:
			costs.append("%d HP" % int(a["hp"]))
		if not costs.is_empty():
			cap += " · " + ", ".join(costs)
		add_child(_rule_block(cap, String(a.get("label", "")), _timing_color(MatchView.PART_ONCE)))


## Whether the card's rules text already states this ability (most of its words appear there).
func _rules_mention(c: Dictionary, label: String) -> bool:
	var rules := String(c.get("text", "")).to_lower()
	var hit := 0
	var long_words := 0
	for w in label.to_lower().replace(":", " ").replace(",", " ").replace("/", " ").replace("(", " ").replace(")", " ").split(" ", false):
		if w.length() > 3:
			long_words += 1
			if rules.contains(w):
				hit += 1
	return long_words > 0 and float(hit) / float(long_words) >= 0.6


func _build_statuses(c: Dictionary) -> void:
	var rows: Array = []   # [name, count, kind, help, key]
	if int(c.get("runes", 0)) > 0:
		rows.append(["Rune", int(c["runes"]), "counter", CardDB.STATUS_HELP["rune"], "rune"])
	var st: Dictionary = c.get("statuses", {})
	for s in CardDB.STATUS_ORDER:
		var n: int = int(st.get(s, 0))
		if n > 0:
			rows.append([CardDB.status_name(s), n, "buff" if CardDB.is_buff(s) else "debuff", CardDB.STATUS_HELP.get(s, ""), s])
	if rows.is_empty():
		return
	sections.append("statuses")
	add_child(_heading("Statuses"))
	for r in rows:
		var kind: String = r[2]
		# L8: each status speaks in its own badge colour (poison green, burn orange...); the Buff /
		# Debuff tag and the badge shape keep the kind readable without colour.
		var col: Color = status_color(String(r[4]))
		var pc := _block(col, 0.6)
		var vb: VBoxContainer = pc.get_child(0)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		vb.add_child(hb)
		# The same icon the card shows over its art (token shape: buff round, debuff square, Rune hexagon).
		var tk := CardStatusIcons.Token.new(String(r[4]), CardStatusIcons.KIND_BUFF if kind == "buff" else (CardStatusIcons.KIND_DEBUFF if kind == "debuff" else CardStatusIcons.KIND_RUNE), roundf(20.0 * text_scale))
		tk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(tk)
		var tag := "Buff" if kind == "buff" else ("Debuff" if kind == "debuff" else "Counter")
		hb.add_child(_lbl("%s ×%d" % [r[0], r[1]], 15, col, true, false, false))
		if kind != "counter":   # runes need no "Counter" tag (user feedback)
			hb.add_child(_lbl(tag, SMALL, UIStyle.MUTED, false, false, false))
		vb.add_child(_lbl(String(r[3]), NOTE, UIStyle.TEXT))
		add_child(pc)


# ---------------------------------------------------------------- helpers

## Caption colour of a rules timing ("On Summon", "Once per turn", ...). Public for the card tooltip
## (H8), which colours its sections the same way.
static func timing_color(k: String) -> Color:
	return _timing_color(k)


## The colour of status `key`'s section: its badge's accent (CardStatusIcons.accent), as on the
## status tip and the application effect.
static func status_color(key: String) -> Color:
	return CardStatusIcons.accent(key)


## The stylebox of a rule / status block: dark ink with a BLOCK_BAR_W accent bar in `col` (alpha
## `bar_a`) at the left and `pad` px of padding. Shared with the card tooltip (H8).
static func block_style(col: Color, bar_a: float, pad: int) -> StyleBoxFlat:
	var sb := UIStyle.flat(Color(UIStyle.PANEL_INK, 0.85), Color(col, bar_a), 0, 4)
	sb.border_width_left = BLOCK_BAR_W
	sb.content_margin_left = BLOCK_BAR_W + pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


## L23: a rules caption label `cap` for section `k`, led by the section's icon when it has one (the
## Transform section's blossom, TransformGlyph, `px` tall); `cap` itself otherwise. Shared with the card
## tooltip (StatusHelp.card_tooltip).
static func caption_icon(cap: Label, k: String, px: float) -> Control:
	if k.to_lower() != MatchView.TRANSFORM_PART.to_lower():
		return cap
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta(&"transform_caption", true)
	row.add_child(TransformGlyph.new(maxf(12.0, px), TransformGlyph.COLOR))
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cap)
	return row


static func _timing_color(k: String) -> Color:
	match k:
		"Transform": return TransformGlyph.COLOR   # L23: its own colour (and icon, caption_icon)
		MatchView.PART_CONDITION, MatchView.PART_MATERIALS: return UIStyle.RUNE_BLUE
		MatchView.PART_SUMMON: return UIStyle.GOOD
		MatchView.PART_ACTIVATION: return UIStyle.GOLD_HI
		MatchView.PART_START: return UIStyle.GOLD
		MatchView.PART_ONGOING: return UIStyle.GOLD
		MatchView.PART_LEAVE: return UIStyle.BAD
		MatchView.PART_ONCE: return Color("e0b25a")
	return UIStyle.MUTED


## Appends the text of every non-empty Label under `n` (depth first) to `out`.
func _collect(n: Node, out: PackedStringArray) -> void:
	if n is Label and (n as Label).text != "":
		out.append((n as Label).text)
	elif n is RichTextLabel and (n as RichTextLabel).get_parsed_text() != "":
		out.append((n as RichTextLabel).get_parsed_text())
	for ch in n.get_children():
		if not ch.is_queued_for_deletion():
			_collect(ch, out)


## Card name size range (design review #44): T2 at NAME_PX, shrinking to NAME_MIN_PX before it wraps.
const NAME_PX := 20
const NAME_MIN_PX := 16


## The card name as a T2 screen title (TitleText SCREEN, D3). It shrinks from NAME_PX to NAME_MIN_PX
## to stay on one line; a name still too long splits after its first comma ("Boom," / "Councillor of
## the Order"), else word-wraps. Refitted whenever its width changes.
func _name_title(text: String) -> Label:
	var l := _lbl(text, NAME_PX, UIStyle.GOLD_HI, false, true, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 40.0
	# A long name never widens the pane (see _gilt_name): wrapping at first, clipped when unwrapped.
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	l.set_meta(&"full_name", text)
	TitleText.apply(l, TitleText.Tier.SCREEN, _fs(NAME_PX))
	l.resized.connect(_fit_name.bind(l))
	return l


## Fits the name title `l` to its width (see _name_title). Pure layout, no state.
func _fit_name(l: Label) -> void:
	if not is_instance_valid(l) or l.size.x < 41.0:
		return
	var plan := name_fit(String(l.get_meta(&"full_name", l.text)), l.size.x, _fs(NAME_PX), _fs(NAME_MIN_PX))
	if l.text != String(plan["text"]):
		l.text = plan["text"]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if bool(plan["wrap"]) else TextServer.AUTOWRAP_OFF
	if l.get_theme_font_size("font_size") != int(plan["size"]):
		l.add_theme_font_size_override("font_size", int(plan["size"]))


## How a card name fits `width` px: {text, size, wrap}. The largest size from `px` down to `min_px`
## that keeps it on one line; else `min_px` with a break after the first comma when both halves fit,
## else `min_px` word-wrapped.
static func name_fit(text: String, width: float, px: int, min_px: int) -> Dictionary:
	var font := TitleText.tier_font(TitleText.Tier.SCREEN)
	for fs in range(px, min_px - 1, -1):
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= width:
			return {"text": text, "size": fs, "wrap": false}
	var at := text.find(", ")
	if at > 0:
		var a := text.substr(0, at + 1)
		var b := text.substr(at + 2)
		if font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, min_px).x <= width and font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, min_px).x <= width:
			return {"text": a + "\n" + b, "size": min_px, "wrap": false}
	return {"text": text, "size": min_px, "wrap": true}


## Wrapping (by default) label that expands to the available width.
func _lbl(text: String, size: int, color: Color, bold: bool = false, display: bool = false, wrap: bool = true) -> Label:
	var l := UIStyle.label(text, _fs(size), color, wrap, display)
	if bold and not display:
		l.add_theme_font_override("font", UIStyle.font_bold())
	if wrap:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 40.0   # lets autowrap shrink below the text's natural width
	return l


## Section heading: gold caption followed by a bronze rule line.
func _heading(text: String) -> Control:
	var hb := HBoxContainer.new()
	if text != "Rules":   # the rule blocks name themselves
		_marks.append([text, hb])
	hb.add_theme_constant_override("separation", 8)
	hb.add_child(_lbl(text.to_upper(), SMALL, UIStyle.GOLD, true, false, false))
	var line := HSeparator.new()
	var sl := StyleBoxLine.new()
	sl.color = Color(UIStyle.BRONZE, 0.9)
	sl.thickness = 1
	line.add_theme_stylebox_override("separator", sl)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(line)
	return hb


## Wrapping row for badges / flag chips, full width.
func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 4)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return f


## Rule / status block: dark panel with a left accent bar in `col` (bar alpha `bar_a`) holding an
## empty zero-separation VBoxContainer (its first child) for the content.
func _block(col: Color, bar_a: float) -> PanelContainer:
	var pc := PanelContainer.new()
	# D5: the text keeps the 12 px content floor from the block's edges (it sat 3-6 px from them);
	# the compact pile rows keep the 8 px chip scale.
	var pad := UIStyle.CONTENT_FLOOR if not compact else UIStyle.sp("sm")
	if block_pad >= 0:
		pad = block_pad
	var sb := block_style(col, bar_a, pad)
	if raised:
		UIStyle.lift(sb, UIStyle.DEPTH_RAISED)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	return pc


## Font size a label of base size `size` really gets (compact rows scale down).
func _fs(size: int) -> int:
	return roundi(size * text_scale) if not compact else maxi(10, roundi(size * 0.8))


## Text line height (px) at base size `size`: the height every tag's content is held to, so an
## icon or marker never makes one tag taller than its peers (F03-03).
func _line_h(size: int) -> int:
	return ceili(UIStyle.font_body().get_height(_fs(size)))


## Small rounded badge: optional marker shape + text, tinted by `col`. Every badge has the same
## height (text line + fixed padding); icons and markers are centred inside it, never larger.
func _chip(text: String, col: Color, shape: String = "", strong: bool = false) -> PanelContainer:
	var pc := PanelContainer.new()
	var bg := col.darkened(0.45) if strong else Color(col.darkened(0.6), 0.9)
	var sb := UIStyle.flat(bg, col, 1, 10)
	sb.content_margin_left = 7
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size.y = _line_h(SMALL) + sb.content_margin_top + sb.content_margin_bottom
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(hb)
	if shape != "":
		hb.add_child(Mark.new(shape, col, 10))
	var l := _lbl(text, SMALL, UIStyle.TEXT, true, false, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	return pc
