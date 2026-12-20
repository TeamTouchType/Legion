class_name VariantPicker
extends GiltModal
## The variant picker (owner, 10 Dec 2026, evening: "when you add a card to your deck it should let you pick from a
## big modal which of your card variants you want to add if you have more than 1"). The deck builder opens it when
## the card being added has more than one variant with a copy not already in the deck. Each such variant stands as a
## large card wearing its finish (and alt art) and the player's chosen border, its name under it (Common, Foil,
## Gilded, Holographic, Alt art · Rare ...) and how many copies are owned and still free. A click (or the arrow keys
## and Enter) picks one: `picked(key, rect)` (the card's global rect, where the added copy flies from) and the modal
## closes; the close button, Esc or a click on the scrim cancel (`closed` without `picked`).
##
##   var p := VariantPicker.create(id, DeckBuilder.free_variants_of(...))
##   p.picked.connect(func(key, rect): add(id, key, rect))
##   p.open(self)

## A variant was chosen: its key and the global rect of its card.
signal picked(key: String, from: Rect2)

## The card sizes by how many variants show (the Gilt card's 2:3), and the gap between the options.
const CARD_L := Vector2(240, 360)
const CARD_M := Vector2(210, 315)
const CARD_S := Vector2(176, 264)
const GAP := 28
## The option cards rise in one after another (s apart) as the modal opens.
const STAGGER := 0.05

## The card shown.
var card_id := -1
## The options: [{"key", "free" (copies not in the deck; -1 unlimited), "owned"}], in variant order.
var options: Array = []
## The option tiles, in order.
var tiles: Array[Option] = []
var _focus := 0
var _done := false


## A picker for card `id` offering `opts` ({"key", "free", "owned"} each).
static func create(id: int, opts: Array) -> VariantPicker:
	var p := VariantPicker.new()
	p._setup(id, opts)
	return p


func _init() -> void:
	super("Add to deck", "", Vector2(920, 640), true)
	name = "VariantPicker"
	scrim_closes = true


func _setup(id: int, opts: Array) -> void:
	card_id = id
	options = opts
	set_title(String(CardDB.get_def(id).get("name", "")) if CardDB.has(id) else "")
	var cs := card_size_for(opts.size())
	var row := HBoxContainer.new()
	row.name = "Options"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", GAP)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)
	var base := MatchView.summary_view(Series.card_summary(id)) if CardDB.has(id) else {}
	var border := CardCollection.border_of(id)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var t := Option.new(OwnershipUi.variant_view(base, String(o["key"]), border), String(o["key"]),
			int(o.get("owned", 0)), int(o.get("free", 0)), cs)
		var idx := i
		t.chosen.connect(func(): _pick(idx))
		t.mouse_entered.connect(func(): _set_focus(idx))
		row.add_child(t)
		tiles.append(t)
	var w := opts.size() * cs.x + maxi(0, opts.size() - 1) * GAP + 72.0 + 40.0
	panel_size = Vector2(maxf(560.0, w), 0)
	panel_size.y = panel.get_combined_minimum_size().y
	_set_focus(0)


## The option card size for `n` options (three or fewer: large; four: medium; more: small).
static func card_size_for(n: int) -> Vector2:
	if n <= 3:
		return CARD_L
	if n == 4:
		return CARD_M
	return CARD_S


func open(parent: Node) -> GiltModal:
	super(parent)
	Sfx.play("panel_open")
	panel_size.y = panel.get_combined_minimum_size().y
	_place()
	if not UIStyle.reduce_motion:
		for i in tiles.size():
			tiles[i].rise_in(UIStyle.dur(0.08 + STAGGER * i))
	return self


## Picks option `i` (as a click on it): `picked` and the modal closes.
func choose(i: int) -> void:
	_pick(i)


## The option tile of variant `key` (null when not offered).
func option(key: String) -> Option:
	for t in tiles:
		if t.key == key:
			return t
	return null


func _pick(i: int) -> void:
	if _done or i < 0 or i >= tiles.size():
		return
	_done = true
	var t := tiles[i]
	var r := t.card.get_global_rect() if t.card.is_inside_tree() else Rect2()
	Sfx.play("customise_select")
	picked.emit(t.key, r)
	close()


func _set_focus(i: int) -> void:
	_focus = clampi(i, 0, maxi(0, tiles.size() - 1))
	for k in tiles.size():
		tiles[k].focused = k == _focus


