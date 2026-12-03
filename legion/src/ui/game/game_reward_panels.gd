class_name GameRewardPanels
extends RefCounted
## Rewards stage of the series modal. Rewards v2 (owner, 24 Nov 2026; design/quick-specs/
## rewards-v2-upgrades.md): a large modal with the rewards as a vertical, colour-coded list on the
## left (icon, name, cost as amber gems) and ONE content pane on the right that every reward's panel
## fits into: Draft a card (type tiles, then the three offered cards), Add a card (the searchable,
## filterable card list: the one place that scrolls), Duplicate / Upgrade / Remove a card (the deck
## as cards with a large preview), the upgrade roll (three stamps), Change basic units (the Type x
## Race picker) and Add a basic unit. The footer holds the points left (gems), the rewards chosen so
## far (coloured chips), View deck and Finish / Skip.
##
## State machine: `mode` is the open reward. With an offer pending (Draft a card's cards, the upgrade
## roll) the pane shows it and the list is locked. Otherwise the open reward stays open after it is
## taken (to take it again), and when it cannot be taken (too few points, nothing to apply it to) the
## first reward that can is opened, so the pane is never empty. Local choices that are not sent yet
## (the deck copy picked, the card picked in the list, the basic unit's Type and Race) live here.

## The rewards footer's buttons (View deck, Finish / Skip): one size, side by side.
const FOOTER_BUTTON_W := 170.0
const FOOTER_BUTTON_H := 44.0
## Largest offered card and preview card (they shrink to the pane: FitCard).
const OFFER_CARD := Vector2(224, 336)
const PREVIEW_CARD := Vector2(224, 336)
## Width of the rewards list, and its rows' height, roomy and compact (windows under COMPACT_H).
const LIST_W := 300.0
const LIST_W_COMPACT := 270.0
const ROW_H := 50.0
const ROW_H_COMPACT := 40.0
const ROW_GAP := 6
const COMPACT_H := 820.0
## Deck cards in the Duplicate / Upgrade / Remove grids, roomy and compact.
const DECK_CARD := Vector2(120, 180)
const DECK_CARD_COMPACT := Vector2(90, 135)
## Upgrade roll: stamp size, roomy and compact, and the width of one choice.
const STAMP_PX := 104.0
const STAMP_PX_COMPACT := 76.0
const STAMP_CHOICE_W := 190.0
## Draft a card's card-type rows: the gap between them, their least height and icon size (roomy, compact).
const TYPE_GAP := 10
const TYPE_ROW_MIN := 52.0
const TYPE_ICON := 56.0
const TYPE_ICON_COMPACT := 42.0
## Seconds the other offered cards take to fold away once one is chosen.
const COLLAPSE_TIME := 0.24
## SECTION caption size.
const CAPTION_PX := 13
## Most chips of chosen rewards shown in the footer before a "+N" chip.
const LEDGER_CHIPS := 4
## The rewards in list order: [key, name, icon]. Owner 3 Dec 2026 (design/owner-feedback-2026-12-03.md
## FB-12): Draft, Remove, Duplicate, Upgrade, Add; then the basic-unit rewards (BASIC_REWARDS) after a gap.
const REWARDS := [
	["draft", "Draft a card", "draft"],
	["remove", "Remove a card", "remove"],
	["duplicate", "Duplicate a card", "duplicate"],
	["upgrade", "Upgrade a card", "upgrade"],
	["add", "Add a card", "add"],
	["basic", "Change basic units", "swap"],
	["extra_basic", "Add a basic unit", "extra_basic"],
]
## The basic-unit rewards: the list puts a gap (BASIC_GAP, BASIC_GAP_COMPACT) before the first of them.
const BASIC_REWARDS := ["basic", "extra_basic"]
const BASIC_GAP := 26.0
const BASIC_GAP_COMPACT := 18.0
## Costs used when the view carries none (an older host): the spec's defaults (FB-8: add 4, upgrade 2).
const DEFAULT_COSTS := {"draft": 1, "add": 4, "duplicate": 2, "upgrade": 2, "remove": 1, "basic": 1, "extra_basic": 1}
## Row colours (owner, 24 Nov: Draft green, Add yellowish, Duplicate blue, Upgrade dark grey with light
## text, Remove red, Change basics and Add basic two shades of grey; every row's text light, owner 24 Nov):
## [fill top, fill bottom, rim, text].
const PALETTE := {
	"draft": [Color("2e6b40"), Color("1f4a2c"), Color("6fd38a"), Color("eef7ee")],
	"add": [Color("a07a1e"), Color("715412"), Color("f0cf7a"), Color("fff8e8")],
	"duplicate": [Color("2d62ad"), Color("1f467f"), Color("7db4ff"), Color("eef4ff")],
	"upgrade": [Color("2c2c30"), Color("1c1c1f"), Color("9a9aa3"), Color("f2f2f4")],
	"remove": [Color("8a2e2a"), Color("5f1d1b"), Color("e8605a"), Color("fff0ee")],
	"basic": [Color("5f5f64"), Color("444448"), Color("b4b4ba"), Color("f4f4f6")],
	"extra_basic": [Color("7f7c76"), Color("62605b"), Color("dcd8d0"), Color("fbfaf8")],
}

## The host screen this component works on.
var gs: GameScreen

