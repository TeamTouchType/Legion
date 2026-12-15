class_name GameActionRow
extends RefCounted
## Action row for the click-selected own card (F02-01/F02-02/F02-04): its legal actions as
## buttons against the card, and running one of them.

## The action buttons (ActionButton, Gilt boxes). Height, gap and the widths of a one- and two-column
## row (px).
const BUTTON_H := 32.0
const BUTTON_GAP := 5.0
const ONE_COL_W := 160.0
const TWO_COL_W := 252.0
## Label size (px) of an action button (Cinzel).
const LABEL_PX := 12

## The host screen this component works on.
var gs: GameScreen
## The row's button box (in the hover layer), or null.
var stack: Control
var _sig: String = ""
## O9: the card whose row is shown (-1: none). A rebuild for the same card (its actions changed
## under it, the keyboard moved) swaps the buttons in place without the entrance motion, so a
## button never slides or fades out from under the pointer.
var _row_uid: int = -1


func _init(screen: GameScreen) -> void:
	gs = screen


## Removes the row.
func clear() -> void:
	if gs.board != null:
		gs.board.set_preview([])
	if stack != null and is_instance_valid(stack):
		stack.queue_free()
	stack = null
	_sig = ""


## Global rect of the row (Rect2() without one).
func stack_rect() -> Rect2:
	if stack == null or not is_instance_valid(stack):
		return Rect2()
	return stack.get_global_rect()


## Action kinds never shown on the card row. J11 (owner feedback 2026-10-22): a sacrifice starts
## from the Sacrifice Unit button under the player plate, so a misclick on a card cannot spend it.
const ROW_HIDDEN := ["sacrifice"]


## Legal actions of a card (only enabled ones; reasons stay in the details panel notes). F8: a
## summon is two actions, one per stance (stance_variants).
func actions_for_card(uid: int) -> Array:
	if gs.locked():
		return []
	var oks := []
	var no_zone: Dictionary = {}
	for a in gs.mv.get("actions", []):
		if a.get("uid", -1) != uid or String(a["t"]) in ROW_HIDDEN:
			continue
		if a["ok"]:
			oks.append_array(stance_variants(a, gs.view.has("tutorial")))
		elif String(a["t"]) in SUMMON_KINDS and String(a.get("reason", "")) == MatchEngine.NO_FREE_UNIT_ZONE and no_zone.is_empty():
			no_zone = a
	# Owner, 9 Dec 2026, batch 4: a summon refused only for want of a free zone shows that (one disabled button)
	# instead of nothing, from the Hand and the Extra Deck alike.
	if not no_zone.is_empty() and not oks.any(func(o): return String(o["t"]) in SUMMON_KINDS):
		var v := no_zone.duplicate()
		v.erase("stance")
		v["label"] = NO_ZONE_LABEL
		v["reason"] = NO_ZONE_LABEL
		v["full"] = MatchEngine.NO_FREE_UNIT_ZONE
		v["icon_kind"] = "no_zone"
		oks.append(v)
	return oks


## The disabled button of a summon with no free zone (actions_for_card).
const NO_ZONE_LABEL := "No free zone"


## F8 (owner, 7 Dec 2026): actions that summon a unit (from the Hand or the Extra Deck).
const SUMMON_KINDS := ["summon", "arcane", "spirit"]
## F8: the two summon answers, in the game's stance words, and their descriptions.
const SUMMON_LABELS := {"atk": "Summon Attack", "def": "Summon Defense"}
const SUMMON_FULL := {"atk": "Summon in Attack stance", "def": "Summon in Defense stance"}


## F8 (owner, 7 Dec 2026): clicking a summonable unit offers "Summon Attack" and "Summon Defense", then
## the zone. A summon action `a` the authority sends without a stance becomes those two actions (each
## carries its stance into the command); one that already names its stance is kept as it is. In the
## tutorial only Attack is offered (its scripted steps summon in Attack stance).
static func stance_variants(a: Dictionary, tutorial: bool = false) -> Array:
	if not (String(a.get("t", "")) in SUMMON_KINDS):
		return [a]
	if a.has("stance"):
		# The authority sends both summon actions itself (MatchView.summon_actions); the tutorial keeps Attack.
		return [] if tutorial and String(a["stance"]) == "def" else [a]
	var out := []
	for st in ["atk", "def"]:
		if st == "def" and tutorial:
			continue
		var v := a.duplicate()
		v["stance"] = st
		v["label"] = SUMMON_LABELS[st]
		var kind := String(a["t"])
		v["full"] = (kind.capitalize() + " " if kind != "summon" else "") + String(SUMMON_FULL[st])
		out.append(v)
	return out


