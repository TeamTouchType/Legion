extends GdUnitTestSuite
## Campaign runs through the real Main scene (owner feedback, 9 Dec 2026): a run is saved before its opening draft
## has a single pick, so leaving the draft cannot re-roll it; and leaving to the menu drops the run being played, so a
## lost fight's pending Defeat page cannot show over the menu or a new run.

var main: Node


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_main"
	PlayerProgress.persist = false
	CampaignRun.delete_save()
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func after_test() -> void:
	CampaignRun.delete_save()


func _wait_until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs and not cond.call():
		await await_millis(50)
		t += 0.05
	return cond.call()


func test_new_run_is_saved_before_any_draft_pick() -> void:
	# Arrange / act: a new run from a seed, nothing drafted yet.
	main._new_campaign("SAVEDRAF")
	assert_bool(await _wait_until(func(): return main.local_host != null, 4.0)).is_true()
	# Assert: the run is on disk, still in its draft, with no deck.
	assert_bool(CampaignRun.has_saved()).is_true()
	var saved := CampaignRun.load_saved()
	assert_str(saved.seed_code).is_equal("SAVEDRAF")
	assert_str(saved.state).is_equal("draft")
	assert_bool(saved.deck.is_empty()).is_true()


func test_resuming_a_run_left_in_its_draft_offers_the_same_cards() -> void:
	# Arrange: a run's opening draft, and its first offer.
	main._new_campaign("SAMEDRAF")
	assert_bool(await _wait_until(func(): return main.local_host != null, 4.0)).is_true()
	var first: Dictionary = (main.local_host.series.draft[0]["offers"] as Dictionary).duplicate(true)
	# Act: leave to the menu, then resume the saved run.
	main._show_menu()
	await await_idle_frame()
	main._campaign_draft(CampaignRun.load_saved())
	assert_bool(await _wait_until(func(): return main.local_host != null, 4.0)).is_true()
	# Assert: the same offer, not a new roll.
	assert_dict(main.local_host.series.draft[0]["offers"]).is_equal(first)


func test_leaving_to_the_menu_drops_the_run_being_played() -> void:
	# Arrange: a run being played.
	main._new_campaign("DROPRUN2")
	assert_bool(await _wait_until(func(): return main.campaign != null, 4.0)).is_true()
	# Act
	main._show_menu()
	# Assert: no run is current, so a pending fight end (Defeat after its hold) finds nothing to show.
	assert_object(main.campaign).is_null()
