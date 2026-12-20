extends GdUnitTestSuite
## H1 WP-2 / D3 on the duel screens: the title tiers each site uses, the prompt title that steps down
## to stay within three lines (review #33), the card-details name that shrinks, then splits at its
## comma (review #44), and the coin flip's result drawn as a T1 title above its veil (review #72).

const LONG_PROMPT := "Choose a stance for Bastion Wyrm, the Eternal Guardian of the Obsidian Citadel."


func _overlay(l: Label) -> TitleText:
	return l.get_meta(&"title_text") if l.has_meta(&"title_text") else null


func test_long_prompt_title_steps_down_to_three_lines() -> void:
	var px := GamePromptBanner.headline_px(LONG_PROMPT, 170.0, GamePromptBanner.HEADLINE_PX)
	assert_int(px).is_less(GamePromptBanner.HEADLINE_PX)
	assert_int(px).is_greater_equal(GamePromptBanner.HEADLINE_MIN_PX)
	if px > GamePromptBanner.HEADLINE_MIN_PX:
		assert_int(GamePromptBanner.headline_lines(LONG_PROMPT, 170.0, px)).is_less_equal(GamePromptBanner.HEADLINE_MAX_LINES)


func test_short_prompt_title_keeps_its_size() -> void:
	assert_int(GamePromptBanner.headline_px("Choose a zone.", 200.0, 21)).is_equal(21)


## Gilt (owner 5 Dec 2026): the house headline is a Cinzel title in ivory over a Gilt rule, its size as asked.
func test_house_headline_is_a_gilt_title_over_a_rule() -> void:
	var p: HousePanel = auto_free(HousePanel.new("x"))
	var big := p.add_headline("Concede this game?", 26)
	var small := p.add_headline("Interface settings", 19)
	assert_int(big.get_theme_font_size("font_size")).is_equal(26)
	assert_int(small.get_theme_font_size("font_size")).is_equal(19)
	assert_that(big.get_theme_color("font_color")).is_equal(Gilt.IVORY)
	assert_object(p.body.get_child(big.get_index() + 1)).is_instanceof(GiltRule)

func test_coin_flip_result_is_a_hero_title_child_above_the_veil() -> void:
	var c: CoinFlip = auto_free(CoinFlip.new())
	c.size = Vector2(800, 600)
	add_child(c)
	c.play("Ben", "Ana", false, 1)
	assert_object(c.result_title).is_not_null()
	assert_bool(c.result_title is SeriesTitle).is_true()   # Gilt (5 Dec 2026): the gilded title
	assert_str(c.result_title.text).is_equal("Ben goes first")
	assert_object(c.result_title.get_parent()).is_same(c)   # a child draws over the parent's veil
	assert_float(c.result_title.position.y).is_greater(300.0)   # under the coin
