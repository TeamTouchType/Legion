class_name CardFilterMenu
extends BaseButton
## The collection grids' Filters button and its popup (owner feedback D4, 6 Dec 2026): one 40 px Gilt box
## (the filter icon and "Filters") beside the search field. While any filter is away from its default the
## box turns gold and a small gold badge counts the filters in use. A click opens a small Gilt popup under
## it holding every filter as a graphic, no words: the Type rings, the race pennants (Gilt.race_icon on the
## card's pennant), the categories as small card frames in their colour with their glyph, the cost gems,
## and (for a browser that lists them) the Transformed / Disabled marks; then Clear filters.
## Lit = gold glow, full colour; unlit = dim. Each icon names itself on hover (tooltip).
##
## It drives the browser's CardBrowser.MultiFilter models (which keep the filter state and API):
##   Type, race, category and cost light to narrow: none lit = every value (the model all ticked), lit =
##   exactly those (several = any of them). The Transformed / Disabled marks show the model's ticks
##   directly (Transformed lit and Disabled unlit by default).
## Clear filters puts every model back on its defaults (not the search or the sort). A click outside the
## popup or Esc closes it.

## The player lit, unlit or cleared something (the models are already updated).
signal changed
## The popup opened (true) or closed (false).
signal popup_toggled(open: bool)

