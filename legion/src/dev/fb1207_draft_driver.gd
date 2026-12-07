extends "res://src/dev/f02_driver.gd"
## Development-only driver behind src/dev/fb1207_draft_shots.gd (owner feedback 7 Dec 2026, the draft area):
## a hot-seat starter series (Draft a card in the centre, the Chosen cards with their badges, the deck modal,
## the rewards wait, the next-game ready-up wait's first frame, the series result) and a hot-seat draft series
## (Your Deck with the basic unit and the bonus card in the left panel and the composition charts at the right,
## the bonus offer, Change basic units, the locked-in wait), through the real main scene. Mode "b": the second
## list of 7 Dec (design/ui-feedback-2026-12-07b.md B30 the full-window View deck modal, B31 the banners' glow).

var only := ""


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	if only == "" or only == "starter":
		await _starter()
	if only == "" or only == "draft":
		await _draft()
	if only == "o2":
		await _series_over()
	if only == "b":
		await _second_list()
	print("FB1207 DRAFT SHOTS DONE: ", checks.filter(func(c): return not c["ok"]).size(), " failed checks")
	get_tree().quit()


## Saves the frame at the game's 1600 x 1000 base size (a HiDPI window renders larger).
func _shot(name: String) -> void:
	# The frame once drawn; after a series ends the engine may stop posting frame_post_draw (seen on the series
	# result), so give up waiting after a few frames and take the viewport as it is.
	var drawn := [false]
	var mark := func(): drawn[0] = true
	RenderingServer.frame_post_draw.connect(mark, CONNECT_ONE_SHOT)
	for i in 30:
		if drawn[0]:
			break
		await get_tree().process_frame
	if RenderingServer.frame_post_draw.is_connected(mark):
		RenderingServer.frame_post_draw.disconnect(mark)
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(1600, 1000):
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _snap(name: String) -> void:
	await _wait(0.5)
	await _shot(name)


func _box() -> Control:
	return gs.overlays.overlay_box


func _find(n: String) -> Node:
	return gs.overlays.overlay.find_child(n, true, false)


func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _away() -> void:
	await _move(Vector2(800, 990))


# ---------------------------------------------------------------- starter series (rewards)