static func _act_sig(acts: Array) -> String:
	var parts := []
	for a in acts:
		parts.append("%s/%s/%s/%s/%s/%s/%s" % [a["t"], a.get("idx", ""), a.get("stance", ""), a.get("mode", ""), a.get("target", ""), a["ok"], a.get("reason", "")])
	return "|".join(parts)


func _row_wanted() -> bool:
	if not gs.row_open or gs.selected_uid == -1 or gs.locked():
		return false
	var it := gs.selection.item_for_uid(gs.selected_uid)
	return not it.is_empty() and it["own"]


## Rebuilds the row only when the selected card's actions (or keyboard focus) changed.
func refresh() -> void:
	if not _row_wanted():
		if stack != null:
			clear()
		return
	var sig := _sig_for(gs.selected_uid, actions_for_card(gs.selected_uid))
	if sig != _sig or stack == null:
		rebuild()


func _sig_for(uid: int, acts: Array) -> String:
	var kb := gs.keyboard
	return _act_sig(acts) + "#%d" % (kb.kb_idx if uid == kb.kb_uid else -1)


## Action row for the click-selected own card. It sits against the card but OUTSIDE its
## body — above a lifted hand card, just below a field card — so the name plate, ATK/DEF and
## status chips stay visible. Buttons carry short labels; the full description is the tooltip
## and lives in the details panel.
func rebuild() -> void:
	# O9: only a row for a newly selected card plays the entrance motion.
	var animate := stack == null or not is_instance_valid(stack) or _row_uid != gs.selected_uid
	clear()
	_row_uid = -1
	if not _row_wanted():
		return
	var uid := gs.selected_uid
	_row_uid = uid
	var it := gs.selection.item_for_uid(uid)
	var acts := actions_for_card(uid)
	_sig = _sig_for(uid, acts)
	if acts.is_empty():
		return
	var tr := gs.hover.shown_rect(it)   # against the card as it shows (lifted, or at rest)
	var kind: String = it["kind"]
	var n := acts.size()
	var hand := kind == "hand"
	var bh := BUTTON_H
	var gap := BUTTON_GAP
	var cols := 1 if (hand or n <= 2) else 2
	var rows := int(ceil(float(n) / float(cols)))
	var w := maxf(tr.size.x, ONE_COL_W if cols == 1 else TWO_COL_W)
	var bw := (w - gap * float(cols - 1)) / float(cols)
	# Owner (21 Oct): labels show whole. A button widens to its longest label instead of cutting it.
	var labels := []
	for a in acts:
		labels.append(String(a["label"]) if a["ok"] else String(a["reason"]))
	bw = maxf(bw, label_fit_width(labels))
	w = bw * float(cols) + gap * float(cols - 1)
	var total := rows * bh + (rows - 1) * gap
	var place := _place(it, tr, w, total)
	var x := place.x
	var top := place.y
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.size = Vector2(w, total)
	box.position = gs.hover_layer.get_global_transform().affine_inverse() * Vector2(x, top)
	var kb := gs.keyboard
	for i in n:
		var a: Dictionary = acts[i]
		var txt: String = String(a["label"]) if a["ok"] else String(a["reason"])
		var kbf: bool = uid == kb.kb_uid and i == kb.kb_idx
		var b := ActionButton.new(txt, String(a.get("icon_kind", a["t"])), String(a.get("stance", "")), kbf)
		b.size = Vector2(bw, bh)
		b.custom_minimum_size = Vector2(bw, bh)
		b.position = Vector2(float(i % cols) * (bw + gap), float(int(i / cols)) * (bh + gap))
		b.tooltip_text = String(a.get("full", a["label"])) + ("" if a["ok"] else "\n" + String(a["reason"]))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if a["ok"] else Control.CURSOR_FORBIDDEN   # L22: a refused action
		# D9: hovering an effect that targets field cards previews the valid targets until the pointer leaves.
		var tg: Array = a.get("targets", [])
		if a["ok"] and not tg.is_empty():
			b.mouse_entered.connect(func(): gs.board.set_preview(tg, uid))
			b.mouse_exited.connect(func(): gs.board.set_preview([]))
		# Owner, 14 Dec 2026 (#1): hovering a direct attack shows its attack indicator (the arrow to the opponent, the
		# verdict and the HP result), as aiming at a unit does.
		var dpv: Dictionary = a.get("preview", {})
		if a["ok"] and not dpv.is_empty():
			b.mouse_entered.connect(func(): gs.preview.show_direct(uid, dpv))
			b.mouse_exited.connect(func(): gs.preview.hide_direct())
		if a["ok"]:
			b.pressed.connect(run_action.bind(uid, a))
		else:
			b.disabled = true
		box.add_child(b)
	gs.hover_layer.add_child(box)
	stack = box
	if animate and not UIStyle.reduce_motion:
		# H2: the plates rise into place one after another (STAGGER apart), fading in.
		var tw := gs.create_tween().set_parallel(true)
		for j in box.get_child_count():
			var bj := box.get_child(j) as Control
			var home := bj.position
			bj.modulate.a = 0.0
			bj.position = home + Vector2(0, -RISE_PX if hand else RISE_PX)
			var at := UIStyle.dur(STAGGER * j)
			tw.tween_property(bj, "modulate:a", 1.0, UIStyle.dur(0.1)).set_delay(at)
			tw.tween_property(bj, "position", home, UIStyle.dur(0.14)).set_delay(at).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	box.set_meta("rect_global", Rect2(Vector2(x, top), Vector2(w, total)))


