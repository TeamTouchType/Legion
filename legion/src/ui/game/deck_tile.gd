class_name DeckTile
extends Container
## One deck of "Choose your deck" (deck-select.png): a Gilt panel (555 x 304 in the design) with the deck's
## race pennant, its name in Cinzel, its description (only when it has one), its main Types as tags, its
## Main / Extra Deck counts, five key cards (Gilt field tokens; hover flips them to their rules), "View
## full list" and "Choose deck". The chosen tile has a pale gold line and a warm glow, its name turns gold
## and "◆ SELECTED" replaces its button. A deck that cannot be used (an invalid saved deck) keeps its
## button disabled with the reason as the tooltip.
##
## Signals: `picked` (Choose deck: this deck becomes the selection), `chosen` (the choice is confirmed:
## READY, or a double click), `toggled` (View full list).

signal chosen
signal picked
signal toggled

const PAD := 20.0
## The design's footer button sits on the tile's bottom padding (deck-select.png: 4 px from the edge).
const PAD_BOTTOM := 5.0
const GAP := 14
const STRIP_CARD := Vector2(94.7, 133.9)
## Kinds in deck-list order (kept for older callers).
const KIND_ORDER := ["basic_unit", "unit", "fusion", "arcane", "spirit", "spell", "trap", "power"]
const DECK_SORT := ["basic_unit", "unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]

var selected: bool = false:
	set(v):
		selected = v
		_apply()
## Another deck is locked in: this one cannot be chosen.
var locked: bool = false:
	set(v):
		locked = v
		_apply()
var title := ""
var blocked := ""
var pick_button: GiltButton
var list_button: GiltButton
var cards: Array = []
var _main: Array = []
var _extra: Array = []
var _root: VBoxContainer
var _name: Label
var _sel_mark: HBoxContainer
var _hover := 0.0
var _tw: Tween
var _last_click := 0


func _init(d: Dictionary = {}) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	title = String(d.get("title", ""))
	blocked = String(d.get("blocked", ""))
	_main = d.get("main", [])
	_extra = d.get("extra", [])
	_build(d)
	selected = bool(d.get("selected", false))
	mouse_entered.connect(func(): _ease(1.0))
	mouse_exited.connect(func(): _ease(0.0))


func _build(d: Dictionary) -> void:
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", GAP)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(head)
	var crest := DeckCrest.new(GameSeriesOverlay._dominant_race(_main + _extra))
	crest.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(crest)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(col)
	_name = Gilt.heading(title.to_upper(), 19, Gilt.IVORY, 2.5)
	_name.name = "DeckName"
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.clip_text = true
	col.add_child(_name)
	var theme := String(d.get("theme", ""))
	if theme != "":
		var blurb := Gilt.body(theme, 15, Gilt.MUTED)
		blurb.add_theme_font_size_override("font_size", 15)
		blurb.name = "Description"
		blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		blurb.clip_text = true
		col.add_child(blurb)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tpad := MarginContainer.new()
	tpad.add_theme_constant_override("margin_top", 2)
	tpad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tpad.add_child(tags)
	col.add_child(tpad)
	for t in GameSeriesOverlay._dominant_types(_main):
		var tag := GiltTag.new(String(t), "", Gilt.type_color(String(t)), Gilt.type_icon(String(t)))
		tag.name = "Tag_" + String(t)
		tags.add_child(tag)
	var counts := VBoxContainer.new()
	counts.add_theme_constant_override("separation", 2)
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(counts)
	counts.add_child(_count(_main.size(), "main", Gilt.GOLD_L))
	if not _extra.is_empty():
		counts.add_child(_count(_extra.size(), "extra", Color("9fb0ff")))
	var strip := HBoxContainer.new()
	strip.name = "CardStrip"
	strip.add_theme_constant_override("separation", 0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size.y = STRIP_CARD.y
	_root.add_child(strip)
	var keys := GameSeriesOverlay._key_cards(_main, _extra)
	for i in keys.size():
		if i > 0:
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strip.add_child(sp)
		var w := CardWidget.new().setup(MatchView.summary_view(keys[i]), "board")
		w.flip_on_hover = true
		w.auto_hover = false
		w.custom_minimum_size = STRIP_CARD
		w.mouse_default_cursor_shape = Control.CURSOR_ARROW
		strip.add_child(w)
		cards.append(w)
	# The footer keeps to the tile's foot whether or not the deck has a description.
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(push)
	var foot := HBoxContainer.new()
	foot.name = "Foot"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(foot)
	list_button = GiltButton.new("View full list", "ghost", "list", 15)
	list_button.name = "ViewFullList"
	list_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	list_button.pressed.connect(func(): toggled.emit())
	foot.add_child(list_button)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(sp2)
	pick_button = GiltButton.new(String(d.get("btn_text", "Choose deck")), "secondary")
	pick_button.name = "ChooseDeck"
	pick_button.height = 40.0
	pick_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pick_button.pressed.connect(func(): picked.emit())
	foot.add_child(pick_button)
	_sel_mark = HBoxContainer.new()
	_sel_mark.name = "Selected"
	_sel_mark.add_theme_constant_override("separation", 8)
	_sel_mark.custom_minimum_size.y = 40.0
	_sel_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dm := GiltDiamond.new(10.0)
	dm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sel_mark.add_child(dm)
	var sl := Gilt.heading("SELECTED", 14, Gilt.GOLD_L, 3.0, false)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sel_mark.add_child(sl)
	foot.add_child(_sel_mark)
	if blocked != "":
		pick_button.disabled = true
		pick_button.tooltip_text = blocked


## "13 main": the count in Cinzel, the word in a dim italic.
static func _count(n: int, word: String, col: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var num := Gilt.heading(str(n), 22, col, 2.0, false)
	num.name = "Count_" + word
	h.add_child(num)
	var w := Gilt.eyebrow(word, 13, Gilt.DIM, 1.5)
	w.size_flags_vertical = Control.SIZE_SHRINK_END
	w.custom_minimum_size.x = 36
	h.add_child(w)
	return h


## Kept for older callers: the inline list is now the View full list modal.
func set_open(_v: bool) -> void:
	pass


func _apply() -> void:
	if pick_button == null:
		return
	pick_button.visible = not selected
	_sel_mark.visible = selected
	pick_button.disabled = blocked != "" or locked
	_name.add_theme_color_override("font_color", Gilt.GOLD_L if selected else Gilt.IVORY)
	queue_redraw()


func _ease(to: float) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		_hover = to
		queue_redraw()
		return
	_tw = create_tween()
	_tw.tween_method(func(k): _hover = k; queue_redraw(), _hover, to, UIStyle.dur(0.14))


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or blocked != "" or locked:
		return
	# A click on the tile chooses it (as its button does); a double click confirms it.
	if mb.double_click or (selected and Time.get_ticks_msec() - _last_click < 400):
		chosen.emit()
	elif not selected:
		picked.emit()
	_last_click = Time.get_ticks_msec()
	accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		fit_child_in_rect(_root, Rect2(Vector2(PAD, PAD), size - Vector2(PAD * 2.0, PAD + PAD_BOTTOM)))


func _get_minimum_size() -> Vector2:
	return _root.get_combined_minimum_size() + Vector2(PAD * 2.0, PAD + PAD_BOTTOM)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if selected:
		GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.25), 12.0, 0.0, 4.0)
	GiltDraw.panel(self, r, Gilt.PANEL_FILL, 0.14, Color.TRANSPARENT, 4.0)
	var edge := Gilt.GOLD_HI if selected else Gilt.LINE.lerp(Color(Gilt.GOLD, 0.75), _hover * (0.0 if locked else 1.0))
	GiltDraw.box(self, r, Color.TRANSPARENT, edge, 4.0)
	GiltDraw.ornaments(self, r, 10.0)
