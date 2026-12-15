class_name CustomiseCardScreen
extends Control
## The Customise Card screen (owner, 10 Dec 2026 evening, design/card-collection.md; design card-customisation.png):
## one card's copies, cosmetics and mastery. Opened from the Collection's Card Details (Customise) over the card list,
## which stays as it was underneath: Back (the crumb, Esc, the gamepad's cancel) returns to it.
##
## Under the game's top bar ("< CARD LIST", CUSTOMISE CARD between diamonds, the live gem count and the menu) on a
## 1600 x 1000 stage scaled to the window (as the gem shop):
## - left: the card's name, its Race · Type · Category line with an EXTRA DECK chip for Fusion / Arcane / Spirit, the
##   big preview on a glowing pedestal (idle float, twinkling sparkles) wearing the previewed variant's finish / art and
##   the chosen border, the ORIGINAL ART / ALT ART pill (Extra Deck cards), the PREVIEWING line, and the BORDER
##   chooser (owner: "a way to choose which border is used once you've unlocked them"): Standard, Bronze, Silver,
##   Gold, Elemental as small framed chips; an unlocked one equips at once (CardCollection.set_border; the preview
##   re-frames with a flash), a locked one is dim with a lock and its tooltip says what unlocks it.
## - YOUR COLLECTION: "N copies owned", the ORIGINAL ART row (Common, Foil, Gilded, Holo) and for Extra Deck cards the
##   ALT ART row (Rare, Super, Ultra); an owned tile shows the card in that finish with ×N, an unowned one is veiled
##   with a lock; clicking an owned tile previews it. SPIN ODDS (CardCollection.odds()), SPIN (opens the spin screen,
##   CardSpinScreen) and BUY A COPY (a Common copy at once: the Common tile swells with a flash, its count ticks up and
##   the gem count counts down). Either button is disabled with its reason as the tooltip when it can't be used.
## - CARD MASTERY: "TIER n OF 6", the Plays and Wins counts, the six-tier track (MasteryTrack) and NEXT UNLOCK with a
##   bar per challenge (CardCollection.mastery()).
## The panels rise in as it opens, the tiles and chips stagger in and the track fills. Reduce motion keeps it still.
## The screen changes the collection only through CardCollection (buy_copy, set_border; the spin screen spins).

## Emitted once when the screen starts closing (Back).
signal closed

const STAGE := Vector2(1600, 1000)
## The spin screen (group P4): loaded by path so this screen never depends on it to compile.
const SPIN_SCREEN_PATH := "res://src/ui/collection/card_spin_screen.gd"
## Stage rects (design px).
const LEFT_X := 48.0
const LEFT_W := 500.0
const NAME_TOP := 94.0
const SUB_TOP := 142.0
const PEDESTAL := Rect2(48, 176, 500, 520)
const COLLECTION_RECT := Rect2(590, 96, 962, 476)
const MASTERY_RECT := Rect2(590, 592, 962, 364)
const PANEL_PAD := Vector4(26, 22, 26, 22)
const PANEL_FILL := Color(0.063, 0.051, 0.043, 0.933)   # #100D0Bee
## The preview card (2:3, the design's 320 px card a little smaller so a living Elemental border clears the lines above)
## and its place on the pedestal.
const CARD_SIZE := Vector2(288, 432)
const CARD_TOP := 44.0
## The idle float of the preview (px, period s).
const FLOAT_PX := 4.0
const FLOAT_PERIOD := 4.2
## Variant tiles: the size with two rows (Extra Deck cards) and with one row (larger, filling the panel), the gap.
const TILE_SMALL := Vector2(96, 144)
const TILE_LARGE := Vector2(124, 186)
const TILE_GAP := 16.0
## The actions column (odds, SPIN, BUY A COPY): width and x inside the panel body.
const ACTIONS_W := 330.0
## The opening rise.
const RISE_PX := 18.0

var card_id := -1
var header: GiltTopBar
var stage: Control
## Left column.
var name_label: Label
var sub_label: Label
var extra_chip: Control
var pedestal: Control
var preview: CardWidget
var sparkles: CustomiseParts.Sparkles
var art_toggle: CustomiseParts.ArtToggle
var previewing_label: Label
var previewing_swatch: CustomiseParts.Swatch
var border_chips := {}
## Collection panel.
var collection_panel: GiltPanel
var copies_label: Label
var tiles := {}
var spin_button: CustomiseParts.PriceButton
var buy_button: CustomiseParts.PriceButton
var odds_box: Control
## Mastery panel.
var mastery_panel: GiltPanel
var tier_label: Label
var plays_label: Label
var wins_label: Label
var plays_word: Label
var wins_word: Label
var mastery_track: MasteryTrack
var next_box: Control
var next_title: Label
var next_eyebrow: Label
var next_rows: VBoxContainer
## The stage-wide effects layer (purchase sparks).
var fx: CustomiseParts.Sparkles
## The spin screen while it is open.
var spin_screen: Control
## The variant key the preview shows.
var preview_key := "common"

var _base_view: Dictionary = {}
var _left_col: Control
var _leaving := false
var _local := false
var _gem_rev := -1
var _t := 0.0
var _flip_tw: Tween
## The border equip flash around the preview (1 -> 0) and its colour.
var _flash_k := 0.0
var _flash_col := Gilt.GOLD_L
var _bars: Array = []
var _spin_gems_before := 0


