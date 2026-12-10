extends GdUnitTestSuite
## A campaign room's rewards page on the real GameScreen bound to a LocalHost (owner feedback, 10 Dec 2026):
## - "for both rewards and draft the map button should be in the top right with a map icon next to appendix": the page
##   top bar's map icon (ViewMapTool, left of the appendix book), no View map button in the footer;
## - "for draft a card we should not have just 'all cards' as the option, we should show the different categories
##   pennants like regular series rewards".

const DIR := "user://test_saves_campaign_rewards_page"
const SEED := "REWPAGE2"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	CampaignRun.delete_save()


func after_test() -> void:
	CampaignRun.delete_save()
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


var host: LocalHost


## A won fight of run SEED on its rewards, with `gold` to spend (the room's own pay added).
func _rewards_screen(gold: int = 300) -> GameScreen:
	var run := CampaignRun.create(SEED)
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	run.gold = gold
	run.save()
	var room: int = run.reachable()[0]
	run.enter(room)
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start(run.series_config("combat", room))
	host.handle(1, {"t": "concede"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 3:
		await await_idle_frame()
	return gs


func test_the_rewards_page_has_the_map_icon_next_to_the_appendix_and_no_footer_map_button() -> void:
	# Arrange / act
	var gs := await _rewards_screen()
	var asked := [0]
	gs.view_map_requested.connect(func(): asked[0] += 1)
	# Assert: the icon in the top bar, just left of the appendix book.
	var tools: Control = gs.overlays.overlay.tools
	var names := tools.get_children().map(func(c): return String(c.name))
	# Map, then the deck (owner, 10 Dec 2026), then the appendix book.
	assert_array(names).is_equal(["ViewMapTool", "ViewDeckTool", "AppendixTool"])
	assert_object(gs.overlays.overlay_box.find_child("ViewMapButton", true, false)).is_null()
	(tools.find_child("ViewMapTool", false, false) as BaseButton).pressed.emit()
	assert_int(asked[0]).is_equal(1)


func test_draft_a_card_shows_the_category_pennants_of_series_rewards() -> void:
	# Arrange
	var gs := await _rewards_screen()
	var panels := gs.overlays.rewards
	# Act: open Draft a card.
	panels.mode = "draft"
	gs.overlays.refresh()
	await await_idle_frame()
	# Assert: one pennant per series category, no "All cards".
	var row := gs.overlays.overlay_box.find_child("CategoryBanners", true, false) as Control
	assert_object(row).is_not_null()
	var keys := row.get_children().map(func(c): return String(c.name))
	assert_array(keys).is_equal(Series.REWARD_TYPES.map(func(k): return "Type_" + k))
	assert_object(row.find_child("Type_all", false, false)).is_null()
	# Drafting a category offers its cards.
	assert_bool(panels.draft_category("spell")).is_true()
	await await_millis(int(GameRewardPanels.BANNER_EXIT * 1000.0) + 200)
	var r: Dictionary = gs.view["rewards"]
	assert_str(String(r["offer_type"])).is_equal("spell")
	assert_bool((r["offer"] as Array).all(func(c): return String(c["category"]) == "spell")).is_true()


## Owner, 10 Dec 2026: the map, deck, appendix and cog icons of the top bar evenly spaced; the deck is one of them (no
## footer View deck in a campaign room).
func test_the_top_bar_icons_are_evenly_spaced_with_the_deck_beside_the_appendix() -> void:
	# Arrange / act
	var gs := await _rewards_screen()
	await await_idle_frame()
	# Assert
	var tools: Control = gs.overlays.overlay.tools
	var names := tools.get_children().map(func(c): return String(c.name))
	assert_array(names).is_equal(["ViewMapTool", "ViewDeckTool", "AppendixTool"])
	assert_object(gs.overlays.overlay_box.find_child("ViewDeckButton", true, false)).is_null()
	var icons: Array = tools.get_children() + [gs.overlays.overlay.cog]
	var gaps := []
	for i in range(1, icons.size()):
		gaps.append((icons[i] as Control).get_global_rect().position.x - (icons[i - 1] as Control).get_global_rect().end.x)
	for g in gaps:
		assert_float(float(g)).override_failure_message(str(gaps)).is_equal_approx(float(SeriesPage.TOOL_GAP), 0.5)
	# The deck icon opens the deck.
	(tools.find_child("ViewDeckTool", false, false) as BaseButton).pressed.emit()
	await await_idle_frame()
	assert_int(gs.find_children("*", "GiltModal", true, false).size()).is_greater(0)


## Owner, 10 Dec 2026: "If a player can't afford any of the rewards we shouldn't show them the 'rewards chosen' page we
## should just send them to the map direct": with the free card claimed and less gold than any paid reward costs, the
## rewards finish by themselves (Main then goes to the map).
func test_rewards_finish_by_themselves_when_nothing_is_affordable() -> void:
	# Arrange: a won fight's rewards, 50 gold left (every paid reward costs 100 or more).
	var gs := await _rewards_screen(0)
	host.series.rewards[0]["left"] = 50
	gs.overlays.refresh()
	await await_idle_frame()
	assert_str(host.series.stage).is_equal(Series.STAGE_REWARDS)   # the free card is still there to claim
	# Act: claim it.
	host.handle(0, {"t": "reward_claim", "index": 0})
	for i in 3:
		await await_idle_frame()
	# Assert: the room is over (no "Rewards chosen" page waiting for a Continue).
	assert_str(host.series.stage).is_equal(Series.STAGE_OVER)
	assert_object(gs.overlays.overlay_box.find_child("RewardsSpent", true, false)).is_null()


func test_rewards_stay_while_something_is_affordable() -> void:
	# Arrange / act: the free card claimed, 100 gold left (Draft a card and Remove a card cost 100).
	var gs := await _rewards_screen(0)
	host.series.rewards[0]["left"] = 100
	host.handle(0, {"t": "reward_claim", "index": 0})
	for i in 3:
		await await_idle_frame()
	# Assert
	assert_str(host.series.stage).is_equal(Series.STAGE_REWARDS)
	assert_object(gs).is_not_null()
