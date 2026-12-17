extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026 (design/owner-feedback-2026-12-14.md), group C, on the real GameScreen bound to a
## LocalHost seat:
## #10 "pressing enter should accept a prompt when it is shown in game": Enter gives the prompt's main answer (a lone
##     Trap's Activate, Yes, a multi-choice's Confirm once it may be confirmed, the highlighted option of a pick-one
##     choice); never a danger Sacrifice, the opponent's prompt, or while typing in the chat.
## #21 "Pressing enter on any modal or screen should select the main button": the rest site's Finish, an open picker's
##     action, the Saved games' top Resume; a modal over the board takes Enter from the board.
## #7 "Double click on a unit in hand should summon attack, and on a spell should cast" (only when legal).

const MIRROR := 46        # Sorcerer's Forcefield (a Trap that answers an attack)
const SPARKY := 74        # 0-cost unit
const FOG_OF_WAR := 81    # 0-cost spell
const REST_DIR := "user://test_saves_enter_1214"

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	gs.skip_effects()
	await await_idle_frame()


func after_test() -> void:
	UIStyle.reduce_motion = false
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()


func _enter() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	return e


## Enter as the game screen gets it first (its _input takes the game keys before the GUI).
func _press_enter() -> void:
	gs._input(_enter())


## Shows a choice of mine `pd` (a stand-in pending, commands caught by debug_sent).
func _show_choice(pd: Dictionary) -> void:
	var full := {"id": 900, "mine": true, "player": gs.me(), "prompt": "Choose", "max": 1, "min": 1,
		"cancellable": false}
	full.merge(pd, true)
	gs.client = null
	gs.mv["pending"] = full
	gs.multi = []
	gs.prompt.render()
	await await_idle_frame()


func _banner_button(text: String) -> Button:
	for b in gs.prompt.ctx_banner.find_children("*", "Button", true, false):
		if (b as Button).text == text and not b.is_queued_for_deletion():
			return b
	return null


## The opponent of the screen's seat attacks directly; the screen's seat holds a set Sorcerer's Forcefield.
func _open_trap_window() -> bool:
	var me := m.active
	var o := 1 - me
	for i in 2:
		TB.unit(m, me, TB.WATER, i + 4, "def", 0, 10)
	var atk := TB.unit(m, me, TB.FIRE, 0, "atk", 14)
	var tr := m._create_instance(MIRROR, o)
	m.cards[tr]["zone"] = "backrow"
	m.cards[tr]["slot"] = 1
	m.cards[tr]["ctl"] = o
	m.cards[tr]["set_turn"] = m.turn - 1
	m.players[o]["backrow"][1] = tr
	m.turn = maxi(m.turn, 2)
	m.phase = "battle"
	host.broadcast()
	host.handle(me, {"t": "attack", "uid": atk, "mode": "direct"})
	if String(m.pending.get("kind", "")) == "attack_target":
		for i in m.pending["options"].size():
			if not m.pending["options"][i].has("uid"):
				host.handle(me, {"t": "choose", "id": m.pending["id"], "indices": [i]})
				break
	return String(m.pending.get("kind", "")) == "trap_response"


# ---------------------------------------------------------------- #10 Enter on the prompt

func test_enter_activates_the_lone_trap_of_a_response_prompt() -> void:
	# Arrange: the defender's Trap window on the defender's screen.
	assert_bool(_open_trap_window()).override_failure_message(str(m.pending)).is_true()
	await gs.attach(host.seats[int(m.pending["player"])])
	await await_idle_frame()
	# #1 (owner, 16 Dec 2026): the Trap's Activate is its choice tile.
	var tiles := gs.prompt.trap_tiles.get_children()
	assert_int(tiles.size()).is_equal(1)
	var activate := tiles[0] as GamePromptBanner.AnswerTile
	var hits := [0]
	activate.pressed.connect(func(): hits[0] += 1)
	var pid := int(m.pending["id"])
	# Act
	_press_enter()
	await await_idle_frame()
	# Assert: Activate answered it (never Skip).
	assert_int(hits[0]).is_equal(1)
	assert_bool(m.pending.is_empty() or int(m.pending.get("id", -1)) != pid).is_true()


