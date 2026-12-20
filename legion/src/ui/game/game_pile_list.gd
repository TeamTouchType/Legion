class_name GamePileList
extends RefCounted
## The list that takes the Card details panel's place: one of my piles (Draw, Spent, Exhaust, Extra Deck) or, while
## drafting, the cards picked so far. Each row is a small card with its name, cost and stats; hovering it floats the
## card's rules beside the panel, right-click inspects it, and a pile's row can be selected for its actions (an Extra
## Deck row always shows its legal summons). It reads the view and sends nothing but a row's own action.

## The host screen this component works on.
var gs: GameScreen
## zone value of the draft list.
const DRAFT_ZONE := "draft"
const PILE_NAMES := {"draw": "Draw pile", "spent": "Spent", "exhaust": "Exhaust", "extra": "Extra Deck"}
## Pile / draft list rows: inner padding and the height of their action buttons (px).
const ROW_PAD := 12
const ROW_BUTTON_H := 32
## The row's card is the same small card face as the left input pane's (a "mini" CardWidget drawn face up through
## PromptRules.pane_view), not an art crop, at 7/8 of the pane's GamePromptBanner.SUBJECT_CARD so the rows stay
## compact.
const PILE_CARD := GamePromptBanner.SUBJECT_CARD * 0.875
## The kind a pile row names: units by how they are summoned (Unit / Fusion / Arcane / Spirit), other cards by their
## category.
const ROW_KIND := {"basic_unit": "Unit", "unit": "Unit", "fusion": "Fusion", "arcane": "Arcane", "spirit": "Spirit",
	"spell": "Spell", "trap": "Trap", "power": "Power"}
## Text sizes of the row (px): name, chips and the race / materials lines.
const ROW_NAME_PX := 15
const ROW_SMALL_PX := 12
## Most lines a Fusion's materials take in the row (the full text is in the expanded details).
const ROW_MATERIAL_LINES := 2
## The title over the list ("Your Spent (5)").
var title: Label
## The list's scroll area and its rows.
var scroll: ScrollContainer
var list: VBoxContainer
## An empty line between the title and the list (the column's 12 px gap twice).
var _gap: Control
## Own pile listed in the panel ("" while the panel shows card details).
var zone: String = ""
var _sel: int = -1
var _sig: int = 0
## Picks the draft list last showed (a new one lifts into its slot).
var _draft_shown: int = 0
## The floating rules back of a hovered pile / draft row (null until first shown).
var preview: CardWidget


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the hidden title and list into `column` (the Card details column, GameDetails.build).
func build(column: Control) -> void:
	title = Gilt.eyebrow("", 13, Gilt.GOLD, 4.0)
	title.uppercase = true
	title.clip_text = true
	title.visible = false
	column.add_child(title)
	_gap = Control.new()
	_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap.visible = false
	column.add_child(_gap)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.visible = false
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", UIStyle.sp("sm"))
	# The rows keep the 12 px floor to the scrollbar (6 px of glow room elsewhere).
	var room := GameUi.glow_room(list, 6)
	room.add_theme_constant_override("margin_right", UIStyle.CONTENT_FLOOR)
	scroll.add_child(room)


## True while a list shows.
func is_open() -> bool:
	return zone != ""


## True while one of my piles shows (not the draft's list, which stays as long as the draft).
func pile_open() -> bool:
	return zone != "" and zone != DRAFT_ZONE


## Own pile inspection in the details panel. Every
## pile lists in the card list's index order (PileBrowser.sorted), so Draw's real order stays hidden. Clicking a row
## selects it; its legal actions (Arcane / Spirit Summon from the Extra Deck) appear in that row. The pile shows the
## selected brackets while open; clicking the same pile again, empty space, Esc or
## right-click returns the panel to card details. Opening a pile reveals its rows one by one (CardReveal, as the pile
## browser deals its cards); selecting a row does not.
func open(which: String, sel_uid: int = -1) -> void:
	if which == zone and sel_uid == -1 and _sel == -1:
		close()
		return
	var fresh := which != zone
	zone = which
	_sel = sel_uid
	_sig = 0
	gs.hover.clear()
	render()
	if fresh:
		CardReveal.play(list, rows(), Vector2.INF, false)
	gs.board.render()   # the pile's selected brackets
	Sfx.play("select")


