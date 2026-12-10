class_name HistoryScreen
extends Control
## The game history page (owner, 10 Dec 2026 b, #13: "a game history screen ... found within the player modal when you
## click top left of the menu, ... a new history option above statistics"; designs run-history-campaign.png and
## run-history-duel.png as the general layout, the game's own pieces wherever it has them). Opened from the profile
## chooser's History (ProfileMenu); Back, Esc and the crumb return to the main menu (`closed`).
##
##   the top bar   "< MAIN MENU", GAME HISTORY between its diamonds, the gem count and the cog (GiltTopBar, as every
##                 menu page)
##   left          the filter tabs All · Campaign · Duel series (the top bar's tabs, GiltTab: gold with the diamond
##                 under the active one), the records newest first (HistoryParts.Row; the selected one framed in gold
##                 with its chevron), and the LIFETIME box: runs, victories, win rate, best floor, gems earned (every
##                 record, whatever the filter; counted up as the page opens)
##   right         the selected record in full (HistoryDetail), cross-faded when another is picked
## With no record the list is empty and the right panel shows the history icon and "No games yet" (or, for a filter
## with none, "No campaigns yet" / "No duel series yet"); the lifetime box is hidden until there is a record.
## Keys and pad: Up / Down pick the record above or below, Left / Right the filter, Enter opens the full deck.
## Display only: the records come from RunHistory; Save deck adds a custom deck (DeckStore, as the run end's).

## Emitted once when the page is left (Back, Esc).
signal closed

const TABS := ["All", "Campaign", "Duel series"]
## Layout on the 1600 x 1000 stage (the designs'): the left column and the detail panel.
const LEFT := 48.0
const TOP := 98.0
const COL_W := 470.0
const DETAIL_X := 548.0
const BOTTOM := 50.0
const TABS_H := 40.0
const LIST_TOP := 154.0
const ROW_GAP := 8
const LIFETIME_H := 118.0
const LIFETIME_GAP := 20.0
const EMPTY_TEXT := {"all": "No games yet", RunHistory.KIND_CAMPAIGN: "No campaigns yet",
	RunHistory.KIND_SERIES: "No duel series yet"}
## The list's rows slide in this far, one after another (motion "stagger" apart).
const ROW_SLIDE := 14.0

var header: GiltTopBar
var tabs: Array[GiltTab] = []
var list_box: VBoxContainer
var list_scroll: SmoothScroll
var lifetime_box: Control
var lifetime_values: Array[Label] = []
var detail_frame: DetailFrame
## The record shown on the right (null while the list is empty).
var detail: HistoryDetail
var empty_state: Control
## The rows of the current filter, in order.
var rows: Array[HistoryParts.Row] = []
## The active filter (RunHistory.FILTERS).
var filter := "all"
## The index in `rows` of the selected record (-1: none).
var selected := -1
## The records shown (tests and dev drivers pass their own; otherwise RunHistory's).
var records: Array = []
var _fixed := false
## Decks saved from this page while it is open: record id -> deck name (its Save deck stays "Saved").
var _saved := {}
var _leaving := false
var _modal: GiltModal
## RunHistory.revision last shown: a cloud merge (HistorySync) while the page is open refreshes it in place.
var _seen_rev := -1
var _count_tw: Tween


## The page over records `list` (empty: the stored history).
func _init(list: Array = []) -> void:
	name = "HistoryScreen"
	_fixed = not list.is_empty()
	records = list if _fixed else RunHistory.runs()