func test_enter_answers_yes_to_a_yes_no_prompt() -> void:
	# Arrange
	await _show_choice({"kind": "confirm", "prompt": "Draw a card?",
		"options": [{"i": 0, "label": "Yes"}, {"i": 1, "label": "No"}]})
	var yes := _banner_button("Yes")
	assert_object(yes).is_not_null()
	var hits := [0]
	yes.pressed.connect(func(): hits[0] += 1)
	var sent := gs.debug_sent
	# Act
	_press_enter()
	# Assert
	assert_int(hits[0]).is_equal(1)
	assert_int(gs.debug_sent).is_equal(sent + 1)


func test_enter_never_answers_the_sacrifice_danger_confirm() -> void:
	await _show_choice({"kind": "confirm", "prompt": "Sacrifice this unit?",
		"options": [{"i": 0, "label": MatchEngine.SACRIFICE_YES}, {"i": 1, "label": "No"}]})
	var sent := gs.debug_sent
	_press_enter()
	assert_int(gs.debug_sent).is_equal(sent)
	assert_object(gs.prompt.enter_button()).is_null()


func test_enter_on_a_pick_one_choice_waits_until_an_option_is_highlighted() -> void:
	# Arrange: two answers, neither the main one.
	await _show_choice({"kind": "mode", "prompt": "Choose one",
		"options": [{"i": 0, "label": "Draw two cards"}, {"i": 1, "label": "Gain two AP"}]})
	var sent := gs.debug_sent
	# Act / Assert: nothing highlighted: nothing.
	_press_enter()
	assert_int(gs.debug_sent).is_equal(sent)
	# The pointer on "Gain two AP": Enter takes it.
	gs.targeting.hover_opt = 1
	assert_int(gs.prompt.enter_option()).is_equal(1)
	_press_enter()
	assert_int(gs.debug_sent).is_equal(sent + 1)


func test_several_traps_have_no_main_answer() -> void:
	var pd := {"kind": "trap_response"}
	assert_bool(GamePromptBanner.is_main_answer(pd, {"label": "Activate A", "card": {}}, 1, false)).is_true()
	assert_bool(GamePromptBanner.is_main_answer(pd, {"label": "Activate A", "card": {}}, 2, false)).is_false()
	assert_bool(GamePromptBanner.is_main_answer(pd, {"label": EffectEngine.TRAP_SKIP}, 1, false)).is_false()
	assert_bool(GamePromptBanner.is_main_answer({"kind": "transform"}, {"label": MatchEngine.TRANSFORM_YES}, 0, false)).is_true()
	assert_bool(GamePromptBanner.is_main_answer({"kind": "attack_target"}, {"label": "Attack directly"}, 0, false)).is_false()


func test_enter_confirms_a_multi_choice_only_once_it_may_be_confirmed() -> void:
	# Arrange: choose exactly two of three.
	await _show_choice({"kind": "choose", "prompt": "Choose two", "max": 2, "min": 2,
		"options": [{"i": 0, "label": "First"}, {"i": 1, "label": "Second"}, {"i": 2, "label": "Third"}]})
	var sent := gs.debug_sent
	gs.multi = [0]
	# Act / Assert: one picked: the Confirm is not ready, Enter waits.
	_press_enter()
	assert_int(gs.debug_sent).is_equal(sent)
	# Two picked: Enter confirms.
	gs.multi = [0, 2]
	_press_enter()
	assert_int(gs.debug_sent).is_equal(sent + 1)


func test_enter_while_typing_in_the_chat_answers_nothing() -> void:
	# Arrange: a yes / no prompt up, the chat box open with its line focused.
	await _show_choice({"kind": "confirm", "prompt": "Draw a card?",
		"options": [{"i": 0, "label": "Yes"}, {"i": 1, "label": "No"}]})
	gs.chat.open_box()
	await await_idle_frame()
	gs.chat.input.grab_focus()
	assert_bool(gs.chat.typing()).is_true()
	var sent := gs.debug_sent
	# Act
	gs._input(_enter())
	# Assert: the prompt is not answered (the chat line takes the key).
	assert_int(gs.debug_sent).is_equal(sent)
	assert_bool(EnterKey.press_top(get_tree())).is_false()
	gs.chat.close_box()


