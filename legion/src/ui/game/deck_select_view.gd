class_name DeckSelectView
extends RefCounted
## The deck stage of a series (UI redesign "Gilt", owner 5 Dec 2026), rendered into the series page:
## - "Choose your deck" (deck-select.png): the Custom / Structure segment tabs (a source the game lacks is
##   omitted), the deck tiles (B33, owner 7 Dec 2026: the Decks page's tiles plus View full list, DeckTile,
##   four to a row as there, scrolling; custom decks in the Decks page's remembered sort, B8), "THE SERIES"
##   panel with the dial, both players' live status, the mode's rules and READY. A click selects a tile;
##   READY (or a double click) locks it in (the same commands as before: pick_starter / custom_deck). Locked
##   in, the page waits for the opponent.
## - J24: in a bot series with "Choose the bot's deck" on, your choice is held while a second screen
##   chooses the bot's deck (Back / Esc returns).
## - The pre-series draft (owner feedback 6 Dec 2026, P1-P19): the categories as a rewards-style list at the
##   left (each with "N remaining", a finished one ticked; the drafted cards as gems spread across the
##   DRAFTED wallet), each offer in the "Choose your spoils" layout in the centre (a click on a card claims
##   it), your draft as small cards (DeckCardGrid, as the deck builder) and both players' progress at the
##   right. Once every card is drafted (owner, 9 Dec 2026): the basic unit picker inline in the centre (the Type
##   and Race rows and the card slot the chosen card fills), the bonus card slot beside it when the mode offers
##   one, and Confirm deck, which locks the deck in with the basic unit chosen there; the bonus card offer opens
##   from its slot and Back returns. Locked in, the whole deck fills the page while the opponent finishes.
## Renders into the overlay's content layer; sends commands through the host screen.

## Which tab is open: "structured" (Structure decks) or "custom" (saved decks); "" until the deck
## stage first renders, which then opens default_tab() (H1).
var tab: String = ""
var ov: GameSeriesOverlay
## The scrolling tile list (null when this stage shows none) and the source tabs.
var list_area: ScrollContainer
var tab_widget: SegTabs
## The deck builder open over the deck stage (New Deck, #6), else null.
var builder: LobbyDeckBuilder
## Pick button text of a tile on the bot screen.
const BOT_PICK_TEXT := "Choose deck"
## M batch (owner, 10 Nov): how long after a pick the next offer's reveal waits, so the pick's swish is
## heard first (s; scaled by fast animations).
const PICK_SETTLE := 0.5
## Deck page: the tiles' gap (B33: as the Decks page).
const TILE_GAP := DeckListScreen.TILE_GAP
## The largest drafted-card gem of the left panel's DRAFTED wallet (px; owner, 9 Dec 2026: bigger, 11 before).
const DRAFT_PIP_MAX := 24.0
## J30: the default card size of a bonus column (O24). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3.
const CONFIRM_CARD := Vector2(116, 174)
## The gap between the basic unit's slot and the bonus card's column once every card is drafted.
const TOOLS_GAP := 64
## Owner, 9 Dec 2026: the chosen basic unit's drop shadow in its slot, subtle (the picker's GlowHolder draws
## 0.7 alpha, 22 px blur, 10 px drop).
const SLOT_SHADOW := Color(0, 0, 0, 0.3)
const SLOT_SHADOW_BLUR := 10.0
const SLOT_SHADOW_DY := 3.0
## The cards to a row of Your draft in the campaign's opening draft (owner, 10 Dec 2026: larger, three across; a series
## draft keeps DeckCardGrid.COLS).
const CAMPAIGN_DRAFT_COLS := 3
## O24: the left panel's tool buttons (Change, Add, Remove): compact enough for two columns of the 330 px panel.
const TOOL_BUTTON_H := 38.0
const TOOL_BUTTON_PAD := 14.0
const TOOL_BUTTON_FONT := 13
const CONFIRM_W := 300.0
## The largest card of Your Deck's grid (it shrinks to fit the whole deck, never under CardBrowser.READABLE_W:
## G8, then the deck scrolls). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (240 x 339.3 before).
const GRID_CARD := Vector2(240, 360)
## Where an offer's cards sit in the room under the title (0 top, 0.5 centred): a little above the middle,
## so they read with the title rather than float apart from it.
const OFFER_V_ALIGN := 0.3
## The width a deck grid's scroll takes from its cards: its side pads (8 + 8), the scroll bar (6) and a spare px.
const SCROLL_ROOM := 24.0
## Your Deck: the room under the deck for Confirm deck (px), for fitting the deck's cards without a scroll.
const CONFIRM_FOOT_H := 90.0
## P18: the largest card of the locked-in wait's deck (it shrinks to fit the whole deck on the page, never under
## CardBrowser.READABLE_W: G8, then the deck scrolls).
const WAIT_CARD_MAX := 240.0

## When this player last picked a draft card (Time msec; -1 hour: none yet).
var _pick_ms: int = -3600000
## The deck tile chosen on this screen (its id "s0" / "c1"), its command and name; READY sends it.
var _sel_key := ""
var _sel_cmd: Dictionary = {}
var _sel_name := ""
## Deck tiles of the shown list by id.
var _tiles: Dictionary = {}
var _ready_button: GiltButton
## Signature of the draft offer last shown (a new one plays the reveal).
var _offer_sig: int = 0
## The draft's centre: "" (the offer, or the basic unit picker once complete) or "bonus" (the bonus card offer,
## opened from its slot; P10).
var _draft_view := ""
## Owner, 9 Dec 2026: the Type and Race picked on the inline basic unit picker ({"type", "race"}; {} until one is
## clicked, then the host's basic unit shows). Kept across re-renders; Confirm deck sends it (draft_basic).
var _basic_pick: Dictionary = {}
## Your draft's grid and its stack in the right panel (updated in place when the picked basic unit changes).
var _draft_grid: DeckCardGrid
var _draft_stack: Control
var _saved_scroll: int = 0
## The composition charts show over Your draft (the chart button by its title; owner, 7 Dec 2026). Kept while
## the draft re-renders after each pick.
var draft_charts_shown := false

