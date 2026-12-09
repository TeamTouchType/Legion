class_name CardFilterMenu
extends BaseButton
## The collection grids' Filters button and its popup (owner feedback D4, 6 Dec 2026): one 40 px Gilt box
## (the filter icon and "Filters") beside the search field. While any filter is away from its default the
## box turns gold and a small gold badge counts the filters in use. A click opens a small Gilt popup under
## it holding every filter as a graphic, no words: the Type glyphs, the race glyphs, the category glyphs,
## the cost gems, and (for a browser that lists them) the Transformed / Disabled marks.
## Owner DL2 (7 Dec 2026): the race glyphs have no pennant and the Type glyphs no ring (CardIcons.race /
## .type); the categories are their glyphs without the card border (CardIcons.category). Each icon names
## itself on hover: owner, 9 Dec 2026, batch 4 ("the tooltip on the icon in the filters should appear
## immediately, no delay"): the name shows the moment the pointer is on the icon (Popover.show_tip: the house
## tooltip panel, centred over the icon), not after the engine's tooltip delay, which Godot only sets
## project-wide. Batch 4 also moved Clear filters out of the popup to the filter row (ClearButton, built by
## CardBrowser where Sort was).
## Owner B7 (7 Dec 2026, second list): a section at rest (nothing lit: no filter) shows every option
## un-greyed, in full colour, with no gold underline. Lighting one greys the other options of that section
## (only that section); lighting more adds them (lit: full colour on a soft bloom with the gold underline and
## diamond); unlighting the last lit one un-greys the whole section again. Every change (lit, greyed, hover)
## eases (UIStyle.dur, none under Reduce motion). The same popup serves every browser: the Collection, the
## deck builder and the Add a card reward. The Transformed / Disabled marks are on / off switches, not a
## narrowing section: off is greyed, as before.
## Owner B1 (7 Dec 2026, second list): the cost gems are 0 to 4 (no "4+") and the Fusion gem (the card's
## Fusion cost gem art, no number); an Arcane or Spirit card counts as its cost number (CardBrowser.cost_matches).
##
## It drives the browser's CardBrowser.MultiFilter models (which keep the filter state and API):
##   Type, race, category and cost light to narrow: none lit = every value (the model all ticked), lit =
##   exactly those. Owner G4 (7 Dec 2026): filters of different groups combine with AND (Fire + Warrior =
##   the Fire Warriors only); several values lit in one group combine with OR (Fire + Water = the cards
##   that are Fire or Water: a card has one Type, so AND there would always be empty). The Transformed /
##   Disabled marks show the model's ticks directly (Transformed lit and Disabled unlit by default).
## clear() puts every model back on its defaults (not the search or the sort). A click outside the popup or
## Esc closes it.
## Owner D1 (7 Dec 2026, third list): a narrowing section whose model's defaults leave values out (the
## collection grids' categories start without Basic Units, CardBrowser.hide_basics) narrows within its defaults
## as above, and each value outside them is a switch: unlit and greyed by default (those cards hidden), lit to
## list them as well. So at rest the Basic toggle is greyed and the others are in full colour; lighting Basic
## brings the Basic Units back beside every other category.

## The player lit, unlit or cleared something (the models are already updated).
signal changed
## The popup opened (true) or closed (false).
signal popup_toggled(open: bool)

