extends GdUnitTestSuite
## Card collection gating in the collection screens (owner, 10 Dec 2026, evening; design/card-collection.md): "all
## cards should be locked by default for a custom deck, you must purchase them to unlock them, and you must purchase
## multiple copies to use multiple in a deck"; "when you add a card to your deck it should let you pick from a big
## modal which of your card variants you want to add if you have more than 1"; card icons from mastery tier 2.
## Locked cards and their buy chips, buying (gems, counts, the lock lifting), the deck builder's limits, the variant
## picker (one variant vs several), each copy's variant in the deck, incomplete decks (tiles, the preview, the deck
## select tiles), and the card icons (unlocked, offered, saved, cleaned, on a lobby seat).
## Owner, 11 Dec 2026 (design/owner-feedback-2026-12-11.md #2, #5): a click on a locked card asks "Buy this card"
## (BuyCardDialog) in the card list and the deck builder (later that day: "we don't need the confirmation dialog for
## unlocking a card, just unlock it with one click": a click buys a locked card's first copy at once; the builder's
## "Buy another copy" keeps the dialog); the price under a locked card is plain text; a click on an
## owned card in the card list opens its Customise Card screen; no extra copies from the card list; the Card Details
## hold no Buy a copy / Customise; Basic Units are locked and bought like every other card.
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


## The first `n` collectible Main Deck cards that are not free, Basic Units (hidden by default) nor disabled.
func _cards(n: int, extra: bool = false) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id) != extra \
				or String(d.get("category", "")) == CardBrowser.BASIC_CATEGORY:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


## A Basic Unit that is not disabled.
func _basic() -> int:
	for d in CardDB.collectible():
		if String(d.get("category", "")) == CardBrowser.BASIC_CATEGORY and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


## The open BuyCardDialog under `n` (null when none).
func _dialog(n: Node) -> BuyCardDialog:
	for c in n.find_children("BuyCardDialog", "BuyCardDialog", true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


## The Card Details footer's button names.
func _footer_buttons(ins: CardInspector) -> Array:
	return ins.find_children("*", "GiltButton", true, false).map(func(b): return String(b.name))


# ------------------------------------------------------------------------------------------------ locked cards

func test_unowned_card_is_locked_and_an_owned_one_shows_its_count() -> void:
	# Arrange
	var ids := _cards(2)
	CollectionFx.own([ids[1]], 2)
	# Act
	var s: CardListScreen = await _host(CardListScreen.new())
	# Assert: the unowned card is dimmed with its lock and shows its price; the owned one reads ×2 and no price
	assert_bool(OwnershipUi.is_locked(ids[0])).is_true()
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(ids[0]))).is_true()
	assert_bool(s.browser.own_foot(ids[0]).price_shown()).is_true()
	assert_bool(s.browser.own_foot(ids[0]).pips.visible).is_false()
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(ids[1]))).is_false()
	assert_str(s.browser.pips(ids[1]).text).is_equal("×2")
	assert_bool(s.browser.own_foot(ids[1]).price_shown()).is_false()


