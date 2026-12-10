extends GdUnitTestSuite
## The campaign rest site (owner, 10 Dec 2026 b, #10; design rest.png) on the real GameScreen bound to a LocalHost:
## "instead of just healing you and moving on they should let you do what's on the designs". Three medallions (Heal,
## Duplicate, Upgrade) with their gold prices, locked when the gold is short, ticked once taken (once per visit);
## Duplicate and Upgrade open the rewards page's own pickers; Finish ends the room. A rest never goes straight back to
## the map (the old behaviour with too little gold).

const DIR := "user://test_saves_campaign_rest_site"
const SEED := "RESTPAGE"

var host: LocalHost


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	CampaignRun.delete_save()


func after_test() -> void:
	CampaignRun.delete_save()
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A rest room of run SEED at `hp` HP with `gold`, on the game screen.
func _rest_screen(hp: int, gold: int) -> GameScreen:
	var run := CampaignRun.create(SEED)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5, 38, 38]
	run.upgrades = [[], [], [], [], [], [], []]
	run.hp = hp
	run.gold = gold
	run.current = 0
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start(run.series_config("rest", 0))
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 3:
		await await_idle_frame()
	return gs


func _site(gs: GameScreen) -> RestSiteView:
	return gs.overlays.overlay_box.find_child("RestSite", true, false) as RestSiteView


func _state(gs: GameScreen, key: String) -> String:
	return (_site(gs).options[key] as RestSiteView.RestOption).state


func _settle() -> void:
	for i in 3:
		await await_idle_frame()


func test_the_rest_page_shows_three_medallions_with_their_prices_and_upgrade_locked_when_short() -> void:
	# Arrange / act: 42 HP, 120 gold (the design's case).
	var gs := await _rest_screen(42, 120)
	# Assert: the rest site, not the rewards' columns; Heal and Duplicate ready, Upgrade locked.
	assert_object(_site(gs)).is_not_null()
	assert_object(gs.overlays.overlay_box.find_child("RewardMenu", true, false)).is_null()
	assert_str(_state(gs, "heal")).is_equal("ready")
	assert_str(_state(gs, "duplicate")).is_equal("ready")
	assert_str(_state(gs, "upgrade")).is_equal("locked")
	var price := _site(gs).options["upgrade"].find_child("Figure", true, false) as Label
	assert_str(price.text).is_equal(GemBank.text(int(CampaignRun.settings()["rest_costs"]["upgrade"])))
	# The run's HP and gold in the top bar, once each; the road's title.
	var bar: Control = gs.overlays.overlay.top_bar
	assert_int(bar.find_children("StatGold", "", true, false).size()).is_equal(1)
	assert_int(bar.find_children("StatHP", "", true, false).size()).is_equal(1)
	assert_object(_site(gs).finish).is_not_null()


func test_a_rest_with_too_little_gold_stays_until_finish() -> void:
	# Arrange / act: no gold at all (before 10 Dec 2026 b the rest went straight back to the map).
	var gs := await _rest_screen(30, 0)
	await _settle()
	# Assert: still on the rest site, everything locked.
	assert_str(host.series.stage).is_equal(Series.STAGE_REWARDS)
	for k in ["heal", "duplicate", "upgrade"]:
		assert_str(_state(gs, k)).override_failure_message(k).is_equal("locked")
	# Finish ends the room.
	_site(gs).finish.pressed.emit()
	await _settle()
	assert_str(host.series.stage).is_equal(Series.STAGE_OVER)


func test_heal_is_taken_at_once_and_ticked() -> void:
	# Arrange
	var gs := await _rest_screen(30, 120)
	# Act
	(_site(gs).options["heal"] as RestSiteView.RestOption)._press()
	await _settle()
	# Assert: 20 HP back, its price spent, the medallion spent; the others still ready.
	assert_int(host.series.campaign_hp).is_equal(50)
	assert_int(host.series.campaign_gold).is_equal(120 - int(CampaignRun.settings()["rest_costs"]["heal"]))
	assert_str(_state(gs, "heal")).is_equal("spent")
	assert_str(_state(gs, "duplicate")).is_equal("ready")
	# Pressing it again does nothing.
	(_site(gs).options["heal"] as RestSiteView.RestOption)._press()
	await _settle()
	assert_int(host.series.campaign_hp).is_equal(50)


