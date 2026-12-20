class_name GameRewardPanels
extends RefCounted
## The rewards between games (UI redesign "Gilt", owner 5 Dec 2026: a full-screen "Series Rewards" page,
## reward-screen.png; rules: design/quick-specs/rewards-v2-upgrades.md, unchanged).
##
## Layout: "SPEND YOUR GOLD" at the left (the rewards as rows with their cost in gold, the basic-unit
## rewards under BASIC UNITS, the gold left at the foot; owner 8 Dec 2026: reward points are gold); the open reward in the centre (the
## last game's result, the reward's gilded title, the series score, the reward's content and a footer of
## View deck, Skip / Finish and the reward's action); "THE SERIES" at the right (dial, both players' status,
## the rewards chosen so far as cards two across with a badge for each change, O28; owner 8 Dec 2026: no games
## list).
##
## Centre content per reward: Draft a card = the five category banners (a click drafts one), then (the offer
## pending) its three cards in the banners' place (RW1, owner 7 Dec 2026: no separate page); Add a card = the
## searchable, filterable list of the whole offerable pool;
## Duplicate / Remove / Upgrade a card = the deck as cards to pick a copy (Upgrade then rolls three wax
## seals); Change basic units = the Type x Race tiles and the now / after cards; Add a basic unit = the
## deck's basic unit and its copies.
##
## State machine: `mode` is the open reward. With an offer pending (Draft a card's cards, the upgrade roll)
## the centre shows it and the list is locked. Otherwise the open reward stays open after it is taken, and
## when it cannot be taken the first reward that can is opened, so the centre is never empty. Local choices
## not sent yet (the copy, the card picked in the list, the basic unit's Type and Race) live
## here; an offered card has no local choice (a click claims it).

## The footer's secondary buttons (View deck, Skip / Finish): design size.
const FOOTER_BUTTON_W := 192.0
const FOOTER_BUTTON_H := 48.0
## Deck cards in the Duplicate / Upgrade / Remove grids (G8, owner 7 Dec 2026: the readable card width of the
## Add a card reward; the grid scrolls).
const DECK_CARD := Vector2(CardBrowser.READABLE_W, CardBrowser.READABLE_W / GiltCardFace.ASPECT)
## The upgrade roll: seal size and the width of one choice; the copy's card (E2 (owner, 7 Dec 2026): cards a bit taller, 2:3; 206.3 x 291.6 before).
const STAMP_PX := 112.0
const STAMP_PX_COMPACT := 90.0
const STAMP_CHOICE_W := 148.0
const ROLL_CARD := Vector2(206.3, 309.45)
## Seconds the other offered cards take to fade once one is claimed.
const COLLAPSE_TIME := 0.24
## Draft a card (RW1, owner 7 Dec 2026): the banners' pane height (the room over them and the banner), so the
## three offered cards take the banners' place in the same space and the footer stays where it was; the
## banners' exit before the offer (the others fade and sink, the chosen one lights up).
const BANNER_TOP := 42.0
const BANNER_EXIT := 0.2
## Reward rows: height and gap (design 56, 6).
const ROW_H := 56.0
const ROW_GAP := 6
## The room before the BASIC UNITS section (the design's 10 px spacer).
const BASIC_GAP := 10.0
const COMPACT_H := 820.0
## L2: seconds after a take is sent before a refused take's offer is shown again.
const RECOVER_AFTER := 2.1
## The rewards opening: the rows rise this long after the page appears; the gems pop a little earlier.
const REVEAL_TILES_AT := 0.22
const REVEAL_GEMS_AT := 0.08

## The host screen this component works on.
var gs: GameScreen
## The rewards view a campaign room's automatic finish was sent for (RewardRules.skip_to_map), so it is sent once.
var _auto_finish_sig := 0
## The open reward ("" until the first render opens one).
var mode: String = ""
## F10: signature of the offer whose card was claimed (a second claim on the same offer is ignored until
## the authority answers), and when, so a rejected take can be retried.
var _took_sig: int = 0
var _took_at: int = 0
## The deck copy picked in the Duplicate / Upgrade / Remove grid (its group key, "" = none).
var _sel: String = ""
## The card picked in Add a card's list (-1: none).
var _choose_sel: int = -1
## Basic-unit change being composed.
var _basic_race: String = ""
var _basic_type: String = ""
## Chosen-reward chips already shown.
var _ledger_seen: int = 0
## L2: true while a claimed card's fold plays, before its `reward_add` is sent.
var _taking: bool = false
## True from opening a reward until its centre is first shown (it then fades in).
var _fresh_panel: bool = false
## Until when (ticks, ms) the open deck grid's card reveal runs (batch 4).
var _deck_reveal_until: int = 0
## The game whose rewards opening has played its reveal (#63): once per rewards stage.
var _revealed_game: int = -99
## Signature of the upgrade roll whose seal was clicked (and when): one pick per roll.
var _upick_sig: int = 0
var _upick_at: int = 0
## The picks gems (a hovered reward previews what it would spend).
var _pips: GoldPurse
## Add a card's card list: built once per pool and kept between renders (parked on the screen, hidden,
## while another reward shows), so a re-render never rebuilds a few hundred cards.
var _browser: CardBrowser
var _browser_sig: int = 0
## The centre's live parts the local choices update in place.
var _confirm: GiltButton
var _grid_cells: Dictionary = {}
var _offer_shown_sig := 0
var _claim_shown_sig := 0
## The rest site (owner, 10 Dec 2026 b, #10; RestSiteView): the picker open over the medallions ("", "duplicate",
## "upgrade"), and what outlives the page's rebuilds (the entrance played, the HP, gold and rewards last shown).
var rest_pick := ""
var rest_memo: Dictionary = {}


func _init(screen: GameScreen) -> void:
	gs = screen


## Sends reward_finish once for rewards view `r` (a re-render before the Series moves on sends nothing more).
func _finish_once(r: Dictionary) -> void:
	var sig := hash([r.get("taken", []), r.get("left", 0), gs.view.get("game_no", -1)])
	if sig == _auto_finish_sig:
		return
	_auto_finish_sig = sig
	# After this render (the answer re-renders the screen).
	(func(): if is_instance_valid(gs): gs.send({"t": "reward_finish"})).call_deferred()


func _compact() -> bool:
	return gs != null and gs.size.y < COMPACT_H


func _deck() -> Array:
	return gs.view.get("deck", []) if gs != null else []


func _frame() -> Vector2:
	return gs.overlays.overlay.frame_size()


# ------------------------------------------------------------------ render

