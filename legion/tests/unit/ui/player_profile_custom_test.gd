extends GdUnitTestSuite
## The player's profile customisation (owner, 9 Dec 2026): the chosen name and icon persist in the settings
## file, an empty name is the default, the defaults without Steam, the profile dialog (pick, Save, Esc), the
## main menu's clickable profile block and its refresh, and the lobby's "you" seat. Tests run without Steam
## and use their own settings file.

const PATH := "user://test_player_profile_custom.cfg"
var _steam_was := false
var _steam_msg := ""


func before_test() -> void:
	# Steam off, whatever the machine's Steam client does (GodotSteam connects at startup when the client accepts).
	_steam_was = SteamBridge._ok
	_steam_msg = SteamBridge._message
	SteamBridge._ok = false
	SteamBridge._message = SteamBridge.OFF_NOTICE
	PlayerProfile.path_override = PATH
	CollectionFx.begin()   # an empty collection: no card icons unlocked by other tests' games (11 Dec 2026)
	_wipe()


func after_test() -> void:
	_wipe()
	CollectionFx.end()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	SteamBridge._ok = _steam_was
	SteamBridge._message = _steam_msg


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()


## Unlocks the card icons (mastery tier 2) of the first `n` collectible cards with art; their icon ids, in picker
## order (owner, 14 Dec 2026, #12: the default portraits are gone, the card icons are the picker).
func _unlock(n: int) -> Array:
	var ids := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if id != PlayerProfile.AVATAR_CARD and CardArt.has_art(id) and not CardCollection.is_free(id):
			ids.append(id)
			if ids.size() == n:
				break
	for id in ids:
		CollectionFx.set_mastery(int(id), 3)
	return CardDB.sort_ids(ids).map(func(i): return PlayerProfile.portrait_icon(int(i)))


func _menu() -> MainMenu:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	var mm := MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	return mm


# ---------------------------------------------------------------- PlayerProfile

func test_defaults_without_steam_are_player_and_the_placeholder_portrait() -> void:
	# Arrange: no saved profile, no Steam
	assert_bool(SteamBridge.available()).is_false()
	# Act / Assert
	assert_str(PlayerProfile.display_name()).is_equal("Player")
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.portrait_icon(PlayerProfile.AVATAR_CARD))
	assert_object(PlayerProfile.avatar()).is_equal(load(CardArt.path_for(PlayerProfile.AVATAR_CARD)))


func test_icon_choices_without_steam_are_the_unlocked_card_icons() -> void:
	# Owner, 14 Dec 2026, #12: no default portraits; without Steam the card icons alone.
	assert_array(PlayerProfile.icon_choices()).is_empty()
	var icons := _unlock(3)
	var ids := PlayerProfile.icon_choices()
	assert_array(ids).is_equal(icons)
	assert_array(ids).not_contains([PlayerProfile.STEAM_ICON])


func test_saved_name_and_icon_persist_across_a_reload() -> void:
	# Arrange
	var icon: String = _unlock(4)[3]
	# Act
	PlayerProfile.save("Ser Wyn", icon)
	PlayerProfile.reset_cache()
	# Assert: read back from the file
	assert_str(PlayerProfile.display_name()).is_equal("Ser Wyn")
	assert_str(PlayerProfile.icon_id()).is_equal(icon)
	assert_object(PlayerProfile.avatar()).is_equal(load(CardArt.path_for(PlayerProfile.icon_card(icon))))
	var cf := ConfigFile.new()
	assert_int(cf.load(PATH)).is_equal(OK)
	assert_str(String(cf.get_value(PlayerProfile.SECTION, PlayerProfile.KEY_NAME, ""))).is_equal("Ser Wyn")


func test_empty_name_reverts_to_the_default() -> void:
	PlayerProfile.save("Ser Wyn", "")
	PlayerProfile.save("   ", "")
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.custom_name()).is_equal("")
	assert_str(PlayerProfile.display_name()).is_equal("Player")


