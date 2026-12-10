extends GdUnitTestSuite
## Owner's in-match notes of 10 Dec 2026, on the real match screen:
##  1. persistent-effect icons right of the player plate: shown while the effect lasts, the card name and effect on
##     hover, a click opens the card in the Card details pane;
##  2. the attack arrow shows the Shield badge when the forecast has the target losing yet not destroyed (Parasitic
##     Carnivore Plant against an Earth attacker), not only for the Shield status;
##  3. ATK / DEF in card text are bold, not red / blue;
##  4. the Card details pane's category tag carries the category icon (as the Card Details modal);
##  5. a click on a pile list row no longer expands it;
##  6. the Spell / Trap spotlight has no coloured border and sits in the centre of the whole window.

const OWLBEAR := 189
const DANTE := 36
const PLANT := 220
const COURAGEOUS := 20   # "+4 ATK/DEF for each of your opponent's Units"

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
	await await_idle_frame()
	CardInspector.close_all()


func after_test() -> void:
	CardInspector.close_all()
	UIStyle.reduce_motion = false


func _refresh() -> void:
	host.broadcast()
	await await_idle_frame()


func _left_click(c: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	c.gui_input.emit(ev)


func _free_slot(p: int) -> int:
	for s in 6:
		if int(m.players[p]["units"][s]) == -1:
			return s
	return -1


# ---------------------------------------------------------------- 1. persistent-effect icons

func test_owlbear_icon_shows_on_the_opponents_plate_names_the_card_and_opens_it() -> void:
	# Arrange: the opponent controls Owlbear Druid
	var me := gs.me()
	var o := 1 - me
	var ob := TB.unit(m, o, OWLBEAR, _free_slot(o))
	# Act
	await _refresh()
	# Assert: one icon, right of MY plate (the effect hinders me), none on theirs
	var mine := gs.board.plate_of(me).effects
	assert_int(mine.icons().size()).is_equal(1)
	assert_int(gs.board.plate_of(o).effects.icons().size()).is_equal(0)
	var ic: Control = mine.icons()[0]
	var plate_r := gs.board.plate_of(me).get_global_rect()
	assert_float(ic.get_global_rect().position.x).is_greater_equal(plate_r.end.x)
	assert_float(ic.get_global_rect().position.y).is_greater_equal(plate_r.position.y)
	# Hover: the status icons' instant tip with the card's name over its Ongoing wording
	ic.mouse_entered.emit()
	assert_str(StatusTip.shown_text()).is_equal("Owlbear Druid")
	assert_str(StatusTip.shown_detail()).is_equal(String(CardDB.get_def(OWLBEAR)["ongoing"]))
	ic.mouse_exited.emit()
	assert_str(StatusTip.shown_text()).is_equal("")
	# Click: the card opens in the Card details pane (it is on the board, so it is selected)
	_left_click(ic)
	await await_idle_frame()
	assert_int(gs.selected_uid).is_equal(ob)
	assert_str(gs.details.details_view.all_text()).contains("Owlbear Druid")
	# Gone with the card
	gs.selection.deselect()
	TB.kill(m, ob)
	await _refresh()
	assert_int(mine.icons().size()).is_equal(0)


func test_dante_icon_opens_dante_from_spent() -> void:
	# Arrange: my Dante destroyed, its revive taken
	var me := gs.me()
	var d := TB.unit(m, me, DANTE, _free_slot(me))
	TB.kill(m, d)
	assert_str(TB.choose(m, ["Yes"])).is_empty()
	m.run()
	await _refresh()
	var icons: Array = gs.board.plate_of(me).effects.icons()
	assert_int(icons.size()).is_equal(1)
	# Act
	_left_click(icons[0])
	await await_idle_frame()
	# Assert: the details pane shows Dante (from my Spent pile, not the board)
	assert_int(int(gs.details.log_card.get("uid", -1))).is_equal(d)
	assert_str(gs.details.details_view.all_text()).contains("Dante")


# ---------------------------------------------------------------- 2. Shield on the attack arrow

func test_arrow_shows_the_shield_when_an_earth_unit_beats_parasitic_carnivore_plant() -> void:
	# Arrange: an Earth attacker stronger than the Plant in Defense stance
	var a := TB.unit(m, 0, TB.EARTH, 0, "atk", 40, 10)
	var plant := TB.unit(m, 1, PLANT, 0, "def")
	var fire := TB.unit(m, 0, TB.FIRE, 1, "atk", 40, 10)
	# Act
	var pv := m.battle_preview(a, plant)
	var pv_fire := m.battle_preview(fire, plant)
	# Assert: the Earth attacker wins without destroying it; the Fire one destroys it
	assert_str(String(pv["outcome"])).is_equal("win")
	assert_bool(GameCombatPreview.target_survives(pv)).is_true()
	assert_bool(GameCombatPreview.target_survives(pv_fire)).is_false()
	var ar: ArrowLayer = auto_free(ArrowLayer.new())
	ar.verdict = String(pv["verdict"])
	ar.eternal = GameCombatPreview.target_survives(pv)
	assert_bool(ar.shows_eternal()).is_true()


func test_a_shielded_unit_that_survives_shows_the_shield_even_in_attack_stance() -> void:
	# Arrange: Shield on an Attack-stance defender (the attacker still deals damage: a favourable verdict)
	var a := TB.unit(m, 0, TB.WATER, 0, "atk", 40, 10)
	var t := TB.unit(m, 1, TB.WATER, 0, "atk", 10, 10)
	m.cards[t]["st"]["eternal"] = 1
	# Act
	var pv := m.battle_preview(a, t)
	# Assert
	assert_bool(GameCombatPreview.target_survives(pv)).is_true()
	var ar: ArrowLayer = auto_free(ArrowLayer.new())
	ar.verdict = String(pv["verdict"])
	ar.eternal = true
	assert_bool(ar.shows_eternal()).is_true()


# ---------------------------------------------------------------- 3. ATK / DEF bold, not coloured

func test_details_pane_sets_atk_def_changes_in_bold_without_red_or_blue() -> void:
	# Arrange
	var me := gs.me()
	var c := TB.unit(m, me, COURAGEOUS, _free_slot(me))
	await _refresh()
	# Act
	gs.selection.select(c)
	await await_idle_frame()
	# Assert: the rules text's BBCode has the change in bold and neither stat colour anywhere
	var bb := ""
	for r in gs.details.details_view.find_children("*", "RichTextLabel", true, false):
		bb += (r as RichTextLabel).text
	assert_str(bb).contains("[b]+4 ATK[/b]")
	for col in CardDetailsPanel.STAT_EDGE.values():
		assert_str(bb).not_contains((col as Color).to_html(false))


# ---------------------------------------------------------------- 4. category icon in the details tag

func test_details_pane_category_tag_carries_the_category_icon() -> void:
	var me := gs.me()
	var c := TB.unit(m, me, TB.WATER, _free_slot(me))
	await _refresh()
	gs.selection.select(c)
	await await_idle_frame()
	var tag := gs.details.details_view.find_child("CategoryTag", true, false) as GiltTag
	assert_object(tag).is_not_null()
	assert_object(tag.icon_texture).is_not_null()
	assert_object(tag.icon_texture).is_same(CardIcons.category(String(CardDB.get_def(TB.WATER)["category"])))


# ---------------------------------------------------------------- 5. pile rows do not expand

func test_clicking_a_pile_row_does_not_expand_it() -> void:
	var uid := TB.card(m, gs.me(), TB.WATER, "spent")
	await _refresh()
	gs.details.show_pile("spent")
	await await_idle_frame()
	_left_click(gs.details.pile_row(uid))
	await await_idle_frame()
	var row := gs.details.pile_row(uid)
	assert_object(row.find_child("RowDetails", true, false)).is_null()
	assert_bool(row.find_children("*", "CardDetailsPanel", true, false).is_empty()).is_true()


# ---------------------------------------------------------------- 6. spotlight: no border, window centre

func _spot_card() -> CardWidget:
	for n in gs.banner_layer.get_children():
		if n is CardWidget and n.z_index == UiLayers.SPOTLIGHT_CARD:
			return n
	return null


func test_spell_and_trap_spotlights_sit_in_the_window_centre_without_a_border() -> void:
	for how in ["activate", "trap"]:
		# Arrange
		gs.fx.finish_all()
		await await_idle_frame()
		# Act
		gs.fx.play([{"k": "spotlight", "p": 0, "id": 41 if how == "activate" else 46, "how": how}], {})
		await await_millis(int((FxSpotlight.FLY_IN + FxSpotlight.ARRIVE) * UIStyle.dur(1.0) * 1000.0) + 250)
		# Assert: landed on the window's centre (not the field's), with no glow ring
		var c := _spot_card()
		assert_object(c).is_not_null()
		var centre := c.get_global_transform() * (c.size / 2.0)
		var win := FxSpotlight.window_rect(gs).get_center()
		assert_float(centre.x).is_equal_approx(win.x, 2.0)
		assert_float(centre.y).is_equal_approx(win.y, 2.0)
		assert_bool(absf(gs.board_global_rect().get_center().x - win.x) > 2.0).is_true()
		assert_float(c.fx_glow.a).is_equal(0.0)
		assert_bool(bool(c.view.get(GiltCardFace.NEUTRAL_FRAME, false))).is_true()
	gs.fx.finish_all()
