class_name LobbyListPanel
extends MenuLeaf
## Join game (Play > Join game): the public Steam lobbies in a Gilt panel where the menu's content
## panels sit, over the menu (which stays as it is). A turning loader while Steam searches, then one row
## per lobby: the host's name, the two seats (a gold figure per player, an empty ring for an open seat),
## the spectators (eye and count) and a Join / Watch button. Back, the close button, Esc or a click
## outside the panel closes it and leaves the menu as it was. Frees itself before emitting either choice.

## Emitted when a lobby is chosen.
signal join_chosen(lobby_id: int)
## Emitted when Back is chosen (or Esc / a click outside the panel).
signal back_chosen

const RECT := Rect2(700, 150, 780, 700)
## Seconds without an answer from Steam before the search is reported as failed.
const SEARCH_TIMEOUT := 12.0
const ROW_H := 76.0

var _list: VBoxContainer
var _status: Label
var _loader: Loader
var _done := false


func _init() -> void:
	super("Play online  ·  Steam lobbies", "Join Game", RECT)
	name = "LobbyListPanel"
	z_index = UiLayers.CONFIRM_DIALOG
	mouse_filter = Control.MOUSE_FILTER_STOP
	close_requested.connect(_back)
	var srow := HBoxContainer.new()
	srow.name = "Status"
	srow.add_theme_constant_override("separation", 12)
	body.add_child(srow)
	_loader = Loader.new()
	_loader.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(_loader)
	_status = Gilt.eyebrow("Searching", 15, Gilt.MUTED, 1.0)
	_status.name = "StatusLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(_status)
	var sa := ScrollContainer.new()
	sa.name = "Scroll"
	sa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sa.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sa)
	_list = VBoxContainer.new()
	_list.name = "Lobbies"
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sa.add_child(_list)
	add_footer_spacer()
	add_close("Back")


func _ready() -> void:
	_place()
	if not UIStyle.reduce_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.16))
	get_tree().create_timer(SEARCH_TIMEOUT).timeout.connect(func():
		if is_instance_valid(self) and not _done:
			_loader.visible = false
			_status.text = "Steam did not answer the search. Check that Steam is online and try again.")


## A2: the button text for a lobby of `members` (host included): an open seat is joined, a full
## table is watched ("Watch <host>'s game · N watching").
static func lobby_label(host: String, members: int) -> String:
	if members < 2:
		return "Join %s lobby (%d/2 players)" % [GameCore.possessive(host), maxi(members, 1)]
	var watching := members - 2
	return "Watch %s game · %s" % [GameCore.possessive(host), "%d watching" % watching if watching > 0 else "no spectators yet"]


## Lists `lobbies` (dicts with id, host, members); an empty list says none were found.
func show_lobbies(lobbies: Array) -> void:
	_done = true
	_loader.visible = false
	for c in _list.get_children():
		c.queue_free()
	if lobbies.is_empty():
		_status.text = "No public lobbies."
		_status.get_parent().visible = true
		return
	_status.get_parent().visible = false
	for l in lobbies:
		_list.add_child(_row(l))


## One lobby: the host, the seats and spectators drawn, and Join (open seat) or Watch (full table).
func _row(l: Dictionary) -> Control:
	var host := String(l["host"]) if String(l["host"]) != "" else "Unknown"
	var members := int(l["members"])
	var full := members >= 2
	var row := LobbyRow.new(host, mini(maxi(members, 1), 2), maxi(members - 2, 0))
	row.name = "LobbyRow"
	var b := GiltButton.new("Join" if not full else "Watch", "secondary", "user-plus" if not full else "eye")
	b.name = "LobbyButton"
	if not full:
		b.set_meta(Sfx.FAMILY_META, "primary")
	b.tooltip_text = lobby_label(host, members)
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.5
	b.anchor_bottom = 0.5
	b.offset_left = -18.0 - b.custom_minimum_size.x
	b.offset_right = -18.0
	b.offset_top = -b.custom_minimum_size.y / 2.0
	b.offset_bottom = b.custom_minimum_size.y / 2.0
	var id: int = l["id"]
	b.pressed.connect(func(): queue_free(); join_chosen.emit(id))
	row.add_child(b)
	return row


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if not panel.get_global_rect().has_point((e as InputEventMouseButton).global_position):
			accept_event()
			_back()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("back")   # F22: Back button and Esc alike (one sound: coalesced with the button's)
	queue_free()
	back_chosen.emit()


## A lobby row: a dark well, the host's name, the two seats (gold figure = a player, ring = open)
## and the spectators (eye and count). The rim warms on hover.
class LobbyRow extends Control:
	var host := ""
	var players := 1
	var watching := 0
	var _hover := false

	func _init(p_host: String, p_players: int, p_watching: int) -> void:
		host = p_host
		players = p_players
		watching = p_watching
		custom_minimum_size = Vector2(0, ROW_H)
		mouse_filter = Control.MOUSE_FILTER_PASS
		mouse_entered.connect(func(): _hover = true; queue_redraw(); Sfx.hover_at(Time.get_ticks_msec()))
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Gilt.INK, Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.85), 1.0 if _hover else 0.0), 4.0)
		var hf := Gilt.heading_font(1.0)
		var fit := MenuSeriesPanel.fit_text(hf, host, 16, size.x - 240.0)
		GiltDraw.text(self, hf, Vector2(20, 14 + hf.get_ascent(16)), fit[0], fit[1], Gilt.IVORY, 0.6, HORIZONTAL_ALIGNMENT_LEFT, size.x - 240.0)
		var x := 20.0
		var y := size.y - 22.0
		var user := Gilt.icon("user")
		for i in 2:
			var rr := Rect2(Vector2(x, y - 8), Vector2(16, 16))
			if i < players and user != null:
				draw_texture_rect(user, rr, false, Gilt.GOLD)
			else:
				draw_arc(rr.get_center(), 6.5, 0.0, TAU, 24, Gilt.DIM, 1.0, true)
			x += 22.0
		if watching > 0:
			var eye := Gilt.icon("eye")
			x += 10.0
			if eye != null:
				draw_texture_rect(eye, Rect2(Vector2(x, y - 7), Vector2(14, 14)), false, Gilt.MUTED)
			var lf := Gilt.label_font(0.5)
			draw_string(lf, Vector2(x + 20.0, y + 5), str(watching), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Gilt.MUTED)


## A turning loader icon (still under reduce motion).
class Loader extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(20, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if visible and not UIStyle.reduce_motion:
			queue_redraw()

	func _draw() -> void:
		var ic := Gilt.icon("loader")
		if ic == null:
			return
		var a := 0.0 if UIStyle.reduce_motion else fmod(Time.get_ticks_msec() / 1000.0 * TAU * 0.8, TAU)
		draw_set_transform(size / 2.0, a, Vector2.ONE)
		draw_texture_rect(ic, Rect2(-Vector2(9, 9), Vector2(18, 18)), false, Gilt.GOLD)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