## J24 (owner, 22 Oct): in a bot series with "Choose the bot's deck" on, choosing your deck does not start
## the game. It is held here while a second deck screen picks the bot's; then the bot's deck is locked in
## (LocalHost "bot_deck") and yours right after it. {} while not choosing the bot's deck.
var held: Dictionary = {}
## Name of the held deck (shown on the bot screen).
var held_name: String = ""


func _init(overlay: GameSeriesOverlay) -> void:
	ov = overlay


## Fills the page for the deck stage. Returns true (the page keeps its full size).
func render() -> bool:
	list_area = null
	_tiles.clear()
	_draft_rest_sig = 0
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	if view.has("starters"):
		if bool(view["deck_ready"][p]) and Series.view_deck_mode(view, 1 - p) == "draft":
			# A mixed lobby (owner, 10 Dec 2026): the locked-in deck seat waits on the drafting seat in the draft's wait.
			held.clear()
			_draft_wait()
			return true
		if bool(view["deck_ready"][p]):
			held.clear()
		elif not held.is_empty() and not choosing_for_bot(view, p):
			held.clear()
		_deck_page()
		return true
	if bool(view["deck_ready"][p]):
		_draft_wait()
		return true
	_draft()
	return true


# ---------------------------------------------------------------- the bot's deck (J24)

## True while the bot's deck is being chosen (your own is held).
func bot_stage() -> bool:
	return not held.is_empty()


## True when seat `p` of `view` chooses the other seat's (the bot's) deck after its own.
static func choosing_for_bot(view: Dictionary, p: int) -> bool:
	return bool(view.get("bot_deck_pick", false)) and String(view.get("mode", "")) == "bot" \
		and not bool(view["deck_ready"][1 - p]) and view.has("starters")


## Locks a deck in: sends `cmd` (named `deck_name`), or J24 holds it and opens the bot's deck screen, or
## (on that screen) locks the bot's deck in and then the held one.
func choose(cmd: Dictionary, deck_name: String) -> void:
	var gs := ov.gs
	var p := gs.me()
	if not bot_stage():
		if choosing_for_bot(gs.view, p):
			held = cmd
			held_name = deck_name
			_open_stage()
			return
		Sfx.play("confirm")
		gs.send(cmd)
		return
	var mine := held
	held = {}
	gs.send({"t": "bot_deck", "deck": cmd})
	if not bool(gs.view["deck_ready"][1 - p]):
		held = mine   # refused (the reason shows as the seat's status): stay on the bot screen
		ov.refresh()
		return
	gs.send(mine)


## Back from the bot's deck screen to choosing your own (Back button, Esc).
func back_to_own() -> void:
	if not bot_stage():
		return
	Sfx.play("back")
	held = {}
	held_name = ""
	_open_stage()


## Rebuilds the deck stage for the other screen (your deck / the bot's), from the top of the list.
func _open_stage() -> void:
	ov.deck_open.clear()
	_saved_scroll = 0
	_clear_selection()
	ov.refresh()
	if ov.overlay != null and ov.overlay.is_inside_tree():
		ov.overlay.appear()


func _clear_selection() -> void:
	_sel_key = ""
	_sel_cmd = {}
	_sel_name = ""


# ---------------------------------------------------------------- the deck page

