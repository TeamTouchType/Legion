extends SceneTree
## Dev-only windowed evidence of the owner's upgrade CSV (11 Dec 2026, ledger #31): the rest site's Upgrade picker and
## its roll showing the new upgrades (Tag Team, Cursed Idol, Replay; Supplies, Magic Shield, Gold Stash; Elemental,
## Dead Mans Switch, Dimension Traveller), then the upgraded copy. Run NOT headless:
##   godot --path legion -s res://src/dev/f1211b_upgrades_shots.gd -- <absolute output dir>
## Prints CHECK lines and a summary; test save folder only.

const SEED := "RESTSITE"
const SUFFIX := "_2026_12_11b.png"

var out_dir := ""
var checks := []
var host: LocalHost
var gs: GameScreen


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://f1211b_upgrades"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = "user://test_saves_f1211b_shots"
	PlayerProgress.persist = false
	create_timer(240.0).timeout.connect(func(): quit())
	run.call_deferred()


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


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


## A rest room of run SEED with `hp` and `gold`, on a fresh GameScreen.
func _rest(hp: int, gold: int) -> void:
	if gs != null:
		gs.queue_free()
		host.queue_free()
		await _frames(2)
	var run := CampaignRun.create(SEED)
	run.state = "map"
	run.deck = [76, 83, 86, 166, 1, 2, 3, 38, 38]
	run.upgrades = [[], [], [], [], [], [], [], [], []]
	run.hp = hp
	run.gold = gold
	var room := -1
	for r in run.map["rooms"]:
		if String(r["kind"]) == "rest":
			room = int(r["id"])
			break
	run.current = room
	host = LocalHost.new()
	root.add_child(host)
	host.start(run.series_config("rest", room))
	gs = GameScreen.new()
	gs.size = Vector2(1600, 1000)
	root.add_child(gs)
	await gs.attach(host.seats[0])
	await _frames(3)


func _site() -> RestSiteView:
	return gs.overlays.overlay_box.find_child("RestSite", true, false) as RestSiteView


## Sets the pending roll's three upgrades (the roll is random; the evidence shows each new upgrade once).
func _offer(keys: Array) -> void:
	host.series.rewards[0]["upgrade_offer"] = keys.duplicate()
	host.broadcast()
	await _wait(1.0)


func run() -> void:
	await _rest(60, 900)
	await _wait(1.4)
	var site := _site()
	_check("rest site shown", site != null)
	(site.options["upgrade"] as RestSiteView.RestOption)._press()
	await _wait(1.4)
	await _shot("upgrades_new_picker" + SUFFIX)
	var panels := gs.overlays.rewards
	var groups := GameRewardPanels.deck_groups(gs.view.get("deck", []), true)
	for g in groups:
		if int(g["id"]) == 76:
			panels._sel = String(g["key"])
			break
	panels._mark_grid()
	panels._sync_confirm()
	panels.confirm_button().pressed.emit()
	await _wait(1.0)
	_check("upgrade roll pending", GameRewardPanels.pending_kind(gs.view["rewards"]) == "upgrade")
	await _offer(["tag_team", "cursed_idol", "replay"])
	await _shot("upgrades_new_roll_1" + SUFFIX)
	await _offer(["supplies", "magic_shield", "gold_stash"])
	await _shot("upgrades_new_roll_2" + SUFFIX)
	await _offer(["elemental", "dead_mans_switch", "dimension_traveller"])
	await _shot("upgrades_new_roll_3" + SUFFIX)
	var offer: Array = gs.view["rewards"].get("upgrade_offer", [])
	_check("roll shows the new names", offer.size() == 3 and String(offer[1]["name"]) == "Dead Mans Switch", offer)
	panels.pick_upgrade(1, GameRewardPanels.upgrade_sig(gs.view["rewards"]))
	await _wait(1.2)
	_check("copy upgraded", "dead_mans_switch" in host.series.deck_upgrades[0][0], host.series.deck_upgrades[0][0])
	await _shot("upgrades_new_after" + SUFFIX)
	# The upgraded copy carries its new seal (the Duplicate picker lists every copy with its stamps).
	site = _site()
	(site.options["duplicate"] as RestSiteView.RestOption)._press()
	await _wait(1.4)
	await _shot("upgrades_new_stamp_on_card" + SUFFIX)
	var fails := checks.filter(func(c): return not c[1]).size()
	print("SUMMARY %d checks, %d failed" % [checks.size(), fails])
	quit()
