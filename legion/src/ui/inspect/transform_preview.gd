class_name TransformPreview
extends VBoxContainer
## The Card Details modal's TRANSFORMATION LINE (card-details.png; L23, owner feedback 2026-11-05): every
## form of the card's transformation chain as a stage tile (art, CURRENT / NEXT / FINAL, name, stats) with
## pink chevrons between them. The inspected card is CURRENT; the form it transforms into is NEXT, warmed
## in the Transform pink. Clicking another stage opens that card's details on top (so Spawn -> Larva ->
## Siphonophore can be walked and each one closes back to the last). Hidden for a card in no chain.
## Display only: it reads CardDB definitions and never touches game state.

## Emitted when a stage is clicked: the definition view of that card and the stage's global rect.
signal open_requested(view: Dictionary, from: Rect2)

## The id the inspected card transforms into (-1 when none).
var next_id: int = -1
## The inspected card's id and the chain's ids, base first.
var current_id: int = -1
var chain: Array = []
var _row: HBoxContainer
var _stages: Array = []


func _init() -> void:
	name = "TransformLine"
	visible = false
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(GiltSection.new("Transformation line"))
	_row = HBoxContainer.new()
	_row.name = "Stages"
	_row.add_theme_constant_override("separation", 14)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)


## The chain of card `id`: every form from its base card on (one id when it is in no chain).
static func chain_of(id: int) -> Array:
	var out := []
	var cur := CardDB.transformation_base(id)
	var guard := 0
	while cur != -1 and guard < 8:
		out.append(cur)
		cur = CardDB.transforms_into(cur)
		guard += 1
	return out


## The transformation chain of card `id` as plain text, the card itself in brackets
## ("Symbiote Spawn > [Symbiote Larva] > Symbiote Siphonophore").
static func chain_text(id: int) -> String:
	var parts := []
	for c in chain_of(id):
		var nm := String(CardDB.get_def(int(c))["name"])
		parts.append("[%s]" % nm if int(c) == id else nm)
	return "  ›  ".join(parts)


## The stage word of chain position `i` when the inspected card is at `cur` of `n` forms.
static func stage_word(i: int, cur: int, n: int) -> String:
	if i == cur:
		return "Current"
	if i == cur + 1:
		return "Next" if i < n - 1 or n == 2 else "Final"
	if i == n - 1:
		return "Final"
	if i == 0:
		return "Base"
	return "Stage %d" % (i + 1)


## Shows the line for inspected card view `c`; hides it (and returns false) for a card in no chain.
func show_for(c: Dictionary) -> bool:
	var id := int(c.get("id", -1)) if c.get("id") != null else -1
	current_id = id
	next_id = CardDB.transforms_into(id) if id >= 0 else -1
	chain = chain_of(id) if id >= 0 and CardDB.has(id) else []
	for s in _stages:
		s.queue_free()
	_stages.clear()
	for ch in _row.get_children():
		_row.remove_child(ch)
		ch.queue_free()
	visible = chain.size() > 1
	if not visible:
		return false
	var cur := chain.find(id)
	for i in chain.size():
		if i > 0:
			var arrow := Gilt.icon_rect("chevrons-right", 14.0, Color(TransformGlyph.COLOR, 0.85))
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_row.add_child(arrow)
		var st := Stage.new(int(chain[i]), stage_word(i, cur, chain.size()), i == cur + 1, i == cur)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sid := int(chain[i])
		st.pressed.connect(func(): _open_id(sid, st))
		_row.add_child(st)
		_stages.append(st)
	return true


## The NEXT stage tile (null when the card transforms into nothing): tests and dev drivers.
func preview_card() -> Control:
	for s in _stages:
		if (s as Stage).card_id == next_id:
			return s
	return null


## The stage tiles in chain order.
func stages() -> Array:
	return _stages.duplicate()


## Opens the next form's details (the NEXT stage).
func _open() -> void:
	if next_id == -1:
		return
	_open_id(next_id, preview_card())


func _open_id(id: int, from: Control) -> void:
	if id == current_id or id == -1:
		return
	Sfx.play("select")
	open_requested.emit(MatchView.def_view(id), from.get_global_rect() if from != null else Rect2())


## One stage tile (card-details.png "Stage"): 96 px, the art in a gold-edged 54 x 76 frame, the stage word
## (pink for NEXT), the name in Cinzel and the stats in EB Garamond. Click: the card's details.
class Stage extends BaseButton:
	var card_id := -1
	var word := ""
	var next := false
	var current := false
	var _name: Label
	var _stats: Label
	var _art: Texture2D
	var _hover := false

	func _init(id: int, p_word: String, p_next: bool, p_current: bool) -> void:
		card_id = id
		word = p_word
		next = p_next
		current = p_current
		name = "Stage%d" % id
		custom_minimum_size = Vector2(150, 96)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW if current else Control.CURSOR_POINTING_HAND
		var v := MatchView.def_view(id)
		_art = CardArt.texture_for(v)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.anchor_right = 1.0
		col.anchor_bottom = 1.0
		col.offset_left = 10 + 54 + 12
		col.offset_right = -8
		col.offset_top = 8
		col.offset_bottom = -8
		add_child(col)
		var w := Gilt.eyebrow(word.to_upper(), 11, TransformGlyph.COLOR if next else Gilt.DIM, 2.5)
		col.add_child(w)
		_name = Gilt.heading(String(v["name"]), 13, Gilt.IVORY, 0.0, false)
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.add_theme_constant_override("line_spacing", -2)
		col.add_child(_name)
		_stats = Gilt.body(CollectionUi.stat_line(v), 13, Gilt.MUTED)
		col.add_child(_stats)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var pink := TransformGlyph.COLOR
		if next:
			GiltDraw.box(self, r, Color(pink, 0.08 + (0.05 if _hover else 0.0)), Color(pink, 0.47 if not _hover else 0.75), 3.0)
		else:
			var edge := Color(0.788, 0.631, 0.369, 0.2)
			if _hover and not current:
				edge = Color(Gilt.GOLD_HI, 0.6)
			GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), edge, 3.0)
		var ar := Rect2(10, (size.y - 76.0) / 2.0, 54, 76)
		# A small card: rounded with every card's corner (owner, 6 Dec 2026).
		var rad := GiltCardFace.radius_for(ar.size.x)
		GiltDraw.shadow(self, ar, Color(0, 0, 0, 0.7), 10.0, 4.0, rad)
		GiltDraw.box(self, ar, Color("0f0c0b"), Color.TRANSPARENT, rad)
		if _art != null:
			GiltCardFace.cover_rounded(self, _art, ar, rad, Color.WHITE, Vector2(0.5, 0.3))
		GiltDraw.box(self, ar, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.6), rad)
