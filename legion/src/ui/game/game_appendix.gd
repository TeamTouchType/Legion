class_name GameAppendix
extends RefCounted
## P batch B6 (owner, 18 Nov): the in-match appendix, a rules reference opened from an icon button
## (a drawn open book, BookGlyph) in the top strip beside Chat and Menu. Read-only: it never sends anything.
##
## Owner, 9 Dec 2026 (screens/png/appendix.png): a Gilt modal plate centred over the board on a light veil. It
## carries the italic APPENDIX title, then TYPE ADVANTAGE (the two Type cycles drawn as wheels of gold medallions,
## each Type's icon on a dark disc with a glow in its colour, joined clockwise by curved arrows in the colour of the
## Type that is strong against the next), then BUFFS, DEBUFFS and RUNES as cards in two columns (each status's
## badge, its name in its accent colour and its effect, the status sheet's text word for word: StatusHelp.describe).
## Every name, icon and text comes from the rules data (CardDB.ELEMENTS, CardDB.TYPE_ADVANTAGE, CardDB.BUFFS /
## DEBUFFS, the status sheet). Owner, 9 Dec 2026, batch 4: centred in the window (not over the board left of the
## sidebar), and the in-game Settings' head, insets and scrim (GameMenu.modal_head: the Cinzel title, the round close
## button at the top right, the diamond divider; design review M14; title-only, no kicker: round 2, N1). A click anywhere off
## it (on the veil) also closes it, as the in-game menu, and so do Esc (GameScreen._input), gamepad B and the book
## button (under the veil, so its click closes too).
## Up / Down and Page Up / Page Down scroll it.
##
## Owner, 10 Dec 2026 (b): every section folds (Fold): its head is the section label with a chevron at the end of its
## line, and a click on it opens or closes the section with an animated reveal (the plate grows or shrinks with it,
## its top kept still). Buffs, Debuffs and Runes start closed, Type advantage open. The folds keep their state while
## the match screen lives and remember nothing beyond it. Enter (gamepad A) opens every closed section, or closes
## them all when none is closed.

## The plate's side, top and bottom insets and the gap between its head, divider and list: the in-game Settings'
## (GameMenu.MODAL_PAD, MODAL_GAP; batch 4, design review M14).
const PAD_X := GameMenu.MODAL_PAD.x
const PAD_TOP := GameMenu.MODAL_PAD.y
const PAD_BOTTOM := GameMenu.MODAL_PAD.y
const GAP := GameMenu.MODAL_GAP
## Plate width: the cards' two columns and the side insets (the scroll bar sits in the right one).
const W := COL_W * 2.0 + COL_GAP + 2.0 * PAD_X
## Least room left between the plate and the window's top and bottom edges.
const EDGE := 24.0
## Section labels (TYPE ADVANTAGE, BUFFS...): row height, label size, and the gap between a label and its cards
## (and between the cards and the next label).
const SECTION_H := 20.0
const SECTION_FS := 13
const SECTION_GAP := 20.0
## Height of the Type advantage area under its label.
const TYPES_H := 380.0
## Status cards: two columns of COL_W with COL_GAP between them, ROW_GAP between rows.
const COL_W := 374.0
const COL_GAP := 12.0
const ROW_GAP := 12.0
## Inside a status card: padding (left, top, right, bottom), badge side, gap after the badge, gap under the name.
const CARD_PAD := Vector4(16, 15, 12, 14)
const BADGE := 38.0
const BADGE_GAP := 12.0
const NAME_GAP := 4.0
## Status name (Cinzel bold: its lower case is small caps) and effect text (EB Garamond) sizes.
const NAME_FS := 15
const BODY_FS := 15
## Extra px between the effect text's lines (the design's 21 px lines).
const BODY_LINE_GAP := 0
## The veil under the open plate: the standard modal scrim, as the in-game Settings' (batch 4, design review M15:
## everything behind an in-game modal is dimmed the same); a click on it closes the appendix.
const VEIL := GameMenu.SETTINGS_VEIL
## The Type cycles' titles, by the first Type of each cycle (in CardDB.ELEMENTS order).
const CYCLE_NAMES := {"Water": "Elemental", "Light": "Special"}
## Keyboard / gamepad scroll step (px).
const KEY_STEP := 60