func _starter() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 515, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	_view_seat(0)
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	_view_seat(0)
	await _wait(5.0)
	_check("game 1 started", String(host.series.stage) == Series.STAGE_GAME, String(host.series.stage))
	host.handle(0, {"t": "concede"})
	await _wait(4.5)
	await _away()
	await _snap("rw1_01_draft_a_card")
	_check("no Draft button", _find("RewardConfirm") == null)
	var b := _find("Type_spell") as Control
	if b != null:
		await _move(_centre(b))
		await _snap("rw1_02_banner_hover")
	# RW1: a click drafts the category: the banners leave, the three cards flip in in the same space.
	var unit := _find("Type_unit") as Control
	if unit != null:
		await _click(_centre(unit))
		await _wait(0.09)
		await _shot("rw1_03_banners_leaving")
		await _wait(0.2)
		await _shot("rw1_04_cards_flipping_in")
	await _away()
	await _snap("rw1_05_offer_in_centre")
	var offer := _find("DraftOffer") as SpoilsOffer
	_check("offer in the centre page", offer != null and _find("RewardMenu") != null)
	if offer != null and offer.cards.size() > 2:
		await _move(_centre(offer.cards[2]))
		await _wait(0.7)
		await _shot("rw1_06_offer_hover_flip")
		await _click(_centre(offer.cards[1]))
		await _wait(0.12)
		await _shot("rw1_07_claim_folding")
	await _wait(0.9)
	await _away()
	await _snap("o28_01_chosen_added")
	# Remove a card, then Upgrade (the chosen list grows: minus, then up).
	var rw := gs.overlays.rewards
	rw.choose_mode("remove")
	await _wait(0.5)
	var cells := _box().find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("deck_group"))
	if cells.size() > 3:
		await _click(_centre(cells[3]))
		await _wait(0.2)
		var ok := _find("RewardConfirm") as BaseButton
		if ok != null and not ok.disabled:
			await _click(_centre(ok))
		await _wait(0.8)
	rw.choose_mode("upgrade")
	await _wait(0.5)
	cells = _box().find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("deck_group"))
	if cells.size() > 1:
		await _click(_centre(cells[1]))
		await _wait(0.2)
		var ok2 := _find("RewardConfirm") as BaseButton
		if ok2 != null and not ok2.disabled:
			await _click(_centre(ok2))
		await _wait(0.8)
	var seals := _box().find_children("Stamp_*", "", true, false)
	if seals.size() > 1:
		await _click(_centre(seals[1]))
	# The last pick spent: Ana is done (hot-seat hands the screen to the opponent); her screen waits.
	await _wait(0.15)
	_view_seat(0)
	await _wait(0.05)
	gs.overlays.refresh()
	await _wait(0.12)
	await _shot("o28_02_chosen_popping_in")
	await _wait(0.8)
	await _away()
	await _snap("o27_o28_01_rewards_waiting_chosen")
	var chosen := _box().find_children("Chosen*", "ChosenReward", true, false)
	_check("three chosen cards", chosen.size() == 3, str(chosen.size()))
	_check("no tags under the waiting line", _find("RewardsWait") != null and (_find("RewardsWait") as Node).find_child("RewardsChosen", true, false) == null)
	if not chosen.is_empty():
		await _move(_centre((chosen[2] as ChosenReward).card))
		await _snap("o28_03_chosen_hover")
		await _away()
	# O12 / O25: the deck modal (one card per copy, Main / Extra deck).
	gs.overlays._show_deck()
	await _wait(0.6)
	await _move(Vector2(1500, 980))
	await _snap("o12_o25_01_view_deck")
	var m := gs.overlays.pile_box as GiltModal
	var sc := m.find_child("DeckGrid", true, false) as ScrollContainer if m != null else null
	if sc != null:
		sc.scroll_vertical = 10000
		await _wait(0.5)
		await _shot("o12_o25_02_view_deck_scrolled")
	if m != null:
		m.close()
	await _wait(0.4)
	# The opponent: Change basic units and Add a basic unit (the changed / added badges).
	_view_seat(1)
	await _wait(0.6)
	var rw1 := gs.overlays.rewards
	rw1.choose_mode("basic")
	await _wait(0.5)
	var water := _find("Type_Water") as Control
	var cur := _find("RewardConfirm") as BaseButton
	if water != null:
		await _click(_centre(water))
		await _wait(0.3)
	cur = _find("RewardConfirm") as BaseButton
	if cur != null and cur.disabled:
		var fire := _find("Type_Fire") as Control
		if fire != null:
			await _click(_centre(fire))
			await _wait(0.3)
	if cur != null and not cur.disabled:
		await _click(_centre(cur))
	await _wait(0.6)
	rw1.choose_mode("extra_basic")
	await _wait(0.5)
	var add := _find("RewardConfirm") as BaseButton
	if add != null and not add.disabled:
		await _click(_centre(add))
	await _wait(0.9)
	await _away()
	await _snap("o28_04_chosen_changed_and_added")
	host.handle(1, {"t": "reward_finish"})
	_view_seat(0)
	await _wait(1.0)
	await _snap("rw2_01_next_game_choose_first")
	# RW2: the online ready-up wait (forced on the view here: hot-seat starts at once). The first frame after the
	# build, then settled.
	var f1 := _find("First1") as BaseButton
	if f1 != null:
		await _click(_centre(f1))
		await _wait(0.4)
	var nx: Dictionary = gs.view.get("next", {})
	nx["you_ready"] = true
	nx["first_chosen"] = true
	gs.view["next"] = nx
	gs.overlays.refresh()
	await _shot("rw2_02_ready_wait_first_frame")
	var mp := gs.overlays.overlay.modal_panel
	_check("ready wait panel never taller than 600 px", mp.size.y < 600.0, str(mp.size))
	await _snap("rw2_03_ready_wait_settled")
	# Back to the real view (the host's), then game 2: Ana concedes again and the series is over.
	_view_seat(0)
	await _wait(0.3)
	print("STEP game 2")
	host.handle(0, {"t": "first_player", "who": 0})
	host.handle(0, {"t": "start_duel"})
	host.handle(1, {"t": "start_duel"})
	await _wait(2.0)
	print("STEP concede ", host.series.stage)
	host.handle(0, {"t": "concede"})
	_view_seat(0)
	await _wait(5.0)
	print("STEP over ", host.series.stage)
	await _snap("o2_01_series_result")


