class_name GameSpectate
extends RefCounted
## A2 spectating on the match screen, and the J22 lobby list.
##   Everyone online: a "View lobby" button in the top strip (always there, with an eye chip
##   counting the spectators) opens the Lobby list in two sections. Players: both seats, the
##   viewer marked "You"; the others only offer Mute (J21). Spectators: each with Mute and, for a
##   player viewing, the eye toggle. Closed eye = default view, tooltip "Allow this player to see
##   your cards"; open eye = allowed, tooltip "Stop this player seeing your cards". While anyone is
##   allowed, the player's cursor is sent (throttled, normalised board space) for the allowed
##   spectators to follow.
##   Spectators: a "Spectating" badge naming whose side they watch (and whether they see that
##   player's cards), a button to watch the other player, and the watched player's live cursor.
## Mute is local to this viewer (GameChat.muted): it hides that person's chat lines and alerts.

const ALLOW_TIP := "Allow this player to see your cards"
const STOP_TIP := "Stop this player seeing your cards"
const LIST_W := 400.0
const BADGE_GOLD := Color("e9c46a")
## Lobby button: its label and size (it matches Chat and Menu, review #15).
const LOBBY_TEXT := "View lobby"
const LOBBY_SIZE := Vector2(132, 36)

## The host screen this component works on.
var gs: GameScreen
## Spectator only: the top-strip "Spectating" badge (players: hidden; J22 the lobby button replaced it).
var badge: Button
## J22: the always-present View lobby button (online, players and spectators).
var lobby_button: Button
## Spectator only: watch the other player.
var flip_button: Button
## The Lobby list popover.
var panel: HousePanel
## Final review: the full-window catcher under the open Lobby list (a press on it closes the list).
var outside_catcher: Control
## J20 / J22: the list's round close button.
var close_button: GiltRoundButton
var _list: VBoxContainer
var _badge_eye: EyeGlyph
var _badge_label: Label
var _chip: CountChip
var _cursor: SpectatorCursor
var _last_send := 0
var _last_pos := Vector2(INF, INF)
var _sig := 0
var _session: NetSession


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the badge, flip and lobby buttons (into the top strip, before `before`) and the hidden list.
func build(row: HBoxContainer, before: Control) -> void:
	badge = Button.new()
	badge.name = "SpectatorBadge"
	badge.focus_mode = Control.FOCUS_NONE
	badge.flat = false
	badge.visible = false
	badge.custom_minimum_size = Vector2(0, 30)
	var n := UIStyle.flat(Color(0.08, 0.06, 0.03, 0.88), Color(UIStyle.GOLD, 0.65), 1, 15)
	var h := UIStyle.flat(Color(0.14, 0.1, 0.05, 0.95), UIStyle.GOLD_HI, 1, 15)
	for s in [n, h]:
		s.content_margin_left = 10
		s.content_margin_right = 14
		s.shadow_color = Color(0, 0, 0, 0.4)
		s.shadow_size = 3
	badge.add_theme_stylebox_override("normal", n)
	badge.add_theme_stylebox_override("hover", n)
	badge.add_theme_stylebox_override("pressed", n)
	badge.add_theme_stylebox_override("disabled", n)
	badge.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	badge.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -10
	badge.add_child(hb)
	_badge_eye = EyeGlyph.new(true, BADGE_GOLD, 16.0)
	_badge_eye.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_badge_eye)
	_badge_label = UIStyle.label("", 13, UIStyle.GOLD_HI, false, true)
	_badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_badge_label)
	row.add_child(badge)
	row.move_child(badge, before.get_index())
	flip_button = UIStyle.button("", 15)
	flip_button.name = "WatchOther"
	flip_button.custom_minimum_size = Vector2(0, LOBBY_SIZE.y)   # the strip's buttons share one height
	flip_button.visible = false
	flip_button.pressed.connect(_flip)
	row.add_child(flip_button)
	row.move_child(flip_button, before.get_index())
	lobby_button = UIStyle.button(LOBBY_TEXT, 15)
	lobby_button.name = "LobbyButton"
	lobby_button.custom_minimum_size = LOBBY_SIZE
	lobby_button.visible = false
	lobby_button.pressed.connect(toggle_list)
	row.add_child(lobby_button)
	row.move_child(lobby_button, before.get_index())
	_chip = CountChip.new()
	_chip.name = "LobbyChip"
	# L12 (owner, 5 Nov): View lobby lives only in the in-game menu, so the button stays hidden and
	# the spectator count rides on the Menu button instead (the menu item names it too).
	var host_btn: Control = gs.menu.menu_button if gs.menu.menu_button != null else lobby_button
	host_btn.add_child(_chip)
	# Pinned to the button's top-right corner (like the Chat button's unread badge).
	_chip.anchor_left = 1.0
	_chip.anchor_right = 1.0
	_chip.offset_left = -CountChip.W + 10.0
	_chip.offset_right = 10.0
	_chip.offset_top = -5.0
	_chip.offset_bottom = -5.0 + CountChip.H
	panel = HousePanel.new("Lobby", "", Vector2(UIStyle.sp("lg"), UIStyle.sp("lg")), UIStyle.sp("sm"))   # D5: 16 px popover padding
	panel.name = "LobbyPanel"
	panel.visible = false
	panel.z_index = UiLayers.GAME_MENU
	# Final review (2026-11-05): a press anywhere off the Lobby list closes it, as off the in-game
	# menu it opens from (L13); the press goes no further.
	outside_catcher = Control.new()
	outside_catcher.name = "LobbyOutsideCatcher"
	outside_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	outside_catcher.z_index = UiLayers.GAME_MENU - 1
	outside_catcher.visible = false
	outside_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outside_catcher.gui_input.connect(_on_outside_input)
	gs.add_child(outside_catcher)
	panel.visibility_changed.connect(func(): outside_catcher.visible = panel.visible and not panel.dismissing)
	gs.add_child(panel)
	close_button = GameChat.add_close(panel, close_list)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	panel.body.add_child(_list)
	_cursor = SpectatorCursor.new()
	_cursor.z_index = UiLayers.HOVER + 1
	_cursor.visible = false
	gs.add_child(_cursor)
	gs.chat.mute_changed.connect(func(_k, _on): if panel.visible: _render_list())


