extends GdUnitTestSuite
## Owner, 14 Dec 2026, #12: "We should remove the default icons, just have the card icons, put the steam icon first in
## that list and remove the card icons header". The player icon picker offers the Steam avatar (while Steam is up)
## first, then the card icons mastery unlocked, in one list with no header; the twelve default portraits are gone. A
## profile saved with a removed portrait shows the Steam avatar, else the first card icon, read at read time: the
## settings file is not rewritten until the player next saves. Tests use their own settings and collection files.

const PATH := "user://test_profile_icons_1214.cfg"
## A default portrait of the old picker (PlayerProfile's former PORTRAITS[1]).
const OLD_PORTRAIT := 16

var _steam_was := false
var _steam_msg := ""


func before_test() -> void:
	_steam_was = SteamBridge._ok
	_steam_msg = SteamBridge._message
	SteamBridge._ok = false
	SteamBridge._message = SteamBridge.OFF_NOTICE
	PlayerProfile.path_override = PATH
	CollectionFx.begin()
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


## Card ids with art, not free, in catalogue order (mastery unlocks their icons).
func _cards(n: int) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if id != OLD_PORTRAIT and id != PlayerProfile.AVATAR_CARD and CardArt.has_art(id) and not CardCollection.is_free(id):
			out.append(id)
			if out.size() == n:
				break
	return out


func _save_raw_icon(icon: String) -> void:
	var cf := ConfigFile.new()
	cf.set_value("customise", "table", "storm")
	cf.set_value(PlayerProfile.SECTION, PlayerProfile.KEY_ICON, icon)
	cf.save(PATH)
	PlayerProfile.reset_cache()


# ---------------------------------------------------------------- the list

func test_no_default_portraits_are_offered() -> void:
	# Arrange: no Steam, no card icons unlocked
	# Act
	var ids := PlayerProfile.icon_choices()
	# Assert: nothing to pick (the old picker offered twelve portraits)
	assert_array(ids).is_empty()
	assert_array(ids).not_contains([PlayerProfile.portrait_icon(OLD_PORTRAIT)])


func test_steam_comes_first_then_the_unlocked_card_icons() -> void:
	# Arrange
	var ids := _cards(2)
	for id in ids:
		CollectionFx.set_mastery(int(id), 3)
	SteamBridge._ok = true   # only available() is read by the list
	# Act
	var got := PlayerProfile.icon_choices()
	# Assert
	assert_array(got).is_equal([PlayerProfile.STEAM_ICON] + CardDB.sort_ids(ids).map(func(i): return PlayerProfile.portrait_icon(int(i))))


func test_an_old_portrait_card_shows_once_its_icon_is_unlocked() -> void:
	# Arrange: a former default portrait's card reaches mastery tier 2
	CollectionFx.set_mastery(OLD_PORTRAIT, 3)
	# Act / Assert: it is a card icon like any other
	assert_array(PlayerProfile.icon_choices()).contains([PlayerProfile.portrait_icon(OLD_PORTRAIT)])


# ---------------------------------------------------------------- the fallback at read time

func test_a_removed_portrait_falls_back_to_the_steam_avatar() -> void:
	# Arrange
	_save_raw_icon(PlayerProfile.portrait_icon(OLD_PORTRAIT))
	CollectionFx.set_mastery(int(_cards(1)[0]), 3)
	SteamBridge._ok = true
	# Act / Assert
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.STEAM_ICON)


func test_a_removed_portrait_falls_back_to_the_first_card_icon_without_steam() -> void:
	# Arrange
	_save_raw_icon(PlayerProfile.portrait_icon(OLD_PORTRAIT))
	var ids := CardDB.sort_ids(_cards(2))
	for id in ids:
		CollectionFx.set_mastery(int(id), 3)
	# Act / Assert
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.portrait_icon(int(ids[0])))


func test_the_fallback_never_rewrites_the_settings_file() -> void:
	# Arrange
	_save_raw_icon(PlayerProfile.portrait_icon(OLD_PORTRAIT))
	var before := FileAccess.get_file_as_string(PATH)
	# Act: read the icon every way the game does
	PlayerProfile.icon_id()
	PlayerProfile.avatar()
	PlayerProfile.icon_choices()
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	d.queue_free()
	# Assert
	assert_str(FileAccess.get_file_as_string(PATH)).is_equal(before)


func test_with_nothing_to_pick_the_avatar_is_still_a_picture() -> void:
	# No Steam, no card icons: the avatar shows the fallback card art rather than nothing.
	assert_object(PlayerProfile.avatar()).is_not_null()


func test_a_picked_card_icon_is_kept_when_an_earlier_one_unlocks() -> void:
	# Arrange: without Steam, the player picks the only (so first) card icon
	var ids := CardDB.sort_ids(_cards(2))
	var later := int(ids[1])
	CollectionFx.set_mastery(later, 3)
	PlayerProfile.save("", PlayerProfile.portrait_icon(later))
	# Act: an earlier card's icon unlocks
	CollectionFx.set_mastery(int(ids[0]), 3)
	PlayerProfile.reset_cache()
	# Assert: still the one picked
	assert_str(PlayerProfile.icon_id()).is_equal(PlayerProfile.portrait_icon(later))


# ---------------------------------------------------------------- the dialog

func test_the_dialog_shows_one_list_without_a_card_icons_header() -> void:
	# Arrange
	var ids := _cards(3)
	for id in ids:
		CollectionFx.set_mastery(int(id), 3)
	# Act
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	# Assert: one grid of every choice, in order, and no section header
	assert_array(d.choices.map(func(c): return c.icon_id)).is_equal(PlayerProfile.icon_choices())
	assert_int(d.find_children("*", "GridContainer", true, false).size()).is_equal(1)
	assert_int(d.find_children("*", "", true, false).filter(func(n): return n is GiltSection).size()).is_equal(0)
	for l in d.find_children("*", "Label", true, false):
		assert_str((l as Label).text.to_lower()).not_contains("card icons")


func test_the_dialog_with_nothing_to_pick_has_no_empty_grid() -> void:
	var d: ProfileDialog = auto_free(ProfileDialog.new())
	assert_array(d.choices).is_empty()
	assert_int(d.find_children("*", "GridContainer", true, false).size()).is_equal(0)
	assert_object(d.save_button).is_not_null()
