extends GdUnitTestSuite
## Owner feedback of 9 Dec 2026 on the in-game menu and every leave / forfeit prompt
## (design/ui-feedback-2026-12-09-menus.md), on the real GameScreen bound to a LocalHost:
## - the menu wears the cog dropdown's rows (GiltDropdown.Row); the Menu button is a cog;
## - colour by consequence: Return to menu and Quit to desktop are plain rows at the top when leaving saves or loses
##   nothing, and red under the divider only when leaving forfeits a duel or abandons a series or a campaign;
## - in a campaign "Abandon campaign" replaces "Concede game", always the last row; the run's seed is the menu's
##   first line, not on the field;
## - leaving a campaign duel abandons the run; leaving its rewards or a rest saves the room as done;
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


## A screen on a campaign room of run SEED: "draft", "combat" or "rest" ("won": a combat the bot conceded, on its
## rewards). The run is saved (as on the map).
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
	host.start(run.series_config("combat" if kind == "won" else kind, room))
	if kind == "won":
		host.handle(1, {"t": "concede"})
	return await _attach(host)


func _attach(host: LocalHost) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await await_idle_frame()
	return gs


## Visible menu rows, top to bottom, by key (choices only: the seed line is not one).
func _shown(gs: GameScreen) -> Array:
	var out := []
	for c in gs.menu.menu_body.get_children():
		if c is GiltDropdown.Row and (c as Control).visible and (c as GiltDropdown.Row).active:
			out.append((c as GiltDropdown.Row).id)
	return out


## Visible red rows, top to bottom, by key.
func _red(gs: GameScreen) -> Array:
	return _shown(gs).filter(func(k): return gs.menu.item(k).danger)


## True when every visible red row sits below the shown divider and every plain row above it.
func _split_by_divider(gs: GameScreen) -> bool:
	var div := gs.menu.danger_divider
	for k in _shown(gs):
		var below: bool = gs.menu.item(k).get_index() > div.get_index()
		if below != gs.menu.item(k).danger:
			return false
	return div.visible == not _red(gs).is_empty()


func _texts(d: ConfirmDialog) -> Array:
	return d.choices.map(func(c): return String(c["text"]))


func _styles(d: ConfirmDialog) -> Array:
	return d.choices.map(func(c): return String(c["style"]))


func _labels(plan: Dictionary) -> Array:
	return (plan["choices"] as Array).map(func(c): return String(c[0]))


# ---------------------------------------------------------------- colour by consequence

func test_duel_menu_puts_return_concede_and_quit_in_red_under_the_divider() -> void:
	# Arrange
	var gs := await _series_screen("game")
	# Act
	gs.menu.refresh_items()
	# Assert: Settings above; Main menu, Quit and Concede game red at the bottom, in that order (owner, 10 Dec 2026,
	# b #49: Main menu, Quit, then Concede game or Abandon campaign).
	assert_array(_shown(gs)).is_equal(["settings", "return", "quit", "concede"])
	assert_array(_red(gs)).is_equal(["return", "quit", "concede"])
	assert_bool(_split_by_divider(gs)).is_true()
	# The ember red of the Danger family (FieldButton / GiltButton "danger").
	assert_str(GiltDropdown.Row.DANGER.to_html(false)).is_equal("e8564a")


func test_between_duels_return_and_quit_are_plain_rows_at_the_top() -> void:
	# Arrange
	var gs := await _series_screen("rewards")
	# Act
	gs.menu.refresh_items()
	# Assert: leaving can save here, so nothing is red and there is no red group.
	assert_array(_shown(gs)).is_equal(["settings", "return", "quit"])
	assert_array(_red(gs)).is_empty()
	assert_bool(gs.menu.danger_divider.visible).is_false()


func test_deck_choice_of_a_series_is_red() -> void:
	var gs := await _series_screen("decks")
	gs.menu.refresh_items()
	assert_array(_red(gs)).is_equal(["return", "quit"])
	assert_bool(_split_by_divider(gs)).is_true()


func test_leaving_is_safe_where_nothing_is_lost() -> void:
	assert_bool(GameMenu.leave_is_safe({"stage": "game", "best_of": 3}, true)).is_true()                 # spectator
	assert_bool(GameMenu.leave_is_safe({"stage": "game", "mode": "tutorial", "tutorial": {}})).is_true()
	assert_bool(GameMenu.leave_is_safe({"stage": "over", "best_of": 3})).is_true()
	assert_bool(GameMenu.leave_is_safe({"stage": "rewards", "best_of": 3, "at_checkpoint": true})).is_true()
	assert_bool(GameMenu.leave_is_safe({"stage": "game", "best_of": 3, "net": {"host_gone": true}})).is_true()
	assert_bool(GameMenu.leave_is_safe({"stage": "game", "best_of": 3})).is_false()
	assert_bool(GameMenu.leave_is_safe({"stage": "decks", "best_of": 3})).is_false()