func test_a_modal_over_the_board_takes_enter_from_the_board() -> void:
	# Arrange: my turn, nothing pending: Enter would end the phase ...
	assert_int(m.active).is_equal(gs.me())
	var phase := m.phase
	var sent := gs.debug_sent
	var conceded := [0]
	var d := ConfirmDialog.open(gs, "Concede the game?", "", "Concede", func(): conceded[0] += 1, "Keep playing",
		"Leave game", "danger")
	await await_idle_frame()
	# Act: ... but the concede dialog is open over it.
	_press_enter()
	EnterKey.press_top(get_tree())
	await await_idle_frame()
	# Assert: nothing sent (the phase did not move), the concede did not run.
	assert_int(gs.debug_sent).is_equal(sent)
	assert_str(m.phase).is_equal(phase)
	assert_int(conceded[0]).is_equal(0)
	if is_instance_valid(d):
		d.close(false)
	await await_idle_frame()
	# With the dialog gone, Enter ends the phase again.
	_press_enter()
	assert_int(gs.debug_sent).is_equal(sent + 1)


# ---------------------------------------------------------------- #21 screens

## A rest room of a fresh run with `gold`, on a new game screen.
func _rest_screen(gold: int) -> GameScreen:
	SeriesStore.DIR = REST_DIR
	DirAccess.make_dir_recursive_absolute(REST_DIR)
	CampaignRun.delete_save()
	var run := CampaignRun.create("ENTERKEY")
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5, 38, 38]
	run.upgrades = [[], [], [], [], [], [], []]
	run.hp = 60
	run.gold = gold
	run.current = 0
	var h: LocalHost = auto_free(LocalHost.new())
	add_child(h)
	h.start(run.series_config("rest", 0))
	host = h
	var screen: GameScreen = auto_free(GameScreen.new())
	screen.size = Vector2(1600, 1000)
	add_child(screen)
	await screen.attach(h.seats[0])
	for i in 3:
		await await_idle_frame()
	return screen


func _clean_rest() -> void:
	CampaignRun.delete_save()
	for fn in DirAccess.get_files_at(REST_DIR):
		DirAccess.remove_absolute("%s/%s" % [REST_DIR, fn])


func test_enter_finishes_the_rest_site() -> void:
	# Arrange
	UIStyle.reduce_motion = true
	gs.visible = false
	var screen := await _rest_screen(0)
	assert_str(host.series.stage).is_equal(Series.STAGE_REWARDS)
	# Act
	var took := EnterKey.press_top(get_tree())
	for i in 3:
		await await_idle_frame()
	# Assert
	assert_bool(took).is_true()
	assert_str(host.series.stage).is_equal(Series.STAGE_OVER)
	assert_object(screen).is_not_null()
	_clean_rest()


func test_enter_in_a_rest_picker_waits_for_a_card_then_takes_it() -> void:
	# Arrange: Duplicate open, nothing chosen.
	UIStyle.reduce_motion = true
	gs.visible = false
	var screen := await _rest_screen(500)
	var site := screen.overlays.overlay_box.find_child("RestSite", true, false) as RestSiteView
	(site.options["duplicate"] as RestSiteView.RestOption)._press()
	for i in 3:
		await await_idle_frame()
	var panels := screen.overlays.rewards
	# Act / Assert: the action is disabled: Enter neither duplicates nor leaves the rest (no Finish behind it).
	assert_bool(panels.confirm_button().disabled).is_true()
	EnterKey.press_top(get_tree())
	await await_idle_frame()
	assert_str(host.series.stage).is_equal(Series.STAGE_REWARDS)
	assert_object(screen.overlays.overlay_box.find_child("RestPicker", true, false)).is_not_null()
	# A card chosen: Enter duplicates it.
	var groups := GameRewardPanels.deck_groups(screen.view["deck"], true)
	panels.toggle_remove(String(groups[groups.size() - 1]["key"]))
	panels._sync_confirm()
	assert_object(EnterKey.target(get_tree())).is_same(panels.confirm_button())
	EnterKey.press_top(get_tree())
	for i in 3:
		await await_idle_frame()
	assert_int((host.series.decks[0] as Array).size()).is_equal(8)
	_clean_rest()


func test_saved_games_flag_the_top_rows_resume() -> void:
	# Arrange
	var box: VBoxContainer = auto_free(VBoxContainer.new())
	var saves := []
	for i in 2:
		saves.append({"id": "s%d" % i, "mode": "bot", "names": ["A", "Bot"], "scores": [i, 0], "best_of": 3,
			"game_no": 1, "saved_at": "2026-12-14T09:0%d:00" % i})
	# Act
	SavedSeriesList.add_to(box, saves, func(_id, _mode): pass, func(_id, _mode): pass)
	# Assert: only the most recent game's Resume is the main button.
	var flagged := box.find_children("Resume", "", true, false).filter(func(b): return (b as Node).has_meta(EnterKey.PRIMARY_META))
	assert_int(flagged.size()).is_equal(1)
	assert_bool(box.get_child(0).is_ancestor_of(flagged[0])).is_true()


