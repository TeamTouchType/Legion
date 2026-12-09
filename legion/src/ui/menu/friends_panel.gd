class_name FriendsPanel
extends GiltPanel
## Join Game's FRIENDS ONLINE panel (owner design join-game.png, 6 Dec 2026; owner Q2): the player's
## Steam friends who are online, from SteamBridge.friends() (hosting first, then in a series, building a
## deck, online in Legion, elsewhere on Steam), each row a round avatar with a status dot, the name in
## Cinzel and the live status in italics ("Hosting · Best of 3", "In a series · Game 2"). A friend who is
## hosting a lobby has a lit green row and a JOIN button (SteamBridge.join_friend). The header shows how
## many friends are online of all of them ("3 of 14"). With nobody online the list is an empty state.
## The list follows Steam while shown (SteamBridge.on_friends_changed).
## Owner, 9 Dec 2026, batch 4 (design review N4): the head is the page panels' centred Cinzel title, "Friends"
## (as "New series" and "Lobby"; the count, when there are friends, at its right), and with nobody online the
## panel shrinks to the empty state (the icon and "No friends online"), its top kept.
##
##   var p := FriendsPanel.new(func(f): SteamBridge.join_friend(f))

const RECT := Rect2(530, 228, 540, 620)
## The empty state's height (the ring and its line, centred in it).
const EMPTY_H := 190.0
## The head's side slots (the count at the right; the same width at the left keeps the title centred).
const HEAD_SIDE := 80.0
const ROW_H := 68.0
const ROW_GAP := 14.0
const AVATAR := 44.0
const DOT := 11.0
## Status dot colours: free to play (green), busy in a series (amber), on Steam in another game (blue).
const DOT_FREE := Color("7bd08f")
const DOT_BUSY := Color("e8c25a")
const DOT_AWAY := Color("5aa8e6")

## The listed friends (friends() entries), in order.
var shown: Array = []
## Rows by friend, in order.
var rows: Array[Row] = []
var count_label: Label
var list: VBoxContainer
var empty: Control
var _on_join: Callable
var _scroll: ScrollArea
var _refresh_cb: Callable


## `on_join(friend: Dictionary)` runs when a row's JOIN is pressed.
func _init(on_join: Callable) -> void:
	super(Vector4(26, 26, 26, 26), true)
	name = "FriendsPanel"
	_on_join = on_join
	position = RECT.position
	size = RECT.size
	custom_minimum_size = RECT.size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var head := HBoxContainer.new()
	head.name = "Head"
	var lead := Control.new()
	lead.custom_minimum_size.x = HEAD_SIDE
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(lead)
	var t := Gilt.heading("Friends", 30, Gilt.IVORY, 3.0)
	t.name = "HeadTitle"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	count_label = Gilt.eyebrow("", 13, Gilt.DIM, 1.0)
	count_label.name = "Count"
	count_label.custom_minimum_size.x = HEAD_SIDE
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(count_label)
	v.add_child(head)
	_scroll = ScrollArea.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list = VBoxContainer.new()
	list.name = "Rows"
	list.add_theme_constant_override("separation", ROW_GAP)
	_scroll.set_content(list)
	v.add_child(_scroll)
	empty = _empty_state()
	v.add_child(empty)
	_refresh_cb = refresh
	refresh()


func _enter_tree() -> void:
	SteamBridge.on_friends_changed(_refresh_cb)
	refresh.call_deferred()   # in the tree the head and empty state measure with the game's theme (N4 sizing)


func _exit_tree() -> void:
	SteamBridge.off_friends_changed(_refresh_cb)


## The online friends of `all` (a friends() list), in its order.
static func online_of(all: Array) -> Array:
	return all.filter(func(f): return bool(f.get("online", false)))


## Rebuilds the rows from SteamBridge.friends().
func refresh() -> void:
	var all := SteamBridge.friends()
	shown = FriendsPanel.online_of(all)
	# The count's slot stays (empty text) so the title keeps the centre.
	count_label.text = "%d of %d" % [shown.size(), all.size()] if not all.is_empty() else ""
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	rows.clear()
	for f in shown:
		var r := Row.new(f, _on_join)
		list.add_child(r)
		rows.append(r)
	_scroll.visible = not shown.is_empty()
	empty.visible = shown.is_empty()
	# The list keeps the design's height; the empty state, its own (N4).
	custom_minimum_size = Vector2(RECT.size.x, 0)
	var h := RECT.size.y if not shown.is_empty() else ceilf(get_combined_minimum_size().y)
	custom_minimum_size = Vector2(RECT.size.x, h)
	size = custom_minimum_size


