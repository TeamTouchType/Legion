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


func test_settings_form_extra_toggles_and_share_note() -> void:
	var f: SettingsForm = auto_free(SettingsForm.new(Callable(), [{"key": "privacy", "text": "Privacy screen", "on": true, "toggled": func(_on): pass}]))
	var cb: BaseButton = f.controls["privacy"]
	assert_bool(cb is GiltCheck).is_true()
	assert_bool(cb.button_pressed).is_true()
	assert_str(String(cb.get_meta(Sfx.BUTTON_META))).is_equal("toggle_on")
	# The extra toggles sit under Gameplay, with the statistics sharing.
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

func test_menu_item_is_a_gilt_nav_item_with_a_data_sub_line() -> void:
	var mi: MenuItem = auto_free(MenuItem.new("Play", MainMenu.ITEM_PX, false, "Best of 3  ·  Custom decks"))
	var bare: MenuItem = auto_free(MenuItem.new("Quit", MainMenu.ITEM_PX))
	assert_bool(mi is GiltNavItem).is_true()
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

func test_leaf_tags_name_section_and_context() -> void:
	# The cog's sections name their context only (Options left the menu, owner M2).
	assert_array(MainMenu.leaf_tags("settings")).is_equal(["", "This device"])
	assert_array(MainMenu.leaf_tags("credits")).is_equal(["", "Assets & licences"])
	assert_array(MainMenu.leaf_tags("customisation")).is_equal(["", "Table & cards"])
	assert_array(MainMenu.leaf_tags("saves")).is_equal(["Continue", "Saved series"])
	# The page panels have no eyebrow (host-game.png): the page title above says where the player is.
	assert_array(MainMenu.leaf_tags("host_online")).is_equal(["", ""])
	assert_array(MainMenu.leaf_tags("bot")).is_equal(["", ""])
	assert_str(String(MainMenu.leaf_tags("unknown")[0])).is_equal("Main menu")


