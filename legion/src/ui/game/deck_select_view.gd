class_name DeckSelectView
extends RefCounted
## The deck stage of a series (UI redesign "Gilt", owner 5 Dec 2026), rendered into the series page:
## - "Choose your deck" (deck-select.png): the Custom / Structure segment tabs (a source the game lacks is
##   omitted), the deck tiles (two columns, scrolling), "THE SERIES" panel with the dial, both players'
##   live status, the mode's rules and READY. Choose deck selects a tile; READY locks it in (the same
##   commands as before: pick_starter / custom_deck). Locked in, the page waits for the opponent.
## - J24: in a bot series with "Choose the bot's deck" on, your choice is held while a second screen
##   chooses the bot's deck (Back / Esc returns).
## - The pre-series draft: the categories as a rewards-style list at the left (picks left as diamonds,
##   the basic unit, the bonus card), each offer in the "Choose your spoils" layout in the centre, your
##   draft and both players' progress at the right; Change basic units in the centre; once every card
##   is drafted the bonus card offer, then the deck and Confirm.
## Renders into the overlay's content layer; sends commands through the host screen.

## Which tab is open: "structured" (Structure decks) or "custom" (saved decks); "" until the deck
## stage first renders, which then opens default_tab() (H1).
var tab: String = ""
var ov: GameSeriesOverlay
## The scrolling tile list (null when this stage shows none) and the source tabs.
var list_area: ScrollContainer
var tab_widget: SegTabs
## Pick button text of a tile on the bot screen.
const BOT_PICK_TEXT := "Choose deck"
## M batch (owner, 10 Nov): how long after a pick the next offer's reveal waits, so the pick's swish is
## heard first (s; scaled by fast animations).
const PICK_SETTLE := 0.5
## Deck page: the tile size and gaps (design 555 x 304, 22 px apart).
const TILE_H := 304.0
const TILE_GAP := 22
## J30: card size of the basic unit / bonus card in the draft-complete view.
const CONFIRM_CARD := Vector2(150, 212)
const CONFIRM_W := 300.0
## Size of a card of the drafted-deck grid.
const GRID_CARD := Vector2(104, 147)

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
## The draft's centre: "" (the offer / completion) or "basic" (Change basic units).
var _draft_view := ""
## The draft bonus card offer was skipped (no bonus wanted for now).
var _bonus_skipped := false
## The card chosen in the current draft offer (index), and the offer it belongs to.
var _offer_pick := 0
var _offer_pick_sig := 0
var _saved_scroll: int = 0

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
	# The tiles: two columns in a scrolling area (room for the ornaments and the chosen tile's glow).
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
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", TILE_GAP)
	grid.add_theme_constant_override("v_separation", TILE_GAP)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(grid)
	var tile_w := floorf((w - TILE_GAP) / 2.0)
	var lock_name := String(view.get("deck_name", "")) if locked else ""
	if tab == "structured":
		for i in starters.size():
			var s: Dictionary = starters[i]
			var idx: int = i
			_add_tile(grid, tile_w, "s%d" % i, String(s["name"]), String(s.get("theme", "")), s["main"], s["extra"],
				{"t": "pick_starter", "index": idx}, "", locked, lock_name)
	elif saved.is_empty():
		pad.remove_child(grid)
		grid.queue_free()
		pad.add_child(_empty_custom(area.size.y - 24.0))
	else:
		var n := 0
		for d in saved:
			var main := []
			var extra := []
			for id in d["cards"]:
				var def := CardDB.get_def(int(id))
				if def.is_empty():
					continue
				var sm := Series.card_summary(int(id))
				if CardDB.is_extra_category(def["category"]):
					extra.append(sm)
				else:
					main.append(sm)
			_add_tile(grid, tile_w, "c%d" % n, String(d["name"]), "", main, extra,
				{"t": "custom_deck", "cards": d["cards"], "name": d["name"]}, DeckStore.validate(d["cards"]), locked, lock_name)
			n += 1
	_series_side(frame, locked)


