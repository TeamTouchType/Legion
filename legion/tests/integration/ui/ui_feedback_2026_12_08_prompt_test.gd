extends GdUnitTestSuite
## Owner, 8 Dec 2026: "in the prompt buttons when choosing between two options for an effect, if the effect name is
## long like on heretic of the divine pantheon it makes the button really long and overflows the container". A
## choice with a long option label lists its options one per row, each wrapping inside the prompt's width.

const HERETIC := 201


func _screen() -> Array:
	SeriesStore.DIR = "user://test_saves"
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	var m: MatchEngine = host.series.game
	while m.turn < 2 or m.phase != "main1":
		m.submit(m.active, {"t": "next_phase"})
	host.broadcast()
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 900)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	await await_idle_frame()
	return [gs, host, m]


## Heretic of Divine Pantheon's "choose one" as the engine asks it (CardScripts t[201]).
func _heretic_pd() -> Dictionary:
	var src := MatchView.def_view(HERETIC)
	src["uid"] = 9300
	return {"id": 881, "mine": true, "player": 0, "kind": "mode", "prompt": "Choose one.", "src": 9300, "src_card": src,
		"options": [{"i": 0, "label": "Destroy a Power"}, {"i": 1, "label": "Apply 1 Retain to a card in Hand"}],
		"min": 1, "max": 1, "cancellable": false}


func _option_buttons(gs: GameScreen) -> Array:
	return gs.prompt.ctx_banner.find_children("*", "Button", true, false).filter(func(b): return (b as Button).has_meta("option") and (b as Button).is_visible_in_tree())


func test_a_long_choice_option_stays_inside_the_prompt() -> void:
	# Arrange
	var r := await _screen()
	var gs: GameScreen = r[0]
	# Act
	gs.mv["pending"] = _heretic_pd()
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	for i in 6:
		await await_idle_frame()
	# Assert: both options shown, each inside the prompt's box
	var btns := _option_buttons(gs)
	assert_int(btns.size()).is_equal(2)
	var box := gs.prompt.ctx_banner.get_global_rect()
	for b in btns:
		var br := (b as Control).get_global_rect()
		assert_float(br.end.x).override_failure_message("'%s' ends at %.0f, the prompt at %.0f" % [(b as Button).text, br.end.x, box.end.x]).is_less_equal(box.end.x + 0.5)
		assert_float(br.position.x).is_greater_equal(box.position.x - 0.5)


## Owner bug, 8 Dec 2026: "auspicious premonition should pick the correct basic, it's defaulting to water instead of
## the correct type in your deck". The engine names the card in the chooser's deck on each option (`card`); the
## prompt shows that card, not the first card of the same name (the Water one).
func test_declared_basic_shows_the_type_in_your_deck_not_water() -> void:
	# Arrange: "Basic Mage" declared from a deck holding the Fire Basic Mage (110); the Water one is id 1
	var fire_mage := 110
	var pd := {"id": 882, "mine": true, "player": 0, "kind": "mode", "prompt": "Declare a card name.",
		"options": [{"i": 0, "label": "Basic Mage", "card": MatchView.def_view(fire_mage)}], "min": 1, "max": 1}
	# Act
	var cards := GamePromptBanner.declare_cards(pd)
	# Assert
	assert_int(int(cards[0]["id"])).is_equal(fire_mage)
	assert_str(String(cards[0]["type"])).is_equal("Fire")