## Uid of the selected row of the open pile list (-1: none).
func selected() -> int:
	return _sel


## The open pile list's card rows in list order.
func rows() -> Array:
	return list.get_children().filter(func(r): return r.has_meta("uid") and not r.is_queued_for_deletion())


## The open pile list's row for card `uid` (null when it is not listed).
func row_of(uid: int) -> Control:
	for r in list.get_children():
		if r.has_meta("uid") and int(r.get_meta("uid")) == uid and not r.is_queued_for_deletion():
			return r
	return null


## True while this seat is drafting its deck (the panel then lists the picks).
func is_drafting() -> bool:
	var view := gs.view
	return view.get("stage", "") == "decks" and view.has("draft") and not view["deck_ready"][gs.me()]


## While drafting: the cards picked so far, listed like a pile (read-only).
func show_draft() -> void:
	if zone != DRAFT_ZONE:
		zone = DRAFT_ZONE
		_sel = -1
		_sig = 0
	render()


## Follows a new view: the picks while this seat drafts, else the open pile's cards. The draft's list ends with the draft,
## a pile's with the game's board.
func sync() -> void:
	if is_drafting():
		show_draft()
	elif zone == DRAFT_ZONE or (is_open() and (gs.mv.is_empty() or not gs.board_shown())):
		close()
	elif is_open():
		render()


## Closes the list if one shows; true when it did.
func close_if_open() -> bool:
	if zone == "":
		return false
	close()
	return true


## Returns the panel from the list to the card details.
func close() -> void:
	CardReveal.cancel(list)
	zone = ""
	_sel = -1
	_sig = 0
	scroll.visible = false
	_gap.visible = false
	title.visible = false
	gs.details.come_back()
	gs.board.render()   # drop the pile's selected brackets


## Lists the open pile's cards (rebuilt only when the pile, selection or actions changed).
func render() -> void:
	var drafting := zone == DRAFT_ZONE
	var cards: Array
	if drafting:
		cards = draft_views(gs.view.get("draft", {}).get("picked", []))
	else:
		var key := "draw_inspect" if zone == "draw" else zone
		cards = PileBrowser.sorted(gs.pv(gs.me()).get(key, []))
	var acts := gs.action_row.actions_for_card(_sel) if _sel != -1 else []
	# The Extra Deck rows' Summon buttons follow every legal-action change (phase, AP, materials, zones), so the list
	# re-renders whenever those change.
	var sig := hash([zone, _sel, cards, acts, gs.board.ready_uids.keys(), gs.mv.get("actions", []), gs.mv.get("extra_avail", {}), gs.locked()])
	gs.fusion.sync()
	gs.details.step_aside()
	scroll.visible = true
	_gap.visible = true
	title.text = "Your %s (%d)" % ["draft" if drafting else PILE_NAMES.get(zone, zone.capitalize()), cards.size()]
	title.visible = true
	gs.details.sync_tabs()
	if sig == _sig:
		return
	_sig = sig
	var keep := scroll.scroll_vertical
	# A rebuild while the rows are still revealing continues the reveal on the new rows.
	var was_revealing := CardReveal.is_playing(list)
	CardReveal.cancel(list)
	GameUi.clear(list)
	if drafting:
		# One engraved card slot per pick of the draft; the slots fill (in the picked card's kind colour) as the draft
		# goes, so progress is visible and the column never sits empty.
		var dr: Dictionary = gs.view.get("draft", {})
		# The filled slots show the drafted cards themselves, with the duel's card tooltip; right-click inspects one,
		# and the newest pick lifts into its slot.
		var slots := DraftSlots.new()
		slots.name = "DraftSlots"
		slots.setup(int(dr.get("total", cards.size())), cards, cards.size() > _draft_shown)
		_draft_shown = cards.size()
		for w in slots.cards:
			if w != null:
				(w as CardWidget).right_pressed.connect(gs.inspect.inspect_widget)
		list.add_child(slots)
	elif cards.is_empty():
		list.add_child(UIStyle.label("Empty.", 14, UIStyle.MUTED))
	var sel_row: Control = null
	for c in cards:
		var r := _row(c)
		list.add_child(r)
		if int(c["uid"]) == _sel:
			sel_row = r
	scroll.set_deferred("scroll_vertical", keep)
	if sel_row != null:
		_scroll_to_row.call_deferred(sel_row)
	if was_revealing:
		CardReveal.play(list, rows(), Vector2.INF, false)


