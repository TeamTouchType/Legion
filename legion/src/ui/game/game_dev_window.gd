class_name GameDevWindow
extends RefCounted
## Owner, 10 Dec 2026 (b #5): the dev window, in the developer build only (DevMode). Backtick (`) opens and closes
## it over the match; so do its close button and Esc. A small Gilt panel at the left of the field, the game still
## playing behind it (no veil):
##   - AP and HP of both players, each a minus / value / plus stepper (AP by 1, HP by the chosen step);
##   - a searchable list of every card: a click adds a copy to your Hand (an Extra Deck card to your Extra Deck).
## Every change is a dev command (DevCommands): the authority edits the state directly, so no card effect, trigger or
## response follows, and it refuses them outside the dev build. Not offered in network play (the host refuses them
## too), to spectators, or outside a game.

## Panel width and its inset from the field's top-left corner.
const W := 360.0
const INSET := Vector2(18, 84)
## Gap kept under the opponent's plate.
const PLATE_GAP := 14.0
## Height of the card list's scroll area.
const LIST_H := 236.0
## Most rows the list shows for one search (the rest come into view as the search narrows).
const MAX_ROWS := 80
## The HP step choices (the AP stepper always moves by 1).
const HP_STEPS := [1, 5, 10]
## Stepper button and value sizes.
const STEP_BTN := 28.0
const VALUE_W := 38.0
## The key that toggles the window.
const KEY := KEY_QUOTELEFT

## The host screen.
var gs: GameScreen
## The panel (hidden until opened).
var panel: GiltPanel
## The search field over the card list.
var search: GiltSearch
## The card list's rows (CardRow), in catalogue order.
var rows: Array = []
## Per seat (0 = me, 1 = the opponent): {"name": Label, "ap": Label, "hp": Label}.
var seat_rows: Array = []
## The HP step segments.
var steps: GiltSegments
## HP moved by one press.
var hp_step: int = HP_STEPS[0]

var _list: VBoxContainer


func _init(screen: GameScreen) -> void:
	gs = screen


## True where the window may open: the dev build, a game on this screen, a player (not a spectator), not online.
func available() -> bool:
	return DevMode.enabled() and not gs.is_network() and not gs.is_spectator() and not gs.mv.is_empty() \
		and String(gs.view.get("stage", "")) == "game"


## True while the window is open.
func is_open() -> bool:
	return panel != null and panel.visible


## True while the search field has the keyboard (the game's keys stand aside, as for the chat box).
func typing() -> bool:
	return is_open() and search != null and search.has_focus()


## The game screen's key hook: backtick toggles (when available), Esc closes. Returns true when the key was used.
func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	var k := (event as InputEventKey).keycode
	if k == KEY:
		if gs.chat.typing():
			return false
		if is_open():
			close()
			return true
		if available():
			open()
			return true
		return false
	if KeyBinds.is_cancel(event) and is_open():
		close()
		return true
	return false


## Opens the window (built on first use) with the values of the shown view.
func open() -> void:
	if panel == null:
		build()
	panel.visible = true
	place()
	refresh()
	Sfx.play("panel_open")


## Closes the window (the search keeps its text for next time).
func close() -> void:
	if not is_open():
		return
	if search.has_focus():
		search.release_focus()
	panel.visible = false
	Sfx.play("panel_close")


## Places the panel at the left of the play field, just under the opponent's plate (it never covers their HP).
func place() -> void:
	if panel == null:
		return
	panel.size = Vector2(W, 0)
	panel.reset_size()
	var top := gs.play_area.position.y + INSET.y
	if not gs.mv.is_empty() and gs.board.plates.size() > 1:
		var opp: Control = gs.plate_of(1 - gs.me())
		if opp != null and opp.is_visible_in_tree():
			top = maxf(top, opp.get_global_rect().end.y - gs.get_global_rect().position.y + PLATE_GAP)
	panel.position = Vector2(gs.play_area.position.x + INSET.x, top)


## Builds the hidden panel.
func build() -> void:
	panel = GiltPanel.new(Vector4(20, 16, 20, 18), false)
	GiltPanel.modal_style(panel)
	panel.name = "DevWindow"
	panel.visible = false
	panel.z_index = UiLayers.GAME_MENU
	panel.custom_minimum_size.x = W
	gs.add_child(panel)
	var col := VBoxContainer.new()
	col.name = "Body"
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var head := HBoxContainer.new()
	head.name = "Head"
	var title := Gilt.heading("Dev", 20, Gilt.IVORY, 3.0)
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var x := GiltChips.round_button("x", 28.0, 13.0)
	x.name = "Close"
	x.tooltip_text = "Close"
	x.set_meta(Sfx.BUTTON_META, "back")
	x.pressed.connect(close)
	head.add_child(x)
	col.add_child(head)
	col.add_child(GiltRule.new(true, true))
	col.add_child(_stat_grid())
	var step_row := HBoxContainer.new()
	step_row.name = "HpStep"
	step_row.add_theme_constant_override("separation", 10)
	var sl := Gilt.eyebrow("HP STEP", 11, Gilt.MUTED, 3.0)
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_row.add_child(sl)
	steps = GiltSegments.new(HP_STEPS.map(func(n): return str(n)), 0, 6)
	steps.name = "Steps"
	for b in steps.buttons:
		b.custom_minimum_size = Vector2(44, 30)
	steps.chosen.connect(func(i: int) -> void: hp_step = int(HP_STEPS[i]))
	step_row.add_child(steps)
	col.add_child(step_row)
	col.add_child(GiltRule.new(true, true))
	search = GiltSearch.new("Add a card to your hand…", W - 40.0)
	search.name = "CardSearch"
	search.text_changed.connect(func(_t: String) -> void: filter())
	search.text_submitted.connect(func(_t: String) -> void: _add_first())
	col.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.name = "CardScroll"
	scroll.custom_minimum_size = Vector2(W - 40.0, LIST_H)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.theme = CollectionUi.scroll_theme()
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "Cards"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)
	for id in CardDB.sort_ids(CardDB.all().map(func(d): return int(d["id"]))):
		var r := CardRow.new(int(id))
		r.pressed.connect(add_card.bind(int(id)))
		_list.add_child(r)
		rows.append(r)
	filter()