# ---------------------------------------------------------------- #7 double click in the Hand

func _hand_widget(uid: int) -> CardWidget:
	return gs.hand.items[uid]["widget"] as CardWidget


func test_a_double_click_on_a_hand_unit_summons_it_in_attack_stance() -> void:
	# Arrange: my turn, a 0-cost unit in the Hand.
	var p := m.active
	var u := TB.card(m, p, SPARKY)
	m.players[p]["ap"] = 5
	host.broadcast()
	gs.skip_effects()
	await await_idle_frame()
	var w := _hand_widget(u)
	# Act: the first press selects, the second is the double click.
	gs.selection.on_widget_pressed(w)
	assert_int(gs.selected_uid).is_equal(u)
	gs.selection.on_widget_double(w)
	gs.skip_effects()
	await await_idle_frame()
	# Assert: the summon's zone choice (Summon Attack's own flow), then the unit enters in Attack stance.
	assert_str(TB.pend_kind(m)).is_equal("slot")
	host.handle(p, {"t": "choose", "id": m.pending["id"], "indices": [0]})
	assert_str(String(m.cards[u]["zone"])).is_equal("unit")
	assert_str(String(m.cards[u]["stance"])).is_equal("atk")


func test_a_double_click_on_a_hand_spell_casts_it() -> void:
	# Arrange
	var p := m.active
	var s := TB.card(m, p, FOG_OF_WAR)
	m.players[p]["ap"] = 5
	host.broadcast()
	gs.skip_effects()
	await await_idle_frame()
	var cast := {}
	for a in gs.mv["actions"]:
		if int(a.get("uid", -1)) == s and String(a["t"]) == "cast":
			cast = a
	assert_bool(bool(cast.get("ok", false))).override_failure_message(str(cast)).is_true()
	assert_dict(gs.selection.hand_play_action(s)).is_equal(cast)
	var w := _hand_widget(s)
	# Act
	gs.selection.on_widget_pressed(w)
	gs.selection.on_widget_double(w)
	gs.skip_effects()
	await await_idle_frame()
	# Assert: it left the Hand as a cast Spell (never set face-down in a Trap/Spell zone).
	assert_str(String(m.cards[s]["zone"])).is_not_equal("hand")
	assert_str(String(m.cards[s]["zone"])).is_not_equal("backrow")


func test_an_illegal_double_click_is_refused() -> void:
	# Arrange: my turn, a 1-cost unit in the Hand and no AP left (its summon is not legal now).
	var p := m.active
	var u := TB.card(m, p, TB.WATER)
	m.players[p]["ap"] = 0
	host.broadcast()
	gs.skip_effects()
	await await_idle_frame()
	gs.client = null
	var sent := gs.debug_sent
	var w := _hand_widget(u)
	# Act
	gs.selection.on_widget_pressed(w)
	gs.selection.on_widget_double(w)
	# Assert: nothing sent; the play is refused (the deny cue), as its button would be.
	assert_int(gs.debug_sent).is_equal(sent)
	assert_bool(bool(gs.selection.hand_play_action(u).get("ok", true))).is_false()
	assert_str(String(m.cards[u]["zone"])).is_equal("hand")


func test_a_double_click_on_the_opponents_turn_is_refused() -> void:
	# Arrange: the opponent's screen (not its turn) double-clicks a unit of its Hand.
	var o := 1 - m.active
	var u := TB.card(m, o, SPARKY)
	host.broadcast()
	await gs.attach(host.seats[o])
	gs.skip_effects()
	await await_idle_frame()
	gs.client = null
	var sent := gs.debug_sent
	var w := _hand_widget(u)
	# Act
	gs.selection.on_widget_pressed(w)
	gs.selection.on_widget_double(w)
	# Assert
	assert_int(gs.debug_sent).is_equal(sent)
	assert_dict(gs.selection.hand_play_action(u)).is_equal({"t": "summon", "uid": u, "stance": "atk", "ok": false})
