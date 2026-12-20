class_name DraftView
extends RefCounted
## The pre-series draft, rendered into the series page (DeckSelectView chooses a ready deck instead):
## - the categories as a rewards-style list at the left (each with "N remaining", a finished one ticked; the drafted
##   cards as gems spread across the DRAFTED wallet), drafted in any order: a category keeps its offer when left;
## - each offer in the "Choose your spoils" layout in the centre: a click on a card claims it;
## - your draft as small cards (DeckCardGrid, as the deck builder) and both players' progress at the right.
## Once every card is drafted: the basic unit picker inline in the centre (the Type and Race rows and the card slot the
## chosen card fills), the bonus card slot beside it when the mode offers one, and Confirm deck, which locks the deck in
## with the basic unit chosen there. The bonus card offer opens from its slot and Back returns. Locked in, the whole deck
## fills the page while the opponent finishes.
## Sends commands through the host screen.

var ov: GameSeriesOverlay
## How long after a pick the next offer's reveal waits, so the pick's swish is heard first (s; scaled by fast
## animations).
const PICK_SETTLE := 0.5
## The largest drafted-card gem of the left panel's DRAFTED wallet.
const DRAFT_PIP_MAX := 24.0
## The default card size of a bonus column: cards a bit taller, 2:3.
const CONFIRM_CARD := Vector2(116, 174)
## The gap between the basic unit's slot and the bonus card's column once every card is drafted.
const TOOLS_GAP := 64
## The chosen basic unit's drop shadow in its slot, subtle (the picker's GlowHolder draws 0.7 alpha, 22 px blur, 10 px
## drop).
const SLOT_SHADOW := Color(0, 0, 0, 0.3)
const SLOT_SHADOW_BLUR := 10.0
const SLOT_SHADOW_DY := 3.0
## The cards to a row of Your draft in the campaign's opening draft.
const CAMPAIGN_DRAFT_COLS := 3
## The left panel's tool buttons (Change, Add, Remove): compact enough for two columns of the 330 px panel.
const TOOL_BUTTON_H := 38.0
const TOOL_BUTTON_PAD := 14.0
const TOOL_BUTTON_FONT := 13
const CONFIRM_W := 300.0
## Where an offer's cards sit in the room under the title (0 top, 0.5 centred): a little above the middle,
## so they read with the title rather than float apart from it.
const OFFER_V_ALIGN := 0.3
## The width a deck grid's scroll takes from its cards: its side pads (8 + 8), the scroll bar (6) and a spare px.
const SCROLL_ROOM := 24.0
## The largest card of the locked-in wait's deck (it shrinks to fit the whole deck on the page, never under
## CardBrowser.READABLE_W: then the deck scrolls).
const WAIT_CARD_MAX := 240.0
## The floating rules back of a hovered "Your draft" card draws above the page's panels.
const PREVIEW_Z := 5
## The width (px) the wait plate gives the opponent's draft pips (the series panel less its and the plate's
## padding).
const WAIT_PIPS_W := 240.0
## Gap under the wait's title and the height of a group header with its gap to the cards (px).
const WAIT_HEAD_GAP := 18
const WAIT_SECTION_H := 28.0
## When this player last picked a draft card (Time msec; -1 hour: none yet).
var _pick_ms: int = -3600000
## Signature of the draft offer last shown (a new one plays the reveal).
var _offer_sig: int = 0
## The draft's centre: "" (the offer, or the basic unit picker once complete) or "bonus" (the bonus card offer,
## opened from its slot).
var _draft_view := ""
## The Type and Race picked on the inline basic unit picker ({"type", "race"}; {} until one is clicked, then the
## host's basic unit shows). Kept across re-renders; Confirm deck sends it (draft_basic).
var _basic_pick: Dictionary = {}
## Your draft's grid and its stack in the right panel (updated in place when the picked basic unit changes).
var _draft_grid: DeckCardGrid
var _draft_stack: Control
## The composition charts show over Your draft (the chart button by its title). Kept while the draft re-renders after
## each pick.
var draft_charts_shown := false
## Signature of what the draft screen shows apart from the opponent's progress, as last built by _draft;
## 0 when the draft is not what is shown.
var _draft_rest_sig: int = 0
## The locked-in wait whose deck last revealed (save id | game number), and until when (ticks, ms) that reveal runs.
var _wait_reveal_key := ""
var _wait_reveal_until := 0


func _init(overlay: GameSeriesOverlay) -> void:
	ov = overlay


## True when the deck stage shows the draft: this seat drafts, or it brought a deck that is locked in and waits for an
## opponent who drafts (a mixed lobby).
func owns_stage() -> bool:
	var view := ov.gs.view
	var p := ov.gs.me()
	return not view.has("starters") or (bool(view["deck_ready"][p]) and Series.view_deck_mode(view, 1 - p) == "draft")


## Fills the page: the draft, or the locked-in wait.
func render() -> void:
	_draft_rest_sig = 0
	if bool(ov.gs.view["deck_ready"][ov.gs.me()]):
		_draft_wait()
	else:
		_draft()