## Opens the screen for card `id` as a full-rect child of `host` and returns it (null for an unknown card).
static func open(host: Control, id: int) -> CustomiseCardScreen:
	if host == null or not CardDB.has(CardDB.current_id(id)):
		return null
	var s := CustomiseCardScreen.new(id)
	host.add_child(s)
	return s


func _init(id: int = -1) -> void:
	name = "CustomiseCardScreen"
	card_id = CardDB.current_id(id)


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(GiltBackdrop.new("page"))
	_base_view = MatchView.summary_view(Series.card_summary(card_id))
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	_build_left()
	_build_collection()
	_build_mastery()
	fx = CustomiseParts.Sparkles.new()
	fx.name = "Fx"
	fx.size = STAGE
	stage.add_child(fx)
	header = GiltTopBar.new("Card list", "Customise card", true)
	add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = GiltTopBar.H
	header.back_pressed.connect(close)
	resized.connect(_fit)
	_fit()
	preview_key = best_key()
	refresh()
	CardCollection.events().changed.connect(_on_collection_changed)
	_intro()


## The window-fitted stage (as GemShopScreen): its height or width filled, centred.
func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()


# ---------------------------------------------------------------------------------------------------------- building

func _build_left() -> void:
	_left_col = Control.new()
	_left_col.name = "Showcase"
	_left_col.size = STAGE
	_left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_left_col)
	name_label = Gilt.heading(String(_base_view.get("name", "")), 28, Gilt.IVORY, 2.0)
	name_label.name = "CardName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(LEFT_X, NAME_TOP)
	name_label.size = Vector2(LEFT_W, 40)
	_fit_label(name_label, LEFT_W, 28, 18)
	_left_col.add_child(name_label)
	var sub := HBoxContainer.new()
	sub.name = "SubLine"
	sub.alignment = BoxContainer.ALIGNMENT_CENTER
	sub.add_theme_constant_override("separation", 10)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.position = Vector2(LEFT_X, SUB_TOP)
	sub.size = Vector2(LEFT_W, 24)
	_left_col.add_child(sub)
	sub_label = Gilt.eyebrow(sub_line(_base_view), 15, Gilt.MUTED, 1.5)
	sub_label.name = "Kind"
	sub_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(sub_label)
	if is_extra():
		extra_chip = _chip("layers", "Extra deck")
		sub.add_child(extra_chip)
	pedestal = Control.new()
	pedestal.name = "Pedestal"
	pedestal.position = PEDESTAL.position
	pedestal.size = PEDESTAL.size
	pedestal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pedestal.draw.connect(_draw_pedestal)
	_left_col.add_child(pedestal)
	preview = CardWidget.new()
	preview.name = "Preview"
	preview.auto_hover = false
	preview.show_tooltip = false
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pedestal.add_child(preview)
	sparkles = CustomiseParts.Sparkles.new()
	sparkles.size = PEDESTAL.size
	# The design's five twinkles around the card (Pedestal "Sparkle"s), spaced for the 2:3 card.
	sparkles.points = [[Vector2(66, 92), 9.0], [Vector2(436, 134), 6.0], [Vector2(424, 402), 9.0],
		[Vector2(76, 388), 6.0], [Vector2(250, 6), 9.0]]
	pedestal.add_child(sparkles)
	var y := PEDESTAL.end.y + 4.0
	if is_extra():
		art_toggle = CustomiseParts.ArtToggle.new()
		art_toggle.position = Vector2(LEFT_X + (LEFT_W - art_toggle.size.x) / 2.0, y)
		art_toggle.chosen.connect(_on_art_chosen)
		_left_col.add_child(art_toggle)
		y += art_toggle.size.y + 14.0
	else:
		y += 8.0
	var pl := HBoxContainer.new()
	pl.name = "Previewing"
	pl.alignment = BoxContainer.ALIGNMENT_CENTER
	pl.add_theme_constant_override("separation", 9)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pl.position = Vector2(LEFT_X, y)
	pl.size = Vector2(LEFT_W, 18)
	_left_col.add_child(pl)
	previewing_swatch = CustomiseParts.Swatch.new("common", 16.0)
	pl.add_child(previewing_swatch)
	previewing_label = Gilt.eyebrow("", 13, Gilt.PARCH, 2.5)
	previewing_label.name = "Text"
	pl.add_child(previewing_label)
	_build_borders()