## #2: "the gem price underneath a card should not be a button and not have the border/background, just the number
## and the icon".
func test_the_price_under_a_locked_card_is_plain_text_not_a_button() -> void:
	var id: int = _cards(1)[0]
	var s: CardListScreen = await _host(CardListScreen.new())
	var foot := s.browser.own_foot(id)
	assert_bool((foot.price as Object) is BaseButton).is_false()
	assert_int(foot.price.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int(foot.price.price).is_equal(OwnershipUi.price(id))
	assert_int(foot.find_children("*", "BaseButton", true, false).size()).is_equal(0)
	# Centred under the card.
	var mid := foot.price.position.x + foot.price.size.x / 2.0
	assert_float(absf(mid - foot.size.x / 2.0)).is_less_equal(1.0)


func test_the_price_turns_ember_when_the_gems_are_short() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(OwnershipUi.price(id))
	var s: CardListScreen = await _host(CardListScreen.new())
	var p := s.browser.own_foot(id).price
	assert_bool(p.affordable()).is_true()
	GemBank.set_total(0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(p.affordable()).is_false()
	assert_bool(p.drawn_afford).is_false()


func test_locked_card_opens_its_details_without_buy_or_customise() -> void:
	var id: int = _cards(1)[0]
	var s: CardListScreen = await _host(CardListScreen.new())
	var ins := s.inspect_card(id)
	assert_object(ins).is_not_null()
	assert_str(ins.pips().text).is_equal("Not owned")
	var names := _footer_buttons(ins)
	assert_array(names).not_contains(["BuyCopy", "Customise"])
	assert_int(ins.find_children("BuyPrice", "", true, false).size()).is_equal(0)


func test_owned_card_details_have_no_buy_or_customise_either() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	var ins := s.inspect_card(id)
	assert_array(_footer_buttons(ins)).not_contains(["BuyCopy", "Customise"])
	assert_str(ins.pips().text).is_equal("1 owned")


## #5: "Do not unlock the basics by default".
func test_basic_units_lock_and_are_bought_like_any_card() -> void:
	var b := _basic()
	assert_bool(CardCollection.is_free(b)).is_false()
	assert_bool(OwnershipUi.is_locked(b)).is_true()
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(b))).is_true()
	assert_bool(s.browser.own_foot(b).price_shown()).is_true()
	assert_str(s.browser.pips(b).text).is_empty()
	assert_dict(s.buy_card(b)).is_not_empty()
	assert_int(CardCollection.owned_count(b)).is_equal(1)
	assert_str(s.browser.pips(b).text).is_equal("×1")


func test_an_owned_card_never_offers_another_copy_in_the_list() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	w.mouse_entered.emit()
	assert_bool(s.browser.own_foot(id).price_shown()).is_false()
	assert_dict(s.buy_card(id)).is_empty()
	s.click_card(id)   # opens its Customise screen, never buys
	assert_object(_dialog(s)).is_null()
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	s.customise.close()
	assert_int(GemBank.total()).is_equal(1000)


# ------------------------------------------------------------------------------------------------ buying

func test_buying_spends_the_price_and_unlocks_the_card() -> void:
	# Arrange
	var id: int = _cards(1)[0]
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var price := OwnershipUi.price(id)
	# Act
	var copy := s.buy_card(id)
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(id))).is_true()   # the lock lifts as the gems land
	await get_tree().create_timer(OwnershipUi.FLY_TIME + 0.4).timeout
	# Assert
	assert_dict(copy).is_not_empty()
	assert_int(GemBank.total()).is_equal(1000 - price)
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	assert_bool(OwnershipUi.is_locked(id)).is_false()
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(id))).is_false()
	assert_str(s.browser.pips(id).text).is_equal("×1")
	assert_str(s.collected_label.text).is_equal(CardListScreen.collected_text())


## Owner, 11 Dec 2026: "we don't need the confirmation dialog for unlocking a card, just unlock it with one click".
func test_clicking_a_locked_card_unlocks_it_at_once() -> void:
	# Arrange
	var id: int = _cards(1)[0]
	var price := OwnershipUi.price(id)
	GemBank.set_total(price)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	# Act
	w.pressed.emit(w)
	# Assert: bought with no dialog, the lock lifting as the gems land
	assert_object(_dialog(s)).is_null()
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	assert_int(GemBank.total()).is_equal(0)
	assert_int(CardInspector.open_count()).is_equal(0)
	assert_object(s.customise).is_null()
	await get_tree().create_timer(OwnershipUi.FLY_TIME + 0.4).timeout
	assert_bool(OwnershipUi.shows_locked(w)).is_false()
	assert_str(s.browser.pips(id).text).is_equal("×1")
	# The next click on it (now owned) customises it, it does not buy again.
	w.pressed.emit(w)
	assert_object(s.customise).is_not_null()
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	s.customise.close()


