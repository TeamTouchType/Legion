class_name GameDetails
extends RefCounted
## Sidebar card details (inspection only) and the own-pile list that replaces them while
## a pile is open. F7 (owner, 7 Dec 2026): they are the "Card details" tab of the sidebar's tabbed panel
## (SideTabs), which comes forward whenever there is something to show here (subject()). Shows the clicked (selected) card, else a card opened from the game log; J4
## (owner, 22 Oct): never the hovered card (hover shows the card's tooltip). While drafting it
## lists the cards picked so far, in the same layout.

## The host screen this component works on.
var gs: GameScreen
## Scroll area holding the card details.
var details_scroll: ScrollContainer
## The plain frame holding the details scroll and its overlaid scroll cue (J5); it follows the
## scroll's visibility.
var details_frame: Control
## Card details widget.
var details_view: CardDetailsPanel
## Fade cue over the bottom of the details while they have more to scroll (an overlay, J5).
var scroll_cue: ScrollCue
## Signature of the details last rendered ("" forces a re-render).
var details_sig: String = ""
## L23 follow-up: an art-crop fit is queued (deferred, once per change of the pane or its content).
var _art_fit_queued := false
## Card opened from the game log (a definition view, not a game instance); cleared by selecting
## another card.
var log_card: Dictionary = {}
func _init(screen: GameScreen) -> void:
	gs = screen


## #42: the illustrated empty state; it takes the panel's height while no card is shown.
var empty_art: DetailsEmptyArt


## #43: the art crop's height in a details scroll `scroll_h` tall: about a third of it, between
## ART_MIN_H and ART_MAX_H, so the rules stay above the fold on a short sidebar.
const ART_MIN_H := 84.0
const ART_MAX_H := 112.0


static func art_crop_height(scroll_h: float) -> float:
	return clampf(roundf(scroll_h * 0.3), ART_MIN_H, ART_MAX_H)


## Shows the illustrated empty state (`on`) or the card details scroll.
func _set_empty(on: bool) -> void:
	empty_art.visible = on
	details_frame.size_flags_vertical = Control.SIZE_FILL if on else Control.SIZE_EXPAND_FILL


## Builds the details into `page` (the Card details tab's page of SideTabs) and returns their root.
func build(page: Control) -> Control:
	var dv := VBoxContainer.new()
	dv.name = "CardDetails"
	dv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 12)
	page.add_child(dv)
	gs.piles.build(dv)   # the pile / draft list, shown in the card's place
	details_scroll = ScrollContainer.new()
	details_scroll.name = "DetailsScroll"
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details_view = CardDetailsPanel.new()
	details_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_view.art_crop = true   # #43
	details_scroll.add_child(details_view)
	# J5: the cue lies over the bottom of the details (not under them), so nothing jumps as it fades.
	scroll_cue = ScrollCue.new()
	details_frame = scroll_cue.wrap(details_scroll)
	dv.add_child(details_frame)
	empty_art = DetailsEmptyArt.new()   # #42
	empty_art.visible = false
	dv.add_child(empty_art)
	var vb := details_scroll.get_v_scroll_bar()
	vb.changed.connect(_update_scroll_cue)
	vb.value_changed.connect(func(_v): _update_scroll_cue())
	# F7: the details live in a tab page that is often hidden; the cue re-measures the scrollbar whenever
	# it moves or the page comes back (a hidden page laid the bar out late).
	vb.item_rect_changed.connect(scroll_cue.place)
	page.visibility_changed.connect(func(): _update_scroll_cue.call_deferred())
	details_view.minimum_size_changed.connect(_queue_art_fit)
	details_scroll.resized.connect(_queue_art_fit)
	return dv


func _queue_art_fit() -> void:
	if _art_fit_queued:
		return
	_art_fit_queued = true
	_fit_art.call_deferred()