## Fills the page with the rewards stage. Returns true (the page keeps its full size).
func render() -> bool:
	if RestSiteView.is_rest(gs.view):
		return _render_rest()
	var ov := gs.overlays
	var r: Dictionary = gs.view["rewards"]
	if r["taken"].is_empty():
		_ledger_seen = 0
	_confirm = null
	_grid_cells = {}
	var deck := _deck()
	var game_no := int(gs.view.get("game_no", -1))
	var intro: bool = game_no != _revealed_game and r["taken"].is_empty() and RewardRules.pending_kind(r) == "" and not bool(r["done"])
	_revealed_game = game_no
	var was := mode
	var finished := bool(r["done"]) or RewardRules.nothing_left(r, deck)
	if RewardRules.skip_to_map(r, deck):
		# Owner, 10 Dec 2026: "If a player can't afford any of the rewards we shouldn't show them the 'rewards chosen'
		# page we should just send them to the map direct": the rewards finish at once (Main fades to the map); the
		# page stays as it was, with no reward open, until then.
		finished = false
		_finish_once(r)
	mode = RewardRules.effective_mode(mode, r, deck) if not finished else ""
	if mode != was:
		_reset_choices()
	ov.overlay.top_bar.visible = true
	var frame := _frame()
	var left := _list_panel(r, deck)
	ov.overlay_box.add_child(left)
	ov.place_left(left, frame)
	var side: Control = _campaign_side(r) if r.has("kinds") else _series_side(r)
	ov.overlay_box.add_child(side)
	ov.place_right(side, frame)
	var c := ov.centre_rect(frame, 136.0)
	var centre := VBoxContainer.new()
	centre.name = "RewardStage"
	centre.position = c.position
	centre.size = c.size
	centre.add_theme_constant_override("separation", 14)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.overlay_box.add_child(centre)
	var title := "Rewards chosen" if finished else _centre_title(r)
	# Campaign (owner, 8 Dec 2026): a room, not a series: "Victory" over the title (nothing after a rest), no score.
	var campaign := String(gs.view.get("mode", "")) == "campaign"
	var eyebrow := ("Victory" if not (gs.view.get("history", []) as Array).is_empty() else "") if campaign else ov.last_game_line()
	centre.add_child(ov.page_header(eyebrow, title, 38, not campaign))
	var pane := Control.new()
	pane.name = "RewardPane"
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(pane)
	var content: Control = null
	var pk := RewardRules.pending_kind(r)
	if bool(r["done"]):
		content = _done_pane(r)
	elif finished:
		content = _spent_pane()
	else:
		match mode:
			"claim": content = _claim_pane(r)
			"draft": content = _offer_pane(r) if pk == "draft" else _draft_banners(r)
			"add": content = _add_pane(r)
			"duplicate": content = _deck_pane("duplicate", deck, r)
			"upgrade": content = _upgrade_roll(r, deck) if pk == "upgrade" else _deck_pane("upgrade", deck, r)
			"remove": content = _deck_pane("remove", deck, r)
			"basic": content = _basic_pane(r, deck)
			"extra_basic": content = _extra_basic_pane(deck)
			"heal": content = _heal_pane(r)
	if content != null:
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pane.add_child(content)
		# The lists fill the centre; the other rewards keep their own height and the footer follows them
		# (reward-screen.png: the footer sits just under the banners).
		if not (mode in ["add", "duplicate", "remove"] or (mode == "upgrade" and pk != "upgrade")) and not finished:
			pane.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			pane.custom_minimum_size.y = content.get_combined_minimum_size().y
		if _fresh_panel and not UIStyle.reduce_motion and gs.is_inside_tree() and pk != "draft":
			content.modulate.a = 0.0
			content.create_tween().tween_property(content, "modulate:a", 1.0, UIStyle.dur(0.18))
		# Owner, 9 Dec 2026, batch 4: a deck grid (Duplicate / Upgrade / Remove) reveals card by card as it opens
		# (CardReveal), and again on a rebuild that lands mid-reveal.
		if content.name == "DeckPick" and (_fresh_panel or mode != was or Time.get_ticks_msec() < _deck_reveal_until):
			var cws := content.find_children("*", "CardWidget", true, false)
			var first := _fresh_panel or mode != was
			if CardReveal.play(content, cws, Vector2.INF, first) and first:
				_deck_reveal_until = Time.get_ticks_msec() + int(CardReveal.total_for(cws.size()) * 1000.0)
	_fresh_panel = false
	centre.add_child(_footer(r))
	if intro:
		reveal(left, left.find_children("Reward_*", "RewardRow", true, false))
	return true


# ------------------------------------------------------------------ the rest site

## A rest room's rewards as the rest site (RestSiteView) over the whole page, under the top bar.
func _render_rest() -> bool:
	var ov := gs.overlays
	var c: Dictionary = gs.view.get("campaign", {})
	var sig := hash([c.get("seed", ""), c.get("floor", 0), gs.view.get("save_id", "")])
	if int(rest_memo.get("sig", 0)) != sig:
		rest_memo = {"sig": sig}
		rest_pick = ""
	_confirm = null
	_grid_cells = {}
	ov.overlay.top_bar.visible = true
	ov.overlay.set_top(CampaignRun.TITLE)   # the road's title, as the map's bar (design rest.png)
	var view := RestSiteView.new(self, gs.view["rewards"], _deck(), _frame())
	ov.overlay_box.add_child(view)
	return true


## Takes rest reward `cmd` (Heal) with the reward's own sound.
func take_rest(cmd: Dictionary) -> void:
	_take(cmd)


## Opens the rest's Duplicate or Upgrade picker (`key`) over the medallions.
func open_rest_pick(key: String) -> void:
	rest_pick = key
	rest_memo["pick_fresh"] = true
	mode = key
	_reset_choices()
	gs.overlays.refresh()


## Back from a rest picker to the medallions (nothing spent).
func close_rest_pick() -> void:
	rest_pick = ""
	mode = ""
	_reset_choices()
	gs.overlays.refresh()


## The rewards page's own picker for the rest: the deck grid of `key` ("duplicate" / "upgrade"), or the upgrade's roll
## once paid (`roll`).
func rest_pane(key: String, roll: bool, r: Dictionary, deck: Array) -> Control:
	mode = key
	if roll:
		return _upgrade_roll(r, deck)
	return _deck_pane(key, deck, r)


## The open picker's action button (null when none).
func confirm_button() -> GiltButton:
	return _confirm if _confirm != null and is_instance_valid(_confirm) else null


## The centre's title: the open reward's name ("Draft a card"), the drafted category's offer ("Choose a Unit")
## or the roll ("Choose an upgrade").
func _centre_title(r: Dictionary) -> String:
	if RewardRules.pending_kind(r) == "upgrade":
		return "Choose an upgrade"
	if RewardRules.pending_kind(r) == "draft":
		var cat := String(r.get("offer_type", ""))
		if cat == "spoils" or cat == "all":
			return "Choose a card"            # campaign: a card of the beaten deck, or of the whole pool
		return DraftView.offer_title(String(UIStyle.CATEGORY_NAMES.get(cat, cat.capitalize()))) if cat != "" else "Choose a card"
	if mode == "claim":
		return "Choose a card"
	return RewardRules.title_of(mode) if mode != "" else "Rewards"


func _reset_choices() -> void:
	_sel = ""
	_choose_sel = -1
	_basic_type = ""
	_basic_race = ""


## The rewards opening (design review #63): one rising `reward_reveal` chime, the picks gems pop in one by
## one, then the reward rows rise in a stagger (fade, scale 0.94 -> 1). Under reduce motion the rows fade
## in together and the gems are simply there. Returns the row tween (null when nothing animates).
func reveal(picks: Control, tiles: Array) -> Tween:
	Sfx.play("reward_reveal")
	var pips := picks.find_children("*", "GoldPurse", true, false)
	if not pips.is_empty():
		(pips[0] as GoldPurse).pop_in(REVEAL_GEMS_AT)
	if tiles.is_empty() or not (tiles[0] as Control).is_inside_tree():
		return null
	var tw := (tiles[0] as Control).create_tween()
	tw.set_parallel(true)
	for i in tiles.size():
		var t: Control = tiles[i]
		var rest_a := t.modulate.a
		t.modulate.a = 0.0
		var rest := Color(1, 1, 1, rest_a)
		if UIStyle.reduce_motion:
			tw.tween_property(t, "modulate", rest, UIStyle.motion("reduced"))
			continue
		var at := UIStyle.dur(REVEAL_TILES_AT) + UIStyle.motion("stagger") * i
		tw.tween_callback(func() -> void:
			if is_instance_valid(t):
				t.pivot_offset = t.size / 2.0).set_delay(at)
		UIStyle.tween_token(tw, t, "modulate", rest, "hover").set_delay(at)
		UIStyle.tween_token(tw, t, "scale", Vector2.ONE, "panel_in").from(Vector2(UIStyle.PANEL_IN_SCALE, UIStyle.PANEL_IN_SCALE)).set_delay(at)
	return tw