func test_heal_at_full_hp_is_unavailable() -> void:
	var gs := await _rest_screen(60, 500)
	assert_str(_state(gs, "heal")).is_equal("none")


func test_duplicate_opens_the_rewards_deck_picker_and_back_spends_nothing() -> void:
	# Arrange
	var gs := await _rest_screen(60, 500)
	# Act: open it.
	(_site(gs).options["duplicate"] as RestSiteView.RestOption)._press()
	await _settle()
	# Assert: the rewards page's deck grid (DeckPick) with Back and the action; the medallions gone.
	var box := gs.overlays.overlay_box
	assert_object(box.find_child("RestPicker", true, false)).is_not_null()
	assert_object(box.find_child("DeckPick", true, false)).is_not_null()
	assert_object(box.find_child("RewardConfirm", true, false)).is_not_null()
	assert_object(_site(gs).block.find_child("Rest_heal", true, false)).is_null()
	# Back: the medallions again, nothing spent.
	(box.find_child("RestPickBack", true, false) as BaseButton).pressed.emit()
	await _settle()
	assert_object(gs.overlays.overlay_box.find_child("RestPicker", true, false)).is_null()
	assert_str(_state(gs, "duplicate")).is_equal("ready")
	assert_int(host.series.campaign_gold).is_equal(500)


func test_duplicating_a_card_adds_the_copy_and_returns_to_the_medallions() -> void:
	# Arrange
	var gs := await _rest_screen(60, 500)
	(_site(gs).options["duplicate"] as RestSiteView.RestOption)._press()
	await _settle()
	var panels := gs.overlays.rewards
	var groups := GameRewardPanels.deck_groups(gs.view["deck"], true)
	var pick: Dictionary = groups[groups.size() - 1]
	# Act: pick the copy and confirm.
	panels.toggle_remove(String(pick["key"]))
	panels._sync_confirm()
	panels.confirm_button().pressed.emit()
	await _settle()
	# Assert
	assert_int((host.series.decks[0] as Array).size()).is_equal(8)
	assert_int((host.series.decks[0] as Array).count(int(pick["id"]))).is_equal(int(pick["count"]) + 1)
	assert_int(host.series.campaign_gold).is_equal(500 - int(CampaignRun.settings()["rest_costs"]["duplicate"]))
	assert_object(gs.overlays.overlay_box.find_child("RestPicker", true, false)).is_null()
	assert_str(_state(gs, "duplicate")).is_equal("spent")


func test_upgrade_shows_its_roll_then_returns_to_the_medallions() -> void:
	# Arrange
	var gs := await _rest_screen(60, 500)
	(_site(gs).options["upgrade"] as RestSiteView.RestOption)._press()
	await _settle()
	var panels := gs.overlays.rewards
	for g in GameRewardPanels.deck_groups(gs.view["deck"], true):
		if CardStamps.can_upgrade(String(g["card"].get("category", "")), g["upgrades"]):
			panels.toggle_remove(String(g["key"]))
			break
	panels._sync_confirm()
	# Act: the card chosen: the gold spent, the roll (no Back: one seal must be taken).
	panels.confirm_button().pressed.emit()
	await _settle()
	assert_object(gs.overlays.overlay_box.find_child("UpgradeRoll", true, false)).is_not_null()
	assert_object(gs.overlays.overlay_box.find_child("RestPickBack", true, false)).is_null()
	assert_bool(panels.pick_upgrade(0, GameRewardPanels.upgrade_sig(gs.view["rewards"]))).is_true()
	await _settle()
	# Assert
	assert_str(_state(gs, "upgrade")).is_equal("spent")
	assert_int(host.series.campaign_gold).is_equal(500 - int(CampaignRun.settings()["rest_costs"]["upgrade"]))
	assert_bool(host.series.deck_upgrades[0].any(func(u): return not (u as Array).is_empty())).is_true()


func test_a_locked_medallion_does_nothing() -> void:
	var gs := await _rest_screen(30, 40)
	(_site(gs).options["upgrade"] as RestSiteView.RestOption)._press()
	await _settle()
	assert_object(gs.overlays.overlay_box.find_child("RestPicker", true, false)).is_null()
	assert_int(host.series.campaign_gold).is_equal(40)