func _deck_page() -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var box := ov.overlay_box
	var frame := ov.overlay.frame_size()
	var locked := bool(view["deck_ready"][p])
	var starters: Array = view["starters"]
	var custom_ok: bool = view.get("deck_mode", "starter") != "draft"
	var saved: Array = DeckStore.list() if custom_ok else []
	if tab == "":
		tab = default_tab(custom_ok, saved.size())
	if tab == "custom" and not custom_ok:
		tab = "structured"
	var w := frame.x - 48.0 - 340.0 - 32.0 - 48.0
	# Header: eyebrow and title at the left, the source tabs (and the bot's two steps) at the right.
	var head := HBoxContainer.new()
	head.name = "Header"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(48, 104)
	head.size = Vector2(w, 70)
	box.add_child(head)
	var hl := VBoxContainer.new()
	hl.add_theme_constant_override("separation", 8)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(hl)
	var bot := bot_stage()
	var eb := Gilt.eyebrow("THE BOT'S DECK" if bot else ("BEFORE THE FIRST GAME" if int(view.get("game_no", 0)) == 0 else "YOUR DECK"), 14, Gilt.GOLD, 5.0)
	eb.name = "Eyebrow"
	hl.add_child(eb)
	var ttl := Gilt.heading(ov.stage_title("decks").to_upper(), 36, Gilt.IVORY, 5.0)
	ttl.name = "Title"
	hl.add_child(ttl)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 12)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(right)
	if bot or choosing_for_bot(view, p):
		right.add_child(_bot_bar(bot))
	var ft := deck_tabs(custom_ok, starters.size(), saved.size())
	ft.size_flags_horizontal = Control.SIZE_SHRINK_END
	ft.tab_selected.connect(func(key: String):
		if tab != key:
			tab = key
			_clear_selection()
			ov.deck_open.clear()
			ov.refresh())
	right.add_child(ft)
	tab_widget = ft
	# The tiles (B33: the Decks page's, as many to a row as fit, four at the game's size) in a scrolling area
	# (room for the ornaments and the chosen tile's glow).
	var top := 104.0 + 70.0 + 44.0
	var area := SmoothScroll.new()
	area.name = "DeckList"
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.position = Vector2(48 - 12, top - 12)
	area.size = Vector2(w + 24, frame.y - top - 48 + 24)
	box.add_child(area)
	list_area = area
	gilt_scrollbar(area)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 12)
	area.add_child(pad)
	var grid := GridContainer.new()
	grid.name = "Tiles"
	grid.columns = columns_for(w)
	grid.add_theme_constant_override("h_separation", TILE_GAP)
	grid.add_theme_constant_override("v_separation", TILE_GAP)
	pad.add_child(grid)
	var lock_name := String(view.get("deck_name", "")) if locked else ""
	var stats := DeckFacts.by_deck()
	if tab == "structured":
		for i in starters.size():
			var s: Dictionary = starters[i]
			var idx: int = i
			_add_tile(grid, "s%d" % i, structure_deck(s, i), s["main"] + s["extra"], {}, {"t": "pick_starter", "index": idx},
				"", locked, lock_name)
	elif saved.is_empty() and not can_add_deck(locked):
		pad.remove_child(grid)
		grid.queue_free()
		pad.add_child(_empty_custom(area.size.y - 24.0))
	else:
		# #6 (owner, 11 Dec 2026): the Decks page's dashed New Deck tile leads the custom decks while a deck can still be
		# chosen; it opens the deck builder over this page (LobbyDeckBuilder), the series and its session untouched.
		if can_add_deck(locked):
			var nt := DeckListScreen.NewDeckTile.new()
			nt.name = "NewDeck"
			nt.pressed.connect(open_new_deck)
			grid.add_child(nt)
		# B8: in the Decks page's remembered sort; a tile's key is its place in the deck file (stable across sorts).
		for d in custom_decks(saved, stats):
			var cards: Array = d["cards"]
			# Card collection (10 Dec 2026): a deck holding cards not owned often enough cannot be played; the deck's
			# copy cosmetics travel with it ("looks").
			_add_tile(grid, "c%d" % int(d["index"]), d, summaries(cards), stats.get(String(d["name"]), {}),
				custom_command(d), DeckStore.play_block_reason(d), locked, lock_name)
	_series_side(frame, locked)


## True when the Custom tab offers New Deck (#6): this player still chooses (not locked in, not a spectator).
func can_add_deck(locked: bool) -> bool:
	return not locked and ov != null and ov.gs != null and not ov.gs.is_spectator()


## New Deck (#6, owner 11 Dec 2026): the deck builder on a new deck over the game screen (LobbyDeckBuilder: the series,
## the lobby and the session stay as they are). A saved deck comes back chosen on the Custom tab (when it can be played),
## scrolled into view. Returns the page (null while one is open).
func open_new_deck() -> LobbyDeckBuilder:
	if builder != null and is_instance_valid(builder) and builder.is_open():
		return null
	builder = LobbyDeckBuilder.open(ov.gs, ov.stage_title("decks"))
	if builder != null:
		builder.finished.connect(_on_new_deck)
	return builder


## The builder closed: a saved deck `saved_name` is chosen on the Custom tab (unless it cannot be played or a deck was
## locked in meanwhile); the page is rebuilt either way (the Custom count and tiles follow the deck file).
func _on_new_deck(saved_name: String) -> void:
	builder = null
	if ov == null or ov.gs == null or not is_instance_valid(ov.gs):
		return
	var view := ov.gs.view
	if saved_name != "" and view.has("starters") and not bool(view["deck_ready"][ov.gs.me()]):
		tab = "custom"
		var saved := DeckStore.list()
		for i in saved.size():
			var d: Dictionary = saved[i]
			if String(d["name"]) == saved_name and DeckStore.play_block_reason(d) == "" \
					and not (d.get("cards", []) as Array).is_empty():   # an empty deck cannot start (Series)
				_sel_key = "c%d" % i
				_sel_cmd = {}
				_sel_name = saved_name
		ov.deck_open.clear()
	ov.refresh()
	_sync_ready()
	_scroll_to_selected.call_deferred()


## Brings the chosen tile into view (after a new deck is chosen).
func _scroll_to_selected() -> void:
	if list_area == null or not is_instance_valid(list_area) or not _tiles.has(_sel_key):
		return
	var t := _tiles[_sel_key] as Control
	if t != null and is_instance_valid(t) and t.is_inside_tree():
		list_area.ensure_control_visible(t)


## Tiles per row in `w` px of list (B33: the Decks page's tile size and gap; at least one).
static func columns_for(w: float) -> int:
	return maxi(1, int(floorf((w + TILE_GAP) / (DeckListTile.TILE.x + TILE_GAP))))


## A structure deck of the view (`s`: {name, theme, main, extra} as card summaries, at `index`) as a deck tile's
## deck: {name, cards (ids), description (its theme), structure, index}.
static func structure_deck(s: Dictionary, index: int) -> Dictionary:
	var ids: Array = (s["main"] + s["extra"]).map(func(c): return int(c["id"]))
	return {"name": String(s["name"]), "cards": ids, "description": String(s.get("theme", "")), "structure": true,
		"theme": String(s.get("theme", "")), "index": index}


