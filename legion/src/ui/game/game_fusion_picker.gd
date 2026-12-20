class_name GameFusionPicker
extends RefCounted
## Fusion Summon from the Extra Deck list: the ways a Fusion unit can be summoned now (cast, activate, an ability), the
## picker when there are several (each way's card over its button), and the answer to the method's own "Choose a Fusion
## unit" prompt with the unit already chosen in the list.

## The host screen this component works on.
var gs: GameScreen

## Milliseconds a Fusion intent waits for its "Choose a Fusion unit" prompt.
const INTENT_MS := 4000

## Card size in the Fusion-method picker (the hand size was small for its modal).
const METHOD_CARD := Vector2(150, 225)

## The Fusion unit the player asked to summon from the Extra Deck list, answered for them when the Fusion method asks
## which Fusion unit to summon: {"fu": uid, "at": msec}, or {}.
var intent: Dictionary = {}

## The Fusion-method picker (a HousePanel over a dim), or null while closed, and its unit.
var _dim: ColorRect

var _fu: int = -1

var _sig: int = 0


func _init(screen: GameScreen) -> void:
	gs = screen


## The Fusion methods that can summon Fusion unit `fu` right now (from `extra_avail`). Two copies of the same card
## used the same way (two Fusion Ceremonies in Hand) are one choice.
func methods_for(fu: int) -> Array:
	var out := []
	var seen := {}
	for m in gs.mv.get("extra_avail", {}).get("methods", []):
		if String(m.get("kind", "")) == "fusion" and fu in m.get("targets", []).map(func(x): return int(x)):
			var key := "%s|%d|%d|%s" % [m.get("t", ""), int(gs.details.find_card(int(m.get("via", -1))).get("id", -1)), int(m.get("idx", -1)), str(m.get("targets", []))]
			if seen.has(key):
				continue
			seen[key] = true
			out.append(m)
	return out


## Ability `m` of a Fusion method's card, {} when it names none.
func _ability_of(m: Dictionary) -> Dictionary:
	var list: Array = gs.details.find_card(int(m.get("via", -1))).get("abilities", [])
	var i := int(m.get("idx", -1))
	return list[i] if i >= 0 and i < list.size() else {}


## Readable name of a Fusion method: its card and how it is used.
func method_label(m: Dictionary) -> String:
	var nm := String(gs.details.find_card(int(m.get("via", -1))).get("name", "a card"))
	match String(m.get("t", "")):
		"cast": return "Cast %s" % nm
		"activate_set": return "Activate %s" % nm
		"ability":
			var ab := _ability_of(m)
			return "%s ability" % nm if ab.is_empty() else "%s: %s" % [nm, String(ab.get("short", ab.get("label", "ability")))]
	return nm


## The action of a Fusion method without its card: Cast, Activate or the ability's short label.
func method_action(m: Dictionary) -> String:
	match String(m.get("t", "")):
		"cast": return "Cast"
		"activate_set": return "Activate"
		"ability":
			var ab := _ability_of(m)
			return String(ab.get("short", ab.get("label", "Ability")))
	return "Use"


## The full description of a Fusion method: its card and, for an ability, the whole ability text.
func method_full(m: Dictionary) -> String:
	var ab := _ability_of(m) if String(m.get("t", "")) == "ability" else {}
	if ab.is_empty():
		return method_label(m)
	return "%s: %s" % [String(gs.details.find_card(int(m.get("via", -1))).get("name", "a card")), String(ab.get("label", ab.get("short", "ability")))]


## Fusion Summon of `fu` from the Extra Deck list. One method runs at once; several open the method picker. Never
## picks a method on the player's behalf.
func start(fu: int) -> void:
	var ms := methods_for(fu)
	if ms.is_empty() or gs.locked():
		Sfx.play("deny")
		return
	if ms.size() == 1:
		run(fu, ms[0])
	else:
		open(fu)


## Sends Fusion method `m` (still legal) and records that `fu` is the unit to summon with it.
func run(fu: int, m: Dictionary) -> void:
	var still := false
	for x in methods_for(fu):
		if x.get("t") == m.get("t") and int(x.get("via", -1)) == int(m.get("via", -2)) and int(x.get("idx", -1)) == int(m.get("idx", -1)):
			still = true
	if not still or gs.locked():
		Sfx.play("deny")
		return
	close()
	var cmd := {"t": String(m["t"]), "uid": int(m["via"])}
	if String(m["t"]) == "ability":
		cmd["idx"] = int(m["idx"])
	intent = {"fu": fu, "at": Time.get_ticks_msec()}
	gs.piles.close()
	gs.selected_uid = -1
	gs.row_open = false
	gs.acting_uid = int(m["via"])
	gs.action_row.clear()
	Sfx.play("confirm")
	gs.send(cmd)


## Answers the Fusion method's "Choose a Fusion unit to summon" prompt with the unit chosen in the Extra Deck list.
## Returns true when it answered (the banner then waits for the next prompt). Any other prompt of mine, or a stale
## intent, drops the intent.
func answer_prompt() -> bool:
	if intent.is_empty():
		return false
	if Time.get_ticks_msec() - int(intent["at"]) > INTENT_MS:
		intent = {}
		return false
	var pd := gs.pending()
	if pd.is_empty() or not bool(pd.get("mine", false)):
		return false   # not there yet (resolving / the command in flight)
	var fu := int(intent["fu"])
	intent = {}
	if String(pd.get("kind", "")) != "select" or int(pd.get("max", 1)) != 1:
		return false
	for o in pd.get("options", []):
		var c: Dictionary = o.get("card", {})
		if int(c.get("uid", -1)) == fu and String(c.get("zone", "")) == "extra":
			gs.selection.pick_option_of.call_deferred(int(pd["id"]), int(o["i"]))
			return true
	return false


