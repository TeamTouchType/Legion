extends GdUnitTestSuite
## Owner, 11 Dec 2026 (design/owner-feedback-2026-12-11.md, group O): "we also need to add a more fancy unlock sound
## when you unlock a card for the first time, we play the gem sound but we need a sparkle clink sound too and a little
## unlock icon animation". A first copy bought from the card list or the deck builder plays the gem sound at the click
## and the card_unlock clink as the lock opens (OwnershipUi.UnlockFx: the shackle springs open, the seal bounces with
## a glint, floats up and fades, the dim lifts, gold glints burst); a later copy is no unlock (no clink, no piece);
## Reduce motion keeps the clink and only fades the open lock and the dim.
## Tests run without Steam, on their own collection, deck and settings files.

const FastWait := preload("res://tests/helpers/fast_wait.gd")

const SETTINGS := "user://test_card_unlock_anim.cfg"
var _steam_was := false
var _reduce_was := false
var _muted_was := false


func before_test() -> void:
	_steam_was = SteamBridge._ok
	SteamBridge._ok = false
	_reduce_was = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	Sfx.load_settings()
	_muted_was = Sfx._muted
	Sfx._muted = false
	Sfx._reset_limiter()
	Sfx._reset_ui()
	Sfx.debug_played.clear()
	PlayerProfile.path_override = SETTINGS
	_wipe_settings()
	CollectionFx.begin()
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	_wipe_settings()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	SteamBridge._ok = _steam_was
	UIStyle.reduce_motion = _reduce_was
	Sfx._muted = _muted_was
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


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


## The first collectible Main Deck card that is not free, a Basic Unit nor disabled.
func _card() -> int:
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardCollection.is_free(id) or CardDB.is_disabled(id) or DeckStore.is_extra(id) \
				or String(d.get("category", "")) == CardBrowser.BASIC_CATEGORY:
			continue
		return id
	return -1


func _clinks() -> int:
	return Sfx.debug_played.count(OwnershipUi.UNLOCK_SFX)


func _fx(w: Control) -> OwnershipUi.UnlockFx:
	return w.get_node_or_null("UnlockFx") as OwnershipUi.UnlockFx


# ------------------------------------------------------------------------------------------------ the sound

func test_card_unlock_is_a_registered_sound_with_its_file() -> void:
	assert_bool(Sfx.NAMES.has("card_unlock")).is_true()
	assert_str(Sfx.asset_path("card_unlock")).is_equal(Sfx.DIR + "card_unlock.wav")
	# Not a coalesced UI sound: it layers on the gem sound instead of replacing it.
	assert_bool(Sfx.UI_PRIORITY.has("card_unlock")).is_false()


# ------------------------------------------------------------------------------------------------ first copy

func test_a_first_copy_plays_the_clink_as_the_lock_opens_and_the_lock_animates_away() -> void:
	# Arrange
	var id := _card()
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	# Act: one click buys the first copy
	w.pressed.emit(w)
	# Assert: the gem sound at once; the clink waits for the gems to land and the lock to open
	assert_bool(Sfx.debug_ui.has(OwnershipUi.BUY_SFX)).is_true()
	assert_int(_clinks()).is_equal(0)
	assert_object(_fx(w)).is_null()
	await get_tree().create_timer(OwnershipUi.FLY_TIME + 0.05).timeout
	assert_int(_clinks()).is_equal(1)
	var fx := _fx(w)
	assert_object(fx).is_not_null()
	var badge := w.get_node_or_null("LockBadgeGone") as OwnershipUi.LockBadge
	assert_object(badge).is_not_null()
	# The shackle has sprung open by UNLOCK_SNAP, the seal bounced up past full size with its glint, the dim lifting.
	fx.set_t(OwnershipUi.UNLOCK_SNAP)
	assert_float(badge.open_k).is_greater_equal(0.95)
	assert_float(badge.scale.x).is_greater(1.05)
	assert_float(badge.glint).is_greater(0.5)
	assert_float(badge.rise).is_equal(0.0)
	# Later the seal floats up and fades; at the end the dim is gone.
	fx.set_t(0.65)
	assert_float(badge.rise).is_greater(0.0)
	assert_float(badge.alpha).is_less(0.5)
	assert_float(w.modulate.r).is_equal_approx(1.0, 0.001)
	# Act: let it play out
	await FastWait.settle(OwnershipUi.UNLOCK_TIME + 0.2)
	# Assert: the lock and the piece are gone, the card at full brightness, one clink in all
	assert_object(w.get_node_or_null("LockBadgeGone")).is_null()
	assert_object(w.get_node_or_null("LockBadge")).is_null()
	assert_object(_fx(w)).is_null()
	assert_that(w.modulate).is_equal(Color.WHITE)
	assert_float(w.fx_flash).is_equal(0.0)
	assert_int(_clinks()).is_equal(1)