## The saved decks `saved` (DeckStore.list()) as deck tiles' decks, in the Decks page's remembered sort (B8),
## with the player's statistics by deck name `stats` (DeckFacts.by_deck: the Last played sort).
static func custom_decks(saved: Array, stats: Dictionary) -> Array:
	var decks: Array = []
	for i in saved.size():
		var d: Dictionary = saved[i]
		decks.append({"name": String(d["name"]), "cards": d["cards"], "description": String(d.get("description", "")),
			"created": int(d.get("created", 0)), "structure": false, "theme": "", "index": i,
			"variants": d.get("variants", {})})
	return DeckListScreen.sort_decks(decks, DeckStore.sort_mode(), stats)


## The "custom_deck" command that locks saved deck `d` (custom_decks entry) in: its cards, name and its copies'
## looks (CardCollection.deck_looks: finishes, alt art and the player's chosen borders, shown to both seats).
static func custom_command(d: Dictionary) -> Dictionary:
	var cmd := {"t": "custom_deck", "cards": d["cards"], "name": d["name"]}
	var looks := CardCollection.deck_looks(d)
	if not looks.is_empty():
		cmd["looks"] = looks
	return cmd


## Card summaries of card ids `cards` (unknown ids left out): the View full list modal's cards.
static func summaries(cards: Array) -> Array:
	return cards.filter(func(id): return CardDB.has(int(id))).map(func(id): return Series.card_summary(int(id)))


## The deck select tile of deck `deck` (structure_deck / custom_decks entry) with its record `st`, why it cannot
## be used `blocked` ("" when it can).
static func make_tile(deck: Dictionary, st: Dictionary = {}, blocked: String = "") -> DeckTile:
	return DeckTile.new(deck, st, blocked)


## The right panel of the deck page: dial, players (live status), the mode's rules, READY (or the wait).
func _series_side(frame: Vector2, locked: bool) -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	# Locked in, the wait plate (taller than READY) and View deck take the foot: tighter gaps keep the panel on
	# the page.
	var sp := ov.series_panel(true, 8 if locked else 22)
	sp.add_game_pips(int(view.get("best_of", 3)), (view.get("history", []) as Array).size())
	ov.overlay_box.add_child(sp)
	ov.place_right(sp, frame)
	_set_deck_status(sp.players[0], p, true)
	_set_deck_status(sp.players[1], 1 - p, false)
	var net: Dictionary = view.get("net", {})
	if not net.is_empty() and net.get("is_host", false) and not net.get("opponent_connected", true) \
			and net.get("transport", "") == "steam":
		var inv := GiltButton.new("Invite", "secondary", "user-plus")
		inv.name = "Invite"
		inv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inv.pressed.connect(func(): gs.get_tree().call_group("net_session", "invite_friend"))
		sp.add_item(inv)
	var rules := sp.add_section("Rules")
	for r in mode_rules():
		rules.add_child(SeriesPanel.rule_item(String(r[0]), String(r[1])))
	if locked:
		var opp_ready: bool = bool(view["deck_ready"][1 - p])
		var wp := WaitPlate.new("Deck locked in", "Starting soon" if opp_ready else "Waiting for your opponent", [])
		sp.add_bottom(wp)
		if view.has("deck"):
			var see := ov.rewards.view_deck_button()
			see.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if see is GiltButton:
				(see as GiltButton).height = 40.0   # compact: the wait plate is taller than READY
			sp.add_bottom(see)
		return
	_ready_button = GiltButton.new("Ready", "primary")
	_ready_button.name = "ReadyButton"
	EnterKey.flag(_ready_button)   # owner, 14 Dec 2026 (#21): Enter readies with the chosen deck
	_ready_button.custom_minimum_size = Vector2(284, 54)
	_ready_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ready_button.set_meta(Sfx.BUTTON_META, "none")
	_ready_button.pressed.connect(func():
		if not _sel_cmd.is_empty():
			choose(_sel_cmd, _sel_name))
	sp.add_bottom(_ready_button)
	_sync_ready()


## Seat `seat`'s live status on the deck page.
func _set_deck_status(row: SeriesPlayerRow, seat: int, mine: bool) -> void:
	var view := ov.gs.view
	var net: Dictionary = view.get("net", {})
	if not mine and not net.is_empty() and net.get("is_host", false) and not net.get("opponent_connected", true):
		row.set_status(String(net.get("message", "")) if String(net.get("message", "")) != "" else "Waiting to join…", "loader")
		return
	if bool(view["deck_ready"][seat]):
		row.set_status("Deck ready", "circle-check", Gilt.GOOD, "ReadyTick" if not mine else "StatusIcon")
	elif not mine and choosing_for_bot(view, ov.gs.me()):
		row.set_status("Waiting for its deck", "hourglass")
	else:
		row.set_status("Choosing a deck…" if Series.view_deck_mode(view, seat) == "starter" else "Drafting…", "loader")


## The rules of this series as [icon, line], from the mode configuration and the game's constants (real
## data only): starting HP, AP and draw per turn, who chooses who goes first, the reward picks.
static func mode_rules() -> Array:
	var cfg = Series.load_mode_config()
	var hp := int(cfg.get("start_hp", GameCore.START_HP)) if cfg is Dictionary else GameCore.START_HP
	var picks := int(cfg.get("rewards_per_game", 400)) if cfg is Dictionary else 400
	return [
		["heart", "Both players start at %d HP" % hp],
		["gem", "%d AP each turn, unspent AP is lost" % GameCore.BASE_AP],
		["layers", "Draw %d cards every turn" % GameCore.BASE_DRAW],
		["crown", "The loser of a game picks who goes first"],
		["coins", "%d gold for rewards after each game" % picks],   # gold is the coin symbol (owner, 9 Dec 2026)
	]