const LABEL := "Filters"
## The filter row's Clear button (ClearButton, batch 4).
const CLEAR_TEXT := "Clear filters"
## The button's height (the filter row's 40 px boxes).
const H := 40.0
## The categories the popup offers, in card order ("extra" is a reward group, no card's category).
const CATEGORY_ORDER := ["basic_unit", "unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]
# The category glyphs are CardIcons.category() (one source: CardIcons.CATEGORY_GLYPH).

## Gap between the popup and the button.
const DROP := 8.0
## Gap between the glyph toggles of a row.
const GLYPH_GAP := 10

## Type name -> its glyph toggle (FilterToggle); the cost gems in CardBrowser.COST_CHIPS order.
var type_chips: Dictionary = {}
var cost_chips: Array = []
## Race name -> glyph toggle; category key -> glyph toggle; SPECIAL_* -> mark toggle.
var race_toggles: Dictionary = {}
var category_toggles: Dictionary = {}
var special_toggles: Dictionary = {}
## The popup: a full-screen click catcher (top level, over the page) holding the panel.
var popover: Popover

## [{key, filter: MultiFilter, direct: bool, items: [[toggle, values]]}] in popup order.
var _groups: Array = []
var _hover := false
var _syncing := false


## `models`: the browser's MultiFilters by key ("type", "race", "category", "cost", optional "special").
func _init(models: Dictionary = {}) -> void:
	name = "FilterMenu"
	custom_minimum_size = Vector2(_button_width(), H)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = ""
	pressed.connect(func(): set_open(not is_open()))
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	popover = Popover.new()
	popover.closed.connect(func():
		queue_redraw()
		popup_toggled.emit(false))
	add_child(popover, false, Node.INTERNAL_MODE_BACK)
	_build(models)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			set_open(false))


func _exit_tree() -> void:
	set_open(false)


# ------------------------------------------------------------------ build

func _build(models: Dictionary) -> void:
	var v := popover.content
	if models.has("type"):
		var row := _row("Types", GLYPH_GAP)
		var items := []
		for t in CardBrowser.TYPE_ORDER:
			var chip := FilterToggle.new("type", String(t))
			chip.name = "Type%s" % String(t)
			chip.tip = String(t)
			type_chips[String(t)] = chip
			row.add_child(chip)
			items.append([chip, [String(t)]])
		_add_group("type", models["type"], items, false)
		v.add_child(row)
	if models.has("race"):
		v.add_child(_rule())
		var row := _row("Races", GLYPH_GAP)
		var items := []
		for r in CardDB.RACES:
			var t := FilterToggle.new("race", String(r))
			t.name = "Race%s" % String(r)
			t.tip = String(r)
			race_toggles[String(r)] = t
			row.add_child(t)
			items.append([t, [String(r)]])
		_add_group("race", models["race"], items, false)
		v.add_child(row)
	if models.has("category"):
		v.add_child(_rule())
		var row := _row("Categories", GLYPH_GAP)
		var items := []
		for k in CATEGORY_ORDER:
			var t := FilterToggle.new("category", String(k))
			t.name = "Category_%s" % String(k)
			t.tip = String(UIStyle.CATEGORY_NAMES.get(k, k))
			category_toggles[String(k)] = t
			row.add_child(t)
			items.append([t, [String(k)]])
		_add_group("category", models["category"], items, false)
		v.add_child(row)
	if models.has("cost") or models.has("special"):
		v.add_child(_rule())
		var row := _row("Costs", 18)
		if models.has("cost"):
			var gems := HBoxContainer.new()
			gems.name = "CostGems"
			gems.add_theme_constant_override("separation", 4)
			gems.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var items := []
			for cc in CardBrowser.COST_CHIPS:
				var chip := FilterToggle.new("cost", String(cc[0]))
				chip.name = "Cost%s" % String(cc[0])
				chip.tip = String(cc[0]) if chip.is_fusion_gem() else "Cost %s" % String(cc[0])
				chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				cost_chips.append(chip)
				gems.add_child(chip)
				items.append([chip, Array(cc[1])])
			_add_group("cost", models["cost"], items, false)
			row.add_child(gems)
		if models.has("special"):
			if models.has("cost"):
				var sep := ColorRect.new()
				sep.color = Gilt.LINE_SOFT
				sep.custom_minimum_size = Vector2(1, 26)
				sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(sep)
			var marks := HBoxContainer.new()
			marks.name = "Marks"
			marks.add_theme_constant_override("separation", GLYPH_GAP)
			marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var items := []
			for o in [[CardBrowser.SPECIAL_TRANSFORMED, "Transformed"], [CardBrowser.SPECIAL_DISABLED, "Disabled"]]:
				var t := FilterToggle.new("special", String(o[0]))
				t.name = String(o[1])
				t.tip = String(o[1])
				special_toggles[String(o[0])] = t
				marks.add_child(t)
				items.append([t, [String(o[0])]])
			_add_group("special", models["special"], items, true)
			row.add_child(marks)
		v.add_child(row)
	sync()


