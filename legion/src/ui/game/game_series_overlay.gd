class_name GameSeriesOverlay
extends RefCounted
## The series screens of the match screen: everything between and around the games of a series (UI
## redesign "Gilt", owner 5 Dec 2026; design/ui-redesign-2026-12-05.md). It decides which series screen
## shows over or instead of the field and renders it from the screen's series view; choices go back as
## the usual commands through the screen (GameScreen.send).
##
## - Full-screen pages (SeriesPage "page", GiltBackdrop("page")): the deck choice and the pre-series draft
##   (DeckSelectView, DraftView), the rewards between games (GameRewardPanels; owner ruling: a full page, no longer a
##   modal over the field).
## - Gilt modals over the dimmed field (SeriesPage "modal"): who goes first in the next game, and the
##   series result.
## - The "View deck" modal (SeriesDeckModal) and the network pause veil (SeriesPauseVeil).
## Spectators see the same screens read-only (their progress only; nothing is ever sent).

## Modal widths: who goes first, the series result, a spectator's wait.
const FIRST_W := 620.0
const OVER_W := 660.0
## The series result's buttons (#18, owner 14 Dec 2026): each button's width and the gap between them (the campaign end
## page's, CampaignEventScreen.BUTTON_W_PAIR and BUTTON_GAP).
const OVER_BUTTON_W := CampaignEventScreen.BUTTON_W_PAIR
const OVER_BUTTON_GAP := CampaignEventScreen.BUTTON_GAP
## Extra room between the games list and the buttons (the column's 16 px gap plus this: the campaign page's 22-ish).
const OVER_BUTTON_AIR := 6.0
## The series modes whose result offers Try again (#18): back to the Versus Bot page or the online lobby (LAN is vaulted).
const TRY_AGAIN_MODES := ["bot", "steam", "lan"]
const SPECTATE_W := 560.0
## The next game's waiting plate: its width and its side padding (WaitPlate: 24 px each side).
const WAIT_PLATE_W := 440.0
const WAIT_PLATE_PAD := 48.0
var gs: GameScreen
## Reward panels of the rewards stage.
var rewards: GameRewardPanels
## The deck stage: choosing a deck, and the pre-series draft with its locked-in wait.
var decks: DeckSelectView
var draft: DraftView
## The network pause and the View deck modal.
var pause: SeriesPauseVeil
var deck_modal: SeriesDeckModal

## Full-window dim under the modal look (the finished field stays out of reach; the top strip's
## buttons above it still take clicks).
var overlay_dim: ModalDim
## The series screen: a full page or a modal (SeriesPage).
var overlay: SeriesPage
## Where the current stage builds its content: the page's stage layer or the modal's column.
var overlay_box: Control

## Hash of the series view last rendered (0 forces a re-render).
var overlay_sig: int = 0
var _overlay_stage: String = ""
## M2: set by refresh() so the next render rebuilds even when only the opponent's draft progress changed.
var _force_rebuild := false
## The frame size the shown page was laid out in (_on_page_resized).
var _page_frame := Vector2.ZERO
## The post-game gem screen while it shows (null otherwise), and the payout it was opened for.
var post_game: PostGameScreen
var _post_game_key := ""
## Owner, 11 Dec 2026 (group M): the series result was closed (its round x or Esc) to read the final board; the game
## menu's Results opens it again. Local to this screen: nothing is sent, so an online opponent sees no change.
var results_closed := false
## The closing fade of the series result (overlay and dim), while it plays.
var _close_tw: Tween


func _init(screen: GameScreen) -> void:
	gs = screen
	rewards = GameRewardPanels.new(screen)
	decks = DeckSelectView.new(self)
	draft = DraftView.new(self)
	pause = SeriesPauseVeil.new(screen)
	deck_modal = SeriesDeckModal.new(screen)


# ---------------------------------------------------------------- building

## Builds the series screen host (dim + page) and the View deck host.
func build_modals() -> void:
	overlay_dim = ModalDim.new()
	overlay_dim.name = "SeriesDim"
	overlay_dim.pass_through = gs.menu.over_top_button
	overlay_dim.color = Gilt.DIM_SCRIM
	overlay_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_dim.visible = false
	overlay_dim.z_index = UiLayers.SERIES_MODAL   # J10: above every board layer of the finished game
	gs.add_child(overlay_dim)
	overlay = SeriesPage.new()
	overlay.visible = false
	overlay.z_index = UiLayers.SERIES_MODAL
	overlay.menu_pressed.connect(open_menu)
	overlay.close_pressed.connect(close_results)
	gs.add_child(overlay)
	overlay.resized.connect(_on_page_resized)
	gs.menu.hang_under(overlay.cog)   # Escape on a series page opens under the cog too
	overlay_box = overlay.content
	deck_modal.build()
	# Controls take clicks in tree order, not z order: the pause veil and the top strip's popovers (Chat,
	# Spectators), built earlier but drawn above the series screens, must also come after them in the
	# tree, or the page and its dim under them would take their clicks.
	for late in [pause.dim, gs.chat.panel, gs.spectate.panel]:
		if late != null and (late as Node).get_parent() == gs:
			gs.move_child(late, -1)