# ---------------------------------------------------------------- draft series

func _draft() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "draft", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	_view_seat(0)
	await _wait(1.0)
	for i in 5:
		host.handle(1, {"t": "draft_pick", "index": 0})
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.0)
	await _away()
	await _snap("o24_dr1_01_your_deck")
	_check("left panel holds Change and Add", _find("DraftCategories") != null and (_find("DraftCategories") as Node).find_child("ChangeBasicComplete", true, false) != null
		and (_find("DraftCategories") as Node).find_child("AddBonus", true, false) != null)
	_check("composition charts at the right", _find("DeckComposition") != null)
	var deckc := _box().find_children("*", "CardWidget", true, false).filter(func(w): return (w as Node).get_parent() != null and (w as Node).find_parent("DraftComplete") != null)
	if deckc.size() > 2:
		await _move(_centre(deckc[2]))
		await _snap("o24_dr1_02_your_deck_hover")
	var charts := _find("DeckComposition") as Control
	if charts != null:
		await _move(charts.get_global_rect().position + Vector2(40, charts.size.y * 0.3))
		await _snap("o24_dr1_03_charts_hover")
	var add := _find("AddBonus") as Control
	if add != null:
		await _click(_centre(add))
		await _wait(0.6)
		await _away()
		await _snap("o24_04_bonus_offer")
		var bo := _find("BonusOffer") as SpoilsOffer
		if bo != null and not bo.cards.is_empty():
			await _click(_centre(bo.cards[0]))
		await _wait(0.8)
	await _away()
	await _snap("o24_dr1_05_your_deck_with_bonus")
	var change := _find("ChangeBasicComplete") as Control
	if change != null:
		await _click(_centre(change))
		await _wait(0.5)
		var fire := _find("Type_Fire") as Control
		if fire != null:
			await _click(_centre(fire))
		await _wait(0.3)
		await _away()
		await _snap("o24_06_change_basics")
		var ok := _find("BasicChange") as BaseButton
		if ok != null and not ok.disabled:
			await _click(_centre(ok))
		await _wait(0.8)
	await _away()
	await _snap("o24_dr1_07_your_deck_after_change")
	var conf := _find("ConfirmSelections") as BaseButton
	if conf != null:
		await _click(_centre(conf))
	await _wait(0.5)
	_view_seat(0)
	await _wait(0.8)
	await _away()
	await _snap("o12_03_draft_locked_in_wait")


# ---------------------------------------------------------------- O2 alone

## The series result after a two-game series (the rewards skipped), as a short run.
func _series_over() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 515, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	_view_seat(0)
	await _wait(4.0)
	host.handle(0, {"t": "concede"})
	await _wait(4.0)
	host.handle(0, {"t": "reward_finish"})
	host.handle(1, {"t": "reward_finish"})
	host.handle(0, {"t": "first_player", "who": 0})
	host.handle(0, {"t": "start_duel"})
	host.handle(1, {"t": "start_duel"})
	_view_seat(0)
	await _wait(4.0)
	print("STEP o2 concede ", host.series.stage)
	host.handle(0, {"t": "concede"})
	_view_seat(0)
	for i in 12:
		await _wait(0.5)
		print("STEP o2 tick ", i)
	await _shot("o2_01_series_result")


# ---------------------------------------------------------------- second list (B30, B31)