## No setup step. The categories are drafted in any order (each shows its picks left; a category keeps its offer when
## you switch away), and the basic unit can be changed at any time until the draft is confirmed.
func _draft() -> void:
	var gs := ov.gs
	var dr: Dictionary = gs.view["draft"]
	var frame := ov.overlay.frame_size()
	var box := ov.overlay_box
	_draft_rest_sig = draft_rest_sig()
	var left := category_tabs(dr)
	box.add_child(left)
	ov.place_left(left, frame)
	_draft_side(frame, dr)
	var c := ov.centre_rect(frame, 112.0)
	var centre := VBoxContainer.new()
	centre.name = "DraftStage"
	centre.position = c.position
	centre.size = c.size
	centre.add_theme_constant_override("separation", 14)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(centre)
	if not bool(dr.get("complete", false)):
		_basic_pick = {}
		_draft_offer(centre, dr)
		return
	_offer_sig = 0
	match centre_view(dr):
		"bonus":
			_bonus_offer(centre, dr.get("bonus_options", []))
		_:
			# The basic unit picker straight away (no Choose step).
			centre.add_child(ov.page_header("", "Choose a basic unit" if int(dr.get("basic_copies", 0)) > 0 else "Your deck",
				34, false))
			var pane := confirm_pane(dr)
			pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
			centre.add_child(pane)


## What the draft's centre shows for draft view `dr`: "offer" while cards are left to draft; once complete
## "deck" (the basic unit picker and Confirm deck), or "bonus" when opened from its slot (only while a bonus is
## offered and none is taken).
func centre_view(dr: Dictionary) -> String:
	if not bool(dr.get("complete", false)):
		return "offer"
	if _draft_view == "bonus" and not (dr.get("bonus_options", []) as Array).is_empty() and int(dr.get("bonus", -1)) == -1:
		return "bonus"
	return "deck"


## The draft's left panel: the categories as rows (the open one lit, "N remaining" at the right, a finished one faded
## with a tick) and, at the foot, the drafted cards as gems. A row opens its category (draft_category). The basic unit
## is not listed (Change is on Your Deck).
func category_tabs(dr: Dictionary) -> CategoryList:
	var panel := CategoryList.new()
	var labels: Dictionary = dr.get("labels", {})
	var left: Dictionary = dr.get("left", {})
	var complete := bool(dr.get("complete", false))
	panel.selected = "" if complete else String(dr.get("category", ""))
	for cat in dr.get("categories", []):
		var key := String(cat)
		var n_left := int(left.get(cat, 0))
		var title := String(labels.get(cat, key.capitalize()))
		var pal := [Color.BLACK, Color.BLACK, CategoryBanner.ICON_COL.get(key, Gilt.GOLD), Gilt.IVORY]
		var row := CategoryRow.new(key, title, n_left, pal)
		row.selected = key == panel.selected and _draft_view == ""
		row.disabled = n_left <= 0
		if n_left <= 0:
			var done := Gilt.icon_rect("circle-check", 16.0, CategoryBanner.ICON_COL.get(key, Gilt.GOLD))
			done.name = "DoneTick"
			row.add_child(done)
			done.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			done.offset_left = -30.0
			done.offset_right = -14.0
			done.offset_top = -8.0
			done.offset_bottom = 8.0
		row.pressed.connect(func():
			_draft_view = ""
			if ov != null:
				if key == String(ov.gs.view.get("draft", {}).get("category", "")):
					ov.refresh()
				else:
					ov.gs.send({"t": "draft_category", "category": key}))
		panel.add_row(key, row)
	panel.set_progress(int(dr.get("step", 0)), int(dr.get("total", 0)))
	# The basic unit and the bonus card moved from this foot to the centre (confirm_pane).
	return panel


## A column of the left panel's draft tools: its small caps caption over what it holds.
func _tool_column(nm: String, caption: String, w: float = CONFIRM_CARD.x) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = nm
	col.add_theme_constant_override("separation", 8 if w <= CONFIRM_CARD.x else 12)
	col.custom_minimum_size.x = w
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := Gilt.eyebrow(caption.to_upper(), 12 if w <= CONFIRM_CARD.x else 15, Gilt.GOLD, 3.0)
	cap.name = "Caption"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(cap)
	return col


## A tool column's button: compact (TOOL_BUTTON_*), centred under the card.
static func _tool_button(b: GiltButton) -> void:
	b.height = TOOL_BUTTON_H
	b.pad_x = TOOL_BUTTON_PAD
	b.font_size = TOOL_BUTTON_FONT
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## The free height of a tool column above its button (the two columns' buttons line up).
func _tool_gap(col: VBoxContainer) -> void:
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sp)


