extends "res://src/dev/f02_driver.gd"
## Development-only driver behind src/dev/series_gilt_shots.gd: plays a hot-seat starter series (deck
## choice, coin flip, game end, every reward screen, the next game, the series result) and a hot-seat draft
## series (offers, basic units, bonus card, complete, waiting) through the real main scene, pushing real
## pointer events where a hover matters, and saves one 1600 x 1000 screenshot per state.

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
	print("SERIES GILT SHOTS DONE: ", checks.filter(func(c): return not c["ok"]).size(), " failed checks")
	get_tree().quit()


## Saves the frame at the game's 1600 x 1000 base size (a HiDPI window renders larger).
func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(1600, 1000):
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(name + ".png"))


func _snap(name: String) -> void:
	await _wait(0.5)
	await _shot(name)
	print("SHOT ", name)


func _box() -> Control:
	return gs.overlays.overlay_box


func _find(n: String) -> Node:
	return gs.overlays.overlay.find_child(n, true, false)


func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


# ---------------------------------------------------------------- starter series

func _starter() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 515, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	gs.overlays.decks.tab = "structured"
	_view_seat(0)
	await _wait(1.0)
	await _move(Vector2(800, 990))
	await _snap("01_deck_select_choosing")
	# Choose a tile (its Choose deck button), hover a card of another tile (it flips to its rules).
	var tile := _find("Deck_s1") as DeckTile
	_check("deck tiles shown", tile != null)
	if tile != null:
		await _click(_centre(tile.pick_button))
		await _wait(0.3)
	var other := _find("Deck_s0") as DeckTile
	if other != null and not other.cards.is_empty():
		await _move(_centre(other.cards[1]))
		await _wait(0.6)
	await _snap("02_deck_select_selected_hover_flip")
	await _move(Vector2(800, 990))
	# The opponent locks its deck in.
	host.handle(1, {"t": "pick_starter", "index": 3})
	_view_seat(0)
	await _wait(0.8)
	await _snap("03_deck_select_opponent_ready")
	# View full list.
	tile = _find("Deck_s1") as DeckTile
	if tile != null:
		await _click(_centre(tile.list_button))
		await _wait(0.6)
		await _move(Vector2(1500, 980))
		await _snap("04_view_full_list_modal")
		var m := gs.overlays.pile_box as GiltModal
		if m != null:
			m.close()
		await _wait(0.4)
	# The Custom tab (empty or saved decks).
	var ct := gs.overlays.decks.tab_widget.tab("custom") if gs.overlays.decks.tab_widget != null else null
	if ct != null:
		await _click(_centre(ct))
		await _wait(0.6)
		await _snap("05_deck_select_custom_tab")
		var st := gs.overlays.decks.tab_widget.tab("structured")
		await _click(_centre(st))
		await _wait(0.5)
	# Lock in with READY: the opponent is ready, so game 1 starts with the coin flip.
	tile = _find("Deck_s1") as DeckTile
	if tile != null:
		await _click(_centre(tile.pick_button))
	var ready := _find("ReadyButton") as Control
	_check("READY shown", ready != null)
	if ready != null:
		await _click(_centre(ready))
	await _wait(0.9)
	_check("game 1 started", String(host.series.stage) == Series.STAGE_GAME, String(host.series.stage))
	await _shot("06_coin_flip_spin")
	await _wait(1.6)
	await _shot("06b_coin_flip_result")
	await _wait(2.4)
	# Game 1: Ana concedes (the opponent wins; Ana chooses who goes first next).
	host.handle(0, {"t": "concede"})
	await _wait(0.7)
	await _shot("07_game_end")
	await _wait(3.2)
	await _move(Vector2(800, 990))
	await _snap("08_rewards_draft_a_card")
	var rw := gs.overlays.rewards
	# Hover a banner.
	var b := _find("Type_spell") as Control
	if b != null:
		await _move(_centre(b))
		await _wait(0.4)
		await _snap("09_rewards_banner_hover")
		await _move(Vector2(800, 990))
	rw.choose_mode("add")
	await _wait(0.8)
	await _snap("12_rewards_add_card")
	var br: CardBrowser = rw._browser
	if br != null and br.visible_count() > 3:
		br.select(int(br.visible_ids()[3]))
		await _wait(0.4)
		await _snap("12b_rewards_add_card_picked")
	rw.choose_mode("basic")
	await _wait(0.5)
	var fire := _find("Type_Water") as Control
	if fire != null:
		await _click(_centre(fire))
		await _wait(0.5)
	await _move(Vector2(800, 990))
	await _snap("13_rewards_change_basics")
	rw.choose_mode("extra_basic")
	await _wait(0.5)
	await _snap("14_rewards_add_basic")
	for key in ["remove", "duplicate", "upgrade"]:
		rw.choose_mode(key)
		await _wait(0.5)
		var cells := _box().find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("deck_group"))
		if cells.size() > 2:
			await _click(_centre(cells[2]))
			await _wait(0.3)
			await _move(_centre(cells[4]) if cells.size() > 4 else Vector2(800, 990))
			await _wait(0.6)
		await _snap("10_rewards_%s" % key)
		await _move(Vector2(800, 990))
	# Upgrade: confirm the picked copy; the roll of three seals.
	var ok := _find("RewardConfirm") as BaseButton
	if ok != null and not ok.disabled:
		await _click(_centre(ok))
		await _wait(0.8)
	var seals := _box().find_children("Stamp_*", "", true, false)
	_check("upgrade roll has three seals", seals.size() == 3, str(seals.size()))
	if seals.size() > 1:
		await _move(_centre(seals[1]))
		await _wait(0.6)
	await _snap("11_rewards_upgrade_seals")
	if seals.size() > 1:
		await _click(_centre(seals[1]))
		await _wait(0.8)
	await _move(Vector2(800, 990))
	# The deck modal.
	gs.overlays._show_deck()
	await _wait(0.6)
	await _snap("15_view_deck")
	if gs.overlays.pile_box is GiltModal:
		(gs.overlays.pile_box as GiltModal).close()
	await _wait(0.4)
	# Draft a card: Unit, then the spoils page.
	rw.choose_mode("draft")
	await _wait(0.5)
	ok = _find("RewardConfirm") as BaseButton
	if ok != null and not ok.disabled:
		await _click(_centre(ok))
	await _wait(1.4)
	var offer := _find("DraftOffer") as SpoilsOffer
	_check("spoils page shown", offer != null)
	if offer != null and offer.cards.size() > 1:
		await _click(_centre(offer.cards[1]))
		await _wait(0.4)
	await _move(Vector2(800, 990))
	await _snap("16_choose_your_spoils")
	if offer != null and offer.cards.size() > 2:
		await _move(_centre(offer.cards[2]))
		await _wait(0.7)
		await _snap("16b_choose_your_spoils_hover_flip")
	var claim := _find("ClaimReward") as BaseButton
	if claim != null:
		await _click(_centre(claim))
	await _wait(1.2)
	await _move(Vector2(800, 990))
	await _snap("17_rewards_after_claim")
	# Finish: waiting for the opponent.
	var fin := _find("FinishRewards") as BaseButton
	if fin != null:
		await _click(_centre(fin))
	await _wait(0.5)
	_view_seat(0)
	await _wait(0.8)
	await _snap("18_rewards_waiting")
	host.handle(1, {"t": "reward_finish"})
	_view_seat(0)
	await _wait(1.0)
	await _snap("19_next_game_choose_first")
	var f0 := _find("First0") as BaseButton
	if f0 != null:
		await _click(_centre(f0))
		await _wait(0.6)
	await _snap("20_next_game_chosen")
	# Game 2: the opponent wins again: the series is over.
	host.handle(0, {"t": "start_duel"})
	host.handle(1, {"t": "start_duel"})
	await _wait(1.5)
	host.handle(0, {"t": "concede"})
	await _wait(0.9)
	await _shot("21_series_game_end")
	await _wait(4.0)
	await _snap("22_series_result")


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
	await _wait(1.2)
	await _move(Vector2(800, 990))
	await _snap("30_draft_offer")
	# Pick two cards through the UI.
	for i in 2:
		var offer := _find("Offer") as SpoilsOffer
		if offer == null:
			break
		await _click(_centre(offer.cards[0]))
		var claim := _find("ClaimCard") as BaseButton
		if claim != null:
			await _click(_centre(claim))
		await _wait(1.3)
	await _move(Vector2(800, 990))
	await _snap("31_draft_offer_progress")
	# The opponent drafts a little.
	for i in 5:
		host.handle(1, {"t": "draft_pick", "index": 0})
	_view_seat(0)
	await _wait(0.6)
	# Change basic units in the draft.
	var basic := _find("BasicChip") as Control
	if basic != null:
		await _click(_centre(basic))
		await _wait(0.5)
		var fire := _find("Type_Fire") as Control
		if fire != null:
			await _click(_centre(fire))
		await _wait(0.4)
		await _move(Vector2(800, 990))
		await _snap("32_draft_change_basics")
		var back := _find("BasicBack") as BaseButton
		if back != null:
			await _click(_centre(back))
		await _wait(0.5)
	# Draft the rest at the authority.
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.0)
	await _move(Vector2(800, 990))
	await _snap("33_draft_bonus_offer")
	var skip := _find("SkipBonus") as BaseButton
	if skip != null:
		await _click(_centre(skip))
		await _wait(0.6)
	await _move(Vector2(800, 990))
	await _snap("34_draft_complete")
	var add := _find("AddBonus") as BaseButton
	if add != null:
		await _click(_centre(add))
		await _wait(0.6)
		var claim := _find("ClaimBonus") as BaseButton
		if claim != null:
			await _click(_centre(claim))
		await _wait(0.8)
	await _move(Vector2(800, 990))
	await _snap("35_draft_complete_bonus")
	var conf := _find("ConfirmSelections") as BaseButton
	if conf != null:
		await _click(_centre(conf))
	await _wait(0.9)
	await _snap("36_draft_waiting")
