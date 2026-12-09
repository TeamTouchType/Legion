extends GdUnitTestSuite
## The player's profile customisation (owner, 9 Dec 2026): the chosen name and icon persist in the settings
## file, an empty name is the default, the defaults without Steam, the profile dialog (pick, Save, Esc), the
## main menu's clickable profile block and its refresh, and the lobby's "you" seat. Tests run without Steam
## and use their own settings file.

const PATH := "user://test_player_profile_custom.cfg"


func before_test() -> void:
	PlayerProfile.path_override = PATH
	_wipe()


func after_test() -> void:
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()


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


func test_icon_choices_without_steam_are_the_portraits() -> void:
	var ids := PlayerProfile.icon_choices()
	assert_int(ids.size()).is_equal(PlayerProfile.PORTRAITS.size())
	assert_array(ids).not_contains([PlayerProfile.STEAM_ICON])
	assert_str(ids[0]).is_equal(PlayerProfile.portrait_icon(PlayerProfile.AVATAR_CARD))


func test_saved_name_and_icon_persist_across_a_reload() -> void:
	# Arrange
	var icon := PlayerProfile.portrait_icon(int(PlayerProfile.PORTRAITS[3]))
	# Act
	PlayerProfile.save("Ser Wyn", icon)
	PlayerProfile.reset_cache()
	# Assert: read back from the file
	assert_str(PlayerProfile.display_name()).is_equal("Ser Wyn")
	assert_str(PlayerProfile.icon_id()).is_equal(icon)
	assert_object(PlayerProfile.avatar()).is_equal(load(CardArt.path_for(int(PlayerProfile.PORTRAITS[3]))))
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
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	assert_int(d.choices.size()).is_equal(PlayerProfile.icon_choices().size())
	var marked := d.choices.filter(func(c): return c.chosen)
	assert_int(marked.size()).is_equal(1)
	assert_str(marked[0].icon_id).is_equal(PlayerProfile.icon_id())
	# The name field shows the default as its placeholder and starts empty (no custom name yet).
	assert_str(d.name_field.placeholder_text).is_equal("Player")
	assert_str(d.name_field.text).is_equal("")


func test_dialog_save_writes_the_picked_icon_and_name() -> void:
	# Arrange
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	d.open(self)
	var fired := [0]
	d.saved.connect(func(): fired[0] += 1)
	var icon := PlayerProfile.portrait_icon(int(PlayerProfile.PORTRAITS[5]))
	# Act
	d.choice_for(icon).pressed.emit()
	d.name_field.text = "Mira"
	d.save_button.pressed.emit()
	# Assert
	assert_int(fired[0]).is_equal(1)
	assert_str(PlayerProfile.display_name()).is_equal("Mira")
	assert_str(PlayerProfile.icon_id()).is_equal(icon)
	assert_bool(d.choice_for(icon).chosen).is_true()


func test_profile_block_click_opens_the_dialog_and_esc_closes_it() -> void:
	var mm := _menu()
	var prof := mm.top_bar.left_box.find_child("Profile", false, false) as Control
	assert_int(prof.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	prof.gui_input.emit(click)
	assert_bool(mm.dialog_open()).is_true()
	assert_object(mm.find_child("ProfileDialog", true, false)).is_not_null()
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
	var icon := PlayerProfile.portrait_icon(int(PlayerProfile.PORTRAITS[2]))
	PlayerProfile.save("Mira", icon)
	var seat: GiltSeat = auto_free(MainMenu._you_seat("Host"))
	assert_str(seat.title).is_equal("Mira")
	assert_object(seat.avatar.texture).is_equal(PlayerProfile.icon_texture(icon))