## The window-px top-left of a row `w` x `total` px for item `it` showing at global rect `tr`: above a hand card,
## just below a field card (above it when that would run into my hand), kept on the play field.
func _place(it: Dictionary, tr: Rect2, w: float, total: float) -> Vector2:
	var x := tr.get_center().x - w / 2.0
	var top := 0.0
	if it["kind"] == "hand":
		top = tr.position.y - total - 6.0
	else:
		top = tr.end.y + 4.0
		if top + total > gs.size.y - GameScreen.HAND_H + 4.0 and it["own"]:
			top = tr.position.y - total - 4.0
	x = clampf(x, 4.0, maxf(4.0, gs.play_area.end.x - w - 4.0))
	top = maxf(top, GameScreen.TOP_H + 2.0)
	return Vector2(x, top)


## Moves the open row to where its card now shows (a hand re-layout, a card that grows or settles), over `d` s with
## the card's own ease. Instant with no duration. `rest`: against the resting card.
func follow(d: float, trans: Tween.TransitionType = Tween.TRANS_CUBIC, ease_type: Tween.EaseType = Tween.EASE_OUT, rest: bool = false) -> void:
	if stack == null or not is_instance_valid(stack) or _row_uid == -1 or _row_uid != gs.selected_uid:
		return
	var it := gs.selection.item_for_uid(_row_uid)
	if it.is_empty():
		return
	var at := _place(it, gs.hover.rest_rect(it) if rest else gs.hover.shown_rect(it), stack.size.x, stack.size.y)
	stack.set_meta("rect_global", Rect2(at, stack.size))
	var local := gs.hover_layer.get_global_transform().affine_inverse() * at
	if d <= 0.0 or not stack.is_inside_tree():
		stack.position = local
		return
	var tw := UIStyle.restart_tween(stack, &"follow_tw")
	tw.tween_property(stack, "position", local, d).set_trans(trans).set_ease(ease_type)


## H2: the row's entrance: each plate rises RISE_PX into place, STAGGER s after the one before.
const RISE_PX := 6.0
const STAGGER := 0.03


