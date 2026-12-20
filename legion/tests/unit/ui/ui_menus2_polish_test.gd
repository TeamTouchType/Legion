extends GdUnitTestSuite
## H1 menus pass, part 2 (design review WP-7 / WP-8 menus side, D3, D5): the deck select (#53-#55, #58), the draft offer and pips (#56,
## #57), the rewards and deck select SECTION headers, the lesson names, the tutorial
## sidebar header, footer and hint (#98-#101) and the lesson / tutorial complete cards (#102,
## #103). Nothing here writes a settings file or a deck: tutorial progress runs in memory.

var _rm: bool


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm


func test_wait_plate_uses_the_screen_headline_under_its_rune() -> void:
	var w: WaitPlate = auto_free(WaitPlate.new("Deck locked in", "Waiting", [{"text": "A", "done": true}]))
	# Gilt (5 Dec 2026): a Cinzel headline (the kit's heading face) under the turning rune.
	assert_object(w.headline).is_not_null()
	assert_str(w.headline.text).is_equal("Deck locked in")
	assert_bool(w.content().get_child(0) is WaitPlate.Rune).is_true()
	assert_object(w.content().get_child(1)).is_same(w.headline)


# ---------------------------------------------------------------- deck select (#53-#55, #58)

func test_deck_select_empty_custom_is_a_flat_empty_state() -> void:
	# Gilt (5 Dec 2026): a glyph, a short title and one secondary action, laid flat on the page.
	var dv := DeckSelectView.new(null)
	var es: Control = auto_free(dv._empty_custom(500.0))
	assert_array(es.find_children("*", "GiltPanel", true, false)).is_empty()
	var btns := es.find_children("*", "GiltButton", true, false)
	assert_int(btns.size()).is_equal(1)
	assert_str((btns[0] as GiltButton).kind).is_equal("secondary")


# ---------------------------------------------------------------- draft (#56, #57)

func test_draft_offer_cards_shrink_to_fit_their_rect() -> void:
	# Owner, 6 Dec 2026 (P11): the spoils cards fill the rect's width with a tight gap, capped by its height
	# and by MAX_K; a small rect shrinks them below the design's 320.9 x 453.6.
	CardDB.ensure_loaded()
	var views := [1, 2, 3].map(func(id): return MatchView.summary_view(Series.card_summary(id)))
	var o: SpoilsOffer = auto_free(SpoilsOffer.new(views))
	o.size = Vector2(1320, 700)
	assert_float(o._fit_size().x).is_greater(SpoilsOffer.CARD.x)
	assert_float(o._fit_size().x * 3.0 + SpoilsOffer.GAP * 2.0).is_less_equal(1320.0 + 1.0)
	o.size = Vector2(770, 420)
	assert_float(o._fit_size().x).is_less(SpoilsOffer.CARD.x)
	assert_float(o._fit_size().x * 3.0 + SpoilsOffer.GAP * 2.0).is_less_equal(770.0 + 1.0)
	assert_float(o._fit_size().y).is_less_equal(420.0 - SpoilsOffer.HALO_PAD * 2.0 + 0.5)


func test_draft_offer_sig_changes_with_the_offer_only() -> void:
	var a := {"step": 3, "category": "unit", "offer": [{"id": 1}, {"id": 2}]}
	var b := {"step": 3, "category": "unit", "offer": [{"id": 1}, {"id": 2}], "left": {"unit": 4}}
	var c := {"step": 4, "category": "unit", "offer": [{"id": 1}, {"id": 2}]}
	assert_int(DraftView.offer_sig(a)).is_equal(DraftView.offer_sig(b))
	assert_int(DraftView.offer_sig(a)).is_not_equal(DraftView.offer_sig(c))


func test_draft_progress_pips_fit_the_wallet() -> void:
	# Gilt (5 Dec 2026): the drafted cards as diamond pips in the left panel's wallet, sized to fit.
	var l: DraftView.CategoryList = auto_free(DraftView.CategoryList.new())
	l.set_progress(5, 24)
	var p := l.find_child("DraftPips", true, false) as GiltPips
	assert_int(p.count).is_equal(24)
	assert_int(p.filled).is_equal(5)
	assert_float(p.custom_minimum_size.x).is_less_equal(250.0)


# ---------------------------------------------------------------- rewards SECTION headers

func test_reward_gold_wallet_has_no_caption_only_the_coins_and_gold() -> void:
	# Owner (8 Dec 2026): the PICKS LEFT caption went with the gems; the coins and the amount are the wallet.
	var picks: Control = auto_free(GameRewardPanels.new(null)._picks_plate(400))
	assert_object(picks.find_child("PicksTitle", true, false)).is_null()
	assert_object(picks.find_child("Coin", true, false)).is_not_null()


# ---------------------------------------------------------------- main menu title block (main-menu.png)

func test_title_block_is_the_gilt_logo_at_its_design_place() -> void:
	# Arrange / Act
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var block: Control = mm.find_child("TitleBlock", true, false)
	# Assert: the 112 px LEGION wordmark, the tagline under it (owner M1) and the rule.
	assert_vector(block.position).is_equal(MainMenu.TITLE_POS)
	var logo: GiltLogo = block.find_child("Logo", false, false)
	assert_int(logo.font_size).is_equal(MainMenu.LOGO_PX)
	assert_str(logo.text).is_equal("LEGION")
	assert_str((block.find_child("Tagline", false, false) as GiltTagline).text).is_equal("RISE OF THE ORDER")
	assert_object(block.find_child("Eyebrow", false, false)).is_null()


