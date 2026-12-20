class_name FriendsPanel
extends GiltPanel
## Join Game's list: the player's Steam friends who are online (SteamBridge.friends()) and the games hosted on the local
## network (LanDiscovery), in one order: the games that can be joined first, then hosting, in a series, building a deck,
## online in Legion, elsewhere on Steam. Each row has a round avatar with a status dot, the name in Cinzel, a Steam or LAN icon and the live status
## ("Hosting · Best of 3"). A game that can be joined is lit green with a button: Join, or Watch when its seat is taken.
## A LAN game of another version shows that version and has no button. A host found both ways is listed once (merge).
## The head shows how many friends are online of all of them; with nobody to list the panel shrinks to the empty state,
## its top kept. The list follows Steam and the network while shown; the network socket is open only meanwhile.
##
##   var p := FriendsPanel.new(func(f): menu.join_friend(f))

const RECT := Rect2(530, 228, 540, 620)
## The empty state's height (the ring and its line, centred in it).
const EMPTY_H := 190.0
## The head's side slots (the count at the right; the same width at the left keeps the title centred).
const HEAD_SIDE := 110.0
## The Steam / LAN icon before a row's status.
const VIA := 15.0
const VIA_GAP := 7.0
const ROW_H := 68.0
const ROW_GAP := 14.0
const AVATAR := 44.0
const DOT := 11.0
## Status dot colours: free to play (green), busy in a series (amber), on Steam in another game (blue).
const DOT_FREE := Color("7bd08f")
const DOT_BUSY := Color("e8c25a")
const DOT_AWAY := Color("5aa8e6")

## The listed friends and LAN games (friends() and LanDiscovery.games() entries), in order.
var shown: Array = []
## Rows by friend, in order.
var rows: Array[Row] = []
var count_label: Label
var list: VBoxContainer
var empty: Control
## The games on the local network; listens while the panel is in the tree.
var discovery := LanDiscovery.new()
var _on_join: Callable
var _scroll: ScrollArea
var _count_icon: TextureRect
var _refresh_cb: Callable


## `on_join(entry: Dictionary)` runs when a row's button is pressed.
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
	var t := Gilt.heading("Players", 30, Gilt.IVORY, 3.0)
	t.name = "HeadTitle"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var side := HBoxContainer.new()
	side.name = "Side"
	side.custom_minimum_size.x = HEAD_SIDE
	side.alignment = BoxContainer.ALIGNMENT_END
	side.add_theme_constant_override("separation", 7)
	_count_icon = Gilt.icon_rect("steam", VIA, Gilt.DIM)
	_count_icon.name = "CountIcon"
	_count_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_child(_count_icon)
	count_label = Gilt.eyebrow("", 13, Gilt.DIM, 1.0)
	count_label.name = "Count"
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_child(count_label)
	head.add_child(side)
	v.add_child(head)
	_scroll = ScrollArea.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list = VBoxContainer.new()
	list.name = "Rows"
	list.add_theme_constant_override("separation", int(ROW_GAP))
	_scroll.set_content(list)
	v.add_child(_scroll)
	empty = _empty_state()
	v.add_child(empty)
	_refresh_cb = refresh
	discovery.name = "LanDiscovery"
	discovery.changed.connect(refresh)
	add_child(discovery)
	refresh()


func _enter_tree() -> void:
	SteamBridge.on_friends_changed(_refresh_cb)
	discovery.start()
	refresh.call_deferred()   # in the tree the head and empty state measure with the game's theme (N4 sizing)


func _exit_tree() -> void:
	SteamBridge.off_friends_changed(_refresh_cb)
	discovery.stop()


## The online friends of `all` (a friends() list), in its order.
static func online_of(all: Array) -> Array:
	return all.filter(func(f): return bool(f.get("online", false)))


## True when row `f`'s game can be joined (or watched) from here.
static func joinable(f: Dictionary) -> bool:
	return bool(f.get("joinable", false)) if bool(f.get("lan", false)) else int(f.get("lobby_id", 0)) != 0