func _sync_ready() -> void:
	if _ready_button != null and is_instance_valid(_ready_button):
		_ready_button.disabled = _sel_cmd.is_empty()


## The two-step bar of a bot series that chooses the bot's deck. Step 1 (your deck): the step pips and
## what comes next. Step 2 (the bot's deck): Back to your own choice (Esc too) and the deck you will play.
func _bot_bar(second: bool) -> Control:
	var row := HBoxContainer.new()
	row.name = "BotDeckBar"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if second:
		var back := GiltButton.new("Back", "secondary", "chevron-left")
		back.name = "BotDeckBack"
		back.height = 36.0
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.pressed.connect(back_to_own)
		row.add_child(back)
		var chip := GiltTag.new("Your deck · %s" % held_name, "layers", Gilt.GOLD)
		chip.name = "HeldDeck"
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
	else:
		var next := Gilt.eyebrow("Next · the bot's deck", 14, Gilt.MUTED, 1.0)
		next.name = "NextHint"
		next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(next)
	var step := GiltPips.new(2, 2 if second else 1, 10.0, 6.0)
	step.name = "StepChip"
	step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(step)
	return row


## The deck-source segment tabs: Custom first (when custom decks are allowed), then Structure (H1), each
## with its deck count ("CUSTOM · 2").
func deck_tabs(custom_ok: bool, n_structure: int, n_custom: int) -> SegTabs:
	var ft := SegTabs.new()
	if custom_ok:
		ft.add_tab("custom", "Custom · %d" % n_custom)
	ft.add_tab("structured", "Structure · %d" % n_structure)
	ft.select(tab)
	return ft


## H1: the tab a fresh deck stage opens on: Custom when custom decks are allowed (not a draft) and the
## player has saved at least one, else Structure (an empty Custom tab is never the first view).
static func default_tab(custom_ok: bool, saved_count: int) -> String:
	return "custom" if custom_ok and saved_count > 0 else "structured"


func _add_tile(grid: GridContainer, id: String, deck: Dictionary, cards: Array, st: Dictionary, cmd: Dictionary,
		blocked: String, locked: bool, lock_name: String) -> void:
	var title := String(deck["name"])
	var is_locked_deck := locked and title == lock_name
	var t := make_tile(deck, st, blocked)
	t.name = "Deck_" + id
	t.selected = is_locked_deck or (not locked and id == _sel_key)
	t.locked = locked and not is_locked_deck
	t.picked.connect(func(): _select_tile(id, cmd, title))
	t.chosen.connect(func(): choose(cmd, title))
	# O25: the Main deck / Extra deck headers carry the counts; the eyebrow the deck's size (as Your deck's).
	t.list_requested.connect(func(): ov.show_deck_list(cards, title, "Deck · %d" % cards.size()))
	_tiles[id] = t
	grid.add_child(t)
	if id == _sel_key and not locked:
		_sel_cmd = cmd
		_sel_name = title


## Chooses tile `id` (in place: the other tiles drop their selection, READY lights up).
func _select_tile(id: String, cmd: Dictionary, title: String) -> void:
	Sfx.play("select")
	_sel_key = id
	_sel_cmd = cmd
	_sel_name = title
	for k in _tiles:
		var t = _tiles[k]
		if is_instance_valid(t):
			(t as DeckTile).selected = k == id
	_sync_ready()


## The Custom tab with no saved deck: the layers glyph, a short title and the way to the Structure decks.
func _empty_custom(h: float) -> Control:
	var es := VBoxContainer.new()
	es.name = "EmptyCustom"
	es.alignment = BoxContainer.ALIGNMENT_CENTER
	es.add_theme_constant_override("separation", 16)
	es.custom_minimum_size.y = h
	es.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ic := Gilt.icon_rect("layers", 44.0, Color(Gilt.GOLD, 0.6))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	es.add_child(ic)
	var t := Gilt.heading("No saved decks", 22, Gilt.PARCH, 3.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	es.add_child(t)
	var b := GiltButton.new("Structure decks", "secondary", "shield")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		tab = "structured"
		ov.refresh())
	es.add_child(b)
	return es


## Keeps the list where it is across a rebuild (kept for callers of the old modal).
func restore_scroll() -> void:
	if list_area == null or _saved_scroll == 0:
		return
	var a := list_area
	if not a.is_inside_tree():
		return
	await a.get_tree().process_frame
	await a.get_tree().process_frame
	if is_instance_valid(a):
		a.scroll_vertical = _saved_scroll
	_saved_scroll = 0


## A thin gold scroll bar for a series list (a faint track, a gold thumb that warms on hover).
static func gilt_scrollbar(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.788, 0.631, 0.369, 0.08)
	track.set_corner_radius_all(2)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = Color(0.831, 0.686, 0.416, 0.45)
	thumb.set_corner_radius_all(2)
	thumb.content_margin_left = 3
	thumb.content_margin_right = 3
	var hot := thumb.duplicate() as StyleBoxFlat
	hot.bg_color = Color(0.953, 0.867, 0.643, 0.75)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", thumb)
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)
	bar.custom_minimum_size.x = 6