func _add_group(key: String, f: CardBrowser.MultiFilter, items: Array, direct: bool) -> void:
	_groups.append({"key": key, "filter": f, "direct": direct, "items": items})
	for it in items:
		var b := it[0] as BaseButton
		b.toggled.connect(func(_on): _on_toggled(key))
		# Batch 4: the icon's name at once on hover (no engine tooltip, whose delay is project-wide).
		b.mouse_entered.connect(func(): popover.show_tip(b, String(b.get("tip"))))
		b.mouse_exited.connect(func(): popover.hide_tip(b))


func _row(n: String, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = n
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _rule() -> Control:
	var r := FadeRule.new()
	r.custom_minimum_size = Vector2(0, 1)
	return r


# ------------------------------------------------------------------ state

## Opens or closes the popup.
func set_open(on: bool) -> void:
	if popover == null or on == is_open():
		return
	if on:
		if not is_inside_tree():
			return
		sync()
		popover.open_under(self)
		popup_toggled.emit(true)
	else:
		popover.close()
	queue_redraw()


## True while the popup is open.
func is_open() -> bool:
	return popover != null and popover.is_open()


## The icon name the instant tip shows, or "" while it is hidden (tests, dev drivers).
func shown_tip() -> String:
	return popover.shown_tip() if popover != null else ""


## Re-reads the models (call after any change made in code).
func sync() -> void:
	_syncing = true
	for g in _groups:
		var f: CardBrowser.MultiFilter = g["filter"]
		var vals := f.values()
		var direct := bool(g["direct"])
		var rest := _defaults_ticked(f)
		# B7: a narrowing section at rest (every default value ticked: no filter) greys nothing; once it narrows,
		# its unlit options grey. The marks are switches: an unlit mark is always greyed. D1: so is a value
		# outside the defaults (Basic Units in the collection grids).
		for it in g["items"]:
			var switch := direct or not _in_defaults(f, it[1])
			var active := switch or not rest
			var on := true
			if not switch and rest:
				on = false
			else:
				for val in it[1]:
					if not vals.has(String(val)):
						on = false
			var b: BaseButton = it[0]
			var moved := false
			if b.button_pressed != on:
				b.set_pressed_no_signal(on)
				moved = true
			if b is FilterToggle and (b as FilterToggle).section_active != active:
				(b as FilterToggle).section_active = active
				moved = true
			if moved:
				if b is FilterToggle:
					(b as FilterToggle)._ease()   # set in code: no toggled signal, ease to the new state
				b.queue_redraw()
	_syncing = false
	queue_redraw()


## Number of filters away from their default ticks (the badge's count).
func active_count() -> int:
	var n := 0
	for g in _groups:
		if not _at_default(g["filter"]):
			n += 1
	return n


## True when every default value of `f` is ticked (a narrowing section at rest; more may be ticked).
static func _defaults_ticked(f: CardBrowser.MultiFilter) -> bool:
	var vals := f.values()
	for v in f.defaults:
		if not vals.has(String(v)):
			return false
	return true


## True when every value of `vals` is one of `f`'s defaults (D1: the others are switches).
static func _in_defaults(f: CardBrowser.MultiFilter, vals: Array) -> bool:
	for v in vals:
		if not f.defaults.has(String(v)):
			return false
	return true


static func _at_default(f: CardBrowser.MultiFilter) -> bool:
	var a := f.values()
	var b := f.defaults.duplicate()
	a.sort()
	b.sort()
	return a == b


## Every model back on its defaults (not the search or the sort; CardBrowser.clear_filters clears the
## search too); emits `changed`.
func clear() -> void:
	for g in _groups:
		(g["filter"] as CardBrowser.MultiFilter).reset()
	sync()
	changed.emit()


## The toggle that lights `value` of filter `key` (tests and dev drivers press it), or null.
func toggle_for(key: String, value: String) -> BaseButton:
	for g in _groups:
		if g["key"] != key:
			continue
		for it in g["items"]:
			if (it[1] as Array).has(value):
				return it[0]
	return null


## A toggle of group `key` changed: lit toggles -> the model (none of its defaults lit = all its defaults for a
## narrowing group, plus any lit switch outside them, D1; the marks map one to one).
func _on_toggled(key: String) -> void:
	if _syncing:
		return
	for g in _groups:
		if g["key"] != key:
			continue
		var f: CardBrowser.MultiFilter = g["filter"]
		if bool(g["direct"]):
			var lit := []
			for it in g["items"]:
				if (it[0] as BaseButton).button_pressed:
					lit.append_array(it[1])
			f.set_values(lit)
			continue
		var core := []
		var extra := []
		for it in g["items"]:
			if (it[0] as BaseButton).button_pressed:
				(core if _in_defaults(f, it[1]) else extra).append_array(it[1])
		if core.is_empty():
			core = f.defaults.duplicate()
		f.set_values(core + extra)
	sync()
	changed.emit()


# ------------------------------------------------------------------ the button

static func _button_width() -> float:
	var f: Font = Gilt.label_font(0.5)
	return ceilf(14.0 + 16.0 + 9.0 + f.get_string_size(LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var on := active_count() > 0
	var hot := _hover or is_open()
	if on:
		GiltDraw.shadow(self, r, Color(Gilt.GOLD, 0.22), 10.0, 0.0, 3.0)
	var edge := Gilt.LINE
	if on:
		edge = Color(Gilt.GOLD_HI, 0.85 if hot else 0.7)
	elif hot:
		edge = Color(Gilt.GOLD_HI, 0.85)
	var fill := Color(0.043, 0.035, 0.031, 0.7)
	GiltDraw.box(self, r, fill, edge, 3.0)
	if on:
		GiltDraw.box(self, r.grow(-1.0), Color(Gilt.GOLD, 0.07), Color.TRANSPARENT, 2.0)
	var col := Gilt.GOLD_L if (on or hot) else Gilt.GOLD
	var ic := Gilt.icon("filter")
	if ic != null:
		draw_texture_rect(ic, Rect2(Vector2(14, (size.y - 16.0) / 2.0), Vector2(16, 16)), false, col)
	var f: Font = Gilt.label_font(0.5)
	var fs := 16
	var asc := f.get_ascent(fs)
	var y := (size.y - (asc + f.get_descent(fs))) / 2.0 + asc
	draw_string(f, Vector2(14 + 16 + 9, y), LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gilt.GOLD_L if on else Gilt.PARCH)
	if on:
		_draw_badge(Vector2(size.x - 1.0, 1.0), active_count())


## The count badge: a small gold disc with the count in dark Cinzel, on the box's top-right corner.
func _draw_badge(c: Vector2, n: int) -> void:
	var rad := 9.0
	draw_circle(c + Vector2(0, 1.5), rad + 1.0, Color(0, 0, 0, 0.55), true, -1.0, true)
	draw_circle(c, rad, Gilt.GOLD_GRAD[1], true, -1.0, true)
	draw_circle(c + Vector2(0, -2.0), rad - 3.0, Color(Gilt.GOLD_GRAD[0], 0.45), true, -1.0, true)
	draw_arc(c, rad, 0.0, TAU, 32, Gilt.GOLD_L, 1.0, true)
	var f := Gilt.heading_font(0.0, 700)
	GiltDraw.text_centered(self, f, Rect2(c - Vector2(rad, rad + 0.5), Vector2(rad, rad) * 2.0), str(n), 11,
		Color(0.169, 0.102, 0.016), 0.0)


# ------------------------------------------------------------------ pieces

## One graphical filter toggle of the popup (owner DL2, 7 Dec 2026): a bare glyph in a 36 px cell, no
## pennant, ring or frame: "type" (CardIcons.type: the Type glyph in its colours), "race" (CardIcons.race: the
## ivory race glyph), "category" (CardIcons.category: the category glyph in its colour) or "special" (the
## Transform blossom's refresh glyph, or the ember ban sign for Disabled), and "cost" (the card's gold cost gem
## with the cost on it, `value` its label: "0" ... "4"; or, for CardBrowser.FUSION_COST, the card's Fusion
## swirl gem with no number). Owner B7: at rest (its section not narrowing) full colour, no underline; greyed
## (its section narrows and it is not lit): dim and grey. Hover: brighter, a touch larger. Lit: full colour on
## a soft bloom of the glyph's colour, with a short gold tick and diamond under it. The lit, greyed and hover
## states ease in and out (`lit_t`, `grey_t`, `hover_t`).
class FilterToggle extends BaseButton:
	const CELL := Vector2(36, 40)
	## Glyph side (px) per style: the line-drawn category and mark glyphs read larger than the filled ones.
	const GLYPH := {"type": 26.0, "race": 25.0, "category": 24.0, "special": 22.0}
	## A cost toggle's gem (the card's gold cost gem, 30 x 35 like the old chip) in a narrower cell.
	const GEM := Vector2(28, 32.7)
	const GEM_CELL := Vector2(32, 40)
	## The Fusion gem's side (px): the round swirl reads as large as the hex gems beside it.
	const FUSION_GEM := 31.0
	## Seconds the lit / hover easing takes (before UIStyle.dur); greying fades a little slower.
	const EASE := 0.16
	const GREY_EASE := 0.22

	var style := "race"
	var value := ""
	## The name shown over the icon on hover (the menu's instant tip, batch 4); no engine tooltip_text.
	var tip := ""
	## True while its section narrows (something lit in it) or it is a mark (a switch): unlit then = greyed.
	## Set by the menu (CardFilterMenu.sync).
	var section_active := false
	## 0 = unlit, 1 = lit (eased); 0 = un-greyed, 1 = greyed (eased); 0 = rest, 1 = hovered (eased).
	var lit_t := 0.0
	var grey_t := 0.0
	var hover_t := 0.0
	var _tw: Tween

	func _init(p_style: String, p_value: String) -> void:
		style = p_style
		value = p_value
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = GEM_CELL if style == "cost" else CELL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggled.connect(func(_on): _ease())
		mouse_entered.connect(_ease)
		mouse_exited.connect(_ease)

	## True for the Fusion cost gem (owner B1).
	func is_fusion_gem() -> bool:
		return style == "cost" and value == CardBrowser.FUSION_COST

	## True when it shows greyed: its section narrows and it is not lit (owner B7).
	func greyed() -> bool:
		return section_active and not button_pressed

	## The glyph texture of this toggle.
	func glyph() -> Texture2D:
		match style:
			"type": return CardIcons.type(value)
			"race": return CardIcons.race(value)
			"category": return CardIcons.category(value)
			"cost": return Gilt.part("cost_gem_fusion" if is_fusion_gem() else "cost_gem")
		return Gilt.icon("refresh-cw" if value == CardBrowser.SPECIAL_TRANSFORMED else "ban")

	## The colour of the bloom behind a lit glyph (and a special glyph's tint).
	func accent() -> Color:
		match style:
			"type": return Gilt.type_color(value)
			"category": return Gilt.category_color(value)
			"special": return TransformGlyph.COLOR if value == CardBrowser.SPECIAL_TRANSFORMED else Gilt.BAD
		return Gilt.GOLD

	## Eases lit_t / grey_t / hover_t towards the button's state (at once under Reduce motion or out of the tree).
	func _ease() -> void:
		var lt := 1.0 if button_pressed else 0.0
		var gt := 1.0 if greyed() else 0.0
		if not is_inside_tree() and lit_t == lt and grey_t == gt:
			return
		var ht := 1.0 if is_hovered() else 0.0
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			lit_t = lt
			grey_t = gt
			hover_t = ht
			queue_redraw()
			return
		_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(v: float): lit_t = v; queue_redraw(), lit_t, lt, UIStyle.dur(EASE))
		_tw.tween_method(func(v: float): grey_t = v; queue_redraw(), grey_t, gt, UIStyle.dur(GREY_EASE)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_method(func(v: float): hover_t = v; queue_redraw(), hover_t, ht, UIStyle.dur(EASE * 0.8))

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y / 2.0 - 3.0)
		var col := accent()
		# The bloom: soft rings of the accent, then a faint gold core, behind a lit glyph.
		if lit_t > 0.001:
			var bc := col.lerp(Gilt.GOLD, 0.3)
			for i in 8:
				var k := 1.0 - float(i) / 8.0
				draw_circle(c, 5.0 + i * 2.4, Color(bc, 0.09 * k * lit_t), true, -1.0, true)
			draw_circle(c, 8.0, Color(Gilt.GOLD_L, 0.07 * lit_t), true, -1.0, true)
		var g := glyph()
		# B7: un-greyed at rest (near full strength, full on hover); greyed: dim, a hover lifts it part way.
		var a := lerpf(lerpf(0.9, 1.0, hover_t), lerpf(0.42, 0.78, hover_t), grey_t)
		a = lerpf(a, 1.0, lit_t)
		var grey := 0.55 * grey_t * (1.0 - 0.6 * hover_t) * (1.0 - lit_t)
		var mod := Color(1, 1, 1, a).lerp(Color(0.62, 0.6, 0.57, a), grey)
		if g != null and is_fusion_gem():
			var side := FUSION_GEM * (1.0 + 0.06 * hover_t + 0.04 * lit_t)
			GiltDraw.tex_fit(self, g, Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side)), mod)
		elif g != null and style == "cost":
			var k := 1.0 + 0.06 * hover_t + 0.04 * lit_t
			var gs := GEM * k
			var gr := Rect2(c - gs / 2.0, gs)
			GiltDraw.tex(self, g, gr, mod)
			var f := Gilt.heading_font(0.0, 700)
			var fs := int(round((15.0 if value.length() < 2 else 11.5) * k))
			GiltDraw.text_centered(self, f, Rect2(gr.position + Vector2(0, -0.5), gr.size), value, fs,
				Color(0.169, 0.102, 0.016, a), 0.0)
		elif g != null:
			var side: float = GLYPH.get(style, 24.0) * (1.0 + 0.07 * hover_t + 0.05 * lit_t)
			if style == "special":
				mod = Color(col.lerp(Color(0.6, 0.58, 0.55), grey), a)
			GiltDraw.tex_fit(self, g, Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side)), mod)
		# The lit tick: a short gold rule fading out both ways with a diamond at its centre.
		if lit_t > 0.001:
			var y := size.y - 3.5
			var hw := 11.0 * lit_t
			var gc := Color(Gilt.GOLD_L, 0.9 * lit_t)
			GiltDraw.hline(self, Vector2(c.x - hw, y), Vector2(c.x, y), Color(gc, 0.0), gc)
			GiltDraw.hline(self, Vector2(c.x, y), Vector2(c.x + hw, y), gc, Color(gc, 0.0))
			GiltDraw.diamond(self, Vector2(c.x, y), 5.0, 5.0, lit_t)