## Online friends `friends` and LAN games `games` as one sorted list. A host in both (the friend publishes the game's
## LAN id) is listed once: the Steam row, unless only the LAN one can be joined.
static func merge(friends: Array, games: Array) -> Array:
	var by_session := {}
	for g in games:
		by_session[String(g["session"])] = g
	var out: Array = []
	for f in friends:
		var id := String(f.get("lan_session", ""))
		if by_session.has(id):
			if not joinable(f) and joinable(by_session[id]):
				continue
			by_session.erase(id)
		out.append(f)
	out.append_array(by_session.values())
	var open := out.filter(joinable)
	var rest := out.filter(func(f: Dictionary) -> bool: return not joinable(f))
	SteamBridge.sort_friends(open)
	SteamBridge.sort_friends(rest)
	return open + rest


## Rebuilds the rows from SteamBridge.friends() and the games heard on the local network.
func refresh() -> void:
	var all := SteamBridge.friends()
	var online := FriendsPanel.online_of(all)
	shown = FriendsPanel.merge(online, discovery.games())
	# The count's slot stays (empty text) so the title keeps the centre.
	count_label.text = "%d of %d" % [online.size(), all.size()] if not all.is_empty() else ""
	_count_icon.visible = not all.is_empty()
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


## The empty list: a dim ring with the players icon and one short line.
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
	var l := Gilt.heading("No games found", 16, Gilt.MUTED, 2.0, false)
	l.name = "EmptyText"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	box.custom_minimum_size.y = EMPTY_H
	return box


## The dot colour of friend `f`'s state.
static func dot_color(f: Dictionary) -> Color:
	if bool(f.get("lan", false)) and not joinable(f):
		return DOT_AWAY
	match String(f.get("state", "")):
		"in_series":
			return DOT_BUSY
		"other_game":
			return DOT_AWAY
	return DOT_FREE


## The status of row `f`: a friend's (SteamBridge.friends_status_text), or the version of a LAN game this game cannot join.
static func status_text(f: Dictionary) -> String:
	if bool(f.get("lan", false)) and String(f.get("version", "")) != SteamBridge.build_version():
		return "v%s" % String(f.get("version", ""))
	return SteamBridge.friends_status_text(f)


## One friend or LAN game: avatar with status dot, name, Steam or LAN icon, status, and the button of a game to join.
class Row extends Control:
	var friend: Dictionary
	var hosting := false
	var via := "steam"
	var join_button: GiltButton

	func _init(f: Dictionary, on_join: Callable) -> void:
		friend = f
		hosting = FriendsPanel.joinable(f)
		via = "lan" if bool(f.get("lan", false)) else "steam"
		name = "Lan_%s" % String(f["session"]) if via == "lan" else "Friend_%d" % int(f.get("id", 0))
		custom_minimum_size = Vector2(0, FriendsPanel.ROW_H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
		var av := GiltAvatar.new(f.get("avatar") as Texture2D, FriendsPanel.AVATAR)
		av.name = "Avatar"
		av.position = Vector2(14, 12)
		av.focus_y = 0.3
		add_child(av)
		if av.texture == null:
			var face := Gilt.icon_rect("user", 20.0, Gilt.MUTED)
			face.name = "Face"
			face.position = av.position + (av.size - face.size) / 2.0
			add_child(face)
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
			var watch := via == "lan" and not bool(f.get("seat_open", true))
			join_button = GiltButton.new("Watch" if watch else "Join", "secondary", "eye" if watch else "play", 14)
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
			GiltDraw.wash(self, r, Color(FriendsPanel.DOT_FREE, 0.1), Color(FriendsPanel.DOT_FREE, 0.0))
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
		var ink := Gilt.GOOD if hosting else Gilt.MUTED
		var icon := Gilt.icon(via)
		if icon != null:
			draw_texture_rect(icon, Rect2(Vector2(x, y + th + 2.0 + (sh - FriendsPanel.VIA) / 2.0).round(), Vector2.ONE * FriendsPanel.VIA), false, ink)
		var tx := x + FriendsPanel.VIA + FriendsPanel.VIA_GAP
		draw_string(lf, Vector2(tx, y + th + 2.0 + lf.get_ascent(13)), FriendsPanel.status_text(friend),
			HORIZONTAL_ALIGNMENT_LEFT, right - tx, 13, ink)
