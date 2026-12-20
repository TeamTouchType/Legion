extends GdUnitTestSuite
## Owner, 11 Dec 2026 (design/owner-feedback-2026-12-11.md, group I): "the price of a unit should go up by 50 for
## every copy you have". Every place that shows or checks a buy price asks the card's own next copy
## (CardCollection.buy_price): the Buy this card / Buy another copy modal, the Customise Card screen's BUY A COPY
## (refreshed after each purchase), the price under a locked card and the Missing strip's Buy missing total (each missing copy at its own rising price), and the purchases charge exactly what was shown.
## Tests run without Steam, on their own collection, deck and settings files.

const SETTINGS := "user://test_unit_price_rise.cfg"
## Base prices by the owner's table (CardCollection.base_price), +50 per owned copy for a Unit.
const UNIT := 7       # Tag Team - B (unit, 1 AP): 100
const BASIC := 1      # Basic Mage (basic_unit): 50
const SPELL := 80     # Wings of Aurenthor (spell, 0 AP): 150
const FUSION := 59    # Abysslord the Tidecaller (fusion, regular material): 250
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


## The open BuyCardDialog under `n` (null when none).
func _dialog(n: Node) -> BuyCardDialog:
	for c in n.find_children("BuyCardDialog", "BuyCardDialog", true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


# ------------------------------------------------------------------------------------------------ the widgets

func test_ownership_ui_prices_each_card_by_its_copies() -> void:
	CollectionFx.own([UNIT, SPELL, FUSION, BASIC], 2)
	assert_int(OwnershipUi.price(UNIT)).is_equal(200)     # 100 + 2 × 50
	assert_int(OwnershipUi.price(BASIC)).is_equal(150)    # 50 + 2 × 50
	assert_int(OwnershipUi.price(FUSION)).is_equal(350)   # 250 + 2 × 50
	assert_int(OwnershipUi.price(SPELL)).is_equal(150)    # a 0 AP Spell: flat
	GemBank.set_total(199)
	assert_int(GemBank.total()).is_less(OwnershipUi.price(UNIT))
	assert_int(GemBank.total()).is_greater_equal(OwnershipUi.price(SPELL))


func test_price_widgets_show_their_cards_price_and_follow_a_purchase() -> void:
	CollectionFx.own([UNIT], 2)
	GemBank.set_total(10000)
	var label: OwnershipUi.PriceLabel = auto_free(OwnershipUi.PriceLabel.new())
	label.set_card(UNIT)
	var tag: OwnershipUi.PriceTag = auto_free(OwnershipUi.PriceTag.new(UNIT))
	for p in [label.price, tag.price]:
		assert_int(p).is_equal(200)
	assert_dict(CardCollection.buy_copy(UNIT)).is_not_empty()
	label.refresh()
	assert_int(label.price).is_equal(250)
	assert_float(label.custom_minimum_size.x).is_equal(label.label_width())
	# Short of the new price: ember (not affordable), still enough for the old one.
	GemBank.set_total(200)
	assert_bool(label.affordable()).is_false()


# ------------------------------------------------------------------------------------------------ the buy modal

func test_the_buy_modal_asks_the_price_of_the_copy_being_bought() -> void:
	CollectionFx.own([UNIT, SPELL, FUSION], 1)
	GemBank.set_total(1000)
	var host: Control = await _host(Control.new())
	for e in [[UNIT, 150], [FUSION, 300], [SPELL, 150]]:
		var d := BuyCardDialog.open_for(host, int(e[0]), func(): pass, "Collection", true)
		assert_int(d.price_tag.price).is_equal(int(e[1]))
		assert_bool(d.buy_button.disabled).is_false()
		d.queue_free()
		await get_tree().process_frame


## Below the rising price the price reads short; Buy stays enabled (owner, 14 Dec 2026, #13: its press offers the gem
## shop, GemShortDialog).
func test_the_buy_modal_reads_short_below_the_rising_price() -> void:
	CollectionFx.own([UNIT], 1)
	GemBank.set_total(149)
	var host: Control = await _host(Control.new())
	var d := BuyCardDialog.open_for(host, UNIT, func(): pass, "Collection", true)
	assert_bool(d.buy_button.disabled).is_false()
	assert_str(d.buy_button.tooltip_text).is_empty()
	assert_bool(GemShortDialog.is_short(d.block_reason())).is_true()
	assert_bool(d.price_tag.affordable()).is_false()
	d.queue_free()
	await get_tree().process_frame
	var d2 := BuyCardDialog.open_for(host, BASIC, func(): pass, "Collection")   # 50: affordable
	assert_bool(d2.buy_button.disabled).is_false()


## The deck builder's "Buy another copy": the modal shows the next copy's price, Buy charges it, and the next ask
## shows the one after.
func test_buy_another_copy_shows_and_charges_the_next_price() -> void:
	CollectionFx.own([UNIT], 1)
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	db.show_preview(UNIT)
	assert_bool(db.ui_add()).is_true()
	assert_bool(db.ui_add()).is_false()
	var d := _dialog(db)
	assert_str(d.modal.title_label.text).is_equal(BuyCardDialog.TITLE_MORE)
	assert_int(d.price_tag.price).is_equal(150)
	d.buy_button.pressed.emit()
	assert_int(GemBank.total()).is_equal(850)
	await get_tree().process_frame
	assert_bool(db.ui_add()).is_true()
	assert_bool(db.ui_add()).is_false()
	var d2 := _dialog(db)
	assert_int(d2.price_tag.price).is_equal(200)
	d2.buy_button.pressed.emit()
	assert_int(GemBank.total()).is_equal(650)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(3)


# ------------------------------------------------------------------------------------------------ customise

func test_customise_buy_a_copy_asks_the_next_price_and_follows_each_purchase() -> void:
	CollectionFx.own([UNIT], 2)
	GemBank.set_total(1000)
	var s: CustomiseCardScreen = auto_free(CustomiseCardScreen.new(UNIT))
	add_child(s)
	await await_idle_frame()
	assert_int(s.buy_button.price).is_equal(200)
	assert_dict(s.buy()).is_not_empty()
	assert_int(GemBank.total()).is_equal(800)
	assert_int(s.buy_button.price).is_equal(250)
	# Short of the next price: BUY A COPY reads short (owner, 14 Dec 2026, #13: still clickable, it offers the gem shop).
	GemBank.set_total(249)
	s.refresh()
	assert_bool(s.buy_button.short).is_true()
	assert_bool(s.buy_button.disabled).is_false()


func test_customise_a_spell_stays_at_its_base_price() -> void:
	CollectionFx.own([SPELL], 3)
	GemBank.set_total(1000)
	var s: CustomiseCardScreen = auto_free(CustomiseCardScreen.new(SPELL))
	add_child(s)
	await await_idle_frame()
	assert_int(s.buy_button.price).is_equal(150)
	s.buy()
	assert_int(s.buy_button.price).is_equal(150)
	assert_int(GemBank.total()).is_equal(850)


# ------------------------------------------------------------------------------------------------ buy missing

## The deck builder's Buy missing (owner, 14 Dec 2026, #15: the only Buy missing; the Decks page shows INCOMPLETE and
## the count only).
func _builder_on(deck: String) -> DeckBuilder:
	var db: DeckBuilder = await _host(DeckBuilder.new())
	assert_bool(db.open_saved(deck)).is_true()
	await get_tree().process_frame
	return db


## A deck of three Units and two spells, none owned: Buy missing totals each copy at its own price and buying them
## all charges exactly the total.
func test_buy_missing_totals_the_rising_prices_and_charges_exactly_that() -> void:
	DeckStore.save_deck("Old", [UNIT, UNIT, UNIT, SPELL, SPELL])
	GemBank.set_total(1000)
	var db := await _builder_on("Old")
	var m := db.missing_strip()
	var want := 100 + 150 + 200 + 2 * 150
	assert_int(m.total_price()).is_equal(want)
	assert_int(m.price_tag.price).is_equal(want)
	assert_int(db.buy_missing()).is_equal(5)
	assert_int(GemBank.total()).is_equal(1000 - want)
	assert_int(CardCollection.owned_count(UNIT)).is_equal(3)


func test_the_total_follows_the_copies_already_owned() -> void:
	CollectionFx.own([UNIT], 1)
	DeckStore.save_deck("Old", [UNIT, UNIT, UNIT])
	GemBank.set_total(1000)
	var db := await _builder_on("Old")
	assert_int(db.missing_strip().total_price()).is_equal(150 + 200)
	assert_int(db.missing_strip().price_tag.price).is_equal(150 + 200)


## Short of the total: the price reads short, and Buy missing buys nothing and offers the gem shop (owner, 14 Dec 2026,
## #13; it bought what the gems covered before).
func test_the_total_reads_short_when_the_gems_do_not_cover_every_copy() -> void:
	DeckStore.save_deck("Old", [UNIT, UNIT])
	GemBank.set_total(100 + 150 - 1)
	var db := await _builder_on("Old")
	assert_int(db.missing_strip().price_tag.price).is_equal(100 + 150)
	assert_bool(db.missing_strip().price_tag.affordable()).is_false()
	assert_int(db.buy_missing()).is_equal(0)
	assert_object(GemShortDialog.find(db)).is_not_null()
	assert_int(CardCollection.owned_count(UNIT)).is_equal(0)
	assert_int(GemBank.total()).is_equal(249)


func test_the_builders_buy_missing_charges_its_total() -> void:
	CollectionFx.own([UNIT], 1)
	DeckStore.save_deck("Old", [UNIT, UNIT, UNIT, SPELL])
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	assert_bool(db.open_saved("Old")).is_true()
	await get_tree().process_frame
	var m := db.missing_strip()
	var want := 150 + 200 + 150
	assert_int(m.total_price()).is_equal(want)
	assert_int(m.price_tag.price).is_equal(want)
	assert_int(db.buy_missing()).is_equal(3)
	assert_int(GemBank.total()).is_equal(1000 - want)


# ------------------------------------------------------------------------------------------------ card list

func test_a_locked_units_price_label_is_its_first_copy() -> void:
	var s: CardListScreen = await _host(CardListScreen.new())
	var foot := s.browser.own_foot(UNIT)
	if foot == null:
		return   # not on the first page: covered by the widget tests
	assert_bool(foot.price_shown()).is_true()
	assert_int(foot.price.card_id).is_equal(UNIT)
	assert_int(foot.price.price).is_equal(100)


# ------------------------------------------------------------------------------------------------ lock and flip
# Owner, 11 Dec 2026: "when a card flips to show the effect, the locked icon and dark overlay should flip with it so
# they can see the effects clearly".

func test_the_lock_turns_away_with_the_face_and_back_with_it() -> void:
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(UNIT)
	if w == null:
		return
	var badge := w.get_node("LockBadge") as OwnershipUi.LockBadge
	assert_bool(OwnershipUi.shows_locked(w)).is_true()
	assert_bool(w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT)).is_true()
	# Half way to edge on: the seal narrows with the face, the dim still on.
	w.flip_t = 0.25
	assert_bool(badge.visible).is_true()
	assert_float(badge.scale.x).is_equal_approx(cos(0.25 * PI), 0.001)
	assert_bool(w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT)).is_true()
	# Edge on and past: the rules back shows clear (no seal, no dim).
	w.flip_t = 0.5
	assert_bool(badge.visible).is_false()
	assert_bool(w.modulate.is_equal_approx(Color.WHITE)).is_true()
	w.flip_t = 1.0
	assert_bool(badge.visible).is_false()
	assert_bool(w.modulate.is_equal_approx(Color.WHITE)).is_true()
	# The dim eases off on the way (no pop at a single frame).
	w.flip_t = 0.4
	assert_float(w.modulate.r).is_greater(OwnershipUi.LOCK_TINT.r)
	assert_float(w.modulate.r).is_less(1.0)
	# Back to the front: the lock returns whole.
	w.flip_t = 0.0
	assert_bool(badge.visible).is_true()
	assert_float(badge.scale.x).is_equal_approx(1.0, 0.001)
	assert_bool(w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT)).is_true()
	assert_bool(OwnershipUi.shows_locked(w)).is_true()


