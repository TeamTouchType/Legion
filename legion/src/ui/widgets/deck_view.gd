class_name DeckView
extends RefCounted
## The one "Your deck" layout shared by every View deck modal (design review M13, owner 9 Dec 2026, batch 4): the
## series / draft deck (GameSeriesOverlay.show_deck_list) and the campaign map's (CampaignMapScreen.show_deck).
## One card per copy, in the card list's index order (plainer copies first), under the "Main deck" / "Extra deck"
## section headers with their counts; as many columns as the list's width takes at the readable card width, each
## card widened so the rows fill the list (modal_card: no dead band at the right). Hovering
## flips a card to its rules, right-click inspects it, and the cards reveal one by one as the modal opens
## (CardReveal).
##
##     DeckView.open_modal(parent, DeckView.run_cards(ids, upgrades), "Your deck", "Deck · 20", Vector2(980, 720))

## The least a card of a deck list measures (the readable card width).
const CARD := Vector2(CardBrowser.READABLE_W, CardBrowser.READABLE_W / GiltCardFace.ASPECT)
## Width of a deck modal's list taken by the frame: GiltModal's panel padding (36 each side), the list's pad (8 each
## side) and the room kept for its scroll bar (UIStyle.apply_thin_scrollbar, 6 px, and air).
const MODAL_CHROME := 36.0 * 2.0 + 8.0 * 2.0 + 12.0
## Gap between the Main deck and Extra deck groups (px).
const SECTION_GAP := 18
## The gaps between cards (px), and the gap over and height of the copies line under a card.
const FLOW_H_GAP := 14
const FLOW_V_GAP := 12
const COPIES_H := 10
const COPIES_GAP := 4


## The card of a list `list_w` px wide: as many in a row as fit at the readable width (CARD, FLOW_H_GAP apart), each then
## widened so the row fills the list (no ragged gap at the right).
static func modal_card(list_w: float) -> Vector2:
	var per := maxi(1, int(floorf((list_w + FLOW_H_GAP) / (CARD.x + FLOW_H_GAP))))
	var w := maxf(CARD.x, floorf((list_w - FLOW_H_GAP * (per - 1)) / per))
	return Vector2(w, floorf(w / GiltCardFace.ASPECT))


## Deck `cards` (series card summaries) as one entry per copy, {id, card, upgrades, count 1}, in the sheet's index order,
## a card's plainer copies first (copies with the same upgrades side by side).
static func copy_entries(cards: Array) -> Array:
	var out: Array = []
	for g in RewardRules.deck_groups(cards):
		for i in int(g["count"]):
			out.append({"id": int(g["id"]), "card": g["card"], "upgrades": g["upgrades"], "count": 1})
	var rank := CardDB.catalogue_rank()
	out.sort_custom(func(a, b):
		if a["id"] == b["id"]:
			return (a["upgrades"] as Array).size() < (b["upgrades"] as Array).size()
		return int(rank.get(int(a["id"]), 1 << 30)) < int(rank.get(int(b["id"]), 1 << 30)))
	return out


## The view of card summary `c` as CardWidget draws it, wearing upgrades `ups`.
static func card_view(c: Dictionary, ups: Array = []) -> Dictionary:
	var v := MatchView.summary_view(c)
	if not ups.is_empty():
		v["upgrades"] = ups.duplicate()
	return v


## A run's deck (card ids, each copy's upgrade keys in a parallel array) as series card summaries with deck_index
## and upgrades, the entries the deck views list.
static func run_cards(ids: Array, upgrades: Array = []) -> Array:
	var out: Array = []
	for i in ids.size():
		var c := Series.card_summary(int(ids[i]))
		c["deck_index"] = i
		c["upgrades"] = (upgrades[i] as Array).duplicate() if i < upgrades.size() and upgrades[i] is Array else []
		out.append(c)
	return out


## Opens the deck modal (`panel_size` px) on `parent` listing `cards` (series card summaries); `on_right` handles a
## right-click on a card (default: the CardInspector over the modal). Returns the open modal.
static func open_modal(parent: Node, cards: Array, title: String, eyebrow: String, panel_size: Vector2,
		on_right: Callable = Callable()) -> GiltModal:
	var m := GiltModal.new(eyebrow, title, panel_size)
	m.name = "DeckModal"
	m.scrim_closes = true
	var inspect := on_right
	if not inspect.is_valid():
		inspect = func(w: CardWidget) -> void:
			if CardInspector.is_inspectable(w.view):
				CardInspector.open(m, w.view, Callable(), w.get_global_rect())
	var is_extra := func(g): return DeckStore.is_extra(int(g.get("id", -1)))
	# Owner, 9 Dec 2026, batch 4: the deck builder's chart button by the close button shows and hides the deck's
	# composition (cost, types, races, categories) inline above the cards (not a popup: owner, later the same day).
	var charts := charts_panel(cards.map(func(c): return int(c.get("id", -1))))
	m.body.add_child(charts)
	var btn := ChartButton.new()
	btn.name = "StatsButton"
	btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	btn.custom_minimum_size = m.close_button.get_combined_minimum_size()   # the same round button as the close
	btn.toggled.connect(func(on: bool):
		charts.visible = on
		btn.queue_redraw())
	m.head.add_child(btn)
	m.head.move_child(btn, m.close_button.get_index())
	# Owner, 11 Dec 2026: the chart button sat too close to the close button.
	m.head.add_theme_constant_override("separation", HEAD_BUTTON_GAP)
	m.body.add_child(sections(copy_entries(cards), card_size(panel_size.x),
		func(g): return DeckView.card_view(g["card"], g["upgrades"]), is_extra, inspect, true, false))
	m.open(parent)
	CardReveal.play(m, m.find_children("*", "CardWidget", true, false))
	return m


