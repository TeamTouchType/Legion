extends GdUnitTestSuite
## Card collection gating in the collection screens (owner, 10 Dec 2026, evening; design/card-collection.md): "all
## cards should be locked by default for a custom deck, you must purchase them to unlock them, and you must purchase
## multiple copies to use multiple in a deck"; "when you add a card to your deck it should let you pick from a big
## modal which of your card variants you want to add if you have more than 1"; card icons from mastery tier 2.
## Locked cards and their buy chips, buying (gems, counts, the lock lifting), the deck builder's limits, the variant
## picker (one variant vs several), each copy's variant in the deck, incomplete decks (tiles, the preview, the deck
## select tiles), and the card icons (unlocked, offered, saved, cleaned, on a lobby seat).
## Tests run without Steam, on their own collection, deck and settings files.

const SETTINGS := "user://test_collection_gating.cfg"
var _steam_was := false


func before_test() -> void:
	_steam_was = SteamBridge._ok
	SteamBridge._ok = false
	PlayerProfile.path_override = SETTINGS
	_wipe_settings()
	CollectionFx.begin()
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	DeckListScreen._focus_next = ""


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	_wipe_settings()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	SteamBridge._ok = _steam_was
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))
	DeckListScreen._focus_next = ""


func _wipe_settings() -> void:
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(SETTINGS)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _host(c: Control) -> Control:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	host.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 4:
		await get_tree().process_frame
	return c


## The first `n` collectible Main Deck cards that are not free nor disabled.
func _cards(n: int, extra: bool = false) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id) != extra:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


func _basic() -> int:
	for d in CardDB.collectible():
		if CardCollection.is_free(int(d["id"])) and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


# ------------------------------------------------------------------------------------------------ locked cards

func test_unowned_card_is_locked_and_an_owned_one_shows_its_count() -> void:
	# Arrange
	var ids := _cards(2)
	CollectionFx.own([ids[1]], 2)
	# Act
	var s: CardListScreen = await _host(CardListScreen.new())
	# Assert: the unowned card is dimmed with its lock and offers its price; the owned one reads ×2
	assert_bool(OwnershipUi.is_locked(ids[0])).is_true()
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(ids[0]))).is_true()
	assert_bool(s.browser.own_foot(ids[0]).chip_shown()).is_true()
	assert_bool(s.browser.own_foot(ids[0]).pips.visible).is_false()
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(ids[1]))).is_false()
	assert_str(s.browser.pips(ids[1]).text).is_equal("×2")
	assert_bool(s.browser.own_foot(ids[1]).chip_shown()).is_false()   # out only while hovered


func test_locked_card_still_opens_its_details_with_buy_a_copy() -> void:
	var id: int = _cards(1)[0]
	var s: CardListScreen = await _host(CardListScreen.new())
	var ins := s.inspect_card(id)
	assert_object(ins).is_not_null()
	assert_object(ins.buy_button()).is_not_null()
	assert_bool(ins.buy_button().visible).is_true()
	assert_str(ins.pips().text).is_equal("Not owned")


func test_free_cards_never_lock_and_offer_no_chip() -> void:
	var b := _basic()
	assert_bool(OwnershipUi.is_locked(b)).is_false()
	var s: CardListScreen = await _host(CardListScreen.new())
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(b))).is_false()
	assert_str(s.browser.pips(b).text).is_equal("Free")
	s.browser.own_foot(b).set_hover(true)
	assert_bool(s.browser.own_foot(b).chip_shown()).is_false()


func test_hovering_an_owned_card_brings_its_chip_out() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	var foot := s.browser.own_foot(id)
	UIStyle.reduce_motion = true
	foot.set_hover(true)
	UIStyle.reduce_motion = false
	assert_bool(foot.chip_shown()).is_true()
	assert_bool(foot.chip.plus).is_true()
	# The label and the chip sit centred together.
	assert_float(foot.chip.position.x).is_greater(foot.pips.position.x + foot.pips.size.x)


# ------------------------------------------------------------------------------------------------ buying