## Owner, 18 Dec 2026, #17: a page's panels are placed for the window it was rendered in, so a window that changes shape
## under an open draft, rewards or rest page left them (and the rest site's scene) at the old width, a blank band at the
## right. The page is rebuilt for the new size, once per frame however often the window moves.
func _on_page_resized() -> void:
	if not _page_stale():
		return
	await gs.get_tree().process_frame
	if is_instance_valid(gs) and gs.is_inside_tree() and _page_stale():
		refresh()


## True when a page shows laid out for another window size.
func _page_stale() -> bool:
	return overlay.visible and overlay.mode == "page" and overlay.frame_size() != _page_frame and gs.is_inside_tree()


## The series screen, its dim and the View deck host fill the window.
func place_modals() -> void:
	overlay_dim.position = Vector2.ZERO
	overlay_dim.size = gs.size
	deck_modal.layout()


## True on the stages shown as a full page (the rest are modals over the field).
static func is_page_stage(stage: String) -> bool:
	return stage == "decks" or stage == Series.STAGE_REWARDS


## J15: the series modal's full-window dim. It takes every click (the finished board stays out of reach)
## except those over the top strip's buttons, which sit above it: Controls take clicks in tree order,
## not by z_index, so the dim lets those points through itself.
class ModalDim extends ColorRect:
	## Callable(global point: Vector2) -> bool: true where a click must reach what is under the dim.
	var pass_through: Callable

	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		return not (pass_through.is_valid() and bool(pass_through.call(get_global_transform() * point)))


# ---------------------------------------------------------------- render

## Shows the screen for the current series stage (hidden during a game); re-renders only when the series
## view changed.
func render() -> void:
	var view := gs.view
	var stage: String = view.get("stage", "")
	gs.sidebar.update_scoreboard()   # L26 (also when the game-end hold releases: FxPlayer calls render)
	if stage != "game" and stage != "" and gs.fx != null and gs.fx.game_end_hold:
		return   # F03-13: held back until the victory / defeat presentation has played
	if stage == Series.STAGE_OVER and GameLeave.is_campaign(view):
		# A campaign room's end is not a series result (owner, 9 Dec 2026, batch 4: the "defeat modal" flashing after
		# Confirm deck was the finished draft drawn as a 0-0 series, a loss): the screen stays as it is while the run
		# moves on to its own pages (main.gd _watch_room: the map, the post-game gems, the Victory / Defeat page).
		return
	if stage != Series.STAGE_OVER:
		results_closed = false
	elif results_closed:
		_hide_results()   # group M: the result stays closed over the final board until the menu's Results
		return
	if rewards != null and rewards.folding() and overlay.visible:
		return   # L2: a reward take is playing; its end renders the latest view (GameRewardPanels._after)
	var sig := _view_sig()
	if sig == overlay_sig:
		return
	overlay_sig = sig
	# M2: the opponent's draft progress alone updates in place; rebuilding would free the offer cards
	# under the pointer and drop their hover.
	var forced := _force_rebuild
	_force_rebuild = false
	if not forced and stage == "decks" and overlay.visible and not gs.is_spectator() and draft.update_in_place():
		return
	rewards.park()   # Add a card's list survives the rebuild
	overlay.clear()
	if stage != Series.STAGE_REWARDS:
		rewards.drop_parked()
	if stage == "game" or stage == "":
		overlay.visible = false
		overlay_dim.visible = false
		gs.menu.raise_top_strip(gs.opening.coin_playing())   # K3: the coin flip's full-window dim raises it too
		_overlay_stage = ""
		rewards.mode = ""
		return
	var opening := not overlay.visible
	if opening:
		clear_board_interactions()
	var page := is_page_stage(stage)
	var key := stage + ("_page" if page else "")
	overlay.set_mode("page" if page else "modal")
	overlay.visible = true
	overlay_dim.visible = not page
	# Modal look: the field's top strip (Menu, Chat) stays reachable above the dim. A page has its own top
	# bar (its cog, like Esc, opens the game menu) and covers the strip.
	gs.menu.raise_top_strip(not page)
	overlay_box = overlay.content if page else overlay.modal_box
	_page_frame = overlay.frame_size()
	overlay.set_top(page_title(stage))
	overlay.show_close(stage == Series.STAGE_OVER)   # group M: the series result can be closed
	_page_tools()
	if opening or key != _overlay_stage:
		overlay.appear()
		if not gs.is_spectator():
			MasteryNotice.show_pending(gs, 0.5)   # card mastery reached in the game just played (never mid-game)
	_overlay_stage = key
	gs.hover.clear()
	if gs.is_spectator():
		_render_spectator(stage)
	else:
		match stage:
			"decks":
				if draft.owns_stage():
					draft.render()
				else:
					decks.render()
			"rewards": rewards.render()
			"first_player": _render_first()
			"over": _render_over()
	overlay.modal_width = {"first_player": FIRST_W, "over": OVER_W}.get(stage, SPECTATE_W)
	place_modals()
	overlay.place_modal()
	if stage == Series.STAGE_OVER and not gs.is_spectator():
		open_post_game()


## True while a series screen shows.
func is_open() -> bool:
	return overlay.visible


## True while anything of the series covers the board: a series screen, the View deck modal or the pause.
func covers_board() -> bool:
	return overlay.visible or deck_modal.is_open() or pause.is_open()


## True while the series result shows (and can be closed).
func results_open() -> bool:
	return String(gs.view.get("stage", "")) == Series.STAGE_OVER and not results_closed and overlay != null \
		and overlay.visible and overlay.mode == "modal" and not _closing_results()


