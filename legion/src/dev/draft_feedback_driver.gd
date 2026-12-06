extends "res://src/dev/f02_driver.gd"
## Development-only driver behind src/dev/draft_feedback_shots.gd: a hot-seat draft series through the real
## main scene, pushing real pointer events where a click or hover matters, one 1600 x 1000 PNG per state.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	await _draft()
	var fails := checks.filter(func(c): return not c["ok"])
	for c in fails:
		print("CHECK FAILED: ", c)
	print("DRAFT FEEDBACK SHOTS DONE: ", fails.size(), " failed checks of ", checks.size())
	get_tree().quit()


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


func _find(n: String) -> Node:
	return gs.overlays.overlay.find_child(n, true, false)


func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _away() -> void:
	await _move(Vector2(800, 990))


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
	await _away()
	_check("P1 top bar title", gs.overlays.page_title("decks") == "Draft")
	_check("P16 cog shown", gs.overlays.overlay.cog.is_visible_in_tree())
	_check("P16 no crumb", not gs.overlays.overlay.top_bar.back_button.is_visible_in_tree())
	_check("P8 no claim button", _find("ClaimCard") == null)
	_check("P9 no basic row", _find("BasicChip") == null)
	await _snap("01_draft_offer")
	var offer := _find("Offer") as SpoilsOffer
	if offer != null and offer.cards.size() > 1:
		await _move(_centre(offer.cards[1]))
		await _wait(0.7)
		await _snap("02_draft_offer_hover")
	# Claim three cards by clicking them.
	for i in 3:
		offer = _find("Offer") as SpoilsOffer
		if offer == null:
			break
		var before := int(host.series.draft[0]["picked"].size())
		await _click(_centre(offer.cards[i % offer.cards.size()]))
		await _wait(1.3)
		_check("P8 click claims (%d)" % i, int(host.series.draft[0]["picked"].size()) == before + 1)
	# The opponent drafts a little.
	for i in 5:
		host.handle(1, {"t": "draft_pick", "index": 0})
	_view_seat(0)
	await _wait(0.8)
	await _away()
	await _snap("03_draft_progress")
	# Hover a card of Your draft: its rules back floats beside the panel.
	var grid := _find("YourDraft") as DeckCardGrid
	_check("P5 your draft grid", grid != null)
	if grid != null and not grid.tiles().is_empty():
		await _move(_centre(grid.tiles()[0]))
		await _wait(0.5)
		_check("P5 hover preview", grid.shown_preview() != null)
		await _snap("04_your_draft_hover")
	await _away()
	# Draft the rest at the authority.
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.0)
	await _away()
	_check("P10 bonus not shown at once", _find("BonusOffer") == null)
	await _snap("05_your_deck")
	var add := _find("AddBonus") as BaseButton
	_check("P10 add bonus on your deck", add != null)
	if add != null:
		await _click(_centre(add))
		await _wait(0.8)
		await _away()
		_check("P10 bonus offer opened", _find("BonusOffer") != null)
		await _snap("06_bonus_offer_from_your_deck")
		var back := _find("BonusBack") as BaseButton
		_check("P10 bonus back", back != null)
		if back != null:
			await _click(_centre(back))
			await _wait(0.6)
		_check("P10 back to your deck", _find("DraftComplete") != null)
		var slot := _find("BonusSlot") as Control
		if slot != null:
			await _click(_centre(slot))
			await _wait(0.8)
		var bo := _find("BonusOffer") as SpoilsOffer
		if bo != null and not bo.cards.is_empty():
			await _click(_centre(bo.cards[0]))
			await _wait(0.9)
		_check("P10 bonus claimed by click", int(host.series.draft[0].get("bonus", -1)) != -1)
	await _away()
	await _snap("07_your_deck_with_bonus")
	var change := _find("ChangeBasicComplete") as BaseButton
	if change != null:
		await _click(_centre(change))
		await _wait(0.6)
		var water := _find("Type_Water") as Control
		if water != null:
			await _click(_centre(water))
			await _wait(0.4)
		await _away()
		await _snap("08_change_basics_from_your_deck")
		var bb := _find("BasicBack") as BaseButton
		if bb != null:
			await _click(_centre(bb))
			await _wait(0.6)
	# The cog: the in-game menu.
	var cog := gs.overlays.overlay.cog
	await _click(_centre(cog))
	await _wait(0.6)
	_check("P16 cog opens the in-game menu", gs.menu.game_menu.visible)
	await _snap("09_cog_menu_open")
	gs.menu.close_menu()
	await _wait(0.5)
	# Confirm: the wait with the whole deck.
	var conf := _find("ConfirmSelections") as BaseButton
	if conf != null:
		await _click(_centre(conf))
	await _wait(0.6)
	# Hot-seat hands the screen to the other seat after a confirm: look at seat 0's wait.
	_view_seat(0)
	await _wait(0.6)
	_check("P18 wait shown", _find("DraftWait") != null)
	await _away()
	await _snap("10_waiting_after_confirm")
	# The opponent finishes; game 1; the rewards page's top bar.
	guard = 0
	while not host.series.draft_complete(1) and guard < 80:
		host.handle(1, {"t": "draft_pick", "index": 0})
		guard += 1
	host.handle(1, {"t": "draft_confirm"})
	_view_seat(0)
	await _wait(5.0)
	_check("game 1 started", String(host.series.stage) == Series.STAGE_GAME, String(host.series.stage))
	host.handle(0, {"t": "concede"})
	await _wait(4.5)
	await _away()
	_check("rewards page", String(host.series.stage) == Series.STAGE_REWARDS, String(host.series.stage))
	await _snap("11_rewards_top_bar")
	await _click(_centre(gs.overlays.overlay.cog))
	await _wait(0.6)
	await _snap("12_rewards_cog_menu_open")
	gs.menu.close_menu()
	await _wait(0.4)