## The deck-source tabs: GiltButton segments side by side; `tab_selected(key)` on a click.
class SegTabs extends HBoxContainer:
	signal tab_selected(key: String)
	var selected := ""
	var _tabs := {}

	func _init() -> void:
		name = "SourceTabs"
		add_theme_constant_override("separation", 8)
		alignment = BoxContainer.ALIGNMENT_END
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func add_tab(key: String, label: String) -> GiltButton:
		var b := GiltButton.segment(label, false)
		b.name = "Tab_" + key
		b.pressed.connect(func():
			select(key)
			tab_selected.emit(key))
		_tabs[key] = b
		add_child(b)
		return b

	## The tab button of `key` (null when absent).
	func tab(key: String) -> GiltButton:
		return _tabs.get(key, null)

	func select(key: String) -> void:
		selected = key
		for k in _tabs:
			(_tabs[k] as GiltButton).set_pressed_no_signal(k == key)
			(_tabs[k] as GiltButton).queue_redraw()


# ---------------------------------------------------------------- the pre-series draft

## Owner feedback 2026-10-18: no setup step. The categories are drafted in any order (each shows its picks
## left; a category keeps its offer when you switch away), and the basic unit can be changed at any time
## until the draft is confirmed.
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
			# Owner, 9 Dec 2026: the basic unit picker straight away (no Choose step).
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


## The draft's left panel: the categories as rows (the open one lit, "N remaining" at the right, a finished
## one faded with a tick) and, at the foot, the drafted cards as gems. A row opens its category
## (draft_category). P9 (owner, 6 Dec 2026): the basic unit is not listed (Change is on Your Deck).
func category_tabs(dr: Dictionary) -> CategoryList:
	var panel := CategoryList.new()
	var labels: Dictionary = dr.get("labels", {})
	var left: Dictionary = dr.get("left", {})
	var quota: Dictionary = dr.get("quota", {})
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
	# Owner, 8 Dec 2026: the basic unit and the bonus card moved from this foot (O24) to the centre (confirm_pane).
	return panel


## A column of the left panel's draft tools: its small caps caption over what it holds (O24).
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


## The draft's right panel: the dial, both players' progress (P6: no score numbers before the first game),
## then your draft so far as small card fronts (P5, owner 6 Dec 2026: the deck builder's grid, one tile per
## copy, Main / Extra deck; hovering a tile floats its rules back beside the panel; right-click inspects).
func _draft_side(frame: Vector2, dr: Dictionary) -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var sp := ov.series_panel(false, 12, false)
	sp.make_compact()   # owner, 8 Dec 2026: a smaller dial and player rows leave the draft's cards more room
	if String(view.get("mode", "")) == "campaign":
		# The campaign's draft is the player's alone: no series dial, no opponent (only Your draft).
		for n in [sp.dial, sp.box.find_child("Caption", false, false)] + sp.players:
			if n != null:
				(n as Control).visible = false
	ov.overlay_box.add_child(sp)
	ov.place_right(sp, frame)
	sp.players[0].set_status("Confirming…" if bool(dr.get("complete", false)) else "Drafting…", "loader")
	var od: Dictionary = dr.get("opponent", {})
	var opp: SeriesPlayerRow = sp.players[1]
	if bool(view["deck_ready"][1 - p]):
		opp.set_status("Deck ready", "circle-check", Gilt.GOOD, "ReadyTick")
	elif Series.view_deck_mode(view, 1 - p) != "draft":
		opp.set_status("Choosing a deck…", "loader")   # a mixed lobby: the opponent brings a deck
	elif bool(od.get("complete", false)):
		opp.set_status("Confirming…", "loader")
	elif not od.is_empty():
		opp.set_status("Drafting · %d of %d" % [int(od.get("step", 0)), int(od.get("total", 0))], "loader")
	else:
		opp.set_status("Drafting…", "loader")
	# Owner, 8 Dec 2026: once complete too, the drafted deck stays here (DR1 had moved it to the centre), the
	# composition behind the chart button.
	var sec := GiltSection.new("Your draft", 13)
	sec.name = "SectionYourDraft"
	sp.add_item(sec)
	# The deck builder's chart button (owner, 7 Dec 2026): shows and hides the draft's composition over the cards.
	var stack := Control.new()
	stack.name = "DraftStack"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.clip_contents = true
	var chart_btn := DeckBuilder.ChartButton.new()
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
	gilt_scrollbar(sc)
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
	# Owner, 10 Dec 2026: the campaign's opening draft (a dozen cards) shows them larger, CAMPAIGN_DRAFT_COLS to a row.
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


## Owner, 9 Dec 2026: Your draft (and its charts when shown) with the basic unit picked on the inline picker.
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
	# Owner, 9 Dec 2026, batch 4: inline above the draft's cards in the same scroll (no longer a panel over them).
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


## DR1 (owner, 7 Dec 2026): the drafted deck's composition (DeckCompositionCharts: cost, types, races,
## categories) for the series panel of Your Deck: every copy of draft view `dr` (draft_counts).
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


## The floating rules back of a hovered "Your draft" card draws above the page's panels.
const PREVIEW_Z := 5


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


## The open category's offer in the "Choose your spoils" layout: the three cards (hover flips them to their
## rules). P8 (owner, 6 Dec 2026): a click on a card claims it (SpoilsOffer.card_claimed); no Claim button.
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
		(w as CardWidget).hover_cue = "draft_hover"   # M batch: the owner's draft-only hover take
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