## The picker of how to Fusion Summon `fu` when several methods can: each method's card with what it does; click one
## to continue. Cancel, Esc or a click outside close it.
func open(fu: int) -> void:
	close()
	_fu = fu
	var ms := methods_for(fu)
	_sig = hash(ms)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.z_index = UiLayers.MODAL_PICKER
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gs.add_child(dim)
	_dim = dim
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close())
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var fc := gs.details.find_card(fu)
	var hp := HousePanel.new("Fusion Summon", "%d ways" % ms.size(), Vector2(22, 18), 10)
	center.add_child(hp)
	hp.add_headline("Choose how to summon %s" % String(fc.get("name", "this unit")), 22, true)
	var note := UIStyle.label("Each of these can Fusion Summon it now. You choose the materials next.", 14, UIStyle.TEXT_DIM, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.custom_minimum_size = Vector2(420, 0)
	hp.body.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	hp.body.add_child(row)
	row.add_theme_constant_override("separation", UIStyle.sp("lg"))
	for m in ms:
		var mm: Dictionary = m
		# The card (150 px) and its button are one tile in a joined frame: hovering either lights the frame, lifts the
		# card and warms the button, so the pair reads as one choice.
		var tile := MethodTile.new()
		row.add_child(tile)
		var cw := CardWidget.new().setup(gs.details.find_card(int(m["via"])), "hand")
		GameUi.resize_card(cw, METHOD_CARD)
		cw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cw.tooltip_text = method_label(m)
		cw.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cw.set_meta("fusion_method", true)
		cw.pressed.connect(func(_w): run(fu, mm))
		cw.right_pressed.connect(gs.inspect.inspect_widget)
		tile.col.add_child(cw)
		# The card is shown above, so the button names only the action; the full label is the tooltip.
		var b := UIStyle.button(method_action(m), 14)
		b.custom_minimum_size = Vector2(METHOD_CARD.x + 24.0, 36)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.set_meta("method_button", true)
		b.tooltip_text = method_full(m)
		b.pressed.connect(func(): run(fu, mm))
		tile.col.add_child(b)
		tile.bind(cw, b, func(): run(fu, mm), func(on: bool): GameSeriesOverlay.lift_card(cw, 1.05 if on else 1.0))
	hp.body.add_child(Ornate.Rule.new(Color(UIStyle.GOLD, 0.45), true, 10.0))
	var cancel := UIStyle.button("Cancel", 15)
	cancel.custom_minimum_size = Vector2(140, 40)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(func():
		Sfx.play("cancel")
		close())
	hp.body.add_child(cancel)
	hp.appear()
	gs.hover.clear()


## True while the Fusion-method picker is open.
func is_open() -> bool:
	return _dim != null and is_instance_valid(_dim)


## Closes the picker; true when it was open.
func close() -> bool:
	var was := is_open()
	if was:
		_dim.queue_free()
	_dim = null
	_fu = -1
	return was


## Revalidates an open method picker against the current state: closes it when I can no longer
## act or the unit has no method left, rebuilds it when the set of methods changed.
func sync() -> void:
	if not is_open():
		return
	var fu := _fu
	var ms := methods_for(fu)
	if gs.locked() or ms.size() < 2:
		close()
	elif hash(ms) != _sig:
		open(fu)


## One way to Fusion Summon in the method picker: the method's card over its button in one joined frame.
## Hovering anywhere on it lights the rim gold, lifts the card and gives the button its hover face, with one ui_hover
## cue; a click anywhere on it picks the method. Under reduced motion the card does not lift (the rim marks the
## hover).
class MethodTile extends PanelContainer:
	## The tile's content column (the card, then the button).
	var col := VBoxContainer.new()
	var hovered := false
	var _sb: StyleBoxFlat
	var _button: Button
	var _pick: Callable
	var _lift: Callable

	func _init() -> void:
		_sb = UIStyle.flat(Color(0.045, 0.035, 0.025, 0.92), Color(UIStyle.BRONZE, 0.7), 1, 10)
		UIStyle.pad(_sb, "md")
		_sb.shadow_color = Color(0, 0, 0, 0.45)
		_sb.shadow_size = 6
		_sb.shadow_offset = Vector2(0, 3)
		add_theme_stylebox_override("panel", _sb)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		col.add_theme_constant_override("separation", UIStyle.sp("md"))
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(col)

	## Wires the button `b`, the pick action and the card lift (Callable(bool)).
	func bind(_cw: CardWidget, b: Button, pick: Callable, lift: Callable) -> void:
		_button = b
		_pick = pick
		_lift = lift

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _pick.is_valid():
			accept_event()
			_pick.call()

	func _process(_d: float) -> void:
		var h := get_viewport().gui_get_hovered_control() if is_inside_tree() else null
		var on := h != null and (h == self or is_ancestor_of(h))
		if on != hovered:
			set_hover(on)

	## Shows the tile hovered (`on`) or at rest.
	func set_hover(on: bool) -> void:
		hovered = on
		_sb.border_color = UIStyle.GOLD_HI if on else Color(UIStyle.BRONZE, 0.7)
		_sb.set_border_width_all(2 if on else 1)
		_sb.shadow_color = Color(UIStyle.GOLD, 0.35) if on else Color(0, 0, 0, 0.45)
		_sb.shadow_size = 14 if on else 6
		if _button != null:
			if on:
				_button.add_theme_stylebox_override("normal", _button.get_theme_stylebox("hover"))
			else:
				_button.remove_theme_stylebox_override("normal")
		if on:
			Sfx.hover_item()
		if _lift.is_valid() and not UIStyle.reduce_motion:
			_lift.call(on)
