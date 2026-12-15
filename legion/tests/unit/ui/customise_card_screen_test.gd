extends GdUnitTestSuite
## The Customise Card screen (owner, 10 Dec 2026 evening, design/card-collection.md; CustomiseCardScreen): built for
## a fresh card, an owned one, an Extra Deck card (alt art row and pill) and a Basic Unit; the purchase (gems spent,
## the Common tile and the copies line updated; disabled with its reason when the gems are short); the border chooser
## (only unlocked borders equip; the preview wears the choice); the mastery panel matching CardCollection.mastery();
## and the way in and out from the Collection (owner, 11 Dec 2026: a click on an owned card opens it directly; the Card
## Details hold no Customise; Basic Units are bought like every other card).

const GEMS := "user://test_customise_card_screen.cfg"
const BASIC := 1      # Basic Mage (basic_unit)
const UNIT := 7       # Tag Team - B (unit)
const FUSION := 59    # Abysslord the Tidecaller (Extra Deck)

var _saved_reduce := false


func before_test() -> void:
	_saved_reduce = UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	PlayerProfile.path_override = GEMS
	_wipe_gems()
	CollectionFx.begin()


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	_wipe_gems()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	UIStyle.reduce_motion = _saved_reduce


func _wipe_gems() -> void:
	if FileAccess.file_exists(GEMS):
		DirAccess.remove_absolute(GEMS)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _screen(id: int) -> CustomiseCardScreen:
	var s: CustomiseCardScreen = auto_free(CustomiseCardScreen.new(id))
	add_child(s)
	return s


func _tile(s: CustomiseCardScreen, key: String) -> CustomiseParts.VariantTile:
	return s.tiles[key]


func test_a_fresh_card_shows_every_variant_locked_under_the_games_top_bar() -> void:
	# Arrange / Act
	var s := _screen(UNIT)
	await await_idle_frame()
	# Assert: the bar, the card's name and its kind line; four original-art tiles, none owned; no alt art row or pill
	assert_str(s.header.back_button.text.to_upper()).is_equal("CARD LIST")
	assert_str((s.header.title_box.find_child("TitleLabel", true, false) as Label).text).is_equal("CUSTOMISE CARD")
	assert_object(s.header.find_child("Gems", true, false)).is_not_null()
	assert_str(s.name_label.text).is_equal(String(CardDB.get_def(UNIT)["name"]))
	assert_str(s.sub_label.text).contains(CollectionUi.category_word(s.view_of("common")))
	assert_array(s.tiles.keys()).contains_exactly_in_any_order(["common", "foil", "gilded", "holo"])
	for k in s.tiles:
		assert_bool(_tile(s, k).owned).is_false()
		assert_bool(_tile(s, k).selected).is_false()
	assert_object(s.art_toggle).is_null()
	assert_object(s.extra_chip).is_null()
	assert_str(s.copies_label.text).is_equal("No copies owned")
	assert_str(s.preview_key).is_equal("common")
	assert_str(s.previewing_text()).is_equal("PREVIEWING  COMMON")
	# Mastery at tier 0, the first tier next
	assert_str(s.tier_label.text).is_equal("Tier 0 of 6")
	assert_str(s.next_title.text).is_equal(String(CardCollection.tiers()[0]["label"]))
	# The odds come from the data
	var o := CardCollection.odds()
	assert_str((s.odds_box.find_child("Odds_holo", true, false).find_child("Pct", true, false) as Label).text) \
		.is_equal(CustomiseCardScreen.percent(float(o["holo"])))
	assert_object(s.odds_box.find_child("Odds_alt", true, false)).is_null()


func test_an_extra_deck_card_has_the_alt_art_row_the_chip_and_the_art_pill() -> void:
	# Arrange
	CollectionFx.own([FUSION], 2, "common")
	# Act
	var s := _screen(FUSION)
	await await_idle_frame()
	# Assert: seven tiles, the EXTRA DECK chip, the alt odds row; ALT ART disabled while no alt copy is owned
	assert_int(s.tiles.size()).is_equal(7)
	assert_bool(s.tiles.has("alt_super")).is_true()
	assert_object(s.extra_chip).is_not_null()
	assert_object(s.odds_box.find_child("Odds_alt", true, false)).is_not_null()
	assert_object(s.art_toggle).is_not_null()
	assert_int(s.art_toggle.disabled_index).is_equal(1)
	assert_str(s.previewing_text()).is_equal("PREVIEWING  ORIGINAL ART  ·  COMMON")