## Opens reward `key` (its centre fades in).
func choose_mode(key: String) -> void:
	if key == mode:
		return
	mode = key
	_reset_choices()
	_fresh_panel = true
	if gs != null and is_instance_valid(gs) and gs.is_inside_tree():
		gs.overlays.refresh()


## L2: true while a claimed card's fold plays. The series screen holds its rebuilds meanwhile.
func folding() -> bool:
	return _taking


## Shows what reward costing `n` gold would leave (0: none); `release` (the pointer left a row) clears it after the
## purse's hold instead of at once.
func _preview_spend(n: int, release: bool = false) -> void:
	if _pips == null or not is_instance_valid(_pips):
		return
	if release and n == 0:
		_pips.release_spend()
	else:
		_pips.spend = n


## Sends a reward command (the gem-set sound) and clears the local choices.
func _take(cmd: Dictionary) -> void:
	Sfx.play("reward_pick")   # #62: a gem set in its socket
	_reset_choices()
	_preview_spend(0)
	gs.send(cmd)


# ------------------------------------------------------------------ the list (left)

## "SPEND YOUR PICKS": the rewards as rows (the open one lit, those out of reach faded), BASIC UNITS, and
## the picks left at the foot.
func _list_panel(r: Dictionary, deck: Array) -> GiltPanel:
	var panel := GiltPanel.new(Vector4(22, 26, 22, 26), true)
	panel.name = "RewardMenu"
	var v := VBoxContainer.new()
	v.name = "RewardList"
	v.add_theme_constant_override("separation", ROW_GAP)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	v.add_child(Gilt.eyebrow("SPEND YOUR GOLD", 12, Gilt.GOLD, 4.0))
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	v.add_child(gap)
	var pk := RewardRules.pending_kind(r)
	var done := bool(r["done"])
	for rw in RewardRules.rewards_shown(r):
		var key := String(rw[0])
		if key == RewardRules.BASIC_REWARDS[0]:
			var g2 := Control.new()
			g2.name = "BasicGap"
			g2.custom_minimum_size.y = BASIC_GAP
			v.add_child(g2)
			v.add_child(GiltSection.new("Basic units", 13))
		var row := RewardRow.new(key, String(rw[1]), String(rw[2]), RewardRules.cost_of(key, r), RewardRules.PALETTE[key], ROW_H)
		row.selected = key == mode and not done
		row.disabled = done or (not row.selected and not RewardRules.available(key, r, deck))
		if pk != "" and not row.selected:
			row.disabled = true
		row.pressed.connect(func(): choose_mode(key))
		# Batch b #51: leaving a row clears its preview a moment later (GoldPurse.release_spend), so moving to the next
		# row does not flicker.
		row.hovered.connect(func(on: bool): _preview_spend(RewardRules.cost_of(key, r) if on and not row.disabled and pk == "" and key != mode else 0, not on))
		v.add_child(row)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	v.add_child(_picks_plate(int(r["left"])))
	return panel


## The gold wallet (reward-screen.png's "PICKS LEFT" well; owner 8 Dec 2026: gold, in every mode): a dark well
## with the coins and the gold left (show, don't tell: no caption, the coins say what it is).
func _picks_plate(left: int) -> Control:
	var w := DraftView.Wallet.new("")
	w.name = "Picks"
	var cap := w.find_child("Caption", true, false) as Control
	if cap != null:
		cap.get_parent().remove_child(cap)
		cap.queue_free()
	var purse := GoldPurse.new()
	purse.left = left
	w.body.add_child(purse)
	_pips = purse
	return w


# ------------------------------------------------------------------ the series (right)

func _series_side(r: Dictionary) -> SeriesPanel:
	var ov := gs.overlays
	var sp := ov.series_panel(false, 20)
	sp.make_compact()   # owner, 10 Dec 2026: a smaller dial and player rows
	if bool(r["done"]):
		sp.players[0].set_status("Done", "circle-check", Gilt.GOOD)
	else:
		sp.players[0].set_status("Picking rewards", "loader")
	if bool(r.get("opponent_done", false)):
		sp.players[1].set_status("Done", "circle-check", Gilt.GOOD, "ReadyTick")
	else:
		sp.players[1].set_status("Picking rewards", "loader")
	# Owner, 8 Dec 2026: no Games list here (the dial and the scores already show the series); the chosen rewards
	# take the panel's free height, two cards across, scrolling when there are more.
	var taken: Array = r.get("taken", [])
	if not taken.is_empty():
		var sec := GiltSection.new("Chosen", 13)
		sec.name = "SectionChosen"
		sp.add_item(sec)
		var sc := SmoothScroll.new()
		sc.name = "ChosenScroll"
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.mouse_filter = Control.MOUSE_FILTER_PASS
		sp.add_fill(sc)
		var flow := chosen_cards(taken)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(flow)
	# Owner, 11 Dec 2026 (#9): the panel's elements spread over its height (SpreadGaps).
	SpreadGaps.install(sp.box, sp.box.find_child("ChosenScroll", false, false) as ScrollContainer, SERIES_GAPS)
	return sp


## O28 (owner, 7 Dec 2026): the rewards chosen so far as small cards, each with a badge for its change (added,
## upgraded, removed, basic units changed; ChosenReward). The entries not shown before pop in.
func chosen_cards(taken: Array) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = "RewardsChosen"
	flow.add_theme_constant_override("h_separation", CHOSEN_GAP.x)
	flow.add_theme_constant_override("v_separation", CHOSEN_GAP.y)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _ledger_seen > taken.size():
		_ledger_seen = 0
	var fresh := 0
	for i in taken.size():
		var c := ChosenReward.new(String(taken[i]), CHOSEN_CARD)
		c.name = "Chosen%d" % i
		if gs != null:
			c.inspected.connect(gs.inspect.inspect_widget)
		flow.add_child(c)
		if i >= _ledger_seen:
			c.pop_in.call_deferred(UIStyle.motion("stagger") * fresh)
			fresh += 1
	_ledger_seen = taken.size()
	flow.resized.connect(fit_chosen.bind(flow))
	return flow


## Owner, 8 Dec 2026: the chosen cards stay two to a row whatever the row's width (the scroll bar takes some once
## the list scrolls; the panel is narrower in a small window): each card's size comes from the row (2:3).
static func chosen_card_size(row_w: float) -> Vector2:
	var over := ChosenReward.BADGE / 2.0 - ChosenReward.BADGE_IN
	var w := clampf(floorf((row_w - CHOSEN_GAP.x) / 2.0 - over), 40.0, CHOSEN_CARD.x)
	return Vector2(w, roundf(w * 1.5))


## Fits the chosen cards in `flow` to its width (chosen_card_size).
static func fit_chosen(flow: HFlowContainer) -> void:
	if not is_instance_valid(flow) or flow.size.x <= 1.0:
		return
	var sz := chosen_card_size(flow.size.x)
	for c in flow.get_children():
		if c is ChosenReward:
			(c as ChosenReward).set_card_px(sz)