func test_the_deck_builder_unlocks_a_card_the_same_way() -> void:
	var id := _card()
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var w := db.cell_widget(id)
	w.pressed.emit(w)
	assert_bool(Sfx.debug_ui.has(OwnershipUi.BUY_SFX)).is_true()
	await get_tree().create_timer(OwnershipUi.FLY_TIME + 0.05).timeout
	assert_int(_clinks()).is_equal(1)
	assert_object(_fx(w)).is_not_null()
	await FastWait.settle(OwnershipUi.UNLOCK_TIME + 0.2)
	assert_object(w.get_node_or_null("LockBadgeGone")).is_null()
	assert_object(_fx(w)).is_null()
	assert_that(w.modulate).is_equal(Color.WHITE)


func test_a_first_copy_with_no_card_on_screen_still_clinks() -> void:
	var id := _card()
	GemBank.set_total(1000)
	var host: Control = await _host(Control.new())
	assert_dict(OwnershipUi.buy(id, host)).is_not_empty()
	assert_bool(Sfx.debug_ui.has(OwnershipUi.BUY_SFX)).is_true()
	assert_int(_clinks()).is_equal(1)


# ------------------------------------------------------------------------------------------------ later copies

func test_a_second_copy_is_no_unlock() -> void:
	# Arrange: one copy owned, every copy in the deck, so the builder's Buy buys another
	var id := _card()
	CollectionFx.own([id], 1)
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var w := db.cell_widget(id)
	# Act
	assert_dict(db.buy_card(id)).is_not_empty()
	await FastWait.settle(OwnershipUi.FLY_TIME + 0.2)
	# Assert: the gem sound, no clink, no unlock piece
	assert_int(CardCollection.owned_count(id)).is_equal(2)
	assert_bool(Sfx.debug_ui.has(OwnershipUi.BUY_SFX)).is_true()
	assert_int(_clinks()).is_equal(0)
	assert_object(_fx(w)).is_null()


# ------------------------------------------------------------------------------------------------ reduce motion

func test_reduce_motion_fades_the_open_lock_without_movement() -> void:
	# Arrange
	UIStyle.reduce_motion = true
	var id := _card()
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	var base_pos := (w.get_node("LockBadge") as Control).position
	# Act: no gems fly, so the unlock starts with the click
	w.pressed.emit(w)
	# Assert: the clink with the gem sound; the lock shows open and only fades, no bounce, rise or glints
	assert_bool(Sfx.debug_ui.has(OwnershipUi.BUY_SFX)).is_true()
	assert_int(_clinks()).is_equal(1)
	var fx := _fx(w)
	assert_object(fx).is_not_null()
	assert_bool(fx.still).is_true()
	var badge := w.get_node("LockBadgeGone") as OwnershipUi.LockBadge
	fx.set_t(OwnershipUi.UNLOCK_FADE / 2.0)
	assert_float(badge.open_k).is_equal(1.0)
	assert_that(badge.scale).is_equal(Vector2.ONE)
	assert_float(badge.rise).is_equal(0.0)
	assert_that(badge.position).is_equal(base_pos)
	assert_float(badge.glint).is_equal(0.0)
	assert_float(badge.alpha).is_equal_approx(0.5, 0.01)
	await FastWait.settle(OwnershipUi.UNLOCK_FADE + 0.15)
	assert_object(w.get_node_or_null("LockBadgeGone")).is_null()
	assert_object(_fx(w)).is_null()
	assert_that(w.modulate).is_equal(Color.WHITE)


# ------------------------------------------------------------------------------------------------ easing

func test_the_spring_starts_shut_ends_open_and_overshoots_between() -> void:
	assert_float(OwnershipUi.UnlockFx.back_out(0.0)).is_equal_approx(0.0, 0.0001)
	assert_float(OwnershipUi.UnlockFx.back_out(1.0)).is_equal_approx(1.0, 0.0001)
	assert_float(OwnershipUi.UnlockFx.back_out(0.6)).is_greater(1.0)


# ------------------------------------------------------------------------------------------------ a hovered card

## Hovers card `w` as the pointer does (it lifts and turns to its rules back, the dim and seal easing off with the
## face) and waits for the turn to finish.
func _hover(w: CardWidget) -> void:
	w.mouse_entered.emit()
	await FastWait.settle(0.45)


## Follows the unlock of `w` frame by frame until its seal is gone (or `limit` s): the most the seal showed and the
## card was dimmed (0..1 of the locked tint) before the shackle first moved, whether it ever moved, and the last dim.
func _watch_unlock(w: CardWidget, limit: float = 2.5) -> Dictionary:
	var out := {"seal": 0.0, "dim": 0.0, "opened": false, "frames_before_open": 0}
	var locked: Color = OwnershipUi.lock_tints(w)[0]
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		var b := w.get_node_or_null("LockBadgeGone") as OwnershipUi.LockBadge
		if b == null and w.get_node_or_null("UnlockFx") == null and out["opened"]:
			break
		var dim := clampf((1.0 - w.modulate.r) / (1.0 - locked.r), 0.0, 1.0)
		if b != null and b.open_k > 0.0:
			out["opened"] = true
		if not out["opened"]:
			out["frames_before_open"] = int(out["frames_before_open"]) + 1
			var seal := (b.alpha * absf(b.scale.x)) if b != null and b.is_visible_in_tree() else 0.0
			out["seal"] = maxf(float(out["seal"]), seal)
			out["dim"] = maxf(float(out["dim"]), dim)
	out["last_dim"] = clampf((1.0 - w.modulate.r) / (1.0 - locked.r), 0.0, 1.0)
	return out