## The two players' rows: name, then the AP and HP steppers.
func _stat_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "Stats"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	grid.add_child(Control.new())
	for cap in ["AP", "HP"]:
		var c := Gilt.eyebrow(cap, 11, Gilt.MUTED, 3.0)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(c)
	seat_rows = []
	for side in 2:
		var nm := Gilt.heading("", 15, Gilt.PARCH, 1.0, false)
		nm.name = "Name%d" % side
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.custom_minimum_size.x = 96
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(nm)
		var ap := _stepper("ap", side)
		var hp := _stepper("hp", side)
		grid.add_child(ap)
		grid.add_child(hp)
		seat_rows.append({"name": nm, "ap": ap.get_meta(&"value"), "hp": hp.get_meta(&"value")})
	return grid


## A minus / value / plus stepper of `stat` ("ap" or "hp") for side `side` (0 = me).
func _stepper(stat: String, side: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.name = "%s%d" % [stat.to_upper(), side]
	box.add_theme_constant_override("separation", 4)
	var minus := GiltChips.round_button("minus", STEP_BTN, 12.0)
	minus.name = "Minus"
	minus.pressed.connect(func() -> void: change(stat, side, -1))
	box.add_child(minus)
	var v := Gilt.heading("0", 17, Gilt.GOLD_L, 1.0, false)
	v.name = "Value"
	v.custom_minimum_size = Vector2(VALUE_W, STEP_BTN)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(v)
	var plus := GiltChips.round_button("plus", STEP_BTN, 12.0)
	plus.name = "Plus"
	plus.pressed.connect(func() -> void: change(stat, side, 1))
	box.add_child(plus)
	box.set_meta(&"value", v)
	return box


## The seat shown on side `side` (0 = me, 1 = the opponent).
func seat_of(side: int) -> int:
	return gs.me() if side == 0 else 1 - gs.me()


## Sends one stepper press: `stat` of side `side` up (`dir` 1) or down (-1): AP by 1, HP by the step.
func change(stat: String, side: int, dir: int) -> void:
	if not available():
		return
	var d := dir * (1 if stat == "ap" else hp_step)
	gs.send({"t": "dev_%s" % stat, "p": seat_of(side), "d": d})


## Sends "add card `id` to my Hand".
func add_card(id: int) -> void:
	if not available():
		return
	gs.send({"t": "dev_card", "id": id})


## Enter in the search adds the first card shown.
func _add_first() -> void:
	for r in rows:
		if (r as CardRow).visible:
			add_card((r as CardRow).id)
			return


## Shows the rows whose name holds the search text (case-insensitive), at most MAX_ROWS.
func filter() -> void:
	var q := search.text.strip_edges().to_lower() if search != null else ""
	var shown := 0
	for r in rows:
		var row := r as CardRow
		var hit := q == "" or row.key.contains(q)
		row.visible = hit and shown < MAX_ROWS
		if row.visible:
			shown += 1


## Shows the current names, AP and HP of the shown view (GameScreen.render_all).
func refresh() -> void:
	if not is_open():
		return
	if not available():
		close()
		return
	for side in seat_rows.size():
		var p := gs.pv(seat_of(side))
		(seat_rows[side]["name"] as Label).text = String(p.get("name", ""))
		(seat_rows[side]["ap"] as Label).text = str(int(p.get("ap", 0)))
		(seat_rows[side]["hp"] as Label).text = str(int(p.get("hp", 0)))


## One card of the list: its category's colour as a slim bar, the name, its Type's icon (the basic units share a
## name) and its cost at the right.
class CardRow extends Button:
	## The card id.
	var id: int
	## Lower-case name the search matches.
	var key: String
	var _col: Color
	var _hover := false

	func _init(card_id: int) -> void:
		id = card_id
		var d := CardDB.get_def(card_id)
		name = "Card%d" % card_id
		key = String(d.get("name", "")).to_lower()
		_col = Gilt.category_color(String(d.get("category", "")))
		focus_mode = Control.FOCUS_NONE
		flat = true
		custom_minimum_size = Vector2(0, 30)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = ""
		var nm := Gilt.body(String(d.get("name", "")), 15, Gilt.PARCH)
		nm.name = "Name"
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nm.offset_left = 16
		nm.offset_right = -72
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(nm)
		var cost := Gilt.heading(CardDB.cost_label(d), 13, Gilt.MUTED, 1.0, false)
		cost.name = "Cost"
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		cost.offset_left = -40
		cost.offset_right = -8
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(cost)
		var tt: Texture2D = Gilt.type_icon(String(d.get("type", ""))) if String(d.get("type", "")) != "" else null
		if tt != null:
			var ti := TextureRect.new()
			ti.name = "Type"
			ti.texture = tt
			ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ti.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			ti.offset_left = -66
			ti.offset_right = -48
			ti.offset_top = 6
			ti.offset_bottom = -6
			add_child(ti)
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, empty)
		mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hover = false; queue_redraw())

	func _draw() -> void:
		if _hover:
			draw_rect(Rect2(Vector2.ZERO, size), Color(Gilt.GOLD, 0.14 if not button_pressed else 0.22))
		draw_rect(Rect2(4, 7, 3, size.y - 14), _col)