## The drafted cards as full definition views (MatchView.def_view), so the draft list's rows and tooltips carry
## exactly what the duel's pile rows do: the kind, the cost, Race and Type, a Fusion's materials, keywords and
## abilities. Each pick gets its own uid (two copies of one card stay two rows). `picked` holds Series.card_summary
## entries.
static func draft_views(picked: Array) -> Array:
	var out := []
	for i in picked.size():
		var v := MatchView.def_view(int(picked[i].get("id", -1)))
		v["uid"] = -3000 - i
		out.append(v)
	return out


## Scrolls the list so the selected row, including its action buttons, is fully visible.
func _scroll_to_row(row: Control) -> void:
	await gs.get_tree().process_frame
	if is_instance_valid(row) and scroll.is_ancestor_of(row):   # a row closed again meanwhile has left the list
		scroll.ensure_control_visible(row)


## Floats card view `c`'s rules back (DeckCardGrid.PREVIEW) left of the side panel, level with `row` and kept inside
## the screen.
func show_row_preview(row: Control, c: Dictionary) -> void:
	if not is_instance_valid(row) or not row.is_inside_tree() or not gs.is_inside_tree():
		return
	if preview == null or not is_instance_valid(preview):
		preview = CardWidget.new()
		preview.name = "PileRowPreview"
		preview.auto_hover = false
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.top_level = true
		preview.z_index = 50
		gs.add_child(preview)
	preview.setup(c, "big")
	preview.flip_on_hover = false
	preview.flip_t = 1.0
	GameUi.resize_card(preview, DeckCardGrid.PREVIEW)
	var sz := DeckCardGrid.PREVIEW
	var panel := scroll.get_global_rect() if scroll != null and scroll.is_inside_tree() else row.get_global_rect()
	# Level with the row, kept within the list's height (as the draft pane's preview) and the screen.
	var screen := gs.get_global_rect()
	var top := maxf(panel.position.y, screen.position.y + 8.0)
	var bottom := minf(maxf(panel.end.y, top + sz.y), screen.end.y - 8.0)
	var y := clampf(row.get_global_rect().get_center().y - sz.y / 2.0, top, maxf(top, bottom - sz.y))
	preview.global_position = Vector2(panel.position.x - sz.x - DeckCardGrid.PREVIEW_GAP, y)
	preview.visible = true
	preview.set_meta("row", row.get_instance_id())


## Hides the row preview when it shows `row`'s card.
func hide_row_preview(row: Control) -> void:
	if preview == null or not is_instance_valid(preview):
		return
	if preview.has_meta("row") and int(preview.get_meta("row")) == row.get_instance_id():
		preview.visible = false


## The row preview while it shows, else null.
func shown_preview() -> CardWidget:
	return preview if preview != null and is_instance_valid(preview) and preview.visible else null