func test_owned_variants_show_their_counts_and_the_rarest_is_previewed() -> void:
	# Arrange: two Commons and an alt art Super
	CollectionFx.own([FUSION], 2, "common")
	CollectionFx.own([FUSION], 1, "alt_super")
	# Act
	var s := _screen(FUSION)
	await await_idle_frame()
	# Assert
	assert_int(_tile(s, "common").count).is_equal(2)
	assert_bool(_tile(s, "common").owned).is_true()
	assert_int(_tile(s, "alt_super").count).is_equal(1)
	assert_bool(_tile(s, "holo").owned).is_false()
	assert_str(s.copies_label.text).is_equal("3 copies owned")
	assert_str(s.preview_key).is_equal("alt_super")
	assert_bool(_tile(s, "alt_super").selected).is_true()
	assert_int(s.art_toggle.disabled_index).is_equal(-1)
	assert_int(s.art_toggle.selected).is_equal(1)
	assert_bool(bool(s.preview.view.get("alt_art", false))).is_true()
	# An unowned tile cannot be previewed; an owned one can
	assert_bool(s.preview_variant("holo")).is_false()
	assert_str(s.preview_key).is_equal("alt_super")
	assert_bool(s.preview_variant("common")).is_true()
	assert_str(s.preview_key).is_equal("common")
	assert_bool(_tile(s, "common").selected).is_true()
	assert_bool(_tile(s, "alt_super").selected).is_false()
	assert_int(s.art_toggle.selected).is_equal(0)
	assert_bool(s.preview.view.has("alt_art")).is_false()


func test_buying_a_copy_spends_the_gems_and_updates_the_common_tile() -> void:
	# Arrange
	GemBank.add(1000)
	var s := _screen(UNIT)
	await await_idle_frame()
	var price := CardCollection.base_price(UNIT)   # a 1 AP Unit: 100 (owner's price table, 11 Dec 2026)
	var step := int(CardCollection.prices()["buy_unit_step"])
	assert_int(price).is_equal(100)
	assert_bool(s.buy_button.disabled).is_false()
	assert_int(s.buy_button.price).is_equal(price)
	# Act
	var c := s.buy()
	# Assert: a Common copy, the gems spent, the tile and the copies line updated
	assert_dict(c).is_not_empty()
	assert_str(String(c["finish"])).is_equal("common")
	assert_int(GemBank.total()).is_equal(1000 - price)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	assert_bool(_tile(s, "common").owned).is_true()
	assert_int(_tile(s, "common").count).is_equal(1)
	assert_str(s.copies_label.text).is_equal("1 copy owned")
	# BUY A COPY now asks the second copy's price (a Unit: one step more), and charges it
	assert_int(s.buy_button.price).is_equal(price + step)
	s.buy()
	assert_int(_tile(s, "common").count).is_equal(2)
	assert_int(GemBank.total()).is_equal(1000 - price - (price + step))
	assert_int(s.buy_button.price).is_equal(price + 2 * step)


## Owner, 14 Dec 2026 (#13): short of gems, SPIN and BUY A COPY stay clickable with their prices in ember, and a click
## offers the gem shop (GemShortDialog: "Not enough gems", Gem shop / Cancel) instead of a silent refusal.
func test_short_of_gems_spin_and_buy_read_short_and_offer_the_gem_shop() -> void:
	# Arrange: short of the 1 AP Unit's 100
	GemBank.add(60)
	var s := _screen(UNIT)
	await await_idle_frame()
	# Assert: both short (not disabled), no tooltip
	for b in [s.buy_button, s.spin_button]:
		assert_bool(b.disabled).is_false()
		assert_bool(b.short).is_true()
		assert_str(b.tooltip_text).is_empty()
	# Act: BUY A COPY
	assert_dict(s.buy()).is_empty()
	# Assert: nothing spent, the gem shop offered
	assert_int(GemBank.total()).is_equal(60)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	var d := GemShortDialog.find(s)
	assert_object(d).is_not_null()
	d.close(false)
	await await_idle_frame()
	# Act: SPIN
	s.spin()
	assert_object(s.spin_screen).is_null()
	assert_object(GemShortDialog.find(s)).is_not_null()
	assert_int(GemBank.total()).is_equal(60)
	# Gems arriving elsewhere clear the short look on the next frame
	GemBank.add(60)
	await await_idle_frame()
	assert_bool(s.buy_button.short).is_false()
	assert_bool(s.buy_button.disabled).is_false()
	assert_str(s.buy_button.tooltip_text).is_empty()