func test_buying_spends_the_price_and_unlocks_the_card() -> void:
	# Arrange
	var id: int = _cards(1)[0]
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	# Act
	var copy := s.buy_card(id)
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(id))).is_true()   # the lock lifts as the gems land
	await get_tree().create_timer(OwnershipUi.FLY_TIME + 0.4).timeout
	# Assert
	assert_dict(copy).is_not_empty()
	assert_int(GemBank.total()).is_equal(1000 - OwnershipUi.price())
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	assert_bool(OwnershipUi.is_locked(id)).is_false()
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(id))).is_false()
	assert_str(s.browser.pips(id).text).is_equal("×1")
	assert_str(s.collected_label.text).is_equal(CardListScreen.collected_text())


func test_buy_chip_press_buys_through_the_browser() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(OwnershipUi.price())
	var s: CardListScreen = await _host(CardListScreen.new())
	s.browser.own_foot(id).chip.pressed.emit()
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	assert_int(GemBank.total()).is_equal(0)


func test_buying_without_enough_gems_changes_nothing() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(OwnershipUi.price() - 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	assert_dict(s.buy_card(id)).is_empty()
	assert_int(GemBank.total()).is_equal(OwnershipUi.price() - 1)
	assert_int(CardCollection.owned_count(id)).is_equal(0)
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(id))).is_true()


func test_buy_a_copy_in_the_details_buys_one_more() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var ins := s.inspect_card(id)
	ins.buy_button().pressed.emit()
	assert_int(CardCollection.owned_count(id)).is_equal(2)
	assert_str(ins.pips().text).is_equal("2 owned")


# ------------------------------------------------------------------------------------------------ deck limits

func test_a_deck_holds_no_more_copies_than_are_owned() -> void:
	# Arrange
	var ids := _cards(2)
	CollectionFx.own([ids[0]], 2)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	# Act / Assert
	assert_int(db.add_card(ids[0], 5)).is_equal(2)
	assert_str(db.add_block_reason(ids[0])).is_equal(DeckBuilder.ALL_IN_REASON % 2)
	assert_str(db.cell_count_text(ids[0])).is_equal("2/2 in deck")
	assert_bool(db.browser.pips(ids[0]).full).is_true()
	assert_bool(db.browser.own_foot(ids[0]).chip_shown()).is_true()   # the way to add another: buy one
	assert_int(db.add_card(ids[1])).is_equal(0)
	assert_str(db.add_block_reason(ids[1])).is_equal(DeckBuilder.NOT_OWNED_REASON)
	assert_bool(OwnershipUi.shows_locked(db.cell_widget(ids[1]))).is_true()


func test_refused_add_says_why_with_the_deny() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	assert_bool(db.ui_add()).is_true()
	assert_bool(db.ui_add()).is_false()
	assert_str(db._status.text).is_equal(DeckBuilder.ONE_IN_REASON)
	assert_int(int(db.counts[id])).is_equal(1)


func test_free_cards_are_unlimited_in_a_deck() -> void:
	var b := _basic()
	var db: DeckBuilder = await _host(DeckBuilder.new())
	assert_int(db.add_card(b, 12)).is_equal(12)
	assert_str(db.cell_count_text(b)).is_equal("12 in deck")


func test_buying_from_the_builder_lets_one_more_copy_in() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.add_card(id)
	assert_str(db.add_block_reason(id)).is_not_empty()
	db.buy_card(id)
	assert_str(db.add_block_reason(id)).is_empty()
	assert_str(db.cell_count_text(id)).is_equal("1/2 in deck")


# ------------------------------------------------------------------------------------------------ variant picker

func test_one_variant_is_added_directly() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 2, "foil")
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	assert_bool(db.ui_add()).is_true()
	assert_object(db.variant_picker()).is_null()
	assert_array(db.variants[id]).is_equal(["foil"])


func test_several_variants_open_the_picker_and_the_pick_is_added() -> void:
	# Arrange: a Common and a Holographic copy
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1, "common")
	CollectionFx.own([id], 1, "holo")
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	# Act
	assert_bool(db.ui_add()).is_true()
	var p := db.variant_picker()
	# Assert: both offered, in variant order, as big cards wearing them
	assert_object(p).is_not_null()
	assert_array(p.options.map(func(o): return o["key"])).is_equal(["common", "holo"])
	assert_str(String(p.option("holo").card.view.get("finish", ""))).is_equal("holo")
	assert_str(p.option("holo").name_label.text).is_equal("Holographic")
	assert_str(p.option("holo").count_label.text).is_equal("1 owned · 1 free")
	p.choose(1)
	assert_array(db.variants[id]).is_equal(["holo"])
	# The holo copy is in the deck: only the Common is free, so the next add goes straight in.
	await get_tree().process_frame
	assert_bool(db.ui_add()).is_true()
	assert_object(db.variant_picker()).is_null()
	assert_array(db.variants[id]).is_equal(["common", "holo"])


