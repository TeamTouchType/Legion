class_name PromptResponseStrip
extends RefCounted
## What a response prompt shows between its question and its declines. A Trap response, or an effect reacting to an
## event: the triggering card as one compact row, a chevron, and an AnswerTile per answer. A Transform offer: its two
## forms as rows (one row of small cards in the top strip). Nothing for any other choice.

## Width of the triggering card in its row, and in a compact or tight column or the top strip; its name's size.
const TRIGGER_CARD := 40.0
const TRIGGER_CARD_SMALL := 34.0
const TRIGGER_NAME_PX := 14
const CHEVRON_H := 16.0
## The gap between two tiles.
const TILE_SEP := 8
## The pane's height apart from its tiles, guessed before it is first measured (the first share of the column a tile
## gets; `refit` then sizes the tiles to the column exactly).
const REST_GUESS := 330.0
## The entrance (s): each part fades in and its cards settle from INTRO_SCALE, one part after the other.
const INTRO_S := 0.22
const INTRO_STAGGER := 0.09
const INTRO_SCALE := 0.9
## A Transform form's row: its card, the card in a compact column, the name's start and floor sizes, the arrow's height.
const FORM_CARD := Vector2(52, 78)
const FORM_CARD_COMPACT := Vector2(44, 66)
const FORM_NAME_PX := 15
const FORM_NAME_MIN_PX := 11
const FORM_ARROW_H := 20.0
## The same two forms in the top strip: the card, the name's start and floor sizes, the arrow's width.
const FIGURE_CARD := Vector2(36, 54)
const FIGURE_NAME_PX := 12
const FIGURE_NAME_MIN_PX := 9
const FIGURE_ARROW_W := 22.0
## Caption of each Transform form.
const FORM_CAPTIONS := {"transform_from": "Now", "transform_to": "Transforms into"}

## The well holding the triggering card, or the Transform forms.
var mention_box: PanelContainer
## Row of the triggering card (or of both forms, in the top strip), and the column of the forms' rows.
var mention_row: HBoxContainer
var respond_col: VBoxContainer
## The choices under the well: the chevron, then a column of AnswerTiles.
var trap_box: VBoxContainer
var trap_chevron: PromptMarks.TrapChevron
var trap_tiles: VBoxContainer
## A Transform prompt's hover comparison of its two forms (beside the pane).
var transform_compare: TransformCompare

var _gs: GameScreen
var _panel: PromptPlate
var _peek: PromptPeek
var _filled := false
## Whether the cards were built for the top strip (one row) or the side column.
var _built_top := false
## The option indices the tiles answer (no answer button is made for them).
var _tile_opts: Dictionary = {}
## The height one tile may take, for the prompt and column of `_room_key`, and the heights already tried for it (never
## tried twice, so the fit cannot swing back and forth).
var _tile_room: float = AnswerTile.MAX_ROOM
var _room_key: int = 0
var _rooms_tried: Array = []
## The prompt whose parts last played their entrance (it plays once per prompt).
var _intro_pid: int = -2
## My card on the Field lit while its tile is hovered.
var _lit: CardWidget = null


func _init(screen: GameScreen, peek: PromptPeek) -> void:
	_gs = screen
	_peek = peek


