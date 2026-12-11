class_name DevCardReset
extends RefCounted
## Owner, 11 Dec 2026 (group K): "in the dev build in the card list/deck builder if you hold backtick and click on a card
## it should remove all copies of it and reset all unlock progress (make sure this is not exported in the playtest and
## live builds)". The card grids ask try_click before their own click: CardBrowser._on_click (the card list and the
## deck builder's catalogue) and DeckBuilder._on_tile_clicked (its deck cards). While backtick is held in the developer
## build the card is wiped (CardCollection.dev_reset: copies, mastery plays / wins / tier, borders, icon, chosen border,
## deck variant choices), a short dev toast says what went, and the normal click (buy, customise, add, remove, select)
## does not run. The open screens refresh themselves from CardCollection.events().changed.
##
## Gate: DevMode.enabled(), the in-game dev window's gate (the editor, or an executable named "<name>-dev[-<version>]").
## The playtest and live builds are the same export under another name (tools/export_all.py), so this file is in their
## pck, but there try_click returns false before it even reads the key, and dev_reset refuses on its own as well.

## The key held for a reset: backtick, as the dev window's (GameDevWindow.KEY).
const KEY := KEY_QUOTELEFT

## Tests: -1 reads the keyboard; 0 forces backtick up, 1 forces it held. The DevMode gate applies either way.
static var held_override: int = -1


## True while a click on a card resets it: the developer build, with backtick held.
static func armed() -> bool:
	if not DevMode.enabled():
		return false
	if held_override != -1:
		return held_override == 1
	return Input.is_key_pressed(KEY) or Input.is_physical_key_pressed(KEY)


## The card grids' click hook. When armed(): resets card `id`, shows the dev toast on `host`'s screen and returns true
## (the caller's own click must not run). Otherwise does nothing and returns false.
static func try_click(id: int, host: Node) -> bool:
	if not armed():
		return false
	var r := CardCollection.dev_reset(id)
	if not r.is_empty():
		Sfx.play("deck_remove")
		if host != null and host.is_inside_tree():
			show_toast(host, r)
	return true


## What a reset `r` (CardCollection.dev_reset) took away, for the toast: "3 copies · Tier 3 · 12 plays · 2 wins ·
## Silver border · 1 deck", "Nothing to reset" when the card was untouched.
static func summary(r: Dictionary) -> String:
	var parts := []
	var n := int(r.get("copies", 0))
	if n > 0:
		parts.append("%d cop%s" % [n, "y" if n == 1 else "ies"])
	var t := int(r.get("tier", 0))
	if t > 0:
		parts.append("Tier %d" % t)
	var p := int(r.get("plays", 0))
	if p > 0:
		parts.append("%d play%s" % [p, "" if p == 1 else "s"])
	var w := int(r.get("wins", 0))
	if w > 0:
		parts.append("%d win%s" % [w, "" if w == 1 else "s"])
	var b := String(r.get("border", "standard"))
	if b != "standard":
		parts.append("%s border" % b.capitalize())
	var d := int(r.get("decks", 0))
	if d > 0:
		parts.append("%d deck%s" % [d, "" if d == 1 else "s"])
	return " · ".join(parts) if not parts.is_empty() else "Nothing to reset"


## Shows the toast for reset `r` over `host`'s screen (the outermost Control above it), replacing one already there.
static func show_toast(host: Node, r: Dictionary) -> Toast:
	var screen: Node = host
	while screen.get_parent() is Control:
		screen = screen.get_parent()
	var old := screen.get_node_or_null(Toast.NODE_NAME)
	if old != null:
		screen.remove_child(old)
		old.queue_free()
	var t := Toast.new()
	screen.add_child(t)
	t.show_reset(r)
	return t


## The dev toast: a dark pill at the bottom centre (above the deck builder's undo toast when that shows) with a DEV tag, the
## reset icon, the card's name and what went. Rises in, stays LIFE_S, fades; a click dismisses it.
class Toast extends PanelContainer:
	const NODE_NAME := "DevResetToast"
	const HEIGHT := 48.0
	## Gap to the screen's bottom (the deck builder's undo toast's place); with the undo toast showing it sits GAP above.
	const BOTTOM := 28.0
	const GAP := 12.0
	const LIFE_S := 3.2
	const FADE_S := 0.18
	const RISE := 10.0
	## The tag's warm red: a dev tool, never part of the game's look.
	const DEV_RED := Color("e8564a")

	var name_label: Label
	var detail_label: Label
	var _left := 0.0
	var _closing := false

	func _init() -> void:
		name = NODE_NAME
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 40
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("100d0bf2")
		sb.border_color = Color(DEV_RED, 0.6)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(int(HEIGHT / 2.0))
		sb.content_margin_left = 10
		sb.content_margin_right = 22
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		sb.anti_aliasing = true
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 14
		add_theme_stylebox_override("panel", sb)
		custom_minimum_size = Vector2(0, HEIGHT)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		var tag := PanelContainer.new()
		tag.name = "DevTag"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(DEV_RED, 0.18)
		tsb.border_color = Color(DEV_RED, 0.85)
		tsb.set_border_width_all(1)
		tsb.set_corner_radius_all(11)
		tsb.content_margin_left = 9
		tsb.content_margin_right = 9
		tsb.content_margin_top = 1
		tsb.content_margin_bottom = 2
		tsb.anti_aliasing = true
		tag.add_theme_stylebox_override("panel", tsb)
		var tl := Gilt.heading("Dev", 12, Color("ffb3a8"), 2.0, false, 700)
		tag.add_child(tl)
		h.add_child(tag)
		var icon := Gilt.icon_rect("rotate-ccw", 16.0, Gilt.GOLD_L)
		icon.name = "ResetIcon"
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icon)
		name_label = Gilt.heading("", 16, Gilt.IVORY, 1.0, false)
		name_label.name = "CardName"
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(name_label)
		detail_label = Gilt.body("", 16, Gilt.MUTED)
		detail_label.name = "Detail"
		detail_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(detail_label)
		gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
				_fade_out())

	## Fills the toast for reset `r` and shows it (the clock starts).
	func show_reset(r: Dictionary) -> void:
		name_label.text = String(CardDB.get_def(int(r["id"])).get("name", "Card")) if CardDB.has(int(r.get("id", -1))) else "Card"
		detail_label.text = DevCardReset.summary(r)
		_left = LIFE_S
		_closing = false
		reset_size()
		_place()
		var p := get_parent() as Control
		if p != null and not p.resized.is_connected(_place):
			p.resized.connect(_place)
		if UIStyle.reduce_motion:
			modulate.a = 1.0
			return
		modulate.a = 0.0
		var y := position.y
		position.y = y + RISE
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_S))
		tw.tween_property(self, "position:y", y, UIStyle.dur(0.26)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	## Seconds before it fades.
	func time_left() -> float:
		return _left

	func _place() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		size = get_combined_minimum_size()
		var bottom := BOTTOM
		var undo := p.find_child("UndoToast", true, false) as Control
		if undo != null and undo.is_visible_in_tree():
			bottom = p.size.y - undo.get_global_rect().position.y + p.get_global_rect().position.y + GAP
		position = Vector2(roundf((p.size.x - size.x) / 2.0), roundf(p.size.y - bottom - size.y))

	func _process(delta: float) -> void:
		if _closing:
			return
		_left -= delta
		if _left <= 0.0:
			_fade_out()

	func _fade_out() -> void:
		if _closing:
			return
		_closing = true
		if UIStyle.reduce_motion:
			queue_free()
			return
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(FADE_S * 1.5))
		tw.tween_callback(queue_free)