## One list row: small card, name and the kind / cost / race·type line; the selected row shows its actions.
func _row(c: Dictionary) -> Control:
	var uid: int = int(c["uid"])
	var sel := uid == _sel
	var can_act: bool = gs.board.ready_uids.has(uid)
	var row := StatusHelp.TipPanel.new()
	row.set_meta("uid", uid)
	# Gilt row: an ink well with the thin gold line; a selected row wears the warm gold line, a row that can
	# act the pale blue of the ready glow.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1c150d") if sel else Gilt.INK_SOFT
	sb.border_color = Gilt.GOLD_HI if sel else (Color(Gilt.ACTION_GLOW, 0.8) if can_act else Gilt.LINE_SOFT)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	# 12 px row padding (10 px above and below), so the buttons never sit on the row's edge.
	sb.content_margin_left = ROW_PAD
	sb.content_margin_right = ROW_PAD
	sb.content_margin_top = ROW_PAD - 2
	sb.content_margin_bottom = ROW_PAD - 2
	row.add_theme_stylebox_override("panel", sb)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	# No text tooltip; hovering the row floats the card's rules back beside the panel, as the draft's "Your draft"
	# cards do.
	row.mouse_entered.connect(func(): show_row_preview(row, c))
	row.mouse_exited.connect(func(): hide_row_preview(row))
	row.tree_exiting.connect(func(): hide_row_preview(row))
	var editable := zone != DRAFT_ZONE   # draft picks are read-only (but can still be inspected)
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if editable else Control.CURSOR_ARROW
	var pick := func():
		# Closing the row also drops its card's selection (the panel would show it again once the
		# list closes); a card selected before the list opened is left alone.
		if not sel:
			gs.selected_uid = uid
		elif gs.selected_uid == uid:
			gs.selected_uid = -1
		open(zone, -1 if sel else uid)
	# The card + details, then the action buttons across the row's full width (review: several
	# summon buttons fit on one row instead of stacking in the text column).
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	# The card and details as one compact line; the floating card on hover shows the rest. In a pile a click selects the row
	# (its actions show); a draft pick is read-only, so there it does nothing.
	col.add_child(_summary(c, can_act))
	row.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				row.accept_event()
				if editable:
					pick.call()
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				row.accept_event()
				gs.inspect.inspect_card(c))
	# Hovering highlights the row (a brighter rim and face); the layout never changes.
	var rest_edge := sb.border_color
	var rest_fill := sb.bg_color
	var hover_edge: Color = UIStyle.GOLD_HI.lightened(0.15) if (sel or can_act) else Color(UIStyle.GOLD, 0.9)
	row.mouse_entered.connect(func():
		sb.border_color = hover_edge
		sb.bg_color = rest_fill.lerp(UIStyle.PANEL_LIGHT, 0.55))
	row.mouse_exited.connect(func():
		sb.border_color = rest_edge
		sb.bg_color = rest_fill)
	# Extra Deck rows always show their legal summons (no selection needed); other piles show the selected row's
	# actions.
	var buttons := extra_summons(uid) if zone == "extra" else ([] if not sel else _row_actions(uid))
	if not buttons.is_empty():
		var af := HFlowContainer.new()
		af.add_theme_constant_override("h_separation", UIStyle.sp("sm"))
		af.add_theme_constant_override("v_separation", UIStyle.sp("sm"))
		col.add_child(af)
		for e in buttons:
			# The action row's Gilt box (GameActionRow.ActionButton: dark box, thin
			# gold line, a Lucide icon, the Cinzel label), so Summon Attack / Summon Defense read the same here.
			var b := GameActionRow.ActionButton.new(String(e["label"]), String(e.get("icon_kind", e["kind"])), String(e.get("stance", "")))
			b.custom_minimum_size = Vector2(GameActionRow.label_fit_width([String(e["label"])]), ROW_BUTTON_H)   # 92: 32 px, 8 px apart
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if String(e["kind"]) == "fusion":
				b.set_meta(Sfx.BUTTON_META, "click_primary")   # run_action plays confirm for the others
				# The Fusion Summon button wears the game's "can act" blue glow (the cards' ready glow), breathing.
				b.add_child(CanActRim.new())
			b.tooltip_text = String(e["full"])
			b.set_meta("summon_kind", String(e["kind"]))
			if bool(e.get("disabled", false)):
				b.disabled = true   # e.g. "No free zone" (batch 4): shown, not pressable
				b.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
			else:
				b.pressed.connect(e["run"])
			af.add_child(b)
	return row


## The kind a pile row shows for card view `c`.
static func row_kind(c: Dictionary) -> String:
	var cat := String(c.get("category", ""))
	return String(ROW_KIND.get(cat, cat.capitalize()))