## Owner, 11 Dec 2026 (group M: "on this final screen you should be able to close the modal so that you can view the
## final game board/log etc but shouldn't be able to activate any cards"): the series result fades out (panel_close)
## and the final board of the last game shows as it ended, read-only (GameScreen.reviewing; locked() holds, the engine
## refuses every command once the series is over). The game menu's Results brings it back. Its round x and Esc come
## here. Returns false when the result is not showing.
func close_results() -> bool:
	if not results_open():
		return false
	results_closed = true
	Sfx.play("panel_close")
	clear_board_interactions()
	gs.menu.raise_top_strip(false)   # the strip returns to its in-game layer with the board
	if UIStyle.reduce_motion or not overlay.is_inside_tree():
		_hide_results()
	else:
		_close_tw = overlay.create_tween().set_parallel(true)
		_close_tw.tween_property(overlay, "modulate:a", 0.0, UIStyle.dur(0.18)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_close_tw.tween_property(overlay_dim, "modulate:a", 0.0, UIStyle.dur(0.18)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_close_tw.chain().tween_callback(_hide_results)
	gs.menu.refresh_items()
	return true


## Group M: the game menu's Results: the series result shows again over the final board (Save deck and Main menu as
## before), fading in with its dim. False when it was not closed.
func open_results() -> bool:
	if String(gs.view.get("stage", "")) != Series.STAGE_OVER or not results_closed:
		return false
	results_closed = false
	_end_close_tween()
	overlay.modulate.a = 1.0
	overlay_dim.modulate.a = 1.0
	Sfx.play("panel_open")
	refresh()   # rebuilt and faded in (SeriesPage.appear), the board's selection and inspectors cleared
	if not UIStyle.reduce_motion and overlay_dim.is_inside_tree():
		overlay_dim.modulate.a = 0.0
		overlay_dim.create_tween().tween_property(overlay_dim, "modulate:a", 1.0, UIStyle.dur(0.22)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	gs.menu.refresh_items()
	return true


## Hides the closed series result at once (its fade's end, or a view arriving while it is closed).
func _hide_results() -> void:
	_end_close_tween()
	overlay.visible = false
	overlay_dim.visible = false
	overlay.modulate.a = 1.0
	overlay_dim.modulate.a = 1.0
	_overlay_stage = ""
	overlay_sig = 0
	gs.menu.raise_top_strip(gs.opening.coin_playing())


func _closing_results() -> bool:
	return _close_tw != null and _close_tw.is_valid() and _close_tw.is_running()


func _end_close_tween() -> void:
	if _close_tw != null and _close_tw.is_valid():
		_close_tw.kill()
	_close_tw = null


## The post-game gem screen over the series result (owner, 9 Dec 2026, batch 4): an online series that ended pays
## the local seat its gems (SeriesGems.payout: 100 a game won, 40 a game lost) through PostGameScreen, shown once
## per series and seat (a payout already made, GemBank.was_paid, is not shown again). The series result stays under
## it and shows when it fades out. Practice, the tutorial, spectators and the seat that left see nothing.
func open_post_game() -> PostGameScreen:
	if post_game != null and is_instance_valid(post_game):
		return null
	var pay := SeriesGems.payout(gs.view)
	if pay.is_empty() or String(pay["key"]) == _post_game_key or GemBank.was_paid(String(pay["key"])):
		return null
	_post_game_key = String(pay["key"])
	if gs.menu != null and gs.menu.game_menu != null and gs.menu.game_menu.visible:
		gs.menu.toggle()   # the in-game menu (Esc) closes: the gems come first
	post_game = PostGameScreen.open(gs, pay)
	return post_game


## The top bar title of a series page.
func page_title(stage: String) -> String:
	match stage:
		"decks":
			if String(gs.view.get("deck_mode", "starter")) == "draft":
				return "Draft"   # P1 (owner, 6 Dec 2026): no "Series"
			return "Series · Game %d" % maxi(1, int(gs.view.get("game_no", 0)) + 1)
		"rewards":
			return "Rewards" if String(gs.view.get("mode", "")) == "campaign" else "Series rewards"
	return ""


## P16 (owner, 6 Dec 2026): the series page's settings cog opens the in-game menu, as Escape does (leave the
## series, the lobby, settings, quit).
func open_menu() -> void:
	gs.menu.hang_under(overlay.cog)
	gs.menu.toggle()


## The page top bar's tools: in a network series Chat (with an unread dot) and the spectator list; always the appendix
## book, next to the cog as on the field (owner, 9 Dec 2026, batch 4: the rules reference from the draft too).
func _page_tools() -> void:
	_page_track()
	for c in overlay.tools.get_children():
		# Out of the row at once, so the new tools keep their names (ViewMapTool, AppendixTool) on a re-render.
		overlay.tools.remove_child(c)
		c.queue_free()
	if gs.is_network() and gs.chat != null and gs.chat.panel != null:
		# O31 (owner, 7 Dec 2026): the chat button is a bare icon like the cog beside it (GameChat.PageTool).
		var chat := GameChat.PageTool.new(gs)
		chat.ringed = true   # #24 (owner, 11 Dec 2026): the top bars' icons sit in the round container
		chat.name = "ChatTool"
		overlay.tools.add_child(chat)
	if gs.is_network() and gs.spectate != null and gs.spectate.badge != null and gs.spectate.badge.visible:
		var watch := GiltChips.round_button("eye", 36.0, 16.0)
		watch.name = "SpectatorsTool"
		watch.pressed.connect(gs.spectate.toggle_list)
		overlay.tools.add_child(watch)
	if show_map_tool():
		_add_tool("map", "ViewMapTool", "Map", gs.view_map_requested.emit)   # the run's map, read-only (Main's peek)
	if show_deck_tool():
		_add_tool("layers", "ViewDeckTool", "Deck", deck_modal.show_own)
	if gs.appendix != null and gs.appendix.panel != null:
		var book := GameAppendix.PageTool.new(gs)
		book.ringed = true
		book.name = "AppendixTool"
		overlay.tools.add_child(book)


## An icon of the page's top bar: `icon` in the round container, its name on hover.
func _add_tool(icon: String, nm: String, tip: String, on_press: Callable) -> void:
	var b := GiltIconButton.new(icon, GameAppendix.PageTool.PX)
	b.ringed = true
	b.name = nm
	b.tooltip_text = tip
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	overlay.tools.add_child(b)


## A campaign page's floor track at the top bar's left (owner, 10 Dec 2026, batch b #24: "the map progress indicator in
## the top left should stay in the top bar on the draft and rewards screens"), as on the map (RunBar.FloorTrack).
func _page_track() -> void:
	var left := overlay.top_bar.left_box
	var old := left.get_node_or_null("FloorTrack")
	if old != null:
		left.remove_child(old)
		old.queue_free()
	if not GameLeave.is_campaign(gs.view) or gs.is_spectator():
		return
	var c: Dictionary = gs.view.get("campaign", {})
	if int(c.get("floors", 0)) > 0:
		left.add_child(RunBar.FloorTrack.make(int(c["floors"]), int(c.get("floor", 0))))


## True when the page's top bar offers the deck (owner, 10 Dec 2026): a campaign room's rewards (the deck being
## changed), in place of the footer's View deck; the opening draft too (owner, 18 Dec 2026, #4: "when drafting the deck
## button should remain in that top bar"), so the draft's map button and the map's draft button share one place.
func show_deck_tool() -> bool:
	if not GameLeave.is_campaign(gs.view) or gs.is_spectator():
		return false
	match String(gs.view.get("stage", "")):
		"decks":
			return gs.view.has("draft")
		Series.STAGE_REWARDS:
			return gs.view.has("deck")
	return false


## True when the page's top bar offers the run's map: a campaign's opening draft, or a campaign room's rewards still
## being chosen.
func show_map_tool() -> bool:
	if not GameLeave.is_campaign(gs.view) or gs.is_spectator():
		return false
	match String(gs.view.get("stage", "")):
		"decks":
			return String(gs.view.get("deck_mode", "")) == "draft"
		Series.STAGE_REWARDS:
			var r: Dictionary = gs.view.get("rewards", {})
			return r.has("kinds") and not bool(r.get("done", false))
	return false


## J9 / J10 (owner, 22 Oct): drops everything the finished game left in hand: the click-selection and its
## action row, a hover lift, an open card inspector or pile browser, the Fusion-method picker and a status
## tip. Called when the killing blow's view arrives and again when a series screen opens.
func clear_board_interactions() -> void:
	gs.selection.deselect()
	gs.keyboard.drop_focus()
	gs.action_row.clear()
	gs.hover.clear()
	gs.inspect.close_all()
	gs.fusion.close()
	StatusTip.hide_all()


## P batch (owner, 18 Nov): true when seat `seat` shows a ready tick: the online opponent has pressed Ready
## up on the next-game screen, or (rewards v2) has finished choosing rewards. Never against the bot on
## the next-game screen (it is ready at once).
func opponent_ready_tick(seat: int) -> bool:
	if gs.is_spectator() or seat == gs.me():
		return false
	if String(gs.view.get("stage", "")) == Series.STAGE_REWARDS:
		return bool(gs.view.get("rewards", {}).get("opponent_done", false))
	if String(gs.view.get("stage", "")) != "first_player" or not gs.is_network():
		return false
	return bool(gs.view.get("next", {}).get("opponent_ready", false))


## Signature of what the screen shows: the series view without the match.
func _view_sig() -> int:
	var view := gs.view
	if String(view.get("stage", "")) == "game":
		return 1
	var vv := view.duplicate()
	vv.erase("match")
	return hash(vv)


## Records the current content as rendered after a change made in place.
func mark_rendered() -> void:
	overlay_sig = _view_sig()


## Forces the screen to rebuild now (after a local choice that the view does not reflect).
func refresh() -> void:
	overlay_sig = 0
	_force_rebuild = true
	render()


## Title of a series stage ("" for the game itself); the sidebar's turn title between games.
func stage_title(stage: String) -> String:
	if gs.is_spectator():
		match stage:
			"decks": return "The players are drafting" if Series.view_deck_mode(gs.view, 0) == "draft" and Series.view_deck_mode(gs.view, 1) == "draft" \
					else "The players are choosing decks"
			"rewards": return "Rewards"
			"first_player": return "Next game"
			"over": return "Series over"
	if stage == "decks" and decks != null and decks.bot_stage():
		return "Choose the bot's deck"   # J24: the second deck screen of a bot series
	match stage:
		"decks": return "Choose your deck" if gs.view.get("deck_mode", "starter") == "starter" else "Draft your deck"
		"rewards": return "Rewards"
		"first_player": return "Next game"
		"over": return "Series over"
	return ""


## Hover lift of an offered card: eases its lift_k to `to`.
static func lift_card(cw: CardWidget, to: float) -> void:
	if not is_instance_valid(cw):
		return
	var t := UIStyle.restart_tween(cw, "lift_tw")
	t.tween_property(cw, "lift_k", to, UIStyle.dur(0.12)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- shared pieces

## The series panel ("THE SERIES") of a page: the dial and both players (mine first) with their scores;
## each row's status is set by the stage. Returns the panel; `rows` gets [mine, theirs]. `scores` false
## leaves the score numbers out (P6, owner 6 Dec 2026: the pre-series draft, where both are 0).
func series_panel(orbit: bool, gap: int = 22, scores_shown: bool = true) -> SeriesPanel:
	var view := gs.view
	var sp := SeriesPanel.new(int(view.get("best_of", 3)), orbit, gap)
	var me := gs.me()
	var spec := gs.is_spectator()
	var scores: Array = view.get("scores", [0, 0])
	var names: Array = view.get("names", ["", ""])
	for seat in [me, 1 - me]:
		var other: int = 1 - int(seat)
		# Owner, 10 Dec 2026: your own name, not "You" (the profile's: the chosen name or Steam's). Spectators
		# keep the series' names.
		var nm := PlayerProfile.display_name() if seat == me and not spec else String(names[seat])
		var row := sp.add_player(nm, int(scores[seat]), int(scores[seat]) >= int(scores[other]))
		row.lead = int(scores[seat]) > int(scores[other])
		row.score_shown = scores_shown
	return sp


## A page's layout (px, on the 1600 px design): its margin, the side panels' top and widths, and the gap between a panel
## and the centre.
const PAGE_EDGE := 48.0
const PANEL_TOP := 104.0
const LEFT_W := 330.0
const RIGHT_W := 340.0
const PANEL_GAP := 32.0


## Places the series panel at the right of a page.
func place_right(c: Control, frame: Vector2) -> void:
	c.position = Vector2(frame.x - PAGE_EDGE - RIGHT_W, PANEL_TOP)
	c.size = Vector2(RIGHT_W, frame.y - PANEL_TOP - PAGE_EDGE)


## The room left of the series panel on a page with no left panel: its width.
static func wide_room(frame: Vector2) -> float:
	return frame.x - PAGE_EDGE - RIGHT_W - PANEL_GAP - PAGE_EDGE


## Places a left panel of a page.
func place_left(c: Control, frame: Vector2) -> void:
	c.position = Vector2(PAGE_EDGE, PANEL_TOP)
	c.size = Vector2(LEFT_W, frame.y - PANEL_TOP - PAGE_EDGE)


## The centre column of a page between the side panels, from `top` down.
func centre_rect(frame: Vector2, top: float, bottom_pad: float = PAGE_EDGE) -> Rect2:
	var l := PAGE_EDGE + LEFT_W + PANEL_GAP
	var r := frame.x - PAGE_EDGE - RIGHT_W - PANEL_GAP
	return Rect2(l, top, r - l, frame.y - top - bottom_pad)


## The GAMES list of a series panel: each played game (winner, its turns and the winner's HP left), then
## the next game "Up next" while the series goes on.
func fill_games(list: VBoxContainer) -> void:
	var view := gs.view
	var names: Array = view.get("names", ["", ""])
	var hist: Array = view.get("history", [])
	for h in hist:
		var w := int(h.get("winner", 0))
		var hp: Array = h.get("hp", [0, 0])
		var sub := "Turn %d · %d HP left" % [int(h.get("turns", 0)), int(hp[w]) if w < hp.size() else 0]
		var wn := "You" if w == gs.me() and not gs.is_spectator() else String(names[w])
		list.add_child(SeriesPanel.game_item("Game %d · %s" % [int(h.get("game", 0)), wn], sub, true))
	if String(view.get("stage", "")) != Series.STAGE_OVER:
		list.add_child(SeriesPanel.game_item("Game %d" % (hist.size() + 1), "Up next", false))


## A centred column at the top of a page's centre: eyebrow, gilded title, rule and (optional) score line.
func page_header(eyebrow: String, title: String, title_px: int, with_score: bool) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "PageHeader"
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if eyebrow != "":
		var e := Gilt.eyebrow(eyebrow.to_upper(), 13, Gilt.GOLD, 4.0)
		e.name = "Eyebrow"
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(e)
	var t := SeriesTitle.new(title, title_px, 6.0 if title_px >= 36 else 5.0)
	t.name = "Title"
	v.add_child(t)
	var rule := GiltRule.new(true, true)
	rule.custom_minimum_size = Vector2(460, 10)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rule)
	if with_score:
		v.add_child(score_line())
	return v


## "You ◆◇ 0 — 1 ◆◇ <opponent>" for this seat (a spectator sees the seats in order).
func score_line(gap: int = 14) -> SeriesScoreLine:
	var view := gs.view
	var me := gs.me()
	var names: Array = view.get("names", ["", ""])
	var scores: Array = view.get("scores", [0, 0])
	var left := "You" if not gs.is_spectator() else String(names[me])
	return SeriesScoreLine.new([left, String(names[1 - me])], [int(scores[me]), int(scores[1 - me])], int(view.get("best_of", 3)), gap)


## The next game's waiting plate, wrapped at its width from the first frame (its true height at once).
func _wait_plate(title: String, line: String, chips: Array = []) -> WaitPlate:
	var wp := WaitPlate.new(title, line, chips)
	wp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wp.custom_minimum_size = Vector2(WAIT_PLATE_W, 0)
	SeriesPage.set_wrap_width(wp, WAIT_PLATE_W - WAIT_PLATE_PAD)
	return wp


## "GAME 1 · THE ASHEN COURT WINS": the last game's number and winner ("" before any game).
func last_game_line() -> String:
	var hist: Array = gs.view.get("history", [])
	if hist.is_empty():
		return ""
	var h: Dictionary = hist[-1]
	var w := int(h.get("winner", 0))
	var names: Array = gs.view.get("names", ["", ""])
	if w == gs.me() and not gs.is_spectator():
		return "Game %d · Victory" % int(h.get("game", hist.size()))
	return "Game %d · %s wins" % [int(h.get("game", hist.size())), String(names[w])]


# ---------------------------------------------------------------- who goes first (modal)

## Who-goes-first stage (G05 / G06): the loser's choice and Ready up. The next duel starts once the loser
## has chosen and both seats have pressed Ready up (the bot presses at once). P batch: no result line nor "you lost, so you choose" text; an online opponent's readiness is
## a tick beside their name.
func _render_first() -> void:
	var view := gs.view
	var me := gs.me()
	var opp := String(view["names"][1 - me])
	var nx: Dictionary = view.get("next", {})
	var chosen: bool = bool(nx.get("first_chosen", false))
	var first: int = int(nx.get("first_player", -1))
	var you_ready: bool = bool(nx.get("you_ready", false))
	var next_no: int = int(view["game_no"]) + 1
	var chooser: bool = int(view["last_loser"]) == me
	var box := overlay_box as VBoxContainer
	box.add_theme_constant_override("separation", 18)
	var head := page_header(last_game_line(), "Game %d" % next_no, 34, false)
	box.add_child(head)
	var sl := score_line()
	if opponent_ready_tick(1 - me):
		var tick := Gilt.icon_rect("circle-check", 16.0, Gilt.GOOD)
		tick.name = "ReadyTick"
		tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.add_child(tick)
	head.add_child(sl)
	if chooser:
		# Design review #60: the two answers are one segmented choice; Ready up is the primary, disabled
		# until a choice is made.
		var whos := [me, 1 - me]
		var row := HBoxContainer.new()
		row.name = "FirstPlayerChoice"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		for i in 2:
			var b := GiltButton.segment("I go first" if i == 0 else "%s goes first" % opp, chosen and first == int(whos[i]))
			b.name = "First%d" % i
			b.height = 48.0
			b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 230.0)
			b.disabled = you_ready
			var who := int(whos[i])
			b.pressed.connect(func():
				b.button_pressed = true
				gs.send({"t": "first_player", "who": who}))
			row.add_child(b)
		box.add_child(row)
	if you_ready:
		var sub := "Waiting for %s to choose who goes first" % opp if not chosen else "Waiting for %s to ready up" % opp
		box.add_child(_wait_plate("Ready for game %d" % next_no, sub))
	else:
		var start := GiltButton.new("Ready up", "primary")
		start.name = "ReadyUp"
		EnterKey.flag(start)   # owner, 14 Dec 2026 (#21): Enter readies up (disabled until who goes first is chosen)
		start.custom_minimum_size.x = maxf(start.custom_minimum_size.x, 280.0)
		start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		start.disabled = chooser and not chosen
		start.set_meta(Sfx.BUTTON_META, "confirm")
		start.pressed.connect(func(): gs.send({"t": "start_duel"}))
		box.add_child(start)
	if view.has("deck"):
		var see := rewards.view_deck_button()
		see.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(see)


# ---------------------------------------------------------------- series result (modal)

## The seat that won the finished series of `view`: the one that did not forfeit it, else the one with more games won.
static func winner_of(view: Dictionary) -> int:
	var forfeit := int(view.get("forfeit_by", -1))
	if forfeit != -1:
		return 1 - forfeit
	var scores: Array = view.get("scores", [0, 0])
	return 0 if int(scores[0]) > int(scores[1]) else 1


## The series result's head for `view` seen by seat `me`: {"kicker", "title", "you"}. The kicker is always
## "SERIES · BEST OF n". The title says who won: "Victory" / "Defeat" for a player against the bot or a remote player
## ("you" true), "<Name> wins" for a spectator. After the post-game gem screen
## (an online series that paid this seat: a win or a loss) that screen has just shown the outcome full screen, so
## the title is "" (design reviews 1 and 2, 9 Dec 2026).
static func result_head(view: Dictionary, me: int, spectator: bool) -> Dictionary:
	var names: Array = view.get("names", ["", ""])
	var w := winner_of(view)
	var kicker := "SERIES · BEST OF %d" % int(view.get("best_of", 3))
	if not spectator and SeriesGems.ends_with_gems(view):
		return {"kicker": kicker, "title": "", "you": true}
	if spectator:
		return {"kicker": kicker, "title": "%s wins" % String(names[w]), "you": false}
	return {"kicker": kicker, "title": "Victory" if w == me else "Defeat", "you": true}


func _render_over() -> void:
	var view := gs.view
	var names: Array = view["names"]
	var w := winner_of(view)
	var forfeit: int = int(view.get("forfeit_by", -1))
	var spec := gs.is_spectator()
	var won: bool = w == gs.me() or spec
	var box := overlay_box as VBoxContainer
	box.add_theme_constant_override("separation", 16)
	var head := GameSeriesOverlay.result_head(view, gs.me(), spec)
	var e := Gilt.eyebrow(String(head["kicker"]), 13, Gilt.GOLD, 4.0)
	e.name = "ResultKicker"
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(e)
	var title_text := String(head["title"])
	if title_text != "":
		var res: Control
		if won or not bool(head["you"]):
			res = SeriesTitle.new(title_text, 56 if bool(head["you"]) else 40, 8.0)
		else:
			# A loss wears the post-game screen's grey-rose DEFEAT look, as the in-game banner does (design review 3,
			# 9 Dec 2026): one defeat colour game-wide.
			var look: Dictionary = PostGameScreen.LOOKS[false]
			var l := PostGameText.new(title_text.to_upper(), Gilt.font("h", 600, 8.0), 56)
			l.grad = look["title"]
			l.grad_mid = float(look["title_mid"])
			l.shadows = [{"offset": Vector2(0, 3), "blur": 6.0, "color": Color(0, 0, 0, 0.9)},
				{"offset": Vector2.ZERO, "blur": 14.0, "color": look["glow"]}]
			l.trail = 8.0
			l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			l.refresh()
			l.fit()
			res = l
		res.name = "ResultTitle"
		box.add_child(res)
	if forfeit != -1:
		var ff := Gilt.body("%s left and forfeited the series." % String(names[forfeit]), 16, Gilt.BAD)
		ff.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(ff)
	var rule := GiltRule.new(true, true)
	rule.custom_minimum_size = Vector2(420, 10)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(rule)
	var sl := score_line(18)
	sl.name = "ScoreRow"
	sl.score_label.add_theme_font_size_override("font_size", 30)
	# The numbers say the score; the wins' pips beside them would say it twice (CLAUDE.md, review M4).
	sl.left_pips.visible = false
	sl.right_pips.visible = false
	box.add_child(sl)
	var gsec := GiltSection.new("Games", 13)
	box.add_child(gsec)
	var list := VBoxContainer.new()
	list.name = "GamesList"
	list.add_theme_constant_override("separation", 6)
	box.add_child(list)
	for h in view.get("history", []):
		list.add_child(_history_row(h))
	var air := Control.new()
	air.custom_minimum_size.y = OVER_BUTTON_AIR
	air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(air)
	box.add_child(_over_buttons(view, spec))


## The series result's buttons (owner, 14 Dec 2026, #18, "two buttons in one row that look the same, save deck and main
## menu, then below that with a fancy button we should have try again (this matches post campaign modal)"): as the
## campaign's end page (CampaignEventScreen), Main menu and Save deck side by side in the Gilt secondary at one width,
## then Try again, the primary, alone under them. Save deck only where there is a deck to keep (a draft series, as
## before: a Structure deck is already the player's); Try again only for a player of a series against the bot or online
## (GameScreen.try_again_requested: back to that lobby). A spectator has Main menu alone.
func _over_buttons(view: Dictionary, spec: bool) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = "ResultButtons"
	col.add_theme_constant_override("separation", OVER_BUTTON_GAP)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.name = "ButtonRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", OVER_BUTTON_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var b := GiltButton.new("Main menu", "secondary")
	b.name = "BackToMenu"
	EnterKey.flag(b)   # owner, 14 Dec 2026 (#21): Enter presses Try again where offered (rank 1), else Main menu
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, OVER_BUTTON_W)
	b.pressed.connect(func(): gs.back_to_menu.emit())
	row.add_child(b)
	# A draft series (owner, 9 Dec 2026, batch 4): the drafted deck can be kept as a custom deck.
	if not spec and String(view.get("deck_mode", "")) == "draft" and not GameLeave.is_campaign(view) \
			and not (view.get("deck", []) as Array).is_empty():
		var save := SaveDeckButton.new((view["deck"] as Array).map(func(e): return int(e["id"])), "Draft deck")
		save.custom_minimum_size.x = maxf(save.custom_minimum_size.x, OVER_BUTTON_W)
		row.add_child(save)
	if not spec and GameSeriesOverlay.can_try_again(view):
		var again := GiltButton.new("Try again", "primary")
		again.name = "TryAgain"
		EnterKey.flag(again, 1)
		again.custom_minimum_size.x = maxf(again.custom_minimum_size.x, OVER_BUTTON_W)
		again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		again.set_meta(Sfx.BUTTON_META, "confirm")
		again.pressed.connect(func(): gs.try_again_requested.emit())
		col.add_child(again)
	# One width for all of them (the primary's wider tracking would make Try again a little wider than the pair).
	var btns := col.find_children("*", "GiltButton", true, false)
	var w := OVER_BUTTON_W
	for x in btns:
		w = maxf(w, (x as Control).get_combined_minimum_size().x)
	for x in btns:
		(x as Control).custom_minimum_size.x = w
	return col


## True when the series result of `view` offers Try again (#18): a series against the bot or online, never the campaign.
static func can_try_again(view: Dictionary) -> bool:
	return String(view.get("mode", "")) in TRY_AGAIN_MODES and not GameLeave.is_campaign(view)


## Game history rows of the series result: side padding and height (px).
const HISTORY_PAD_X := 14
const HISTORY_ROW_H := 44


## One game of the series result: a dark well (a win's line gold, a loss's ember), the winner's diamond,
## "Game 1 · <winner>" and the game's turn count and HP at the end.
func _history_row(h: Dictionary) -> Control:
	var view := gs.view
	var names: Array = view["names"]
	var w := int(h.get("winner", 0))
	var mine: bool = w == gs.me() and not gs.is_spectator()
	var row := HistoryRow.new(mine or gs.is_spectator())
	row.name = "HistoryRow"
	row.custom_minimum_size.y = HISTORY_ROW_H
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)
	var d := GiltDiamond.new(10.0, mine or gs.is_spectator())
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(d)
	var wn := "You" if mine else String(names[w])
	var t := Gilt.heading("Game %d · %s" % [int(h.get("game", 0)), wn], 15, Gilt.IVORY, 1.0, false)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(t)
	var hp: Array = h.get("hp", [0, 0])
	var me := gs.me()
	var s := Gilt.eyebrow("Turn %d · %d – %d HP" % [int(h.get("turns", 0)), int(hp[me]) if hp.size() > me else 0, int(hp[1 - me]) if hp.size() > 1 - me else 0], 14, Gilt.MUTED, 0.5)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(s)
	return row


