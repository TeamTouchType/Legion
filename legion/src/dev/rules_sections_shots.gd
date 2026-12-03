extends SceneTree
## Dev-only windowed evidence for the 2026-12-03 rules sections (one titled block per sheet column).
## Run NOT headless:
##   godot --path legion -s res://src/dev/rules_sections_shots.gd -- <absolute output dir> [WxH]
## 2026-12-03 batch 2: also FB-7 card faces (captions only for Once Per Turn and On Summon) and FB-10
## (one Once Per Turn block per effect: Abysslord, Geolock).
## Opens the Card list from the main menu and previews each case card; one screenshot per card.

const CASES := [[141, "bahatia"], [46, "trap_condition_activation"], [161, "neva_timings"],
	[101, "spell_on_leave"], [160, "spirit_transform"], [233, "new_murder_crab"], [235, "new_premonition"],
	[36, "dante"], [59, "abysslord_two_once_per_turn"], [57, "geolock_two_once_per_turn"],
	[176, "face_unit_summon_once"], [136, "face_spell_on_leave"], [85, "face_trap_condition"]]

var out_dir := ""
var tag := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://rules_sections"
	var sz := Vector2i(1600, 1000)
	if args.size() > 1:
		var p := String(args[1]).split("x")
		sz = Vector2i(int(p[0]), int(p[1]))
	tag = "%dx%d" % [sz.x, sz.y]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = sz
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(6)
	main._show_card_list()
	await _frames(8)
	var cl := main.menu as CardListScreen
	var i := 1
	for c in CASES:
		cl.go_to_card(int(c[0]))
		# Park the pointer on the page header: no card hover popup over the details pane.
		var mv := InputEventMouseMotion.new()
		mv.position = Vector2(root.size.x * 0.5, 30)
		mv.global_position = mv.position
		root.push_input(mv, true)
		root.warp_mouse(mv.position)
		await _frames(6)
		await create_timer(0.45).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("%02d_%s_%s.png" % [i, c[1], tag]))
		print("SHOT %d %s shown=%d" % [int(c[0]), c[1], cl.shown_id()])
		i += 1
	quit()