## Owner, 11 Dec 2026: "Do not unlock the basics by default": a Basic Unit is not owned until bought, and BUY works.
func test_a_basic_unit_is_not_owned_until_bought() -> void:
	# Arrange
	GemBank.add(1000)
	# Act
	var s := _screen(BASIC)
	await await_idle_frame()
	# Assert
	assert_str(s.copies_label.text).is_equal("No copies owned")
	assert_bool(_tile(s, "common").owned).is_false()
	assert_bool(_tile(s, "common").unlimited).is_false()
	assert_bool(s.buy_button.disabled).is_false()
	assert_bool(s.spin_button.disabled).is_false()


func test_the_border_chooser_only_equips_unlocked_borders() -> void:
	# Arrange: tier 1 (Bronze unlocked)
	CollectionFx.set_mastery(UNIT, 1, 0)
	var s := _screen(UNIT)
	await await_idle_frame()
	var chips: Dictionary = s.border_chips
	assert_array(chips.keys()).contains_exactly(CardCollection.BORDERS)
	assert_bool((chips["standard"] as CustomiseParts.BorderChip).worn).is_true()
	assert_bool((chips["bronze"] as CustomiseParts.BorderChip).unlocked).is_true()
	assert_bool((chips["silver"] as CustomiseParts.BorderChip).unlocked).is_false()
	assert_str((chips["silver"] as CustomiseParts.BorderChip).tooltip_text).contains("Mastery tier 3")
	# Act / Assert: a locked border is refused
	assert_bool(s.choose_border("silver")).is_false()
	assert_str(CardCollection.border_of(UNIT)).is_equal("standard")
	# An unlocked one is worn at once, on the chooser and the preview
	assert_bool(s.choose_border("bronze")).is_true()
	assert_str(CardCollection.border_of(UNIT)).is_equal("bronze")
	assert_bool((chips["bronze"] as CustomiseParts.BorderChip).worn).is_true()
	assert_bool((chips["standard"] as CustomiseParts.BorderChip).worn).is_false()
	assert_str(String(s.preview.view.get("border", ""))).is_equal("bronze")
	# The variant tiles keep the standard frame (they show the finish)
	assert_bool(_tile(s, "common").card.view.has("border")).is_false()


func test_the_mastery_panel_matches_the_cards_mastery() -> void:
	# Arrange: 7 plays, 1 win (tier 3 by the data)
	CollectionFx.set_mastery(UNIT, 7, 1)
	var m := CardCollection.mastery(UNIT)
	# Act
	var s := _screen(UNIT)
	await await_idle_frame()
	# Assert
	assert_str(s.tier_label.text).is_equal("Tier %d of %d" % [int(m["tier"]), CardCollection.tiers().size()])
	assert_str(s.plays_label.text).is_equal("7")
	assert_str(s.wins_label.text).is_equal("1")
	assert_str(s.wins_word.text).is_equal("Win")
	assert_str(s.next_title.text).is_equal(String(m["next"]["label"]))
	var needs: Array = m["next"]["needs"]
	assert_int(s.next_rows.get_child_count()).is_equal(needs.size())
	for i in needs.size():
		var row := s.next_rows.get_child(i)
		assert_str((row.find_child("Value", true, false) as Label).text) \
			.is_equal("%d / %d" % [int(needs[i]["have"]), int(needs[i]["need"])])
	var t := int(m["tier"])
	assert_int(s.mastery_track.tier).is_equal(t)
	assert_str(s.mastery_track.node_state(t - 1)).is_equal("done")
	assert_str(s.mastery_track.node_state(t)).is_equal("current")
	assert_str(s.mastery_track.node_state(t + 1)).is_equal("locked")