const LABEL := "Filters"
const CLEAR_TEXT := "Clear filters"
## The button's height (the filter row's 40 px boxes).
const H := 40.0
## The categories the popup offers, in card order ("extra" is a reward group, no card's category).
const CATEGORY_ORDER := ["basic_unit", "unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]
## Lucide glyph of each category in its small card frame (units swords as the series banner; a Basic
## unit's plain shield).
const CATEGORY_GLYPH := {
	"basic_unit": "shield", "unit": "swords", "spell": "sparkles", "trap": "triangle-alert", "power": "crown",
	"fusion": "git-merge", "arcane": "star", "spirit": "flame",
}
## Gap between the popup and the button.
const DROP := 8.0

## Type name -> its ring (GiltToggleChip); the cost gems in CardBrowser.COST_CHIPS order.
var type_chips: Dictionary = {}
var cost_chips: Array = []
## Race name -> pennant toggle; category key -> card-frame toggle; SPECIAL_* -> mark toggle.
var race_toggles: Dictionary = {}
var category_toggles: Dictionary = {}
var special_toggles: Dictionary = {}
var clear_button: GiltButton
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
		var row := _row("Types", 8)
		var items := []
		for t in CardBrowser.TYPE_ORDER:
			var chip := GiltChips.type_chip(String(t), false)
			chip.name = "Type%s" % String(t)
			chip.tooltip_text = String(t)
			type_chips[String(t)] = chip
			row.add_child(chip)
			items.append([chip, [String(t)]])
		_add_group("type", models["type"], items, false)
		v.add_child(row)
	if models.has("race"):
		v.add_child(_rule())
		var row := _row("Races", 14)
		var items := []
		for r in CardDB.RACES:
			var t := FilterToggle.new("race", String(r))
			t.name = "Race%s" % String(r)
			t.tooltip_text = String(r)
			race_toggles[String(r)] = t
			row.add_child(t)
			items.append([t, [String(r)]])
		_add_group("race", models["race"], items, false)
		v.add_child(row)
	if models.has("category"):
		v.add_child(_rule())
		var row := _row("Categories", 8)
		var items := []
		for k in CATEGORY_ORDER:
			var t := FilterToggle.new("category", String(k))
			t.name = "Category_%s" % String(k)
			t.tooltip_text = String(UIStyle.CATEGORY_NAMES.get(k, k))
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
			gems.add_theme_constant_override("separation", 3)
			gems.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var items := []
			for cc in CardBrowser.COST_CHIPS:
				var chip := GiltChips.cost_chip(String(cc[0]), false)
				chip.name = "Cost%s" % String(cc[0]).replace("+", "Plus")
				chip.tooltip_text = "%s AP" % String(cc[0])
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
			marks.add_theme_constant_override("separation", 8)
			marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var items := []
			for o in [[CardBrowser.SPECIAL_TRANSFORMED, "Transformed"], [CardBrowser.SPECIAL_DISABLED, "Disabled"]]:
				var t := FilterToggle.new("special", String(o[0]))
				t.name = String(o[1])
				t.tooltip_text = String(o[1])
				special_toggles[String(o[0])] = t
				marks.add_child(t)
				items.append([t, [String(o[0])]])
			_add_group("special", models["special"], items, true)
			row.add_child(marks)
		v.add_child(row)
	v.add_child(_rule())
	clear_button = GiltButton.new(CLEAR_TEXT, "secondary", "rotate-ccw", 12)
	clear_button.name = "ClearFilters"
	clear_button.height = 36.0
	clear_button.pad_x = 18.0
	clear_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clear_button.pressed.connect(clear)
	v.add_child(clear_button)
	sync()


func _add_group(key: String, f: CardBrowser.MultiFilter, items: Array, direct: bool) -> void:
	_groups.append({"key": key, "filter": f, "direct": direct, "items": items})
	for it in items:
		(it[0] as BaseButton).toggled.connect(func(_on): _on_toggled(key))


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


## Re-reads the models (call after any change made in code).
func sync() -> void:
	_syncing = true
	for g in _groups:
		var f: CardBrowser.MultiFilter = g["filter"]
		var vals := f.values()
		var all := f.all_ticked()
		for it in g["items"]:
			var on := true
			if not bool(g["direct"]) and all:
				on = false
			else:
				for val in it[1]:
					if not vals.has(String(val)):
						on = false
			var b: BaseButton = it[0]
			if b.button_pressed != on:
				b.set_pressed_no_signal(on)
				b.queue_redraw()
	if clear_button != null:
		clear_button.disabled = active_count() == 0
	_syncing = false
	queue_redraw()


## Number of filters away from their default ticks (the badge's count).
func active_count() -> int:
	var n := 0
	for g in _groups:
		if not _at_default(g["filter"]):
			n += 1
	return n


static func _at_default(f: CardBrowser.MultiFilter) -> bool:
	var a := f.values()
	var b := f.defaults.duplicate()
	a.sort()
	b.sort()
	return a == b


## Clear filters: every model back on its defaults; emits `changed`.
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


## A toggle of group `key` changed: lit toggles -> the model (none lit = its defaults for a narrowing
## group; the marks map one to one).
func _on_toggled(key: String) -> void:
	if _syncing:
		return
	for g in _groups:
		if g["key"] != key:
			continue
		var f: CardBrowser.MultiFilter = g["filter"]
		var lit := []
		for it in g["items"]:
			if (it[0] as BaseButton).button_pressed:
				lit.append_array(it[1])
		if lit.is_empty() and not bool(g["direct"]):
			f.reset()
		else:
			f.set_values(lit)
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

## One graphical filter toggle of the popup: "race" (the card's pennant with the race icon), "category"
## (a small card frame in the category colour holding its glyph) or "special" (a round mark: the
## Transform blossom, or the ember ban sign for Disabled). Lit = full colour and a gold glow; unlit = dim.
class FilterToggle extends BaseButton:
	var style := "race"
	var value := ""
	var _hover := false

	func _init(p_style: String, p_value: String) -> void:
		style = p_style
		value = p_value
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		match style:
			"race": custom_minimum_size = Vector2(26, 44)
			"category": custom_minimum_size = Vector2(28, 38)
			_: custom_minimum_size = Vector2(36, 36)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggled.connect(func(_on): queue_redraw())
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _alpha() -> float:
		return 1.0 if button_pressed else (0.78 if _hover else 0.45)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var a := _alpha()
		match style:
			"race": _draw_race(r, a)
			"category": _draw_category(r, a)
			_: _draw_special(r, a)

	func _draw_race(r: Rect2, a: float) -> void:
		if button_pressed:
			GiltDraw.shadow(self, r.grow(-3.0), Color(Gilt.GOLD, 0.55), 12.0, 0.0, 3.0)
		GiltDraw.tex(self, Gilt.part("pennant"), r, Color(1, 1, 1, a))
		var ic := Gilt.race_icon(value)
		var isz := r.size.x * 0.66
		var at := Vector2((r.size.x - isz) / 2.0, r.size.y * 0.3 - isz / 2.0 + 2.0)
		GiltDraw.tex_fit(self, ic, Rect2(at, Vector2(isz, isz)), Color(1, 1, 1, a))

	func _draw_category(r: Rect2, a: float) -> void:
		var col := Gilt.category_color(value)
		var card := Rect2(Vector2(1, 1), r.size - Vector2(2, 2))
		if button_pressed:
			GiltDraw.shadow(self, card, Color(Gilt.GOLD, 0.5), 11.0, 0.0, 3.0)
		GiltDraw.box(self, card, Color(0.055, 0.045, 0.04, 0.95 * maxf(a, 0.7)), Color(col, 0.95 * a), 3.0, 1.5)
		GiltDraw.box(self, card.grow(-3.0), Color.TRANSPARENT, Color(col, 0.28 * a), 2.0, 1.0)
		var ic := Gilt.icon(String(CardFilterMenu.CATEGORY_GLYPH.get(value, "layers")))
		if ic != null:
			var isz := 14.0
			draw_texture_rect(ic, Rect2(card.get_center() - Vector2(isz, isz) / 2.0, Vector2(isz, isz)), false, Color(col, a))

	func _draw_special(r: Rect2, a: float) -> void:
		var c := r.get_center()
		var rad := r.size.x / 2.0 - 1.0
		var col := TransformGlyph.COLOR if value == CardBrowser.SPECIAL_TRANSFORMED else Gilt.BAD
		if button_pressed:
			for i in 4:
				draw_circle(c, rad + 2.0 + i * 2.5, Color(Gilt.GOLD, 0.12 - i * 0.025), true, -1.0, true)
		GiltDraw.tex(self, Gilt.part("type_ring"), r, Color(1, 1, 1, a))
		var ic := Gilt.icon("refresh-cw" if value == CardBrowser.SPECIAL_TRANSFORMED else "ban")
		if ic != null:
			var isz := 16.0
			draw_texture_rect(ic, Rect2(c - Vector2(isz, isz) / 2.0, Vector2(isz, isz)), false, Color(col, a))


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

	var panel: GiltPanel
	var content: VBoxContainer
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

	func is_open() -> bool:
		return _open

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