## A rounded chip with an icon and an italic label (design "Tag EXTRA DECK").
func _chip(icon: String, text: String) -> Control:
	var p := PanelContainer.new()
	p.name = "ExtraDeck"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.051, 0.043, 0.039, 0.8)
	sb.border_color = Gilt.LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 11
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(0, 24)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := Gilt.icon_rect(icon, 13.0, Gilt.GOLD)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := Gilt.eyebrow(text.to_upper(), 13, Gilt.PARCH, 1.0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return p


func _build_borders() -> void:
	var top := 818.0
	var cap := Gilt.eyebrow("BORDER", 12, Gilt.MUTED, 3.0)
	cap.name = "BorderCaption"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.position = Vector2(LEFT_X, top)
	cap.size = Vector2(LEFT_W, 16)
	_left_col.add_child(cap)
	var rule := Control.new()
	rule.name = "BorderRule"
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.position = Vector2(LEFT_X, top)
	rule.size = Vector2(LEFT_W, 16)
	rule.draw.connect(func():
		var cw := cap.get_combined_minimum_size().x
		var cx := LEFT_W / 2.0
		var y := 8.0
		var c := Color(0.831, 0.686, 0.416, 0.45)
		GiltDraw.hline(rule, Vector2(cx - 196.0, y), Vector2(cx - cw / 2.0 - 14.0, y), Color(c, 0.0), c)
		GiltDraw.hline(rule, Vector2(cx + cw / 2.0 + 14.0, y), Vector2(cx + 196.0, y), c, Color(c, 0.0)))
	_left_col.add_child(rule)
	var gap := 8.0
	var w := 0.0
	var chips := []
	for b in CardCollection.BORDERS:
		var chip := CustomiseParts.BorderChip.new(String(b))
		chip.pressed.connect(choose_border.bind(String(b)))
		chips.append(chip)
		w += chip.custom_minimum_size.x
	w += gap * (chips.size() - 1)
	var x := LEFT_X + (LEFT_W - w) / 2.0
	for chip in chips:
		chip.position = Vector2(x, top + 26.0)
		chip.size = chip.custom_minimum_size
		_left_col.add_child(chip)
		border_chips[chip.border] = chip
		x += chip.custom_minimum_size.x + gap


func _build_collection() -> void:
	collection_panel = GiltPanel.new(PANEL_PAD)
	collection_panel.name = "Collection"
	collection_panel.fill = PANEL_FILL
	collection_panel.position = COLLECTION_RECT.position
	collection_panel.size = COLLECTION_RECT.size
	collection_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	stage.add_child(collection_panel)
	var body := Control.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	collection_panel.add_child(body)
	var bw := COLLECTION_RECT.size.x - PANEL_PAD.x - PANEL_PAD.z
	var bh := COLLECTION_RECT.size.y - PANEL_PAD.y - PANEL_PAD.w
	var title := Gilt.eyebrow("YOUR COLLECTION", 13, Gilt.GOLD, 4.0)
	title.name = "Title"
	title.position = Vector2.ZERO
	body.add_child(title)
	copies_label = Gilt.eyebrow("", 14, Gilt.MUTED, 1.0)
	copies_label.name = "Copies"
	copies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	copies_label.position = Vector2(bw - 300.0, 0)
	copies_label.size = Vector2(300, 18)
	body.add_child(copies_label)
	# The variant rows.
	var rows_w := bw - ACTIONS_W - 26.0
	var extra := is_extra()
	var tile := TILE_SMALL if extra else TILE_LARGE
	var keys_rows: Array = [CardCollection.FINISHES.map(func(f): return String(f))]
	if extra:
		keys_rows.append(CardCollection.ALT_RARITIES.map(func(r): return "alt_" + String(r)))
	var row_h := tile.y + CustomiseParts.VariantTile.LABEL_GAP + CustomiseParts.VariantTile.LABEL_H
	var cap_h := 24.0 if extra else 0.0
	var block_h := keys_rows.size() * (cap_h + row_h) + (keys_rows.size() - 1) * 14.0
	var top := 34.0
	var avail := bh - top
	var y := top + maxf(0.0, (avail - block_h) / 2.0) if not extra else top + 2.0
	for ri in keys_rows.size():
		if extra:
			var cap := Gilt.eyebrow("ORIGINAL ART" if ri == 0 else "ALT ART", 12, Gilt.MUTED, 3.0)
			cap.name = "RowCaption%d" % ri
			cap.position = Vector2(0, y)
			body.add_child(cap)
			y += cap_h
		var x := 0.0
		for k in keys_rows[ri]:
			var t := CustomiseParts.VariantTile.new(String(k))
			t.set_card_size(tile)
			t.position = Vector2(x, y)
			t.pressed.connect(_on_tile_pressed.bind(String(k)))
			body.add_child(t)
			tiles[String(k)] = t
			x += tile.x + TILE_GAP
		y += row_h + 14.0
	# The actions column.
	var ax := bw - ACTIONS_W
	var col := VBoxContainer.new()
	col.name = "Actions"
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.position = Vector2(ax, top + (24.0 if extra else 0.0))
	col.size = Vector2(ACTIONS_W, 0)
	body.add_child(col)
	odds_box = _odds_box()
	col.add_child(odds_box)
	var pr := CardCollection.prices()
	spin_button = CustomiseParts.PriceButton.new("SPIN", int(pr["spin"]), true)
	spin_button.name = "Spin"
	spin_button.pressed.connect(spin)
	col.add_child(spin_button)
	buy_button = CustomiseParts.PriceButton.new("BUY A COPY", CardCollection.buy_price(card_id), false)
	buy_button.name = "Buy"
	buy_button.pressed.connect(buy)
	col.add_child(buy_button)
	if not extra:
		# One row of larger tiles: the actions sit level with the tiles, centred on the same band.
		col.position.y = y - row_h - 14.0 + (row_h - col.get_combined_minimum_size().y) / 2.0


## The SPIN ODDS box (design "Odds"): a dark well with the finish chances and, for Extra Deck cards, the alt art bonus.
func _odds_box() -> Control:
	var p := PanelContainer.new()
	p.name = "Odds"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.051, 0.043, 0.039, 0.6)
	sb.border_color = Gilt.LINE_SOFT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(Gilt.eyebrow("SPIN ODDS", 12, Gilt.GOLD, 3.0))
	var o := CardCollection.odds()
	for f in CardCollection.FINISHES:
		v.add_child(_odds_row(CustomiseParts.Swatch.new(String(f), 13.0), String(CustomiseParts.FINISH_NAMES[f]),
			float(o.get(f, 0.0)), Gilt.IVORY, "Odds_" + String(f)))
	if is_extra():
		var sep := Control.new()
		sep.custom_minimum_size = Vector2(0, 1)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sep.draw.connect(func(): sep.draw_rect(Rect2(0, 0, sep.size.x, 1), Gilt.LINE_SOFT))
		v.add_child(sep)
		var pink := Color("f0c0e6")
		v.add_child(_odds_row(Gilt.icon_rect("image", 13.0, pink), "Alt art (bonus roll)", float(o.get("alt", 0.0)), pink,
			"Odds_alt"))
	return p


