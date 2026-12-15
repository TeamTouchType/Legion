extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026, group A (design/owner-feedback-2026-12-14.md):
##   #2 "add a max value to buy a copy price never more than spin at max": every shown price follows the cap.
##   #4 "add sort for quantity on card list": a Quantity sort (copies owned, most first, ties in the Default order) in
##      the card list and the deck builder, not in the draft's Add a card list.
##   #13 "Any button that lets you do an action that costs gems if you click it but cant afford it it should bring up a
##      modal that says would you like to purchase more gems?": GemShortDialog ("Not enough gems", Gem shop / Cancel),
##      its Gem shop opening the gem shop over the screen, Esc closing it without leaving the screen.
## Tests run without Steam, on their own collection, deck and settings files.

const SETTINGS := "user://test_economy_feedback_1214.cfg"
const TAG_X := 12   # Tag Team - X (unit, 3 AP): 300 + 50 per copy, capped at the spin price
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


func _cards(n: int) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id) \
				or String(d.get("category", "")) == CardBrowser.BASIC_CATEGORY:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


# ----------------------------------------------------------------------------------------------------------- #2

func test_the_customise_screens_buy_a_copy_shows_the_capped_price() -> void:
	CollectionFx.own([TAG_X], 12)   # 300 + 12 × 50 = 900 without the cap
	GemBank.set_total(5000)
	var s: CustomiseCardScreen = auto_free(CustomiseCardScreen.new(TAG_X))
	add_child(s)
	await await_idle_frame()
	var spin := int(CardCollection.prices()["spin"])
	assert_int(s.buy_button.price).is_equal(spin)
	assert_int(s.spin_button.price).is_equal(spin)
	assert_dict(s.buy()).is_not_empty()
	assert_int(GemBank.total()).is_equal(5000 - spin)
	assert_int(s.buy_button.price).is_equal(spin)