## Builds the (hidden) well, choice column and Transform comparison; the first two go into `col` of the pane `panel`.
func build(panel: PromptPlate, col: VBoxContainer) -> void:
	_panel = panel
	mention_box = PanelContainer.new()
	var sb := UIStyle.inset_style(Color(0.045, 0.035, 0.025, 0.92), 8, 0.2)
	UIStyle.pad(sb, "md", "sm")
	mention_box.add_theme_stylebox_override("panel", sb)
	mention_box.visible = false
	mention_box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(mention_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mention_box.add_child(v)
	mention_row = HBoxContainer.new()
	mention_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mention_row.add_theme_constant_override("separation", 4)
	mention_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(mention_row)
	respond_col = VBoxContainer.new()
	respond_col.add_theme_constant_override("separation", 6)
	respond_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(respond_col)
	trap_box = VBoxContainer.new()
	trap_box.name = "TrapChoices"
	trap_box.add_theme_constant_override("separation", 2)
	trap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trap_box.visible = false
	col.add_child(trap_box)
	trap_chevron = PromptMarks.TrapChevron.new()
	trap_chevron.custom_minimum_size = Vector2(0, CHEVRON_H)
	trap_box.add_child(trap_chevron)
	trap_tiles = VBoxContainer.new()
	trap_tiles.name = "AnswerTiles"
	trap_tiles.add_theme_constant_override("separation", TILE_SEP)
	trap_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trap_box.add_child(trap_tiles)
	transform_compare = TransformCompare.new()
	_gs.add_child(transform_compare)


# ---------------------------------------------------------------- showing a prompt

## Shows the cards of prompt `pd` (none for a choice that mentions no card), laid out for the top strip when `top`.
func render(pd: Dictionary, top: bool) -> void:
	var ms := PromptRules.mentions_for(pd)
	_filled = not ms.is_empty()
	_built_top = top
	mention_box.visible = _filled
	GameUi.clear(mention_row)
	GameUi.clear(respond_col)
	GameUi.clear(trap_tiles)
	trap_box.visible = false
	_tile_opts = {}
	if not _filled:
		transform_compare.disarm()
		return
	var cause := ms.filter(func(e): return String(e.get("role", "")) != "response")
	if PromptRules.on_tiles(pd):
		transform_compare.disarm()
		_render_tiles(pd, cause, ms.filter(func(e): return String(e.get("role", "")) == "response"))
		return
	_arm_compare(cause)
	for i in cause.size():
		if top:
			if i > 0:
				mention_row.add_child(_figure_arrow())
			mention_row.add_child(_figure(cause[i]))
		else:
			if i > 0:
				respond_col.add_child(_form_arrow())
			respond_col.add_child(_form_row(cause[i]))
	mention_row.visible = top and mention_row.get_child_count() > 0
	respond_col.visible = not top


## Builds the cards of `pd` again when they were built for the other place (the side column, the top strip).
func move_to(pd: Dictionary, top: bool) -> void:
	if _filled and _built_top != top:
		render(pd, top)


## The pane shows no choice: the Transform comparison goes.
func disarm() -> void:
	transform_compare.disarm()


## True when option `idx` is answered by a tile.
func answers(idx: int) -> bool:
	return _tile_opts.has(idx)


## The choice tiles for causes `cause` and responses `resp` of `pd`. A lone reaction to its own card's event (its own
## Summon) shows no trigger row: it would show the same card twice. A response with no option of its own is a tile that
## cannot be pressed.
func _render_tiles(pd: Dictionary, cause: Array, resp: Array) -> void:
	var trig := PromptRules.trap_trigger(cause)
	if resp.size() == 1 and not trig.is_empty() and int((trig.get("card", {}) as Dictionary).get("uid", -1)) != -1 \
			and int((trig.get("card", {}) as Dictionary).get("uid", -1)) == int((resp[0].get("card", {}) as Dictionary).get("uid", -2)):
		trig = {}
	var figs: Array = []
	if not trig.is_empty():
		var row := _trigger_row(trig)
		mention_row.add_child(row)
		figs.append(row)
	mention_row.visible = not trig.is_empty()
	mention_box.visible = mention_row.visible
	respond_col.visible = false
	var answer_count := resp.filter(func(e): return (e as Dictionary).has("i")).size()
	for e in resp:
		trap_tiles.add_child(_choice_tile(pd, e, answer_count))
	trap_chevron.visible = mention_row.visible and not resp.is_empty()
	if trap_chevron.visible:
		figs.append(trap_chevron)
	figs.append_array(trap_tiles.get_children())
	trap_box.visible = not resp.is_empty()
	var pid := int(pd.get("id", -1))
	if pid != _intro_pid:
		_intro_pid = pid
		play_intro(figs)


## The triggering card's row: the card (hover shows it in Card details; right-click inspects it) and its name beside it.
## An opponent's hidden card stays hidden: its back, named only "Set Spell/Trap" or "Hidden card".
func _trigger_row(e: Dictionary) -> Control:
	var c: Dictionary = e.get("card", {})
	var row := HBoxContainer.new()
	row.name = "TrapTrigger"
	row.add_theme_constant_override("separation", int(AnswerTile.GAP))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("role", String(e.get("role", "")))
	var w := _small_card(c)
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w.tooltip_text = ""
	w.mouse_entered.connect(func(): _peek.peek(w, true))
	w.mouse_exited.connect(func(): _peek.peek(w, false))
	row.add_child(w)
	CardShadow.attach(w, 8.0, 3.0, Color(0, 0, 0, 0.7))
	var hidden := bool(c.get("hidden", false)) or not c.has("name")
	var nm := ("Set Spell/Trap" if String(c.get("zone", "")) == "backrow" else "Hidden card") if hidden else String(c.get("name", ""))
	var l := Gilt.heading(nm, TRIGGER_NAME_PX, Gilt.GOLD_L, 1.0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD   # between words only
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(40, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("name", true)
	row.add_child(l)
	return row


## The choice tile of responding entry `e` (PromptRules.mentions_for) of my prompt `pd`, `answer_count` entries having an
## option. Its text is the reacting effect's ("effect"), else a Trap's effect. Pressing it picks its option (a Trap's
## "Activate <card>", a triggered effect to resolve next, the Yes of a reaction); it is Enter's answer when it is the
## prompt's only main answer. An entry with no option is a passive tile (read and peeked, never pressed).
func _choice_tile(pd: Dictionary, e: Dictionary, answer_count: int) -> AnswerTile:
	var c: Dictionary = e.get("card", {})
	var label := String(e.get("label", ""))
	var text := String(e["effect"]) if e.has("effect") else PromptRules.response_effect_text(c)
	var t := AnswerTile.new(PromptRules.pane_view(c), String(c.get("name", "")), text, label)
	t.inspect.connect(func(): _gs.inspect.inspect_widget(t.card))
	t.mouse_entered.connect(_tile_hover.bind(t, c, true))
	t.mouse_exited.connect(_tile_hover.bind(t, c, false))
	if not e.has("i"):
		t.set_passive()
		return t
	var idx := int(e["i"])
	t.set_meta(PromptRules.OPTION_META, idx)
	t.set_meta("activate", true)
	_tile_opts[idx] = true
	var o := {"label": label, "card": c}
	for x in pd.get("options", []):
		if int(x["i"]) == idx:
			o = x
	if PromptRules.is_main_answer(pd, o, answer_count, false):
		t.set_meta(PromptRules.MAIN_META, true)
	t.pressed.connect(_gs.selection.pick_option.bind(idx))
	return t


## Hovering a tile shows its card in Card details, lights it on the Field and makes it the option under the pointer (as
## an answer button does); leaving undoes all three.
func _tile_hover(t: AnswerTile, c: Dictionary, on: bool) -> void:
	if not is_instance_valid(t):
		return
	_peek.peek(t.card, on)
	_light(c, on)
	if t.has_meta(PromptRules.OPTION_META):
		var idx := int(t.get_meta(PromptRules.OPTION_META))
		if on:
			_gs.targeting.hover_opt = idx
		elif _gs.targeting.hover_opt == idx:
			_gs.targeting.hover_opt = -1


## Lights (or stops lighting) the responding card `c` on the Field with a gold glow while its tile is hovered.
func _light(c: Dictionary, on: bool) -> void:
	unlight()
	var zone := String(c.get("zone", ""))
	if not on or _gs == null or _gs.board == null or not (zone in ["backrow", "unit", "power"]):
		return
	var it := _gs.fx_slot_item(int(c.get("ctl", _gs.me())), zone, int(c.get("slot", -1)))
	var w := it.get("widget") as CardWidget
	if w == null or not w.is_visible_in_tree() or int(w.view.get("uid", -1)) != int(c.get("uid", -2)):
		return
	_lit = w
	var tw := UIStyle.restart_tween(w, &"trap_tile_glow_tw")
	tw.tween_property(w, "fx_glow", Color(Gilt.GOLD_HI, 0.9), UIStyle.motion("hover"))


## The lit Field card (if any) fades back.
func unlight() -> void:
	if _lit != null and is_instance_valid(_lit) and _lit.is_inside_tree():
		var tw := UIStyle.restart_tween(_lit, &"trap_tile_glow_tw")
		tw.tween_property(_lit, "fx_glow", Color(Gilt.GOLD_HI, 0.0), UIStyle.motion("hover_out"))
	_lit = null


## The prompt comes in one part after another (the triggering card, the chevron, each tile). Nothing moves under Reduce
## motion.
func play_intro(figs: Array) -> void:
	if UIStyle.reduce_motion:
		return
	for i in figs.size():
		var f := figs[i] as Control
		f.modulate.a = 0.0
		var tw := f.create_tween()
		tw.tween_interval(INTRO_STAGGER * i)
		tw.tween_property(f, "modulate:a", 1.0, INTRO_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for n in f.find_children("*", "CardWidget", true, false):
			var cw := n as CardWidget
			cw.scale = Vector2.ONE * INTRO_SCALE
			var st := cw.create_tween()
			st.tween_interval(INTRO_STAGGER * i)
			st.tween_property(cw, "scale", Vector2.ONE, INTRO_S + 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The next prompt plays its entrance even when it is the one shown last.
func forget_intro() -> void:
	_intro_pid = -2


# ---------------------------------------------------------------- a Transform's two forms

## A small card of the strip; a right click inspects it.
func _small_card(c: Dictionary) -> CardWidget:
	var w := CardWidget.new().setup(PromptRules.pane_view(c), "mini")
	w.auto_hover = false
	w.set_meta("mention", true)
	w.right_pressed.connect(func(cw): _gs.inspect.inspect_widget(cw))
	return w


## Arms the hover comparison with the prompt's "Now" and "Transforms into" cards.
func _arm_compare(cause: Array) -> void:
	var from := {}
	var to := {}
	for e in cause:
		match String(e.get("role", "")):
			"transform_from": from = e.get("card", {})
			"transform_to": to = e.get("card", {})
	if from.is_empty() or to.is_empty():
		transform_compare.disarm()
		return
	transform_compare.arm(PromptRules.pane_view(from), PromptRules.pane_view(to), mention_box, _panel)


## One form in the side column: its card (click or right-click to inspect it, hover to compare both forms large), its
## caption, its name and its stats.
func _form_row(e: Dictionary) -> Control:
	var role := String(e.get("role", ""))
	var c: Dictionary = e.get("card", {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("transform_row", role)
	var w := _small_card(c)
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	w.pressed.connect(func(cw): _gs.inspect.inspect_widget(cw))
	w.mouse_entered.connect(_form_glow.bind(w, true))
	w.mouse_exited.connect(_form_glow.bind(w, false))
	row.add_child(w)
	GameUi.resize_card(w, FORM_CARD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var cap := UIStyle.label(String(FORM_CAPTIONS.get(role, role.capitalize())).to_upper(), 11,
		TransformGlyph.COLOR if role == "transform_to" else UIStyle.MUTED)
	cap.add_theme_font_override("font", UIStyle.font_bold())
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cap)
	var nm := String(c.get("name", ""))
	var name_l := UIStyle.label(nm, FORM_NAME_PX, UIStyle.GOLD_HI, true, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_l.max_lines_visible = 2
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = nm
	name_l.mouse_filter = Control.MOUSE_FILTER_PASS
	name_l.set_meta("ename", true)
	v.add_child(name_l)
	var st := UIStyle.label(PromptRules.transform_stats(c), 13, UIStyle.TEXT, true)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.set_meta("estats", true)
	v.add_child(st)
	return row


## The Transform arrow between the two rows, under the cards' centres.
func _form_arrow() -> Control:
	var a := TransformCompare.TransformArrow.new()
	a.down = true
	a.custom_minimum_size = Vector2(FORM_CARD.x, FORM_ARROW_H)
	a.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	a.set_meta("transform_arrow", true)
	return a


func _form_glow(w: CardWidget, on: bool) -> void:
	if not is_instance_valid(w):
		return
	var tw := UIStyle.restart_tween(w, &"transform_glow_tw")
	tw.tween_property(w, "fx_glow", Color(TransformGlyph.COLOR, 0.85 if on else 0.0), UIStyle.motion("hover" if on else "hover_out"))


## One form in the top strip: its card with its caption and name beneath (the name wraps onto a second line before it is
## cut; the full name is its tooltip).
func _figure(e: Dictionary) -> Control:
	var role := String(e.get("role", ""))
	var c: Dictionary = e.get("card", {})
	var fig := VBoxContainer.new()
	fig.add_theme_constant_override("separation", 1)
	fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fig.set_meta("role", role)
	var caption := String(FORM_CAPTIONS.get(role, role.capitalize()))
	var w := _small_card(c)
	w.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	w.pressed.connect(func(cw): _gs.inspect.inspect_widget(cw))
	w.tooltip_text = "%s\n%s" % [caption, CardWidget.tooltip_for(c)]
	fig.add_child(w)
	var role_l := UIStyle.label(caption.to_upper(), 10, UIStyle.MUTED)
	role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	role_l.set_meta("role_caption", true)
	fig.add_child(role_l)
	var nm := String(c.get("name", ""))
	var name_l := UIStyle.label(nm, FIGURE_NAME_PX, UIStyle.GOLD_HI, true, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD   # between words only
	name_l.set_meta("name", true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.max_lines_visible = 2
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = nm
	name_l.mouse_filter = Control.MOUSE_FILTER_PASS
	fig.add_child(name_l)
	return fig


func _figure_arrow() -> Control:
	var arrow := PromptMarks.FormArrow.new()
	arrow.custom_minimum_size = Vector2(FIGURE_ARROW_W, 0)
	arrow.size_flags_vertical = Control.SIZE_FILL
	return arrow


# ---------------------------------------------------------------- fitting the pane

## Sizes the strip for a pane `w` wide. `small`: the pane is compact (or tight, or in the top strip).
func fit(w: float, small: bool) -> void:
	if not _filled:
		return
	var inner := w - _panel.chrome_size().x
	if PromptRules.on_tiles(_gs.pending()):
		_fit_tiles(inner, small)
	elif _built_top:
		_fit_figures(inner - 12.0)
	else:
		_fit_forms(inner - 12.0, small)


## The triggering card's row, then each tile in the room it has (the least room in the top strip).
func _fit_tiles(inner: float, small: bool) -> void:
	var sb := mention_box.get_theme_stylebox("panel")
	var row_w := inner - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT)
	var tc := TRIGGER_CARD_SMALL if small else TRIGGER_CARD
	for row in mention_row.get_children():
		for n in (row as Node).get_children():
			if n is CardWidget:
				GameUi.resize_card(n, Vector2(tc, roundf(tc / GiltCardFace.ASPECT)))
			elif n is Label and n.has_meta("name"):
				AnswerTile.fit_name(n as Label, row_w - tc - AnswerTile.GAP, TRIGGER_NAME_PX, AnswerTile.NAME_MIN_PX)
	var room := AnswerTile.MIN_ROOM if _built_top else _tile_room
	for t in trap_tiles.get_children():
		(t as AnswerTile).fit(inner, room)


## The two forms share the row, the names wrapping in each one's share.
func _fit_figures(inner: float) -> void:
	var figs := mention_row.get_children().filter(func(n): return n.has_meta("role"))
	var arrows := mention_row.get_children().filter(func(n): return n is PromptMarks.FormArrow)
	var share := inner
	if not figs.is_empty():
		share = floorf((inner - arrows.size() * (FIGURE_ARROW_W + 4.0)) / figs.size()) - 4.0
	for a in arrows:
		(a as PromptMarks.FormArrow).card_h = FIGURE_CARD.y
		(a as Control).queue_redraw()
	for f in figs:
		var fw := maxf(FIGURE_CARD.x + 8.0, share)
		(f as Control).custom_minimum_size.x = fw
		for n in (f as Node).get_children():
			if n is CardWidget:
				GameUi.resize_card(n, FIGURE_CARD)
			elif n is Label and n.has_meta("name"):
				AnswerTile.fit_name(n as Label, fw, FIGURE_NAME_PX, FIGURE_NAME_MIN_PX)


func _fit_forms(inner: float, small: bool) -> void:
	var sz := FORM_CARD_COMPACT if small else FORM_CARD
	for row in respond_col.get_children():
		if row.has_meta("transform_arrow"):
			(row as Control).custom_minimum_size = Vector2(sz.x, FORM_ARROW_H * (0.7 if small else 1.0))
			continue
		for n in (row as Node).get_children():
			if n is CardWidget:
				GameUi.resize_card(n, sz)
			elif n is VBoxContainer:
				for l in (n as Node).get_children():
					if l.has_meta("ename"):
						AnswerTile.fit_name(l as Label, inner - sz.x - 10.0, FORM_NAME_PX, FORM_NAME_MIN_PX)


## Gives the tiles their first share of a side column `col_h` tall, once per prompt and column (`key`).
func start_column(key: int, col_h: float) -> void:
	if key == _room_key:
		return
	_room_key = key
	var n := maxi(1, trap_tiles.get_child_count())
	_tile_room = clampf(floorf((col_h - REST_GUESS - (n - 1) * TILE_SEP) / n), AnswerTile.MIN_ROOM, AnswerTile.MAX_ROOM)
	_rooms_tried = [_tile_room]


## Once the pane has settled in the side column of `key`, gives each tile the share of the column the rest of the pane
## leaves it, down to `bottom`: the tiles shrink until all of them fit, or grow back to show more. Returns true when the
## share changed (the pane must be laid out again).
func refit(key: int, bottom: float) -> bool:
	if key != _room_key or _built_top or not shows_tiles():
		return false
	var n := trap_tiles.get_child_count()
	if n == 0:
		return false
	# Measured from minimum sizes (the containers' own sizes lag while the panel settles).
	var tiles_h := (n - 1) * TILE_SEP
	for t in trap_tiles.get_children():
		tiles_h += int((t as Control).custom_minimum_size.y)
	var rest := _panel.get_combined_minimum_size().y - tiles_h
	var room := clampf(floorf((bottom - _panel.position.y - rest - (n - 1) * TILE_SEP) / n), AnswerTile.MIN_ROOM, AnswerTile.MAX_ROOM)
	if absf(room - _tile_room) < 1.0 or room in _rooms_tried:
		return false
	_tile_room = room
	_rooms_tried.append(room)
	return true


## True while the strip shows choice tiles.
func shows_tiles() -> bool:
	return _filled and PromptRules.on_tiles(_gs.pending())