## The draft's right panel: the dial, both players' progress (no score numbers before the first game), then your
## draft so far as small card fronts.
func _draft_side(frame: Vector2, dr: Dictionary) -> void:
	var gs := ov.gs
	var view := gs.view
	var sp := ov.series_panel(false, 12, false)
	sp.make_compact()   # A smaller dial and player rows leave the draft's cards more room
	if String(view.get("mode", "")) == "campaign":
		# The campaign's draft is the player's alone: no series dial, no opponent (only Your draft).
		for n in [sp.dial, sp.box.find_child("Caption", false, false)] + sp.players:
			if n != null:
				(n as Control).visible = false
	ov.overlay_box.add_child(sp)
	ov.place_right(sp, frame)
	sp.players[0].set_status("Confirming…" if bool(dr.get("complete", false)) else "Drafting…", "loader")
	_set_opponent_status(sp.players[1], dr)
	# Once complete too, the drafted deck stays here, the composition behind the
	# chart button.
	var sec := GiltSection.new("Your draft", 13)
	sec.name = "SectionYourDraft"
	sp.add_item(sec)
	# The deck builder's chart button: shows and hides the draft's composition over the cards.
	var stack := Control.new()
	stack.name = "DraftStack"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.clip_contents = true
	var chart_btn := ChartButton.new()
	chart_btn.name = "DraftChartsButton"
	chart_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chart_btn.set_pressed_no_signal(draft_charts_shown)
	chart_btn.toggled.connect(func(on: bool): set_draft_charts_shown(on, stack, with_pick(dr)))
	sec.add_child(chart_btn)
	sp.add_fill(stack)
	var sc := SmoothScroll.new()
	sc.name = "DraftScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIStyle.apply_thin_scrollbar(sc)
	stack.add_child(sc)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 4)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.add_child(pad)
	# The composition inline above the draft's cards (set_draft_charts_shown), then the cards.
	var content := VBoxContainer.new()
	content.name = "DraftContent"
	content.add_theme_constant_override("separation", 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(content)
	# The campaign's opening draft (a dozen cards) shows them larger, CAMPAIGN_DRAFT_COLS to a row.
	var campaign := String(view.get("mode", "")) == "campaign"
	var grid := DeckCardGrid.new(CAMPAIGN_DRAFT_COLS if campaign else DeckCardGrid.COLS)
	grid.name = "YourDraft"
	grid.clickable = false
	# Tiles sized to the panel's inner width from the start (less the pad and the scroll bar), so a scroll
	# bar never widens the panel.
	grid.tile_size = DeckCardGrid.tile_size_for(SeriesPanel.INNER_W - 10.0 - 8.0, grid.columns, grid.gap)
	content.add_child(grid)
	var pv := grid.attach_preview(ov.overlay_box, sp)
	pv.z_index = PREVIEW_Z
	grid.tile_right_pressed.connect(gs.inspect.inspect_widget)
	grid.sync(draft_counts(with_pick(dr)))
	_draft_grid = grid
	_draft_stack = stack
	if draft_charts_shown:
		set_draft_charts_shown(true, stack, with_pick(dr))


## The opponent's row of the series panel: their draft's progress (`dr`: draft view), or in a mixed lobby the deck they
## are choosing.
func _set_opponent_status(row: SeriesPlayerRow, dr: Dictionary) -> void:
	var view := ov.gs.view
	var seat := 1 - ov.gs.me()
	var od: Dictionary = dr.get("opponent", {})
	if bool(view["deck_ready"][seat]):
		row.set_status("Deck ready", "circle-check", Gilt.GOOD, "ReadyTick")
	elif Series.view_deck_mode(view, seat) != "draft":
		row.set_status("Choosing a deck…", "loader")
	elif bool(od.get("complete", false)):
		row.set_status("Confirming…", "loader")
	elif not od.is_empty():
		row.set_status("Drafting · %d of %d" % [int(od.get("step", 0)), int(od.get("total", 0))], "loader")
	else:
		row.set_status("Drafting…", "loader")


## Your draft (and its charts when shown) with the basic unit picked on the inline picker.
func _sync_draft_side(dr: Dictionary) -> void:
	var shown := with_pick(dr)
	if _draft_grid != null and is_instance_valid(_draft_grid):
		_draft_grid.sync(draft_counts(shown))
	if draft_charts_shown and _draft_stack != null and is_instance_valid(_draft_stack):
		set_draft_charts_shown(true, _draft_stack, shown)


## Draft view `dr` with the basic unit picked on the inline picker (not sent yet: Confirm deck sends it) in place
## of the host's ({} while the picked Type and Race make no basic unit). `dr` itself until something is picked.
func with_pick(dr: Dictionary) -> Dictionary:
	if _basic_pick.is_empty() or int(dr.get("basic_copies", 0)) <= 0:
		return dr
	var out := dr.duplicate()
	out["basic"] = basic_option(dr, String(_basic_pick.get("type", "")), String(_basic_pick.get("race", "")))
	return out


## The basic unit of Type `t` and Race `r` among draft view `dr`'s basic_options ({} when none).
static func basic_option(dr: Dictionary, t: String, r: String) -> Dictionary:
	for c in dr.get("basic_options", []):
		if String(c.get("type", "")) == t and String(c.get("race", "")) == r:
			return c
	return {}


## Shows (or hides) the composition of draft view `dr` over Your draft in `stack` (the chart button): an opaque
## Gilt panel at the top of the cards holding composition_charts(dr), as the deck builder's.
func set_draft_charts_shown(on: bool, stack: Control, dr: Dictionary) -> void:
	draft_charts_shown = on
	# Inline above the draft's cards in the same scroll (no longer a panel over them).
	var content := stack.find_child("DraftContent", true, false) as Control
	if content == null:
		return
	var old := content.get_node_or_null("DraftChartsOverlay")
	if old != null:
		content.remove_child(old)
		old.queue_free()
	if not on:
		return
	var box := DeckCompositionCharts.inline_block(composition_charts(dr), "DraftChartsOverlay")
	box.visible = true
	content.add_child(box)
	content.move_child(box, 0)
	var sc := stack.find_child("DraftScroll", true, false) as ScrollContainer
	if sc != null:
		sc.scroll_vertical = 0


## The drafted deck's composition (DeckCompositionCharts: cost, types, races, categories) for the series panel of Your
## Deck: every copy of draft view `dr` (draft_counts).
static func composition_charts(dr: Dictionary) -> DeckCompositionCharts:
	var charts := DeckCompositionCharts.new()
	charts.name = "DeckComposition"
	charts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids: Array = []
	var counts := draft_counts(dr)
	for id in counts:
		for i in int(counts[id]):
			ids.append(int(id))
	charts.set_cards(ids)
	return charts


## Card id -> copies of your draft so far (draft view `dr`): the drafted cards, the basic unit's copies and
## the bonus card.
static func draft_counts(dr: Dictionary) -> Dictionary:
	var out := {}
	for c in dr.get("picked", []):
		var id := int(c.get("id", -1))
		if id >= 0:
			out[id] = int(out.get(id, 0)) + 1
	var b: Dictionary = dr.get("basic", {})
	var copies := int(dr.get("basic_copies", 0))
	if not b.is_empty() and copies > 0 and int(b.get("id", -1)) >= 0:
		out[int(b["id"])] = int(out.get(int(b["id"]), 0)) + copies
	var bonus := int(dr.get("bonus", -1))
	if bonus != -1 and CardDB.has(bonus):
		out[bonus] = int(out.get(bonus, 0)) + 1
	return out


## "Choose a Unit", "Choose an Extra Deck card": the draft offer's title for category label `label`.
static func offer_title(label: String) -> String:
	if label.to_lower().begins_with("extra"):
		return "Choose an Extra Deck card"
	return ("Choose an %s" if label.substr(0, 1).to_lower() in ["a", "e", "i", "o"] else "Choose a %s") % label


## The open category's offer in the "Choose your spoils" layout: the three cards (hover flips them to their rules). A
## click on a card claims it (SpoilsOffer.card_claimed); no Claim button.
func _draft_offer(centre: VBoxContainer, dr: Dictionary) -> void:
	var gs := ov.gs
	centre.add_child(ov.page_header("", offer_title(String(dr.get("category_label", "Card"))), 36, false))
	var sig := offer_sig(dr)
	var fresh := sig != _offer_sig
	_offer_sig = sig
	var views: Array = (dr.get("offer", []) as Array).map(func(c): return MatchView.summary_view(c))
	var offer := SpoilsOffer.new(views)
	offer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offer.custom_minimum_size.y = 380.0
	offer.v_align = OFFER_V_ALIGN
	centre.add_child(offer)
	for w in offer.cards:
		(w as CardWidget).hover_cue = "draft_hover"   # the draft's own hover sound
		(w as CardWidget).right_pressed.connect(gs.inspect.inspect_widget)
	offer.card_claimed.connect(func(i: int): claim_offer(i, views.size()))
	if fresh:
		_reveal_when_laid_out(offer)


## Claims card `i` of the shown draft offer (of `n` cards): the pick's cue and draft_pick.
func claim_offer(i: int, n: int) -> void:
	if i < 0 or i >= n or ov == null:
		return
	Sfx.play("draft_pick")
	_pick_ms = Time.get_ticks_msec()
	ov.gs.send({"t": "draft_pick", "index": i})


func _reveal_when_laid_out(offer: SpoilsOffer) -> void:
	if not offer.is_inside_tree():
		return
	var wait := pick_settle_delay(Time.get_ticks_msec() - _pick_ms)
	# Bound to the offer (not a lambda capturing it): an offer freed before the frame (several picks in one
	# frame) drops the connection with it.
	offer.get_tree().process_frame.connect(offer.reveal.bind(wait), CONNECT_ONE_SHOT)


## Draft bonus card: the optional Fusion Configuration or Rune Stone as a spoils offer. Opened from Your Deck (its
## bonus slot); a click on a card adds it (draft_bonus), Back returns to Your Deck without one.
func _bonus_offer(centre: VBoxContainer, opts: Array) -> void:
	var gs := ov.gs
	centre.add_child(ov.page_header("", "Bonus card", 36, false))
	var ids := opts.filter(func(id): return CardDB.has(int(id)))
	var views: Array = ids.map(func(id): return MatchView.summary_view(Series.card_summary(int(id))))
	var offer := SpoilsOffer.new(views)
	offer.name = "BonusOffer"
	offer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offer.custom_minimum_size.y = 380.0
	offer.v_align = OFFER_V_ALIGN
	centre.add_child(offer)
	for i in offer.cards.size():
		(offer.cards[i] as CardWidget).name = "BonusOption_%d" % int(ids[i])
		(offer.cards[i] as CardWidget).right_pressed.connect(gs.inspect.inspect_widget)
	offer.card_claimed.connect(func(i: int):
		if i < 0 or i >= ids.size():
			return
		Sfx.play("draft_pick")
		_draft_view = ""
		gs.send({"t": "draft_bonus", "card_id": int(ids[i])}))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	centre.add_child(foot)
	foot.add_child(_back_button("BonusBack"))


## Back from the bonus card offer to the basic unit picker: the secondary chevron button.
func _back_button(nm: String) -> GiltButton:
	var back := GiltButton.new("Back", "secondary", "chevron-left")
	back.name = nm
	back.pressed.connect(func():
		_draft_view = ""
		if ov != null:
			ov.refresh())
	return back


## The basic unit's card place under the inline picker: an empty dashed card slot (the picker's card size) that the
## chosen Type and Race's card fills (hover flips it, right-click inspects it), its drop shadow subtle (SlotHolder).
func first_basic_slot(picker: BasicUnitPicker, gs: GameScreen = null) -> Control:
	var row := CenterContainer.new()
	row.name = "FirstBasic"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var place := Control.new()
	place.custom_minimum_size = BasicUnitPicker.CARD
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(place)
	var slot := BonusSlot.new()
	slot.name = "BasicEmptySlot"
	slot.plus = false
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place.add_child(slot)
	var holder := SlotHolder.new()
	holder.name = "BasicChosen"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place.add_child(holder)
	var cw := CardWidget.new()
	cw.name = "BasicChosenCard"
	cw.flip_on_hover = true
	cw.auto_hover = false
	if gs != null:
		cw.right_pressed.connect(gs.inspect.inspect_widget)
	holder.add_child(cw)
	var sync := func():
		var c: Dictionary = picker.chosen()
		holder.visible = not c.is_empty()
		slot.visible = c.is_empty()
		if not c.is_empty():
			cw.setup(MatchView.summary_view(c), "big")
			GameUi.resize_card(cw, BasicUnitPicker.CARD)
	sync.call()
	picker.changed.connect(func(_t, _r): sync.call())
	return row


## Once every card is drafted: the basic unit picker inline (the Type and Race rows; no before / after, no Back or
## Choose), the card slot the chosen basic unit fills, the bonus card's column beside it when the mode offers one, and
## Confirm deck, held until a Type and a Race make a basic unit; it sends that basic unit (draft_basic) and locks the
## deck in (draft_confirm). Clicking another Type or Race changes it.
func confirm_pane(dr: Dictionary) -> Control:
	var gs: GameScreen = ov.gs if ov != null else null
	var root := VBoxContainer.new()
	root.name = "DraftComplete"
	root.add_theme_constant_override("separation", 14)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var picker: BasicUnitPicker = null
	if int(dr.get("basic_copies", 0)) > 0:
		var cur: Dictionary = dr.get("basic", {})
		var pick: Dictionary = _basic_pick if not _basic_pick.is_empty() else cur
		picker = BasicUnitPicker.new(dr.get("basic_types", []), dr.get("basic_races", []), dr.get("basic_options", []),
			String(pick.get("type", "")), String(pick.get("race", "")))
		picker.show_preview = false
		var prev := picker.find_child("Preview", true, false) as Control
		if prev != null and prev.get_parent() is MarginContainer:
			(prev.get_parent() as Control).visible = false   # its top margin too
		root.add_child(picker)
	var tools := HBoxContainer.new()
	tools.name = "DraftTools"
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", TOOLS_GAP)
	tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bonus := bonus_column(dr, BasicUnitPicker.CARD)
	if picker != null:
		# A caption only beside the bonus card's (the title already says what the lone slot is for).
		var col: VBoxContainer
		if bonus != null:
			col = _tool_column("DraftBasic", "Basic unit", BasicUnitPicker.CARD.x)
		else:
			col = VBoxContainer.new()
			col.name = "DraftBasic"
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(first_basic_slot(picker, gs))
		tools.add_child(col)
	if bonus != null:
		tools.add_child(bonus)
	if tools.get_child_count() > 0:
		root.add_child(tools)
	else:
		tools.free()
	var low := Control.new()
	low.size_flags_vertical = Control.SIZE_EXPAND_FILL
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(low)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(foot)
	# No card count on the button.
	var confirm := GiltButton.new("Confirm deck", "primary")
	confirm.name = "ConfirmSelections"
	EnterKey.flag(confirm)   # Enter confirms the drafted deck
	confirm.custom_minimum_size.x = maxf(confirm.custom_minimum_size.x, CONFIRM_W)
	confirm.set_meta(Sfx.BUTTON_META, "confirm")
	confirm.disabled = picker != null and picker.chosen().is_empty()
	if picker != null:
		picker.changed.connect(func(t: String, r: String):
			_basic_pick = {"type": t, "race": r}
			confirm.disabled = picker.chosen().is_empty()
			_sync_draft_side(dr))
	confirm.pressed.connect(func(): confirm_draft(dr, picker))
	foot.add_child(confirm)
	return root


## Confirm deck: sends the basic unit picked on `picker` when it is not draft view `dr`'s (draft_basic), then
## locks the deck in (draft_confirm). Nothing while the picked Type and Race make no basic unit.
func confirm_draft(dr: Dictionary, picker: BasicUnitPicker) -> void:
	if picker != null and picker.chosen().is_empty():
		return
	if ov == null:
		return
	var gs := ov.gs
	if picker != null:
		var cur: Dictionary = dr.get("basic", {})
		var t := picker.type
		var r := picker.race
		if cur.is_empty() or String(cur.get("type", "")) != t or String(cur.get("race", "")) != r:
			gs.send({"t": "draft_basic", "basic_type": t, "basic_race": r})
	gs.send({"t": "draft_confirm"})


## Draft bonus card: an optional Fusion Configuration or Rune Stone, beside the basic unit once the draft is done.
## Not taken: an empty card slot with a plus and Add (both open the bonus offer); taken: the card and Remove
## (only the bonus copy goes; a drafted copy stays). Null when the host offers none.
func bonus_column(dr: Dictionary, card: Vector2 = CONFIRM_CARD) -> Control:
	var opts: Array = dr.get("bonus_options", [])
	if opts.is_empty():
		return null
	var gs: GameScreen = ov.gs if ov != null else null
	var bonus := int(dr.get("bonus", -1))
	var col := _tool_column("DraftBonus", "Bonus card", card.x)
	var btn: GiltButton
	if bonus != -1 and CardDB.has(bonus):
		var cw := CardWidget.new().setup(MatchView.summary_view(Series.card_summary(bonus)), "big")
		cw.name = "BonusCard"
		GameUi.resize_card(cw, card)
		cw.flip_on_hover = true
		cw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if gs != null:
			cw.right_pressed.connect(gs.inspect.inspect_widget)
		col.add_child(cw)
		btn = GiltButton.new("Remove", "secondary", "x")
		btn.name = "RemoveBonus"
		btn.pressed.connect(func():
			if gs != null:
				gs.send({"t": "draft_bonus", "card_id": -1}))
	else:
		var slot := BonusSlot.new()
		slot.name = "BonusSlot"
		slot.custom_minimum_size = card
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.pressed.connect(_open_bonus)
		col.add_child(slot)
		btn = GiltButton.new("Add", "secondary", "plus")
		btn.name = "AddBonus"
		btn.pressed.connect(_open_bonus)
	_tool_gap(col)
	_tool_button(btn)
	col.add_child(btn)
	return col


## Opens the bonus card offer (from Your Deck only).
func _open_bonus() -> void:
	_draft_view = "bonus"
	if ov != null:
		ov.refresh()


# ---------------------------------------------------------------- locked in

## The locked-in wait of a drafted deck: the series panel with the wait (no scores) and the whole deck
## filling the rest of the page: the Main deck and Extra deck groups with the cards as large as fits the space.
func _draft_wait() -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var frame := ov.overlay.frame_size()
	var box := ov.overlay_box
	var sp := ov.series_panel(false, 20, false)
	sp.make_compact()   # The draft's pages take the smaller dial and player rows
	box.add_child(sp)
	ov.place_right(sp, frame)
	ov.decks.set_deck_status(sp.players[0], p, true)
	ov.decks.set_deck_status(sp.players[1], 1 - p, false)
	var games := sp.add_section("Rules")
	for r in DeckSelectView.mode_rules():
		games.add_child(SeriesPanel.rule_item(String(r[0]), String(r[1])))
	var opp_ready: bool = bool(view["deck_ready"][1 - p])
	var wp := WaitPlate.new("Deck locked in", "Starting soon…" if opp_ready else "Waiting for your opponent…", [])
	if not opp_ready:
		var pips := opponent_draft_pips(view)
		if pips != null:
			wp.content().add_child(pips)
	sp.add_bottom(wp)
	var c := wait_rect(frame)
	var centre := VBoxContainer.new()
	centre.name = "DraftWait"
	centre.position = c.position
	centre.size = c.size
	centre.add_theme_constant_override("separation", WAIT_HEAD_GAP)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(centre)
	var head := ov.page_header("", "Your deck", 34, false)
	centre.add_child(head)
	var deck: Array = view.get("deck", [])
	# One card per copy, as every deck view.
	var groups := DeckView.copy_entries(deck)
	var is_extra := func(g): return DeckStore.is_extra(int(g.get("id", -1)))
	var sizes := wait_group_sizes(groups, is_extra)
	var area := Vector2(c.size.x - SCROLL_ROOM, c.size.y - head.get_combined_minimum_size().y - WAIT_HEAD_GAP - 16.0)
	var card := DraftView.fit_card_size(sizes, area, GiltCardFace.ASPECT, WAIT_CARD_MAX,
		sizes.size() * WAIT_SECTION_H + maxi(0, sizes.size() - 1) * DeckView.SECTION_GAP, false)
	var grid := DeckView.sections(groups, card, func(g): return DeckView.card_view(g["card"], g["upgrades"]), is_extra,
		gs.inspect.inspect_widget, true, false)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(grid)
	# The deck reveals card by card when the wait first shows (CardReveal); the later re-renders of the same wait (the
	# opponent locking in) keep it still, unless one lands mid-reveal.
	var key := "%s|%d" % [String(view.get("save_id", "")), int(view.get("game_no", 0))]
	var now := Time.get_ticks_msec()
	if key != _wait_reveal_key or now < _wait_reveal_until:
		var fresh := key != _wait_reveal_key
		_wait_reveal_key = key
		var cards := grid.find_children("*", "CardWidget", true, false)
		if CardReveal.play(grid, cards, Vector2.INF, fresh) and fresh:
			_wait_reveal_until = now + int(CardReveal.total_for(cards.size()) * 1000.0)


## The wait plate's row of the opponent's drafted cards,
## `step` of `total` gems lit (the left list's DRAFTED pips; no count in words: show, don't tell), from the series
## view's draft.opponent (every seat's view carries it, the online guest's too). Null when the view holds no opponent
## progress.
static func opponent_draft_pips(view: Dictionary) -> SpreadPips:
	var od: Dictionary = (view.get("draft", {}) as Dictionary).get("opponent", {})
	if od.is_empty():
		od = view.get("opponent_draft", {})   # a mixed lobby's locked-in deck seat

	var total := int(od.get("total", 0))
	if total <= 0:
		return null
	var px := clampf((WAIT_PIPS_W + 5.0) / float(total) - 5.0, 5.0, 11.0)
	var pips := SpreadPips.new(total, clampi(int(od.get("step", 0)), 0, total), px, 5.0)
	pips.name = "OpponentDraftPips"
	pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return pips


## The wait's deck area: from the page's left margin to the series panel, under the top bar.
static func wait_rect(frame: Vector2) -> Rect2:
	var top := 112.0
	return Rect2(GameSeriesOverlay.PAGE_EDGE, top, GameSeriesOverlay.wide_room(frame), frame.y - top - GameSeriesOverlay.PAGE_EDGE)


## The number of card cells of each shown group (Main, then Extra; an empty group left out) of deck groups
## `groups`, `is_extra` telling an Extra Deck group.
static func wait_group_sizes(groups: Array, is_extra: Callable) -> Array:
	var main := groups.filter(func(g): return not bool(is_extra.call(g))).size()
	var extra := groups.size() - main
	var out := []
	if main > 0:
		out.append(main)
	if extra > 0:
		out.append(extra)
	return out


## The largest card size (of `aspect`, at most `max_w` wide) at which groups of `sizes` cards (each group its own
## rows, as deck_sections lays them out: DeckView.FLOW_H_GAP / DeckView.FLOW_V_GAP apart, the copies line under each
## card) fit `area`, with `extra_h` px of group headers taken off the height (the locked-in wait shows the whole
## deck, as large as the space allows). `copies_line` false: the cards have no copies line under them (one card per
## copy). Never under CardBrowser.READABLE_W (the Add a card reward's card, whose rules back stays readable): a
## deck that does not fit at that size scrolls.
static func fit_card_size(sizes: Array, area: Vector2, aspect: float, max_w: float, extra_h: float = 0.0,
		copies_line: bool = true) -> Vector2:
	var least := CardBrowser.READABLE_W
	var w := floorf(maxf(max_w, least))
	var foot := float(DeckView.COPIES_GAP + DeckView.COPIES_H) if copies_line else 0.0
	while w > least:
		var per_row := maxi(1, int(floorf((area.x + DeckView.FLOW_H_GAP) / (w + DeckView.FLOW_H_GAP))))
		var rows := 0
		for n in sizes:
			rows += ceili(float(n) / per_row)
		var h := rows * (w / aspect + foot) + maxi(0, rows - sizes.size()) * DeckView.FLOW_V_GAP + extra_h
		if h <= area.y:
			break
		w -= 2.0
	if w <= least:
		# The deck scrolls at the readable size: the cards widen to fill each row (no ragged gap at the right).
		var per := maxi(1, int(floorf((area.x + DeckView.FLOW_H_GAP) / (least + DeckView.FLOW_H_GAP))))
		w = clampf(floorf((area.x - DeckView.FLOW_H_GAP * (per - 1)) / per), least, maxf(max_w, least))
	return Vector2(w, floorf(w / aspect))


## Identity of a draft offer (its step, category and card ids): a new one flips in.
static func offer_sig(dr: Dictionary) -> int:
	var ids := []
	for c in dr.get("offer", []):
		ids.append(int(c.get("id", -1)))
	return hash([int(dr.get("step", 0)), String(dr.get("category", "")), ids])


## Seconds a new offer's reveal waits so the pick's draft_pick swish (about 0.54 s) is heard first,
## given `since_pick_ms` since the pick (0 once that time has passed, or with no recent pick).
static func pick_settle_delay(since_pick_ms: int) -> float:
	if since_pick_ms < 0 or since_pick_ms >= int(PICK_SETTLE * 1000.0):
		return 0.0
	return UIStyle.dur(PICK_SETTLE - float(since_pick_ms) / 1000.0)


## Signature of the current view's draft screen without the opponent's progress: the series view (no match) with the
## draft's `opponent` entry and the opponent's ready flag left out, plus the centre's mode. 0 when the view has no
## draft.
func draft_rest_sig() -> int:
	var gs := ov.gs
	var view := gs.view
	if not view.has("draft"):
		return 0
	var vv := view.duplicate()
	vv.erase("match")
	var dr: Dictionary = (view["draft"] as Dictionary).duplicate()
	dr.erase("opponent")
	vv["draft"] = dr
	var ready: Array = (view["deck_ready"] as Array).duplicate()
	ready[1 - gs.me()] = false
	vv["deck_ready"] = ready
	return hash([vv, _draft_view])


## When the only change since the draft was built is the opponent's progress, returns true so the offer cards (and a
## hover on one) are kept; the opponent's status line updates in place.
func update_in_place() -> bool:
	var gs := ov.gs
	if _draft_rest_sig == 0 or not gs.view.has("draft") or bool(gs.view["deck_ready"][gs.me()]):
		return false
	if draft_rest_sig() != _draft_rest_sig:
		return false
	var sp := ov.overlay_box.find_child("SeriesPanel", true, false) as SeriesPanel
	if sp != null and sp.players.size() == 2:
		_set_opponent_status(sp.players[1], gs.view["draft"])
	ov.mark_rendered()
	return true


## The chosen basic unit's holder in its slot: the picker's GlowHolder with a subtle drop shadow.
class SlotHolder extends BasicUnitPicker.GlowHolder:
	func _draw() -> void:
		var r := card_rect()
		var rad := GiltCardFace.radius_for(minf(r.size.x, r.size.y))
		GiltDraw.shadow(self, r, DraftView.SLOT_SHADOW, DraftView.SLOT_SHADOW_BLUR, DraftView.SLOT_SHADOW_DY, rad)


## The empty bonus slot: a dashed gold card outline with a plus; clicking it opens the bonus offer.
class BonusSlot extends Control:
	signal pressed
	## Draws the centre plus (false: a bare slot where a card will go).
	var plus := true
	var _hover := false

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var col := Color(Gilt.GOLD_L, 0.85) if _hover else Color(Gilt.GOLD, 0.5)
		# A card-shaped slot: every card's corner.
		var rad := GiltCardFace.radius_for(minf(r.size.x, r.size.y))
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.55 if not _hover else 0.4), Color.TRANSPARENT, rad)
		_dashed(CardGeometry.closed(CardGeometry.round_rect_pts(r, rad, GiltCardFace.corner_seg(rad))), col, 6.0)
		if not plus:
			return
		var c := size / 2.0
		draw_circle(c, 20.0, Color(Gilt.GOLD, 0.1 if not _hover else 0.18), true, -1.0, true)
		draw_arc(c, 20.0, 0.0, TAU, 40, col, 1.0, true)
		draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), col, 1.6, true)
		draw_line(c + Vector2(0, -8), c + Vector2(0, 8), col, 1.6, true)


	## A dashed outline along `pts` (dash and gap `dash` px each), the pattern running on round the corners.
	func _dashed(pts: PackedVector2Array, col: Color, dash: float) -> void:
		var t := 0.0
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var ln := a.distance_to(b)
			var d := 0.0
			while d < ln:
				var left := dash - fmod(t, dash)
				var step := minf(left, ln - d)
				if int(t / dash) % 2 == 0:
					draw_line(a.lerp(b, d / ln), a.lerp(b, (d + step) / ln), col, 1.0, true)
				d += step
				t += step