func test_leaf_is_a_gilt_panel_at_its_design_rect_with_eyebrow_and_title() -> void:
	var leaf: MenuLeaf = auto_free(MainMenu._leaf("host_online"))
	assert_bool(leaf.eyebrow_label.visible).is_false()
	assert_str(leaf.title_label.text).is_equal("Host Game")
	assert_vector(leaf.panel_pos).is_equal(Vector2(410, 192))
	# HG1 (owner, 7 Dec 2026): no rule under the title; the panel is shorter by the rule and its gap.
	assert_vector(leaf.panel_size).is_equal(Vector2(780, 647))
	assert_bool(leaf.rule.visible).is_false()
	var s: MenuLeaf = auto_free(MainMenu._leaf("settings"))
	assert_str(s.eyebrow_label.text).is_equal("THIS DEVICE")
	assert_bool(s.rule.visible).is_true()   # the cog's sections keep their rule
	var sv: MenuLeaf = auto_free(MainMenu._leaf("saves"))
	assert_str(sv.eyebrow_label.text).is_equal("CONTINUE  ·  SAVED SERIES")
	# No scrim and no hold on the screen: the page chrome (crumb) stays live.
	assert_bool(leaf.scrim).is_false()
	assert_int(leaf.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


# ---------------------------------------------------------------- page header (#73)

func test_page_header_has_screen_title_and_standard_back() -> void:
	var h: PageHeader = auto_free(PageHeader.new("Card Catalogue"))
	assert_str(h.title.text).is_equal("CARD CATALOGUE")
	assert_int(h.title.tier).is_equal(TitleText.Tier.SCREEN)
	assert_int(h.title.font_size).is_equal(PageHeader.TITLE_SIZE)
	assert_float(h.back.custom_minimum_size.y).is_equal(float(UIStyle.BUTTON_H["standard"]))
	assert_str(Sfx.button_sound(h.back)).is_equal("back")
	var fired := [false]
	h.back_pressed.connect(func(): fired[0] = true)
	h.back.pressed.emit()
	assert_bool(fired[0]).is_true()


# ---------------------------------------------------------------- grid gutters (#74)

## Gilt redesign (card-list.png): the grid's cards sit 20 px apart both ways (the pips line adds its own
## height under each card).
func test_grid_gutters_are_equal_both_ways() -> void:
	assert_int(2 * CardBrowser.CELL_PAD + CardBrowser.GRID_MIN_GAP).is_equal(20)
	assert_int(2 * CardBrowser.CELL_PAD + CardBrowser.ROW_GAP).is_equal(20)


func test_grid_columns_and_centring_inset() -> void:
	var w := 1000.0
	var cols := CardBrowser.grid_columns(w)
	assert_int(cols).is_equal(int(floor(w / CardBrowser.CELL_W)))
	var inset := CardBrowser.grid_inset(w)
	assert_float(inset * 2.0 + cols * CardBrowser.CELL_W).is_between(w - 1.0, w)
	assert_int(CardBrowser.grid_columns(10.0)).is_equal(1)


# ---------------------------------------------------------------- preview facts (#77, #80)

func test_usage_text_counts_copies_and_decks() -> void:
	var decks := [{"name": "A", "cards": [5, 5, 7]}, {"name": "B", "cards": [5]}, {"name": "C", "cards": [9]}]
	assert_str(PreviewFacts.usage_text(5, decks)).is_equal("×3 across 2 saved decks.")
	assert_str(PreviewFacts.usage_text(9, decks)).is_equal("×1 across 1 saved deck.")
	assert_str(PreviewFacts.usage_text(4, decks)).is_equal("Not in any of your saved decks yet.")
	assert_str(PreviewFacts.usage_text(4, [])).is_equal("You have no saved decks yet.")


func test_kind_text_names_category_and_cost() -> void:
	assert_str(PreviewFacts.kind_text({"category": "basic_unit", "cost_kind": "ap", "cost": 1})).is_equal("Basic Unit  ·  1 AP")
	assert_str(PreviewFacts.kind_text({"category": "fusion", "cost_kind": "fusion", "cost": null})).is_equal("Fusion Unit  ·  Fusion summon")
	assert_str(PreviewFacts.kind_text({})).is_equal("")


## H27 (21 Oct): one empty socket at 0 copies, then one filled gem per copy and no empty one.
func test_copy_gems_one_empty_then_one_gem_per_copy() -> void:
	var g: PreviewFacts.CopyGems = auto_free(PreviewFacts.CopyGems.new())
	g.set_count(0)
	assert_int(PreviewFacts.CopyGems.sockets_for(g.count)).is_equal(1)
	assert_int(PreviewFacts.CopyGems.filled_for_count(g.count)).is_equal(0)
	for n in [1, 2, 3, 7]:
		g.set_count(n)
		assert_int(PreviewFacts.CopyGems.sockets_for(g.count)).is_equal(n)
		assert_int(PreviewFacts.CopyGems.filled_for_count(g.count)).is_equal(n)


## H27: never a "+N" label; up to the deck cap (99 copies) the gems wrap and shrink inside the
## row's fixed height and width (no overflow, so the details pane never scrolls).
func test_copy_gems_fit_the_row_up_to_the_deck_cap() -> void:
	var g: PreviewFacts.CopyGems = auto_free(PreviewFacts.CopyGems.new())
	g.size = Vector2(240, PreviewFacts.CopyGems.ROW_H)
	g.set_count(DeckStore.MAX_CARDS)
	assert_int(g.get_child_count()).is_equal(0)
	var l := PreviewFacts.CopyGems.layout(DeckStore.MAX_CARDS, 240.0)
	assert_int(int(l["rows"])).is_less_equal(PreviewFacts.CopyGems.ROWS)
	assert_float(PreviewFacts.CopyGems.block_h(int(l["rows"]), float(l["k"]))).is_less_equal(PreviewFacts.CopyGems.ROW_H)
	var last := g.gem_centre(DeckStore.MAX_CARDS - 1, DeckStore.MAX_CARDS)
	assert_float(last.x).is_less_equal(240.0)
	assert_float(last.y).is_less_equal(PreviewFacts.CopyGems.ROW_H)
	# A handful of copies keeps the full AP gem size on one row.
	var few := PreviewFacts.CopyGems.layout(4, 240.0)
	assert_float(float(few["k"])).is_equal(1.0)
	assert_int(int(few["rows"])).is_equal(1)


func test_rules_placeholder_only_without_rules() -> void:
	CardDB.ensure_loaded()
	var id := int(CardDB.all()[0]["id"])
	var f: PreviewFacts = auto_free(PreviewFacts.new(true))
	f.show_card(id, false, 1)
	assert_bool(f._rules.visible).is_true()
	assert_int(f.copies_shown()).is_equal(1)
	f.show_card(id, true, 0)
	assert_bool(f._rules.visible).is_false()


# ---------------------------------------------------------------- empty states (#54, #79, #96)

func test_empty_state_has_icon_title_body_and_action() -> void:
	var called := [false]
	var e: VBoxContainer = auto_free(EngravedIcon.empty_state("magnifier", "No cards match", "Try again.", "Clear filters", func(): called[0] = true))
	assert_int(e.find_children("*", "EngravedIcon", true, false).size()).is_equal(1)
	assert_str((e.find_child("Title", true, false) as Label).text).is_equal("No cards match")
	var b: Button = e.find_child("Action", true, false)
	assert_float(b.custom_minimum_size.y).is_equal(float(UIStyle.BUTTON_H["standard"]))
	b.pressed.emit()
	assert_bool(called[0]).is_true()
	assert_bool((e as Node) is PanelContainer).is_false()   # no box: laid on the surface


func test_engraved_icon_breathes_and_rests_under_reduce_motion() -> void:
	var icon: EngravedIcon = auto_free(EngravedIcon.new("trophy", 64.0))
	icon.clock = func() -> float: return 0.6   # a quarter of the 2.4 s loop: the peak
	assert_float(icon.glow_level()).is_greater(1.0)
	UIStyle.reduce_motion = true
	assert_float(icon.glow_level()).is_equal(1.0)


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


# ---------------------------------------------------------------- privacy screen (#68)

## Regression: the hand-over screen sat under the coin flip and game-end layers, so a coin flip
## played over the "Pass to" plate and its veil showed the board layout through it.
func test_privacy_backdrop_covers_the_board_fx_layers() -> void:
	var b: PrivacyBackdrop = auto_free(PrivacyBackdrop.new())
	for layer in [UiLayers.COIN_FLIP, UiLayers.GAME_END, UiLayers.PILE_POPUP, UiLayers.FX]:
		assert_int(b.z_index).is_greater(layer)
	assert_int(b.z_index).is_less(UiLayers.GAME_MENU)
	assert_int(b.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)


func test_privacy_sigil_rests_under_reduce_motion() -> void:
	var b: PrivacyBackdrop = auto_free(PrivacyBackdrop.new())
	b.clock = func() -> float: return 30.0
	assert_float(b.sigil_angle()).is_greater(0.0)
	UIStyle.reduce_motion = true
	assert_float(b.sigil_angle()).is_equal(0.0)