## The chosen rewards' cards: the gaps between them and the card's size, two to a row filling the series panel's
## width (owner, 8 Dec 2026; each entry is its card plus the badge's overhang, ChosenReward).
const CHOSEN_GAP := Vector2i(10, 12)
## (SeriesPanel.INNER_W 284 - gap 10) / 2 - the badge's 7 px overhang = 130 wide, 2:3: the largest size; a narrower
## row gets smaller cards (chosen_card_size).
const CHOSEN_CARD := Vector2(130, 195)


## Owner, 11 Dec 2026 (#9: "add a bit more space between the elements on the right so that the content takes up the full
## height of the pane"): the right panel's gaps, {after the child named: [base px, weight, most extra px]}. SpreadGaps
## grows each gap from its base by its weight's share of the panel's free height, up to its most, so the content reaches
## down the panel; the elements keep their size. The header's gaps grow least (the two player rows stay a pair, the
## Chosen title stays with its cards), the gap above the chosen cards most.
const SERIES_GAPS := {"Caption": [8.0, 1.0, 14.0], "SeriesDial": [8.0, 1.5, 26.0], "Player0": [8.0, 0.5, 6.0],
	"Player1": [8.0, 2.0, 60.0], "SectionChosen": [8.0, 0.5, 6.0]}
const CAMPAIGN_GAPS := {"RunStats": [16.0, 1.0, 20.0], "SectionChosen": [8.0, 0.5, 6.0]}


# ------------------------------------------------------------------ footer

## The centre's footer: View deck, Skip / Finish, then the open reward's action (primary).
func _footer(r: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.name = "RewardsFooter"
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	if gs.view.has("deck") and not r.has("kinds"):
		# A campaign room's deck is the top bar's deck icon (owner, 10 Dec 2026; GameSeriesOverlay.show_deck_tool).
		h.add_child(view_deck_button())
	# Campaign: the run's map is the page top bar's map icon (owner, 10 Dec 2026; GameSeriesOverlay._page_tools), no
	# longer a View map button here.
	if not bool(r["done"]) and RewardRules.nothing_left(r, _deck()):
		pass   # nothing left to take (a campaign room): the rewards finish by themselves (RewardRules.skip_to_map)
	elif not bool(r["done"]):
		var fin := GiltButton.new("Finish" if not r["taken"].is_empty() else "Skip", "secondary", "skip-forward")
		fin.name = "FinishRewards"
		fin.custom_minimum_size.y = FOOTER_BUTTON_H
		fin.disabled = RewardRules.pending_kind(r) != ""
		fin.pressed.connect(func(): gs.send({"t": "reward_finish"}))
		h.add_child(fin)
		if _confirm != null:
			if _confirm.get_parent() != null:
				_confirm.get_parent().remove_child(_confirm)
			h.add_child(_confirm)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	return m


## The "View deck" button (secondary, the layers icon) that opens the deck modal. The rewards footer has it,
## and the waiting screens of the series.
func view_deck_button() -> GiltButton:
	var see := GiltButton.new("View deck", "secondary", "layers")
	see.name = "ViewDeckButton"
	see.custom_minimum_size = Vector2(FOOTER_BUTTON_W, FOOTER_BUTTON_H)
	see.pressed.connect(gs.overlays.deck_modal.show_own)
	return see


## The open reward's action (primary, the gem-set sound; it previews its cost on the gems).
func _confirm_button(text: String, key: String, r: Dictionary) -> GiltButton:
	var ok := GiltButton.new("", "primary")
	ok.name = "RewardConfirm"
	EnterKey.flag(ok, 1)   # owner, 14 Dec 2026 (#21): Enter takes the open reward (disabled until a card is chosen)
	ok.font_size = 17
	ok.height = 54.0
	ok.pad_x = 56.0
	ok.text = text
	fit_min(ok, 280.0)
	ok.set_meta(Sfx.BUTTON_META, "none")
	ok.mouse_entered.connect(func(): _preview_spend(0 if ok.disabled else RewardRules.cost_of(key, r)))
	ok.mouse_exited.connect(func(): _preview_spend(0))
	return ok


## Enables the centre's action for the current local choice.
func _sync_confirm() -> void:
	if _confirm == null or not is_instance_valid(_confirm):
		return
	match mode:
		"add":
			_confirm.disabled = _choose_sel == -1
			_confirm.text = "Add %s" % _short(String(CardDB.get_def(_choose_sel).get("name", ""))) if _choose_sel != -1 else "Add a card"
		"duplicate", "upgrade", "remove":
			_confirm.disabled = _sel == ""
			var word: String = {"duplicate": "Duplicate", "upgrade": "Upgrade", "remove": "Remove"}[mode]
			var nm := ""
			if _sel != "":
				nm = String(CardDB.get_def(int(_sel.get_slice("|", 0))).get("name", ""))
			_confirm.text = "%s %s" % [word, _short(nm)] if nm != "" else word
	fit_min(_confirm, 280.0)


## A button at least `w` wide (its label's width otherwise; GiltButton sizes itself to its text).
static func fit_min(b: GiltButton, w: float) -> void:
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, w)


## A card name short enough for a primary button.
static func _short(nm: String) -> String:
	return nm if nm.length() <= 18 else nm.substr(0, 17).strip_edges() + "…"


# ------------------------------------------------------------------ Draft a card

## Draft a card: the card categories as tall banners (reward-screen.png). RW1 (owner, 7 Dec 2026): a click on a
## banner drafts it at once (no selection, no Draft button): it spends the cost and its three cards take the
## banners' place (the other banners fade and sink, the chosen one lights up, then the cards flip in).
func _draft_banners(r: Dictionary) -> Control:
	var col := VBoxContainer.new()
	col.name = "DraftTypes"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.name = "CategoryBanners"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 17)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := MarginContainer.new()
	# 14 px over the banners, and the room of the design's sub line (dropped: show, don't tell).
	pad.add_theme_constant_override("margin_top", int(BANNER_TOP))
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	col.add_child(pad)
	var types: Array = r.get("types", [])
	var banners: Array = []
	var can := RewardRules.available("draft", r, _deck())
	for cat in types:
		var key := String(cat)
		var b := CategoryBanner.new(key, "All cards" if key == "all" else String(UIStyle.CATEGORY_NAMES.get(key, key.capitalize())))
		b.name = "Type_" + key
		b.picked.connect(func(): draft_category(key, banners))
		b.activated.connect(func(): draft_category(key, banners))
		if can:
			b.mouse_entered.connect(func(): _preview_spend(RewardRules.cost_of("draft", r)))
			b.mouse_exited.connect(func(): _preview_spend(0))
		else:
			b.enabled = false   # B31: no hover glow on a banner that cannot be drafted
			b.modulate = Color(1, 1, 1, 0.5)
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		banners.append(b)
		row.add_child(b)
	return col


