extends "res://src/dev/dev_driver.gd"
## Dev-only windowed evidence of the owner's in-match notes of 10 Dec 2026 (persistent-effect icons, the Shield on the
## attack arrow, bold ATK / DEF, the details pane's category icon, pile rows, centred spotlights). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1210_match_shots.gd -- <absolute output dir> [--only=<step>] --fb1210-shots
## Steps: effects, details, atk, pile, spot, shield (src/dev/fb1210_match_driver.gd).

var only := ""


func _configure(args: PackedStringArray) -> void:
	out_dir = first_plain_arg(args, "user://fb1210_match")
	only = flag_value(args, "only")
	win = parse_size(flag_value(args, "size"), DEFAULT_SIZE)
	watchdog_sec = 200.0   # never hang a shell
	DirAccess.make_dir_recursive_absolute(out_dir)


func _prepare() -> void:
	_go.call_deferred()


func _go() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var d: Node = load("res://src/dev/fb1210_match_driver.gd").new()
	d.only = only
	if win != Vector2i(1600, 1000):
		d.tag = "_%dx%d" % [win.x, win.y]
	main.add_child(d)
	d.run(main, out_dir)