func test_tutorial_menu_is_plain_and_offers_no_concede() -> void:
	var gs := await _series_screen("game")
	gs.view["tutorial"] = {"lesson": 0, "step": 0}
	gs.menu.refresh_items()
	assert_bool(gs.menu.item("concede").visible).is_false()
	assert_array(_red(gs)).is_empty()


func test_campaign_duel_is_red_with_abandon_campaign_last() -> void:
	# Arrange
	var gs := await _campaign_screen("combat")
	# Act
	gs.menu.refresh_items()
	# Assert
	assert_array(_shown(gs)).is_equal(["settings", "return", "quit", "abandon"])
	assert_array(_red(gs)).is_equal(["return", "quit", "abandon"])
	assert_bool(_split_by_divider(gs)).is_true()
	assert_str(gs.menu.item("abandon").label).is_equal("Abandon campaign")
	# Design review M10 (batch 4): the main menu's and the campaign map's words.
	assert_str(gs.menu.item("return").label).is_equal("Main menu")
	assert_str(gs.menu.item("quit").label).is_equal("Quit to desktop")   # 10 Dec 2026 b #49


func test_campaign_stages_that_save_are_plain_with_abandon_campaign_last_in_red() -> void:
	for kind in ["draft", "won", "rest"]:
		var gs := await _campaign_screen(kind)
		gs.menu.refresh_items()
		assert_array(_shown(gs)).override_failure_message(kind).is_equal(["settings", "return", "quit", "abandon"])
		assert_array(_red(gs)).override_failure_message(kind).is_equal(["abandon"])
		assert_bool(_split_by_divider(gs)).override_failure_message(kind).is_true()


func test_abandon_campaign_is_the_last_row_of_the_menu() -> void:
	for kind in ["combat", "won"]:
		var gs := await _campaign_screen(kind)
		gs.menu.refresh_items()
		var last: Control = null
		for c in gs.menu.menu_body.get_children():
			if (c as Control).visible:
				last = c
		assert_object(last).override_failure_message(kind).is_same(gs.menu.item("abandon"))


# ---------------------------------------------------------------- the menu

func test_menu_button_is_the_burger() -> void:
	# Owner, 11 Dec 2026 (#8): the burger menu icon, not the settings cog (9 Dec).
	var gs := await _series_screen("game")
	assert_str(GameMenu.MENU_ICON).is_equal("menu")
	assert_object(gs.menu.menu_button.icon).is_same(Gilt.icon_tex("menu", 17, Color.WHITE))


func test_the_top_strip_icons_sit_in_round_containers() -> void:
	# Owner, 11 Dec 2026 (#24): Menu, Chat and the Appendix book each in a round container (dark fill, light gold line
	# that warms on hover), as GiltRoundButton elsewhere.
	var gs := await _series_screen("game")
	for b in [gs.menu.menu_button, gs.chat.button, gs.appendix.button]:
		var btn := b as Button
		var n := btn.get_theme_stylebox("normal") as StyleBoxFlat
		var h := btn.get_theme_stylebox("hover") as StyleBoxFlat
		assert_float(float(n.corner_radius_top_left)).override_failure_message(btn.name).is_greater_equal(btn.custom_minimum_size.x / 2.0)
		assert_float(n.bg_color.a).is_greater(0.7)
		assert_float(n.bg_color.v).is_less(0.1)
		assert_int(n.border_width_top).is_equal(1)
		assert_float(h.border_color.a).is_greater(n.border_color.a)   # the line warms on hover
	# Lit while its menu is open: the hover look held.
	gs.menu.toggle()
	await await_idle_frame()
	var held := gs.menu.menu_button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_float(held.border_color.a).is_greater(0.8)
	gs.menu.close_menu()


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
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("concede"))   # b #49: the last row
	gs.menu.nav_key(KEY_UP)   # the row above Concede game
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("quit"))
	gs.menu.close_menu()


