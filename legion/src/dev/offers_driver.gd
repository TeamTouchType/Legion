extends "res://src/dev/series_gilt_driver.gd"
## Development-only driver behind src/dev/offers_shots.gd: the Rewards' Draft a card banners, "Choose your
## spoils" (rest, hover, after a click claims), Change basic units (rest, hover), and the draft's offer of three
## (rest, hover, the next offer after a click), its Change basic units and its bonus offer of two.


func run_offers(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	if only == "" or only == "rewards":
		await _rewards()
	if only == "" or only == "draft":
		await _draft_offers()
	print("OFFERS SHOTS DONE: ", checks.filter(func(c): return not c["ok"]).size(), " failed checks")
	for c in checks:
		if not c["ok"]:
			print("FAILED CHECK ", c)
	get_tree().quit()


func _away() -> void:
	await _move(Vector2(800, 996))


func _rewards() -> void:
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
	await _wait(1.0)
	var ready := _find("ReadyButton") as Control
	if ready != null:
		await _click(_centre(ready))
	await _wait(4.5)
	host.handle(0, {"t": "concede"})
	await _wait(4.0)
	_view_seat(0)
	await _wait(0.6)
	_check("rewards shown", String(host.series.stage) == Series.STAGE_REWARDS, String(host.series.stage))
	await _away()
	await _snap("offers-rewards-draft-a-card")
	var rw := gs.overlays.rewards
	# Change basic units: another Type, then hover the after card.
	rw.choose_mode("basic")
	await _wait(0.5)
	var picker := _find("BasicUnitPicker") as BasicUnitPicker
	var to := "Fire" if picker != null and picker.current_type != "Fire" else "Water"
	var t := _find("Type_" + to) as Control
	if t != null:
		await _click(_centre(t))
	await _away()
	await _snap("offers-rewards-change-basics")
	var after := _find("AfterCard") as Control
	if after != null:
		await _move(_centre(after))
		await _wait(0.6)
		await _snap("offers-rewards-change-basics-hover")
	await _away()
	# Draft a card: Unit, then the spoils page.
	rw.choose_mode("draft")
	await _wait(0.5)
	var ok := _find("RewardConfirm") as BaseButton
	if ok != null and not ok.disabled:
		await _click(_centre(ok))
	await _away()
	await _wait(1.4)
	var offer := _find("DraftOffer") as SpoilsOffer
	_check("spoils page shown", offer != null)
	await _snap("offers-rewards-spoils")
	if offer != null and offer.cards.size() > 1:
		await _move(_centre(offer.cards[1]))
		await _wait(0.7)
		await _snap("offers-rewards-spoils-hover")
		var before := (host.series.decks[0] as Array).size()
		await _click(_centre(offer.cards[1]))
		await _away()
		await _wait(1.2)
		_check("click claimed the card", (host.series.decks[0] as Array).size() == before + 1)
		await _snap("offers-rewards-after-claim")


func _draft_offers() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "draft", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	_view_seat(0)
	await _wait(1.4)
	await _away()
	await _snap("offers-draft-offer")
	var offer := _find("Offer") as SpoilsOffer
	_check("draft offer shown", offer != null)
	if offer != null and offer.cards.size() > 2:
		await _move(_centre(offer.cards[2]))
		await _wait(0.7)
		await _snap("offers-draft-offer-hover")
		var picked := (host.series.draft[0]["picked"] as Array).size()
		await _click(_centre(offer.cards[2]))
		await _away()
		await _wait(1.4)
		_check("click drafted the card", (host.series.draft[0]["picked"] as Array).size() == picked + 1,
			"(needs the draft side connected to card_claimed)")
		await _snap("offers-draft-offer-next")
	# Draft the rest at the authority: the bonus offer of two.
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.0)
	# Change basic units in the draft: from the Your Deck screen (P9), or the left list on older builds.
	var dv = gs.overlays.decks
	var chip := _find("ChangeBasicComplete") as Control
	if chip == null:
		chip = _find("BasicChip") as Control
	_check("change basics entry shown", chip != null)
	if chip != null:
		await _click(_centre(chip))
	await _wait(0.6)
	var fire := _find("Type_Fire") as Control
	_check("draft change basics shown", fire != null)
	if fire != null:
		await _click(_centre(fire))
	await _away()
	await _snap("offers-draft-change-basics")
	var after := _find("AfterCard") as Control
	if after != null:
		await _move(_centre(after))
		await _wait(0.6)
		await _snap("offers-draft-change-basics-hover")
	await _away()
	var back := _find("BasicBack") as BaseButton
	if back != null:
		await _click(_centre(back))
	await _wait(0.6)
	var bonus := _find("BonusOffer") as SpoilsOffer
	if bonus == null:
		for n in ["AddBonus", "BonusSlot", "OpenBonus"]:
			var b := _find(n) as Control
			if b != null and b.is_visible_in_tree():
				await _click(_centre(b))
				await _wait(0.8)
				break
		bonus = _find("BonusOffer") as SpoilsOffer
	if bonus == null and "_draft_view" in dv:
		dv._draft_view = "bonus"
		gs.overlays.refresh()
		await _wait(0.8)
		bonus = _find("BonusOffer") as SpoilsOffer
	_check("bonus offer shown", bonus != null)
	await _away()
	await _snap("offers-draft-bonus")
	if bonus != null and not bonus.cards.is_empty():
		await _move(_centre(bonus.cards[0]))
		await _wait(0.7)
		await _snap("offers-draft-bonus-hover")
	await _away()