func test_name_is_cleaned_and_capped() -> void:
	PlayerProfile.save("  [b]Bold[/b] " + "x".repeat(40), "")
	var n := PlayerProfile.display_name()
	assert_str(n).not_contains("[")
	assert_int(n.length()).is_less_equal(PlayerProfile.NAME_MAX)
	assert_str(n).starts_with("Bold")


func test_unknown_or_unavailable_icon_falls_back_to_the_default() -> void:
	# A Steam avatar chosen on another run is not offered without Steam; an unknown portrait never is.
	var cf := ConfigFile.new()
	cf.set_value(PlayerProfile.SECTION, PlayerProfile.KEY_ICON, PlayerProfile.STEAM_ICON)
	cf.save(PATH)
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.default_icon())
	PlayerProfile.save("", "card:99999")
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.default_icon())


func test_saving_keeps_the_other_sections_of_the_settings_file() -> void:
	var cf := ConfigFile.new()
	cf.set_value("customise", "table", "storm")
	cf.save(PATH)
	PlayerProfile.save("Ana", "")
	var back := ConfigFile.new()
	back.load(PATH)
	assert_str(String(back.get_value("customise", "table", ""))).is_equal("storm")


func test_avatar_zoom_meta_shows_a_whole_face() -> void:
	# A Steam avatar carries ZOOM_META 1.0 (drawn whole); card art has none (zoomed in on the face).
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	assert_float(float(tex.get_meta(GiltAvatar.ZOOM_META, GiltAvatar.DEFAULT_ZOOM))).is_equal(GiltAvatar.DEFAULT_ZOOM)
	tex.set_meta(GiltAvatar.ZOOM_META, 1.0)
	assert_float(float(tex.get_meta(GiltAvatar.ZOOM_META, GiltAvatar.DEFAULT_ZOOM))).is_equal(1.0)


# ---------------------------------------------------------------- the dialog and the menu

func test_dialog_offers_every_icon_and_marks_the_current_one() -> void:
	_unlock(3)
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	assert_int(d.choices.size()).is_equal(PlayerProfile.icon_choices().size())
	var marked := d.choices.filter(func(c): return c.chosen)
	assert_int(marked.size()).is_equal(1)
	assert_str(marked[0].icon_id).is_equal(PlayerProfile.icon_id())
	# Owner (9 Dec 2026): the default name is pre-filled as the field's text (no custom name yet), and stays
	# its placeholder (a cleared field is the default again).
	assert_str(d.name_field.placeholder_text).is_equal("Player")
	assert_str(d.name_field.text).is_equal("Player")


func test_dialog_save_writes_the_picked_icon_and_name() -> void:
	# Arrange
	var icon: String = _unlock(6)[5]
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	d.open(self)
	var fired := [0]
	d.saved.connect(func(): fired[0] += 1)
	# Act
	d.choice_for(icon).pressed.emit()
	d.name_field.text = "Mira"
	d.save_button.pressed.emit()
	# Assert
	assert_int(fired[0]).is_equal(1)
	assert_str(PlayerProfile.display_name()).is_equal("Mira")
	assert_str(PlayerProfile.icon_id()).is_equal(icon)
	assert_bool(d.choice_for(icon).chosen).is_true()