## RW1: drafts category `key` (a click on its banner): the gem-set sound, the banners' exit (`banners`, the
## chosen one lit), then reward_type (the authority spends the cost and offers three cards). Nothing while the
## reward cannot be taken or a draft is already on its way. Returns true when the draft was started.
func draft_category(key: String, banners: Array = []) -> bool:
	var r: Dictionary = gs.view.get("rewards", {})
	if _taking or not RewardRules.available("draft", r, _deck()) or not (key in (r.get("types", []) as Array)):
		return false
	_preview_spend(0)
	Sfx.play("reward_pick")
	var live := banners.filter(func(b): return is_instance_valid(b) and (b as Control).is_inside_tree())
	if UIStyle.reduce_motion or live.is_empty():
		gs.send({"t": "reward_type", "category": key})
		return true
	var tw := (live[0] as Control).create_tween().set_parallel(true)
	for b in live:
		var cb := b as CategoryBanner
		cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cb.pivot_offset = cb.size / 2.0
		if cb.key == key:
			cb.selected = true
			tw.tween_property(cb, "scale", Vector2(1.04, 1.04), UIStyle.dur(BANNER_EXIT * 0.6)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(cb, "modulate:a", 0.0, UIStyle.dur(BANNER_EXIT * 0.5)).set_delay(UIStyle.dur(BANNER_EXIT * 0.5))
		else:
			tw.tween_property(cb, "modulate:a", 0.0, UIStyle.dur(BANNER_EXIT * 0.8)).set_trans(Tween.TRANS_SINE)
			tw.tween_property(cb, "scale", Vector2(0.94, 0.94), UIStyle.dur(BANNER_EXIT * 0.8)).set_trans(Tween.TRANS_SINE)
	_taking = true
	_after(UIStyle.dur(BANNER_EXIT), func():
		_taking = false
		if not is_instance_valid(gs) or not gs.is_inside_tree():
			return
		if String(gs.view.get("stage", "")) == Series.STAGE_REWARDS and RewardRules.available("draft", gs.view.get("rewards", {}), _deck()):
			gs.send({"t": "reward_type", "category": key})
		gs.overlays.refresh())
	return true


## RW1: the drafted category's three cards in the centre, in the banners' place (same height, so the footer stays
## put): hover flips a card to its rules, right click inspects it, a click claims it (P8) and the others fold
## away. A new offer flips in card by card.
func _offer_pane(r: Dictionary) -> Control:
	var pad := MarginContainer.new()
	pad.name = "DraftOfferPane"
	pad.add_theme_constant_override("margin_top", int(BANNER_TOP - SpoilsOffer.HALO_PAD))
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sig := RewardRules.offer_sig(r)
	var views: Array = []
	for c in r["offer"]:
		views.append(DeckView.card_view(c))
	var offer := SpoilsOffer.new(views)
	offer.name = "DraftOffer"
	offer.v_align = 0.0
	offer.custom_minimum_size.y = CategoryBanner.H + SpoilsOffer.HALO_PAD
	pad.add_child(offer)
	for i in offer.cards.size():
		var cw: CardWidget = offer.cards[i]
		cw.set_meta("reward_offer", i)
		cw.right_pressed.connect(gs.inspect.inspect_widget)
	offer.card_claimed.connect(func(i: int): pick_offer(i, sig, offer))
	if sig != _offer_shown_sig:
		_offer_shown_sig = sig
		_reveal_next_frame(offer)
	return pad


## Claim reward (campaign fights; owner, 9 Dec 2026, batch 4): the beaten deck's cards, its main card in the middle,
## in the Draft a card offer's layout. A click claims one for free (the others fold away first).
func _claim_pane(r: Dictionary) -> Control:
	var pad := MarginContainer.new()
	pad.name = "ClaimPane"
	pad.add_theme_constant_override("margin_top", int(BANNER_TOP - SpoilsOffer.HALO_PAD))
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var views: Array = []
	for c in r.get("spoils", []):
		views.append(DeckView.card_view(c))
	var offer := SpoilsOffer.new(views)
	offer.name = "ClaimOffer"
	offer.v_align = 0.0
	offer.custom_minimum_size.y = CategoryBanner.H + SpoilsOffer.HALO_PAD
	pad.add_child(offer)
	for i in offer.cards.size():
		var cw: CardWidget = offer.cards[i]
		cw.set_meta("reward_claim", i)
		cw.right_pressed.connect(gs.inspect.inspect_widget)
	offer.card_claimed.connect(func(i: int): claim_card(i, offer))
	var sig := hash(r.get("spoils", []).map(func(c): return int(c.get("id", -1))))
	if sig != _claim_shown_sig:
		_claim_shown_sig = sig
		_reveal_next_frame(offer)
	return pad


## Hides the new offer's cards and reveals them next frame, once they are laid out. Bound to the offer: one freed before
## the frame (the page rendered again) takes the connection with it.
func _reveal_next_frame(offer: SpoilsOffer) -> void:
	for cw in offer.cards:
		(cw as CardWidget).modulate.a = 1.0 if UIStyle.reduce_motion else 0.0
	if gs.is_inside_tree():
		gs.get_tree().process_frame.connect(offer.reveal.bind(0.0), CONNECT_ONE_SHOT)


## Claims card `idx` of Claim reward (once): the gem-set sound, the other cards fold away, then reward_claim.
## Returns true when the claim was started.
func claim_card(idx: int, offer: SpoilsOffer = null) -> bool:
	var r: Dictionary = gs.view.get("rewards", {})
	if _taking or not RewardRules.available("claim", r, _deck()) or idx < 0 or idx >= (r.get("spoils", []) as Array).size():
		return false
	Sfx.play("reward_pick")
	if UIStyle.reduce_motion or not gs.is_inside_tree() or offer == null or not is_instance_valid(offer):
		gs.send({"t": "reward_claim", "index": idx})
		return true
	offer.fold_others(idx, UIStyle.dur(COLLAPSE_TIME))
	_taking = true
	_after(UIStyle.dur(COLLAPSE_TIME), func():
		_taking = false
		if not is_instance_valid(gs) or not gs.is_inside_tree():
			return
		var now: Dictionary = gs.view.get("rewards", {})
		if String(gs.view.get("stage", "")) == Series.STAGE_REWARDS and RewardRules.available("claim", now, _deck()):
			gs.send({"t": "reward_claim", "index": idx})
		_fresh_panel = true
		gs.overlays.render())
	return true


## Card `idx` of offer `sig` was claimed: the other cards fade away and the take is sent once they have
## gone (L2: from a screen-owned timer, so a rebuild meanwhile cannot lose it). Same guards as take_offer.
func pick_offer(idx: int, sig: int, offer: SpoilsOffer = null) -> bool:
	if not _claim_offer(idx, sig):
		return false
	Sfx.play("reward_pick")   # #62: a gem set in its socket
	if UIStyle.reduce_motion or not gs.is_inside_tree() or offer == null or not is_instance_valid(offer):
		gs.send({"t": "reward_add", "index": idx})
		return true
	offer.fold_others(idx, UIStyle.dur(COLLAPSE_TIME))
	_taking = true
	_after(UIStyle.dur(COLLAPSE_TIME), func(): _send_take(idx, sig))
	return true


## L2: runs `fn` after `sec` seconds on a tween bound to the game screen, which outlives every rebuild.
func _after(sec: float, fn: Callable) -> void:
	var tw := gs.create_tween()
	tw.tween_interval(maxf(sec, 0.0))
	tw.tween_callback(fn)


## L2: sends the take of offer `sig` card `idx` once its fold has played (if that offer is still the live
## one), then lets the held screen catch up with the view.
func _send_take(idx: int, sig: int) -> void:
	_taking = false
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	if _offer_live(sig):
		gs.send({"t": "reward_add", "index": idx})
		_recover_after(RECOVER_AFTER, sig)
	_fresh_panel = true   # RW1: the banners fade back in where the cards were
	gs.overlays.render()


## True while offer `sig` is the pending offer of the current view.
func _offer_live(sig: int) -> bool:
	var r: Dictionary = gs.view.get("rewards", {})
	return String(gs.view.get("stage", "")) == Series.STAGE_REWARDS and RewardRules.pending_kind(r) == "draft" and RewardRules.offer_sig(r) == sig


## If the take of offer `sig` was refused (that same offer is still pending) put it back.
func _recover_after(sec: float, sig: int) -> void:
	_after(sec, func():
		if is_instance_valid(gs) and gs.is_inside_tree() and _offer_live(sig):
			_took_sig = 0
			gs.overlays.refresh())


## The guards of a take: true (and the offer marked taken) for the first valid claim on a live offer.
func _claim_offer(idx: int, sig: int) -> bool:
	var now := Time.get_ticks_msec()
	if sig == _took_sig and now - _took_at < 2000:
		return false
	var r: Dictionary = gs.view.get("rewards", {})
	if RewardRules.pending_kind(r) != "draft" or RewardRules.offer_sig(r) != sig or idx < 0 or idx >= r.get("offer", []).size():
		return false
	_took_sig = sig
	_took_at = now
	return true


# ------------------------------------------------------------------ Add a card

## Add a card: every card of the pool in the house card list (search and filters; it scrolls); the action
## adds the card picked.
func _add_pane(r: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.name = "AddCard"
	v.add_theme_constant_override("separation", 8)
	var b := browser_for(r.get("choose_ids", []))
	b.visible = true
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if b.get_parent() != null:
		b.get_parent().remove_child(b)
	v.add_child(b)
	if b.selected_id != _choose_sel:
		b.select(_choose_sel if _choose_sel != -1 else -1, false)
	_confirm = _confirm_button("Add a card", "add", r)
	_confirm.pressed.connect(func():
		if _choose_sel != -1:
			_take({"t": "reward_choose", "card_id": _choose_sel}))
	_sync_confirm()
	return v


## Add a card's card list for pool `ids` (built once per pool, kept between renders).
func browser_for(ids: Array) -> CardBrowser:
	var sig := hash(ids)
	if _browser != null and is_instance_valid(_browser) and _browser_sig == sig:
		return _browser
	if _browser != null and is_instance_valid(_browser):
		_browser.queue_free()
	var b := CardBrowser.new(true)
	b.name = "ChooseBrowser"
	b.default_sort = "index"   # owner, 24 Nov: lists follow the sheet's index
	b.pool = ids.duplicate()
	b.card_selected.connect(func(id: int):
		_choose_sel = id
		_sync_confirm())
	b.card_clicked.connect(func(id: int):
		# A second click on the picked card puts it back.
		if id == _choose_sel and b.has_meta("was_selected") and int(b.get_meta("was_selected")) == id:
			b.select(-1, false)
			_choose_sel = -1
			_sync_confirm()
		b.set_meta("was_selected", _choose_sel))
	b.card_activated.connect(func(id: int):
		_choose_sel = id
		if _confirm != null and is_instance_valid(_confirm) and not _confirm.disabled:
			_confirm.pressed.emit())
	b.card_inspected.connect(func(id: int):
		var w := b.cell_widget(id)
		if w != null:
			gs.inspect.inspect_widget(w))
	_browser = b
	_browser_sig = sig
	return b


## Parks Add a card's list on the screen, hidden, before the page is cleared.
func park() -> void:
	if _browser == null or not is_instance_valid(_browser) or gs == null:
		return
	var p := _browser.get_parent()
	if p == gs:
		return
	if p != null:
		p.remove_child(_browser)
	_browser.visible = false
	gs.add_child(_browser)


## Frees the parked list (the rewards stage is over).
func drop_parked() -> void:
	if _browser != null and is_instance_valid(_browser):
		_browser.queue_free()
	_browser = null
	_browser_sig = 0


# ------------------------------------------------------------------ Duplicate / Upgrade / Remove

## Duplicate / Upgrade / Remove a card: the deck as cards (copies stacked with their count as pips; each set of
## stamps apart: owner, 10 Dec 2026, a duplicated upgraded card shows its upgrade here too, and Duplicate copies the
## very copy picked, upgrades and all). Click picks a copy (again: puts it back); hover flips a card to its rules; a
## copy Upgrade cannot improve is faded and inert.
func _deck_pane(kind: String, deck: Array, r: Dictionary) -> Control:
	var groups := RewardRules.deck_groups(deck)
	var by_key := {}
	for g in groups:
		by_key[g["key"]] = g
	if not by_key.has(_sel):
		_sel = ""
	var sc := SmoothScroll.new()
	sc.name = "DeckPick"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 10)
	pad.add_child(flow)
	sc.add_child(pad)
	UIStyle.apply_thin_scrollbar(sc)
	var word: String = {"duplicate": "Duplicate", "upgrade": "Upgrade", "remove": "Remove"}[kind]
	_confirm = _confirm_button(word, kind, r)
	_confirm.pressed.connect(func():
		if _sel == "" or not by_key.has(_sel):
			return
		var di: int = by_key[_sel]["deck_index"]
		var cmd := {"t": "reward_" + kind, "deck_index": di}
		if kind == "remove":
			cmd["card_id"] = int(by_key[_sel]["id"])   # an older host reads the card id
		_take(cmd))
	for g in groups:
		# `upgradable` (Series view, 11 Dec 2026): the copy's restrictions and the campaign-only upgrades; an older host
		# sends none, so the category rule stands in.
		var ok := kind != "upgrade" or bool(g["card"].get("upgradable", CardStamps.can_upgrade(String(g["card"].get("category", "")), g["upgrades"])))
		flow.add_child(_deck_cell(g, DECK_CARD, ok))
	_sync_confirm()
	_mark_grid()
	return sc


## One copy group of the deck grid: its card (stamps shown) and, for several copies, their count as pips.
func _deck_cell(g: Dictionary, sz: Vector2, ok: bool) -> Control:
	var cell := DeckCell.new()
	cell.custom_minimum_size = sz + Vector2(0, 14)
	var cw := CardWidget.new()
	cw.setup(DeckView.card_view(g["card"], g["upgrades"]), "hand")
	GameUi.resize_card(cw, sz)
	cw.flip_on_hover = true
	# A pickable copy lights the card's hover halo (owner, 6 Dec 2026); a copy that cannot take the reward
	# stays still.
	cw.auto_hover = ok
	cw.hover_sound = ok
	cw.set_meta("deck_group", g["key"])
	cell.add_child(cw)
	cell.card = cw
	var key: String = g["key"]
	if ok:
		cw.pressed.connect(func(_w):
			Sfx.play("select")
			pick_copy(key))
	else:
		cell.modulate = Color(0.6, 0.6, 0.6, 0.5)
		cw.mouse_default_cursor_shape = Control.CURSOR_ARROW
	cw.right_pressed.connect(gs.inspect.inspect_widget)
	if int(g["count"]) > 1:
		var n := GiltPips.new(int(g["count"]), int(g["count"]), 7.0, 4.0)
		n.name = "Copies"
		cell.add_child(n)
		cell.pips = n
	_grid_cells[key] = cell
	return cell


## Picks copy group `key` of the deck grid, or puts it back when it is already the picked one.
func pick_copy(key: String) -> void:
	_sel = "" if _sel == key else key
	_mark_grid()
	_sync_confirm()


## The picked copy's cell glows (DeckCell: the card list's selection glow, D5).
func _mark_grid() -> void:
	for k in _grid_cells:
		var c: DeckCell = _grid_cells[k]
		if is_instance_valid(c):
			c.selected = k == _sel


## A deck grid cell: the card at the top, the copies' pips under it; the picked one glows. Owner D5 (7 Dec 2026,
## third list: "the glow, not the pulsing corners"): the card list's selection glow (CardBrowser.SelGlow, the
## Add a card pick's warm halo) behind the card, not the CardWidget's selected corner brackets.
class DeckCell extends Control:
	var card: CardWidget
	var pips: GiltPips
	## The selection glow (shown while `selected`), laid on the card's rect.
	var glow: CardBrowser.SelGlow
	var selected := false:
		set(v):
			selected = v
			if glow != null:
				glow.selected = v
				glow.sync()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		glow = CardBrowser.SelGlow.new()
		glow.name = "SelectGlow"
		add_child(glow)
		resized.connect(_layout)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_READY:
			_layout.call_deferred()

	func _layout() -> void:
		if card != null:
			card.size = card.custom_minimum_size
			card.position = Vector2((size.x - card.size.x) / 2.0, 0)
			if glow != null:
				glow.position = card.position
				glow.size = card.size
		if pips != null:
			pips.size = pips.custom_minimum_size
			pips.position = Vector2((size.x - pips.size.x) / 2.0, size.y - pips.size.y)


# ------------------------------------------------------------------ the upgrade roll

## The upgrade roll: the copy being upgraded beside its three possible upgrades as large wax seals (name
## and one-line effect under each); hovering a seal shows it on the card, clicking takes it.
func _upgrade_roll(r: Dictionary, deck: Array) -> Control:
	var compact := _compact()
	var h := HBoxContainer.new()
	h.name = "UpgradeRoll"
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 36)
	var idx := int(r.get("upgrade_index", -1))
	var c: Dictionary = {}
	for e in deck:
		if int(e.get("deck_index", -1)) == idx:
			c = e
	if c.is_empty() and idx >= 0 and idx < deck.size():
		c = deck[idx]
	var have: Array = CardStamps.entries({"upgrades": c.get("upgrades", [])}).map(func(e): return String(e["key"]))
	var holder := BasicUnitPicker.GlowHolder.new()
	holder.custom_minimum_size = ROLL_CARD * (0.85 if compact else 1.0)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(holder)
	var card := CardWidget.new().setup(DeckView.card_view(c, have) if not c.is_empty() else {}, "big")
	card.name = "UpgradeCard"
	if not c.is_empty():
		GameUi.resize_card(card, holder.custom_minimum_size)
	card.auto_hover = false
	card.right_pressed.connect(gs.inspect.inspect_widget)
	holder.add_child(card)
	var choices := HBoxContainer.new()
	choices.name = "UpgradeChoices"
	choices.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	choices.add_theme_constant_override("separation", 40)   # the hover plates reach ~15 px past each column
	h.add_child(choices)
	var sig := RewardRules.upgrade_sig(r)
	var offer: Array = r.get("upgrade_offer", [])
	# A long name (Dead Mans Switch, Dimension Traveller) takes two lines; then every title keeps two, so the rules
	# and effects of the three choices stay level.
	var title_lines := 1
	for u in offer:
		var nm := String((u as Dictionary).get("name", CardStamps.name_of(String((u as Dictionary).get("key", "")))))
		title_lines = maxi(title_lines, StampChoice.title_fit(nm, STAMP_CHOICE_W)[1])
	for i in offer.size():
		var u: Dictionary = offer[i]
		var key := String(u.get("key", ""))
		var ch := StampChoice.new(key, String(u.get("name", CardStamps.name_of(key))), String(u.get("text", CardStamps.text_of(key))),
			STAMP_PX_COMPACT if compact else STAMP_PX, STAMP_CHOICE_W, title_lines)
		var pick: int = i
		ch.hovered.connect(func(on: bool):
			if c.is_empty():
				return
			var ups := have.duplicate()
			if on and not (key in ups):
				ups.append(key)
			card.setup(DeckView.card_view(c, ups), "big")
			GameUi.resize_card(card, holder.custom_minimum_size))
		ch.pressed.connect(func(): pick_upgrade(pick, sig))
		choices.add_child(ch)
	var center := MarginContainer.new()
	center.add_theme_constant_override("margin_top", 34)
	center.add_theme_constant_override("margin_bottom", 16)
	var cc := CenterContainer.new()
	cc.add_child(h)
	center.add_child(cc)
	return center