## The draft's left panel (the rewards list's look): a caption, the category rows, sections and, at its
## foot, the drafted-card pips. `tab(key)` returns a category's row; `selected` is the open category.
class CategoryList extends GiltPanel:
	var selected := ""
	var _box: VBoxContainer
	var _rows := {}
	var _foot: Control
	var _pips: GiltPips

	func _init() -> void:
		super(Vector4(22, 26, 22, 26), true)
		name = "DraftCategories"
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", 6)
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_box)
		_box.add_child(Gilt.eyebrow("DRAFT YOUR DECK", 12, Gilt.GOLD, 4.0))
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		_box.add_child(gap)
		var sp := Control.new()
		sp.name = "Spacer"
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(sp)
		_foot = Wallet.new("DRAFTED")
		_box.add_child(_foot)

	func add_item(c: Control) -> void:
		_box.add_child(c)
		_box.move_child(c, _box.get_child_count() - 3)

	func add_row(key: String, row: Control) -> void:
		_rows[key] = row
		add_item(row)

	## The row of category `key` (null when absent).
	func tab(key: String) -> Control:
		return _rows.get(key, null)

	## The drafted cards so far: `step` of `total` gems lit, spread across the wallet's width. A short
	## draft (the campaign's 4 picks) gets DRAFT_PIP_MAX, a long one shrinks them to keep clear gaps across the
	## wallet.
	func set_progress(step: int, total: int) -> void:
		var w := 246.0
		var px := clampf(((w + 5.0) / maxf(1.0, float(total)) - 5.0) * 0.8, 5.0, DRAFT_PIP_MAX)
		_pips = SpreadPips.new(total, step, px, 5.0)
		_pips.name = "DraftPips"
		_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(_foot as Wallet).body.add_child(_pips)