## Sends action `a` of card `uid` if it is still legal (a stale click is denied).
func run_action(uid: int, a: Dictionary) -> void:
	# Ignore a stale click: the action must still be legal for this card instance (F8: a summon in
	# either stance is one of the two variants of the authority's summon action).
	var still := false
	var legal := []
	for x in gs.mv.get("actions", []):
		legal.append(x)                          # as sent (a stance-less summon: the authority's default)
		if not x.has("stance"):
			legal.append_array(stance_variants(x))
	for b in legal:
		if b.get("uid", -1) == uid and b["t"] == a["t"] and b.get("idx", -1) == a.get("idx", -1) \
				and b.get("stance", "") == a.get("stance", "") and b.get("mode", "") == a.get("mode", "") 				and b.get("target", -1) == a.get("target", -1) and b["ok"]:
			still = true
	if not still or gs.locked():
		Sfx.play("deny")
		return
	var cmd := {"t": a["t"], "uid": uid}
	if a.has("idx"):
		cmd["idx"] = a["idx"]
	if a.has("stance"):
		cmd["stance"] = a["stance"]
	if a.has("mode"):
		cmd["mode"] = a["mode"]          # G07: Attack / Attack Direct
	if a.has("target"):
		cmd["target"] = a["target"]      # a targeted Arcane Tribute (J14: the button sends none; the tray asks)
	gs.selected_uid = uid
	gs.acting_uid = uid
	gs.row_open = false
	gs.keyboard.kb_uid = -1
	clear()
	var it := gs.selection.item_for_uid(uid)
	var hv := gs.hover.hv
	if not it.is_empty() and it["kind"] == "hand":
		gs.hover.release_hand(uid)          # D2: back to normal size at once, off the trap zones
	elif not it.is_empty() and not (not hv.is_empty() and hv["uid"] == uid):
		gs.hover.unlift(it)
	Sfx.play("confirm")
	gs.send(cmd)


## Width (px) an action button needs to show the longest of `labels` whole: the label in the
## button font plus the icon and the side margins.
static func label_fit_width(labels: Array) -> float:
	var font := ActionButton.label_font()
	var widest := 0.0
	for t in labels:
		widest = maxf(widest, font.get_string_size(String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_PX).x)
	return ceilf(widest + ActionButton.GLYPH_W + ActionButton.PAD_X + 4.0)