## Takes upgrade `idx` of roll `sig` (one pick per roll; after 2 s without an answer it can be tried again).
func pick_upgrade(idx: int, sig: int) -> bool:
	var now := Time.get_ticks_msec()
	if sig == _upick_sig and now - _upick_at < 2000:
		return false
	var r: Dictionary = gs.view.get("rewards", {})
	if RewardRules.pending_kind(r) != "upgrade" or RewardRules.upgrade_sig(r) != sig or idx < 0 or idx >= (r.get("upgrade_offer", []) as Array).size():
		return false
	_upick_sig = sig
	_upick_at = now
	_take({"t": "reward_upgrade_pick", "index": idx})
	return true


## One upgrade of the roll: its wax seal (large, a warm halo on hover), its name in Cinzel and its one-line
## effect; the whole column is the button.
class StampChoice extends VBoxContainer:
	signal pressed
	signal hovered(on: bool)
	var key := ""
	var icon: CardStamps.Icon
	var _hot := false
	var _glow_tw: Tween

	## The title's font size and line count in a column `w` wide: 17 px on one line, else down to 15 px, else two lines.
	static func title_fit(title: String, w: float) -> Array:
		var f := Gilt.heading_font(2.5, 600)
		for fs in [17, 16, 15]:
			if f.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
				return [fs, 1]
		return [15, 2]

	func _init(k: String, title: String, text: String, px: float, w: float, lines: int = 1) -> void:
		key = k
		name = "Stamp_" + k
		custom_minimum_size.x = w
		add_theme_constant_override("separation", 8)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		icon = CardStamps.Icon.new(k, px)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(icon)
		var fit := title_fit(title, w)
		var t := Gilt.heading(title.to_upper(), int(fit[0]) if lines == 1 else 15, Gilt.GOLD_L, 2.5)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if lines > 1:
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size = Vector2(w, Gilt.heading_font(2.5, 600).get_height(15) * float(lines))
			t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(t)
		var rule := GiltRule.new(true, true, 7.0)
		rule.custom_minimum_size = Vector2(110, 8)
		rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(rule)
		var d := Gilt.body(text, 15, Gilt.MUTED, true)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.custom_minimum_size.x = w
		add_child(d)
		mouse_entered.connect(func():
			Sfx.hover_item()
			_set_hot(true))
		mouse_exited.connect(func(): _set_hot(false))
		focus_entered.connect(func(): _set_hot(true))
		focus_exited.connect(func(): _set_hot(false))

	func _set_hot(on: bool) -> void:
		_hot = on
		queue_redraw()
		hovered.emit(on)
		if UIStyle.reduce_motion or not is_inside_tree():
			icon.glow = 1.0 if on else 0.0
			return
		_glow_tw = UIStyle.retween(self, _glow_tw)
		_glow_tw.tween_property(icon, "glow", 1.0 if on else 0.0, UIStyle.dur(0.14))

	func _gui_input(event: InputEvent) -> void:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if click or (has_focus() and event.is_action_pressed("ui_accept")):
			pressed.emit()
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2(-16, -18), size + Vector2(32, 36))
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.55 if _hot else 0.3), Color(0.788, 0.631, 0.369, 0.55 if _hot else 0.2), 4.0)