## A hairline that fades out at both ends (the popup's row dividers).
class FadeRule extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var m := size.x / 2.0
		GiltDraw.hline(self, Vector2(0, 0.5), Vector2(m, 0.5), Color(Gilt.LINE, 0.0), Gilt.LINE_SOFT)
		GiltDraw.hline(self, Vector2(m, 0.5), Vector2(size.x, 0.5), Gilt.LINE_SOFT, Color(Gilt.LINE, 0.0))


## The popup: a top-level, full-screen click catcher over the page (drawn over everything but the card
## inspector) with the Gilt panel under the Filters button. A click outside the panel or Esc closes it.
class Popover extends Control:
	signal closed

	## Gap (px) between an icon and its tip.
	const TIP_GAP := 6.0

	var panel: GiltPanel
	var content: VBoxContainer
	## The icons' instant tip (batch 4): the house tooltip panel and label (TooltipPanel / TooltipLabel, the
	## look of every tooltip in the game). A child of this full-window top-level layer, drawn after the panel: over
	## the popup, the page and the toolbar, never clipped, never taking the mouse.
	var tip: PanelContainer
	var tip_label: Label
	var _tip_for: Control
	var _tip_tw: Tween
	var _anchor: Control
	var _open := false
	var _tw: Tween

	func _init() -> void:
		name = "FilterPopup"
		top_level = true
		visible = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_as_relative = false
		z_index = UiLayers.CARD_INSPECTOR - 1
		panel = GiltPanel.new(Vector4(22, 20, 22, 18))
		GiltPanel.modal_style(panel)
		panel.name = "Panel"
		panel.shadow_blur = 28.0
		panel.shadow_dy = 10.0
		add_child(panel)
		content = VBoxContainer.new()
		content.name = "Content"
		content.add_theme_constant_override("separation", 14)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(content)
		tip = PanelContainer.new()
		tip.name = "Tip"
		tip.theme_type_variation = &"TooltipPanel"
		tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip.visible = false
		tip_label = Label.new()
		tip_label.theme_type_variation = &"TooltipLabel"
		tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip.add_child(tip_label)
		add_child(tip)

	func is_open() -> bool:
		return _open

	## Shows `text` centred over `icon` at once, always above it with a TIP_GAP gap (design review of batch 4, round 2:
	## one placement for every icon; the top row's tips sit over the toolbar, the Filters button included). Kept
	## inside the window.
	func show_tip(icon: Control, text: String) -> void:
		if text == "" or not _open or icon == null or not icon.is_inside_tree():
			return
		var fresh := not tip.visible
		_tip_for = icon
		tip_label.text = text
		tip.visible = true
		tip.reset_size()
		var sz := tip.get_combined_minimum_size()
		tip.size = sz
		var r := icon.get_global_rect()
		var vr := get_viewport_rect()
		var at := Vector2(r.get_center().x - sz.x / 2.0, r.position.y - sz.y - TIP_GAP)
		at.x = clampf(at.x, 4.0, maxf(4.0, vr.size.x - sz.x - 4.0))
		at.y = clampf(at.y, 4.0, maxf(4.0, vr.size.y - sz.y - 4.0))
		tip.position = at.round()
		if _tip_tw != null and _tip_tw.is_valid():
			_tip_tw.kill()
		# Shown the moment the pointer arrives; a fresh tip softens in from half strength (moving from icon to
		# icon it stays up). None under Reduce motion.
		if fresh and not UIStyle.reduce_motion:
			tip.modulate.a = 0.5
			_tip_tw = create_tween()
			_tip_tw.tween_property(tip, "modulate:a", 1.0, UIStyle.dur(0.08))
		else:
			tip.modulate.a = 1.0

	## Hides the tip (only while `icon` shows it when given).
	func hide_tip(icon: Control = null) -> void:
		if icon != null and icon != _tip_for:
			return
		if _tip_tw != null and _tip_tw.is_valid():
			_tip_tw.kill()
		tip.visible = false
		_tip_for = null

	## The tip's text, or "" while hidden.
	func shown_tip() -> String:
		return tip_label.text if tip.visible else ""

	## Opens under control `anchor` (left edges aligned, kept on screen).
	func open_under(anchor: Control) -> void:
		_anchor = anchor
		_open = true
		visible = true
		_place()
		Sfx.play("panel_open")
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion:
			modulate.a = 1.0
			return
		modulate.a = 0.0
		var rest := panel.position
		panel.position = rest - Vector2(0, 6)
		_tw = create_tween().set_parallel(true)
		_tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.12))
		_tw.tween_property(panel, "position", rest, UIStyle.dur(0.16)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func close() -> void:
		if not _open:
			return
		_open = false
		hide_tip()
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			visible = false
		else:
			_tw = create_tween()
			_tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.1))
			_tw.tween_callback(func(): visible = _open)
		closed.emit()

	func _place() -> void:
		if not is_inside_tree():
			return
		var vr := get_viewport_rect()
		position = Vector2.ZERO
		size = vr.size
		var ps := panel.get_combined_minimum_size()
		panel.size = ps
		var at := Vector2.ZERO
		if _anchor != null and is_instance_valid(_anchor) and _anchor.is_inside_tree():
			var ar := _anchor.get_global_rect()
			at = Vector2(ar.position.x, ar.end.y + CardFilterMenu.DROP)
		at.x = clampf(at.x, 8.0, maxf(8.0, vr.size.x - ps.x - 8.0))
		at.y = clampf(at.y, 8.0, maxf(8.0, vr.size.y - ps.y - 8.0))
		panel.position = at.floor()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and _open and not size.is_equal_approx(get_viewport_rect().size):
			_place.call_deferred()

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] \
				and not panel.get_global_rect().has_point(mb.global_position):
			close()
		accept_event()

	func _input(e: InputEvent) -> void:
		var ke := e as InputEventKey
		if _open and ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()