## The cost a pile row shows for `c`: {"text", "kind"} ("3 AP", "2 Rune", "1 Spirit"), or the Fusion materials as
## {"text": "Beast Unit + Dragon Unit", "kind": "fusion"}; {} when it has none.
static func row_cost(c: Dictionary) -> Dictionary:
	var kind := String(c.get("cost_kind", "ap"))
	if kind == "fusion" or String(c.get("category", "")) == "fusion":
		for part in c.get("text_parts", []):
			if String(part.get("k", "")) == MatchView.PART_MATERIALS and String(part.get("t", "")) != "":
				return {"text": String(part["t"]), "kind": "fusion"}
		return {}
	var txt := String(c.get("cost_text", ""))
	if txt == "" and c.get("cost") != null:
		txt = "%s AP" % str(c["cost"])
	return {"text": txt, "kind": kind} if txt != "" else {}


## The summary line of a pile row before it expands: the small card face (as in the left input pane), then the name
## with "ATK / DEF" at the right for units, a line of chips with the kind (Unit / Fusion / Arcane / Spirit, or Spell /
## Trap / Power) and the cost, the Race and Type for units, and a Fusion's material cost.
func _summary(c: Dictionary, can_act: bool) -> Control:
	var hb := HBoxContainer.new()
	hb.name = "RowSummary"
	hb.add_theme_constant_override("separation", UIStyle.sp("md"))
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := CardWidget.new()
	w.setup(PromptRules.pane_view(c), "mini")
	w.auto_hover = false
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameUi.resize_card(w, PILE_CARD)
	w.set_ready(can_act)
	w.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(w)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", UIStyle.sp("xs"))
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var unit := CardDetailsPanel.is_unit_view(c)
	# Name, with the current ATK / DEF at the right for units.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", UIStyle.sp("sm"))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var nm := UIStyle.label(String(c.get("name", "?")), ROW_NAME_PX, UIStyle.TEXT)
	nm.add_theme_font_override("font", UIStyle.font_bold())
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.custom_minimum_size.x = 40.0
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(nm)
	if unit:
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 3)
		stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for part in [[c.get("atk"), CardDetailsPanel.STAT_EDGE["ATK"]], ["/", UIStyle.MUTED], [c.get("def"), CardDetailsPanel.STAT_EDGE["DEF"]]]:
			var l := UIStyle.label("?" if part[0] == null else str(part[0]), 16 if part[0] is not String else 13, part[1])
			l.add_theme_font_override("font", UIStyle.font_display(700))
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
			l.add_theme_constant_override("outline_size", 3)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stats.add_child(l)
		top.add_child(stats)
	# Kind and cost chips.
	var chips := HFlowContainer.new()
	chips.name = "RowChips"
	chips.add_theme_constant_override("h_separation", UIStyle.sp("xs"))
	chips.add_theme_constant_override("v_separation", UIStyle.sp("xs"))
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(chips)
	var cat := String(c.get("category", ""))
	var kind_col: Color = UIStyle.CATEGORY_COLORS.get(cat, UIStyle.BRONZE)
	chips.add_child(_row_chip(row_kind(c), kind_col, "", true))
	var cost := row_cost(c)
	if not cost.is_empty() and String(cost["kind"]) != "fusion":
		var ck := String(cost["kind"])
		chips.add_child(_row_chip(String(cost["text"]), UIStyle.COST_COLORS.get(ck, UIStyle.COST_COLORS["ap"]),
			{"ap": "circle", "arcane": "square", "spirit": "hex"}.get(ck, "circle")))
	# Race and Type (units).
	if unit:
		var sub := HBoxContainer.new()
		sub.name = "RowRace"
		sub.add_theme_constant_override("separation", UIStyle.sp("xs"))
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)
		var race := String(c.get("race", ""))
		var rl := UIStyle.label(race if race != "" else "No race", ROW_SMALL_PX, UIStyle.MUTED)
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.add_child(rl)
		var dot := UIStyle.label("·", ROW_SMALL_PX, UIStyle.TEXT_DIM)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.add_child(dot)
		var ty = c.get("type", "")
		var ty_s: String = String(ty) if ty != null else ""
		var tb := TypeIcons.TypeBadge.new(ty_s, 15.0)
		tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sub.add_child(tb)
		var tl := UIStyle.label(ty_s if ty_s != "" else "No type", ROW_SMALL_PX, UIStyle.type_color(ty_s).lightened(0.25))
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.add_child(tl)
	# A Fusion's material cost.
	if not cost.is_empty() and String(cost["kind"]) == "fusion":
		var mrow := HBoxContainer.new()
		mrow.name = "RowMaterials"
		mrow.add_theme_constant_override("separation", UIStyle.sp("xs"))
		mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(mrow)
		var mk := CardDetailsPanel.Mark.new("diamond", UIStyle.COST_COLORS["fusion"], 9)
		mk.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var mk_box := MarginContainer.new()
		mk_box.add_theme_constant_override("margin_top", 4)
		mk_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mk_box.add_child(mk)
		mrow.add_child(mk_box)
		var ml := UIStyle.label(String(cost["text"]), ROW_SMALL_PX, UIStyle.COST_COLORS["fusion"].lightened(0.45), true)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ml.custom_minimum_size.x = 40.0
		ml.max_lines_visible = ROW_MATERIAL_LINES
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mrow.add_child(ml)
	return hb


