extends "res://tests/helpers/ui_suite.gd"
## Owner, 11 Dec 2026, #6: "Allow adding a new deck in the pre-game lobby deck select screen". On the deck stage of an
## online series (a real ENet connection) the Custom tab leads with the Decks page's New Deck tile; it opens the deck
## builder over the game screen (LobbyDeckBuilder) without touching the session: the connection, the series and the
## other player's view carry on while the builder is open, the game screen's own keys are off meanwhile, and a saved
## deck comes back chosen on the Custom tab, ready to lock in.

const DECK := "Lobby Deck 1211"
const COLLECTION := "user://test_collection_lobby_new_deck.json"
## A unit the test owns one copy of.
const UNIT := 7

var port := 0
var host: NetSession
var client: NetSession
var roots: Array = []
var _saved_reduce := false


func before_test() -> void:
	SteamOff.begin()
	port = NetTestPorts.one()
	SeriesStore.DIR = "user://test_saves"
	_saved_reduce = UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	DeckStore.delete_deck(DECK)
	CardCollection.PATH = COLLECTION
	_wipe_collection()
	var hroot := Node.new()
	hroot.name = "H"
	add_child(hroot)
	var croot := Node.new()
	croot.name = "C"
	add_child(croot)
	roots = [hroot, croot]
	host = NetSession.new()
	hroot.add_child(host)
	client = NetSession.new()
	croot.add_child(client)


func after_test() -> void:
	SteamOff.end()
	UIStyle.reduce_motion = _saved_reduce
	DeckStore.delete_deck(DECK)
	_wipe_collection()
	CardCollection.PATH = CardCollection.TEST_PATH
	for n in roots:
		n.queue_free()
	roots = []
	for i in 5:
		await get_tree().process_frame


func _wipe_collection() -> void:
	if FileAccess.file_exists(COLLECTION):
		DirAccess.remove_absolute(COLLECTION)
	CardCollection.reset_cache()


## Host and guest connected on the deck stage; the guest's game screen shows it. Returns the guest's screen.
func _guest_screen() -> GameScreen:
	assert_str(host.host_enet(port, {"seed": 61, "best_of": 3, "deck_mode": "starter"})).is_empty()
	assert_str(client.join_enet("127.0.0.1", port)).is_empty()
	assert_bool(await wait_until(func(): return host.remote_peer != 0 and not client.local_seat.last_view.is_empty())).is_true()
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	gs.overlays.decks.tab = "custom"
	add_child(gs)
	await gs.attach(client.local_seat)
	await await_idle_frame()
	return gs