## A dark well holding one row of the series result (a win gold-edged, a loss ember).
class HistoryRow extends Container:
	var win := true

	func _init(p_win: bool) -> void:
		win = p_win
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for c in get_children():
				fit_child_in_rect(c, Rect2(Vector2(HISTORY_PAD_X, 0), size - Vector2(HISTORY_PAD_X * 2, 0)))

	func _get_minimum_size() -> Vector2:
		var m := Vector2.ZERO
		for c in get_children():
			m = m.max((c as Control).get_combined_minimum_size())
		return m + Vector2(HISTORY_PAD_X * 2, 0)

	func _draw() -> void:
		var line := Color(0.788, 0.631, 0.369, 0.45) if win else Color(0.91, 0.34, 0.29, 0.4)
		GiltDraw.box(self, Rect2(Vector2.ZERO, size), Color(0.043, 0.035, 0.031, 0.6), line, 3.0)


# ---------------------------------------------------------------- spectators

## A2: what a spectator sees between duels: the same screens read-only, with each player's public
## progress. Only Stop watching (the page's Leave series, the menu) / Back to main menu can be pressed;
## nothing is sent to the host.
func _render_spectator(stage: String) -> void:
	var view := gs.view
	var names: Array = view["names"]
	if stage == "over":
		_render_over()
		return
	if stage == "first_player":
		var nx: Dictionary = view.get("next", {})
		var box := overlay_box as VBoxContainer
		box.add_child(page_header(last_game_line(), "Game %d" % (int(view["game_no"]) + 1), 34, true))
		var sub := ""
		if bool(nx.get("first_chosen", false)):
			sub = "%s goes first" % names[int(nx.get("first_player", 0))]
		else:
			sub = "%s is choosing who goes first" % names[int(view.get("last_loser", 0))]
		var rdy: Array = nx.get("ready", [false, false])
		var chips := []
		for p in 2:
			chips.append({"text": String(names[p]), "done": bool(rdy[p])})
		box.add_child(_wait_plate("Next game", sub, chips))
		return
	# Decks and rewards: the page with the series panel (each player's progress) and a waiting plate.
	var frame := overlay.frame_size()
	var sp := series_panel(stage == "decks", 22 if stage == "decks" else 20)
	sp.name = "SeriesPanel"
	overlay_box.add_child(sp)
	place_right(sp, frame)
	var title := ""
	for p in 2:
		var row: SeriesPlayerRow = sp.players[0 if p == gs.me() else 1]
		var done := false
		var doing := ""
		match stage:
			"decks":
				done = bool(view["deck_ready"][p])
				doing = "Choosing a deck…" if Series.view_deck_mode(view, p) == "starter" else "Drafting…"
				var dp: Array = view.get("draft_progress", [])
				if not done and dp.size() == 2 and int(dp[p].get("total", 0)) > 0:
					var st := int(dp[p]["step"])
					var tot := int(dp[p]["total"])
					doing = "Confirming…" if st >= tot else "Drafting · %d of %d" % [st, tot]
				title = stage_title("decks")
			"rewards":
				done = bool((view.get("rewards_done", [false, false]) as Array)[p])
				doing = "Picking rewards"
				title = "Choosing rewards"
		if done:
			row.set_status("Deck ready" if stage == "decks" else "Done", "circle-check", Gilt.GOOD)
		else:
			row.set_status(doing, "loader")
	var games := sp.add_section("Games")
	fill_games(games)
	var c := centre_rect(frame, PANEL_TOP)
	var col := VBoxContainer.new()
	col.name = "SpectatorWait"
	col.add_theme_constant_override("separation", 22)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.position = c.position
	col.size = c.size
	overlay_box.add_child(col)
	col.add_child(page_header("Spectating", title, 34, true))
	var eye := Gilt.icon_rect("eye", 40.0, Color(GameChat.SPECTATOR_COLOR, 0.9))
	eye.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(eye)
	var dots := WaitingDots.new("The players are choosing", 18, Gilt.MUTED)
	col.add_child(dots)