func test_first_run_tutorial_item_is_one_word() -> void:
	# P batch (owner, 18 Nov): "Tutorial", not "Play tutorial".
	assert_str(String(MainMenu.PLAY_TUTORIAL_ITEM[0])).is_equal("Tutorial")
	assert_str(String(MainMenu.PLAY_TUTORIAL_ITEM[1])).is_equal("play_tutorial")


# ---------------------------------------------------------------- tutorial menu (#97)

func before() -> void:
	TutorialProgress.persist = false


func test_tutorial_progress_records_in_memory_without_persisting() -> void:
	# Arrange
	TutorialProgress.reset_cache()
	var ls := TutorialLessons.all()
	# Act
	TutorialProgress.mark_done(String(ls[0]["id"]))
	TutorialProgress.mark_done(String(ls[0]["id"]))   # twice: recorded once
	# Assert
	assert_bool(TutorialProgress.persist).is_false()
	assert_bool(TutorialProgress.is_done(String(ls[0]["id"]))).is_true()
	assert_int(TutorialProgress.done_ids().size()).is_equal(1)
	assert_int(TutorialProgress.recommended(ls)).is_equal(1)
	TutorialProgress.reset_cache()
	assert_int(TutorialProgress.recommended(ls)).is_equal(0)


func test_tutorial_progress_recommends_none_when_all_done() -> void:
	TutorialProgress.reset_cache()
	var ls := TutorialLessons.all()
	for l in ls:
		TutorialProgress.mark_done(String(l["id"]))
	assert_int(TutorialProgress.recommended(ls)).is_equal(-1)
	TutorialProgress.reset_cache()


func test_lesson_name_drops_the_lesson_number() -> void:
	assert_str(TutorialMenu.lesson_name("Lesson 7 · Extra Deck: Spirit")).is_equal("Extra Deck: Spirit")
	assert_str(TutorialMenu.lesson_name("Battle")).is_equal("Battle")


# ---------------------------------------------------------------- tutorial overlay (#100, #101)

func test_off_script_hint_is_sentence_case() -> void:
	assert_str(TutorialOverlay.sentence_case("TUTORIAL: FOLLOW THE HIGHLIGHTED STEP.")).is_equal("Tutorial: follow the highlighted step.")
	assert_str(TutorialOverlay.sentence_case("Tutorial: follow the highlighted step.")).is_equal("Tutorial: follow the highlighted step.")


func test_off_script_hint_stays_inside_the_layer() -> void:
	var layer := Vector2(1600, 900)
	var sz := Vector2(300, 40)
	# By the pointer, up and to the right.
	assert_vector(TutorialOverlay.hint_position(Vector2(400, 500), sz, layer)).is_equal((Vector2(400, 500) + TutorialOverlay.HINT_OFFSET).round())
	# Near the right edge it flips to the pointer's left; near the top it stays 12 px inside.
	var p := TutorialOverlay.hint_position(Vector2(1550, 20), sz, layer)
	assert_float(p.x + sz.x).is_less_equal(layer.x - UIStyle.CONTENT_FLOOR)
	assert_float(p.y).is_equal(float(UIStyle.CONTENT_FLOOR))


func test_arrow_keeps_its_gap_and_avoids_text() -> void:
	# Arrange: a button at the bottom right with a row of pills just above it (the phase pills).
	var target := Rect2(1250, 830, 330, 50)
	var pills := Rect2(1250, 805, 330, 22)
	var layer := Vector2(1600, 900)
	# Act / Assert: with nothing to avoid the arrow sits above; with the pills it moves to the left.
	assert_int(TutorialHighlight.choose_side(target, layer, false, [])).is_equal(1)
	var d := TutorialHighlight.choose_side(target, layer, false, [pills])
	assert_int(d).is_equal(2)
	var box := TutorialHighlight.arrow_box(target, d)
	assert_bool(box.intersects(pills)).is_false()
	assert_float(target.position.x - box.end.x).is_equal(TutorialHighlight.RING_PAD + TutorialHighlight.ARROW_GAP)
	# Decided once per target.
	assert_int(TutorialHighlight.choose_side(target, layer, false, [], d, target)).is_equal(d)


func test_highlight_flash_decays() -> void:
	var h: TutorialHighlight = auto_free(TutorialHighlight.new())
	h.flash()
	assert_float(h.flash_level()).is_equal(1.0)
	h._process(TutorialHighlight.FLASH_TIME / 2.0)
	assert_float(h.flash_level()).is_equal_approx(0.5, 0.001)
	h._process(TutorialHighlight.FLASH_TIME)
	assert_float(h.flash_level()).is_equal(0.0)


func test_steps_bar_fills_over_its_fill_time() -> void:
	var bar: TutorialDeco = auto_free(TutorialDeco.steps(7, 2))
	bar.fill_time = 0.5
	bar.set_current(7, 3)
	bar._process(0.25 * UIStyle.dur(1.0))
	assert_float(bar._shown).is_equal_approx(2.5, 0.01)
	assert_float(bar._glow).is_equal(1.0)
