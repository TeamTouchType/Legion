extends GdUnitTestSuite
## Settings > Sound: a volume is heard at once, and written once: when the drag ends, after a wheel step, or when the
## panel closes before the button was let go.

var _form: SettingsForm


func before_test() -> void:
	for p in [Music.settings_path(), Sfx.settings_path()]:
		DirAccess.remove_absolute(p)
	Music._loaded = false
	Music._volume = Music.DEFAULT_VOLUME
	Music.set_volume(0.8)
	Sfx.load_settings()
	Sfx.set_volume(0.8)
	_form = SettingsForm.new()
	add_child(_form)


func after_test() -> void:
	if is_instance_valid(_form):
		_form.free()
	for p in [Music.settings_path(), Sfx.settings_path()]:
		DirAccess.remove_absolute(p)
	Music._loaded = false
	Music._volume = Music.DEFAULT_VOLUME
	Sfx.load_settings()


func _saved(path: String, section: String) -> float:
	var cf := ConfigFile.new()
	cf.load(path)
	return float(cf.get_value(section, "volume", -1.0))


func _button(key: String, index: MouseButton, down: bool, x: float = 60.0) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	e.position = Vector2(x, 10)
	(_form.controls[key] as GiltSlider)._gui_input(e)


func _move(key: String, x: float) -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(x, 10)
	(_form.controls[key] as GiltSlider)._gui_input(e)


func test_a_drag_is_heard_at_once_and_saved_when_it_ends() -> void:
	for row in [["music", Music.settings_path(), Music.get_volume], ["sfx", Sfx.settings_path(), Sfx.get_volume]]:
		_button(row[0], MOUSE_BUTTON_LEFT, true, 100.0)
		for x in [90.0, 80.0, 70.0, 60.0]:
			_move(row[0], x)
		var heard: float = row[2].call()
		assert_float(heard).is_less(0.5)
		assert_float(_saved(row[1], "music" if row[0] == "music" else "audio")).override_failure_message(row[0] + " saved during the drag").is_equal_approx(0.8, 0.0001)
		_button(row[0], MOUSE_BUTTON_LEFT, false)
		assert_float(_saved(row[1], "music" if row[0] == "music" else "audio")).is_equal_approx(heard, 0.0001)


func test_closing_the_panel_in_the_middle_of_a_drag_saves() -> void:
	_button("music", MOUSE_BUTTON_LEFT, true, 40.0)
	var heard := Music.get_volume()
	_form.free()
	assert_float(heard).is_less(0.5)
	assert_float(_saved(Music.settings_path(), "music")).is_equal_approx(heard, 0.0001)


func test_a_wheel_step_and_the_defaults_button_save() -> void:
	_button("sfx", MOUSE_BUTTON_WHEEL_DOWN, true)
	assert_float(_saved(Sfx.settings_path(), "audio")).is_equal_approx(0.75, 0.0001)
	_form.reset_defaults()
	assert_float(_saved(Sfx.settings_path(), "audio")).is_equal_approx(Sfx.DEFAULT_VOLUME, 0.0001)
