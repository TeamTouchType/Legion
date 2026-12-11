extends SceneTree
## Dev-only windowed evidence of the owner's 11 Dec 2026 group O item (design/owner-feedback-2026-12-11.md): a card's
## first copy unlocking (OwnershipUi.UnlockFx) in the card list and the deck builder: the shackle springing open with
## the glint, the gold glints over the card, the seal floating away, the card after; and Reduce motion's plain fade.
## The unlock is held at chosen moments (its clock set by hand) so each shot shows one beat. Run NOT headless:
##   godot --path legion -s res://src/dev/card_unlock_1211b_shots.gd -- <absolute output dir>
## Uses its own collection, deck and profile files (never the player's). Prints CHECK lines and a summary.

const PROFILE := "user://dev_card_unlock_1211b_profile.cfg"
const COLLECTION := "user://dev_card_unlock_1211b_collection.json"

var out_dir := ""
var checks := []
var host: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://card_unlock_1211b"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	PlayerProfile.path_override = PROFILE
	_wipe()
	create_timer(120.0).timeout.connect(func(): quit())
	run.call_deferred()


func _wipe() -> void:
	for p in [PROFILE, COLLECTION, DeckStore.PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CardCollection.PATH = COLLECTION
	CardCollection.reset_cache()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


## Saves `r` of `img` scaled by `k` beside the full shot.
func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _screen(c: Control) -> Control:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	host.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _wait(0.9)
	return c


func _cards(n: int) -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardDB.is_disabled(id) or DeckStore.is_extra(id) or String(d["category"]) == CardBrowser.BASIC_CATEGORY:
			continue
		out.append(id)
		if out.size() == n:
			break
	return out


## The area around card widget `w` (for the zooms).
func _around(w: Control) -> Rect2:
	return w.get_global_rect().grow(46)


## Clicks locked card `w`, waits for its unlock to start and holds it (its clock set by hand from here).
func _start_unlock(w: CardWidget) -> OwnershipUi.UnlockFx:
	w.pressed.emit(w)
	for i in 120:
		await process_frame
		if w.get_node_or_null("UnlockFx") != null:
			break
	var fx := w.get_node_or_null("UnlockFx") as OwnershipUi.UnlockFx
	if fx != null:
		fx.process_mode = Node.PROCESS_MODE_DISABLED   # pauses its tween: the shots set the clock
	return fx


func run() -> void:
	CardDB.ensure_loaded()
	GemBank.set_total(2480)
	var main := _cards(18)
	for i in main.size():
		if i % 3 != 1:
			CardCollection.grant(int(main[i]))
	# 1. The card list.
	var list: CardListScreen = await _screen(CardListScreen.new())
	var id := int(main[1])
	var w := list.browser.cell_widget(id)
	_check("card starts locked", OwnershipUi.shows_locked(w))
	var img := await _shot("card_unlock_anim_before_2026_12_11b.png")
	_zoom(img, _around(w), 2.0, "card_unlock_anim_before_zoom_2026_12_11b.png")
	var fx := await _start_unlock(w)
	_check("unlock started", fx != null)
	var badge := w.get_node_or_null("LockBadgeGone") as OwnershipUi.LockBadge
	for beat in [[0.13, "lock_opening"], [0.2, "lock_open"], [0.32, "sparkles"], [0.58, "float"]]:
		fx.set_t(float(beat[0]))
		img = await _shot("card_unlock_anim_%s_2026_12_11b.png" % beat[1])
		_zoom(img, _around(w), 2.0, "card_unlock_anim_%s_zoom_2026_12_11b.png" % beat[1])
		_zoom(img, badge.get_global_rect().grow(badge.size.x * 0.9), 5.0, "card_unlock_anim_%s_seal_2026_12_11b.png" % beat[1])
	_check("shackle opened", badge != null and badge.open_k > 0.9)
	fx.process_mode = Node.PROCESS_MODE_INHERIT
	await _wait(1.0)
	_check("lock gone, dim lifted", w.get_node_or_null("LockBadgeGone") == null and w.get_node_or_null("UnlockFx") == null
		and w.modulate == Color.WHITE)
	img = await _shot("card_unlock_anim_after_2026_12_11b.png")
	_zoom(img, _around(w), 2.0, "card_unlock_anim_after_zoom_2026_12_11b.png")
	# 1b. A hovered card (turned to its rules, no dim or seal): the lock and dim fade back in as it turns to its front,
	# then the unlock; afterwards it turns back to its rules, still hovered (owner, 11 Dec 2026, after 0.8.23).
	var idh := int(main[10])
	var wh := list.browser.cell_widget(idh)
	wh.mouse_entered.emit()
	await _wait(0.6)
	_check("hovered card turned to its rules", wh.flip_t >= 0.99)
	img = await _shot("card_unlock_anim_hovered_before_2026_12_11b.png")
	_zoom(img, _around(wh), 2.0, "card_unlock_anim_hovered_before_zoom_2026_12_11b.png")
	fx = await _start_unlock(wh)
	_check("hovered: lead-in", fx != null and fx.lead > 0.0, fx.lead if fx != null else -1)
	for beat in [[0.7, "fade_in"], [1.0, "lock_back"]]:
		fx.set_t(fx.lead * float(beat[0]))
		img = await _shot("card_unlock_anim_hovered_%s_2026_12_11b.png" % beat[1])
		_zoom(img, _around(wh), 2.0, "card_unlock_anim_hovered_%s_zoom_2026_12_11b.png" % beat[1])
	fx.set_t(fx.lead + 0.13)
	img = await _shot("card_unlock_anim_hovered_lock_opening_2026_12_11b.png")
	_zoom(img, _around(wh), 2.0, "card_unlock_anim_hovered_lock_opening_zoom_2026_12_11b.png")
	fx.set_t(fx.lead + 0.32)
	img = await _shot("card_unlock_anim_hovered_sparkles_2026_12_11b.png")
	_zoom(img, _around(wh), 2.0, "card_unlock_anim_hovered_sparkles_zoom_2026_12_11b.png")
	fx.process_mode = Node.PROCESS_MODE_INHERIT
	await _wait(1.3)
	_check("hovered: unlocked, back on its rules", wh.get_node_or_null("LockBadgeGone") == null
		and wh.modulate == Color.WHITE and wh.flip_t >= 0.99 and wh.pointer_inside())
	img = await _shot("card_unlock_anim_hovered_after_2026_12_11b.png")
	_zoom(img, _around(wh), 2.0, "card_unlock_anim_hovered_after_zoom_2026_12_11b.png")
	wh.mouse_exited.emit()
	await _wait(0.5)
	# 2. The deck builder.
	var db: DeckBuilder = await _screen(DeckBuilder.new())
	var id2 := int(main[4])
	var w2 := db.cell_widget(id2)
	_check("builder card starts locked", OwnershipUi.shows_locked(w2))
	fx = await _start_unlock(w2)
	fx.set_t(0.26)
	img = await _shot("card_unlock_anim_deck_builder_2026_12_11b.png")
	_zoom(img, _around(w2), 2.0, "card_unlock_anim_deck_builder_zoom_2026_12_11b.png")
	fx.process_mode = Node.PROCESS_MODE_INHERIT
	await _wait(1.0)
	# 3. Reduce motion: the open lock and the dim just fade.
	UIStyle.reduce_motion = true
	var id3 := int(main[7])
	var w3 := db.cell_widget(id3)
	fx = await _start_unlock(w3)
	_check("reduce motion: still", fx != null and fx.still)
	fx.set_t(OwnershipUi.UNLOCK_FADE * 0.4)
	img = await _shot("card_unlock_anim_reduce_motion_2026_12_11b.png")
	_zoom(img, _around(w3), 2.0, "card_unlock_anim_reduce_motion_zoom_2026_12_11b.png")
	fx.process_mode = Node.PROCESS_MODE_INHERIT
	UIStyle.reduce_motion = false
	await _wait(0.5)
	var bad := checks.filter(func(c): return not c[1]).size()
	print("SUMMARY %d checks, %d failed" % [checks.size(), bad])
	_wipe()
	quit()
