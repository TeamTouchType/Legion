class_name GameNotices
extends RefCounted
## The two messages over the board that ask for nothing: the short toast (a refusal, a note from the game log) and the
## "... is choosing" notice while the opponent decides.

## Gap (px) between a card and the toast about it (clears the ready badge over a board card).
const TOAST_GAP := 10.0
## How long after a command a refusal is still taken to be about that command's card (ms).
const REFUSAL_MS := 1500
## Words of a session or connection message, which is never about a card.
const CONNECTION_WORDS := ["connect", "host", "lobby", "steam", "reconnect"]
## The player the wait text speaks of; the acting player's name takes its place.
const OPPONENT := "Opponent"

## The toast.
var toast: ToastLabel
## The opponent-is-deciding notice.
var wait_chip: WaitNotice
## Last log seq checked for toast entries (-1: none yet; set on attach).
var seen_toast_seq: int = -1
## When my last command was sent (Time.get_ticks_msec).
var last_sent_ms: int = 0

var _gs: GameScreen
## Counts the toasts shown and taken off, so a toast's timer only ever ends its own toast.
var _toast_gen: int = 0
var _toast_game: int = -99
## The card of my last command (a refusal of it shows over that card).
var _sent_uid: int = -1


func _init(screen: GameScreen) -> void:
	_gs = screen