func _ready() -> void:
	CardDB.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(GiltBackdrop.new("menu_page"))
	header = GiltTopBar.new("Main menu", "Game history", true)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = GiltTopBar.H
	header.back_pressed.connect(_on_back)
	add_child(header)
	_build_tabs()
	list_scroll = SmoothScroll.new()
	list_scroll.name = "List"
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.position = Vector2(LEFT, LIST_TOP)
	add_child(list_scroll)
	DeckSelectView.gilt_scrollbar(list_scroll)
	list_box = VBoxContainer.new()
	list_box.name = "Rows"
	list_box.add_theme_constant_override("separation", ROW_GAP)
	list_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list_scroll.add_child(list_box)
	lifetime_box = _lifetime()
	add_child(lifetime_box)
	detail_frame = DetailFrame.new()
	detail_frame.name = "DetailFrame"
	add_child(detail_frame)
	empty_state = _empty()
	detail_frame.add_child(empty_state)
	resized.connect(_layout)
	_layout()
	_fill(true)
	_count_up()
	_seen_rev = RunHistory.revision
	Telemetry.refresh_history()


## Follows the stored history while the page is open (records merged in from the cloud copy appear in place, the
## selected record kept). Pages over records passed in (tests, dev drivers) never change.
func _process(_delta: float) -> void:
	if _fixed or RunHistory.revision == _seen_rev:
		return
	_seen_rev = RunHistory.revision
	var fresh := RunHistory.runs()
	if fresh.map(func(r): return r["id"]) == records.map(func(r): return r["id"]):
		return
	records = fresh
	if _count_tw != null and _count_tw.is_valid():
		_count_tw.kill()
	var figs := lifetime_figures(RunHistory.lifetime(records))
	for i in mini(figs.size(), lifetime_values.size()):
		lifetime_values[i].text = String(figs[i][0])
	_fill(false)


## Lays the column and the panel out for the current size (wider windows widen the detail panel).
func _layout() -> void:
	var h := size.y
	lifetime_box.position = Vector2(LEFT, h - BOTTOM - LIFETIME_H)
	lifetime_box.size = Vector2(COL_W, LIFETIME_H)
	var list_bottom := (lifetime_box.position.y - LIFETIME_GAP) if lifetime_box.visible else h - BOTTOM
	# The scroll bar sits in the gap right of the rows.
	list_scroll.size = Vector2(COL_W + 14.0, maxf(78.0, list_bottom - LIST_TOP))
	list_box.custom_minimum_size.x = COL_W
	detail_frame.position = Vector2(DETAIL_X, TOP)
	detail_frame.size = Vector2(maxf(700.0, size.x - DETAIL_X - LEFT), h - TOP - BOTTOM)


func _build_tabs() -> void:
	var box := HBoxContainer.new()
	box.name = "Tabs"
	box.position = Vector2(LEFT, TOP)
	box.add_theme_constant_override("separation", 40)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(box)
	for i in TABS.size():
		var t := GiltTab.new(String(TABS[i]), i == 0)
		t.name = "Tab%d" % i
		t.hit_margin = GiltTopBar.TAB_HIT
		t.custom_minimum_size.y = TABS_H
		t.set_meta(Sfx.BUTTON_META, "tab")
		t.pressed.connect(set_filter.bind(String(RunHistory.FILTERS[i])))
		box.add_child(t)
		tabs.append(t)
	box.size = box.get_combined_minimum_size()


## Shows filter `f` ("all", "campaign", "series"): its tab lit, its records listed; the selected record stays selected
## when the filter keeps it, else the first is selected.
func set_filter(f: String) -> void:
	if not (f in RunHistory.FILTERS) or f == filter:
		return
	filter = f
	for i in tabs.size():
		tabs[i].active = RunHistory.FILTERS[i] == f
	_fill(false)


## The records of the current filter.
func shown() -> Array:
	return RunHistory.filtered(filter, records) if not records.is_empty() else []