## The open reward ("" until the first render opens one).
var mode: String = ""
## F10: signature of the offer whose card was clicked (a second click on the same offer is
## ignored until the authority answers), and when, so a rejected take can be retried.
var _took_sig: int = 0
var _took_at: int = 0
## The deck copy picked in the Duplicate / Upgrade / Remove grid (its group key, "" = none) and the
## one under the pointer (previewed while nothing is picked).
var _sel: String = ""
var _hover_sel: String = ""
## The card picked in Add a card's list (-1: none).
var _choose_sel: int = -1
## Basic-unit change being composed (the chosen Type and Race for every basic unit).
var _basic_race: String = ""
var _basic_type: String = ""
## Chips of the chosen rewards already shown (a longer list animates its new chips in).
var _ledger_seen: int = 0
## L2: true while a taken card's fold plays, before its `reward_add` is sent.
var _taking: bool = false
## Kept for the L2 hold (GameSeriesOverlay.render): nothing folds the list away any more.
var _collapsing: bool = false
## L2: seconds after a take is sent before a refused take's offer is shown again.
const RECOVER_AFTER := 2.1
## True from opening a reward until its pane is first shown (it then fades in).
var _fresh_panel: bool = false
## The game whose rewards opening has played its reveal (#63): it plays once per rewards stage.
var _revealed_game: int = -99
## Signature of the upgrade roll whose stamp was clicked (and when): one pick per roll.
var _upick_sig: int = 0
var _upick_at: int = 0
## Delay before the reward rows rise, after the modal's panel_in has begun (s, before dur()).
const REVEAL_TILES_AT := 0.22
## The picks gems start popping this long after the modal opens (s).
const REVEAL_GEMS_AT := 0.08
## The points gems of the footer (a hovered reward previews what it would spend).
var _pips: PickPips
## Add a card's card list: built once per pool and kept between renders (parked on the screen,
## hidden, while another pane shows), so a re-render never rebuilds a few hundred cards.
var _browser: CardBrowser
var _browser_sig: int = 0
## The pane's live parts the local choices update in place (no rebuild: scroll stays put).
var _preview: FitCard
var _confirm: Button
var _grid_cells: Dictionary = {}


func _init(screen: GameScreen) -> void:
	gs = screen


# ------------------------------------------------------------------ pure logic (testable)

## Cost of reward `key` in rewards view `r` (its `costs`, else DEFAULT_COSTS).
static func cost_of(key: String, r: Dictionary) -> int:
	var costs: Dictionary = r.get("costs", {})
	return int(costs.get(key, DEFAULT_COSTS.get(key, 1)))


## True when the view comes from an authority that knows rewards v2 (it sends `costs`).
static func v2(r: Dictionary) -> bool:
	return r.has("costs")


## The kind of offer waiting to be picked: "draft" (three cards), "upgrade" (three upgrades) or "".
static func pending_kind(r: Dictionary) -> String:
	var k := String(r.get("pending_kind", ""))
	if k != "":
		return k
	return "draft" if bool(r.get("pending", false)) else ""


## True when reward `key` has something to apply to in deck `deck` (card summaries) for view `r`.
static func applicable(key: String, r: Dictionary, deck: Array) -> bool:
	match key:
		"draft": return not (r.get("types", []) as Array).is_empty()
		"add": return v2(r) and not (r.get("choose_ids", []) as Array).is_empty()
		"duplicate": return v2(r) and not deck.is_empty()
		"upgrade":
			if not v2(r):
				return false
			for c in deck:
				if CardStamps.can_upgrade(String(c.get("category", "")), c.get("upgrades", [])):
					return true
			return false
		"remove": return deck.size() > 1
		"basic", "extra_basic": return deck.any(func(c): return String(c.get("category", "")) == "basic_unit")
	return false


## True when reward `key` can be taken now: affordable, applicable and no offer pending.
static func available(key: String, r: Dictionary, deck: Array) -> bool:
	return pending_kind(r) == "" and cost_of(key, r) <= int(r.get("left", 0)) and applicable(key, r, deck)


## The reward the pane shows: the pending offer's, else `want` when it can be taken, else the first
## reward that can ("" when none can).
static func effective_mode(want: String, r: Dictionary, deck: Array) -> String:
	var pk := pending_kind(r)
	if pk != "":
		return pk
	if want != "" and available(want, r, deck):
		return want
	for rw in REWARDS:
		if available(String(rw[0]), r, deck):
			return String(rw[0])
	return want


## The deck's copies grouped for a picker: one entry per card (`by_upgrades` false: plain copies,
## as Duplicate makes) or per card and set of upgrades, in catalogue order, plainer copies first:
## [{"key", "deck_index" (its first copy), "id", "upgrades" (keys in data order), "count", "card"}].
## A deck entry without `deck_index` (an older host) takes its position in the list.
static func deck_groups(deck: Array, by_upgrades: bool) -> Array:
	var out: Array = []
	var at := {}
	for i in deck.size():
		var c: Dictionary = deck[i]
		var ups: Array = []
		if by_upgrades:
			ups = CardStamps.entries({"upgrades": c.get("upgrades", [])}).map(func(e): return String(e["key"]))
		var k := "%d|%s" % [int(c["id"]), ",".join(ups)]
		if at.has(k):
			out[at[k]]["count"] += 1
			continue
		at[k] = out.size()
		out.append({"key": k, "deck_index": int(c.get("deck_index", i)), "id": int(c["id"]), "upgrades": ups, "count": 1, "card": c})
	var rank := {}
	var ids := CardDB.sort_ids(out.map(func(g): return int(g["id"])))
	for i in ids.size():
		if not rank.has(int(ids[i])):
			rank[int(ids[i])] = i
	out.sort_custom(func(a, b):
		if a["id"] != b["id"]:
			return rank[a["id"]] < rank[b["id"]]
		return (a["upgrades"] as Array).size() < (b["upgrades"] as Array).size())
	return out


## N batch (owner, 16 Nov): the deck's cards once each, in catalogue order (kind, then the card list's
## order within it), as in the deck builder.
static func remove_order(deck: Array) -> Array:
	var first := {}
	for c in deck:
		if not first.has(int(c["id"])):
			first[int(c["id"])] = c
	return CardDB.sort_ids(first.keys()).map(func(id): return first[id])


## The card view of a series card summary `c` with upgrade keys `ups` drawn as stamps.
static func card_view(c: Dictionary, ups: Array = []) -> Dictionary:
	var v := MatchView.summary_view(c)
	if not ups.is_empty():
		v["upgrades"] = ups.duplicate()
	return v


## What one entry of the view's `taken` list is: {kind, verb, detail, icon, color}. The list holds
## the series' own sentences ("Drafted X", "Added X", "Added another X", "Duplicated X", "Upgraded X",
## "Removed X", "Changed N basic units to X").
static func reward_kind(text: String) -> Dictionary:
	var kinds := [["Added another ", "extra_basic"], ["Drafted ", "draft"], ["Added ", "add"], ["Duplicated ", "duplicate"],
		["Upgraded ", "upgrade"], ["Removed ", "remove"], ["Changed ", "basic"]]
	for k in kinds:
		var pre := String(k[0])
		if text.begins_with(pre):
			var key := String(k[1])
			return {"kind": key, "verb": pre.strip_edges(), "detail": text.substr(pre.length()), "icon": icon_of(key), "color": (PALETTE[key][2] as Color)}
	return {"kind": "other", "verb": "", "detail": text, "icon": "add", "color": UIStyle.MUTED}