## The host screen this component works on (null on the campaign map).
var gs: GameScreen
## The control the veil and the plate are added to and centred in: the game screen, or the campaign map (owner, 14 Dec
## 2026, #27: "The appendix button should be available on the campaign map as well").
var host: Control
## The icon button in the top strip.
var button: Button
## The plate (hidden until opened).
var panel: HousePanel
## The full-window veil under it: a click on it closes the appendix.
var veil: ColorRect
## The title label ("Appendix", Cinzel).
var title: Label
## The head row: the title and the round close button (GameMenu.modal_head).
var head: HBoxContainer
## The diamond divider under the head.
var rule: GiltRule
## The round close button at the plate's top right (GiltModal's).
var close_button: GiltRoundButton
## The list's scroll area.
var scroll: ScrollContainer
## The scrolling column (sections, the Type wheels, the status cards).
var list: VBoxContainer
## The Type advantage area (TypeWheel children).
var types: Control
## The sections, in order: Type advantage, Buffs, Debuffs, Runes (Fold).
var folds: Array[Fold] = []


func _init(screen: GameScreen, p_host: Control = null) -> void:
	gs = screen
	host = p_host if p_host != null else screen


## Builds the icon button (into the top strip `row`, just before `before`), the hidden veil and the hidden plate.
func build(row: HBoxContainer, before: Control) -> void:
	button = FieldButton.round_tool("book-open")   # #24 (owner, 11 Dec 2026): round, as the strip's other tools
	button.name = "AppendixButton"
	button.custom_minimum_size = GameMenu.MENU_BUTTON
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.tooltip_text = "Appendix"
	button.pressed.connect(toggle)
	row.add_child(button)
	row.move_child(button, before.get_index())
	build_plate()


## Builds the hidden veil and the hidden plate on the host (a screen with a book button of its own, PageTool, calls
## only this).
func build_plate() -> void:
	veil = ColorRect.new()
	veil.name = "AppendixVeil"
	veil.color = VEIL
	veil.visible = false
	veil.z_index = UiLayers.GAME_MENU - 1
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(_on_veil_input)
	host.add_child(veil)
	panel = HousePanel.new("", "", Vector2(PAD_X, PAD_TOP), GAP, false)
	panel.name = "AppendixPanel"
	panel.visible = false
	panel.z_index = UiLayers.GAME_MENU
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	host.add_child(panel)
	# O30: whatever hides the plate (close_popups hides it directly) takes the veil with it and lets the button go.
	panel.visibility_changed.connect(func() -> void:
		if not panel.visible:
			veil.visible = false
			GameMenu.hold_lit(button, false))
	# The in-game Settings' head and divider, as wide as the cards' column (the close button's right edge on theirs).
	head = GameMenu.modal_head("", "Appendix", close_box)
	head.name = "AppendixHead"
	head.custom_minimum_size.x = content_w()
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.body.add_child(head)
	title = head.find_child("Title", true, false) as Label
	close_button = head.get_meta(&"close")
	rule = GiltRule.new(true, true)
	rule.name = "HeadRule"
	rule.custom_minimum_size.x = content_w()
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.body.add_child(rule)
	scroll = ScrollContainer.new()
	scroll.name = "AppendixScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.theme = CollectionUi.scroll_theme()
	panel.body.add_child(scroll)
	# The scroll bar sits in the plate's right inset, so the cards keep the design's width whether it shows or not.
	var bar := scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var gutter := bar + float(scroll.get_theme_constant("scrollbar_v_separation"))
	panel.box().content_margin_right = maxf(8.0, PAD_X - gutter)
	list = VBoxContainer.new()
	list.name = "AppendixList"
	list.custom_minimum_size.x = content_w()
	list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	_build_content()
	var keys := KeyScroll.new()
	keys.name = "AppendixKeys"
	keys.appendix = self
	panel.add_child(keys)


## Width of the content column (the cards' two columns).
static func content_w() -> float:
	return COL_W * 2.0 + COL_GAP


