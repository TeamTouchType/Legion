extends GdUnitTestSuite
## H1 menus pass (design review WP-2, WP-5, WP-7, WP-8, menus side): the shared settings form, the
## MENU-tier menu items, the page header, the grid gutters, the preview facts, the engraved empty
## states, the ambient motes and the main menu's header tags. Nothing here writes a settings file:
## no toggle is pressed.

var _rm: bool


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm


# ---------------------------------------------------------------- settings form (settings.png)

func test_settings_form_has_every_control_in_two_columns() -> void:
	# Arrange / Act
	var f: SettingsForm = auto_free(SettingsForm.new())
	# Assert: one builder for both settings screens, every option present.
	for k in ["window_mode", "aa", "music", "music_mute", "sfx", "sfx_mute", "mute_unfocused", "reduce_motion",
			"fast_anim", "custom_cursor", "share"]:
		assert_bool(f.controls.has(k)).override_failure_message("missing " + k).is_true()
	# Display and Sound on the left, Interface and Gameplay on the right (settings.png).
	assert_object(f.left.find_child("Section_Display", false, false)).is_not_null()
	assert_object(f.left.find_child("Section_Sound", false, false)).is_not_null()
	assert_object(f.right.find_child("Section_Interface", false, false)).is_not_null()
	assert_object(f.right.find_child("Section_Gameplay", false, false)).is_not_null()
	var row: Control = f.find_child("Row_window_mode", true, false)
	assert_float(row.custom_minimum_size.y).is_equal(SettingsForm.ROW_H)
	assert_bool(f.controls["window_mode"] is GiltSelect).is_true()
	assert_vector((f.controls["window_mode"] as Control).custom_minimum_size).is_equal(SettingsForm.SELECT)
	assert_bool(f.controls["music"] is GiltSlider).is_true()
	# Owner ruling (5 Dec): no settings that do not exist.
	for k in ["resolution", "turn_timer", "card_text_size", "confirm_end_turn"]:
		assert_bool(f.controls.has(k)).is_false()


func test_settings_form_volume_shows_its_value() -> void:
	var f: SettingsForm = auto_free(SettingsForm.new())
	var val: Label = f.controls["music_value"]
	assert_str(val.text).is_equal(str(roundi(Music.get_volume() * 100.0)))


func test_settings_form_share_toggle_and_note() -> void:
	var f: SettingsForm = auto_free(SettingsForm.new())
	var cb: BaseButton = f.controls["share"]
	assert_bool(cb is GiltCheck).is_true()
	assert_bool(f.controls.has("privacy")).is_false()   # the hot-seat privacy screen is gone (10 Dec 2026)
	# The statistics sharing sits under Gameplay.
	assert_bool(f.right.is_ancestor_of(cb)).is_true()
	# M batch (10 Nov): the privacy note lives in the info icon's tooltip beside the toggle.
	assert_object(f.find_child("ShareNote", true, false)).is_null()
	var info: Control = f.controls["share_info"]
	assert_bool(info is SettingsForm.InfoDot).is_true()
	assert_str(info.tooltip_text).is_equal(Telemetry.PRIVACY_NOTE)
	assert_object(info.get_parent()).is_same((f.controls["share"] as Node).get_parent())


func test_settings_defaults_come_from_each_system_and_never_turn_sharing_on() -> void:
	# The Defaults button resets to the systems' own defaults (data-driven) ...
	assert_str(String(SettingsForm.DEFAULTS["window_mode"])).is_equal(UIStyle.DEFAULT_WINDOW_MODE)
	assert_int(int(SettingsForm.DEFAULTS["aa"])).is_equal(UIStyle.DEFAULT_AA)
	assert_float(float(SettingsForm.DEFAULTS["music"])).is_equal(Music.DEFAULT_VOLUME)
	assert_float(float(SettingsForm.DEFAULTS["sfx"])).is_equal(Sfx.DEFAULT_VOLUME)
	assert_bool(bool(SettingsForm.DEFAULTS["custom_cursor"])).is_true()
	# ... and never touches the statistics-sharing consent.
	assert_bool(SettingsForm.DEFAULTS.has("share")).is_false()


func test_aa_levels_read_as_msaa() -> void:
	assert_str(SettingsForm.aa_name(0)).is_equal("Off")
	assert_str(SettingsForm.aa_name(4)).is_equal("4× MSAA")


func test_share_info_tooltip_wraps_at_a_max_width() -> void:
	# P batch (owner, 18 Nov): the long privacy note wraps instead of running across the screen.
	var f: SettingsForm = auto_free(SettingsForm.new())
	var info: Control = f.controls["share_info"]
	var tip: Label = auto_free(info._make_custom_tooltip(info.tooltip_text))
	assert_int(tip.autowrap_mode).is_not_equal(TextServer.AUTOWRAP_OFF)
	assert_float(tip.custom_minimum_size.x).is_equal(SettingsForm.InfoDot.TIP_MAX_W)
	# A short tip keeps its own width.
	assert_float(SettingsForm.InfoDot.tip_width("Short")).is_less(SettingsForm.InfoDot.TIP_MAX_W)


func test_settings_form_has_mute_when_unfocused() -> void:
	# Arrange
	var was := Sfx.mute_when_unfocused()
	var f: SettingsForm = auto_free(SettingsForm.new())
	var cb: BaseButton = f.controls["mute_unfocused"]
	# Act / Assert: the toggle reflects the option, and with it on an unfocused window mutes Master.
	assert_bool(cb.button_pressed).is_equal(was)
	Sfx._mute_unfocused = true
	Sfx.set_window_focused(false)
	assert_bool(AudioServer.is_bus_mute(0)).is_true()
	Sfx.set_window_focused(true)
	assert_bool(AudioServer.is_bus_mute(0)).is_false()
	Sfx._mute_unfocused = false
	Sfx.set_window_focused(false)
	assert_bool(AudioServer.is_bus_mute(0)).is_false()
	Sfx.set_window_focused(true)
	Sfx._mute_unfocused = was