## The right panel of the deck page: dial, players (live status), the mode's rules, READY (or the wait).
func _series_side(frame: Vector2, locked: bool) -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var sp := ov.series_panel(true, 22)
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
			sp.add_bottom(see)
		return
	_ready_button = GiltButton.new("Ready", "primary")
	_ready_button.name = "ReadyButton"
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
		row.set_status("Choosing a deck…" if String(view.get("deck_mode", "starter")) == "starter" else "Drafting…", "loader")


## The rules of this series as [icon, line], from the mode configuration and the game's constants (real
## data only): starting HP, AP and draw per turn, who chooses who goes first, the reward picks.
static func mode_rules() -> Array:
	var cfg = Series.load_mode_config()
	var hp := int(cfg.get("start_hp", GameCore.START_HP)) if cfg is Dictionary else GameCore.START_HP
	var picks := int(cfg.get("rewards_per_game", 4)) if cfg is Dictionary else 4
	return [
		["heart", "Both players start at %d HP" % hp],
		["gem", "%d AP each turn, unspent AP is lost" % GameCore.BASE_AP],
		["layers", "Draw %d cards every turn" % GameCore.BASE_DRAW],
		["crown", "The loser of a game picks who goes first"],
		["gift", "%d reward picks after each game" % picks],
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


func _add_tile(grid: GridContainer, tile_w: float, id: String, title: String, theme: String, main: Array, extra: Array,
		cmd: Dictionary, blocked: String, locked: bool, lock_name: String) -> void:
	var is_locked_deck := locked and title == lock_name
	var t := DeckTile.new({"title": title, "theme": theme, "main": main, "extra": extra, "btn_text": "Choose deck",
		"blocked": blocked, "selected": is_locked_deck or (not locked and id == _sel_key)})
	t.name = "Deck_" + id
	t.custom_minimum_size = Vector2(tile_w, TILE_H)
	t.locked = locked and not is_locked_deck
	t.picked.connect(func(): _select_tile(id, cmd, title))
	t.chosen.connect(func(): choose(cmd, title))
	t.toggled.connect(func(): ov.show_deck_list(main + extra, title, "%d main · %d extra" % [main.size(), extra.size()] if not extra.is_empty() else "%d cards" % main.size()))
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
	var complete := bool(dr.get("complete", false))
	if _draft_view == "basic":
		_draft_basic(centre, dr)
		return
	if complete:
		_offer_sig = 0
		var opts: Array = dr.get("bonus_options", [])
		if not opts.is_empty() and int(dr.get("bonus", -1)) == -1 and not _bonus_skipped:
			_bonus_offer(centre, opts)
		else:
			centre.add_child(ov.page_header("Series draft", "Your deck", 34, false))
			var pane := confirm_pane(dr)
			pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
			centre.add_child(pane)
		return
	_draft_offer(centre, dr)


## The draft's left panel: the categories as rows (the open one lit, picks left as diamonds, a finished one
## faded with a tick), the basic unit (BASIC UNITS) and, at the foot, the drafted cards as pips. A row
## opens its category (draft_category); the basic unit opens Change basic units in the centre.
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
		var row := RewardRow.new("cat_" + key, title, String(CategoryBanner.ICON.get(key, "layers")), n_left, pal, 56.0)
		row.name = "Cat_" + key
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
	var b: Dictionary = dr.get("basic", {})
	if not b.is_empty() and int(dr.get("basic_copies", 0)) > 0:
		panel.add_section("Basic units")
		var brow := RewardRow.new("basic", "%s %s" % [String(b.get("type", "")), String(b.get("race", ""))], "refresh-cw", int(dr["basic_copies"]),
			[Color.BLACK, Color.BLACK, Gilt.type_color(String(b.get("type", ""))), Gilt.IVORY], 56.0)
		brow.name = "BasicChip"
		brow.selected = _draft_view == "basic"
		brow.pressed.connect(func():
			_draft_view = "basic"
			if ov != null:
				ov.refresh())
		panel.add_item(brow)
	panel.set_progress(int(dr.get("step", 0)), int(dr.get("total", 0)))
	return panel


## The draft's right panel: the dial, both players' progress, then your draft so far.
func _draft_side(frame: Vector2, dr: Dictionary) -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var sp := ov.series_panel(false, 20)
	ov.overlay_box.add_child(sp)
	ov.place_right(sp, frame)
	sp.players[0].set_status("Confirming…" if bool(dr.get("complete", false)) else "Drafting…", "loader")
	var od: Dictionary = dr.get("opponent", {})
	var opp: SeriesPlayerRow = sp.players[1]
	if bool(view["deck_ready"][1 - p]):
		opp.set_status("Deck ready", "circle-check", Gilt.GOOD, "ReadyTick")
	elif bool(od.get("complete", false)):
		opp.set_status("Confirming…", "loader")
	elif not od.is_empty():
		opp.set_status("Drafting · %d of %d" % [int(od.get("step", 0)), int(od.get("total", 0))], "loader")
	else:
		opp.set_status("Drafting…", "loader")
	var list := sp.add_section("Your draft")
	list.add_theme_constant_override("separation", 6)
	for c in dr.get("picked", []):
		list.add_child(_draft_line(String(c.get("name", "")), String(c.get("category", ""))))
	var b: Dictionary = dr.get("basic", {})
	if not b.is_empty() and int(dr.get("basic_copies", 0)) > 0:
		list.add_child(_draft_line("%s ×%d" % [String(b["name"]), int(dr["basic_copies"])], "basic_unit"))
	var bonus := int(dr.get("bonus", -1))
	if bonus != -1 and CardDB.has(bonus):
		list.add_child(_draft_line(String(CardDB.get_def(bonus)["name"]), String(CardDB.get_def(bonus)["category"])))


## One line of "YOUR DRAFT": a diamond in the card's category colour and its name.
static func _draft_line(nm: String, cat: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := GiltDiamond.new(8.0)
	d.modulate = Gilt.category_color(cat).lerp(Color.WHITE, 0.15)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(d)
	var l := Gilt.body(nm, 15, Gilt.PARCH)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


## "Choose a Unit", "Choose an Extra Deck card": the draft offer's title for category label `label`.
static func offer_title(label: String) -> String:
	if label.to_lower().begins_with("extra"):
		return "Choose an Extra Deck card"
	return ("Choose an %s" if label.substr(0, 1).to_lower() in ["a", "e", "i", "o"] else "Choose a %s") % label


## The open category's offer in the "Choose your spoils" layout: the three cards (hover flips them), the
## chosen one raised and lit, its kind line, and Claim <card>. A double click claims at once.
func _draft_offer(centre: VBoxContainer, dr: Dictionary) -> void:
	var gs := ov.gs
	centre.add_child(ov.page_header("Series draft", offer_title(String(dr.get("category_label", "Card"))), 36, false))
	var sig := offer_sig(dr)
	var fresh := sig != _offer_sig
	_offer_sig = sig
	if _offer_pick_sig != sig:
		_offer_pick_sig = sig
		_offer_pick = 0
	var views: Array = (dr.get("offer", []) as Array).map(func(c): return MatchView.summary_view(c))
	var offer := SpoilsOffer.new(views, mini(_offer_pick, views.size() - 1))
	offer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offer.custom_minimum_size.y = 380.0
	centre.add_child(offer)
	for w in offer.cards:
		(w as CardWidget).hover_cue = "draft_hover"   # M batch: the owner's draft-only hover take
		(w as CardWidget).right_pressed.connect(gs.inspect.inspect_widget)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	centre.add_child(foot)
	var claim := GiltButton.new("", "primary")
	claim.name = "ClaimCard"
	claim.height = 60.0
	claim.set_meta(Sfx.BUTTON_META, "none")
	foot.add_child(claim)
	var sync := func(i: int):
		claim.text = "Claim %s" % String(views[i]["name"]) if i >= 0 and i < views.size() else "Claim"
		claim.disabled = i < 0
	sync.call(offer.selected)
	offer.selection_changed.connect(func(i: int):
		_offer_pick = i
		sync.call(i))
	var take := func(i: int):
		if i < 0 or i >= views.size():
			return
		Sfx.play("draft_pick")
		_pick_ms = Time.get_ticks_msec()
		_offer_pick = 0
		gs.send({"t": "draft_pick", "index": i})
	claim.pressed.connect(func(): take.call(offer.selected))
	offer.activated.connect(func(i: int): take.call(i))
	var bottom := Control.new()
	bottom.custom_minimum_size.y = 8
	centre.add_child(bottom)
	if fresh:
		_reveal_when_laid_out(offer)


func _reveal_when_laid_out(offer: SpoilsOffer) -> void:
	if not offer.is_inside_tree():
		return
	var wait := pick_settle_delay(Time.get_ticks_msec() - _pick_ms)
	offer.get_tree().process_frame.connect(func():
		if is_instance_valid(offer):
			offer.reveal(wait), CONNECT_ONE_SHOT)


## Draft bonus card (owner, 24 Nov 2026): once every card is drafted, the optional Fusion Configuration or
## Rune Stone as a spoils offer: Claim adds it (draft_bonus), Skip goes on without it.
func _bonus_offer(centre: VBoxContainer, opts: Array) -> void:
	var gs := ov.gs
	centre.add_child(ov.page_header("Draft complete", "Bonus card", 36, false))
	var ids := opts.filter(func(id): return CardDB.has(int(id)))
	var views: Array = ids.map(func(id): return MatchView.summary_view(Series.card_summary(int(id))))
	var offer := SpoilsOffer.new(views, 0)
	offer.name = "BonusOffer"
	offer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offer.custom_minimum_size.y = 380.0
	centre.add_child(offer)
	for i in offer.cards.size():
		(offer.cards[i] as CardWidget).name = "BonusOption_%d" % int(ids[i])
		(offer.cards[i] as CardWidget).right_pressed.connect(gs.inspect.inspect_widget)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	centre.add_child(foot)
	var skip := GiltButton.new("Skip", "secondary", "skip-forward")
	skip.name = "SkipBonus"
	skip.pressed.connect(func():
		_bonus_skipped = true
		ov.refresh())
	foot.add_child(skip)
	var claim := GiltButton.new("", "primary")
	claim.name = "ClaimBonus"
	claim.height = 60.0
	claim.text = "Claim %s" % String(views[0]["name"]) if not views.is_empty() else "Claim"
	foot.add_child(claim)
	offer.selection_changed.connect(func(i: int): claim.text = "Claim %s" % String(views[i]["name"]))
	var take := func(i: int):
		if i < 0 or i >= ids.size():
			return
		Sfx.play("draft_pick")
		gs.send({"t": "draft_bonus", "card_id": int(ids[i])})
	claim.pressed.connect(func(): take.call(offer.selected))
	offer.activated.connect(func(i: int): take.call(i))


## Change basic units during the draft (free): the Type x Race tiles and the now / after cards; Back
## returns to the offer, Change sends draft_basic.
func _draft_basic(centre: VBoxContainer, dr: Dictionary) -> void:
	var gs := ov.gs
	centre.add_child(ov.page_header("Series draft", "Change basic units", 34, false))
	var cur: Dictionary = dr.get("basic", {})
	var picker := BasicUnitPicker.new(dr.get("basic_types", []), dr.get("basic_races", []), dr.get("basic_options", []),
		String(cur.get("type", "")), String(cur.get("race", "")))
	picker.copies = int(dr.get("basic_copies", 0))
	centre.add_child(picker)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	centre.add_child(foot)
	var back := GiltButton.new("Back", "secondary", "chevron-left")
	back.name = "BasicBack"
	back.pressed.connect(func():
		_draft_view = ""
		ov.refresh())
	foot.add_child(back)
	var ok := GiltButton.new("Change", "primary")
	ok.name = "BasicChange"
	ok.height = 54.0
	ok.pad_x = 110.0
	foot.add_child(ok)
	var sync := func():
		var c: Dictionary = picker.chosen()
		ok.disabled = c.is_empty() or (picker.type == String(cur.get("type", "")) and picker.race == String(cur.get("race", "")))
	sync.call()
	picker.changed.connect(func(_t, _r): sync.call())
	ok.pressed.connect(func():
		_draft_view = ""
		gs.send({"t": "draft_basic", "basic_type": picker.type, "basic_race": picker.race}))


## J30: once every card is drafted (and the bonus offer answered): the drafted deck as cards beside the
## basic unit (Change basic units) and the bonus card (bonus_column), and Confirm deck (draft_confirm),
## which locks the deck in.
func confirm_pane(dr: Dictionary) -> Control:
	var gs: GameScreen = ov.gs if ov != null else null
	var root := VBoxContainer.new()
	root.name = "DraftComplete"
	root.add_theme_constant_override("separation", 14)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)
	var cards: Array = (dr.get("picked", []) as Array).duplicate()
	var groups := []
	var at := {}
	for c in cards:
		var id := int(c.get("id", -1))
		if at.has(id):
			groups[at[id]]["count"] += 1
		else:
			at[id] = groups.size()
			groups.append({"card": c, "count": 1})
	var counts := drafted_counts(cards)
	var chips := HFlowContainer.new()
	chips.name = "DraftedCounts"
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	var labels: Dictionary = dr.get("labels", {})
	for cat in dr.get("categories", []):
		var tag := GiltTag.new("%d %s" % [int(counts.get(cat, 0)), String(labels.get(cat, String(cat).capitalize()))],
			String(CategoryBanner.ICON.get(String(cat), "layers")), CategoryBanner.ICON_COL.get(String(cat), Gilt.GOLD))
		chips.add_child(tag)
	if ov != null:
		var grid := ov.card_grid(groups, GRID_CARD, func(g): return MatchView.summary_view(g["card"]))
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(grid)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(side)
	var b: Dictionary = dr.get("basic", {})
	var copies := int(dr.get("basic_copies", 0))
	if not b.is_empty() and copies > 0:
		var bcol := VBoxContainer.new()
		bcol.add_theme_constant_override("separation", 8)
		side.add_child(bcol)
		var cw := CardWidget.new().setup(MatchView.summary_view(b), "big")
		cw.name = "BasicCard"
		GameUi.resize_card(cw, CONFIRM_CARD)
		cw.flip_on_hover = true
		cw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if gs != null:
			cw.right_pressed.connect(gs.inspect.inspect_widget)
		bcol.add_child(cw)
		var cp := GiltPips.new(copies, copies, 8.0, 5.0)
		cp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bcol.add_child(cp)
		var change := GiltButton.new("Change", "secondary", "refresh-cw")
		change.name = "ChangeBasicComplete"
		change.height = 40.0
		change.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		change.pressed.connect(func():
			_draft_view = "basic"
			if ov != null:
				ov.refresh())
		bcol.add_child(change)
	var bonus := bonus_column(dr)
	if bonus != null:
		side.add_child(bonus)
	root.add_child(chips)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(foot)
	var total := int(dr.get("total", 0)) + copies + (1 if int(dr.get("bonus", -1)) != -1 else 0)
	var confirm := GiltButton.new("Confirm deck · %d" % total, "primary")
	confirm.name = "ConfirmSelections"
	confirm.custom_minimum_size.x = maxf(confirm.custom_minimum_size.x, CONFIRM_W)
	confirm.set_meta(Sfx.BUTTON_META, "confirm")
	confirm.pressed.connect(func():
		if gs != null:
			gs.send({"t": "draft_confirm"}))
	foot.add_child(confirm)
	return root


## Draft bonus card (owner, 24 Nov 2026): an optional Fusion Configuration or Rune Stone. Not taken: an
## empty card slot with a plus and "Add bonus card" (both open the bonus offer); taken: the card and Remove
## (only the bonus copy goes; a drafted copy stays). Null when the host offers none.
func bonus_column(dr: Dictionary) -> Control:
	var opts: Array = dr.get("bonus_options", [])
	if opts.is_empty():
		return null
	var gs: GameScreen = ov.gs if ov != null else null
	var bonus := int(dr.get("bonus", -1))
	var col := VBoxContainer.new()
	col.name = "DraftBonus"
	col.add_theme_constant_override("separation", 8)
	var btn: GiltButton
	if bonus != -1 and CardDB.has(bonus):
		var cw := CardWidget.new().setup(MatchView.summary_view(Series.card_summary(bonus)), "big")
		cw.name = "BonusCard"
		GameUi.resize_card(cw, CONFIRM_CARD)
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
		slot.custom_minimum_size = CONFIRM_CARD
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.pressed.connect(_open_bonus)
		col.add_child(slot)
		btn = GiltButton.new("Add bonus card", "secondary", "plus")
		btn.name = "AddBonus"
		btn.pressed.connect(_open_bonus)
	btn.height = 40.0
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(btn)
	return col


## Opens the bonus card offer again (after a Skip).
func _open_bonus() -> void:
	_bonus_skipped = false
	if ov != null:
		ov.refresh()


## Kept for callers of the old pickers (they are pages now): nothing to close.
func _close_picker() -> void:
	pass


## The empty bonus slot: a dashed gold card outline with a plus; clicking it opens the bonus offer.
class BonusSlot extends Control:
	signal pressed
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
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.55 if not _hover else 0.4), Color.TRANSPARENT, 6.0)
		var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for i in 4:
			draw_dashed_line(pts[i], pts[i + 1], col, 1.0, 6.0, true)
		var c := size / 2.0
		draw_circle(c, 20.0, Color(Gilt.GOLD, 0.1 if not _hover else 0.18), true, -1.0, true)
		draw_arc(c, 20.0, 0.0, TAU, 40, col, 1.0, true)
		draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), col, 1.6, true)
		draw_line(c + Vector2(0, -8), c + Vector2(0, 8), col, 1.6, true)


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

	## The row of category `key` (null when absent).
	func tab(key: String) -> Control:
		return _rows.get(key, null)

	## The drafted cards so far: `step` of `total` pips lit.
	func set_progress(step: int, total: int) -> void:
		var w := 246.0
		var px := clampf((w + 5.0) / maxf(1.0, float(total)) - 5.0, 5.0, 11.0)
		_pips = GiltPips.new(total, step, px, 5.0)
		_pips.name = "DraftPips"
		(_foot as Wallet).body.add_child(_pips)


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


