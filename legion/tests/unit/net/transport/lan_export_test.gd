extends GdUnitTestSuite
## macOS asks the player before a program may use the local network, with the text of this Info.plist key; without the
## key it refuses. Godot copies the preset's extra plist content into the exported app.


func test_the_macos_export_explains_its_use_of_the_local_network() -> void:
	var cf := ConfigFile.new()
	assert_int(cf.load("res://export_presets.cfg")).is_equal(OK)
	for section in cf.get_sections():
		if String(cf.get_value(section, "platform", "")) == "macOS":
			var extra := String(cf.get_value(section + ".options", "application/additional_plist_content", ""))
			assert_str(extra).contains("<key>NSLocalNetworkUsageDescription</key><string>")
			return
	fail("no macOS export preset")