func test_settings_form_mute_is_a_speaker_toggle() -> void:
	var f: SettingsForm = auto_free(SettingsForm.new())
	var sp: Button = f.controls["music_mute"]
	assert_bool(sp is SettingsForm.SpeakerToggle).is_true()
	assert_bool(sp.toggle_mode).is_true()
	assert_bool(sp.button_pressed).is_equal(Music.is_muted())


# ---------------------------------------------------------------- menu items (main-menu.png)

func test_menu_item_has_a_data_sub_line() -> void:
	var mi: MenuItem = auto_free(MenuItem.new("Play", MainMenu.ITEM_PX, false, "Best of 3  ·  Custom decks"))
	var bare: MenuItem = auto_free(MenuItem.new("Quit", MainMenu.ITEM_PX))
	assert_str(mi.title).is_equal("PLAY")
	assert_str(mi.label_text).is_equal("Play")
	assert_int(mi.title_px).is_equal(MainMenu.ITEM_PX)   # MM4 (7 Dec 2026): 30 px, was 22
	assert_str(mi.sub).is_equal("Best of 3  ·  Custom decks")
	# Only items with real data carry a sub line, and it makes the item taller.
	assert_str(bare.sub).is_equal("")
	assert_float(mi.custom_minimum_size.y).is_greater(bare.custom_minimum_size.y)


func test_active_item_stays_marked() -> void:
	var mi: MenuItem = auto_free(MenuItem.new("Settings"))
	mi.active = true
	assert_bool(mi.active).is_true()


func test_muted_back_item_keeps_the_back_sound() -> void:
	var mi: MenuItem = auto_free(MenuItem.new("Back", MainMenu.ITEM_PX, true))
	assert_bool(mi.muted).is_true()
	assert_str(Sfx.button_sound(mi)).is_equal("back")
	assert_str(Sfx.button_sound(auto_free(MenuItem.new("Decks")))).is_equal("click_primary")


# ---------------------------------------------------------------- main menu panels

func test_no_menu_panel_has_a_kicker_over_its_title() -> void:
	# One head pattern: the title alone says what the panel is.
	for target in MenuLeaf.PANELS:
		var leaf: MenuLeaf = auto_free(MenuLeaf.make(target))
		assert_bool(leaf.eyebrow_label.visible).override_failure_message(target).is_false()
		assert_str(leaf.title_label.text).override_failure_message(target).is_not_empty()


func test_leaf_is_a_gilt_panel_at_its_design_rect_with_eyebrow_and_title() -> void:
	var leaf: MenuLeaf = auto_free(MenuLeaf.make("host_online"))
	assert_bool(leaf.eyebrow_label.visible).is_false()
	assert_str(leaf.title_label.text).is_equal("Lobby")   # batch 4 (M8): titled by function, not the page
	assert_vector(leaf.panel_pos).is_equal(Vector2(410, 192))
	# HG1 (owner, 7 Dec 2026): no rule under the title; the panel is shorter by the rule and its gap.
	assert_vector(leaf.panel_size).is_equal(Vector2(780, 647))
	assert_bool(leaf.rule.visible).is_false()
	var s: MenuLeaf = auto_free(MenuLeaf.make("settings"))
	assert_bool(s.eyebrow_label.visible).is_false()   # batch 4 (m7): no kicker
	assert_bool(s.rule.visible).is_true()   # the cog's sections keep their rule
	var sv: MenuLeaf = auto_free(MenuLeaf.make("saves"))
	assert_bool(sv.eyebrow_label.visible).is_false()
	# No scrim and no hold on the screen: the page chrome (crumb) stays live.
	assert_bool(leaf.scrim).is_false()
	assert_int(leaf.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


# ---------------------------------------------------------------- grid gutters (#74)

## Gilt redesign (card-list.png): the grid's cards sit 20 px apart both ways (the pips line adds its own
## height under each card).
func test_grid_gutters_are_equal_both_ways() -> void:
	assert_int(2 * CardBrowser.CELL_PAD + CardBrowser.GRID_MIN_GAP).is_equal(20)
	assert_int(2 * CardBrowser.CELL_PAD + CardBrowser.ROW_GAP).is_equal(20)


# ---------------------------------------------------------------- empty states (#54, #79, #96)

# ---------------------------------------------------------------- ambient motes (#6)

func test_ambient_motes_are_deterministic() -> void:
	var a: AmbientMotes = auto_free(AmbientMotes.new(12, [], 7))
	var b: AmbientMotes = auto_free(AmbientMotes.new(12, [], 7))
	a.size = Vector2(1600, 900)
	b.size = Vector2(1600, 900)
	assert_int(a.count()).is_equal(12)
	for i in 12:
		assert_vector(a.mote_state(i, 3.0)["pos"]).is_equal(b.mote_state(i, 3.0)["pos"])


func test_ambient_motes_rest_under_reduce_motion() -> void:
	var m: AmbientMotes = auto_free(AmbientMotes.new(8))
	m.size = Vector2(1600, 900)
	assert_vector(m.mote_state(0, 1.0)["pos"]).is_not_equal(m.mote_state(0, 4.0)["pos"])
	UIStyle.reduce_motion = true
	assert_vector(m.mote_state(0, 1.0)["pos"]).is_equal(m.mote_state(0, 4.0)["pos"])