func test_keys_follow_the_shown_order_and_skip_the_seed_line() -> void:
	var gs := await _campaign_screen("won")
	gs.menu.toggle()
	await await_idle_frame()
	gs.menu.nav_key(KEY_DOWN)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("settings"))
	gs.menu.nav_key(KEY_UP)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("abandon"))
	gs.menu.nav_key(KEY_UP)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(gs.menu.item("quit"))
	gs.menu.close_menu()


func test_campaign_seed_is_a_line_in_the_menu_not_on_the_field() -> void:
	# Arrange
	var gs := await _campaign_screen("combat")
	# Act
	gs.menu.toggle()
	await await_idle_frame()
	# Assert: the menu's first line (the seed icon and the code, not a choice), nothing in the top strip.
	var row := gs.menu.seed_row
	assert_bool(row.is_visible_in_tree()).is_true()
	assert_str(row.label).is_equal("TEST-RUN2")
	assert_str(row.icon_name).is_equal("shuffle")
	assert_bool(row.active).is_false()
	assert_bool(gs.menu.game_menu.is_ancestor_of(row)).is_true()
	for c in gs.menu.menu_body.get_children():
		if c is GiltDropdown.Row and (c as Control).visible:
			assert_object(c).is_same(row)
			break
	for l in gs.menu.top_strip.find_children("*", "Label", true, false):
		assert_bool(String((l as Label).text).contains("TEST")).is_false()
	assert_object(gs.menu.top_strip.find_child("RunSeed", true, false)).is_null()
	gs.menu.close_menu()


func test_no_seed_outside_a_campaign() -> void:
	var gs := await _series_screen("game")
	gs.menu.refresh_items()
	assert_bool(gs.menu.seed_row.visible).is_false()


# ---------------------------------------------------------------- campaign leave rules

func test_abandon_campaign_asks_in_red_then_deletes_the_run_and_leaves() -> void:
	# Arrange
	var gs := await _campaign_screen("combat")
	var left := [false]
	gs.leave_to_menu.connect(func(): left[0] = true)
	assert_bool(CampaignRun.has_saved()).is_true()
	# Act
	gs.menu.item("abandon").pressed.emit()
	var d := gs.menu.dialog()
	# Assert: a red Abandon, Keep playing; pressing it removes the run's save and leaves.
	assert_str(d.modal.title_label.text).is_equal("Abandon campaign?")
	assert_array(_texts(d)).is_equal(["Abandon", "Keep playing"])
	assert_array(_styles(d)).is_equal(["danger", ""])
	d.press("Abandon")
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_bool(left[0]).is_true()


func test_leaving_a_campaign_duel_abandons_the_run() -> void:
	# Arrange
	var gs := await _campaign_screen("combat")
	var left := [false]
	gs.leave_to_menu.connect(func(): left[0] = true)
	# Act
	gs.menu.item("return").pressed.emit()
	var d := gs.menu.dialog()
	# Assert: no retry from the map: the confirm abandons, and the save is gone.
	assert_str(d.modal.title_label.text).is_equal("Abandon campaign?")
	assert_array(_texts(d)).is_equal(["Abandon and leave", "Keep playing"])
	assert_array(_styles(d)).is_equal(["danger", ""])
	d.press("Abandon and leave")
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_bool(left[0]).is_true()


func test_leaving_campaign_rewards_ends_the_room_with_the_gold_kept() -> void:
	# Arrange: a won fight on its rewards, Claim reward (the beaten deck's cards) not yet taken (batch 4: a free
	# option of its own, no longer a pending offer).
	var gs := await _campaign_screen("won")
	var host: LocalHost = gs.client.get("host")
	var gold := host.series.campaign_gold
	assert_bool((host.series.rewards[0]["spoils"] as Array).is_empty()).is_false()
	assert_bool(bool(host.series.rewards[0]["spoils_taken"])).is_false()
	# Act
	gs.menu.item("return").pressed.emit()
	var d := gs.menu.dialog()
	assert_array(_texts(d)).is_equal(["Save and leave", "Keep playing"])
	assert_array(_styles(d)).is_equal(["primary", ""])
	d.press("Save and leave")
	# Assert: the rewards are finished as they stood (the unclaimed reward dropped) and the gold kept.
	assert_str(host.series.stage).is_equal(Series.STAGE_OVER)
	assert_bool(bool(host.series.rewards[0]["done"])).is_true()
	assert_int(host.series.campaign_gold).is_equal(gold)