## Owner, 11 Dec 2026 (after 0.8.23): "when the card is hovered and they click it the darkening effect and lock should
## quickly fade in then unlock then fade out". A hovered card shows its rules back with no dim or seal.
func test_a_hovered_card_brings_its_lock_and_dim_back_before_it_opens() -> void:
	# Arrange: the locked card hovered (turned to its rules, the dim and seal gone with the face)
	var id := _card()
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	await _hover(w)
	assert_float(w.flip_t).is_equal(1.0)
	assert_float(w.modulate.r).is_equal_approx(1.0, 0.01)
	# Act
	w.pressed.emit(w)
	var seen := await _watch_unlock(w)
	# Assert: the seal and the dim came back near full before the shackle moved, then the dim reached 0
	assert_bool(seen["opened"]).is_true()
	assert_float(seen["seal"]).is_greater(0.8)
	assert_float(seen["dim"]).is_greater(0.8)
	assert_float(seen["last_dim"]).is_equal(0.0)
	assert_object(w.get_node_or_null("LockBadgeGone")).is_null()
	assert_int(_clinks()).is_equal(1)
	# The card keeps its hover: still lifted, and back on its rules once the unlock is over.
	assert_bool(w.pointer_inside()).is_true()
	await FastWait.settle(0.45)
	assert_float(w.flip_t).is_equal(1.0)
	w.mouse_exited.emit()


func test_a_hovered_card_in_the_deck_builder_brings_its_lock_back_too() -> void:
	var id := _card()
	GemBank.set_total(1000)
	var db: DeckBuilder = await _host(DeckBuilder.new())
	var w := db.cell_widget(id)
	await _hover(w)
	w.pressed.emit(w)
	var seen := await _watch_unlock(w)
	assert_bool(seen["opened"]).is_true()
	assert_float(seen["seal"]).is_greater(0.8)
	assert_float(seen["dim"]).is_greater(0.8)
	assert_float(seen["last_dim"]).is_equal(0.0)
	w.mouse_exited.emit()


func test_reduce_motion_a_hovered_card_fades_its_lock_in_and_out_without_movement() -> void:
	# Arrange
	UIStyle.reduce_motion = true
	var id := _card()
	GemBank.set_total(1000)
	var s: CardListScreen = await _host(CardListScreen.new())
	var w := s.browser.cell_widget(id)
	await _hover(w)
	assert_float(w.flip_t).is_equal(1.0)
	# Act
	w.pressed.emit(w)
	var fx := _fx(w)
	assert_object(fx).is_not_null()
	var badge := w.get_node("LockBadgeGone") as OwnershipUi.LockBadge
	var seal_max := 0.0
	var moved := false
	while is_instance_valid(badge):
		await get_tree().process_frame
		if not is_instance_valid(badge):
			break
		seal_max = maxf(seal_max, badge.alpha if badge.is_visible_in_tree() else 0.0)
		moved = moved or badge.rise != 0.0 or badge.scale != Vector2.ONE
	# Assert: the seal came back and went, the card turned at once (no turning animation), nothing moved
	assert_float(seal_max).is_greater(0.8)
	assert_bool(moved).is_false()
	assert_that(w.modulate).is_equal(Color.WHITE)
	assert_float(w.flip_t).is_equal(1.0)   # back on its rules, still hovered
	assert_int(_clinks()).is_equal(1)
	w.mouse_exited.emit()


# ---------------------------------------------------------------- nothing in the engine's log

const EngineErrors := preload("res://tests/helpers/engine_errors.gd")


## A card the pointer never turned unlocks under Reduced motion without an engine error each frame.
func test_a_card_never_turned_unlocks_without_engine_errors_under_reduced_motion() -> void:
	UIStyle.reduce_motion = true
	var w := CardWidget.new().setup(MatchView.summary_view(Series.card_summary(_card())), "big")
	await _host(w)
	OwnershipUi.set_locked(w, true)
	var b := w.get_node("LockBadge") as OwnershipUi.LockBadge
	w.flip_t = 1.0   # turned by something else than its own hover
	var errors := EngineErrors.start()
	OwnershipUi.UnlockFx.start(w, b, Color.WHITE)
	await FastWait.settle(0.6)
	assert_array(errors.stop()).is_empty()


## The screen closes while a purchase's gems still fly: nothing is left that reaches for the freed card.
func test_a_screen_closed_while_the_gems_fly_logs_no_error() -> void:
	var id := _card()
	GemBank.set_total(1000)
	var host: Control = Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	var w := CardWidget.new().setup(MatchView.summary_view(Series.card_summary(id)), "big")
	host.add_child(w)
	OwnershipUi.set_locked(w, true)
	await get_tree().process_frame
	var errors := EngineErrors.start()
	assert_dict(OwnershipUi.buy(id, host, w)).is_not_empty()
	host.free()
	await FastWait.settle(1.2)
	assert_array(errors.stop()).is_empty()