## Owner, 14 Dec 2026 (#13): short of gems, the click offers the gem shop (GemShortDialog) instead of a shake.
func test_a_click_short_of_gems_buys_nothing_and_offers_the_gem_shop() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(OwnershipUi.price(id) - 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	w.pressed.emit(w)
	assert_object(_dialog(s)).is_null()
	assert_object(GemShortDialog.find(s)).is_not_null()
	assert_int(CardCollection.owned_count(id)).is_equal(0)
	assert_int(GemBank.total()).is_equal(OwnershipUi.price(id) - 1)
	assert_bool(OwnershipUi.shows_locked(w)).is_true()
	assert_bool(s.browser.own_foot(id).price.affordable()).is_false()   # the price under it reads ember


## The dialog that remains: the deck builder's "Buy another copy" (a card whose every owned copy is in the deck).
func _builder_with_full_card(id: int) -> DeckBuilder:
	CollectionFx.own([id], 1)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	assert_bool(db.ui_add()).is_true()
	return db


func test_cancel_buys_nothing() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(1000)
	var db := await _builder_with_full_card(id)
	var d := db.confirm_buy(id)
	d.cancel_button.pressed.emit()
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	assert_int(GemBank.total()).is_equal(1000)
	assert_bool(db.buy_dialog_open()).is_false()


## Owner, 14 Dec 2026 (#13): short of gems, Buy stays enabled (the price reads ember) and its press offers the gem shop.
func test_short_of_gems_buy_offers_the_gem_shop() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	GemBank.set_total(OwnershipUi.price(id) - 1)
	var db := await _builder_with_full_card(id)
	var have := CardCollection.owned_count(id)
	var gems := GemBank.total()
	var d := db.confirm_buy(id)
	assert_object(d.focus_button()).is_same(d.cancel_button)   # Enter never spends gems by accident
	assert_bool(d.buy_button.disabled).is_false()
	assert_str(d.buy_button.tooltip_text).is_empty()
	assert_bool(d.price_tag.affordable()).is_false()
	d.buy_button.pressed.emit()
	assert_object(GemShortDialog.find(db)).is_not_null()
	assert_int(CardCollection.owned_count(id)).is_equal(have)
	assert_int(GemBank.total()).is_equal(gems)


## #2: "clicking on a card you own should open the customisation screen directly".
func test_clicking_an_owned_card_opens_its_customise_screen() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	w.pressed.emit(w)
	assert_object(s.customise).is_not_null()
	assert_int(s.customise.card_id).is_equal(id)
	assert_object(_dialog(s)).is_null()
	assert_int(s.browser.selected_id).is_equal(-1)   # nothing is selected by a click here
	s.customise.close()


func test_enter_on_the_arrow_keys_card_does_what_a_click_does() -> void:
	var ids := _cards(2)
	CollectionFx.own([ids[1]], 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	GemBank.set_total(1000)
	s.browser.select(ids[0])
	s.browser.card_activated.emit(ids[0])
	assert_object(_dialog(s)).is_null()
	assert_int(CardCollection.owned_count(ids[0])).is_equal(1)   # unlocked at once
	s.browser.card_activated.emit(ids[1])
	assert_object(s.customise).is_not_null()
	s.customise.close()


func test_clicking_a_transformed_form_does_nothing() -> void:
	var form := -1
	for d in CardDB.all():
		if CardQuery.is_transform_only(int(d["id"])):
			form = int(d["id"])
			break
	var s: CardListScreen = await _host(CardListScreen.new())
	s.click_card(form)
	assert_object(_dialog(s)).is_null()
	assert_object(s.customise).is_null()
	if s.browser.cell_widget(form) != null:
		assert_int(s.browser.cell_widget(form).mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)


func test_buying_without_enough_gems_changes_nothing() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(OwnershipUi.price(id) - 1)
	var s: CardListScreen = await _host(CardListScreen.new())
	assert_dict(s.buy_card(id)).is_empty()
	assert_int(GemBank.total()).is_equal(OwnershipUi.price(id) - 1)
	assert_int(CardCollection.owned_count(id)).is_equal(0)
	assert_bool(OwnershipUi.shows_locked(s.browser.cell_widget(id))).is_true()


func test_the_buy_dialog_shows_the_card_and_its_price_inside_the_panel() -> void:
	var id: int = _cards(1)[0]
	var db := await _builder_with_full_card(id)
	var d := db.confirm_buy(id)
	for i in 3:
		await get_tree().process_frame
	var panel := d.modal.panel.get_global_rect()
	assert_bool(panel.encloses(d.card_widget.get_global_rect())).is_true()
	assert_bool(panel.encloses(d.price_tag.get_global_rect())).is_true()
	assert_bool(panel.encloses(d.buy_button.get_global_rect())).is_true()
	# The price sits under the card, centred with it.
	assert_float(d.price_tag.get_global_rect().position.y).is_greater(d.card_widget.get_global_rect().end.y)
	assert_float(absf(d.price_tag.get_global_rect().get_center().x - d.card_widget.get_global_rect().get_center().x)) \
		.is_less_equal(2.0)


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
	assert_bool(db.browser.own_foot(ids[0]).price_shown()).is_false()   # owned: the label alone
	assert_int(db.add_card(ids[1])).is_equal(0)
	assert_str(db.add_block_reason(ids[1])).is_equal(DeckBuilder.NOT_OWNED_REASON)
	assert_bool(OwnershipUi.shows_locked(db.cell_widget(ids[1]))).is_true()


## The deck builder keeps a way to buy the copy a deck needs: an add refused because every owned copy is in asks
## "Buy another copy"; Buy buys it and the next add puts it in.
func test_an_add_past_the_owned_copies_asks_to_buy_another() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	assert_bool(db.ui_add()).is_true()
	assert_bool(db.ui_add()).is_false()
	assert_int(int(db.counts[id])).is_equal(1)
	var d := _dialog(db)
	assert_object(d).is_not_null()
	assert_str(d.modal.title_label.text).is_equal(BuyCardDialog.TITLE_MORE)
	d.buy_button.pressed.emit()
	assert_int(CardCollection.owned_count(id)).is_equal(2)
	assert_bool(db.buy_dialog_open()).is_false()
	await get_tree().process_frame
	assert_bool(db.ui_add()).is_true()
	assert_int(int(db.counts[id])).is_equal(2)


## #2: "unlock behaviour should be the same on deck builder"; later: one click unlocks, no confirmation.
func test_clicking_a_locked_card_in_the_builder_unlocks_it_at_once() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var w := db.cell_widget(id)
	assert_bool(db.browser.own_foot(id).price_shown()).is_true()
	w.pressed.emit(w)
	# Bought at once, no dialog; the purchase adds nothing by itself.
	assert_object(_dialog(db)).is_null()
	assert_int(CardCollection.owned_count(id)).is_equal(1)
	assert_int(GemBank.total()).is_equal(1000 - CardCollection.buy_price(id, 0))
	assert_bool(db.counts.has(id)).is_false()
	assert_str(db.browser.pips(id).text).is_equal("×1")
	# The next click adds it.
	await get_tree().process_frame
	w.pressed.emit(w)
	assert_int(int(db.counts.get(id, 0))).is_equal(1)


## Owner, 14 Dec 2026 (#13): the gem shop is offered (GemShortDialog), not a status line.
func test_a_locked_click_in_the_builder_short_of_gems_offers_the_gem_shop() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(0)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var w := db.cell_widget(id)
	w.pressed.emit(w)
	assert_object(_dialog(db)).is_null()
	assert_object(GemShortDialog.find(db)).is_not_null()
	assert_int(CardCollection.owned_count(id)).is_equal(0)
	assert_str(db._toast.label.text).is_not_equal(CardCollection.buy_block_reason(id))


## Esc closes "Buy another copy", not the builder.
func test_escape_closes_the_buy_dialog_not_the_builder() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(1000)
	var db := await _builder_with_full_card(id)
	assert_bool(db.ui_add()).is_false()
	assert_bool(db.buy_dialog_open()).is_true()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	get_viewport().push_input(esc)
	assert_bool(db.is_leaving()).is_false()
	await get_tree().create_timer(0.3).timeout
	assert_bool(db.buy_dialog_open()).is_false()
	assert_int(CardCollection.owned_count(id)).is_equal(1)


## #2: "customisation should not be available there".
func test_the_builder_offers_no_customise_and_no_buy_in_the_details() -> void:
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var ins := db.inspect_card(id)
	var names := _footer_buttons(ins)
	assert_array(names).not_contains(["BuyCopy", "Customise"])
	assert_array(names).contains(["AddToDeck"])
	assert_bool(db.has_method("customise_card")).is_false()


## #5: Basic Units need copies in a deck like every other card.
func test_basic_units_need_owned_copies_in_a_deck() -> void:
	var b := _basic()
	var db: DeckBuilder = await _host(DeckBuilder.new())
	assert_int(db.add_card(b, 3)).is_equal(0)
	assert_str(db.add_block_reason(b)).is_equal(DeckBuilder.NOT_OWNED_REASON)
	CollectionFx.own([b], 2)
	await get_tree().process_frame
	assert_int(db.add_card(b, 3)).is_equal(2)
	assert_str(db.cell_count_text(b)).is_equal("2/2 in deck")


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
	get_viewport().push_input(esc)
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
	# Owner, 11 Dec 2026 (#33): the finish shows on the card itself, no dot drawn over it
	assert_object(tiles[1].get_node_or_null("FinishChip")).is_null()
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

## Owner, 14 Dec 2026 (#15): the Decks page reads INCOMPLETE with the copies missing, with no list of the missing cards
## and no Buy missing ("they can buy missing from within the deck screen"); buying the copies elsewhere completes it.
func test_incomplete_deck_is_marked_on_its_tile_and_its_panel_reads_incomplete_only() -> void:
	# Arrange: a deck of three copies of a card owned once
	var id: int = _cards(1)[0]
	CollectionFx.own([id], 1)
	DeckStore.save_deck("Old", [id, id, id])
	GemBank.set_total(1000)
	var s: DeckListScreen = await _host(DeckListScreen.new())
	var t := s.tile("Old")
	assert_bool(t.incomplete()).is_true()
	assert_array(t.texts()).contains(["OLD"])
	var m := s.panel.missing
	assert_bool(m.visible).is_true()
	assert_str(m.title_label.text).is_equal("INCOMPLETE")
	assert_str(m.count_label.text).is_equal("2 missing")
	assert_object(m.buy_button).is_null()
	assert_object(m.price_tag).is_null()
	assert_object(m.find_child("BuyMissing", true, false)).is_null()
	assert_object(m.find_child("Missing", true, false)).is_null()
	assert_bool(s.panel.stats().visible).is_true()   # the composition stays
	assert_bool(s.has_method("buy_missing")).is_false()
	# Act: the copies are bought (in the deck builder)
	CollectionFx.own([id], 2)
	s.refresh()
	# Assert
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
	# Assert: in the picker's one icon list (owner, 14 Dec 2026, #12: no Card icons header, no portraits)
	assert_object(d.icon_grid).is_not_null()
	assert_object(d.choice_for(icon)).is_not_null()
	assert_bool(d.icon_grid.is_ancestor_of(d.choice_for(icon))).is_true()
	d.pick(icon)
	d.save()
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.icon_id()).is_equal(icon)
	assert_str(CloudProfile.clean_icon(icon)).is_equal(icon)
	var tex := PlayerProfile.avatar()
	assert_object(tex).is_not_null()
	assert_bool(tex.has_meta(GiltAvatar.FOCUS_META)).is_true()


func test_no_card_icons_no_grid_without_steam() -> void:
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	assert_object(d.icon_grid).is_null()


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
		if id != PlayerProfile.AVATAR_CARD and CardArt.has_art(id) and not CardCollection.is_free(id):
			return id
	return -1


# ---------------------------------------------------------------- gems coming in from elsewhere

## The prices follow the purse by its change signal; nothing on these pages asks for the total every frame.
func test_prices_follow_the_purse_without_asking_every_frame() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(0)
	var s: CardListScreen = await _host(CardListScreen.new())
	var price := s.browser.own_foot(id).price
	assert_bool(price.drawn_afford).is_false()
	assert_bool(s.browser.is_processing()).is_false()
	var cust := s.customise_card(id)
	await get_tree().process_frame
	assert_bool(cust.buy_button.short).is_true()
	GemBank.set_total(100000)
	for i in 3:
		await get_tree().process_frame
	assert_bool(price.drawn_afford).is_true()
	assert_bool(cust.buy_button.short).is_false()