# ------------------------------------------------------------------ basic units

## Change basic units: the Type x Race tiles and the now / after cards; Change turns EVERY basic unit into
## the choice. A change that would alter nothing cannot be confirmed (the authority refuses it too).
func _basic_pane(r: Dictionary, deck: Array) -> Control:
	var basics: Array = deck.filter(func(c): return String(c["category"]) == "basic_unit")
	var col := VBoxContainer.new()
	col.name = "ChangeBasics"
	if basics.is_empty():
		return col
	var ids: Array = deck.map(func(c): return int(c["id"]))
	var cur_id := Series.deck_basic(ids)
	var cur: Dictionary = basics[0]
	for b in basics:
		if int(b["id"]) == cur_id:
			cur = b
	var distinct := {}
	for b in basics:
		distinct[int(b["id"])] = true
	if _basic_type == "" or _basic_race == "":
		_basic_type = String(cur["type"])
		_basic_race = String(cur["race"])
	var picker := BasicUnitPicker.new(r.get("basic_types", []), r.get("basic_races", []), r.get("basic_options", []), String(cur["type"]), String(cur["race"]))
	picker.choose(_basic_type, _basic_race)
	picker.copies = basics.size()
	col.add_child(picker)
	_confirm = _confirm_button("Change", "basic", r)
	var sync := func():
		var c: Dictionary = picker.chosen()
		_confirm.disabled = c.is_empty() or (distinct.size() == 1 and int(distinct.keys()[0]) == int(c["id"]))
	sync.call()
	picker.changed.connect(func(t, rc):
		_basic_type = t
		_basic_race = rc
		sync.call())
	_confirm.pressed.connect(func(): _take({"t": "reward_basic", "to_type": _basic_type, "to_race": _basic_race}))
	return col