## The reference content: TYPE ADVANTAGE (the wheels, open), then BUFFS, DEBUFFS and RUNES (status cards, closed),
## each a Fold.
func _build_content() -> void:
	list.add_theme_constant_override("separation", int(FOLD_SEP))
	types = Control.new()
	types.name = "TypeCycles"
	types.custom_minimum_size = Vector2(content_w(), TYPES_H)
	types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cyc := cycles()
	for i in cyc.size():
		var wheel := TypeWheel.new(cyc[i], String(CYCLE_NAMES.get(String(cyc[i][0]), "")))
		wheel.name = "TypeCycle_%s" % String(cyc[i][0])
		types.add_child(wheel)
		# Two cycles: each in its half of the area (the design's centres); a third would need a new layout.
		var half := content_w() / float(maxi(1, cyc.size()))
		wheel.position = Vector2(half * float(i), 0.0)
		wheel.size = Vector2(half, TYPES_H)
	_add_fold("Type advantage", types, true)
	_add_fold("Buffs", _statuses("Buffs", CardDB.BUFFS), false)
	_add_fold("Debuffs", _statuses("Debuffs", CardDB.DEBUFFS), false)
	_add_fold("Runes", _statuses("Runes", ["rune"]), false)


## Gap (px) between two sections' folds; the gap between a head and its content (and under an open section's
## content, so an open section keeps the old SECTION_GAP before the next head).
const FOLD_SEP := 8.0
const FOLD_TOP := SECTION_GAP
const FOLD_BOTTOM := SECTION_GAP - FOLD_SEP


func _add_fold(label: String, content: Control, open: bool) -> void:
	var f := Fold.new(label, content, open)
	f.name = "Fold_%s" % label.replace(" ", "")
	f.changed.connect(_refit)
	list.add_child(f)
	folds.append(f)


## The fold titled `label` ("Buffs"), or null.
func fold(label: String) -> Fold:
	for f in folds:
		if f.title == label:
			return f
	return null


## Opens every closed section, or closes them all when none is closed (Enter / gamepad A).
func toggle_all() -> void:
	var any_closed := folds.any(func(f: Fold) -> bool: return not f.open)
	for f in folds:
		f.set_open(any_closed)


## A section's status cards, two to a row (a lone status, as Rune, spans both columns).
func _statuses(label: String, keys: Array) -> Control:
	if keys.size() == 1:
		return status_card(String(keys[0]), content_w())
	var grid := GridContainer.new()
	grid.name = "Grid_%s" % label
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(COL_GAP))
	grid.add_theme_constant_override("v_separation", int(ROW_GAP))
	for k in keys:
		grid.add_child(status_card(String(k), COL_W))
	return grid


## The Type cycles of the rules data: each Type followed by the one it is strong against, until the cycle closes,
## in CardDB.ELEMENTS order ([[Water, Fire, Earth, Lightning], [Light, Dark, Physical]]).
static func cycles() -> Array:
	var seen := {}
	var out := []
	for t in CardDB.ELEMENTS:
		if seen.has(t):
			continue
		var cyc := []
		var x := String(t)
		while x != "" and not seen.has(x):
			seen[x] = true
			cyc.append(x)
			x = String(CardDB.TYPE_ADVANTAGE.get(x, ""))
		out.append(cyc)
	return out


## One status as a card, `w` wide: its badge, its name in its accent colour and its effect underneath (the status
## sheet's text, word for word).
static func status_card(key: String, w: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Status_%s" % key
	card.set_meta(&"status", key)
	card.custom_minimum_size.x = w
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Gilt.INK
	sb.border_color = Gilt.LINE_SOFT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = true
	sb.content_margin_left = CARD_PAD.x
	sb.content_margin_top = CARD_PAD.y
	sb.content_margin_right = CARD_PAD.z
	sb.content_margin_bottom = CARD_PAD.w
	card.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", int(BADGE_GAP))
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	var tok := CardStatusIcons.Token.new(key, CardStatusIcons.kind_of(key), BADGE)
	tok.name = "Badge"
	tok.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(tok)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(NAME_GAP))
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(col)
	var nm := Gilt.heading(CardDB.status_name(key), NAME_FS, CardStatusIcons.accent(key), 1.5, false, 700)
	nm.name = "Name"
	col.add_child(nm)
	var body := Gilt.body(StatusHelp.describe(key), BODY_FS, Gilt.PARCH, true)
	body.name = "Effect"
	body.add_theme_constant_override("line_spacing", BODY_LINE_GAP)
	body.custom_minimum_size.x = w - CARD_PAD.x - CARD_PAD.z - BADGE - BADGE_GAP
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	return card