## Binds to the seat client (cursor events of a spectator's session).
func attach(c: SeatClient) -> void:
	if _session != null and is_instance_valid(_session) and _session.cursor_received.is_connected(_on_cursor):
		_session.cursor_received.disconnect(_on_cursor)
	_session = (c as NetSeat).session if c is NetSeat else null
	if _session != null:
		_session.cursor_received.connect(_on_cursor)
	_cursor.track.clear()
	_sig = 0


## Places the list popover under the button row, right edge level with the row's end (left of the
## opponent's plate, M9 owner feedback 9 Nov: it used to cover the plate).
func layout(w: float) -> void:
	panel.reset_size()
	panel.size = Vector2(LIST_W, 0)
	var right := gs.menu.menu_anchor_right() if gs.menu != null and gs.board != null else w - gs.sidebar_w - 10.0
	panel.position = Vector2(roundf(maxf(float(UIStyle.SAFE_HUD), right - LIST_W)), GameMenu.popup_top())
	_cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The spectators of my seat ([{"id", "name", "allowed"}]; empty offline or for spectators).
func spectators() -> Array:
	if gs.is_spectator():
		return []
	return gs.view.get("net", {}).get("spectators", [])


## J22: everyone watching, as this viewer may see them: [{"id", "name", "allowed"?}] (a player
## gets the permissions of their seat; a spectator only names).
func watchers() -> Array:
	if gs.is_spectator():
		return gs.view.get("net", {}).get("people", [])
	return spectators()


## J22: the two seats for the lobby list: [{"seat", "name"}].
func players() -> Array:
	var names: Array = gs.view.get("names", ["", ""])
	var out := []
	for s in 2:
		out.append({"seat": s, "name": String(names[s]) if s < names.size() else "Player %d" % (s + 1)})
	return out