## The icon kind (ChoiceTile.Icon) of reward `key`.
static func icon_of(key: String) -> String:
	for rw in REWARDS:
		if rw[0] == key:
			return String(rw[2])
	return "add"


## The list name of reward `key`.
static func title_of(key: String) -> String:
	for rw in REWARDS:
		if rw[0] == key:
			return String(rw[1])
	return key


## The size every control of `sizes` takes so they all match: the widest and the tallest minimum.
static func equal_size(sizes: Array) -> Vector2:
	var out := Vector2.ZERO
	for sz in sizes:
		out = Vector2(maxf(out.x, (sz as Vector2).x), maxf(out.y, (sz as Vector2).y))
	return out


## Signature of an offer: which cards, and how many picks are left (a new offer differs).
static func offer_sig(r: Dictionary) -> int:
	return hash([r.get("offer", []), r.get("left", 0), r.get("taken", []).size()])


## Signature of an upgrade roll: the copy, the upgrades offered and the rewards taken so far.
static func upgrade_sig(r: Dictionary) -> int:
	return hash([r.get("upgrade_index", -1), r.get("upgrade_offer", []), r.get("taken", []).size()])


func _compact() -> bool:
	return gs != null and gs.size.y < COMPACT_H


func _deck() -> Array:
	return gs.view.get("deck", []) if gs != null else []


# ------------------------------------------------------------------ render

## Fills the modal with the rewards stage. Returns true when the modal keeps its full height (the
## list and pane fill it), false for the narrow waiting screen.
func render() -> bool:
	var box := gs.overlays.overlay_box
	var r: Dictionary = gs.view["rewards"]
	if r["taken"].is_empty():
		_ledger_seen = 0
	_preview = null
	_confirm = null
	_grid_cells = {}
	if r["done"]:
		# Owner feedback 2026-10-18: no waiting plate, just the line with its dots filling in.
		var wait := WaitingDots.new("Starting soon" if r["opponent_done"] else "Waiting for your opponent", 20)
		wait.custom_minimum_size = Vector2(0, 56)
		wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(wait)
		if not r["taken"].is_empty():
			var chips := _ledger(r["taken"], 99)
			chips.alignment = FlowContainer.ALIGNMENT_CENTER
			box.add_child(chips)
		box.add_child(_footer(false, r))
		return false
	var deck := _deck()
	var game_no := int(gs.view.get("game_no", -1))
	var intro: bool = game_no != _revealed_game and r["taken"].is_empty() and pending_kind(r) == ""
	_revealed_game = game_no
	var was := mode
	mode = effective_mode(mode, r, deck)
	if mode != was:
		_reset_choices()
	var compact := _compact()
	var body := HBoxContainer.new()
	body.name = "RewardsBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	box.add_child(body)
	var list := VBoxContainer.new()
	list.name = "RewardList"
	list.custom_minimum_size.x = LIST_W_COMPACT if compact else LIST_W
	list.add_theme_constant_override("separation", ROW_GAP)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(list)
	var rows: Array = []
	var pk := pending_kind(r)
	for rw in REWARDS:
		var key := String(rw[0])
		if key == BASIC_REWARDS[0]:
			var gap := Control.new()
			gap.name = "BasicGap"
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gap.custom_minimum_size.y = BASIC_GAP_COMPACT if compact else BASIC_GAP
			list.add_child(gap)
		var row := RewardRow.new(key, String(rw[1]), String(rw[2]), cost_of(key, r), PALETTE[key], ROW_H_COMPACT if compact else ROW_H, 15 if compact else 16)
		row.selected = key == mode
		row.disabled = not row.selected and not available(key, r, deck)
		if pk != "" and not row.selected:
			row.disabled = true
		row.pressed.connect(func(): choose_mode(key))
		row.hovered.connect(func(on: bool): _preview_spend(cost_of(key, r) if on and not row.disabled and pk == "" else 0))
		list.add_child(row)
		rows.append(row)
	var pane := _pane(mode)
	body.add_child(pane)
	var content: Control = null
	match mode:
		"draft": content = _draft_offer(r) if pk == "draft" else _draft_types(r)
		"add": content = _add_pane(r)
		"duplicate": content = _deck_pane("duplicate", deck, r)
		"upgrade": content = _upgrade_roll(r, deck) if pk == "upgrade" else _deck_pane("upgrade", deck, r)
		"remove": content = _deck_pane("remove", deck, r)
		"basic": content = _basic_pane(r, deck)
		"extra_basic": content = _extra_basic_pane(deck)
	if content != null:
		pane.add_child(content)
		if _fresh_panel and not UIStyle.reduce_motion and gs.is_inside_tree():
			content.modulate.a = 0.0
			content.create_tween().tween_property(content, "modulate:a", 1.0, UIStyle.dur(0.18))
	_fresh_panel = false
	var foot := _footer(true, r)
	box.add_child(foot)
	if intro:
		reveal(foot, rows)
	return true


func _reset_choices() -> void:
	_sel = ""
	_hover_sel = ""
	_choose_sel = -1
	_basic_type = ""
	_basic_race = ""


