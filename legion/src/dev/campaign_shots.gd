extends SceneTree
## Dev-only windowed evidence of the campaign mode (owner, 8 Dec 2026): the map (fresh, and a few rooms in with
## the room just done burning), the ? room, the rewards of a fight and of a rest, the end screens. Run NOT headless:
##   godot --path legion -s res://src/dev/campaign_shots.gd -- <absolute output dir> [map]
## Development save folder only (SeriesStore.DEV_DIR).

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://campaign_shots"
	only = String(args[1]) if args.size() > 1 and not String(args[1]).begins_with("--") else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SeriesStore.DEV_DIR
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(240.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	print("SHOT ", file)


func run() -> void:
	CardDB.ensure_loaded()
	var theme_host := Control.new()
	theme_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	theme_host.theme = UIStyle.make_theme()
	root.add_child(theme_host)
	# A fresh run.
	var fresh := CampaignRun.create("LEGN2026")
	fresh.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	fresh.state = "map"
	var m1 := CampaignMapScreen.new(fresh)
	theme_host.add_child(m1)
	await _wait(1.2)
	await _shot("c01_map_fresh.png")
	# Hovering a room that cannot be entered yet (outline and nudge, no pointing hand) and one that can.
	var far: Control = m1.rooms[CampaignMap.floor_ids(fresh.map, 1)[0]]
	far.mouse_entered.emit()
	var near: Control = m1.rooms[fresh.reachable()[0]]
	near.mouse_entered.emit()
	await _wait(0.4)
	await _shot("c01b_map_hover.png")
	near.mouse_exited.emit()
	far.mouse_exited.emit()
	# The map's menu (the cog, in its pill): the seed, Main menu, Abandon campaign.
	m1._open_menu(m1.find_child("MenuButton", true, false))
	await _wait(0.4)
	await _shot("c01c_map_menu.png")
	for c in m1.get_children():
		if c is GiltDropdown:
			c.close()
	await _wait(0.3)
	# Panned to the boss.
	m1.pan_by(-4000.0)
	await _wait(0.3)
	await _shot("c01d_map_boss_end.png")
	m1.queue_free()
	await _frames(3)
	# A few rooms in: the path taken, rooms left behind faded, the last room burning.
	var r := CampaignRun.create("LEGN2026")
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.state = "map"
	r.hp = 47
	r.gold = 128
	for i in 3:
		var nxt: int = r.reachable()[0 if i != 1 else r.reachable().size() - 1]
		r.enter(nxt)
		r.finish_unknown()
	var m2 := CampaignMapScreen.new(r)
	theme_host.add_child(m2)
	await _wait(0.75)
	await _shot("c02_map_room_burning.png")
	await _wait(2.4)
	var room: Control = m2.rooms[r.reachable()[0]]
	room.mouse_entered.emit()
	await _wait(0.4)
	await _shot("c03_map_after_burn_hover_preview.png")
	quit()