## Draft bonus card (owner, 24 Nov 2026): the optional Fusion Configuration or Rune Stone as a spoils offer.
## P10 (owner, 6 Dec 2026): opened from Your Deck (its bonus slot); a click on a card adds it (draft_bonus),
## Back returns to Your Deck without one.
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


## Owner, 9 Dec 2026: the basic unit's card place under the inline picker: an empty dashed card slot (the picker's
## card size) that the chosen Type and Race's card fills (hover flips it, right-click inspects it), its drop
## shadow subtle (SlotHolder).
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


## The chosen basic unit's holder in its slot: the picker's GlowHolder with a subtle drop shadow (owner, 9 Dec
## 2026: SLOT_SHADOW*, the picker's was too heavy there).
class SlotHolder extends BasicUnitPicker.GlowHolder:
	func _draw() -> void:
		var r := card_rect()
		var rad := GiltCardFace.radius_for(minf(r.size.x, r.size.y))
		GiltDraw.shadow(self, r, DeckSelectView.SLOT_SHADOW, DeckSelectView.SLOT_SHADOW_BLUR, DeckSelectView.SLOT_SHADOW_DY, rad)


## Once every card is drafted (owner, 9 Dec 2026): the basic unit picker inline (the Type and Race rows; no
## before / after, no Back or Choose), the card slot the chosen basic unit fills, the bonus card's column beside
## it when the mode offers one, and Confirm deck, held until a Type and a Race make a basic unit; it sends that
## basic unit (draft_basic) and locks the deck in (draft_confirm). Clicking another Type or Race changes it.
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
	# Owner, 9 Dec 2026: no card count on the button.
	var confirm := GiltButton.new("Confirm deck", "primary")
	confirm.name = "ConfirmSelections"
	EnterKey.flag(confirm)   # owner, 14 Dec 2026 (#21): Enter confirms the drafted deck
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


## Draft bonus card (owner, 24 Nov 2026): an optional Fusion Configuration or Rune Stone, beside the basic unit
## once the draft is done. Not taken: an empty card slot with a plus and Add (both open the bonus offer, P10);
## taken: the card and Remove (only the bonus copy goes; a drafted copy stays). Null when the host offers none.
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


## Opens the bonus card offer (P10: from Your Deck only).
func _open_bonus() -> void:
	_draft_view = "bonus"
	if ov != null:
		ov.refresh()


## Kept for callers of the old pickers (they are pages now): nothing to close.
func _close_picker() -> void:
	pass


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
		# A card-shaped slot: every card's corner (owner, 6 Dec 2026: cards rounded everywhere).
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

	func add_section(title: String) -> void:
		var gap := Control.new()
		gap.custom_minimum_size.y = 10
		add_item(gap)
		add_item(GiltSection.new(title, 13))

	## O24: puts `c` at the panel's foot in place of the DRAFTED wallet (the draft is done).
	func set_foot(c: Control) -> void:
		_foot.visible = false
		_box.add_child(c)

	## The row of category `key` (null when absent).
	func tab(key: String) -> Control:
		return _rows.get(key, null)

	## The drafted cards so far: `step` of `total` gems lit, spread across the wallet's width (P4).
	## Owner, 9 Dec 2026: bigger gems; a short draft (the campaign's 4 picks) gets DRAFT_PIP_MAX, a long one
	## shrinks them to keep clear gaps across the wallet.
	func set_progress(step: int, total: int) -> void:
		var w := 246.0
		var px := clampf(((w + 5.0) / maxf(1.0, float(total)) - 5.0) * 0.8, 5.0, DRAFT_PIP_MAX)
		_pips = SpreadPips.new(total, step, px, 5.0)
		_pips.name = "DraftPips"
		_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(_foot as Wallet).body.add_child(_pips)


## P4 (owner, 6 Dec 2026): GiltPips whose gems spread evenly across the whole width they are given (the first
## at the left edge, the last at the right); never narrower than the gems `gap` apart.
class SpreadPips extends GiltPips:
	## Distance between two gems' centres at the current width.
	func step() -> float:
		if count <= 1:
			return 0.0
		return maxf(pip_px + gap, (size.x - pip_px) / float(count - 1))

	func _draw() -> void:
		var y := size.y / 2.0
		var dark := Color("2a221a")
		var st := step()
		for i in count:
			var c := Vector2(pip_px / 2.0 + i * st, y)
			if count == 1:
				c.x = size.x / 2.0
			if i < filled:
				GiltDraw.diamond(self, c, pip_px)
			else:
				GiltDraw.diamond(self, c, pip_px, pip_px, 1.0, [dark, dark, dark], Gilt.GOLD_D)


## A category row of the draft's left list: RewardRow's look with, at the right, how many cards are left to
## draft as a short italic label ("2 remaining"; P3, owner 6 Dec 2026, in place of gems). A finished row
## shows a tick there instead (category_tabs adds it).
class CategoryRow extends RewardRow:
	var remaining_label: Label

	func _init(cat: String, title: String, n_left: int, pal: Array) -> void:
		super("cat_" + cat, title, String(CategoryBanner.ICON.get(cat, "layers")), 0, pal, 56.0)
		icon_tex = CardIcons.category(cat)   # the category's own icon (owner, 8 Dec 2026)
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