## The filter row's Clear filters button (owner, 9 Dec 2026, batch 4: "move the clear filters button from the
## filters popup to where sort currently is ... make the clear filters clear the search box too"). The Filters
## button's 40 px box (ink fill, thin gold line, the Lucide icon and a Cormorant italic label); CardBrowser
## builds it after the Filters button and wires it to clear_filters() (every filter and the search). With
## nothing to clear (no filter in use, an empty search) it is dimmed and inert: no hover, no hand cursor, no
## click. The dimming eases (none under Reduce motion).
class ClearButton extends BaseButton:
	const ICON := "rotate-ccw"
	## Strength of the dimmed button (GiltButton's disabled fade).
	const DIM_ALPHA := 0.42

	## 0 = dimmed (nothing to clear), 1 = live (eased).
	var live_t := 0.0
	var _target := 0.0
	var _hover := false
	var _tw: Tween

	func _init() -> void:
		name = "ClearFilters"
		custom_minimum_size = Vector2(width(), CardFilterMenu.H)
		focus_mode = Control.FOCUS_NONE
		disabled = true
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	## The box's width: the icon, the label and the Filters button's paddings.
	static func width() -> float:
		var f: Font = Gilt.label_font(0.5)
		return ceilf(14.0 + 16.0 + 9.0 + f.get_string_size(CardFilterMenu.CLEAR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0)

	## Live (something to clear) or dimmed and inert.
	func set_live(on: bool) -> void:
		var to := 1.0 if on else 0.0
		if disabled == (not on) and _target == to:
			return
		_target = to
		disabled = not on
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			live_t = to
			queue_redraw()
			return
		_tw = create_tween()
		_tw.tween_method(func(v: float): live_t = v; queue_redraw(), live_t, to, UIStyle.dur(0.16)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var a := lerpf(DIM_ALPHA, 1.0, live_t)
		var hot := _hover and not disabled
		var edge := Color(Gilt.GOLD_HI, 0.85) if hot else Gilt.LINE
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7 * lerpf(0.75, 1.0, live_t)), Color(edge, edge.a * a), 3.0)
		var col := Gilt.GOLD_L if hot else Gilt.GOLD
		var ic := Gilt.icon(ICON)
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(14, (size.y - 16.0) / 2.0), Vector2(16, 16)), false, Color(col, a))
		var f: Font = Gilt.label_font(0.5)
		var fs := 16
		var asc := f.get_ascent(fs)
		var y := (size.y - (asc + f.get_descent(fs))) / 2.0 + asc
		draw_string(f, Vector2(14 + 16 + 9, y), CardFilterMenu.CLEAR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(Gilt.GOLD_L if hot else Gilt.PARCH, a))