## The locked-in wait of a drafted deck: the deck as cards and the series panel with the wait.
func _draft_wait() -> void:
	var gs := ov.gs
	var view := gs.view
	var p := gs.me()
	var frame := ov.overlay.frame_size()
	var box := ov.overlay_box
	var sp := ov.series_panel(false, 20)
	box.add_child(sp)
	ov.place_right(sp, frame)
	_set_deck_status(sp.players[0], p, true)
	_set_deck_status(sp.players[1], 1 - p, false)
	var games := sp.add_section("Rules")
	for r in mode_rules():
		games.add_child(SeriesPanel.rule_item(String(r[0]), String(r[1])))
	var opp_ready: bool = bool(view["deck_ready"][1 - p])
	var wp := WaitPlate.new("Deck locked in", "You will play your drafted deck.\n%s" % ("Starting soon…" if opp_ready else "Waiting for your opponent…"), [])
	sp.add_bottom(wp)
	var c := ov.centre_rect(frame, 112.0)
	c.position.x = 48.0
	c.size.x = frame.x - 48.0 - 340.0 - 32.0 - 48.0
	var centre := VBoxContainer.new()
	centre.name = "DraftWait"
	centre.position = c.position
	centre.size = c.size
	centre.add_theme_constant_override("separation", 18)
	box.add_child(centre)
	centre.add_child(ov.page_header("Series draft", "Your deck", 34, false))
	var deck: Array = view.get("deck", [])
	var groups := GameRewardPanels.deck_groups(deck, true)
	var grid := ov.card_grid(groups, Vector2(116, 164), func(g): return GameRewardPanels.card_view(g["card"], g["upgrades"]))
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(grid)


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
	return hash([vv, ov.deck_open, tab, held, _draft_view, _bonus_skipped])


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
		elif bool(od.get("complete", false)):
			opp.set_status("Confirming…", "loader")
		elif not od.is_empty():
			opp.set_status("Drafting · %d of %d" % [int(od.get("step", 0)), int(od.get("total", 0))], "loader")
	ov.mark_rendered()
	return true