## The deck's composition charts (DeckCompositionCharts of card ids `ids`) inline above the cards
## (DeckCompositionCharts.inline_block), hidden until the chart button shows it.
static func charts_panel(ids: Array) -> VBoxContainer:
	var charts := DeckCompositionCharts.new()
	charts.set_cards(ids)
	return DeckCompositionCharts.inline_block(charts)


## The card size of a deck modal `panel_w` px wide (its list: the panel less MODAL_CHROME).
static func card_size(panel_w: float) -> Vector2:
	return modal_card(panel_w - MODAL_CHROME)


## Gap (px) between the head's chart button and the close button (owner, 11 Dec 2026: they sat too close).
const HEAD_BUTTON_GAP := 14


## The colour of the Main deck and Extra deck headers' counts: the same light gold for both (owner, 11 Dec 2026: the
## Extra deck's count read blue).
const COUNT_INK := Gilt.GOLD_L


## A deck's cards as groups under small GiltSection headers (Main deck, Extra deck; P17 / P18), each a flow of cards.
## `groups` are {card, count, ...} entries, `view_of` maps one to its card view, `is_extra` to true for the Extra
## Deck; a group with no card is left out. `on_right` (optional) takes a right-clicked CardWidget. In a scroll
## (`scroll`) or, for a view that fits every card (the locked-in wait), a plain column. `copies_line` false leaves
## the copies line out (one entry per copy; O12).
static func sections(groups: Array, card_sz: Vector2, view_of: Callable, is_extra: Callable, on_right: Callable = Callable(),
		scroll: bool = true, copies_line: bool = true) -> Control:
	var col := VBoxContainer.new()
	col.name = "DeckSections"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", SECTION_GAP)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key in ["main", "extra"]:
		var part := groups.filter(func(g): return bool(is_extra.call(g)) == (key == "extra"))
		if part.is_empty():
			continue
		var box := VBoxContainer.new()
		box.name = "MainDeck" if key == "main" else "ExtraDeck"
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(box)
		var n := 0
		for g in part:
			n += int(g.get("count", 1))
		var sec := GiltSection.new("Main deck" if key == "main" else "Extra deck", 12)
		sec.name = "Header"
		var val := Gilt.heading(str(n), 13, COUNT_INK, 1.0, false, 700)
		val.name = "Value"
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sec.add_child(val)
		box.add_child(sec)
		box.add_child(flow(part, card_sz, view_of, on_right, copies_line))
	if not scroll:
		return col
	var sc := SmoothScroll.new()
	sc.name = "DeckGrid"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 8)
	pad.add_child(col)
	sc.add_child(pad)
	UIStyle.apply_thin_scrollbar(sc)
	return sc


## A flow of cards for `groups` (each card over its copies as pips; `copies_line` false: the card alone).
static func flow(groups: Array, card_sz: Vector2, view_of: Callable, on_right: Callable = Callable(),
		copies_line: bool = true) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.name = "Cards"
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_constant_override("h_separation", FLOW_H_GAP)
	f.add_theme_constant_override("v_separation", FLOW_V_GAP)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill_flow(f, groups, card_sz, view_of, on_right, copies_line)
	return f


## Fills `f` with the cells of `groups`: each card (hover flips it to its rules; right-click goes to `on_right`)
## over its copies as pips; `copies_line` false: the card alone (one tile per copy, O12).
static func fill_flow(f: HFlowContainer, groups: Array, card_sz: Vector2, view_of: Callable, on_right: Callable = Callable(),
		copies_line: bool = true) -> void:
	for g in groups:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", COPIES_GAP)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_child(cell)
		var w := CardWidget.new().setup(view_of.call(g), "hand")
		GameUi.resize_card(w, card_sz)
		w.flip_on_hover = true
		w.auto_hover = true
		if on_right.is_valid():
			w.right_pressed.connect(on_right)
		cell.add_child(w)
		if not copies_line:
			continue
		var n := int(g.get("count", 1))
		var pips := GiltPips.new(n, n, 8.0, 5.0) if n > 1 else null
		var foot := CenterContainer.new()
		foot.custom_minimum_size = Vector2(card_sz.x, COPIES_H)
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if pips != null:
			pips.name = "Copies"
			foot.add_child(pips)
		cell.add_child(foot)
