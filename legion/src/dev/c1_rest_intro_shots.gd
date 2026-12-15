extends SceneTree
## Dev-only windowed evidence of the campaign rest site and the boss / elite intro (owner feedback, 10 Dec 2026 b, #7
## and #10): the rest site fresh (Upgrade locked), hovered, after buying (Heal, Duplicate), the Duplicate picker, the
## Upgrade picker and roll; the intro mid-animation, typing, with its full line, and the boss's. Run NOT headless:
##   godot --path legion -s res://src/dev/c1_rest_intro_shots.gd -- <absolute output dir>
## Prints CHECK lines and a summary; test save folder only.

const SEED := "RESTSITE"
const SUFFIX := "_2026_12_10b.png"

var out_dir := ""
var checks := []
var host: LocalHost
var gs: GameScreen


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://c1_rest_intro"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = "user://test_saves_c1_shots"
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
	run.deck = [1, 2, 3, 4, 5, 38, 38, 38, 38]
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


func run() -> void:
	# 1. Fresh: 42 HP of 60, 120 gold (Heal 30 and Duplicate 60 ready, Upgrade 150 locked), as the design.
	await _rest(42, 120)
	await _wait(0.35)
	await _shot("rest_site_entrance" + SUFFIX)
	await _wait(1.2)
	var site := _site()
	_check("rest site shown", site != null)
	_check("upgrade locked at 120 gold", site != null and (site.options["upgrade"] as RestSiteView.RestOption).state == "locked")
	await _shot("rest_site" + SUFFIX)
	# Hover on Duplicate.
	var dup: RestSiteView.RestOption = site.options["duplicate"]
	dup._set_hover(true)
	await _wait(0.3)
	await _shot("rest_site_hover" + SUFFIX)
	# 2. Heal: the gold counts down, the medallion bursts, the tick.
	(site.options["heal"] as RestSiteView.RestOption)._press()
	await _wait(0.25)
	await _shot("rest_site_heal_taking" + SUFFIX)
	await _wait(1.0)
	site = _site()
	_check("heal spent", site != null and (site.options["heal"] as RestSiteView.RestOption).state == "spent")
	_check("hp 62 capped to 60? (42 + 20 = 62 -> 60)", host.series.campaign_hp == 60, host.series.campaign_hp)
	await _shot("rest_site_after_heal" + SUFFIX)
	# 3. Duplicate: the picker.
	(site.options["duplicate"] as RestSiteView.RestOption)._press()
	await _wait(1.4)
	_check("duplicate picker open", gs.overlays.overlay_box.find_child("RestPicker", true, false) != null)
	await _shot("rest_duplicate_picker" + SUFFIX)
	var panels := gs.overlays.rewards
	var groups := GameRewardPanels.deck_groups(gs.view.get("deck", []), true)
	panels._sel = String(groups[groups.size() - 1]["key"])
	panels._mark_grid()
	panels._sync_confirm()
	await _wait(0.2)
	await _shot("rest_duplicate_picker_selected" + SUFFIX)
	panels.confirm_button().pressed.emit()
	await _wait(0.3)
	await _shot("rest_site_duplicate_taking" + SUFFIX)
	await _wait(1.0)
	site = _site()
	_check("duplicate spent", site != null and (site.options["duplicate"] as RestSiteView.RestOption).state == "spent")
	_check("deck grew by one", (host.series.decks[0] as Array).size() == 10)
	await _shot("rest_site_after_buying" + SUFFIX)
	# 4. Rich: every medallion ready; Upgrade's picker and roll.
	await _rest(60, 500)
	await _wait(1.4)
	site = _site()
	_check("heal none at full HP", (site.options["heal"] as RestSiteView.RestOption).state == "none")
	await _shot("rest_site_full_hp_rich" + SUFFIX)
	(site.options["upgrade"] as RestSiteView.RestOption)._press()
	await _wait(1.4)
	await _shot("rest_upgrade_picker" + SUFFIX)
	panels = gs.overlays.rewards
	groups = GameRewardPanels.deck_groups(gs.view.get("deck", []), true)
	for g in groups:
		if CardStamps.can_upgrade(String(g["card"].get("category", "")), g["upgrades"]):
			panels._sel = String(g["key"])
			break
	panels._sync_confirm()
	panels.confirm_button().pressed.emit()
	await _wait(0.8)
	_check("upgrade roll pending", GameRewardPanels.pending_kind(gs.view["rewards"]) == "upgrade")
	await _shot("rest_upgrade_roll" + SUFFIX)
	panels.pick_upgrade(0, GameRewardPanels.upgrade_sig(gs.view["rewards"]))
	await _wait(1.2)
	site = _site()
	_check("upgrade spent", site != null and (site.options["upgrade"] as RestSiteView.RestOption).state == "spent")
	await _shot("rest_site_after_upgrade" + SUFFIX)
	gs.queue_free()
	host.queue_free()
	await _frames(2)
	# 5. The intro: an elite, then the boss; the clock driven by hand.
	var data := CampaignIntro.load_data()
	var elite := CampaignIntro.pick(data, "elite", "t07-e1", 7, "Witches of the Shifting Hue")
	var page := CampaignIntroScreen.new(elite)
	root.add_child(page)
	page.set_process(false)
	await _frames(2)
	page.advance(0.62)
	await _shot("campaign_intro_entering" + SUFFIX)
	page.advance(CampaignIntroScreen.TYPE_AT - 0.62 + 0.55)
	await _shot("campaign_intro_typing" + SUFFIX)
	var n := page.line.get_total_character_count()
	page.advance(float(n) / CampaignIntroScreen.CPS)
	_check("intro waits after the line", page.phase() == "waiting", page.phase())
	await _shot("campaign_intro_full" + SUFFIX)
	page.queue_free()
	var boss := CampaignIntro.pick(data, "boss", "t13-b1", 3, "The Cartographer")
	page = CampaignIntroScreen.new(boss)
	root.add_child(page)
	page.set_process(false)
	await _frames(2)
	page.advance(CampaignIntroScreen.TYPE_AT + 4.0)
	await _shot("campaign_intro_boss" + SUFFIX)
	var skipped := [false]
	page.finished.connect(func(s: bool): skipped[0] = s)
	page.skip_now()   # 14 Dec 2026: Skip gives way to Fight once the line is complete; Esc / skip_now still skips
	_check("skip ends at once", skipped[0] and page.phase() == "done")
	var fails := checks.filter(func(c): return not c[1]).size()
	print("SUMMARY %d checks, %d failed" % [checks.size(), fails])
	quit()