## "Add a basic unit" (owner feedback 2026-10-18): the deck's basic unit as a card and its copies as
## little cards (the new one lit), and Add. It copies the most common basic unit, so it always matches
## the deck's Type and Race.
func _extra_basic_pane(deck: Array) -> Control:
	var center := CenterContainer.new()
	center.name = "AddBasic"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	center.add_child(h)
	var ids: Array = deck.map(func(entry): return int(entry["id"]))
	var bid := Series.deck_basic(ids)
	if bid == -1:
		return center
	var c: Dictionary = {}
	for o in deck:
		if int(o["id"]) == bid:
			c = o
			break
	var holder := BasicUnitPicker.GlowHolder.new()
	holder.custom_minimum_size = ROLL_CARD
	h.add_child(holder)
	var card := CardWidget.new().setup(DeckView.card_view(c), "big")
	card.flip_on_hover = true
	card.auto_hover = false
	GameUi.resize_card(card, ROLL_CARD)
	card.right_pressed.connect(gs.inspect.inspect_widget)
	holder.add_child(card)
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 14)
	h.add_child(v)
	var copies := CopyPips.new(ids.count(bid), Gilt.GOLD)
	copies.name = "CopyPips"
	copies.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(copies)
	_confirm = _confirm_button("Add %s" % _short(String(c.get("name", ""))), "extra_basic", gs.view.get("rewards", {}))
	_confirm.pressed.connect(func(): _take({"t": "reward_extra_basic"}))
	return center


## The copies of a card in the deck as little upright cards (gold-edged backs), and the one the reward
## adds lit pale gold with a plus (show, don't tell: "3 -> 4").
class CopyPips extends Control:
	const W := 26.0
	const H := 37.0
	const GAP := 8.0
	var have := 0
	var col := Gilt.GOLD

	func _init(n: int, c: Color) -> void:
		have = n
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2((W + GAP) * float(n + 1) - GAP + 4.0, H + 8.0)

	func _draw() -> void:
		var t := CardBack.texture()
		for i in have + 1:
			var r := Rect2(Vector2(2.0 + (W + GAP) * float(i), 4.0), Vector2(W, H))
			var rad := GiltCardFace.radius_for(W)
			if i < have:
				GiltDraw.box(self, Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.45), Color.TRANSPARENT, rad)
				if t != null:
					GiltCardFace.draw_back_in(self, r, rad, 0.65)
				else:
					GiltDraw.box(self, r, Color("0f0c0b"), Color(Gilt.GOLD, 0.65), rad)
			else:
				# The copy the reward adds: lit with the card's thin bright halo (owner, 6 Dec 2026).
				CardOverlays.halo(self, r, rad, CardOverlays.SELECT_HALO, 0.85)
				GiltDraw.box(self, r, Color(Gilt.GOLD, 0.14), Gilt.GOLD_L, rad)
				var c := r.get_center()
				draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), Gilt.GOLD_L, 1.6, true)
				draw_line(c + Vector2(0, -6), c + Vector2(0, 6), Gilt.GOLD_L, 1.6, true)


# ------------------------------------------------------------------ Heal (campaign rests)

## Heal (campaign rests; owner, 8 Dec 2026): the HP now and after, as a heart with the figures (show, don't
## tell), and the Heal action.
func _heal_pane(r: Dictionary) -> Control:
	var center := CenterContainer.new()
	center.name = "Heal"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	center.add_child(h)
	var hp := int(r.get("hp", 0))
	var top := int(r.get("max_hp", 60))
	var after := mini(top, hp + int(r.get("heal", int(top / 2.0))))
	h.add_child(_hp_figure(hp, top, Gilt.IVORY, "Now"))
	var arrow := Gilt.icon_rect("arrow-right", 30.0, Gilt.GOLD)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	h.add_child(_hp_figure(after, top, Color("f07a8a"), "After"))
	_confirm = _confirm_button("Heal %d HP" % (after - hp), "heal", r)
	_confirm.disabled = after <= hp
	_confirm.pressed.connect(func(): _take({"t": "reward_heal"}))
	return center


static func _hp_figure(hp: int, top: int, col: Color, nm: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Hp" + nm
	v.add_theme_constant_override("separation", 10)
	var heart := Gilt.icon_rect("heart", 56.0, col)
	heart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(heart)
	var l := Gilt.heading("%d / %d" % [hp, top], 30, col, 2.0, true)
	l.name = "Figure"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


## The campaign's right panel (a run has no series score): the run's HP as an icon with its figures, and the rewards
## chosen in this room as cards. The floor is the top bar's floor track (owner, 10 Dec 2026, batch b #24), not repeated
## here.
func _campaign_side(r: Dictionary) -> Control:
	var panel := GiltPanel.new(Vector4(28, 28, 28, 28), true)
	panel.name = "RunPanel"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	var stats := HBoxContainer.new()
	stats.name = "RunStats"
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 26)
	stats.add_child(RunStat.make("heart", "%d / %d" % [int(r.get("hp", 0)), int(r.get("max_hp", 60))]))
	v.add_child(stats)
	var taken: Array = r.get("taken", [])
	var cards := taken.filter(func(t): return not String(t).begins_with("Healed"))
	if not cards.is_empty():
		var sec := GiltSection.new("Chosen", 13)
		sec.name = "SectionChosen"
		v.add_child(sec)
		var sc := SmoothScroll.new()
		sc.name = "ChosenScroll"
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(sc)
		var flow := chosen_cards(cards)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(flow)
	SpreadGaps.install(v, v.find_child("ChosenScroll", false, false) as ScrollContainer, CAMPAIGN_GAPS)
	return panel


# ------------------------------------------------------------------ done (waiting)

## Rewards chosen: waiting for the opponent (the rune turns, the line's dots fill in).
func _done_pane(r: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.name = "RewardsWait"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	var rune := WaitPlate.Rune.new()
	rune.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rune)
	# Owner feedback 2026-10-18: no waiting plate, just the line with its dots filling in.
	# O27 (owner, 7 Dec 2026): no tags under the line; the series panel's Chosen list shows the rewards.
	var wait := WaitingDots.new("Starting soon" if r["opponent_done"] else "Waiting for your opponent", 20)
	wait.name = "WaitingLine"
	v.add_child(wait)
	return v


## Rewards chosen in a campaign room with nothing left to take: the online series' finished screen (the turning
## rune) without its waiting line; the chosen cards are in the right panel and Continue is in the footer.
func _spent_pane() -> Control:
	var v := VBoxContainer.new()
	v.name = "RewardsSpent"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	var rune := WaitPlate.Rune.new()
	rune.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rune)
	return v
