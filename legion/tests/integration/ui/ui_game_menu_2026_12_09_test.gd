extends GdUnitTestSuite
## Owner feedback of 9 Dec 2026 on the in-game menu and every leave / forfeit prompt
## (design/ui-feedback-2026-12-09-menus.md), on the real GameScreen bound to a LocalHost:
## - the menu wears the cog dropdown's rows (GiltDropdown.Row); Return to menu, Concede game (Quit campaign) and
##   Quit to desktop are the red group, together under a divider at the bottom;
## - in a campaign "Quit campaign" replaces "Concede game" and abandons the run; the run's seed shows in the top strip;
## - each situation's dialog (GameMenu.leave_plan): forfeits are named, nothing claims a save that does not happen.

const DIR := "user://test_saves_menu_1209"
const SEED := "TESTRUN2"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	CampaignRun.delete_save()


func after_test() -> void:
	CampaignRun.delete_save()
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A screen on a bot-style series (best of `bo`) played to `stage` ("decks", "game", "rewards").
func _series_screen(stage: String, bo: int = 3) -> GameScreen:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 31, "best_of": bo, "deck_mode": "starter", "names": ["Player", "Bot"], "mode": "bot"})
	if stage != "decks":
		host.handle(0, {"t": "pick_starter", "index": 0})
		host.handle(1, {"t": "pick_starter", "index": 1})
	if stage == "rewards":
		host.handle(1, {"t": "concede"})
	return await _attach(host)


## A screen on a campaign room of run SEED: "draft", "combat" or "rest". The run is saved (as on the map).
func _campaign_screen(kind: String) -> GameScreen:
	var run := CampaignRun.create(SEED)
	run.state = "map"
	run.deck = [1, 2, 3]
	run.save()
	var room := -1
	for r in run.map["rooms"]:
		if String(r["kind"]) == "combat" and room == -1:
			room = int(r["id"])
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start(run.series_config(kind, room))
	return await _attach(host)


func _attach(host: LocalHost) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await await_idle_frame()
	return gs


## Visible menu rows, top to bottom, by key.
func _shown(gs: GameScreen) -> Array:
	var out := []
	for c in gs.menu.menu_body.get_children():
		if c is GiltDropdown.Row and (c as Control).visible:
			out.append((c as GiltDropdown.Row).id)
	return out


func _texts(d: ConfirmDialog) -> Array:
	return d.choices.map(func(c): return String(c["text"]))


func _styles(d: ConfirmDialog) -> Array:
	return d.choices.map(func(c): return String(c["style"]))


func _labels(plan: Dictionary) -> Array:
	return (plan["choices"] as Array).map(func(c): return String(c[0]))


# ---------------------------------------------------------------- the menu

func test_duel_menu_has_the_red_group_at_the_bottom_under_a_divider() -> void:
	# Arrange
	var gs := await _series_screen("game")
	# Act
	gs.menu.refresh_items()
	# Assert: Settings above; Return to menu, Concede game and Quit to desktop together at the bottom.
	assert_array(_shown(gs)).is_equal(["settings", "return", "concede", "quit"])
	var body := gs.menu.menu_body
	var divider := body.find_child("DangerDivider", false, false) as Control
	assert_object(divider).is_not_null()
	assert_int(divider.get_index()).is_greater(gs.menu.item("settings").get_index())
	for k in GameMenu.DANGER_ITEMS:
		assert_int(gs.menu.item(k).get_index()).is_greater(divider.get_index())


func test_red_group_rows_are_danger_and_the_rest_are_not() -> void:
	var gs := await _series_screen("game")
	for k in ["return", "concede", "abandon", "quit"]:
		assert_bool(gs.menu.item(k).danger).override_failure_message(k).is_true()
	for k in ["settings", "spectators", "stop"]:
		assert_bool(gs.menu.item(k).danger).override_failure_message(k).is_false()
	# The ember red of the Danger family (FieldButton / GiltButton "danger").
	assert_str(GiltDropdown.Row.DANGER.to_html(false)).is_equal("e8564a")


