extends SceneTree
## Development-only probe (7 Dec 2026): what Godot's tooltip does to the next click. Windowed:
##   godot --path legion -s res://src/dev/fb1207_tooltip_probe.gd

var pressed := 0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(800, 600))
	_go.call_deferred()


func _go() -> void:
	if OS.get_cmdline_user_args().has("--old-offset"):
		ProjectSettings.set_setting("display/mouse_cursor/tooltip_position_offset", Vector2(10, 10))
	if OS.get_cmdline_user_args().has("--guard"):
		TooltipGuard.install()
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.theme = UIStyle.make_theme()
	root.add_child(host)
	var b := Button.new()
	b.text = "Press me"
	b.tooltip_text = "A tooltip"
	b.position = Vector2(300, 400)
	b.size = Vector2(200, 60)
	b.pressed.connect(func(): pressed += 1)
	host.add_child(b)
	for i in 5:
		await process_frame
	var pos := b.get_global_rect().get_center()
	_motion(pos)
	for i in 90:
		await process_frame
	prints("MOUSE", pos, "offset", ProjectSettings.get_setting("display/mouse_cursor/tooltip_position_offset"))
	for w in root.get_embedded_subwindows():
		if w is Window:
			prints("WINDOW", w.get_class(), w.name, "visible", w.visible, "popup", w.get_flag(Window.FLAG_POPUP),
				"passthrough", w.get_flag(Window.FLAG_MOUSE_PASSTHROUGH), "no_focus", w.get_flag(Window.FLAG_NO_FOCUS),
				"rect", Rect2(w.position, w.size), "exclusive", w.exclusive, "transient", w.transient)
	_click(pos)
	for i in 3:
		await process_frame
	prints("PRESSED after tooltip:", pressed)
	_click(pos)
	for i in 3:
		await process_frame
	prints("PRESSED second click:", pressed)
	quit()


func _motion(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = Vector2(2, 0)
	root.push_input(ev, true)


func _click(pos: Vector2) -> void:
	for p in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = p
		root.push_input(ev, true)