## Refreshes the badge, the flip and lobby buttons and the open list from the view.
func render() -> void:
	var net: Dictionary = gs.view.get("net", {})
	var names: Array = gs.view.get("names", ["", ""])
	var sig := hash([net.get("spectators", []), net.get("people", []), net.get("spectator", false), net.get("follow", -1), net.get("allowed", false),
		names, net.get("spectator_count", 0), net.get("opponent_connected", true), gs.is_network(),
		gs.view.get("scores"), gs.view.get("history"), gs.view.get("stage")])   # L26: the series section
	if sig == _sig:
		return
	_sig = sig
	var list := watchers()
	lobby_button.visible = false   # L12: View lobby is in the in-game menu only
	var count := int(net.get("spectator_count", list.size())) if gs.is_spectator() else list.size()
	_chip.set_count(count)
	lobby_button.tooltip_text = "See who is at this table: both players and %s" % (("%d spectator%s" % [count, "" if count == 1 else "s"]) if count > 0 else "no spectators yet")
	if gs.menu.menu_button != null:
		gs.menu.menu_button.tooltip_text = "Menu"   # owner, 10 Dec 2026 (b #17): the top icons' tooltips are their short names
	if gs.is_spectator():
		var follow := int(net.get("follow", 0))
		var who := String(names[follow]) if follow < names.size() else ""
		_badge_eye.open = bool(net.get("allowed", false))
		_badge_eye.col = BADGE_GOLD if _badge_eye.open else UIStyle.MUTED
		_badge_label.text = ("SPECTATING · %s cards" if _badge_eye.open else "SPECTATING · %s side") % GameCore.possessive(who)
		badge.tooltip_text = ("%s lets you see their cards. You only watch: nothing you click affects the game." % who) if _badge_eye.open else "You are watching. Neither player's hand or face-down cards are shown unless a player allows you."
		badge.visible = true
		var other := 1 - follow
		flip_button.text = "Watch %s" % String(names[other]) if other < names.size() else "Watch other side"
		flip_button.tooltip_text = "Turn the board to %s side" % GameCore.possessive(String(names[other])) if other < names.size() else ""
		flip_button.visible = gs.view.get("stage", "") == "game"
		_fit_badge()
	else:
		badge.visible = false
		flip_button.visible = false
	if panel.visible:
		_render_list()


## The badge is a Button drawn around a free-standing row, so it is sized to that row here.
func _fit_badge() -> void:
	badge.custom_minimum_size.x = 8.0 + _badge_eye.custom_minimum_size.x + 6.0 + _badge_label.get_minimum_size().x + 12.0


## Opens or closes the Lobby list.
func toggle_list() -> void:
	if panel.is_open():
		close_list()
		return
	gs.menu.close_popups()
	Sfx.play("select")
	_render_list()
	panel.visible = true
	GameChat.raise_for_input(panel)
	panel.appear()
	gs.hover.clear()


## Closes the Lobby list.
func close_list() -> void:
	if not panel.is_open():
		return
	outside_catcher.visible = false
	panel.dismiss()   # final review: the panel_close cue and closing motion, as every popover


## True while the Lobby list is open (not while it plays its closing motion).
func is_open() -> bool:
	return panel != null and panel.is_open()


## A press off the open Lobby list closes it (and goes no further).
func _on_outside_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		outside_catcher.accept_event()
		close_list()


func _render_list() -> void:
	GameUi.clear(_list)
	var list := watchers()
	# Owner, 11 Dec 2026: "This lobby menu is too busy and has some of our old design system, we can just remove the
	# whole series section and update the chat and close buttons". No series card, no "n watching" tag (the Spectators
	# count says it), and no explanatory lines: the buttons' tooltips explain Mute and the eye (show, don't tell).
	panel.set_tag("")
	_list.add_child(_section("Players", "2"))
	for p in players():
		_list.add_child(_player_row(p))
	_list.add_child(_gap(10))
	_list.add_child(_section("Spectators", str(list.size())))
	for s in list:
		_list.add_child(_row(s))
	panel.reset_size()
	panel.size = Vector2(LIST_W, 0)


func _gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A section heading in the Gilt look (GiltSection: spaced gold caps, a fading line) with its count.
func _section(title: String, count: String) -> Control:
	var sec := GiltSection.new(title, 12)
	sec.title.name = "Section_" + title
	var c := Gilt.eyebrow(count, 12, Gilt.MUTED, 2.0)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sec.add_child(c)
	sec.move_child(c, 1)
	return sec


## Row frame: the Gilt plate (dark fill, soft gold line; a warm gold wash while `lit`), dimmed while `muted`.
func _plate(lit: bool, muted: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.831, 0.686, 0.416, 0.1) if lit else Color(0.051, 0.043, 0.039, 0.6)
	sb.border_color = Color(Gilt.GOLD, 0.55) if lit else Gilt.LINE_SOFT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	sb.content_margin_left = 12
	sb.content_margin_right = 8
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", sb)
	if muted:
		p.modulate = Color(1, 1, 1, 0.72)
	return p