## Saves the frame at its own aspect, 1000 px high (a window wider than the 1600 x 1000 design).
func _shot_wide(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var h := 1000
	img.resize(int(round(img.get_width() * float(h) / img.get_height())), h, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _deck_modal_checks(tag: String) -> void:
	var m := gs.overlays.pile_box as GiltModal
	if m == null:
		_check(tag + " modal open", false)
		return
	var want := GameSeriesOverlay.deck_modal_size(gs.size)
	_check(tag + " modal fills the window", m.panel.size.is_equal_approx(want), "%s vs %s in %s" % [m.panel.size, want, gs.size])
	var cards := m.find_children("*", "CardWidget", true, false)
	_check(tag + " cards readable", not cards.is_empty() and (cards[0] as Control).size.x >= CardBrowser.READABLE_W,
		str((cards[0] as Control).size) if not cards.is_empty() else "none")


func _second_list() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 515, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	_view_seat(0)
	await _wait(1.0)
	# B30: the deck choice's View full list.
	var lists := _box().find_children("ViewFullList", "BaseButton", true, false)
	if not lists.is_empty():
		await _click(_centre(lists[1 if lists.size() > 1 else 0] as Control))
		await _wait(0.6)
		await _move(Vector2(1590, 995))
		await _snap("b30_01_deck_choice_full_list")
		_deck_modal_checks("deck choice")
		(gs.overlays.pile_box as GiltModal).close()
		await _wait(0.4)
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	_view_seat(0)
	await _wait(5.0)
	host.handle(0, {"t": "concede"})
	await _wait(4.5)
	await _away()
	# B31: the banners at rest, a hover easing in, settled, another category, and leaving (easing out).
	await _snap("b31_01_banners_rest")
	var spell := _find("Type_spell") as Control
	if spell != null:
		await _move(_centre(spell))
		await _wait(0.07)
		await _shot("b31_02_spell_glow_easing_in")
		await _wait(0.5)
		await _shot("b31_03_spell_glow")
	var trap := _find("Type_trap") as Control
	if trap != null:
		await _move(_centre(trap))
		await _wait(0.1)
		await _shot("b31_04_trap_in_spell_out")
		await _wait(0.5)
		await _shot("b31_05_trap_glow")
	var unit := _find("Type_unit") as Control
	if unit != null:
		await _move(_centre(unit))
		await _wait(0.6)
		await _shot("b31_06_unit_glow")
	var extra := _find("Type_extra") as Control
	if extra != null:
		await _move(_centre(extra))
		await _wait(0.6)
		await _shot("b31_07_extra_glow")
	var power := _find("Type_power") as Control
	if power != null:
		await _move(_centre(power))
		await _wait(0.6)
		await _shot("b31_08_power_glow")
	await _away()
	if trap != null:
		trap.grab_focus()
		await _wait(0.6)
		await _shot("b31_09_trap_keyboard_focus")
		trap.release_focus()
	await _wait(0.4)
	# B30: the rewards' View deck.
	gs.overlays._show_deck()
	await _wait(0.6)
	await _move(Vector2(1590, 995))
	await _snap("b30_02_rewards_view_deck")
	_deck_modal_checks("rewards")
	var m := gs.overlays.pile_box as GiltModal
	var cards := m.find_children("*", "CardWidget", true, false) if m != null else []
	if cards.size() > 8:
		await _move(_centre(cards[8]))
		await _wait(0.7)
		await _shot("b30_03_rewards_view_deck_card_hover")
	var sc := m.find_child("DeckGrid", true, false) as ScrollContainer if m != null else null
	if sc != null:
		await _move(Vector2(1590, 995))
		sc.scroll_vertical = 10000
		await _wait(0.6)
		await _shot("b30_04_rewards_view_deck_scrolled")
		sc.scroll_vertical = 0
	# A wider window: more cards to a row, the open modal follows.
	var win := get_window()
	var before := win.size
	win.size = Vector2i(int(before.x * 1.3), before.y)
	await _wait(0.8)
	_deck_modal_checks("wide window")
	await _shot_wide("b30_05_view_deck_wide_window")
	win.size = before
	await _wait(0.8)
	_deck_modal_checks("window back")
	await _shot("b30_06_view_deck_window_back")