## (Re)builds the rows for the filter, then selects a record.
func _fill(first: bool) -> void:
	var keep := String(rows[selected].record["id"]) if selected >= 0 and selected < rows.size() else ""
	for r in rows:
		list_box.remove_child(r)
		r.queue_free()
	rows.clear()
	var list := shown()
	var at := 0
	for i in list.size():
		var row := HistoryParts.Row.new(list[i])
		row.name = "Row%d" % i
		row.pressed.connect(select.bind(i))
		list_box.add_child(row)
		rows.append(row)
		if String(list[i]["id"]) == keep:
			at = i
	lifetime_box.visible = not records.is_empty()
	_layout()
	_stagger_rows()
	selected = -1
	if rows.is_empty():
		_show(null, first)
		return
	select(at, first)


## Selects row `i`: it is framed and scrolled into view, and its record fills the right panel (cross-faded).
func select(i: int, instant: bool = false) -> void:
	if i < 0 or i >= rows.size() or i == selected:
		return
	selected = i
	for k in rows.size():
		rows[k].selected = k == i
	if is_inside_tree():
		list_scroll.ensure_control_visible.call_deferred(rows[i])
	_show(rows[i].record, instant)


func _show(r, instant: bool) -> void:
	var old := detail
	detail = null
	var reduce := UIStyle.reduce_motion or instant or not is_inside_tree()
	if old != null:
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c in old.find_children("*", "Control", true, false):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if reduce:
			old.queue_free()
		else:
			var tw := old.create_tween()
			UIStyle.tween_token(tw, old, "modulate:a", 0.0, "crossfade")
			tw.tween_callback(old.queue_free)
	empty_state.visible = r == null
	(empty_state.get_node("Text") as Label).text = String(EMPTY_TEXT.get(filter if not records.is_empty() else "all", ""))
	if r == null:
		return
	var d := HistoryDetail.new(r, String(_saved.get(String(r["id"]), "")))
	d.full_deck_requested.connect(show_full_deck)
	d.deck_saved.connect(func(n: String): _saved[String(r["id"])] = n)
	detail_frame.add_child(d)
	detail = d
	if not reduce:
		d.modulate.a = 0.0
		d.position.y = 8.0
		var tw := d.create_tween().set_parallel(true)
		UIStyle.tween_token(tw, d, "modulate:a", 1.0, "crossfade")
		UIStyle.tween_token(tw, d, "position:y", 0.0, "slide")


## The rows slide in from the left one after another (reduce motion: at once).
func _stagger_rows() -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	for i in rows.size():
		# The row's content (anchored to the row) moves by its offsets, so the row's own layout is never disturbed.
		var c := rows[i].get_node("Content") as Control
		var l0 := c.offset_left
		var r0 := c.offset_right
		c.modulate.a = 0.0
		c.offset_left = l0 - ROW_SLIDE
		c.offset_right = r0 - ROW_SLIDE
		var tw := c.create_tween().set_parallel(true)
		var at := UIStyle.motion("stagger") * mini(i, 10)
		UIStyle.tween_token(tw, c, "modulate:a", 1.0, "hover").set_delay(at)
		UIStyle.tween_token(tw, c, "offset_left", l0, "slide").set_delay(at)
		UIStyle.tween_token(tw, c, "offset_right", r0, "slide").set_delay(at)


## Opens the selected record's whole deck in the deck modal (the campaign's View deck: DeckView).
func show_full_deck() -> GiltModal:
	if detail == null or (detail.record["deck"] as Array).is_empty() or _modal_open():
		return null
	var r := detail.record
	_modal = DeckView.open_modal(self, DeckView.run_cards(r["deck"], r["upgrades"]), "Final deck",
		"Deck · %d" % (r["deck"] as Array).size(), CampaignMapScreen.DECK_MODAL)
	return _modal


func _modal_open() -> bool:
	return (_modal != null and is_instance_valid(_modal) and not _modal.is_queued_for_deletion()) or CardInspector.open_count() > 0


