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
## Deck page: the tiles' gap (B33: as the Decks page).
const TILE_GAP := DeckListScreen.TILE_GAP
## The deck tile chosen on this screen (its id "s0" / "c1"), its command and name; READY sends it.
var _sel_key := ""
var _sel_cmd: Dictionary = {}
var _sel_name := ""
## Deck tiles of the shown list by id.
var _tiles: Dictionary = {}
var _ready_button: GiltButton
## J24 (owner, 22 Oct): in a bot series with "Choose the bot's deck" on, choosing your deck does not start
## the game. It is held here while a second deck screen picks the bot's; then the bot's deck is locked in
## (LocalHost "bot_deck") and yours right after it. {} while not choosing the bot's deck.
var held: Dictionary = {}
## Name of the held deck (shown on the bot screen).
var held_name: String = ""


func _init(overlay: GameSeriesOverlay) -> void:
	ov = overlay


## Fills the page: the deck choice, for this player or (J24) for the bot.
func render() -> void:
	_tiles.clear()
	var view := ov.gs.view
	var p := ov.gs.me()
	if bool(view["deck_ready"][p]) or not choosing_for_bot(view, p):
		held.clear()
	_deck_page()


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
	var w := GameSeriesOverlay.wide_room(frame)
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
	UIStyle.apply_thin_scrollbar(area)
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
	set_deck_status(sp.players[0], p, true)
	set_deck_status(sp.players[1], 1 - p, false)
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
func set_deck_status(row: SeriesPlayerRow, seat: int, mine: bool) -> void:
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
	t.list_requested.connect(func(): ov.deck_modal.show_list(cards, title, "Deck · %d" % cards.size()))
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