func test_menu_rows_use_the_cog_dropdown_look() -> void:
	var gs := await _series_screen("game")
	gs.menu.toggle()
	await await_idle_frame()
	assert_bool(gs.menu.game_menu is GiltPanel).is_true()
	assert_bool(gs.menu.item("settings") is GiltDropdown.Row).is_true()
	assert_str(gs.menu.item("settings").icon_name).is_equal("settings")
	# The notch sits on the top edge under the Menu button's centre.
	var mb := gs.menu.menu_button.get_global_rect()
	var n := gs.menu.notch.get_global_rect()
	assert_float(absf(n.get_center().x - mb.get_center().x)).is_less_equal(1.5)
	assert_float(absf(n.get_center().y - gs.menu.game_menu.get_global_rect().position.y)).is_less_equal(1.0)
	gs.menu.close_menu()


func test_down_key_focuses_the_first_row_and_enter_presses_it() -> void:
	var gs := await _series_screen("game")
	gs.menu.toggle()
	await await_idle_frame()
	assert_bool(gs.menu.nav_key(KEY_DOWN)).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("settings"))
	assert_bool(gs.menu.nav_key(KEY_UP)).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("quit"))
	gs.menu.nav_key(KEY_UP)   # the row above Quit to desktop
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("concede"))
	gs.menu.close_menu()


func test_campaign_fight_offers_quit_campaign_instead_of_concede() -> void:
	var gs := await _campaign_screen("combat")
	gs.menu.refresh_items()
	assert_array(_shown(gs)).is_equal(["settings", "return", "abandon", "quit"])
	assert_str(gs.menu.item("abandon").label).is_equal("Quit campaign")


func test_campaign_rest_and_draft_offer_quit_campaign_too() -> void:
	for kind in ["rest", "draft"]:
		var gs := await _campaign_screen(kind)
		gs.menu.refresh_items()
		assert_array(_shown(gs)).override_failure_message(kind).is_equal(["settings", "return", "abandon", "quit"])


func test_campaign_fight_shows_the_run_seed_in_the_top_strip() -> void:
	var gs := await _campaign_screen("combat")
	gs.menu.refresh_items()
	assert_bool(gs.menu.seed_chip.is_visible_in_tree()).is_true()
	assert_str(gs.menu.seed_label.text).is_equal("TEST-RUN2")
	assert_bool(gs.menu.top_strip.is_ancestor_of(gs.menu.seed_chip)).is_true()
	# Top right: left of the Menu button, level with it.
	var s := gs.menu.seed_chip.get_global_rect()
	var mb := gs.menu.menu_button.get_global_rect()
	assert_float(s.end.x).is_less_equal(mb.position.x)
	assert_float(s.position.x).is_greater(gs.size.x / 2.0)
	assert_float(absf(s.get_center().y - mb.get_center().y)).is_less_equal(2.0)


func test_no_seed_outside_a_campaign() -> void:
	var gs := await _series_screen("game")
	gs.menu.refresh_items()
	assert_bool(gs.menu.seed_chip.visible).is_false()


func test_quit_campaign_asks_in_red_then_deletes_the_run_and_leaves() -> void:
	# Arrange
	var gs := await _campaign_screen("combat")
	var left := [false]
	gs.leave_to_menu.connect(func(): left[0] = true)
	assert_bool(CampaignRun.has_saved()).is_true()
	# Act
	gs.menu.item("abandon").pressed.emit()
	var d := gs.menu.dialog()
	# Assert: a red Abandon, Keep playing; pressing it removes the run's save and leaves.
	assert_str(d.modal.title_label.text).is_equal(GameMenu.ABANDON_RUN_TITLE)
	assert_array(_texts(d)).is_equal(["Abandon", "Keep playing"])
	assert_array(_styles(d)).is_equal(["danger", ""])
	d.press("Abandon")
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_bool(left[0]).is_true()


func test_leaving_a_campaign_fight_keeps_the_run_and_claims_no_save() -> void:
	var gs := await _campaign_screen("combat")
	var left := [false]
	gs.leave_to_menu.connect(func(): left[0] = true)
	gs.menu.confirm_forfeit(false)
	var d := gs.menu.dialog()
	assert_array(_texts(d)).is_equal(["Leave", "Keep playing"])
	assert_bool(_texts(d).any(func(t): return String(t).contains("Save"))).is_false()
	assert_str(String(d.find_child("Message", true, false).text)).is_equal(GameMenu.RUN_RESUMES % "fight")
	d.press("Leave")
	assert_bool(left[0]).is_true()
	assert_bool(CampaignRun.has_saved()).is_true()   # the run is still there, at the map


