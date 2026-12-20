extends GdUnitTestSuite
## F1 (owner feedback 20 Oct) and the 6 Dec 2026 designs: the main menu shows "Logged in as <Persona> ·
## v<version>" (or why Steam is off and "v<version>") instead of "Steam ready as <persona> (App ID
## ...)". The version is stored once, in application/config/version.


func _labels(n: Node, out: Array) -> Array:
	if n is Label:
		out.append((n as Label).text)
	for c in n.get_children():
		_labels(c, out)
	return out


func test_build_version_reads_project_setting_expected_0_3_6() -> void:
	assert_str(SteamBridge.build_version()).is_equal("0.8.28")
	assert_str(String(ProjectSettings.get_setting("application/config/version"))).is_equal("0.8.28")


func test_display_name_capitalises_first_letter_only() -> void:
	assert_str(SteamBridge.display_name("fergmux")).is_equal("Fergmux")
	assert_str(SteamBridge.display_name("mcKay")).is_equal("McKay")
	assert_str(SteamBridge.display_name("")).is_equal("")


func test_identity_block_without_steam_shows_the_reason_and_no_app_id() -> void:
	# Arrange: Steam off, whatever the machine's Steam client does (GodotSteam connects at startup when the client
	# accepts it, so a test run is not reliably without Steam).
	var was_ok := SteamBridge._ok
	var was_msg := SteamBridge._message
	SteamBridge._ok = false
	SteamBridge._message = SteamBridge.OFF_NOTICE
	assert_bool(SteamBridge.available()).is_false()
	# Act
	var box: VBoxContainer = auto_free(MenuIdentity.foot())
	SteamBridge._ok = was_ok
	SteamBridge._message = was_msg
	var texts := _labels(box, [])
	# Assert: owner, 10 Dec 2026 (b), #36: the version is no longer in the foot (it sits at the bottom right).
	assert_array(texts).not_contains(["v" + SteamBridge.build_version()])
	var all := " ".join(texts)
	assert_str(all).not_contains("App ID")
	assert_str(all).not_contains("Steam ready")
	assert_object(box.find_child("SteamState", true, false)).is_not_null()
	assert_object(box.find_child("LoggedIn", true, false)).is_null()


## Owner, 10 Dec 2026 (b), #36: "the version number bottom right of the main menu, not bottom left".
func test_version_sits_at_the_bottom_right_of_the_main_menu_and_its_pages() -> void:
	# Arrange
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	var mm := MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	await get_tree().process_frame
	# Act
	var v := mm.find_child("BuildVersion", true, false) as Label
	# Assert: right aligned, its right edge at the top bar's right inset, on the foot's line, below the series box
	assert_object(v).is_not_null()
	assert_str(v.text).is_equal("v0.8.28")   # tools/bump_version.py rewrites this literal on every release
	var r := v.get_global_rect()
	assert_float(r.end.x).is_equal_approx(1600.0 - MenuIdentity.VERSION_RIGHT, 1.0)
	assert_float(r.position.y).is_equal_approx(MainMenu.FOOT_POS.y, 1.0)
	assert_int(v.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_RIGHT)
	var foot := mm.find_child("IdentityBlock", true, false) as Control
	assert_object(foot.find_child("BuildVersion", true, false)).is_null()
	# A page shows it at the bottom right too.
	mm.open_page("play")
	await get_tree().process_frame
	var pv := mm.page_view.find_child("BuildVersion", true, false) as Label
	assert_object(pv).is_not_null()
	assert_float(pv.get_global_rect().end.x).is_equal_approx(1600.0 - MenuIdentity.VERSION_RIGHT, 1.0)