func test_the_summon_animation_tier_is_marked_soon_and_a_mastered_card_says_so() -> void:
	# Arrange: next tier is the Summon animation placeholder
	var t5: Dictionary = CustomiseParts.tier_of_reward(MasteryTrack.PLACEHOLDER)
	var t4: Dictionary = CardCollection.tiers()[int(t5["tier"]) - 2]
	CollectionFx.set_mastery(UNIT, int(t4["plays"]), int(t4["wins"]))
	var s := _screen(UNIT)
	await await_idle_frame()
	# Assert
	assert_str(s.next_eyebrow.text).contains("SOON")
	var cap := s.mastery_track.find_child("Tier%dLabel" % int(t5["tier"]), true, false).find_child("Caption", true, false) as Label
	assert_str(cap.text).contains("SOON")
	# A mastered card
	var last: Dictionary = CardCollection.tiers()[CardCollection.tiers().size() - 1]
	CollectionFx.set_mastery(FUSION, int(last["plays"]), int(last["wins"]))
	var s2 := _screen(FUSION)
	await await_idle_frame()
	assert_str(s2.next_title.text).is_equal("Mastered")
	assert_int(s2.next_rows.get_child_count()).is_equal(0)


func test_a_click_on_an_owned_card_opens_the_screen_and_back_returns_to_the_list() -> void:
	# Arrange
	CollectionFx.own([UNIT], 1)
	var list: CardListScreen = auto_free(CardListScreen.new())
	add_child(list)
	await await_idle_frame()
	var ins := list.inspect_card(UNIT)
	assert_object(ins).is_not_null()
	assert_int(ins.find_children("Customise", "", true, false).size()).is_equal(0)   # not in the details
	CardInspector.close_all()
	# Act: click the card
	var w := list.browser.cell_widget(UNIT)
	w.pressed.emit(w)
	await await_idle_frame()
	# Assert: the screen over the list, the list not taking input
	assert_int(CardInspector.open_count()).is_equal(0)
	assert_object(list.customise).is_not_null()
	assert_int(list.customise.card_id).is_equal(UNIT)
	assert_int(list.browser.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	# Act: Back
	var s := list.customise
	s.close()
	# Assert: the list is back as it was
	assert_object(list.customise).is_null()
	assert_int(list.browser.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_bool(list.header.visible).is_true()


func test_escape_closes_the_screen_once() -> void:
	# Arrange
	var s := _screen(UNIT)
	await await_idle_frame()
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	# Act
	s._unhandled_input(e)
	s._unhandled_input(e)
	# Assert
	assert_int(closed[0]).is_equal(1)


func test_pure_helpers() -> void:
	assert_str(CustomiseCardScreen.percent(0.05)).is_equal("5%")
	assert_str(CustomiseCardScreen.percent(0.005)).is_equal("0.5%")
	assert_str(CustomiseCardScreen.copies_text(1, false)).is_equal("1 copy owned")
	assert_str(CustomiseCardScreen.copies_text(4, false)).is_equal("4 copies owned")
	assert_str(CustomiseCardScreen.copies_text(0, true)).is_equal("Free")
	assert_str(CustomiseParts.tier_needs_text({"plays": 1, "wins": 2})) \
		.is_equal("Play this card 1 time\nWin 2 games with it in your deck")


func test_spin_opens_the_spin_screen_and_its_copies_show_when_it_finishes() -> void:
	# Arrange
	GemBank.add(1000)
	var s := _screen(UNIT)
	await await_idle_frame()
	var price := int(CardCollection.prices()["spin"])
	# Act: SPIN (the spin screen spends at once)
	s.spin()
	await await_idle_frame()
	# Assert: open over this screen, paid; this screen ignores Esc while it shows
	assert_bool(s.spin_open()).is_true()
	assert_object(s.spin_screen.get_parent()).is_same(s)
	assert_int(GemBank.total()).is_equal(1000 - price)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(1)
	var won: Array = s.spin_screen.get("copies")
	var key := CardCollection.variant_key(String(won[0]["finish"]), String(won[0]["art"]), String(won[0]["alt_rarity"]))
	# Act: the player leaves the spin screen
	var sp := s.spin_screen
	sp.finished.emit(won[0])
	sp.queue_free()
	await await_idle_frame()
	# Assert: refreshed, the won variant owned and previewed
	assert_bool(s.spin_open()).is_false()
	assert_bool(_tile(s, key).owned).is_true()
	assert_str(s.preview_key).is_equal(key)
	assert_str(s.copies_label.text).is_equal("1 copy owned")
	assert_bool(s.spin_button.short).is_true()   # 200 gems left: short (owner, 14 Dec 2026, #13: still clickable)
