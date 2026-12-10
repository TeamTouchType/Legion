extends SceneTree
## Dev-only (P6, 11 Dec 2026): the ribbon section headers in the match's Card details pane and the Card Details
## (inspect) modal, the same design as the card's rules back. Run NOT headless, through the focus-safe wrapper:
##   godot_bg.sh --path legion -s res://src/dev/rules_ribbons_panes_shots.gd -- <out dir>
## Writes details.png (four panes side by side: a live unit with statuses, a Fusion with materials, a Spell, a Domain
## Tesseract) and inspect_<n>.png (the Card Details modal of each).

const NAMES := ["Neva the Divine Mother", "Dante", "Into the Void", "Domain Tesseract - Race", "Solomon, the Captain"]
const WIN := Vector2i(1600, 1000)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.content_scale_size = WIN
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WIN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	root.size = WIN
	create_timer(90.0).timeout.connect(func(): quit())
	_run.call_deferred(a[0] if a.size() > 0 else "user://rules_ribbons_panes")


func _id(nm: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == nm:
			return int(c["id"])
	return -1


## The card views: the first a live unit on a board with statuses (Burn, Shield), the rest definitions.
func _views() -> Array:
	var out := []
	var m := TB.make()
	var uid := TB.unit(m, 0, _id(NAMES[0]), 0)
	m.cards[uid]["st"]["burn"] = 2
	m.cards[uid]["st"]["eternal"] = 1
	out.append(MatchView.card_view(m, uid, 0))
	for i in range(1, NAMES.size()):
		out.append(MatchView.def_view(_id(NAMES[i])))
	return out


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _save(path: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _run(out: String) -> void:
	CardDB.ensure_loaded()
	DirAccess.make_dir_recursive_absolute(out)
	var page := ColorRect.new()
	page.color = Color("1b1816")
	page.size = Vector2(WIN)
	root.add_child(page)
	var views := _views()
	# The details pane: the sidebar's width, scrolling, on the Gilt panel fill.
	var w := float(GameScreen.SIDEBAR_W) - 24.0
	for i in 4:
		var bg := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Gilt.PANEL_FILL
		sb.border_color = Gilt.LINE
		sb.set_border_width_all(1)
		bg.add_theme_stylebox_override("panel", sb)
		bg.position = Vector2(16 + i * (w + 40.0), 16)
		bg.size = Vector2(w + 24.0, WIN.y - 32)
		page.add_child(bg)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.position = Vector2(12, 12)
		sc.size = Vector2(w, WIN.y - 56)
		bg.add_child(sc)
		var p := CardDetailsPanel.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.art_crop = true
		p.gilt = true
		sc.add_child(p)
		p.show_card(views[i])
	await _frames(10)
	await _save(out.path_join("details.png"))
	print("details saved")
	page.queue_free()
	await _frames(2)
	var host := Control.new()
	host.size = Vector2(WIN)
	root.add_child(host)
	var back := ColorRect.new()
	back.color = Color("1b1816")
	back.size = Vector2(WIN)
	host.add_child(back)
	for i in views.size():
		var ins := CardInspector.open(host, views[i])
		print("inspect ", i, " ", ins)
		await _frames(10)
		await create_timer(0.6, true, false, true).timeout
		await _save(out.path_join("inspect_%d.png" % i))
		if ins != null:
			ins.queue_free()
		await _frames(3)
	quit()