func test_escape_cancels_the_picker_without_adding() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1, "common")
	CollectionFx.own([id], 1, "gilded")
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	db.ui_add()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	db._input(esc)
	await get_tree().create_timer(0.3).timeout
	assert_object(db.variant_picker()).is_null()
	assert_bool(db.counts.has(id)).is_false()
	assert_bool(db.is_leaving()).is_false()


func test_each_deck_copy_wears_its_variant_and_a_click_removes_that_copy() -> void:
	# Arrange: one Common and one Foil copy in the deck
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1, "common")
	CollectionFx.own([id], 1, "foil")
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.add_card(id, 1, "foil")
	db.add_card(id, 1, "common")
	var tiles := db.deck_tiles_of(id)
	assert_array(tiles.map(func(t): return t.variant)).is_equal(["common", "foil"])
	assert_str(String(tiles[1].view.get("finish", ""))).is_equal("foil")
	assert_bool(tiles[1].get_node("FinishChip").visible).is_true()
	# Act: click the Foil copy
	db._on_tile_clicked(id, tiles[1])
	# Assert: the Common stays
	assert_array(db.variants[id]).is_equal(["common"])
	# Undo puts the Foil back
	db.undo_remove(id, 1)
	assert_array(db.variants[id]).is_equal(["common", "foil"])


func test_variants_are_saved_and_loaded_with_the_deck() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 2, "gilded")
	CollectionFx.own([id], 1, "common")
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.add_card(id, 1, "gilded")
	db.add_card(id, 1, "common")
	db.deck_name_edit.text = "Shiny"
	assert_bool(db.save()).is_true()
	assert_dict(DeckStore.list()[0]["variants"]).is_equal({str(id): ["common", "gilded"]})
	var db2: DeckBuilder = await _host(DeckBuilder.new())
	db2.open_saved("Shiny")
	assert_array(db2.variants[id]).is_equal(["common", "gilded"])
	assert_bool(db2.dirty).is_false()


# ------------------------------------------------------------------------------------------------ incomplete decks

func test_incomplete_deck_is_marked_on_its_tile_and_buy_missing_completes_it() -> void:
	# Arrange: a deck of three copies of a card owned once
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	DeckStore.save_deck("Old", [id, id, id])
	GemBank.set_total(1000)
	var s: DeckListScreen = await _host(DeckListScreen.new())
	var t := s.tile("Old")
	assert_bool(t.incomplete()).is_true()
	assert_array(t.texts()).contains(["OLD"])
	assert_bool(s.panel.missing.visible).is_true()
	assert_int(s.panel.missing.total_price()).is_equal(2 * OwnershipUi.price())
	# Act
	assert_int(s.buy_missing()).is_equal(2)
	# Assert
	assert_int(CardCollection.owned_count(id)).is_equal(3)
	assert_int(GemBank.total()).is_equal(1000 - 2 * OwnershipUi.price())
	assert_bool(s.tile("Old").incomplete()).is_false()
	assert_bool(s.panel.missing.visible).is_false()


func test_structure_decks_are_never_incomplete() -> void:
	var s: DeckListScreen = await _host(DeckListScreen.new())
	s.set_tab("structure")
	for t in s.tiles():
		assert_bool((t as DeckListTile).incomplete()).is_false()


func test_incomplete_deck_cannot_be_chosen_before_a_game() -> void:
	var id: int = _cards(1)[0]
	DeckStore.save_deck("Old", [id, id])
	var d: Dictionary = DeckSelectView.custom_decks(DeckStore.list(), {})[0]
	var t: DeckTile = auto_free(DeckSelectView.make_tile(d, {}, DeckStore.play_block_reason(d)))
	assert_bool(t.can_choose()).is_false()
	assert_bool(t.dimmed).is_true()
	assert_str(t.tooltip_text).contains("Incomplete")
	assert_bool(t.incomplete()).is_true()
	CollectionFx.own([id], 2)
	var ok: DeckTile = auto_free(DeckSelectView.make_tile(d, {}, DeckStore.play_block_reason(d)))
	assert_bool(ok.can_choose()).is_true()


