extends GdUnitTestSuite
## Owner feedback of 6 Dec 2026 on the between-game Rewards screens (design/ui-feedback-2026-12-06.md, owner's
## answer "Rewards too"): "Choose your spoils" has no Claim button, a click on an offered card claims it into
## the deck (P8), no kind line under the cards (P7) and bigger cards closer together (P11); Change basic units
## has no current / now / after text (P12, P14) and still changes every basic unit.

const DIR := "user://test_saves_offers_1206"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A hot-seat series at the rewards stage after game 1 (seat 1 won), before any screen sees it.
func _series_at_rewards() -> Series:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	return s


func _host(s: Series) -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"resume": s})
	return host


func _screen(host: LocalHost, sz: Vector2 = Vector2(1600, 1000)) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	return gs


func _settle() -> void:
	for i in 4:
		await await_idle_frame()


func _box(gs: GameScreen) -> Control:
	return gs.overlays.overlay_box


func _offer_cards(gs: GameScreen) -> Array:
	return _box(gs).find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("reward_offer"))


## Opens the Unit draft offer for seat 0 (spends its pick at the authority, as Draft Unit does).
func _open_offer(host: LocalHost) -> void:
	host.handle(0, {"t": "reward_type", "category": "unit"})
	await _settle()


func test_spoils_page_has_no_claim_button_and_no_kind_lines() -> void:
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	# Act
	await _open_offer(host)
	# Assert
	var offer := _box(gs).find_child("DraftOffer", true, false) as SpoilsOffer
	assert_object(offer).is_not_null()
	assert_int(_offer_cards(gs).size()).is_equal(3)
	assert_object(_box(gs).find_child("ClaimReward", true, false)).is_null()
	assert_array(offer.find_children("*", "Label", true, false)).is_empty()
	for w in offer.cards:
		assert_bool((w as CardWidget).selected).is_false()


func test_click_on_an_offered_card_adds_it_to_the_deck() -> void:
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	await _open_offer(host)
	var w: CardWidget = _offer_cards(gs)[1]
	var id := int(w.view["id"])
	var before: int = s.decks[0].count(id)
	# Act: one click (reduce motion: the take is sent at once).
	w.pressed.emit(w)
	await _settle()
	# Assert
	assert_int(s.decks[0].count(id)).is_equal(before + 1)
	assert_bool(bool(s.rewards[0]["pending"])).is_false()


func test_double_click_on_an_offered_card_takes_one_copy() -> void:
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	await _open_offer(host)
	var w: CardWidget = _offer_cards(gs)[0]
	var id := int(w.view["id"])
	var before: int = s.decks[0].size()
	w.pressed.emit(w)
	w.pressed.emit(w)
	await _settle()
	assert_int(s.decks[0].size()).is_equal(before + 1)
	assert_int(s.decks[0].count(id)).is_greater(0)


func test_spoils_cards_fill_the_centre_with_the_tight_gap() -> void:
	# RW1 (owner, 7 Dec 2026): the offer shows in the rewards page's centre, in the banners' place (no page of
	# its own): the three cards side by side across the centre column, the tight gap between them.
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	# Act
	await _open_offer(host)
	# Assert
	var offer := _box(gs).find_child("DraftOffer", true, false) as SpoilsOffer
	var cards := _offer_cards(gs)
	var pane := _box(gs).find_child("RewardPane", true, false) as Control
	assert_object(pane).is_not_null()
	assert_bool(offer.is_ancestor_of(cards[0]) and pane.is_ancestor_of(offer)).is_true()
	for c in cards:
		assert_bool(pane.get_global_rect().grow(SpoilsOffer.HALO_PAD + 1.0).encloses((c as Control).get_global_rect())).is_true()
	var a := (cards[0] as Control).get_global_rect()
	var b := (cards[1] as Control).get_global_rect()
	assert_float(b.position.x - a.end.x).is_equal_approx(SpoilsOffer.GAP, 1.0)
	# Width-limited: the three cards and their gaps span the centre column.
	assert_float((cards[2] as Control).get_global_rect().end.x - a.position.x).is_equal_approx(offer.size.x, 2.0)


func test_change_basics_has_no_current_now_or_after_text_and_still_changes() -> void:
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	gs.overlays.rewards.choose_mode("basic")
	await _settle()
	var picker := _box(gs).find_child("BasicUnitPicker", true, false) as BasicUnitPicker
	assert_object(picker).is_not_null()
	var to_type := "Fire" if picker.current_type != "Fire" else "Water"
	# Act
	picker.choose(to_type, picker.race)
	await _settle()
	# Assert: no caption names the current / now / after unit.
	for l in picker.find_children("*", "Label", true, false):
		var t := (l as Label).text.to_lower()
		assert_bool("current" in t or "now" in t or "after" in t).override_failure_message(t).is_false()
	# Behaviour kept: Change turns every basic unit into the choice.
	var ok := _box(gs).find_child("RewardConfirm", true, false) as BaseButton
	assert_bool(ok.disabled).is_false()
	ok.pressed.emit()
	await _settle()
	var basics: Array = s.decks[0].filter(func(id): return String(CardDB.get_def(int(id)).get("category", "")) == "basic_unit")
	assert_bool(basics.is_empty()).is_false()
	for id in basics:
		assert_str(String(CardDB.get_def(int(id)).get("type", ""))).is_equal(to_type)