## A card action button in the Gilt style (owner 5 Dec 2026; field.png toggles): a dark box #100D0Be6
## with a thin gold line (radius 3), a Lucide icon in gold at the left and the label in Cinzel. Hover
## warms the line and washes the box with gold; pressing dips it; disabled fades. The keyboard's choice
## wears the hover line. JuicyButton gives the press-in and the focus ring; the hover cue comes from the
## shared button hook and the press sound from run_action (confirm, or deny). A toggle's state shows as a
## gold diamond at the right end (`lamp`). Everything is drawn in _draw, only on a state change.
class ActionButton extends JuicyButton:
	const RADIUS := 3
	## Room (px) the icon takes at the left of the label: padding, icon, gap.
	const PAD_X := 14.0
	const ICON_PX := 14.0
	const GLYPH_W := PAD_X + ICON_PX + 10.0
	## Box fills (#100D0Be6) and lines.
	const FACE := Color(0.063, 0.051, 0.043, 0.9)
	const FACE_HOVER := Color(0.11, 0.086, 0.055, 0.92)
	const FACE_DOWN := Color(0.165, 0.122, 0.071, 0.95)
	## Action kind -> its Lucide icon.
	const ICONS := {"no_zone": "ban", "summon": "circle-arrow-up", "arcane": "wand-sparkles", "spirit": "sparkles", "arcane_tribute": "wand-sparkles",
		"set": "layers", "cast": "sparkles", "activate_set": "zap", "ability": "zap", "power": "gem", "attack": "sword",
		"sacrifice": "flame", "sacrifice_pick": "flame", "prompts": "bell", "move": "move", "transform": "rotate-3d",
		"fusion": "git-merge"}
	## Action kind -> accent of its icon (the gold default for summons and the rest).
	const ACCENT := {"attack": Color("e8605a"), "sacrifice": Color("e88a4a"), "sacrifice_pick": Color("e88a4a")}
	## F5 (owner, 7 Dec 2026): the duel controls under the player plate (Sacrifice Unit, Trap Prompts)
	## are regular Gilt buttons (FieldButton "secondary": the dark box, the thin gold line warming to
	## gold on hover, the Cinzel label, a Lucide icon in the label's colour): no gold wash, no press-in
	## scale or gloss, no ember latch glow, no state diamond. Their state reads from the label.
	const PLAIN_KINDS := ["sacrifice_pick", "prompts"]

	## The action kind (the action's "t") and, for a stance change, the stance it goes to.
	var kind := ""
	var to_stance := ""
	## Drawn as the keyboard's current choice.
	var keyboard_pick := false
	## J6: a toggle's state at the right end (-1: none, 0: off, 1: on, a gold diamond).
	var lamp := -1:
		set(v):
			if v == lamp:
				return
			lamp = v
			_restyle()
	## Room (px) the lamp takes at the right of the label.
	const LAMP_W := 18.0
	## L5: the latched state's ember (line, glow, label) and its face.
	const LATCH_EMBER := Color("ff6a2a")
	const LATCH_FACE := Color(0.18, 0.08, 0.06, 0.92)
	## L5: the button is latched down in its lit ember state (sacrifice mode on): an ember line and a
	## breathing ember glow inside. F5: a plain (duel control) button shows it as its lit Gilt state.
	var latched := false:
		set(v):
			if v == latched:
				return
			latched = v
			_restyle()
			set_process(latched and not plain and not UIStyle.reduce_motion)
	## F5: drawn as a regular Gilt button (PLAIN_KINDS).
	var plain := false

	func _init(text_: String = "", kind_: String = "", stance_: String = "", kb_pick: bool = false) -> void:
		super()
		kind = kind_
		to_stance = stance_
		keyboard_pick = kb_pick
		plain = kind_ in PLAIN_KINDS
		# Owner (7 Dec 2026): an effect button's tooltip is its own text only, with no status section under it
		# ("Reveal: ..." under Sweeper's Break Spell / Trap).
		status_sections = false
		text = text_
		focus_mode = Control.FOCUS_NONE
		# O9: an action fires on the press itself, so a row rebuilt between press and release (a view
		# applied meanwhile) can never swallow the click.
		action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		clip_text = true
		text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_theme_font_override("font", ActionButton.plain_label_font() if plain else ActionButton.label_font())
		add_theme_font_size_override("font_size", LABEL_PX)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_restyle()
		set_meta(Sfx.BUTTON_META, "none")   # run_action plays confirm (or deny for a stale click)

	## The label face: Cinzel 600 with 2.5 px tracking (field.png toggles).
	static func label_font() -> Font:
		return Gilt.heading_font(2.5, 600)

	## The duel controls' label face (owner, 7 Dec 2026: their labels bigger): Cinzel 600 with a tighter 1 px
	## tracking, so a larger size still fits the plate's width.
	static func plain_label_font() -> Font:
		return Gilt.heading_font(1.0, 600)

	func _restyle() -> void:
		var st := ActionButton.plain_styles(latched) if plain else ActionButton.styles(keyboard_pick, lamp != -1, latched)
		for k in st:
			add_theme_stylebox_override(k, st[k])
		var base := Gilt.PARCH if (lamp != 0) else Gilt.MUTED
		if keyboard_pick:
			base = Gilt.GOLD_L
		if latched:
			base = Gilt.GOLD_L if plain else Color("ffd9c2")
		add_theme_color_override("font_color", base)
		add_theme_color_override("font_hover_color", Color.WHITE if latched else Gilt.GOLD_L)
		add_theme_color_override("font_pressed_color", Gilt.GOLD_L)
		add_theme_color_override("font_hover_pressed_color", Gilt.GOLD_L)
		add_theme_color_override("font_focus_color", base)
		add_theme_color_override("font_disabled_color", Gilt.DIM)
		queue_redraw()

	## Draws the button lit with the hover line and gold text while `on` (the keyboard's choice, or a
	## duel control whose flow is under way).
	func set_lit(on: bool) -> void:
		if on == keyboard_pick:
			return
		keyboard_pick = on
		_restyle()

	func _process(delta: float) -> void:
		super(delta)
		if latched and not plain:
			queue_redraw()

	## F5: a plain button keeps its size (no hover lift or press-in, like FieldButton's).
	func _settle() -> void:
		if plain:
			scale = Vector2.ONE
			return
		super()

	## F5: the regular Gilt button's state boxes (FieldButton "secondary") with room for the icon; a
	## latched one (sacrifice mode on) rests in its lit (hover) look.
	static func plain_styles(latch: bool = false) -> Dictionary:
		var st := FieldButton.styles("secondary")
		var out := {}
		for k in st:
			var sb := (st[k] as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.content_margin_left = GLYPH_W
			sb.content_margin_right = PAD_X
			sb.content_margin_top = 1
			sb.content_margin_bottom = 1
			out[k] = sb
		if latch:
			out["normal"] = out["hover"]
		return out

	## The button's state boxes {normal, hover, pressed, hover_pressed, disabled}; `kb_pick` gives the
	## normal box the hover line (the keyboard's choice); `lamp_room` keeps room for a toggle's diamond;
	## `latch` (L5) draws it latched down in ember (sacrifice mode on).
	static func styles(kb_pick: bool = false, lamp_room: bool = false, latch: bool = false) -> Dictionary:
		var line := Gilt.LINE
		var n := _box(LATCH_FACE if latch else FACE, LATCH_EMBER if latch else (Color(Gilt.GOLD_HI, 0.85) if kb_pick else line))
		var h := _box(LATCH_FACE if latch else FACE_HOVER, Color("ffa070") if latch else Color(Gilt.GOLD_HI, 0.85))
		var p := _box(FACE_DOWN, LATCH_EMBER if latch else Gilt.GOLD_HI)
		# Batch 4: a disabled box is opaque, so its label (e.g. "No free zone") stays legible over the cards.
		var d := _box(Color(0.063, 0.051, 0.043, 1.0), Gilt.LINE_SOFT)
		for sb in [n, h, p, d]:
			sb.content_margin_left = GLYPH_W
			sb.content_margin_right = PAD_X + (LAMP_W if lamp_room else 0.0)
			sb.content_margin_top = 1
			sb.content_margin_bottom = 1
		if latch:
			n.shadow_color = Color(LATCH_EMBER, 0.35)
			n.shadow_size = 8
		elif kb_pick:
			n.shadow_color = Color(Gilt.GOLD, 0.25)
			n.shadow_size = 8
		h.shadow_color = Color(Gilt.GOLD, 0.18) if not latch else Color(LATCH_EMBER, 0.5)
		h.shadow_size = 8
		return {"normal": n, "hover": h, "pressed": p, "hover_pressed": p, "disabled": d}

	static func _box(fill: Color, line: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = line
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(RADIUS)
		sb.anti_aliasing = true
		return sb

	## The state the button is drawn in: "disabled", "pressed", "hover" or "normal".
	func plate_state() -> String:
		if disabled:
			return "disabled"
		if _down:
			return "pressed"
		return "hover" if (_hover or keyboard_pick) else "normal"

	func _draw() -> void:
		if plain:
			_draw_plain()
			return
		super()
		if size.x < 24.0 or size.y < 16.0:
			return
		var st := plate_state()
		var off := st == "disabled"
		var latch := latched and not off
		var lit := st == "hover" or st == "pressed" or latch
		if lit and not latch:
			# The Gilt hover wash (left-to-right gold).
			var c0 := Color(Gilt.GOLD, 0.14)
			var c1 := Color(Gilt.GOLD, 0.03)
			draw_polygon(PackedVector2Array([Vector2(1, 1), Vector2(size.x - 1, 1), Vector2(size.x - 1, size.y - 1), Vector2(1, size.y - 1)]),
				PackedColorArray([c0, c1, c1, c0]))
		if latch:
			# L5: a breathing ember glow inside the latched button.
			var b := 0.5 if UIStyle.reduce_motion else 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 * TAU / 1.4)
			var e0 := Color(LATCH_EMBER, 0.18 + 0.14 * b)
			var e1 := Color(LATCH_EMBER, 0.02)
			draw_polygon(PackedVector2Array([Vector2(1, 1), Vector2(size.x - 1, 1), Vector2(size.x - 1, size.y - 1), Vector2(1, size.y - 1)]),
				PackedColorArray([e0, e1, e1, e0]))
		var cy := size.y / 2.0
		var acc: Color = ACCENT.get(kind, Gilt.GOLD)
		if (kind == "stance" or kind in GameActionRow.SUMMON_KINDS) and to_stance == "atk":
			acc = Color("e8605a")
		var col: Color = Gilt.DIM if off else (Color("ffb07a") if latch else (acc.lerp(Gilt.GOLD_L, 0.5) if lit else acc))
		if lamp == 0 and not lit:
			col = Color(col, 0.6)
		var ic := Gilt.icon(icon_for(kind, to_stance))
		var ir := Rect2(Vector2(PAD_X, cy - ICON_PX / 2.0), Vector2(ICON_PX, ICON_PX))
		if ic != null:
			draw_texture_rect(ic, ir, false, col)
		else:
			ActionButton.draw_glyph(self, kind, to_stance, ir.get_center(), ICON_PX * 0.45, col)
		if kind == "prompts" and to_stance == "off":
			draw_line(ir.position + Vector2(0, 0), ir.end, Color(0, 0, 0, 0.7), 3.0, true)
			draw_line(ir.position, ir.end, Color("e8605a"), 1.4, true)
		if lamp != -1:
			var c := Vector2(size.x - PAD_X - 4.5, cy)
			if lamp == 1 and not off:
				GiltDraw.diamond(self, c, 9.0)
			else:
				var dark := Color("2a221a")
				GiltDraw.diamond(self, c, 9.0, 9.0, 1.0, [dark, dark, dark], Gilt.GOLD_D)

	## F5: the plain button's icon, in its label's colour (parchment, gold when lit, dim when disabled);
	## Trap Prompts Off strikes its bell through in the same colour.
	func _draw_plain() -> void:
		if size.x < 24.0 or size.y < 16.0:
			return
		var st := plate_state()
		var col: Color = Gilt.DIM if st == "disabled" else (Gilt.GOLD_L if (st != "normal" or latched) else get_theme_color("font_color"))
		var ir := Rect2(Vector2(PAD_X, size.y / 2.0 - ICON_PX / 2.0), Vector2(ICON_PX, ICON_PX))
		var ic := Gilt.icon(icon_for(kind, to_stance))
		if ic != null:
			draw_texture_rect(ic, ir, false, col)
		if kind == "prompts" and to_stance == "off":
			draw_line(ir.position + Vector2(0.5, 0.5), ir.end - Vector2(0.5, 0.5), col, 1.5, true)

	## The Lucide icon of action `k` (stance target `stance`; F8: a summon's stance too).
	static func icon_for(k: String, stance: String) -> String:
		if k == "stance" or (k in GameActionRow.SUMMON_KINDS and stance in ["atk", "def"]):
			return "sword" if stance == "atk" else "shield"
		return String(ICONS.get(k, ""))

	## Draws the glyph of action `k` (stance target `stance`) centred on `c`, about `s` px in radius.
	static func draw_glyph(ci: CanvasItem, k: String, stance: String, c: Vector2, s: float, col: Color) -> void:
		match k:
			"summon", "arcane", "spirit", "arcane_tribute":   # rising double chevron
				for j in 2:
					var y := c.y + s * (0.5 - 0.8 * j)
					ci.draw_polyline(PackedVector2Array([Vector2(c.x - s * 0.8, y + s * 0.35), Vector2(c.x, y - s * 0.4), Vector2(c.x + s * 0.8, y + s * 0.35)]), col, 1.7, true)
			"set":   # a face-down card, tilted
				var pts := PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.9), c + Vector2(s * 0.75, -s * 0.62), c + Vector2(s * 0.5, s * 0.9), c + Vector2(-s * 0.75, s * 0.62)])
				ci.draw_colored_polygon(pts, Color(col, 0.25))
				var closed := pts.duplicate()
				closed.append(pts[0])
				ci.draw_polyline(closed, col, 1.4, true)
				Ornate.diamond(ci, c, s * 0.3, col)
			"cast", "activate_set", "ability":   # four-point spark
				var pts := PackedVector2Array()
				for j in 8:
					var ang := TAU * j / 8.0 - PI / 2.0
					pts.append(c + Vector2(cos(ang), sin(ang)) * (s if j % 2 == 0 else s * 0.3))
				ci.draw_colored_polygon(pts, col)
			"power":   # hexagon gem
				var pts := PackedVector2Array()
				for j in 6:
					var ang := TAU * j / 6.0 + PI / 6.0
					pts.append(c + Vector2(cos(ang), sin(ang)) * s * 0.9)
				ci.draw_colored_polygon(pts, Color(col, 0.35))
				pts.append(pts[0])
				ci.draw_polyline(pts, col, 1.3, true)
			"attack":   # sword, point up-right
				var d := Vector2(0.7071, -0.7071)
				var n := Vector2(0.7071, 0.7071)
				ci.draw_line(c - d * s * 0.95, c + d * s, col, 2.0, true)
				ci.draw_line(c - d * s * 0.35 - n * s * 0.45, c - d * s * 0.35 + n * s * 0.45, col, 1.8, true)
			"stance":   # a shield (to Defense) or an upright sword (to Attack)
				if stance == "atk":
					ci.draw_line(c + Vector2(0, s), c + Vector2(0, -s), col, 2.0, true)
					ci.draw_line(c + Vector2(-s * 0.5, s * 0.35), c + Vector2(s * 0.5, s * 0.35), col, 1.8, true)
				else:
					var pts := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.8), c + Vector2(s * 0.8, -s * 0.8), c + Vector2(s * 0.8, s * 0.05), c + Vector2(0, s), c + Vector2(-s * 0.8, s * 0.05)])
					ci.draw_colored_polygon(pts, Color(col, 0.3))
					pts.append(pts[0])
					ci.draw_polyline(pts, col, 1.4, true)
			"sacrifice", "sacrifice_pick":   # a flame
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.55, -s * 0.1), c + Vector2(s * 0.6, s * 0.45),
					c + Vector2(0, s), c + Vector2(-s * 0.6, s * 0.45), c + Vector2(-s * 0.4, -s * 0.2)]), col)
			"prompts":   # J6: a bell (Trap response prompts); struck through in ember when off
				var body := PackedVector2Array([c + Vector2(-s * 0.85, s * 0.55), c + Vector2(-s * 0.6, s * 0.3), c + Vector2(-s * 0.55, -s * 0.35),
					c + Vector2(-s * 0.3, -s * 0.75), c + Vector2(0, -s * 0.85), c + Vector2(s * 0.3, -s * 0.75), c + Vector2(s * 0.55, -s * 0.35),
					c + Vector2(s * 0.6, s * 0.3), c + Vector2(s * 0.85, s * 0.55)])
				ci.draw_colored_polygon(body, Color(col, 0.3 if stance == "off" else 0.85))
				var outline := body.duplicate()
				outline.append(body[0])
				ci.draw_polyline(outline, col, 1.3, true)
				ci.draw_circle(c + Vector2(0, s * 0.82), s * 0.2, col, true, -1.0, true)
				ci.draw_line(c + Vector2(0, -s * 0.85), c + Vector2(0, -s * 1.05), col, 1.4, true)
				if stance == "off":
					ci.draw_line(c + Vector2(-s * 0.95, -s * 0.95), c + Vector2(s * 0.95, s * 0.95), Color(0, 0, 0, 0.7), 3.2, true)
					ci.draw_line(c + Vector2(-s * 0.95, -s * 0.95), c + Vector2(s * 0.95, s * 0.95), Color("e8605a"), 1.6, true)
			"move":   # a two-headed arrow
				ci.draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), col, 1.6, true)
				for sx in [-1.0, 1.0]:
					ci.draw_polyline(PackedVector2Array([c + Vector2(sx * s * 0.45, -s * 0.5), c + Vector2(sx * s, 0), c + Vector2(sx * s * 0.45, s * 0.5)]), col, 1.6, true)
			_:   # a gold diamond
				Ornate.diamond(ci, c, s * 0.75, col)