func test_builder_marks_copies_past_the_owned_ones_and_buys_them() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.load_cards("Old", [id, id, id])
	var tiles := db.deck_tiles_of(id)
	assert_array(tiles.map(func(t): return t.unowned())).is_equal([false, true, true])
	assert_bool(db.missing_strip().visible).is_true()
	assert_str(db.cell_count_text(id)).is_equal("3/1 in deck")
	assert_bool(db.browser.pips(id).over).is_true()
	assert_int(db.buy_missing()).is_equal(2)
	assert_array(db.deck_tiles_of(id).map(func(t): return t.unowned())).is_equal([false, false, false])
	assert_bool(db.missing_strip().visible).is_false()


# ------------------------------------------------------------------------------------------------ card icons

func test_card_icon_unlocks_at_mastery_tier_two() -> void:
	var id: int = _first_card_with_art()
	assert_array(PlayerProfile.card_icon_choices()).not_contains([PlayerProfile.portrait_icon(id)])
	CollectionFx.set_mastery(id, 3)
	assert_bool(CardCollection.icon_unlocked(id)).is_true()
	assert_array(PlayerProfile.card_icon_choices()).contains([PlayerProfile.portrait_icon(id)])
	assert_array(PlayerProfile.icon_choices()).contains([PlayerProfile.portrait_icon(id)])


func test_card_icons_show_in_their_own_section_and_save() -> void:
	# Arrange
	var id: int = _first_card_with_art()
	CollectionFx.set_mastery(id, 3)
	var icon := PlayerProfile.portrait_icon(id)
	# Act
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	# Assert: a Card icons section holding it, after the portraits
	assert_object(d.card_icons).is_not_null()
	assert_object(d.choice_for(icon)).is_not_null()
	assert_bool(d.card_icons.is_ancestor_of(d.choice_for(icon))).is_true()
	d.pick(icon)
	d.save()
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.icon_id()).is_equal(icon)
	assert_str(CloudProfile.clean_icon(icon)).is_equal(icon)
	var tex := PlayerProfile.avatar()
	assert_object(tex).is_not_null()
	assert_bool(tex.has_meta(GiltAvatar.FOCUS_META)).is_true()


func test_no_card_icons_no_section() -> void:
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	assert_object(d.card_icons).is_null()


func test_a_card_icon_no_longer_unlocked_falls_back_to_the_default() -> void:
	var id: int = _first_card_with_art()
	CollectionFx.set_mastery(id, 3)
	PlayerProfile.save("", PlayerProfile.portrait_icon(id))
	CollectionFx.set_mastery(id, 0)
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.default_icon())


func test_icon_focus_comes_from_the_data_with_a_centre_upper_default() -> void:
	var crop := PlayerProfile.icon_crop(_first_card_with_art())
	assert_bool(crop["focus"] is Vector2).is_true()
	assert_float((crop["focus"] as Vector2).y).is_less(0.5)
	assert_that(PlayerProfile.icon_crop(PlayerProfile.AVATAR_CARD)["focus"]).is_equal(Vector2(0.5, 0.22))


func test_opponents_card_icon_shows_on_their_lobby_seat() -> void:
	var id: int = _first_card_with_art()
	var icon := PlayerProfile.portrait_icon(id)
	assert_str(NetSession.lobby_icon({"icons": ["steam", icon]}, 1)).is_equal(icon)
	assert_str(NetSession.lobby_icon({"icons": ["steam", "card:../x"]}, 1)).is_equal("")
	assert_str(NetSession.lobby_icon({"icons": 5}, 0)).is_equal("")
	var tex := PlayerProfile.seat_avatar(icon, null)
	assert_object(tex).is_not_null()
	assert_object(PlayerProfile.seat_avatar("steam", null)).is_null()


func _first_card_with_art() -> int:
	for d in CardDB.collectible():
		var id := int(d["id"])
		if not PlayerProfile.PORTRAITS.has(id) and CardArt.has_art(id) and not CardCollection.is_free(id):
			return id
	return -1