func test_concede_line_only_when_the_series_goes_on() -> void:
	assert_str(GameMenu.concede_text({"best_of": 1, "scores": [0, 0], "you": 0})).is_equal("")
	assert_str(GameMenu.concede_text({"best_of": 3, "scores": [0, 0], "you": 0})).is_equal("The series goes on.")
	assert_str(GameMenu.concede_text({"best_of": 3, "scores": [1, 1], "you": 0})).is_equal("")   # decides it
	assert_str(GameMenu.concede_text({"best_of": 5, "scores": [0, 1], "you": 1})).is_equal("The series goes on.")


# ---------------------------------------------------------------- leave_plan per situation

func test_plan_mid_duel_names_the_forfeit() -> void:
	var p3 := GameMenu.leave_plan({"stage": "game", "best_of": 3}, false)
	assert_str(p3["title"]).is_equal("Forfeit the series?")
	assert_array(_labels(p3)).is_equal(["Forfeit and leave", "Keep playing"])
	var p1 := GameMenu.leave_plan({"stage": "game", "best_of": 1}, true)
	assert_str(p1["title"]).is_equal("Forfeit the game?")
	assert_array(_labels(p1)).is_equal(["Forfeit and quit", "Keep playing"])
	assert_str(p1["choices"][0][2]).is_equal("danger")


func test_plan_deck_choice_abandons_without_explanation() -> void:
	var p := GameMenu.leave_plan({"stage": "decks", "best_of": 3}, false)
	assert_str(p["title"]).is_equal("Abandon the series?")
	assert_str(p["text"]).is_equal("")
	assert_array(_labels(p)).is_equal(["Abandon and leave", "Keep playing"])


func test_plan_between_duels_saves_in_primary_or_forfeits_in_red() -> void:
	var p := GameMenu.leave_plan({"stage": "rewards", "best_of": 3, "at_checkpoint": true}, false)
	assert_str(p["title"]).is_equal("Leave the series?")
	assert_array(_labels(p)).is_equal(["Save and leave", "Forfeit and leave", "Keep playing"])
	assert_array((p["choices"] as Array).map(func(c): return c[2])).is_equal(["primary", "danger", ""])


func test_plan_campaign_rooms_never_claim_a_save() -> void:
	for kind in ["combat", "rest"]:
		for stage in ["game", "rewards"]:
			var p := GameMenu.leave_plan({"stage": stage, "mode": "campaign", "at_checkpoint": stage == "rewards",
				"campaign": {"kind": kind}}, false)
			assert_bool(_labels(p).any(func(t): return String(t).contains("Save"))).override_failure_message(kind).is_false()
			assert_str(p["text"]).is_equal(GameMenu.RUN_RESUMES % ("rest" if kind == "rest" else "fight"))
			assert_str(p["choices"][0][2]).is_equal("danger")
	var q := GameMenu.leave_plan({"stage": "game", "mode": "campaign", "campaign": {"kind": "combat"}}, true)
	assert_str(q["title"]).is_equal("Quit to desktop?")
	assert_array(_labels(q)).is_equal(["Quit", "Keep playing"])


func test_plan_campaign_opening_draft_resumes_the_saved_run_there() -> void:
	# The run is saved before its opening draft (owner, 9 Dec 2026): leaving keeps it, back at the draft.
	var p := GameMenu.leave_plan({"stage": "decks", "mode": "campaign", "campaign": {"kind": "draft"}}, false)
	assert_str(p["title"]).is_equal("Return to menu?")
	assert_str(p["text"]).is_equal(GameMenu.RUN_RESUMES_DRAFT)
	assert_array(_labels(p)).is_equal(["Leave", "Keep playing"])
	assert_str(p["choices"][0][1]).is_equal("leave")


func test_plan_leaves_at_once_when_nothing_is_lost() -> void:
	assert_dict(GameMenu.leave_plan({"stage": "game", "best_of": 3}, false, true)).is_empty()            # spectator
	assert_dict(GameMenu.leave_plan({"stage": "game", "mode": "tutorial", "tutorial": {}}, false)).is_empty()
	assert_dict(GameMenu.leave_plan({"stage": "over", "best_of": 3}, true)).is_empty()
	assert_dict(GameMenu.leave_plan({"stage": "game", "best_of": 3, "net": {"host_gone": true}}, false)).is_empty()


func test_tutorial_menu_offers_no_concede() -> void:
	var gs := await _series_screen("game")
	gs.view["tutorial"] = {"lesson": 0, "step": 0}
	gs.menu.refresh_items()
	assert_bool(gs.menu.item("concede").visible).is_false()