## Builds both notices (hidden) into the screen.
func build() -> void:
	wait_chip = WaitNotice.new()
	wait_chip.anchors = wait_anchors
	wait_chip.wanted = wait_wanted
	_gs.add_child(wait_chip)
	toast = ToastLabel.new()
	toast.follow = place_toast
	toast.add_theme_color_override("font_color", UIStyle.BAD)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	toast.add_theme_constant_override("outline_size", 4)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UIStyle.flat(Color(0.06, 0.05, 0.045, 0.94), Color(UIStyle.GOLD, 0.7), 1, 8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	toast.add_theme_stylebox_override("normal", sb)
	toast.add_theme_font_size_override("font_size", 17)
	toast.z_index = UiLayers.TOAST
	toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	toast.visible = false
	_gs.add_child(toast)


# ---------------------------------------------------------------- the wait notice

## Shows (text != "") or hides the wait notice: it appears in the middle of the board, then settles under the opponent's
## plate (WaitNotice). "Opponent" at the start of `text` becomes the acting player's name.
func show_wait(text: String) -> void:
	if text == "":
		wait_chip.show_text("")
		return
	var pd := _gs.pending()
	if not pd.is_empty() and not _gs.mv.is_empty():
		var who := String(_gs.pv(int(pd.get("player", _gs.mv.get("active", 0))))["name"])
		if who != "" and text.begins_with(OPPONENT + " "):
			text = who + text.trim_prefix(OPPONENT)
	wait_chip.show_text(text)


## [centre, dock, dock width] of the wait notice in this screen: the middle of the centre line between the two front
## rows, the top-right corner of its dock under the opponent's plate (right edges aligned) and the widest it may be there
## (the plate's width: it never runs off the screen's left edge).
func wait_anchors() -> Array:
	var board := _gs.board
	var plate := board.plates[0] as Control
	var centre := Vector2(board.deco.x0 + (board.deco.x1 - board.deco.x0) / 2.0, board.deco.mid_y)
	return [centre, wait_dock(plate), maxf(plate.size.x, plate.get_combined_minimum_size().x)]


## The top-right corner of the wait notice's dock under the opponent plate `plate`.
static func wait_dock(plate: Control) -> Vector2:
	var ph := maxf(plate.size.y, plate.get_combined_minimum_size().y)
	return Vector2(plate.position.x + plate.size.x, plate.position.y + ph + WaitNotice.DOCK_GAP)


## True while there is something to wait for (the opponent's choice in a live game, no series modal over the board); the
## notice clears itself as soon as this turns false.
func wait_wanted() -> bool:
	if _gs.mv.is_empty() or String(_gs.view.get("stage", "")) != "game" or int(_gs.mv.get("winner", -1)) != -1:
		return false
	if _gs.overlays.overlay.visible:
		return false
	var pd := _gs.pending()
	return not pd.is_empty() and (not bool(pd.get("mine", false)) or _gs.is_spectator())


# ---------------------------------------------------------------- the toast

## Short non-blocking message over the board for `secs` seconds; it never waits for input. With an `anchor`
## ({"uid": card uid, "at": {p, zone, slot}}) about a card, it appears just above that card on the board, in the Hand or
## in the prompt's card list (below it when there is no room above), kept on screen, and follows the card while shown; it
## falls back to the top of the board when the card cannot be found (no longer visible).
func show_toast(text: String, col: Color, secs: float, anchor: Dictionary = {}) -> void:
	_toast_gen += 1
	var gen := _toast_gen
	toast.text = text
	toast.visible = text != ""
	toast.size = Vector2.ZERO
	toast.add_theme_color_override("font_color", col)
	toast.anchor = anchor
	place_toast()
	if toast.visible and not UIStyle.reduce_motion:
		toast.modulate.a = 0.0
		UIStyle.restart_tween(toast, &"toast_fade_tw").tween_property(toast, "modulate:a", 1.0, UIStyle.dur(ToastLabel.FADE))
	else:
		toast.modulate.a = 1.0
	var t := _gs.get_tree().create_timer(secs)
	t.timeout.connect(func():
		# The screen (and its toast) may be gone by now: a SceneTree timer outlives it.
		if is_instance_valid(toast) and gen == _toast_gen:
			_clear_toast())


## Hides the toast at once (a command was sent) and remembers the card the command is about, so a refusal of it
## (on_status) appears over that card.
func hide_toast() -> void:
	_clear_toast()
	_sent_uid = _gs.acting_uid
	last_sent_ms = Time.get_ticks_msec()


func _clear_toast() -> void:
	_toast_gen += 1
	toast.text = ""
	toast.visible = false
	toast.anchor = {}


## A rejected command / status message from the seat client. A refusal that answers a card's command just sent shows over
## that card; connection messages stay at the top.
func on_status(text: String) -> void:
	if text != "":
		Sfx.play("deny")
	var anchor := {}
	if _sent_uid != -1 and Time.get_ticks_msec() - last_sent_ms <= REFUSAL_MS and not _is_connection_text(text):
		anchor = {"uid": _sent_uid}
	show_toast(text, UIStyle.BAD, 4.0, anchor)


static func _is_connection_text(text: String) -> bool:
	var t := text.to_lower()
	return CONNECTION_WORDS.any(func(w): return t.contains(w))


## Places the toast over its card or, without one, centred at the top of the board.
func place_toast() -> void:
	if toast == null or not toast.visible:
		return
	var area := _gs.play_area
	var sz := toast.get_combined_minimum_size()
	toast.size = sz
	var r := toast_anchor_rect(toast.anchor)
	if r.size == Vector2.ZERO:
		toast.pointer = 0
		toast.position = Vector2(area.position.x + (area.size.x - minf(area.size.x - 120.0, sz.x)) / 2.0, GameScreen.TOP_H + 8.0).round()
		return
	var inv := _gs.get_global_transform().affine_inverse()
	var lr := Rect2(inv * r.position, inv * r.end - inv * r.position)
	var view := _gs.get_rect().size
	var gap := TOAST_GAP + ToastLabel.POINTER
	var y := lr.position.y - gap - sz.y
	toast.pointer = 1                            # pointing down at the card under it
	if y < GameScreen.TOP_H + 4.0:
		y = lr.end.y + gap                       # no room above (the opponent's top row): below it
		toast.pointer = -1
	y = clampf(y, 4.0, view.y - sz.y - 4.0)
	var x := clampf(lr.get_center().x - sz.x / 2.0, 8.0, maxf(8.0, view.x - sz.x - 8.0))
	toast.position = Vector2(x, y).round()
	toast.pointer_x = clampf(lr.get_center().x - toast.position.x, 12.0, sz.x - 12.0)
	toast.queue_redraw()


## Global rect of the card a toast anchor names, or Rect2() when it is not visible: the card by uid (board, Hand, the
## prompt's card list), else the board zone it was in.
func toast_anchor_rect(anchor: Dictionary) -> Rect2:
	if anchor.is_empty():
		return Rect2()
	var uid := int(anchor.get("uid", -1))
	if uid != -1:
		var slots := _gs.board.slots
		for k in slots:
			var w: CardWidget = slots[k]["widget"]
			if w.visible and not w.view.get("hidden", false) and int(w.view.get("uid", -9)) == uid:
				return (slots[k]["holder"] as Control).get_global_rect()
		var items := _gs.hand.items
		if items.has(uid) and (items[uid]["holder"] as Control).is_visible_in_tree():
			return (items[uid]["holder"] as Control).get_global_rect()
		var listed := _gs.prompt.well.card_rect(uid)
		if listed != Rect2():
			return listed
	var at: Dictionary = anchor.get("at", {})
	if not at.is_empty():
		var it: Dictionary = _gs.fx_slot_item(int(at["p"]), String(at["zone"]), int(at["slot"]))
		if not it.is_empty():
			var w2: CardWidget = it["widget"]
			# Only while a card is still in that zone (the uid lookup above failed: it may be hidden).
			if w2.visible and (uid == -1 or int(w2.view.get("uid", uid)) == uid):
				return (it["holder"] as Control).get_global_rect()
	return Rect2()


## Log entries flagged as toasts (e.g. a triggered effect with no legal target) also show briefly over the board, over
## the card they are about when every shown entry is about the same card. Only new entries of the current game; never on
## attach.
func show_log_toasts() -> void:
	var mv := _gs.mv
	if mv.is_empty():
		return
	var game_no: int = _gs.view.get("game_no", 0)
	var entries: Array = mv.get("log", [])
	var maxseq := -1
	for e in entries:
		maxseq = maxi(maxseq, int(e["seq"]))
	if game_no != _toast_game or seen_toast_seq < 0:
		_toast_game = game_no
		seen_toast_seq = maxseq
		return
	var shown := []
	for e in entries:
		if int(e["seq"]) > seen_toast_seq and e.get("toast", false) and String(e["text"]) != "":
			shown.append(e)
	seen_toast_seq = maxi(seen_toast_seq, maxseq)
	if shown.is_empty():
		return
	shown = shown.slice(maxi(0, shown.size() - 2))
	var anchor := log_toast_anchor(shown)
	Sfx.play("notice")
	show_toast("  ·  ".join(shown.map(func(e): return String(e["text"]))), UIStyle.GOLD_HI, 4.5, anchor)


## The card shared by toast log rows `rows` ({"uid", "at"}), or {} when they name different cards or none.
static func log_toast_anchor(rows: Array) -> Dictionary:
	var anchor := {}
	for e in rows:
		var a := {}
		if e.has("toast_uid"):
			a["uid"] = int(e["toast_uid"])
		if not (e.get("toast_at", {}) as Dictionary).is_empty():
			a["at"] = e["toast_at"]
		if a.is_empty():
			return {}
		if not anchor.is_empty() and (int(anchor.get("uid", -1)) != int(a.get("uid", -1)) or str(anchor.get("at", {})) != str(a.get("at", {}))):
			return {}
		anchor = a
	return anchor