## A section label with its fading gold line (GiltSection), in a SECTION_H row.
func _section(text: String) -> Control:
	var s := GiltSection.new(text, SECTION_FS)
	s.name = "Section_%s" % text.replace(" ", "")
	s.custom_minimum_size.y = SECTION_H
	return s


static func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Height the plate needs to show everything without scrolling.
func full_height() -> float:
	return PAD_TOP + head.get_combined_minimum_size().y + GAP + rule.get_combined_minimum_size().y + GAP \
		+ list.get_combined_minimum_size().y + PAD_BOTTOM


## Centres the plate in the window (owner, 9 Dec 2026, batch 4: it was centred over the board left of the sidebar),
## as tall as its content up to the window's height less EDGE above and below (the list scrolls).
func layout(w: float) -> void:
	if panel == null:
		return
	var h := host.size.y
	var pw := minf(W, maxf(320.0, w - 2.0 * EDGE))
	var ph := minf(full_height(), maxf(200.0, h - 2.0 * EDGE))
	panel.size = Vector2(pw, ph)
	panel.position = GameMenu.centred(Vector2(w, h), panel.size)
	panel.pivot_offset = panel.size / 2.0


## A section opening or closing while the plate is open: the plate takes its new height with its top kept where it
## is (the head just clicked stays under the pointer) unless its foot would pass the window's EDGE, when it rises.
func _refit() -> void:
	if panel == null or not panel.visible:
		return
	var h := host.size.y
	var ph := minf(full_height(), maxf(200.0, h - 2.0 * EDGE))
	if absf(ph - panel.size.y) < 0.5:
		return
	var top := clampf(panel.position.y, EDGE, maxf(EDGE, h - EDGE - ph))
	panel.size = Vector2(panel.size.x, ph)
	panel.position.y = roundf(top)
	panel.pivot_offset = panel.size / 2.0


## True while the plate is open (not while it plays its closing motion).
func is_open() -> bool:
	return panel != null and panel.is_open()


## Opens or closes the appendix.
func toggle() -> void:
	if is_open():
		close_box()
	else:
		open_box()


## Opens the appendix (every other top-strip popover closes first) over its veil.
func open_box() -> void:
	if gs != null:
		gs.menu.close_popups()
	Sfx.play("select")
	layout(host.size.x)
	veil.visible = true
	panel.visible = true
	GameChat.raise_for_input(veil)
	GameChat.raise_for_input(panel)
	panel.appear()
	scroll.scroll_vertical = 0
	if gs != null:
		gs.hover.clear()
	GameMenu.hold_lit(button, true)   # O30 (owner, 7 Dec 2026): the button stays lit while its popover is open


## Closes the appendix with the house closing motion; the veil goes at once (clicks reach the board again).
func close_box() -> void:
	if not is_open():
		return
	veil.visible = false
	GameMenu.hold_lit(button, false)
	panel.dismiss()