func _lifetime() -> Control:
	var p := GiltPanel.new(Vector4(22, 18, 22, 18))
	p.name = "Lifetime"
	p.ornament_top = false
	p.ornament_bottom = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(Gilt.eyebrow("LIFETIME", 13, Gilt.GOLD, 5.0))
	var row := HBoxContainer.new()
	row.name = "Figures"
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var lt := RunHistory.lifetime(records)
	for f in lifetime_figures(lt):
		var col := VBoxContainer.new()
		col.name = "Figure_" + String(f[1]).replace(" ", "")
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		var val := Gilt.heading(String(f[0]), 24, Gilt.IVORY, 1.0, true, 600)
		val.name = "Value"
		col.add_child(val)
		lifetime_values.append(val)
		col.add_child(Gilt.eyebrow(String(f[1]), 13, Gilt.MUTED, 1.0))
	return p


## The lifetime box's figures for RunHistory.lifetime `lt`: [value text, label] each.
static func lifetime_figures(lt: Dictionary) -> Array:
	return [[str(int(lt["runs"])), "Runs"], [str(int(lt["victories"])), "Victories"],
		["%d%%" % int(lt["win_rate"]), "Win rate"], [str(int(lt["best_floor"])), "Best floor"],
		[GemBank.text(int(lt["gems"])), "Gems earned"]]


## The lifetime figures count up as the page opens (StatsDialog's count-up; reduce motion: shown at once).
func _count_up() -> void:
	if UIStyle.reduce_motion or records.is_empty() or not is_inside_tree():
		return
	var tw := create_tween().set_parallel(true)
	_count_tw = tw
	for val in lifetime_values:
		var final := val.text
		if not StatsDialog.counts_up(final.replace(",", "")):
			continue
		var plain := final.replace(",", "")
		val.text = StatsDialog.count_text(plain, 0.0)
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(val):
				val.text = final if k >= 1.0 else StatsDialog.count_text(plain, k), 0.0, 1.0, UIStyle.motion("count")) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _empty() -> Control:
	var c := VBoxContainer.new()
	c.name = "Empty"
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 18)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Gilt.icon_rect("history", 52.0, Gilt.GOLD)
	ic.name = "Icon"
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(ic)
	var t := Gilt.heading("", 22, Gilt.PARCH, 3.0)
	t.name = "Text"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	c.visible = false
	return c


func _on_back() -> void:
	if _leaving:
		return
	_leaving = true
	Sfx.play("back")
	closed.emit()


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo or ke.keycode != KEY_ESCAPE or not is_visible_in_tree():
		return
	if _modal_open():
		return   # the modal closes itself on this key
	get_viewport().set_input_as_handled()
	_on_back()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _modal_open() or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		if not rows.is_empty():
			var step := 1 if event.is_action_pressed("ui_down") else -1
			var to := clampi(selected + step, 0, rows.size() - 1)
			if to != selected:
				Sfx.play("select")
				select(to)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var i := RunHistory.FILTERS.find(filter) + (1 if event.is_action_pressed("ui_right") else -1)
		if i >= 0 and i < RunHistory.FILTERS.size():
			Sfx.play("tab")
			set_filter(String(RunHistory.FILTERS[i]))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and detail != null:
		show_full_deck()
		get_viewport().set_input_as_handled()


## The detail panel's frame (design "Run Detail"): the panel fill with the leather grain, the gold line and the deep
## shadow; it clips the banner to its corners.
class DetailFrame:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		clip_contents = true
		var rim := Rim.new()
		rim.name = "Rim"
		rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(rim)
		# The rim stays the last child (over every page added later).
		child_entered_tree.connect(func(_n): move_child.call_deferred(rim, -1))

	func _draw() -> void:
		GiltDraw.panel(self, Rect2(Vector2.ZERO, size), Color(0.067, 0.055, 0.047, 0.94), 0.12, Color.TRANSPARENT, 4.0)


## The frame's gold line, drawn over the page (the banner runs to the frame's edge under it).
class Rim:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GiltDraw.box(self, Rect2(Vector2.ZERO, size), Color.TRANSPARENT, Gilt.LINE, 4.0)