func test_leave_room_is_refused_outside_a_campaign_rooms_rewards() -> void:
	var gs := await _campaign_screen("combat")
	var host: LocalHost = gs.client.get("host")
	assert_str(host.series.submit(0, {"t": "leave_room"})).is_not_empty()
	assert_str(host.series.stage).is_equal(Series.STAGE_GAME)


func test_concede_dialog_is_its_title_alone() -> void:
	# Arrange: game 1 of a best of 3 (conceding it leaves the series undecided).
	var gs := await _series_screen("game")
	# Act
	gs.menu._confirm_concede()
	var d := gs.menu.dialog()
	# Assert: owner, 10 Dec 2026 (b #50): no "The series goes on." line under the question.
	assert_str(d.modal.title_label.text).is_equal("Concede this game?")
	assert_bool((d.find_child("Message", true, false) as Label).visible).is_false()
	assert_array(_texts(d)).is_equal(["Concede", "Keep playing"])
	gs.menu.close_dialog()


func test_menu_order_is_main_menu_quit_then_concede_or_abandon_everywhere() -> void:
	# Owner, 10 Dec 2026 (b #49): whatever the situation, Main menu, Quit, then Concede game / Abandon campaign.
	for safe in [true, false]:
		var flat: Array = (GameMenu.row_order(safe)[0] as Array) + (GameMenu.row_order(safe)[1] as Array)
		var keys := flat.filter(func(k): return k in ["return", "quit", "concede", "abandon"])
		assert_array(keys).override_failure_message(str(safe)).is_equal(["return", "quit", "concede", "abandon"])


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


func test_plan_campaign_duel_abandons_the_run() -> void:
	var p := GameMenu.leave_plan({"stage": "game", "mode": "campaign", "campaign": {"kind": "combat"}}, true)
	assert_str(p["title"]).is_equal(GameMenu.ABANDON_RUN_TITLE)
	assert_array(_labels(p)).is_equal(["Abandon and quit", "Keep playing"])
	assert_array((p["choices"] as Array).map(func(c): return c[1])).is_equal(["abandon_run", ""])
	assert_str(p["choices"][0][2]).is_equal("danger")


func test_plan_campaign_rewards_and_rest_save_the_room() -> void:
	for kind in ["combat", "rest"]:
		var p := GameMenu.leave_plan({"stage": "rewards", "mode": "campaign", "at_checkpoint": true,
			"campaign": {"kind": kind}}, false)
		assert_str(p["title"]).override_failure_message(kind).is_equal(GameMenu.MAIN_MENU_TITLE)
		assert_str(p["text"]).is_equal("")
		assert_array(_labels(p)).is_equal(["Save and leave", "Keep playing"])
		assert_array((p["choices"] as Array).map(func(c): return c[1])).is_equal(["save_room", ""])
		assert_str(p["choices"][0][2]).is_equal("primary")
	var q := GameMenu.leave_plan({"stage": "rewards", "mode": "campaign", "campaign": {"kind": "rest"}}, true)
	assert_str(q["title"]).is_equal(GameMenu.QUIT_TITLE)
	assert_array(_labels(q)).is_equal(["Save and quit", "Keep playing"])


func test_plan_campaign_opening_draft_resumes_the_saved_run_there() -> void:
	# The run is saved before its opening draft (owner, 9 Dec 2026): leaving keeps it, back at the draft.
	var p := GameMenu.leave_plan({"stage": "decks", "mode": "campaign", "campaign": {"kind": "draft"}}, false)
	assert_str(p["title"]).is_equal(GameMenu.MAIN_MENU_TITLE)
	assert_str(p["text"]).is_equal(GameMenu.DRAFT_RESTARTS)
	assert_array(_labels(p)).is_equal(["Save and leave", "Keep playing"])
	assert_str(p["choices"][0][1]).is_equal("leave")
	assert_str(p["choices"][0][2]).is_equal("primary")


func test_plan_leaves_at_once_when_nothing_is_lost() -> void:
	assert_dict(GameMenu.leave_plan({"stage": "game", "best_of": 3}, false, true)).is_empty()            # spectator
	assert_dict(GameMenu.leave_plan({"stage": "game", "mode": "tutorial", "tutorial": {}}, false)).is_empty()
	assert_dict(GameMenu.leave_plan({"stage": "over", "best_of": 3}, true)).is_empty()
	assert_dict(GameMenu.leave_plan({"stage": "over", "mode": "campaign", "campaign": {"kind": "combat"}}, true)).is_empty()
	assert_dict(GameMenu.leave_plan({"stage": "game", "best_of": 3, "net": {"host_gone": true}}, false)).is_empty()