func test_new_deck_opens_the_builder_over_the_lobby_and_comes_back_chosen(timeout := 60000) -> void:
	# Arrange: the guest on the Custom tab of the deck stage
	var gs := await _guest_screen()
	var decks := gs.overlays.decks
	var tile := gs.overlays.overlay.find_child("NewDeck", true, false) as BaseButton
	# Assert 1: New Deck leads the custom decks
	assert_object(tile).is_not_null()
	assert_int(tile.get_index()).is_equal(0)
	# Act 1: New Deck
	tile.pressed.emit()
	await await_idle_frame()
	# Assert 2: the builder over the game screen, on a new deck, without the Decks / Cards tabs; the screen's keys off
	var lb := decks.builder
	assert_object(lb).is_not_null()
	assert_object(lb.get_parent()).is_same(gs)
	assert_int(lb.z_index).is_equal(UiLayers.LOBBY_BUILDER)
	assert_str(lb.builder.loaded_name()).is_empty()
	assert_array(lb.builder.header.tabs).is_empty()
	assert_str((lb.builder.header.title_box.find_child("TitleLabel", true, false) as Label).text).is_equal("NEW DECK")
	assert_bool(gs.is_processing_input()).is_false()
	assert_bool(gs.is_processing_unhandled_input()).is_false()
	# Act 2: while it is open the host locks a deck in (the session goes on underneath)
	host.local_seat.send({"t": "pick_starter", "index": 0})
	# Assert 3: the guest's screen still follows the series; the connection holds
	assert_bool(await wait_until(func(): return bool(gs.view.get("deck_ready", [false, false])[0]))).is_true()
	assert_int(host.remote_peer).is_not_equal(0)
	assert_str(host.series.stage).is_equal(Series.STAGE_DECKS)
	assert_bool(is_instance_valid(lb) and lb.is_open()).is_true()
	# Act 3: a card in, the deck named and saved (Save deck returns, as on the Decks page)
	CardCollection.grant(UNIT)
	assert_int(lb.builder.add_card(UNIT)).is_equal(1)
	lb.builder.title_edit().set_value(DECK)
	lb.builder._on_save_pressed()
	await await_idle_frame()
	await await_idle_frame()
	# Assert 4: back on the deck stage, the builder gone, the keys back, the new deck chosen on the Custom tab
	assert_bool(is_instance_valid(lb) and not lb.is_queued_for_deletion()).is_false()
	assert_object(decks.builder).is_null()
	assert_bool(gs.is_processing_input()).is_true()
	assert_bool(gs.is_processing_unhandled_input()).is_true()
	assert_str(decks.tab).is_equal("custom")
	assert_str(decks._sel_name).is_equal(DECK)
	assert_bool(decks._sel_cmd.is_empty()).is_false()
	var chosen := decks._tiles[decks._sel_key] as DeckTile
	assert_bool(chosen.selected).is_true()
	assert_bool(decks._ready_button.disabled).is_false()
	# Act 4: Ready locks it in over the network
	decks._ready_button.pressed.emit()
	# Assert 5: the guest's new deck is locked in on the host's series (both decks in: the first game starts)
	assert_bool(await wait_until(func(): return bool(host.series.deck_ready[NetSession.CLIENT_SEAT]))).is_true()
	assert_str(String(host.series.deck_names[NetSession.CLIENT_SEAT])).is_equal(DECK)
	assert_bool(await wait_until(func(): return host.series.stage == Series.STAGE_GAME)).is_true()


func test_back_without_saving_returns_to_the_deck_stage_unchanged(timeout := 60000) -> void:
	# Arrange
	var gs := await _guest_screen()
	var decks := gs.overlays.decks
	var before := DeckStore.list().size()
	var lb := decks.open_new_deck()
	# Act: a second press while open does nothing; then Back
	assert_object(decks.open_new_deck()).is_null()
	lb.builder.header.back_pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	# Assert: no deck saved, nothing chosen, the lobby connected and on the deck stage
	assert_int(DeckStore.list().size()).is_equal(before)
	assert_object(decks.builder).is_null()
	assert_str(decks._sel_key).is_empty()
	assert_int(host.remote_peer).is_not_equal(0)
	assert_str(host.series.stage).is_equal(Series.STAGE_DECKS)
	assert_bool(gs.is_processing_input()).is_true()


func test_a_locked_in_player_or_a_spectator_gets_no_new_deck(timeout := 60000) -> void:
	# Arrange: the guest locks a structure deck in
	var gs := await _guest_screen()
	client.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await wait_until(func(): return bool(gs.view.get("deck_ready", [false, false])[NetSession.CLIENT_SEAT]))).is_true()
	await await_idle_frame()
	# Act
	gs.overlays.decks.tab = "custom"
	gs.overlays.refresh()
	# Assert
	assert_bool(gs.overlays.decks.can_add_deck(true)).is_false()
	assert_object(gs.overlays.overlay.find_child("NewDeck", true, false)).is_null()


## A deck saved from the lobby does not steer the Decks page opened later: it opens as it always does, on the first deck.
func test_a_deck_saved_in_the_lobby_does_not_reopen_on_the_decks_page() -> void:
	DeckListScreen._focus_next = ""
	var page: Control = auto_free(Control.new())
	page.size = Vector2(1600, 1000)
	add_child(page)
	var lb := LobbyDeckBuilder.open(page)
	lb.builder.add_card(1)
	lb.builder.deck_name_edit.text = DECK
	assert_bool(lb.builder.save()).is_true()
	lb.builder._return_after_save()
	await get_tree().process_frame
	assert_str(DeckListScreen._focus_next).is_empty()
	DeckListScreen._focus_next = ""