## The content pane: dark, framed in the open reward's colour (the lit row's notch points at it).
func _pane(key: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "RewardPane"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pal: Array = PALETTE.get(key, PALETTE["upgrade"])
	var rim: Color = pal[2]
	var sb := UIStyle.flat(Color(0.055, 0.047, 0.04, 0.97), Color(rim, 0.75), 2, 10)
	var pad := 10 if _compact() else 14
	sb.content_margin_left = pad + 4
	sb.content_margin_right = pad + 4
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(rim, 0.14)
	sb.shadow_size = 10
	p.add_theme_stylebox_override("panel", UiSurface.box(sb, UiSurface.LEATHER, UIStyle.PANEL_GRAIN * 0.5))
	return p


## The rewards opening (design review #63): one rising `reward_reveal` chime, the points gems pop in
## one by one, then the reward rows rise in a `stagger` (fade, scale 0.94 -> 1). Under reduce motion
## the rows fade in together and the gems are simply there. Returns the row tween (null when nothing
## animates).
func reveal(picks: Control, tiles: Array) -> Tween:
	Sfx.play("reward_reveal")
	var pips := picks.find_children("*", "PickPips", true, false)
	if not pips.is_empty():
		(pips[0] as PickPips).pop_in(REVEAL_GEMS_AT)
	if tiles.is_empty() or not (tiles[0] as Control).is_inside_tree():
		return null
	var tw := (tiles[0] as Control).create_tween()
	tw.set_parallel(true)
	for i in tiles.size():
		var t: Control = tiles[i]
		t.modulate.a = 0.0
		var rest := Color(1, 1, 1, 0.38) if (t is RewardRow and (t as RewardRow).disabled) else Color.WHITE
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


## Opens reward `key` (its pane fades in). `_row` is kept for callers of the old folding tiles.
func choose_mode(key: String, _row: Control = null) -> void:
	if key == mode:
		return
	mode = key
	_reset_choices()
	_fresh_panel = true
	if gs != null and is_instance_valid(gs) and gs.is_inside_tree():
		gs.overlays.refresh()


## L2: true while a taken card is folding the others away. The series modal holds its rebuilds
## meanwhile (GameSeriesOverlay.render) and catches up when the fold ends.
func folding() -> bool:
	return _collapsing or _taking


func _preview_spend(n: int) -> void:
	if _pips != null and is_instance_valid(_pips):
		_pips.spend = n


## Sends a reward command (the gem-set sound) and clears the local choices.
func _take(cmd: Dictionary) -> void:
	Sfx.play("reward_pick")   # #62: a gem set in its socket
	_reset_choices()
	_preview_spend(0)
	gs.send(cmd)


# ------------------------------------------------------------------ footer

## Bottom bar: the points left (PICKS and the gems), the rewards chosen so far, View deck, then
## Finish / Skip (when `with_finish`).
func _footer(with_finish: bool, r: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.name = "RewardsFooter"
	v.add_theme_constant_override("separation", 6)
	v.add_child(Ornate.Rule.new(Color(UIStyle.GOLD, 0.45), true, 12.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	if with_finish:
		h.add_child(_picks_plate(int(r["left"]), maxi(points_per_game(r), int(r["left"]))))
		var chips := _ledger(r["taken"], LEDGER_CHIPS)
		chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(chips)
	else:
		h.alignment = BoxContainer.ALIGNMENT_CENTER
	# Design review #61: the rewards are the screen's primary interaction, so the footer has no gold
	# button. Owner (10 Nov): View deck is a proper (secondary) button like Finish / Skip.
	if gs.view.has("deck"):
		var see := view_deck_button()
		see.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(see)
	if with_finish:
		var fin := UIStyle.secondary_button("Finish" if not r["taken"].is_empty() else "Skip", 16)
		fin.name = "FinishRewards"
		fin.custom_minimum_size = Vector2(FOOTER_BUTTON_W, FOOTER_BUTTON_H)
		fin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fin.disabled = pending_kind(r) != ""
		fin.pressed.connect(func(): gs.send({"t": "reward_finish"}))
		h.add_child(fin)
	return v


## The points each player gets per game (the view's `total` when sent, else data/mode_config.json
## `rewards_per_game`): the gems drawn, spent ones as empty sockets.
static func points_per_game(r: Dictionary) -> int:
	if r.has("total"):
		return int(r["total"])
	if _per_game < 0:
		var cfg = Series.load_mode_config()
		_per_game = int(cfg.get("rewards_per_game", 4)) if cfg is Dictionary else 4
	return _per_game


static var _per_game := -1


## The "Picks" caption beside a plate holding only the points-left gems (P batch, owner 18 Nov:
## a heading, not a caption inside the plate; the gems are the count).
func _picks_plate(left: int, total: int) -> Control:
	var v := HBoxContainer.new()
	v.name = "Picks"
	v.add_theme_constant_override("separation", UIStyle.sp("sm"))
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := section_caption("Picks")
	head.name = "PicksTitle"
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(head)
	var op := OrnatePanel.new(6, UIStyle.CONTENT_FLOOR)
	op.arm = 8.0
	op.frame_inset = 0.0
	op.accent = UIStyle.BRONZE.lightened(0.2)
	op.box().shadow_size = 6
	op.box().content_margin_left = 12
	op.box().content_margin_right = 12
	op.box().content_margin_top = 2
	op.box().content_margin_bottom = 2
	op.tooltip_text = "%d pick%s remaining" % [left, "" if left == 1 else "s"]
	v.add_child(op)
	var pips := PickPips.new()
	pips.left = left
	pips.total = total
	pips.custom_minimum_size = Vector2(PickPips.width_for(total), 36)
	op.add_child(pips)
	_pips = pips
	return v


## The rewards chosen so far as chips in their reward's colour (icon and card; the full sentence is
## the tooltip). Past `most` chips the rest fold into a "+N" chip.
func _ledger(taken: Array, most: int) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = "RewardsChosen"
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	if _ledger_seen > taken.size():
		_ledger_seen = 0
	var shown := taken if taken.size() <= most else taken.slice(0, most - 1)
	for i in shown.size():
		var chip := ledger_chip(String(shown[i]))
		flow.add_child(chip)
		if i >= _ledger_seen:
			_slide_in(chip)
	if shown.size() < taken.size():
		var rest := taken.slice(shown.size())
		var more := GameUi.pill("+%d" % rest.size(), UIStyle.MUTED, 14)
		more.tooltip_text = "\n".join(rest)
		flow.add_child(more)
	_ledger_seen = taken.size()
	return flow


## One chosen reward as a chip: its icon and the card it was about, in the reward's colours.
static func ledger_chip(text: String) -> Control:
	var k := reward_kind(text)
	var key := String(k["kind"])
	var pal: Array = PALETTE.get(key, [Color("3a342c"), Color("2a2620"), UIStyle.MUTED, UIStyle.TEXT])
	var p := PanelContainer.new()
	p.name = "LedgerChip"
	var sb := UIStyle.flat((pal[1] as Color), (pal[2] as Color), 1, 14)
	sb.content_margin_left = 6
	sb.content_margin_right = 12
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.tooltip_text = text
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var detail := String(k["detail"])
	var stamp := ""
	if key == "upgrade" and detail.contains(": "):
		# "Upgraded <card>: <upgrade>": the upgrade's stamp, then the card.
		var un := detail.get_slice(": ", detail.get_slice_count(": ") - 1)
		detail = detail.trim_suffix(": " + un)
		for d in CardStamps.defs():
			if String(d.get("name", "")) == un:
				stamp = String(d["key"])
	var ic: Control = CardStamps.Icon.new(stamp, 26.0) if stamp != "" else ChoiceTile.Icon.new(String(k["icon"]), (pal[2] as Color), 24.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := UIStyle.label(detail, 14, (pal[3] as Color))
	l.add_theme_font_override("font", UIStyle.font_bold())
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.custom_minimum_size.x = minf(170.0, UIStyle.font_bold().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 2.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	return p


## A new chip eases in (fade); instant under reduced motion.
func _slide_in(c: Control) -> void:
	if UIStyle.reduce_motion or gs == null or not gs.is_inside_tree():
		return
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.35)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The "View deck" button (secondary, its tome glyph inside on the left) that opens the deck popup.
## The rewards footer has it, and (N batch, owner 16 Nov) the waiting screens of the series modal.
func view_deck_button() -> Button:
	var see := UIStyle.secondary_button("View deck", 16)
	see.name = "ViewDeckButton"
	see.custom_minimum_size = Vector2(FOOTER_BUTTON_W, FOOTER_BUTTON_H)
	see.add_theme_constant_override("h_separation", 0)
	var g := DeckSelectView.TabGlyph.new("tome", UIStyle.GOLD)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	g.offset_left = 12
	g.offset_right = 34
	g.offset_top = -11
	g.offset_bottom = 11
	see.add_child(g)
	see.pressed.connect(gs.overlays._show_deck)
	return see


## A small caps plate caption ("PICKS") as a SECTION header (D3: flat gold, a hard dark shadow, no
## underline: the plates carry their own rules).
static func section_caption(text: String) -> Label:
	var cap := UIStyle.label(text.to_upper(), CAPTION_PX, UIStyle.GOLD, false, true)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tt := TitleText.apply(cap, TitleText.Tier.SECTION, CAPTION_PX)
	tt.show_underline = false
	TitleText.apply(cap, TitleText.Tier.SECTION, CAPTION_PX)
	return cap


# ------------------------------------------------------------------ Draft a card

## Draft a card: the card types as a list of full-width rows in the reward list's style (owner, 24 Nov:
## "just do a list"), each in its type's colour, sharing the pane's height with even gaps; choosing one
## spends the points and offers three cards.
func _draft_types(r: Dictionary) -> Control:
	var list := VBoxContainer.new()
	list.name = "DraftTypes"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", TYPE_GAP)
	var compact := _compact()
	for cat in r.get("types", []):
		var key := String(cat)
		var row := RewardRow.new("type_" + key, String(UIStyle.CATEGORY_NAMES.get(cat, cat)), key, 0, type_palette(key),
			TYPE_ROW_MIN, 18 if compact else 21)
		row.name = "Type_" + key
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.set_icon_size(TYPE_ICON_COMPACT if compact else TYPE_ICON)
		row.hovered.connect(func(on: bool): _preview_spend(cost_of("draft", r) if on else 0))
		row.pressed.connect(func():
			_preview_spend(0)
			Sfx.play("reward_pick")
			gs.send({"t": "reward_type", "category": key}))
		list.add_child(row)
	return list


## A card type's row colours ([fill top, fill bottom, rim, text], as PALETTE) from its category colour.
static func type_palette(cat: String) -> Array:
	var col: Color = UIStyle.CATEGORY_COLORS.get(cat, UIStyle.BRONZE)
	return [col.darkened(0.5), col.darkened(0.7), col.lightened(0.15), UIStyle.TEXT]


## The type was chosen and the points spent: one of the offered cards must be taken (the card is
## the button).
func _draft_offer(r: Dictionary) -> Control:
	var flow := HBoxContainer.new()
	flow.name = "DraftOffer"
	flow.add_theme_constant_override("separation", 14)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sig := offer_sig(r)
	var holders: Array = []
	for i in r["offer"].size():
		var c: Dictionary = r["offer"][i]
		var holder := FitCard.new(card_view(c), OFFER_CARD)
		holder.room = 0.9
		var cw := holder.card
		cw.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cw.set_meta("reward_offer", i)
		cw.hover_sound = true
		var idx: int = i
		cw.pressed.connect(func(_w): pick_offer(idx, sig, holders, flow))
		cw.right_pressed.connect(gs.inspect.inspect_widget)
		cw.mouse_entered.connect(func(): gs.overlays._lift(cw, 1.05))
		cw.mouse_exited.connect(func(): gs.overlays._lift(cw, 1.0))
		flow.add_child(holder)
		holders.append(holder)
	return flow


## A card of the offer was clicked: the other cards fold away and the take is sent once they have
## gone. Same guards as `take_offer`.
func pick_offer(idx: int, sig: int, holders: Array, flow: Control) -> bool:
	if not _claim_offer(idx, sig):
		return false
	Sfx.play("reward_pick")   # #62: a gem set in its socket
	if UIStyle.reduce_motion or not gs.is_inside_tree() or idx >= holders.size():
		gs.send({"t": "reward_add", "index": idx})
		return true
	var tw := flow.create_tween()
	tw.set_parallel(true)
	for i in holders.size():
		var hd: Control = holders[i]
		if i == idx:
			continue
		var w := hd.size.x
		hd.size_flags_horizontal = Control.SIZE_FILL
		hd.custom_minimum_size.x = w
		hd.clip_contents = true
		tw.tween_property(hd, "modulate:a", 0.0, UIStyle.dur(COLLAPSE_TIME)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(hd, "custom_minimum_size:x", 0.0, UIStyle.dur(COLLAPSE_TIME)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	# L2: the take is sent from a screen-owned timer once the fold has played (a rebuild of the modal
	# during the fold frees `flow` and its tween).
	_taking = true
	_after(UIStyle.dur(COLLAPSE_TIME), func(): _send_take(idx, sig))
	return true


## L2: runs `fn` after `sec` seconds on a tween bound to the game screen, which outlives every
## rebuild of the modal.
func _after(sec: float, fn: Callable) -> void:
	var tw := gs.create_tween()
	tw.tween_interval(maxf(sec, 0.0))
	tw.tween_callback(fn)


## L2: sends the take of offer `sig` card `idx` once its fold has played (if that offer is still the
## live one), then lets the held modal catch up with the view.
func _send_take(idx: int, sig: int) -> void:
	_taking = false
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	if _offer_live(sig):
		gs.send({"t": "reward_add", "index": idx})
		_recover_after(RECOVER_AFTER, sig)
	gs.overlays.render()


## True while offer `sig` is the pending offer of the current view.
func _offer_live(sig: int) -> bool:
	var r: Dictionary = gs.view.get("rewards", {})
	return String(gs.view.get("stage", "")) == Series.STAGE_REWARDS and pending_kind(r) == "draft" and offer_sig(r) == sig


## If the take of offer `sig` was refused (that same offer is still pending) put it back so it can
## be tried again.
func _recover_after(sec: float, sig: int) -> void:
	_after(sec, func():
		if is_instance_valid(gs) and gs.is_inside_tree() and _offer_live(sig):
			_took_sig = 0
			gs.overlays.refresh())


## Takes offered card `idx` of the offer `sig` through the normal reward command. A repeated
## click on the same offer (double click, click during the round trip) sends nothing; after 2 s
## without an answer (a rejected take) the offer can be clicked again.
func take_offer(idx: int, sig: int) -> bool:
	if not _claim_offer(idx, sig):
		return false
	Sfx.play("reward_pick")   # #62: a gem set in its socket
	gs.send({"t": "reward_add", "index": idx})
	return true


## The guards of a take: true (and the offer marked taken) for the first valid click on a live offer.
func _claim_offer(idx: int, sig: int) -> bool:
	var now := Time.get_ticks_msec()
	if sig == _took_sig and now - _took_at < 2000:
		return false
	var r: Dictionary = gs.view.get("rewards", {})
	if pending_kind(r) != "draft" or offer_sig(r) != sig or idx < 0 or idx >= r.get("offer", []).size():
		return false
	_took_sig = sig
	_took_at = now
	return true


# ------------------------------------------------------------------ Add a card

## Add a card: every card of the pool in the house card list (search and filters; it scrolls), and
## the Add button for the card picked.
func _add_pane(r: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.name = "AddCard"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	var b := browser_for(r.get("choose_ids", []))
	b.visible = true
	if b.get_parent() != null:
		b.get_parent().remove_child(b)
	v.add_child(b)
	if b.selected_id != _choose_sel:
		b.select(_choose_sel if _choose_sel != -1 else -1, false)
	# The Add button ends the search row (no row of its own: the list keeps the height).
	var old := b.filter_tail()
	if old != null:
		old.get_parent().remove_child(old)
		old.queue_free()
	_confirm = _confirm_button("Add", "add", r)
	_confirm.custom_minimum_size = Vector2(150, CardBrowser.SEARCH_H)
	b.set_filter_tail(_confirm)
	_sync_confirm()
	_confirm.pressed.connect(func():
		if _choose_sel != -1:
			_take({"t": "reward_choose", "card_id": _choose_sel}))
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


## Parks Add a card's list on the screen, hidden, before the modal is cleared (it is reused by the
## next render, never freed with the pane).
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

## The confirm button of a pane: the reward's action word, primary, the gem-set sound.
func _confirm_button(text: String, key: String, r: Dictionary) -> Button:
	var ok := UIStyle.primary_button(text, 16)
	ok.name = "RewardConfirm"
	ok.custom_minimum_size = Vector2(170, 42)
	ok.set_meta(Sfx.BUTTON_META, "none")
	ok.mouse_entered.connect(func(): _preview_spend(0 if ok.disabled else cost_of(key, r)))
	ok.mouse_exited.connect(func(): _preview_spend(0))
	return ok


## Enables the pane's confirm button for the current local choice.
func _sync_confirm() -> void:
	if _confirm == null or not is_instance_valid(_confirm):
		return
	match mode:
		"add": _confirm.disabled = _choose_sel == -1
		"duplicate", "upgrade", "remove": _confirm.disabled = _sel == ""


## Duplicate / Upgrade / Remove a card: the deck as cards (copies stacked with a count; Duplicate
## shows plain cards, the others each set of stamps apart) beside a large preview of the picked (or
## hovered) copy and the action button. A copy Upgrade cannot improve is greyed out.
func _deck_pane(kind: String, deck: Array, r: Dictionary) -> Control:
	var groups := deck_groups(deck, kind != "duplicate")
	var compact := _compact()
	var h := HBoxContainer.new()
	h.name = "DeckPick"
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 16)
	var area := ScrollArea.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(area)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var gm := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_bottom"]:
		gm.add_theme_constant_override(side, 6)
	gm.add_theme_constant_override("margin_right", 14)
	gm.add_child(grid)
	area.set_content(gm)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 170.0 if compact else 236.0
	right.add_theme_constant_override("separation", 10)
	h.add_child(right)
	var by_key := {}
	for g in groups:
		by_key[g["key"]] = g
	if not by_key.has(_sel):
		_sel = ""
	var shown_key: String = _sel if _sel != "" else (_hover_sel if by_key.has(_hover_sel) else (groups[0]["key"] if not groups.is_empty() else ""))
	_preview = FitCard.new(card_view(by_key[shown_key]["card"], by_key[shown_key]["upgrades"]) if shown_key != "" else {}, PREVIEW_CARD)
	_preview.name = "RewardPreview"
	_preview.card.auto_hover = false
	_preview.card.right_pressed.connect(gs.inspect.inspect_widget)
	right.add_child(_preview)
	var word: String = {"duplicate": "Duplicate", "upgrade": "Upgrade", "remove": "Remove"}[kind]
	_confirm = _confirm_button(word, kind, r)
	_confirm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(_confirm)
	_confirm.pressed.connect(func():
		if _sel == "" or not by_key.has(_sel):
			return
		var di: int = by_key[_sel]["deck_index"]
		var cmd := {"t": "reward_" + kind, "deck_index": di}
		if kind == "remove":
			cmd["card_id"] = int(by_key[_sel]["id"])   # an older host reads the card id
		_take(cmd))
	var cell_sz := DECK_CARD_COMPACT if compact else DECK_CARD
	for g in groups:
		var ok := kind != "upgrade" or CardStamps.can_upgrade(String(g["card"].get("category", "")), g["upgrades"])
		var cell := _deck_cell(g, cell_sz, ok)
		grid.add_child(cell)
	_sync_confirm()
	_mark_grid()
	return h


## One copy group of the deck grid: its card (stamps shown), and a count badge for several copies.
func _deck_cell(g: Dictionary, sz: Vector2, ok: bool) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = sz + Vector2(8, 8)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var cw := CardWidget.new()
	cw.show_tooltip = false   # the large preview beside the grid shows the card (no duplicate tooltip)
	cw.setup(card_view(g["card"], g["upgrades"]), "hand")
	GameUi.resize_card(cw, sz)
	cw.position = Vector2(4, 4)
	cw.hover_sound = ok
	cw.set_meta("deck_group", g["key"])
	cell.add_child(cw)
	var key: String = g["key"]
	if ok:
		cw.pressed.connect(func(_w):
			_sel = "" if _sel == key else key
			_mark_grid()
			_sync_confirm())
		cw.mouse_entered.connect(func():
			cw.ease_hover(true)
			_hover_sel = key
			if _sel == "" and _preview != null and is_instance_valid(_preview):
				_preview.show_view(cw.view))
		cw.mouse_exited.connect(func(): cw.ease_hover(false))
	else:
		cw.modulate = Color(0.55, 0.55, 0.55, 0.6)
		cw.mouse_default_cursor_shape = Control.CURSOR_ARROW
	cw.right_pressed.connect(gs.inspect.inspect_widget)
	if int(g["count"]) > 1:
		var n := GameUi.pill("×%d" % int(g["count"]), UIStyle.GOLD, 13)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.position = Vector2(sz.x - 30.0, sz.y - 16.0)
		cell.add_child(n)
	_grid_cells[key] = cw
	return cell


## Selection brackets on the picked copy, and the preview follows it.
func _mark_grid() -> void:
	for k in _grid_cells:
		var w: CardWidget = _grid_cells[k]
		if is_instance_valid(w):
			w.set_marks(false, k == _sel)
			if k == _sel and _preview != null and is_instance_valid(_preview):
				_preview.show_view(w.view)


## The copy picked in the deck grid (its group key, "" = none).
func remove_selection() -> String:
	return _sel


## Clicks copy group `key` of the deck grid: picks it, or puts it back when it is already the picked
## one (P batch, owner 18 Nov).
func toggle_remove(key) -> void:
	var k := str(key)
	_sel = "" if _sel == k else k


# ------------------------------------------------------------------ the upgrade roll

## The upgrade roll: the copy being upgraded beside its three possible stamps (name and one-line
## effect under each); hovering one shows it on the card, clicking takes it.
func _upgrade_roll(r: Dictionary, deck: Array) -> Control:
	var compact := _compact()
	var h := HBoxContainer.new()
	h.name = "UpgradeRoll"
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 28)
	var idx := int(r.get("upgrade_index", -1))
	var c: Dictionary = {}
	for e in deck:
		if int(e.get("deck_index", -1)) == idx:
			c = e
	if c.is_empty() and idx >= 0 and idx < deck.size():
		c = deck[idx]
	var have: Array = CardStamps.entries({"upgrades": c.get("upgrades", [])}).map(func(e): return String(e["key"]))
	var card := FitCard.new(card_view(c, have) if not c.is_empty() else {}, PREVIEW_CARD)
	card.name = "UpgradeCard"
	card.size_flags_horizontal = Control.SIZE_FILL
	card.custom_minimum_size = Vector2(160, 240) if compact else Vector2(224, 336)
	card.card.auto_hover = false
	card.card.right_pressed.connect(gs.inspect.inspect_widget)
	h.add_child(card)
	var choices := HBoxContainer.new()
	choices.name = "UpgradeChoices"
	choices.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	choices.add_theme_constant_override("separation", 12)
	h.add_child(choices)
	var sig := upgrade_sig(r)
	var offer: Array = r.get("upgrade_offer", [])
	for i in offer.size():
		var u: Dictionary = offer[i]
		var key := String(u.get("key", ""))
		var ch := StampChoice.new(key, String(u.get("name", CardStamps.name_of(key))), String(u.get("text", CardStamps.text_of(key))),
			STAMP_PX_COMPACT if compact else STAMP_PX, STAMP_CHOICE_W)
		var pick: int = i
		ch.hovered.connect(func(on: bool):
			if c.is_empty():
				return
			var ups := have.duplicate()
			if on and not (key in ups):
				ups.append(key)
			card.show_view(card_view(c, ups)))
		ch.pressed.connect(func(): pick_upgrade(pick, sig))
		choices.add_child(ch)
	return h


## Takes upgrade `idx` of roll `sig` (one pick per roll; after 2 s without an answer it can be tried
## again).
func pick_upgrade(idx: int, sig: int) -> bool:
	var now := Time.get_ticks_msec()
	if sig == _upick_sig and now - _upick_at < 2000:
		return false
	var r: Dictionary = gs.view.get("rewards", {})
	if pending_kind(r) != "upgrade" or upgrade_sig(r) != sig or idx < 0 or idx >= (r.get("upgrade_offer", []) as Array).size():
		return false
	_upick_sig = sig
	_upick_at = now
	_take({"t": "reward_upgrade_pick", "index": idx})
	return true


## One upgrade of the roll: its stamp (large), its name and its one-line effect; the whole column is
## the button (hover lights a halo behind the stamp).
class StampChoice extends VBoxContainer:
	signal pressed
	signal hovered(on: bool)
	var key := ""
	var icon: CardStamps.Icon

	func _init(k: String, title: String, text: String, px: float, w: float) -> void:
		key = k
		name = "Stamp_" + k
		custom_minimum_size.x = w
		add_theme_constant_override("separation", 4)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		tooltip_text = ""
		icon = CardStamps.Icon.new(k, px)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(icon)
		var t := UIStyle.label(title, 18, UIStyle.GOLD_HI, false, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		var d := UIStyle.label(text, 13, UIStyle.TEXT_DIM, true)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.custom_minimum_size.x = w
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(d)
		mouse_entered.connect(func():
			Sfx.hover_item()
			_glow(1.0)
			hovered.emit(true))
		mouse_exited.connect(func():
			_glow(0.0)
			hovered.emit(false))
		focus_entered.connect(func():
			_glow(1.0)
			hovered.emit(true))
		focus_exited.connect(func():
			_glow(0.0)
			hovered.emit(false))

	func _glow(to: float) -> void:
		if UIStyle.reduce_motion or not is_inside_tree():
			icon.glow = to
			return
		create_tween().tween_property(icon, "glow", to, UIStyle.dur(0.14))

	func _gui_input(event: InputEvent) -> void:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if click or (has_focus() and event.is_action_pressed("ui_accept")):
			pressed.emit()
			accept_event()


# ------------------------------------------------------------------ basic units

## Change basic units: the Type x Race picker with the resulting card, and Change (EVERY basic unit
## becomes it). A change that would alter nothing cannot be confirmed (the authority refuses it too).
func _basic_pane(r: Dictionary, deck: Array) -> Control:
	var basics: Array = remove_order(deck).filter(func(c): return c["category"] == "basic_unit")
	var col := VBoxContainer.new()
	col.name = "ChangeBasics"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	if basics.is_empty():
		return col
	var ids := basics.map(func(c): return int(c["id"]))
	if _basic_type == "" or _basic_race == "":
		_basic_type = String(basics[0]["type"])
		_basic_race = String(basics[0]["race"])
	var picker := BasicUnitPicker.new(r.get("basic_types", []), r.get("basic_races", []), r.get("basic_options", []), _basic_type, _basic_race, [], true)
	picker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(picker)
	var ok := UIStyle.primary_button("Change", 16)
	ok.name = "RewardConfirm"
	ok.custom_minimum_size = Vector2(170, 42)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.set_meta(Sfx.BUTTON_META, "none")
	col.add_child(ok)
	var sync := func():
		var c: Dictionary = picker.chosen()
		ok.disabled = c.is_empty() or (ids.size() == 1 and int(ids[0]) == int(c["id"]))
	sync.call()
	picker.changed.connect(func(t, rc):
		_basic_type = t
		_basic_race = rc
		sync.call())
	ok.mouse_entered.connect(func(): _preview_spend(0 if ok.disabled else cost_of("basic", r)))
	ok.mouse_exited.connect(func(): _preview_spend(0))
	ok.pressed.connect(func(): _take({"t": "reward_basic", "to_type": _basic_type, "to_race": _basic_race}))
	return col


## "Add a basic unit" (owner feedback 2026-10-18): the deck's basic unit as a card, its copies as
## little cards (the new one lit), and Add. It copies the most common basic unit, so it always
## matches the deck's Type and Race.
func _extra_basic_pane(deck: Array) -> Control:
	var h := HBoxContainer.new()
	h.name = "AddBasic"
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 28)
	var ids: Array = deck.map(func(c): return int(c["id"]))
	var bid := Series.deck_basic(ids)
	if bid == -1:
		return h
	var c: Dictionary = {}
	for o in deck:
		if int(o["id"]) == bid:
			c = o
			break
	var card := FitCard.new(card_view(c), PREVIEW_CARD)
	card.size_flags_horizontal = Control.SIZE_FILL
	card.custom_minimum_size = Vector2(160, 240) if _compact() else Vector2(224, 336)
	card.card.auto_hover = false
	card.card.right_pressed.connect(gs.inspect.inspect_widget)
	h.add_child(card)
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 18)
	h.add_child(v)
	var copies := CopyPips.new(ids.count(bid), Color(PALETTE["extra_basic"][2]))
	copies.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(copies)
	var ok := UIStyle.primary_button("Add", 16)
	ok.name = "RewardConfirm"
	ok.custom_minimum_size = Vector2(170, 42)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.set_meta(Sfx.BUTTON_META, "none")
	ok.mouse_entered.connect(func(): _preview_spend(cost_of("extra_basic", gs.view.get("rewards", {}))))
	ok.mouse_exited.connect(func(): _preview_spend(0))
	ok.pressed.connect(func(): _take({"t": "reward_extra_basic"}))
	v.add_child(ok)
	return h


## The copies of a card in the deck as little upright cards, and the one a reward adds lit gold
## with a plus (show, don't tell: "3 -> 4").
class CopyPips extends Control:
	const W := 18.0
	const H := 27.0
	const GAP := 6.0
	var have := 0
	var col := UIStyle.MUTED

	func _init(n: int, c: Color) -> void:
		have = n
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2((W + GAP) * float(n + 1) - GAP + 4.0, H + 6.0)

	func _draw() -> void:
		for i in have + 1:
			var r := Rect2(Vector2(2.0 + (W + GAP) * float(i), 3.0), Vector2(W, H))
			if i < have:
				draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.4))
				Ornate.vgradient(self, r, col.lightened(0.1), col.darkened(0.45))
				draw_rect(r, Color(UIStyle.GOLD, 0.7), false, 1.0)
			else:
				draw_rect(r.grow(3.0), Color(UIStyle.GOLD_HI, 0.12))
				draw_rect(r, Color(UIStyle.GOLD_HI, 0.18))
				draw_rect(r, UIStyle.GOLD_HI, false, 1.6)
				var c := r.get_center()
				draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), UIStyle.GOLD_HI, 2.0, true)
				draw_line(c + Vector2(0, -5), c + Vector2(0, 5), UIStyle.GOLD_HI, 2.0, true)