func test_a_hovered_locked_card_flips_to_a_clear_back() -> void:
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(UNIT)
	if w == null or not w.flip_on_hover:
		return
	w.mouse_entered.emit()
	await get_tree().create_timer(0.6).timeout
	assert_float(w.flip_t).is_equal(1.0)
	assert_bool((w.get_node("LockBadge") as Control).visible).is_false()
	assert_bool(w.modulate.is_equal_approx(Color.WHITE)).is_true()
	w.mouse_exited.emit()
	await get_tree().create_timer(0.6).timeout
	assert_float(w.flip_t).is_equal(0.0)
	assert_bool(w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT)).is_true()


func test_the_lock_follows_a_flip_in_the_deck_builder_too() -> void:
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var w := db.cell_widget(UNIT)
	if w == null:
		return
	assert_bool(OwnershipUi.shows_locked(w)).is_true()
	w.flip_t = 1.0
	assert_bool((w.get_node("LockBadge") as Control).visible).is_false()
	assert_bool(w.modulate.is_equal_approx(Color.WHITE)).is_true()
	w.flip_t = 0.0
	assert_bool(w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT)).is_true()


## A lock laid on a card already turned to its back (a re-sync while hovered) stays off until the front returns.
func test_a_lock_laid_on_a_flipped_card_waits_for_the_front() -> void:
	var w: CardWidget = auto_free(CardWidget.new().setup(MatchView.summary_view(Series.card_summary(UNIT)), "mini"))
	add_child(w)
	w.flip_on_hover = true
	w.flip_t = 1.0
	OwnershipUi.set_locked(w, true)
	assert_bool(w.modulate.is_equal_approx(Color.WHITE)).is_true()
	assert_bool((w.get_node("LockBadge") as Control).visible).is_false()
	w.flip_t = 0.0
	assert_bool(w.modulate.is_equal_approx(OwnershipUi.LOCK_TINT)).is_true()
	assert_bool((w.get_node("LockBadge") as Control).visible).is_true()