## True until a variant is picked or the picker starts closing.
func is_open() -> bool:
	return not _done and not _closing and not is_queued_for_deletion()


## Esc closes the picker before anything under it sees the key (a search field still holding the keyboard would keep it).
func _input(e: InputEvent) -> void:
	if is_open() and KeyBinds.is_cancel(e):
		get_viewport().set_input_as_handled()
		close()


func _unhandled_key_input(e: InputEvent) -> void:
	var ke := e as InputEventKey
	if ke == null or not ke.pressed or _done:
		return
	if KeyBinds.is_accept(ke, true):
		_pick(_focus)
		get_viewport().set_input_as_handled()
		return
	match ke.keycode:
		KEY_LEFT:
			_set_focus(_focus - 1)
			Sfx.play("select", -6.0, 0.03)
		KEY_RIGHT:
			_set_focus(_focus + 1)
			Sfx.play("select", -6.0, 0.03)
		KEY_UP, KEY_DOWN, KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT:
			pass   # nothing behind the modal moves or edits while it is open
		_:
			return
	get_viewport().set_input_as_handled()


## One variant: the large card wearing it, its name and its counts. Hovered or focused, the card lifts and its halo
## shows; a click emits `chosen`.
class Option extends VBoxContainer:
	signal chosen

	var key := ""
	var card: CardWidget
	var name_label: Label
	var count_label: Label
	var chip: OwnershipUi.FinishChip
	var _cs := Vector2.ZERO
	## How far (px) below its place the card starts its rise in.
	const RISE := 18.0
	var focused := false:
		set(v):
			if focused == v:
				return
			focused = v
			if card != null:
				card.ease_hover(v, 1.04, 8.0)
				card.hovered = v
			if name_label != null:
				name_label.add_theme_color_override("font_color", Gilt.GOLD_L if v else Gilt.IVORY)

	func _init(view: Dictionary, p_key: String, owned: int, free: int, cs: Vector2) -> void:
		key = p_key
		name = "Option_" + p_key
		add_theme_constant_override("separation", 10)
		mouse_filter = Control.MOUSE_FILTER_PASS
		var holder := Control.new()
		holder.name = "CardHolder"
		holder.custom_minimum_size = cs
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)
		card = CardWidget.new().setup(view, "big")
		card.auto_hover = false
		card.flip_on_hover = false
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.pressed.connect(func(_w): chosen.emit())
		holder.add_child(card)
		_cs = cs
		GameUi.resize_card(card, cs)
		# A card kind takes its own size as it enters the tree: sized again once it is in.
		holder.ready.connect(func(): GameUi.resize_card(card, _cs))
		card.ready.connect(func(): GameUi.resize_card(card, _cs))
		card.mouse_entered.connect(func(): mouse_entered.emit())
		var head := HBoxContainer.new()
		head.alignment = BoxContainer.ALIGNMENT_CENTER
		head.add_theme_constant_override("separation", 8)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(head)
		chip = OwnershipUi.FinishChip.new(p_key, 16.0)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(chip)
		name_label = Gilt.heading(String(FinishLook.NAMES.get(p_key, "Common")), 16, Gilt.IVORY, 2.0)
		name_label.name = "VariantName"
		head.add_child(name_label)
		count_label = Gilt.body(VariantPicker.count_text(owned, free), 14, Gilt.MUTED)
		count_label.name = "Counts"
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(count_label)

	## Fades and rises in after `delay` seconds.
	## The rise moves the card's fx_offset, not its position (owner, 11 Dec 2026: "sometimes the one you're hovering
	## over slides over when the choice modal pops up"): a card hovered while it rose took each tweened position as its
	## new resting place, the hover lift's sideways nudge included, and crept a few px further left every frame.
	func rise_in(delay: float) -> void:
		card.modulate.a = 0.0
		card.fx_offset = Vector2(0, RISE)
		var tw := card.create_tween().set_parallel(true)
		tw.tween_property(card, "modulate:a", 1.0, UIStyle.dur(0.22)).set_delay(delay)
		tw.tween_property(card, "fx_offset", Vector2.ZERO, UIStyle.dur(0.3)).set_delay(delay) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## An option's count line: "2 owned · 1 free" (a free card's Common: "Unlimited").
static func count_text(owned: int, free: int) -> String:
	if free < 0:
		return "Unlimited"
	return "%d owned · %d free" % [owned, free]