func test_profile_block_click_opens_the_chooser_and_esc_closes_it() -> void:
	# Owner, 9 Dec 2026, batch 4: the profile block opens the chooser (Profile, Customisation, Statistics).
	var mm := _menu()
	var prof := mm.top_bar.left_box.find_child("Profile", false, false) as Control
	assert_int(prof.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	prof.gui_input.emit(click)
	assert_bool(mm.dialog_open()).is_true()
	assert_object(mm.find_child("ProfileMenu", true, false)).is_not_null()
	assert_object(mm.find_child("ProfileDialog", true, false)).is_null()
	mm.step_back()
	assert_bool(mm.dialog_open()).is_false()
	assert_str(mm.page).is_equal("")


func test_saving_refreshes_the_top_bar_profile() -> void:
	var mm := _menu()
	var d := mm.open_profile()
	d.name_field.text = "Mira"
	d.save_button.pressed.emit()
	var prof := mm.top_bar.left_box.get_node("Profile") as Control
	assert_str((prof.find_child("PlayerName", true, false) as Label).text).is_equal("Mira")
	assert_int(mm.top_bar.left_box.get_children().filter(func(c): return String(c.name).begins_with("Profile")).size()).is_equal(1)


func test_lobby_you_seat_shows_the_chosen_name_and_icon() -> void:
	var icon: String = _unlock(3)[2]
	PlayerProfile.save("Mira", icon)
	var seat: GiltSeat = auto_free(MainMenu._you_seat("Host"))
	assert_str(seat.title).is_equal("Mira")
	assert_object(seat.avatar.texture).is_equal(PlayerProfile.icon_texture(icon))


# ---------------------------------------------------------------- owner's notes, 9 Dec 2026 (second pass)

func test_initial_name_prefills_the_steam_name_until_the_player_picks_their_own() -> void:
	# Never renamed: the Steam persona is the field's text; a saved name shows that name.
	assert_str(ProfileDialog.initial_name("", "Fergus")).is_equal("Fergus")
	assert_str(ProfileDialog.initial_name("Ser Wyn", "Fergus")).is_equal("Ser Wyn")


func test_dialog_shows_a_saved_custom_name_as_its_text() -> void:
	# Arrange
	PlayerProfile.save("Ser Wyn", "")
	# Act
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	# Assert
	assert_str(d.name_field.text).is_equal("Ser Wyn")


func test_dialog_does_not_focus_the_name_field_when_it_opens() -> void:
	# Arrange
	_unlock(3)
	var mm := _menu()
	# Act
	var d := mm.open_profile()
	await await_idle_frame()
	await await_idle_frame()
	# Assert: the name field is not focused (the chosen icon holds the keyboard focus)
	assert_bool(d.name_field.has_focus()).is_false()
	assert_bool(d.choice_for(d.chosen_icon).has_focus()).is_true()


func test_profile_dialog_scrim_stops_the_pointer_over_the_whole_menu() -> void:
	# Arrange
	var mm := _menu()
	# Act
	var d := mm.open_profile()
	await await_idle_frame()
	# Assert: a full-rect scrim that stops the pointer, so the menu behind gets no hover
	assert_int(d.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	assert_vector(d.size).is_equal(mm.size)
	assert_bool(d.get_global_rect().encloses(mm.card_fan.holders[2].get_global_rect())).is_true()


func test_card_fan_gets_no_pointer_while_the_profile_dialog_covers_it() -> void:
	# Arrange: a point on the centre showcase card, the profile dialog open over it
	_unlock(3)
	var mm := _menu()
	var fan := mm.card_fan
	var centre: MenuCardFan.FanCard = fan.holders[2]
	var p: Vector2 = centre.get_global_transform() * (MenuCardFan.CARD / 2.0)
	var d := mm.open_profile()
	var icon := d.choices[0]
	# Act: the GUI puts the pointer on the dialog (its scrim or one of its icons)
	fan.update_pointer(fan.pointer_for(p, icon), 10.0)
	fan.update_pointer(fan.pointer_for(p, d), 11.0)
	# Assert: the fan neither splays nor lifts a card above the dialog
	assert_bool(fan.splayed).is_false()
	assert_object(fan.hovered).is_null()
	# The menu itself (nothing over the fan) still hands the pointer on
	assert_vector(fan.pointer_for(p, mm)).is_equal(p)
	assert_vector(fan.pointer_for(p, null)).is_equal(p)


func test_card_fan_gets_no_pointer_under_the_cog_dropdown() -> void:
	var mm := _menu()
	mm.toggle_cog_menu()
	var p := Vector2(1300, 300)
	assert_vector(mm.card_fan.pointer_for(p, mm.cog_menu)).is_not_equal(p)
	mm.cog_menu.close()