## The locked-in wait of a drafted deck: the series panel with the wait (no scores, P6) and, P18 (owner,
## 6 Dec 2026), the whole deck filling the rest of the page: the Main deck and Extra deck groups with the cards
## as large as fits the space.
func _draft_wait() -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var frame := ov.overlay.frame_size()
	var box := ov.overlay_box
	var sp := ov.series_panel(false, 20, false)
	sp.make_compact()   # owner, 10 Dec 2026: the draft's pages take the smaller dial and player rows
	box.add_child(sp)
	ov.place_right(sp, frame)
	_set_deck_status(sp.players[0], p, true)
	_set_deck_status(sp.players[1], 1 - p, false)
	var games := sp.add_section("Rules")
	for r in mode_rules():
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
	# One card per copy, as every deck view (O12, owner 7 Dec 2026).
	var groups := GameSeriesOverlay.copy_entries(deck)
	var is_extra := func(g): return DeckStore.is_extra(int(g.get("id", -1)))
	var sizes := wait_group_sizes(groups, is_extra)
	var area := Vector2(c.size.x - SCROLL_ROOM, c.size.y - head.get_combined_minimum_size().y - WAIT_HEAD_GAP - 16.0)
	var card := GameSeriesOverlay.fit_card_size(sizes, area, GiltCardFace.ASPECT, WAIT_CARD_MAX,
		sizes.size() * WAIT_SECTION_H + maxi(0, sizes.size() - 1) * GameSeriesOverlay.SECTION_GAP, false)
	var grid := ov.deck_sections(groups, card, func(g): return GameRewardPanels.card_view(g["card"], g["upgrades"]), is_extra,
		true, false)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(grid)
	# Owner, 9 Dec 2026, batch 4: the deck reveals card by card when the wait first shows (CardReveal); the later
	# re-renders of the same wait (the opponent locking in) keep it still, unless one lands mid-reveal.
	var key := "%s|%d" % [String(view.get("save_id", "")), int(view.get("game_no", 0))]
	var now := Time.get_ticks_msec()
	if key != _wait_reveal_key or now < _wait_reveal_until:
		var fresh := key != _wait_reveal_key
		_wait_reveal_key = key
		var cards := grid.find_children("*", "CardWidget", true, false)
		if CardReveal.play(grid, cards, Vector2.INF, fresh) and fresh:
			_wait_reveal_until = now + int(CardReveal.total_for(cards.size()) * 1000.0)


## The locked-in wait whose deck last revealed (save id | game number), and until when (ticks, ms) that reveal runs.
var _wait_reveal_key := ""
var _wait_reveal_until := 0


## Owner D2 (7 Dec 2026, third list: "Waiting for opponent should show how many they've drafted"): the wait
## plate's row of the opponent's drafted cards, `step` of `total` gems lit (the left list's DRAFTED pips; no
## count in words: show, don't tell), from the series view's draft.opponent (every seat's view carries it, the
## online guest's too). Null when the view holds no opponent progress.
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


## The width (px) the wait plate gives the opponent's draft pips (the series panel less its and the plate's
## padding).
const WAIT_PIPS_W := 240.0


## Gap under the wait's title and the height of a group header with its gap to the cards (px).
const WAIT_HEAD_GAP := 18
const WAIT_SECTION_H := 28.0


## P18: the wait's deck area: from the page's left margin to the series panel, under the top bar.
static func wait_rect(frame: Vector2) -> Rect2:
	var top := 112.0
	return Rect2(48.0, top, frame.x - 48.0 - 340.0 - 32.0 - 48.0, frame.y - top - 48.0)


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


## J30: the number of drafted cards per draft category (Fusion, Arcane and Spirit count as Extra).
static func drafted_counts(picked: Array) -> Dictionary:
	var out := {}
	for c in picked:
		var cat := String(c.get("category", ""))
		if cat in Series.EXTRA_CATEGORIES:
			cat = "extra"
		out[cat] = int(out.get(cat, 0)) + 1
	return out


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


# ---------------------------------------------------------------- M2: in-place draft updates
## Signature of what the draft screen shows apart from the opponent's progress, as last built by _draft;
## 0 when the draft is not what is shown.
var _draft_rest_sig: int = 0


## M2: signature of the current view's draft screen without the opponent's progress: the series view (no
## match) with the draft's `opponent` entry and the opponent's ready flag left out, plus the open tab, the
## open deck tile, a held deck and the centre's mode. 0 when the view has no draft.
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
	return hash([vv, ov.deck_open, tab, held, _draft_view])


## M2: when the only change since the draft was built is the opponent's progress, returns true so the
## offer cards (and a hover on one) are kept; the opponent's status line updates in place.
func update_in_place() -> bool:
	var gs := ov.gs
	if _draft_rest_sig == 0 or not gs.view.has("draft") or bool(gs.view["deck_ready"][gs.me()]):
		return false
	if draft_rest_sig() != _draft_rest_sig:
		return false
	var sp := ov.overlay_box.find_child("SeriesPanel", true, false) as SeriesPanel
	if sp != null and sp.players.size() == 2:
		var p := gs.me()
		var od: Dictionary = gs.view["draft"].get("opponent", {})
		var opp: SeriesPlayerRow = sp.players[1]
		if bool(gs.view["deck_ready"][1 - p]):
			opp.set_status("Deck ready", "circle-check", Gilt.GOOD, "ReadyTick")
		elif Series.view_deck_mode(gs.view, 1 - p) != "draft":
			opp.set_status("Choosing a deck…", "loader")
		elif bool(od.get("complete", false)):
			opp.set_status("Confirming…", "loader")
		elif not od.is_empty():
			opp.set_status("Drafting · %d of %d" % [int(od.get("step", 0)), int(od.get("total", 0))], "loader")
	ov.mark_rendered()
	return true