## A press anywhere off the plate (on the veil, the top strip's buttons included) closes it and goes no further.
func _on_veil_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		veil.accept_event()
		if (ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			close_box()


## Owner, 9 Dec 2026, batch 4: the appendix's book on a series page's top bar (the deck choice, the draft, rewards),
## beside the cog as the field's book is beside its Menu button: the cog's bare icon look (GameChat.PageTool's), lit
## while the appendix is open. A press toggles it.
class PageTool extends GiltIconButton:
	## Icon size: the cog's (SeriesPage.COG_PX).
	const PX := 20.0
	var _gs: GameScreen
	var _own: GameAppendix

	## The book of game screen `screen`'s appendix, or of appendix `own` (the campaign map's, owner 14 Dec 2026, #27).
	func _init(screen: GameScreen = null, own: GameAppendix = null) -> void:
		super("book-open", PX)
		_gs = screen
		_own = own
		tooltip_text = "Appendix"
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pressed.connect(func():
			var a := appendix()
			if a != null:
				a.toggle())

	## The appendix this book opens (null when there is none).
	func appendix() -> GameAppendix:
		if _own != null:
			return _own
		return _gs.appendix if is_instance_valid(_gs) else null

	func _process(_d: float) -> void:
		var a := appendix()
		var open := a != null and a.is_open()
		if held != open:
			held = open


## Keyboard / gamepad while the appendix is open: Up / Down and Page Up / Page Down scroll it, gamepad B (ui_cancel)
## closes it (Esc is taken first by GameScreen._input). Under the plate, so it hears keys before the screen does.
class KeyScroll extends Node:
	var appendix: GameAppendix

	func _unhandled_input(e: InputEvent) -> void:
		if appendix == null or not appendix.is_open():
			return
		var sc := appendix.scroll
		var step := 0
		if e.is_action_pressed("ui_down", true):
			step = GameAppendix.KEY_STEP
		elif e.is_action_pressed("ui_up", true):
			step = -GameAppendix.KEY_STEP
		elif e.is_action_pressed("ui_page_down", true):
			step = int(sc.size.y * 0.85)
		elif e.is_action_pressed("ui_page_up", true):
			step = -int(sc.size.y * 0.85)
		elif e.is_action_pressed("ui_cancel"):
			appendix.close_box()
			get_viewport().set_input_as_handled()
			return
		elif e.is_action_pressed("ui_accept"):
			appendix.toggle_all()
			get_viewport().set_input_as_handled()
			return
		if step != 0:
			sc.scroll_vertical += step
			get_viewport().set_input_as_handled()


## One section of the appendix that folds (owner, 10 Dec 2026 (b)): its head (FoldHead: the section label, its fading
## gold line and a chevron at the line's end, pointing down while closed and up while open) over its content in a
## clipping body. A click on the head opens or closes it: the body's height and the content's opacity ease over the
## slide motion (instant under reduce motion) and the chevron turns; `changed` fires on every step so the plate
## follows.
class Fold extends VBoxContainer:
	## Emitted while the section opens or closes (each step of the motion).
	signal changed

	## The section's title ("Buffs").
	var title := ""
	## The clickable head.
	var head: FoldHead
	## The clipping body and the content inside it.
	var body: FoldBody
	var content: Control
	## True when open (the target, already while the motion plays).
	var open := false
	var _tw: Tween

	func _init(p_title: String, p_content: Control, p_open: bool) -> void:
		title = p_title
		content = p_content
		open = p_open
		add_theme_constant_override("separation", 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		head = FoldHead.new(p_title)
		head.name = "Head"
		head.pressed.connect(toggle)
		add_child(head)
		body = FoldBody.new()
		body.name = "Body"
		add_child(body)
		var pad := VBoxContainer.new()
		pad.name = "Content"
		pad.add_theme_constant_override("separation", 0)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(GameAppendix._gap(GameAppendix.FOLD_TOP))
		if p_content.get_parent() != null:
			p_content.get_parent().remove_child(p_content)
		pad.add_child(p_content)
		pad.add_child(GameAppendix._gap(GameAppendix.FOLD_BOTTOM))
		body.add_child(pad)
		_apply(1.0 if open else 0.0)

	## How far open the body is (0 closed .. 1 open), as drawn now.
	func openness() -> float:
		return body.k

	## Opens or closes the section; animated unless `animate` is false or motion is reduced.
	func set_open(on: bool, animate: bool = true) -> void:
		if on == open and (_tw == null or not _tw.is_valid()):
			_apply(1.0 if on else 0.0)
			return
		open = on
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if not animate or UIStyle.reduce_motion or not is_inside_tree():
			_apply(1.0 if on else 0.0)
			return
		_tw = create_tween()
		UIStyle.tween_token(_tw, self, "_k", 1.0 if on else 0.0, "slide")

	## A click on the head: the other way, with its sound.
	func toggle() -> void:
		Sfx.play("toggle_off" if open else "toggle_on")
		set_open(not open)

	var _k: float:
		get:
			return body.k
		set(v):
			_apply(v)

	func _apply(k: float) -> void:
		body.k = clampf(k, 0.0, 1.0)
		body.update_minimum_size()
		content.get_parent().modulate.a = clampf(k * 1.25 - 0.25, 0.0, 1.0)
		body.visible = body.k > 0.0
		head.set_turn(body.k)
		changed.emit()


## A Fold's body: as tall as its content times `k`, the content laid out at its full height and clipped.
class FoldBody extends Container:
	## How far open (0 .. 1).
	var k := 1.0

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _get_minimum_size() -> Vector2:
		if get_child_count() == 0:
			return Vector2.ZERO
		var m := (get_child(0) as Control).get_combined_minimum_size()
		return Vector2(m.x, roundf(m.y * k))

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN and get_child_count() > 0:
			var c := get_child(0) as Control
			fit_child_in_rect(c, Rect2(Vector2.ZERO, Vector2(size.x, c.get_combined_minimum_size().y)))


## A Fold's head: the section label in gold capitals, its fading gold line and a chevron at the line's end. Hover
## brightens the label, line and chevron; the chevron turns from down (closed) to up (open) with the body.
class FoldHead extends Button:
	## Row height and the chevron's side (px).
	const H := 30.0
	const CHEVRON := 16.0
	var section: GiltSection
	var chevron: TextureRect
	var _hover_k := 0.0
	var _hover_tw: Tween

	func _init(p_title: String) -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, H)
		set_meta(Sfx.BUTTON_META, "none")   # the Fold plays toggle_on / toggle_off itself
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var row := HBoxContainer.new()
		row.name = "Row"
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(row)
		section = GiltSection.new(p_title, GameAppendix.SECTION_FS)
		section.name = "Section"
		section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		section.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(section)
		# The chevron sits in a plain holder: a container resets its children's rotation as it lays them out.
		var holder := Control.new()
		holder.name = "ChevronSlot"
		holder.custom_minimum_size = Vector2(CHEVRON, CHEVRON)
		holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(holder)
		chevron = TextureRect.new()
		chevron.name = "Chevron"
		chevron.texture = Gilt.icon("chevron-down")
		chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chevron.size = Vector2(CHEVRON, CHEVRON)
		chevron.pivot_offset = Vector2(CHEVRON, CHEVRON) / 2.0
		chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(chevron)
		mouse_entered.connect(func(): _hover(true))
		mouse_exited.connect(func(): _hover(false))
		_paint()

	## The section's label text ("BUFFS").
	func label_text() -> String:
		return section.title.text

	## Turns the chevron with the body (0 closed: down .. 1 open: up).
	func set_turn(k: float) -> void:
		chevron.rotation = PI * k

	func _hover(on: bool) -> void:
		if _hover_tw != null and _hover_tw.is_valid():
			_hover_tw.kill()
		if not is_inside_tree():
			_hover_k = 1.0 if on else 0.0
			_paint()
			return
		_hover_tw = create_tween()
		_hover_tw.tween_method(func(v: float) -> void:
			_hover_k = v
			_paint(), _hover_k, 1.0 if on else 0.0, UIStyle.motion("hover" if on else "hover_out"))

	func _paint() -> void:
		var c := Gilt.GOLD.lerp(Gilt.GOLD_HI, _hover_k)
		section.title.add_theme_color_override("font_color", c)
		chevron.modulate = Color(c, 0.75 + 0.25 * _hover_k)
		section.modulate = Color(1, 1, 1, 1).lerp(Color(1.12, 1.12, 1.12, 1), _hover_k)


## One Type cycle (`types`, each strong against the next, the last against the first) as a wheel: a gold-ringed
## medallion per Type with its icon and a glow in its colour, evenly round a circle clockwise (two at the top for an
## even count, one for an odd one), joined by curved arrows in the colour of the Type that is strong; each Type's
## name above or below its medallion, and the cycle's title with "strong against" in the middle. Click-through.
class TypeWheel extends Control:
	## Medallion radius and icon side (px).
	const MEDALLION_R := 39.0
	const ICON := 44.0
	## Wheel radius by Type count (the design's 4-cycle and 3-cycle), else DEFAULT_R.
	const RADIUS := {4: 117.7, 3: 112.0}
	const DEFAULT_R := 115.0
	## Wheel centre in this control, by Type count: the design's two halves (the 3-cycle sits lower).
	const CENTRE := {4: Vector2(183.0, 190.0), 3: Vector2(196.0, 216.0)}
	## Names: px between the medallion's edge and the name's middle; size and tracking.
	const NAME_OFF := 18.5
	const NAME_FS := 15
	const NAME_TRACK := 2.0
	## Middle: the title (Cinzel), "strong against" under it (Cormorant italic), offsets from the centre.
	const TITLE_FS := 14
	const TITLE_TRACK := 4.0
	const TITLE_DY := -17.0
	const SUB_FS := 11
	const SUB_DY := 5.0
	const SUB := "strong against"
	## Arrows: room left at each medallion, line widths, head length and half-width.
	const ARROW_GAP := 3.0
	const ARROW_W := 2.6
	const ARROW_GLOW_W := 8.0
	const HEAD_L := 11.0
	const HEAD_HW := 6.0

	## The Types, in cycle order.
	var types: Array = []
	## The cycle's title ("Elemental").
	var title := ""

	func _init(p_types: Array, p_title: String) -> void:
		types = p_types
		title = p_title
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## Centre of the wheel in this control.
	func centre() -> Vector2:
		return CENTRE.get(types.size(), size / 2.0)

	## Radius of the wheel.
	func radius() -> float:
		return float(RADIUS.get(types.size(), DEFAULT_R))

	## Angle (radians, clockwise from +x) of Type `i`'s medallion.
	func angle_of(i: int) -> float:
		var n := maxi(1, types.size())
		var start := -PI / 2.0 - (PI / float(n) if n % 2 == 0 else 0.0)
		return start + TAU * float(i) / float(n)

	## Centre of Type `i`'s medallion.
	func medallion_at(i: int) -> Vector2:
		var a := angle_of(i)
		return centre() + Vector2(cos(a), sin(a)) * radius()

	func _draw() -> void:
		var n := types.size()
		if n == 0:
			return
		var c := centre()
		var soft := FxStatusArt.soft_texture()
		for i in n:
			var p := medallion_at(i)
			var g := MEDALLION_R * 1.9
			draw_texture_rect(soft, Rect2(p - Vector2(g, g), Vector2(g, g) * 2.0), false, Color(Gilt.type_color(String(types[i])), 0.34))
		for i in n:
			_arrow(i, (i + 1) % n)
		for i in n:
			_medallion(String(types[i]), medallion_at(i))
		var hf := Gilt.heading_font(NAME_TRACK, 700)
		for i in n:
			var t := String(types[i])
			var p := medallion_at(i)
			var up := p.y < c.y - 1.0
			var y := p.y + (-1.0 if up else 1.0) * (MEDALLION_R + NAME_OFF)
			_text(hf, t.to_upper(), Vector2(p.x, y), NAME_FS, Gilt.type_color(t), 0.85)
		if title != "":
			_text(Gilt.heading_font(TITLE_TRACK, 600), title.to_upper(), c + Vector2(0, TITLE_DY), TITLE_FS, Gilt.IVORY, 0.85)
		_text(Gilt.label_font(1.5, 500), SUB, c + Vector2(0, SUB_DY), SUB_FS, Gilt.DIM, 0.0)

	## `s` centred on `at` (its middle), with the design's soft drop shadow when `shadow_a` > 0.
	func _text(f: Font, s: String, at: Vector2, fs: int, col: Color, shadow_a: float) -> void:
		var sz := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var base := Vector2(at.x - sz.x / 2.0, at.y + (f.get_ascent(fs) - f.get_descent(fs)) / 2.0)
		if shadow_a > 0.0:
			draw_string(f, base + Vector2(0, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, shadow_a))
		draw_string(f, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	## A medallion: a dark disc with a soft lift in the middle, a gold ring with a lit top, the Type's icon.
	func _medallion(t: String, p: Vector2) -> void:
		var r := MEDALLION_R
		draw_circle(p + Vector2(0, 3), r + 1.5, Color(0, 0, 0, 0.45), true, -1.0, true)
		draw_circle(p, r, Color("120f0c"), true, -1.0, true)
		draw_texture_rect(FxStatusArt.soft_texture(), Rect2(p - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8), false, Color(1, 0.92, 0.8, 0.07))
		draw_arc(p, r - 1.5, 0.0, TAU, 72, Gilt.GOLD_D, 3.4, true)
		draw_arc(p, r - 1.5, PI * 1.05, PI * 1.95, 40, Gilt.GOLD_HI, 2.0, true)
		draw_arc(p, r - 1.5, PI * 0.15, PI * 0.85, 40, Color(Gilt.GOLD, 0.8), 1.6, true)
		draw_arc(p, r - 3.8, 0.0, TAU, 72, Color(0, 0, 0, 0.55), 1.0, true)
		draw_arc(p, r + 0.4, 0.0, TAU, 72, Color("2a1c0c"), 1.0, true)
		var tex := Gilt.type_icon(t)
		if tex != null:
			draw_texture_rect(tex, Rect2(p - Vector2(ICON, ICON) / 2.0, Vector2(ICON, ICON)), false)

	## The curved arrow from Type `a`'s medallion to Type `b`'s along the wheel, in `a`'s colour, with a glow.
	func _arrow(a: int, b: int) -> void:
		var c := centre()
		var r := radius()
		var a0 := angle_of(a)
		var a1 := angle_of(b)
		if a1 <= a0:
			a1 += TAU
		var trim := 2.0 * asin(clampf((MEDALLION_R + ARROW_GAP) / (2.0 * r), 0.0, 1.0))
		var s0 := a0 + trim
		var tip := a1 - trim
		var base := tip - HEAD_L / r
		if base <= s0:
			return
		var col := Gilt.type_color(String(types[a]))
		var pts := PackedVector2Array()
		var steps := 28
		for j in steps + 1:
			var q := lerpf(s0, base + 0.6 / r, float(j) / float(steps))
			pts.append(c + Vector2(cos(q), sin(q)) * r)
		draw_polyline(pts, Color(col, 0.16), ARROW_GLOW_W, true)
		draw_polyline(pts, Color(col, 0.95), ARROW_W, true)
		var tp := c + Vector2(cos(tip), sin(tip)) * r
		var bp := c + Vector2(cos(base), sin(base)) * r
		var dir := (tp - bp).normalized()
		var nrm := dir.orthogonal()
		var head := PackedVector2Array([tp + dir * 1.0, bp + nrm * HEAD_HW, bp - nrm * HEAD_HW])
		draw_colored_polygon(PackedVector2Array([tp + dir * 3.0, bp + nrm * (HEAD_HW + 2.5) - dir * 2.0, bp - nrm * (HEAD_HW + 2.5) - dir * 2.0]), Color(col, 0.16))
		draw_colored_polygon(head, Color(col, 0.95))


## The Appendix button's icon: an open book in gold (two pages on a spine with ruled lines), with a
## soft dark under-stroke; brighter while the button is hovered. Click-through. The house style of
## the Menu button's MenuGlyph.
class BookGlyph extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var b := get_parent() as BaseButton
		var lit := b != null and b.is_hovered()
		var col := UIStyle.GOLD_HI if lit else UIStyle.GOLD
		var s := minf(size.x, size.y)
		var c := size / 2.0
		var hw := s * 0.3          # half the book's width
		var top := c.y - s * 0.2
		var bot := c.y + s * 0.2
		var dip := s * 0.05        # the pages sag towards the spine
		var th := maxf(1.5, s * 0.05)
		for side in [-1.0, 1.0]:
			var outer: float = c.x + side * hw
			var page := PackedVector2Array([Vector2(c.x, top + dip), Vector2(outer, top), Vector2(outer, bot), Vector2(c.x, bot + dip)])
			draw_colored_polygon(page, Color(col.darkened(0.72), 0.95))
			var rim := PackedVector2Array(page)
			rim.append(page[0])
			draw_polyline(rim, Color(0, 0, 0, 0.5), th + 1.0, true)
			draw_polyline(rim, col, th, true)
			for i in 3:
				var y := top + s * (0.1 + 0.09 * i)
				var x0: float = c.x + side * s * 0.06
				var x1: float = outer - side * s * 0.06
				draw_line(Vector2(x0, y + dip * 0.6), Vector2(x1, y), Color(col, 0.75), maxf(1.0, th * 0.6), true)