## The empty list: a dim ring with the friends icon and one short line.
func _empty_state() -> Control:
	var box := VBoxContainer.new()
	box.name = "Empty"
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Control.new()
	ring.custom_minimum_size = Vector2(64, 64)
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		var c := ring.size / 2.0
		ring.draw_circle(c, 31.0, Color(0.043, 0.035, 0.031, 0.6))
		ring.draw_arc(c, 31.0, 0.0, TAU, 64, Color(0.788, 0.631, 0.369, 0.35), 1.0, true)
		var ic := Gilt.icon("users")
		if ic != null:
			ring.draw_texture_rect(ic, Rect2(c - Vector2(13, 13), Vector2(26, 26)), false, Gilt.DIM))
	box.add_child(ring)
	var l := Gilt.heading("No friends online", 16, Gilt.MUTED, 2.0, false)
	l.name = "EmptyText"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	box.custom_minimum_size.y = EMPTY_H
	return box


## The dot colour of friend `f`'s state.
static func dot_color(f: Dictionary) -> Color:
	match String(f.get("state", "")):
		"in_series":
			return DOT_BUSY
		"other_game":
			return DOT_AWAY
	return DOT_FREE


## One friend: avatar with status dot, name, status line, and JOIN while they host a lobby.
class Row extends Control:
	var friend: Dictionary
	var hosting := false
	var join_button: GiltButton

	func _init(f: Dictionary, on_join: Callable) -> void:
		friend = f
		hosting = int(f.get("lobby_id", 0)) != 0
		name = "Friend_%d" % int(f.get("id", 0))
		custom_minimum_size = Vector2(0, FriendsPanel.ROW_H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
		var av := GiltAvatar.new(f.get("avatar") as Texture2D, FriendsPanel.AVATAR)
		av.name = "Avatar"
		av.position = Vector2(14, 12)
		av.focus_y = 0.3
		add_child(av)
		var dot := Control.new()
		dot.name = "Dot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.position = Vector2(14 + 32, 12 + 32)
		dot.size = Vector2(FriendsPanel.DOT, FriendsPanel.DOT)
		var col := FriendsPanel.dot_color(f)
		dot.draw.connect(func():
			var c := dot.size / 2.0
			dot.draw_circle(c, FriendsPanel.DOT / 2.0 + 0.5, Color("0d0b0a"))
			dot.draw_circle(c, FriendsPanel.DOT / 2.0 - 1.5, col))
		add_child(dot)
		if hosting:
			join_button = GiltButton.new("Join", "secondary", "play", 14)
			join_button.name = "Join"
			join_button.height = 38.0
			join_button.set_meta(Sfx.FAMILY_META, "primary")
			join_button.pressed.connect(func(): on_join.call(friend))
			add_child(join_button)
		resized.connect(_place)
		_place()

	func _place() -> void:
		if join_button != null:
			var bs := join_button.custom_minimum_size
			join_button.size = bs
			join_button.position = Vector2(size.x - 14.0 - bs.x, (size.y - bs.y) / 2.0).round()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if hosting:
			GiltDraw.box(self, r, Color("1c150e"), Color.TRANSPARENT, 3.0)
			var c0 := Color(FriendsPanel.DOT_FREE, 0.1)
			var c1 := Color(FriendsPanel.DOT_FREE, 0.0)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(FriendsPanel.DOT_FREE, 0.4), 3.0)
		else:
			GiltDraw.box(self, r, Gilt.INK_SOFT, Gilt.LINE_SOFT, 3.0)
		var hf := Gilt.heading_font(1.0)
		var lf := Gilt.label_font(0.5)
		var x := 14.0 + FriendsPanel.AVATAR + 14.0
		var right := (join_button.position.x - 14.0) if join_button != null else size.x - 14.0
		var th := hf.get_height(16)
		var sh := lf.get_height(13)
		var y := (size.y - th - 2.0 - sh) / 2.0
		var n := String(friend.get("name", ""))
		while n.length() > 1 and hf.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > right - x:
			n = n.substr(0, n.length() - 2) + "…"
		GiltDraw.text(self, hf, Vector2(x, y + hf.get_ascent(16)), n, 16, Gilt.IVORY, 0.5)
		draw_string(lf, Vector2(x, y + th + 2.0 + lf.get_ascent(13)), SteamBridge.friends_status_text(friend),
			HORIZONTAL_ALIGNMENT_LEFT, right - x, 13, Gilt.GOOD if hosting else Gilt.MUTED)