## L23 follow-up: the art crop yields to the text (down to ART_MIN_H) so a long card's sections
## (Transform, Statuses...) show without scrolling when they can. Sized from the pane's height now,
## not the one at render time (the pane may still have been laying out).
func _fit_art() -> void:
	_art_fit_queued = false
	if details_view == null or not details_view.sections.has("art") or details_scroll.size.y < 1.0:
		return
	details_view.art_crop_h = art_crop_height(details_scroll.size.y)
	details_view.fit_art_crop(details_scroll.size.y, ART_MIN_H)
	_update_scroll_cue()


func _update_scroll_cue() -> void:
	if details_scroll == null or scroll_cue == null:
		return
	var vb := details_scroll.get_v_scroll_bar()
	var more := vb.max_value - vb.page > 3.0 and vb.value + vb.page < vb.max_value - 3.0
	# The cue follows the card details only: never over the illustrated empty state (#42), nor under
	# a pile or draft list (the empty "Your draft (0)" list showed it).
	scroll_cue.set_shown(more and details_scroll.visible and not empty_art.visible)
	if more and details_view != null:
		scroll_cue.set_more(details_view.sections_below(vb.value + vb.page))   # L23: name what is below
	scroll_cue.place()


## Visible card view by uid anywhere in the match (or offered in the pile tray), or {}.
func find_card(uid: int) -> Dictionary:
	var mv := gs.mv
	if mv.is_empty() or uid == -1:
		return {}
	if gs.prompt.well.tray_cards.has(uid):
		return gs.prompt.well.tray_cards[uid]
	for p in 2:
		var pv: Dictionary = mv["players"][p]
		for z in ["units", "backrow", "powers", "hand", "spent", "exhaust", "extra", "draw_inspect"]:
			for c in pv.get(z, []):
				if c != null and not c.get("hidden", false) and c.get("uid", -1) == uid:
					return c
	return {}


## Opens a card by definition id (game-log link). A copy visible in the match is selected
## exactly like clicking it; otherwise the card's definition is shown.
func show_card_def(id: int) -> void:
	gs.piles.close_if_open()
	# A copy you can see in the match opens exactly like clicking it on the board / in hand.
	if not gs.mv.is_empty():
		for p in [gs.me(), 1 - gs.me()]:
			for z in ["units", "backrow", "powers", "hand"]:
				for c in gs.pv(p).get(z, []):
					if c != null and not c.get("hidden", false) and int(c.get("id", -1)) == id and gs.selection.item_for_uid(int(c["uid"])).size() > 0:
						gs.selection.select(int(c["uid"]))
						return
	_show_view(MatchView.def_view(id))


## Owner, 10 Dec 2026: a click on a persistent-effect icon beside a plate (PlayerEffects) opens its card `uid`
## (definition `id`) here: a card on the board or in my hand is selected exactly like clicking it; one in a pile I can
## see (Dante in my Spent) shows as that instance; any other (a card in the opponent's Spent) by its definition.
func show_effect_card(uid: int, id: int) -> void:
	if not gs.mv.is_empty() and gs.selection.item_for_uid(uid).size() > 0:
		gs.selection.select(uid)
		return
	gs.piles.close_if_open()
	var c := find_card(uid)
	_show_view(c if not c.is_empty() else MatchView.def_view(id))


## Card whose details are shown: the clicked (selected) one, else (P batch B4, owner 18 Nov) the
## hovered one while nothing is selected and no pile list or log card holds the panel, or -1. A
## selected card stays shown while other cards are hovered (J4).
func details_uid() -> int:
	if gs.selected_uid != -1:
		# Owner, 9 Dec 2026, batch 4: while picking the target of an effect, a hovered card's details show even though
		# the card that triggered it is selected; off a card, the selected one comes back.
		if picking_hover() != -1:
			return picking_hover()
		return gs.selected_uid
	if not gs.piles.is_open() and log_card.is_empty() and gs.hover != null and not gs.hover.hv.is_empty():
		return int(gs.hover.hv.get("uid", -1))
	return -1