## GiltPips whose gems spread evenly across the whole width they are given (the first at the left edge, the last at
## the right); never narrower than the gems `gap` apart.
class SpreadPips extends GiltPips:
	## Distance between two gems' centres at the current width.
	func step() -> float:
		if count <= 1:
			return 0.0
		return maxf(pip_px + gap, (size.x - pip_px) / float(count - 1))

	func _draw() -> void:
		var y := size.y / 2.0
		var st := step()
		for i in count:
			var c := Vector2(pip_px / 2.0 + i * st, y)
			if count == 1:
				c.x = size.x / 2.0
			if i < filled:
				GiltDraw.diamond(self, c, pip_px)
			else:
				GiltDraw.empty_pip(self, c, pip_px)


## A category row of the draft's left list: RewardRow's look with, at the right, how many cards are left to
## draft as a short italic label ("2 remaining"). A finished row
## shows a tick there instead (category_tabs adds it).
class CategoryRow extends RewardRow:
	var remaining_label: Label

	func _init(cat: String, title_text: String, n_left: int, pal: Array) -> void:
		super("cat_" + cat, title_text, String(CategoryBanner.ICON.get(cat, "layers")), 0, pal, 56.0)
		icon_tex = CardIcons.category(cat)   # the category's own icon
		name = "Cat_" + cat
		cost = n_left
		remaining_label = Gilt.eyebrow("%d remaining" % n_left, 15, Gilt.MUTED, 0.5)
		remaining_label.name = "Remaining"
		remaining_label.visible = n_left > 0
		remaining_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(remaining_label)
		_apply_state()
		_layout()

	func _apply_state() -> void:
		super()
		if remaining_label != null:
			remaining_label.add_theme_color_override("font_color", Gilt.GOLD_L if selected else Gilt.MUTED)

	func _layout() -> void:
		super()
		if remaining_label == null:
			return
		var m := remaining_label.get_combined_minimum_size()
		remaining_label.size = m
		remaining_label.position = Vector2(size.x - PAD_X - 4.0 - m.x, (size.y - m.y) / 2.0)
		var title_l := get_node_or_null("Title") as Label
		if title_l != null and remaining_label.visible:
			title_l.size.x = maxf(0.0, remaining_label.position.x - title_l.position.x - 10.0)


## The wallet at the foot of a series side list (the rewards' PICKS LEFT): a dark well with a caption and,
## under it, what it holds (gems, pips).
class Wallet extends GiltPanel:
	var body: HBoxContainer

	func _init(caption: String) -> void:
		super(Vector4(16, 16, 16, 16), false)
		name = "Wallet"
		fill = Color(0.043, 0.035, 0.031, 0.8)
		grain = 0.0
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var cap := Gilt.eyebrow(caption, 12, Gilt.GOLD, 3.0)
		cap.name = "Caption"
		v.add_child(cap)
		body = HBoxContainer.new()
		body.add_theme_constant_override("separation", 4)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.custom_minimum_size.y = 28
		v.add_child(body)