## A small chip of a pile row (the details panel's chip at row scale): a tinted pill with an optional marker shape and
## the text.
func _row_chip(text: String, col: Color, shape: String = "", strong: bool = false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UIStyle.flat(col.darkened(0.5) if strong else Color(col.darkened(0.62), 0.9), Color(col, 0.9), 1, 9)
	sb.content_margin_left = 6
	sb.content_margin_right = 7
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(h)
	if shape != "":
		h.add_child(CardDetailsPanel.Mark.new(shape, col, 8))
	var l := UIStyle.label(text, ROW_SMALL_PX, UIStyle.TEXT)
	l.add_theme_font_override("font", UIStyle.font_bold())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	return pc


## The selected row's legal actions as buttons [{label, full, kind, run}] (none while locked).
func _row_actions(uid: int) -> Array:
	var out := []
	for a in gs.action_row.actions_for_card(uid):
		out.append(_action_entry(uid, a))
	return out


## Every summon of Extra Deck card `uid` that is legal right now, as buttons [{label, full, kind, run}]. Arcane /
## Spirit come from the view's legal actions (the authority's validate: phase, materials, AP, zones); Fusion from
## `extra_avail` (the Fusion methods the authority can activate now that can summon this unit). Nothing while I cannot
## act.
func extra_summons(uid: int) -> Array:
	var out := []
	if gs.locked():
		return out
	for a in gs.action_row.actions_for_card(uid):
		if String(a["t"]) in ["arcane", "spirit"]:
			out.append(_action_entry(uid, a))
	var ms := gs.fusion.methods_for(uid)
	if not ms.is_empty():
		out.append({"label": "Fusion Summon", "kind": "fusion",
			"full": "Fusion Summon this unit" + (" (choose how: %d ways)" % ms.size() if ms.size() > 1 else " with %s" % gs.fusion.method_label(ms[0])),
			"run": func(): gs.fusion.start(uid)})
	return out


## Action `a` of row card `uid` as a button: {label, full, kind, stance, disabled, icon_kind, run}.
func _action_entry(uid: int, a: Dictionary) -> Dictionary:
	return {"label": a["label"], "full": a.get("full", a["label"]), "kind": a["t"], "stance": String(a.get("stance", "")),
		"disabled": not bool(a["ok"]), "icon_kind": String(a.get("icon_kind", a["t"])), "run": func():
		close()
		gs.row_open = true
		gs.action_row.run_action(uid, a)}


## The "can act" glow round a button (the Extra Deck list's Fusion Summon): the cards' pale blue ready glow
## (CardOverlays.ready_glow: a crisp line on the edge, a soft falloff outside and a faint rim inside), breathing on
## the cards' rhythm; steady under reduce motion. Click-through, drawn over the button and a few px beyond it.
class CanActRim extends Control:
	## Corner radius (px) of the glow (the button box's 3 px corner).
	const RADIUS := 3.0

	func _init() -> void:
		name = "CanActRim"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
			set_process(is_visible_in_tree() and not UIStyle.reduce_motion)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		CardOverlays.ready_glow(self, Rect2(Vector2.ZERO, size), RADIUS, 1.0, CardOverlays.ready_pulse())