func _odds_row(icon: Control, text: String, chance: float, col: Color, nm: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.name = nm
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var l := Gilt.body(text, 15, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var pc := Gilt.heading(percent(chance), 14, col, 1.0, false)
	pc.name = "Pct"
	h.add_child(pc)
	return h


func _build_mastery() -> void:
	mastery_panel = GiltPanel.new(PANEL_PAD)
	mastery_panel.name = "Mastery"
	mastery_panel.fill = PANEL_FILL
	mastery_panel.position = MASTERY_RECT.position
	mastery_panel.size = MASTERY_RECT.size
	mastery_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	stage.add_child(mastery_panel)
	var body := Control.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	mastery_panel.add_child(body)
	var bw := MASTERY_RECT.size.x - PANEL_PAD.x - PANEL_PAD.z
	var head := HBoxContainer.new()
	head.name = "Head"
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2.ZERO
	head.size = Vector2(500, 26)
	body.add_child(head)
	var e := Gilt.eyebrow("CARD MASTERY", 13, Gilt.GOLD, 4.0)
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(e)
	tier_label = Gilt.heading("", 18, Gilt.IVORY, 1.0)
	tier_label.name = "Tier"
	tier_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tier_label)
	var counts := HBoxContainer.new()
	counts.name = "Counts"
	counts.alignment = BoxContainer.ALIGNMENT_END
	counts.add_theme_constant_override("separation", 22)
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counts.position = Vector2(bw - 400.0, 0)
	counts.size = Vector2(400, 26)
	body.add_child(counts)
	plays_label = _counter(counts, "cards-fan", "Plays")
	wins_label = _counter(counts, "trophy", "Wins")
	plays_word = counts.get_node("Plays/Word")
	wins_word = counts.get_node("Wins/Word")
	mastery_track = MasteryTrack.new()
	mastery_track.position = Vector2(0, 56)
	mastery_track.size = Vector2(bw, MasteryTrack.H)
	body.add_child(mastery_track)
	next_box = Control.new()
	next_box.name = "NextUnlock"
	next_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_box.position = Vector2(0, 222)
	next_box.size = Vector2(bw, 84)
	next_box.draw.connect(_draw_next_box)
	body.add_child(next_box)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.position = Vector2(20, 0)
	left.size = Vector2(236, next_box.size.y)
	next_box.add_child(left)
	next_eyebrow = Gilt.eyebrow("NEXT UNLOCK", 12, Gilt.GOLD, 2.5)
	left.add_child(next_eyebrow)
	next_title = Gilt.heading("", 19, Gilt.IVORY, 1.0)
	next_title.name = "Title"
	left.add_child(next_title)
	next_rows = VBoxContainer.new()
	next_rows.name = "Needs"
	next_rows.alignment = BoxContainer.ALIGNMENT_CENTER
	next_rows.add_theme_constant_override("separation", 10)
	next_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_rows.position = Vector2(272, 0)
	next_rows.size = Vector2(bw - 272.0 - 20.0, next_box.size.y)
	next_box.add_child(next_rows)


func _counter(row: HBoxContainer, icon: String, word: String) -> Label:
	var h := HBoxContainer.new()
	h.name = word
	h.add_theme_constant_override("separation", 7)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Gilt.icon_rect(icon, 15.0, Gilt.GOLD)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := Gilt.heading("0", 16, Gilt.IVORY, 2.0, false)
	v.name = "Value"
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var l := Gilt.eyebrow(word, 14, Gilt.MUTED, 1.0)
	l.name = "Word"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	row.add_child(h)
	return v


func _draw_next_box() -> void:
	var r := Rect2(Vector2.ZERO, next_box.size)
	GiltDraw.box(next_box, r, Color(0.118, 0.086, 0.055, 0.95), Color.TRANSPARENT, 4.0)
	# A warm wash from the right (design: -90deg #F0C06A1a -> transparent).
	var c0 := Color(0.941, 0.753, 0.416, 0.0)
	var c1 := Color(0.941, 0.753, 0.416, 0.1)
	next_box.draw_polygon(PackedVector2Array([r.position + Vector2(2, 2), Vector2(r.end.x - 2, 2), r.end - Vector2(2, 2),
		Vector2(2, r.end.y - 2)]), PackedColorArray([c0, c1, c1, c0]))
	GiltDraw.box(next_box, r, Color.TRANSPARENT, Gilt.GOLD, 4.0)


# ---------------------------------------------------------------------------------------------------- pure helpers

## "Mage · Physical · Fusion" (race, Type, category word), or the category alone for a Spell / Trap / Power.
static func sub_line(v: Dictionary) -> String:
	var parts := []
	for k in ["race", "type"]:
		var s := String(v.get(k, "")) if v.get(k) != null else ""
		if s != "":
			parts.append(s)
	parts.append(CollectionUi.category_word(v))
	return "  ·  ".join(parts)


## "50%" (whole percent; one decimal under 1 %).
static func percent(chance: float) -> String:
	var p := chance * 100.0
	if p > 0.0 and p < 1.0:
		return "%.1f%%" % p
	return "%d%%" % int(round(p))


## "4 copies owned", "1 copy owned", "No copies owned", or "Free" for a Basic Unit with no copies.
static func copies_text(n: int, free: bool) -> String:
	if n <= 0:
		return "Free" if free else "No copies owned"
	return "%d cop%s owned" % [n, "y" if n == 1 else "ies"]


## True for an Extra Deck card (Fusion / Arcane / Spirit): it has the ALT ART row and pill.
func is_extra() -> bool:
	return CardCollection.alt_allowed(card_id)


## Owned copies per variant key ({key: count}); a free card's Common counts as owned (count 0: unlimited).
func owned_counts() -> Dictionary:
	var out := {}
	for v in CardCollection.variants(card_id):
		out[String(v["key"])] = int(v["count"])
	return out


## True when variant `key` may be previewed (owned, or a free card's Common).
func is_owned(key: String) -> bool:
	var c := owned_counts()
	return c.has(key) and (int(c[key]) > 0 or CardCollection.is_free(card_id))


## The variant to show first: the rarest owned (alt art over the same look), Common when none is owned.
## `art` "original" / "alt" limits the choice to that art ("" any).
func best_key(art: String = "") -> String:
	var rank := {"common": 0.0, "foil": 1.0, "gilded": 2.0, "holo": 3.0, "alt_rare": 1.5, "alt_super": 2.5, "alt_ultra": 3.5}
	var best := ""
	for k in owned_counts():
		if not is_owned(k):
			continue
		if art == "alt" and not String(k).begins_with("alt_"):
			continue
		if art == "original" and String(k).begins_with("alt_"):
			continue
		if best == "" or float(rank.get(k, 0.0)) > float(rank.get(best, 0.0)):
			best = k
	if best == "":
		return "alt_rare" if art == "alt" else "common"
	return best


## The card view of variant `key` (CardCollection.view_keys) wearing the chosen border, or the standard frame
## (`with_border` false: the variant tiles show the finish alone, so a living Elemental border never spills over its
## neighbours; the preview and the border chooser show the border).
func view_of(key: String, with_border: bool = true) -> Dictionary:
	var v := _base_view.duplicate()
	var p := CardCollection.variant_parts(key)
	v.merge(CardCollection.view_keys(String(p["finish"]), String(p["art"]), String(p["alt_rarity"]),
		CardCollection.border_of(card_id) if with_border else "standard"), true)
	return v


## "PREVIEWING  ALT ART · SUPER" / "PREVIEWING  GILDED" (no art word for a card with one art).
func previewing_text() -> String:
	var nm := String(CustomiseParts.TILE_NAMES.get(preview_key, preview_key)).to_upper()
	if not is_extra():
		return "PREVIEWING  %s" % nm
	return "PREVIEWING  %s  ·  %s" % ["ALT ART" if preview_key.begins_with("alt_") else "ORIGINAL ART", nm]


# ----------------------------------------------------------------------------------------------------------- refresh

## Re-reads the collection, the gems and the mastery and redraws every part (no animation).
func refresh() -> void:
	var counts := owned_counts()
	var free := CardCollection.is_free(card_id)
	copies_label.text = copies_text(CardCollection.owned_count(card_id), free)
	for k in tiles:
		var t: CustomiseParts.VariantTile = tiles[k]
		var n := int(counts.get(k, 0))
		t.set_state(view_of(k, false), n, free and k == "common")
	if not is_owned(preview_key) and preview_key != "common":
		preview_key = best_key()
	_refresh_buttons()
	_refresh_borders()
	_refresh_toggle()
	_show_preview(false)
	_refresh_mastery()


func _refresh_buttons() -> void:
	_gem_rev = GemBank.revision
	spin_button.set_disabled_reason(CardCollection.spin_block_reason(card_id))
	buy_button.set_price(CardCollection.buy_price(card_id))   # a Unit's next copy costs more with every copy owned
	buy_button.set_disabled_reason(CardCollection.buy_block_reason(card_id))


func _refresh_borders() -> void:
	var unlocked := CardCollection.unlocked_borders(card_id)
	var worn := CardCollection.border_of(card_id)
	var art := CardArt.texture_for(_base_view)
	var el := CustomiseParts.elemental_color(card_id)
	for b in border_chips:
		var chip: CustomiseParts.BorderChip = border_chips[b]
		var tip := ""
		if not unlocked.has(b):
			var d := CustomiseParts.tier_of_reward("border_" + String(b))
			if not d.is_empty():
				tip = "Mastery tier %d\n%s" % [int(d["tier"]), CustomiseParts.tier_needs_text(d)]
		chip.set_state(art, el, unlocked.has(b), b == worn, tip)


func _refresh_toggle() -> void:
	if art_toggle == null:
		return
	var has_alt := best_key("alt") != "alt_rare" or is_owned("alt_rare")
	art_toggle.disabled_index = -1 if has_alt else 1
	art_toggle.disabled_tip = "" if has_alt else "No alt art copy yet"
	art_toggle.select(1 if preview_key.begins_with("alt_") else 0, true)


func _refresh_mastery() -> void:
	var m := CardCollection.mastery(card_id)
	var n := CardCollection.tiers().size()
	tier_label.text = "Tier %d of %d" % [int(m["tier"]), n]
	plays_label.text = str(int(m["plays"]))
	wins_label.text = str(int(m["wins"]))
	plays_word.text = "Play" if int(m["plays"]) == 1 else "Plays"
	wins_word.text = "Win" if int(m["wins"]) == 1 else "Wins"
	mastery_track.setup(card_id)
	for c in next_rows.get_children():
		next_rows.remove_child(c)
		c.queue_free()
	_bars.clear()
	var nx: Dictionary = m.get("next", {})
	if nx.is_empty():
		next_eyebrow.text = "CARD MASTERY"
		next_title.text = "Mastered"
		return
	next_eyebrow.text = "NEXT UNLOCK"
	next_title.text = String(nx.get("label", ""))
	if String(nx.get("reward", "")) == MasteryTrack.PLACEHOLDER:
		next_eyebrow.text = "NEXT UNLOCK  ·  SOON"
	for need in nx.get("needs", []):
		var row := HBoxContainer.new()
		row.name = "Need_" + String(need.get("what", ""))
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Gilt.body(String(need.get("label", "")), 15, Gilt.PARCH)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var bar := CustomiseParts.Bar.new(220.0, 6.0)
		var have := int(need.get("have", 0))
		var want := maxi(1, int(need.get("need", 1)))
		bar.k = float(have) / float(want)
		bar.set_meta("k", bar.k)
		row.add_child(bar)
		_bars.append(bar)
		var val := Gilt.body("%d / %d" % [have, want], 15, Gilt.GOLD_L)
		val.name = "Value"
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.custom_minimum_size.x = 62
		row.add_child(val)
		next_rows.add_child(row)


## Puts the previewed variant on the big card; `animate` turns it over to the new look (a quick flip).
func _show_preview(animate: bool) -> void:
	for k in tiles:
		var t: CustomiseParts.VariantTile = tiles[k]
		t.selected = k == preview_key and t.owned
	previewing_label.text = previewing_text()
	previewing_swatch.finish = CustomiseParts.look_of(preview_key)
	if not animate or UIStyle.reduce_motion or not is_inside_tree():
		_set_preview_view()
		return
	if _flip_tw != null and _flip_tw.is_valid():
		_flip_tw.kill()
	preview.pivot_offset = CARD_SIZE / 2.0
	_flip_tw = create_tween()
	_flip_tw.tween_property(preview, "scale:x", 0.0, UIStyle.dur(0.12)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip_tw.tween_callback(_set_preview_view)
	_flip_tw.tween_property(preview, "scale:x", 1.0, UIStyle.dur(0.16)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_preview_view() -> void:
	var v := view_of(preview_key)
	v["face_up"] = true
	preview.setup(v, "big")
	preview.flip_on_hover = false
	GameUi.resize_card(preview, CARD_SIZE)
	preview.position = Vector2((PEDESTAL.size.x - CARD_SIZE.x) / 2.0, CARD_TOP)


# ------------------------------------------------------------------------------------------------------------ actions

## Previews variant `key` when it is owned (the tile's click); a click on an unowned tile is refused.
func preview_variant(key: String) -> bool:
	if not tiles.has(key) or not is_owned(key):
		return false
	if key == preview_key:
		return true
	preview_key = key
	if art_toggle != null:
		art_toggle.select(1 if key.begins_with("alt_") else 0)
	_show_preview(true)
	return true


func _on_tile_pressed(key: String) -> void:
	if preview_variant(key):
		Sfx.play("customise_select")
	else:
		Sfx.play("deny")
		(tiles[key] as CustomiseParts.VariantTile).wiggle()


func _on_art_chosen(i: int) -> void:
	preview_variant(best_key("alt" if i == 1 else "original"))


## Equips border `b` (an unlocked one): saved at once, the chip pops and the preview re-frames with a flash and a ring
## of sparks. A locked border is refused (deny, the chip shakes). Returns true when `b` is now worn.
func choose_border(b: String) -> bool:
	var chip: CustomiseParts.BorderChip = border_chips.get(b)
	if not CardCollection.unlocked_borders(card_id).has(b):
		Sfx.play("deny")
		if chip != null:
			chip.wiggle()
		return false
	if CardCollection.border_of(card_id) == b:
		return true
	_local = true
	var ok := CardCollection.set_border(card_id, b)
	_local = false
	if not ok:
		Sfx.play("deny")
		return false
	Sfx.play("border_equip")
	_refresh_borders()
	if chip != null:
		chip.pop()
	_set_preview_view()
	_frame_flash(b)
	return true


func _frame_flash(b: String) -> void:
	_flash_col = CustomiseParts.elemental_color(card_id) if b == "elemental" \
		else (CustomiseParts.METAL[b][1] if CustomiseParts.METAL.has(b) else Gilt.GOLD_L)
	var tw := create_tween()
	tw.tween_method(func(k: float): _flash_k = k; pedestal.queue_redraw(), 1.0, 0.0, UIStyle.dur(0.6)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not UIStyle.reduce_motion:
		preview.pivot_offset = CARD_SIZE / 2.0
		var pt := create_tween()
		pt.tween_property(preview, "scale", Vector2.ONE * 1.035, UIStyle.dur(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pt.tween_property(preview, "scale", Vector2.ONE, UIStyle.dur(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var c := preview.position + CARD_SIZE / 2.0
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			sparkles.burst(c + corner * CARD_SIZE / 2.0, 6, 40.0, _flash_col)


## Buys a Common copy (CardCollection.buy_copy): the gems are spent at once, the Common tile swells with a flash and its
## count ticks up, the gem count counts down. Refused (deny) when buy_block_reason says no; short of gems, with
## GemShortDialog. Returns the copy ({}).
func buy() -> Dictionary:
	var why := CardCollection.buy_block_reason(card_id)
	if GemShortDialog.offer_if_short(why, self):   # owner, 14 Dec 2026, #13: offer the gem shop
		return {}
	if why != "":
		Sfx.play("deny")
		return {}
	var before := GemBank.total()
	var from := int(owned_counts().get("common", 0))
	_local = true
	var c := CardCollection.buy_copy(card_id)
	_local = false
	if c.is_empty():
		Sfx.play("deny")
		return {}
	Sfx.play("card_buy")
	_gained([c], before, {"common": from})
	return c


## SPIN: opens the spin screen (it spends and plays the spin; `finished` brings back the last copy won). Without the
## spin screen the spin is made here and shown like a purchase.
func spin() -> void:
	if spin_open():
		Sfx.play("deny")
		return
	var why := CardCollection.spin_block_reason(card_id)
	if GemShortDialog.offer_if_short(why, self):   # owner, 14 Dec 2026, #13: offer the gem shop
		return
	if why != "":
		Sfx.play("deny")
		return
	var before := GemBank.total()
	var counts := owned_counts()
	var scr: Script = load(SPIN_SCREEN_PATH) if ResourceLoader.exists(SPIN_SCREEN_PATH) else null
	if scr != null:
		_spin_gems_before = before
		var s: Variant = scr.call("open", self, card_id)
		if s is Control:
			spin_screen = s
			var counts_before := counts
			(s as Control).connect("finished", func(_copy: Dictionary):
				var won: Array = (s as Object).get("copies") if (s as Object).get("copies") is Array else [_copy]
				spin_screen = null
				_gained(won.filter(func(x): return x is Dictionary and not (x as Dictionary).is_empty()), _spin_gems_before,
					counts_before, true))
		return
	_local = true
	var c := CardCollection.spin(card_id)
	_local = false
	if c.is_empty():
		Sfx.play("deny")
		return
	Sfx.play("reward_reveal")
	_gained([c], before, counts, true)


## True while the spin screen is open over this screen.
func spin_open() -> bool:
	return spin_screen != null and is_instance_valid(spin_screen) and not spin_screen.is_queued_for_deletion()


## After copies were gained (bought or spun): refresh, the gem count counts down from `gems_before`, each gained
## variant's tile pulses from its old count (`from_counts`), and a spin previews the last copy won.
func _gained(copies: Array, gems_before: int, from_counts: Dictionary, show_last: bool = false) -> void:
	if show_last and not copies.is_empty():
		var last: Dictionary = copies[copies.size() - 1]
		preview_key = CardCollection.variant_key(String(last.get("finish", "common")), String(last.get("art", "original")),
			String(last.get("alt_rarity", "")))
	refresh()
	var gc := header.find_child("Gems", true, false)
	if gc != null and gc.has_method("count_from"):
		gc.call("count_from", gems_before)
	var keys := {}
	for c in copies:
		keys[CardCollection.variant_key(String(c.get("finish", "common")), String(c.get("art", "original")),
			String(c.get("alt_rarity", "")))] = true
	for k in keys:
		var t: CustomiseParts.VariantTile = tiles.get(k)
		if t == null:
			continue
		t.pulse(int(from_counts.get(k, 0)))
		var at: Vector2 = stage.get_global_transform().affine_inverse() * t.get_global_rect().get_center()
		fx.burst(at, 12, 64.0)
	_pop_label(copies_label)


func _pop_label(l: Label) -> void:
	if UIStyle.reduce_motion:
		return
	l.pivot_offset = l.size / 2.0
	l.add_theme_color_override("font_color", Gilt.GOLD_L)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 1.12, UIStyle.dur(0.12))
	tw.tween_property(l, "scale", Vector2.ONE, UIStyle.dur(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): l.add_theme_color_override("font_color", Gilt.MUTED))


func _on_collection_changed() -> void:
	if _local or _leaving or spin_open() or not is_inside_tree():
		return
	refresh()


# ------------------------------------------------------------------------------------------------------- navigation

## Back to the card list: fades out and frees itself (`closed` at once). Idempotent.
func close() -> void:
	if _leaving:
		return
	_leaving = true
	Sfx.play("back")
	if CardCollection.events().changed.is_connected(_on_collection_changed):
		CardCollection.events().changed.disconnect(_on_collection_changed)
	closed.emit()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not is_inside_tree():
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.18)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _exit_tree() -> void:
	if CardCollection.events().changed.is_connected(_on_collection_changed):
		CardCollection.events().changed.disconnect(_on_collection_changed)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or spin_open() or not is_visible_in_tree():
		return
	var ke := event as InputEventKey
	var esc := ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE
	if esc or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# -------------------------------------------------------------------------------------------------------- animation

func _process(dt: float) -> void:
	_t += dt
	if GemBank.revision != _gem_rev:
		_refresh_buttons()
	if not UIStyle.reduce_motion and preview != null and (_flip_tw == null or not _flip_tw.is_running()):
		preview.position.y = CARD_TOP + sin(_t * TAU / FLOAT_PERIOD) * FLOAT_PX
	if pedestal != null:
		pedestal.queue_redraw()


func _draw_pedestal() -> void:
	var br := 1.0 if UIStyle.reduce_motion else 0.85 + 0.15 * sin(_t * TAU / 5.0)
	# Pedestal glow and base (design "Pedestal Glow" / "Pedestal Base").
	_radial(pedestal, Rect2(50, 10, 400, 490), Color(0.953, 0.788, 0.353, 0.25 * br))
	_radial(pedestal, Rect2(90, CARD_TOP + CARD_SIZE.y - 28.0, 320, 56), Color(0.953, 0.788, 0.353, 0.33 * br))
	if preview == null:
		return
	var r := Rect2(preview.position, CARD_SIZE)
	var rad := GiltCardFace.radius_for(CARD_SIZE.x)
	GiltDraw.shadow(pedestal, r, Color(0, 0, 0, 0.8), 30.0, 16.0, rad)
	GiltDraw.shadow(pedestal, r, Color(0.953, 0.788, 0.353, 0.45 * br), 26.0, 0.0, rad)
	if _flash_k > 0.0:
		var g := r.grow(4.0 + 18.0 * (1.0 - _flash_k))
		GiltDraw.box(pedestal, g, Color.TRANSPARENT, Color(_flash_col, _flash_k), rad + 4.0, 2.0)
		GiltDraw.shadow(pedestal, r, Color(_flash_col, 0.7 * _flash_k), 30.0, 0.0, rad)


static func _radial(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var n := 40
	var ctr := r.get_center()
	for k in 6:
		var s := 1.0 - k * 0.16
		var pts := PackedVector2Array()
		for i in n:
			var a := TAU * float(i) / float(n)
			pts.append(ctr + Vector2(cos(a) * r.size.x / 2.0 * s, sin(a) * r.size.y / 2.0 * s))
		ci.draw_colored_polygon(pts, Color(c, c.a * 0.2))


## Panels rise in one after another, the tiles and border chips stagger in, the mastery track fills and the bars grow.
func _intro() -> void:
	Sfx.play("panel_open")
	if UIStyle.reduce_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.motion("reduced"))
		return
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.18))
	var blocks := [[_left_col, 0.04], [collection_panel, 0.1], [mastery_panel, 0.16]]
	for bd in blocks:
		var c: Control = bd[0]
		var y0 := c.position.y
		c.position.y = y0 + RISE_PX
		c.modulate.a = 0.0
		tw.tween_property(c, "position:y", y0, UIStyle.dur(0.45)).set_delay(UIStyle.dur(bd[1])) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.3)).set_delay(UIStyle.dur(bd[1]))
	var i := 0
	for k in CardCollection.variant_order():
		var t: CustomiseParts.VariantTile = tiles.get(k)
		if t == null:
			continue
		t.modulate.a = 0.0
		t.holder.scale = Vector2.ONE * 0.9
		var d := UIStyle.dur(0.2 + 0.05 * i)
		tw.tween_property(t, "modulate:a", 1.0, UIStyle.dur(0.25)).set_delay(d)
		tw.tween_property(t.holder, "scale", Vector2.ONE, UIStyle.dur(0.35)).set_delay(d).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		i += 1
	var j := 0
	for b in CardCollection.BORDERS:
		var chip: Control = border_chips.get(b)
		if chip == null:
			continue
		chip.modulate.a = 0.0
		tw.tween_property(chip, "modulate:a", 1.0, UIStyle.dur(0.25)).set_delay(UIStyle.dur(0.3 + 0.045 * j))
		j += 1
	mastery_track.play_fill(UIStyle.dur(0.45))
	for bar in _bars:
		var b2: CustomiseParts.Bar = bar
		var k2: float = b2.get_meta("k", b2.k)
		b2.k = 0.0
		tw.tween_property(b2, "k", k2, UIStyle.dur(0.6)).set_delay(UIStyle.dur(0.55)).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)


## Shrinks `l`'s font from `px` until its text fits `w` (not below `min_px`).
static func _fit_label(l: Label, w: float, px: int, min_px: int) -> void:
	var f := l.get_theme_font("font")
	var s := px
	while s > min_px and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > w:
		s -= 1
	l.add_theme_font_size_override("font_size", s)