func test_the_builders_buy_missing_total_and_charge_follow_the_cap() -> void:
	CollectionFx.own([TAG_X], 12)
	DeckStore.save_deck("Many", [TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X, TAG_X,
		TAG_X, TAG_X])
	GemBank.set_total(5000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	assert_bool(db.open_saved("Many")).is_true()
	await get_tree().process_frame
	var spin := int(CardCollection.prices()["spin"])
	assert_int(db.missing_strip().total_price()).is_equal(2 * spin)
	assert_int(db.missing_strip().price_tag.price).is_equal(2 * spin)
	assert_int(db.buy_missing()).is_equal(2)
	assert_int(GemBank.total()).is_equal(5000 - 2 * spin)


# ----------------------------------------------------------------------------------------------------------- #4

func _sort_keys(b: CardBrowser) -> Array:
	var out := []
	for i in b.sort_opt.item_count:
		out.append(String(b.sort_opt.get_item_metadata(i)))
	return out


func _pick_sort(b: CardBrowser, key: String) -> void:
	var i := _sort_keys(b).find(key)
	b.sort_opt.select(i)
	b.sort_opt.item_selected.emit(i)


## The grid's shown card ids in order.
func _order(b: CardBrowser) -> Array:
	var ids := []
	var by_cell := {}
	for id in b._cells:
		by_cell[b._cells[id]["cell"]] = int(id)
	for c in b.grid.get_children():
		if by_cell.has(c) and bool(b._shown.get(by_cell[c], false)):
			ids.append(by_cell[c])
	return ids


func test_the_card_list_sorts_by_quantity_most_first_ties_in_the_default_order() -> void:
	var ids := _cards(12)
	CollectionFx.own([ids[7]], 3)
	CollectionFx.own([ids[2]], 1)
	CollectionFx.own([ids[9]], 3)
	CollectionFx.own([ids[4]], 2)
	var s: CardListScreen = await _host(CardListScreen.new())
	var b := s.browser
	# Offered last, in the others' wording.
	assert_str(b.sort_opt.get_item_text(b.sort_opt.item_count - 1)).is_equal("Quantity")
	assert_array(_sort_keys(b)).is_equal(["index", "name", "cost", "atk", "def", "qty"])
	var default_order := _order(b)
	_pick_sort(b, "qty")
	var o := _order(b)
	# 3, 3 (in the Default order), 2, 1, then the rest in the Default order
	assert_array(o.slice(0, 4)).is_equal([ids[7], ids[9], ids[4], ids[2]])
	var rest := default_order.filter(func(id): return not (id in [ids[7], ids[9], ids[4], ids[2]]))
	assert_array(o.slice(4)).is_equal(rest)
	# Back to Default restores the sheet's order.
	_pick_sort(b, "index")
	assert_array(_order(b)).is_equal(default_order)


func test_a_purchase_keeps_the_order_until_the_list_is_sorted_again() -> void:
	var ids := _cards(6)
	CollectionFx.own([ids[3]], 2)
	GemBank.set_total(5000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var b := s.browser
	_pick_sort(b, "qty")
	var before := _order(b)
	assert_int(before[0]).is_equal(ids[3])
	# A locked card is bought (one click): it stays under the pointer
	assert_dict(s.buy_card(ids[5])).is_not_empty()
	await get_tree().process_frame
	assert_array(_order(b)).is_equal(before)
	# The next refresh (a search, a filter, the sort chosen again) sorts with the copies owned now
	_pick_sort(b, "qty")
	assert_array(_order(b).slice(0, 2)).is_equal([ids[3], ids[5]])


func test_the_deck_builder_offers_quantity_and_the_draft_list_does_not() -> void:
	var db: DeckBuilder = await _host(DeckBuilder.new())
	assert_array(_sort_keys(db.browser)).contains(["qty"])
	var draft: CardBrowser = auto_free(CardBrowser.new(true))
	draft.build()
	assert_array(_sort_keys(draft)).not_contains(["qty"])


# ---------------------------------------------------------------------------------------------------------- #13

func test_the_question_is_the_owners_with_gem_shop_and_cancel() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(10)
	var s: CardListScreen = await _host(CardListScreen.new())
	assert_dict(s.buy_card(id)).is_empty()
	var d := GemShortDialog.find(s)
	assert_object(d).is_not_null()
	assert_str(d.modal.title_label.text).is_equal("Not enough gems")
	assert_str((d.find_child("Message", true, false) as Label).text).is_equal("Would you like to purchase more gems?")
	var texts := d.choices.map(func(c): return String(c["text"]))
	assert_array(texts).contains_exactly(["Gem shop", "Cancel"])
	assert_str(String(d.choices[0]["style"])).is_equal("primary")
	# The gem shop's button holds the focus (no danger here): Enter takes the player to it.
	assert_str((d.focus_button() as GiltButton).text).is_equal("Gem shop")
	# One question at a time: a second refused click keeps the one dialog.
	s.buy_card(id)
	assert_int(s.find_children("GemShortDialog", "GemShortDialog", false, false).size()).is_equal(1)


func test_gem_shop_opens_the_gem_shop_over_the_screen() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(10)
	var s: CardListScreen = await _host(CardListScreen.new())
	s.buy_card(id)
	var d := GemShortDialog.find(s)
	assert_bool(d.press("Gem shop")).is_true()
	await get_tree().process_frame
	assert_object(GemShortDialog.find(s)).is_null()
	var shops := s.get_tree().root.find_children("GemShopScreen", "GemShopScreen", true, false) \
		.filter(func(n): return not n.is_queued_for_deletion())
	assert_int(shops.size()).is_equal(1)
	assert_bool((shops[0] as GemShopScreen).over).is_true()
	assert_bool(s.is_ancestor_of(shops[0]) or shops[0].is_ancestor_of(s) or shops[0].get_parent().is_ancestor_of(s)).is_true()
	(shops[0] as Node).queue_free()


func test_cancel_and_esc_close_the_question_and_keep_the_screen() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(10)
	var s: CardListScreen = await _host(CardListScreen.new())
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	s.buy_card(id)
	var d := GemShortDialog.find(s)
	assert_bool(d.press("Cancel")).is_true()
	assert_object(GemShortDialog.find(s)).is_null()
	# Esc: the dialog takes it before the screen's Back.
	s.buy_card(id)
	d = GemShortDialog.find(s)
	d._input(_esc())
	assert_bool(d.is_queued_for_deletion()).is_true()
	assert_int(closed[0]).is_equal(0)
	assert_int(CardCollection.owned_count(id)).is_equal(0)


func test_affordable_buys_never_ask() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(5000)
	var s: CardListScreen = await _host(CardListScreen.new())
	assert_dict(s.buy_card(id)).is_not_empty()
	assert_object(GemShortDialog.find(s)).is_null()


func test_a_block_that_is_not_about_gems_does_not_offer_the_shop() -> void:
	assert_bool(GemShortDialog.is_short(CardCollection.NOT_ENOUGH_GEMS)).is_true()
	assert_bool(GemShortDialog.is_short("This card can't be bought.")).is_false()
	assert_bool(GemShortDialog.is_short("")).is_false()
	var host: Control = await _host(Control.new())
	assert_bool(GemShortDialog.offer_if_short("This card can't be bought.", host)).is_false()
	assert_object(GemShortDialog.find(host)).is_null()


func test_the_builders_plus_key_is_ignored_while_the_question_shows() -> void:
	var id: int = _cards(1)[0]
	GemBank.set_total(0)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(id)
	db.ui_add()
	assert_object(GemShortDialog.find(db)).is_not_null()
	assert_bool(db._modal_open()).is_true()