## Name and note column of a row; the name in `col` with a seat-colour pip.
func _name_col(nm_text: String, note: String, col: Color, note_col: Color, pip: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var dot := SeatPip.new(pip)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(dot)
	var nm := Gilt.heading(nm_text, 15, col, 1.5, false)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	if note != "":
		var n := Gilt.body(note, 13, note_col)
		n.add_theme_font_override("font", Gilt.font("bi", 400))
		v.add_child(n)
	return v


## J22: one seat: name, a note ("You", away, lets you see their cards) and, for someone else, Mute.
func _player_row(p: Dictionary) -> Control:
	var seat := int(p["seat"])
	var key := "p%d" % seat
	var me := not gs.is_spectator() and seat == gs.me()
	var muted := gs.chat.is_muted(key)
	var net: Dictionary = gs.view.get("net", {})
	var note := "Host" if seat == 0 else "Player"
	if me:
		note = "You"
	elif muted:
		note = "Muted · chat hidden"
	elif not gs.is_spectator() and not bool(net.get("opponent_connected", true)):
		note = "Away · reconnecting" if gs.has_live_series() else "Left"   # P batch: no reconnect after the series
	elif gs.is_spectator() and bool((net.get("allowed_by", [false, false]) as Array)[seat]):
		note = "Lets you see their cards"
	var plate := _plate(me, muted)
	plate.name = "Player_%d" % seat
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	plate.add_child(h)
	h.add_child(_name_col(String(p["name"]), note, Gilt.GOLD_L if me else Gilt.IVORY,
		GameChat.NOTICE_COLOR if muted else Gilt.MUTED, GameChat.SEAT_COLORS[seat]))
	if not me:
		h.add_child(_mute_toggle(key, String(p["name"])))
	return plate


## One spectator: name (and a note while allowed or muted) with Mute and, for a player, the eye.
func _row(s: Dictionary) -> Control:
	var id := int(s["id"])
	var key := "s%d" % id
	var me := gs.is_spectator() and id == int(gs.view.get("net", {}).get("spec_id", -1))
	var allowed: bool = s.get("allowed", false)
	var muted := gs.chat.is_muted(key)
	var note := "You" if me else ("Muted · chat hidden" if muted else ("Can see your cards" if allowed else ""))
	var p := _plate(allowed or me, muted)
	p.name = "Spectator_%d" % id
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var note_col: Color = GameChat.NOTICE_COLOR if muted else (GameChat.SPECTATOR_COLOR if allowed else Gilt.MUTED)
	h.add_child(_name_col(String(s["name"]), note, Gilt.GOLD_L if allowed or me else Gilt.IVORY, note_col, GameChat.SPECTATOR_COLOR))
	if not me:
		h.add_child(_mute_toggle(key, String(s["name"])))
	if not gs.is_spectator():
		var t := eye_toggle(allowed)
		t.name = "EyeToggle%d" % id
		t.pressed.connect(func():
			Sfx.play("confirm" if not allowed else "cancel")
			gs.send({"t": "spectator_revoke" if allowed else "spectator_allow", "id": id}))
		h.add_child(t)
	return p


## J21: the Mute toggle of `key` (a speech bubble; struck through in red while muted).
func _mute_toggle(key: String, who: String) -> BaseButton:
	var on := gs.chat.is_muted(key)
	var b := mute_toggle(on, who)
	b.name = "Mute_" + key
	b.pressed.connect(func():
		Sfx.play("toggle_off" if not on else "toggle_on")
		gs.chat.set_muted(key, not on))
	return b


## J21: a mute toggle button for `who`, a Gilt square icon button (owner, 11 Dec 2026: the lobby's chat buttons in the
## current design): the speech bubble in parchment while their chat shows, dim and struck through in ember while muted.
static func mute_toggle(on: bool, who: String) -> BaseButton:
	var b := LobbyToggle.new("message-square")
	b.tooltip_text = ("Unmute %s: show their chat again" if on else "Mute %s: hide their chat messages and alerts") % who
	b.struck = on
	b.set_meta("muted", on)
	return b


## The eye toggle button, a Gilt square icon button: a dim closed eye with ALLOW_TIP, or a lit open eye with STOP_TIP.
static func eye_toggle(allowed: bool) -> BaseButton:
	var b := LobbyToggle.new("eye" if allowed else "eye-off")
	b.tooltip_text = STOP_TIP if allowed else ALLOW_TIP
	b.lit = allowed
	b.set_meta("allowed", allowed)
	return b


func _flip() -> void:
	var follow := int(gs.view.get("net", {}).get("follow", 0))
	Sfx.play("select")
	gs.send({"t": "spectate_follow", "who": 1 - follow})
	_cursor.track.clear()


func _on_cursor(seat: int, pos: Vector2) -> void:
	if not gs.is_spectator() or seat != int(gs.view.get("net", {}).get("follow", -1)):
		return
	_cursor.track.push(pos, Time.get_ticks_msec())


## Per frame: players send their cursor while a spectator may follow it; spectators draw theirs.
func process() -> void:
	if _session == null:
		_cursor.visible = false
		return
	if gs.is_spectator():
		var net: Dictionary = gs.view.get("net", {})
		var on: bool = bool(net.get("allowed", false)) and gs.view.get("stage", "") == "game"
		var now := Time.get_ticks_msec()
		_cursor.visible = on and _cursor.track.visible_at(now)
		if _cursor.visible:
			_cursor.label = String(gs.view.get("names", ["", ""])[int(net.get("follow", 0))])
			_cursor.at = gs.board.norm_to_local(_cursor.track.sample(now))
			_cursor.queue_redraw()
		return
	_cursor.visible = false
	if gs.view.get("stage", "") != "game" or not _session.cursor_wanted():
		return
	var now2 := Time.get_ticks_msec()
	if now2 - _last_send < int(1000.0 / CursorTrack.SEND_HZ):
		return
	var p := gs.board.local_to_norm(gs.get_local_mouse_position())
	if p.distance_to(_last_pos) < 0.001:
		return
	_last_send = now2
	_last_pos = p
	_session.send_cursor(p)


## A small seat-colour jewel before a name in the lobby list.
class SeatPip:
	extends Control
	var col: Color

	func _init(c: Color) -> void:
		col = c
		custom_minimum_size = Vector2(10, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c + Vector2(0, 1), 4.6, Color(0, 0, 0, 0.5))
		draw_circle(c, 4.4, col.darkened(0.45))
		draw_circle(c, 3.4, col)
		draw_circle(c + Vector2(-1.1, -1.2), 1.3, Color(1, 1, 1, 0.55))


## J22: the spectator count on the View lobby button: a dark pill with a gold eye and the number
## (hidden at 0).
class CountChip:
	extends Control
	const W := 38.0
	const H := 20.0
	var count := 0
	var _eye: EyeGlyph

	func _init() -> void:
		size = Vector2(W, H)
		custom_minimum_size = size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		_eye = EyeGlyph.new(true, Color("e9c46a"), 10.0)
		_eye.position = Vector2(5, 5)
		_eye.size = Vector2(15, 10)
		add_child(_eye)

	## Shows `n` spectators (0 hides the chip).
	func set_count(n: int) -> void:
		count = n
		visible = n > 0
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sh := UIStyle.flat(Color(0.06, 0.045, 0.025, 0.96), Color(UIStyle.GOLD, 0.85), 1, 10)
		sh.shadow_color = Color(0, 0, 0, 0.5)
		sh.shadow_size = 3
		draw_style_box(sh, r)
		var f := UIStyle.font_bold()
		var txt := str(count) if count < 10 else "9+"
		draw_string(f, Vector2(23, 15), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.GOLD_HI)


## A lobby row's toggle (Mute, the eye): GiltRoundButton's square look, plus a warm gold `lit` state (the eye while
## that spectator sees your cards) and an ember slash across the icon while `struck` (muted).
class LobbyToggle extends GiltRoundButton:
	const PX := 34.0
	const ICON_PX := 17.0
	const EMBER := Color("c4513f")
	var lit := false
	var struck := false

	func _init(p_icon: String) -> void:
		super(p_icon, PX, ICON_PX)
		square = true
		name = "Toggle"

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var edge := Color(Gilt.GOLD_HI, 0.85) if _hover or lit else Gilt.LINE
		var fill := Color(0.18, 0.13, 0.06, 0.9) if lit else Color(0.051, 0.043, 0.039, 0.8)
		GiltDraw.box(self, r, fill, edge, 3.0)
		var ic := Gilt.icon(icon_name)
		var col: Color = Gilt.GOLD_L if _hover or lit else (Gilt.DIM if struck else icon_color)
		var ir := Rect2(r.get_center() - Vector2(icon_px, icon_px) / 2.0, Vector2(icon_px, icon_px))
		if ic != null:
			draw_texture_rect(ic, ir, false, col)
		if struck:
			draw_line(ir.position + Vector2(0, ir.size.y), ir.position + Vector2(ir.size.x, 0), EMBER, 2.0, true)