## The hovered card while I pick the target of an effect on the board (-1 otherwise, or when it is the selected card).
func picking_hover() -> int:
	if gs.selection == null or gs.hover == null or gs.hover.hv.is_empty() or not gs.selection.board_targeting():
		return -1
	var uid := int(gs.hover.hv.get("uid", -1))
	return uid if uid != gs.selected_uid and not find_card(uid).is_empty() else -1


## Shows the current card's details (with the reasons its actions are unavailable). An open pile
## list holds the panel like a selected card (2026-10-18) until it is closed or another card is
## clicked.
func render() -> void:
	if gs.piles.is_open():
		if not gs.piles.scroll.visible:
			gs.piles.render()
		sync_tabs()
		return
	var duid := details_uid()
	var c := find_card(duid)
	if c.is_empty() and not log_card.is_empty():
		c = log_card                      # opened from the game log
		duid = -7
	var notes := []
	if not c.is_empty() and not gs.reviewing():   # group M: after the series nothing is "cannot" (nothing acts)
		for a in gs.mv.get("actions", []):
			if a.get("uid", -1) == duid and not a["ok"] and a.get("reason", "") != "":
				var verb := String(a["label"]).to_lower()
				if verb.begins_with("to "):
					verb = "change " + verb   # stance labels: "To Defense" -> "change to defense"
				notes.append("Cannot %s: %s" % [verb, a["reason"]])
	var uid_key := duid if not c.is_empty() else -1
	var sig := "%d|%d|%d" % [uid_key, hash(c), hash(notes)]
	sync_tabs()
	if sig == details_sig:
		return
	var same_card: bool = details_sig.begins_with("%d|" % uid_key)
	details_sig = sig
	var keep: int = details_scroll.scroll_vertical if same_card else 0
	_set_empty(c.is_empty())
	if c.is_empty():
		details_view.show_empty("")   # #42: the illustrated empty state carries the hint
	else:
		details_view.art_crop_h = art_crop_height(details_scroll.size.y)
		details_view.show_card(c, notes)
	details_scroll.set_deferred("scroll_vertical", keep)
	_update_scroll_cue.call_deferred()


## F7: what the details show now, for the sidebar tabs: "pile:<zone>" (a pile or the draft list),
## "card:<uid>" (a selected card), "hover:<uid>" (a hovered card while nothing is selected; D14: it does not
## bring the details forward over the game log), "log:<id>" (a card opened from the log), or "" for nothing.
func subject() -> String:
	if gs.piles.is_open():
		return "pile:" + gs.piles.zone
	var duid := details_uid()
	if duid != -1 and not find_card(duid).is_empty():
		return ("card:%d" if gs.selected_uid == duid else SideTabs.HOVER + "%d") % duid
	if not log_card.is_empty():
		return "log:%d" % int(log_card.get("id", -1))
	return ""


## F7: tells the sidebar tabs the current subject (Card details comes forward for a new one).
func sync_tabs() -> void:
	if gs != null and gs.sidebar != null and gs.sidebar.tabs != null:
		gs.sidebar.tabs.sync(subject())


## Empty-space click (F03-26): closes the passive pile list (not the draft list, which stays
## while drafting) and a card opened from the log, and drops the hover. Sends nothing and never
## touches a pending choice. True when something closed.
func dismiss_passive() -> bool:
	var did := false
	if not log_card.is_empty():
		log_card = {}
		details_sig = ""
		did = true
	if gs.piles.pile_open():
		gs.piles.close()
		did = true
	elif did:
		render()
	if did:
		gs.hover.clear()
	return did


## Makes way for a pile or draft list in the panel.
func step_aside() -> void:
	details_scroll.visible = false
	empty_art.visible = false
	_update_scroll_cue()


## Takes the panel back from a list.
func come_back() -> void:
	details_scroll.visible = true
	details_sig = ""
	render()


## Shows a card by its definition or instance view until another is selected; one selection at a time, so the selected
## card (and a lifted Hand card) drops back.
func _show_view(c: Dictionary) -> void:
	gs.selection.deselect()
	log_card = c
	details_sig = ""
	Sfx.play("select")
	gs.board.render()
	render()
