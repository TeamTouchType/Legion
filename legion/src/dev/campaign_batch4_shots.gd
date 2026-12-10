extends SceneTree
## Dev-only windowed evidence and checks of the campaign feedback of 9 Dec 2026 (batch 4), through the real Main
## scene: the map's cog menu with Quit, a hovered card under the player's marker, the ? room (and a 4x close-up), the
## card offer after a won fight (the beaten deck's main card in the middle), the end of a lost run (the field held
## after the defeat presentation, the post-game gems when the screen exists, the Defeat page with Try again and Main
## menu), Try again into a new draft, and the Confirm deck -> map transition after an abandoned run, frame by frame
## (no Defeat flash). Run NOT headless:
##   godot --path legion -s res://src/dev/campaign_batch4_shots.gd -- <absolute output dir>
## Prints CHECK lines and a summary; development save folder only, gems in a dev settings file.

const GEMS_FILE := "user://dev_campaign_batch4_gems.cfg"

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://campaign_batch4"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# The owner works on this machine meanwhile: the window never takes the focus and may sit hidden behind other
	# windows (each shot draws itself: _shot).
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	# Gems go to a dev copy of the settings (the player's profile and avatar, no gems), never the player's file. The
	# audio settings files are not touched.
	var real := PlayerProfile.settings_path()
	var cf := ConfigFile.new()
	if cf.load(real) == OK and cf.has_section(GemBank.SECTION):
		cf.erase_section(GemBank.SECTION)
	cf.save(GEMS_FILE)
	PlayerProfile.path_override = GEMS_FILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	create_timer(420.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	# Drawn on demand: macOS skips drawing a window it considers hidden (the run happens while the owner works), so
	# waiting for frame_post_draw could wait for ever.
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


## Saves the region `r` (in UI pixels of the 1600 x 1000 window) of shot `img` (which may be at the screen's pixel
## density) shown `k` times larger (a close-up).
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


func _find(nm: String) -> Node:
	return root.find_child(nm, true, false)


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.05)
		t += 0.05
	return cond.call()


func _idle() -> void:
	await _until(func(): return not main._fader.busy, 4.0)


## A run of seed `code` on its map with a small deck, shown through Main.
func _map_run(code: String, hp: int = 60) -> CampaignRun:
	var run := CampaignRun.create(code)
	run.state = "map"
	run.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	run.upgrades = [[], [], [], [], [], [], [], []]
	run.hp = hp
	main._show_campaign_map(run)
	await _wait(1.0)
	return run


func run() -> void:
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	if "--only=boss" in OS.get_cmdline_user_args():
		print("STEP boss")
		await _boss_shots()
		var bad2 := checks.filter(func(c): return not c[1]).size()
		print("CAMPAIGN BATCH4 DONE: %d passed, %d failed" % [checks.size() - bad2, bad2])
		quit()
		return
	if "--only=deck" in OS.get_cmdline_user_args():
		# Owner, 9 Dec 2026, batch 4: the map's View deck modal takes up most of the screen.
		var run := await _map_run("DECKVIEW")
		run.deck = [1, 1, 1, 1, 38, 47, 82, 40, 71, 102, 143, 175, 176, 223, 219, 58, 99, 61]
		run.upgrades = []
		for i in run.deck.size():
			run.upgrades.append([])
		var md: GiltModal = (main.menu as CampaignMapScreen).show_deck()
		await _wait(1.8)
		await _shot("b12_view_deck_large.png")
		var sb := md.find_child("StatsButton", true, false) as BaseButton
		_check("the deck modal has the composition button", sb != null)
		if sb != null:
			sb.button_pressed = true
			await _wait(0.8)
			await _shot("b12b_view_deck_composition.png")
			_check("the composition shows", (md.find_child("StatsOverlay", true, false) as Control).visible)
		var r := md.find_child("Panel", true, false) as Control
		_check("the deck modal is 1400 x 880", CampaignMapScreen.DECK_MODAL == Vector2(1400, 880))
		var bad4 := checks.filter(func(c): return not c[1]).size()
		print("CAMPAIGN BATCH4 DONE: %d passed, %d failed" % [checks.size() - bad4, bad4])
		quit()
		return
	if "--only=rewards" in OS.get_cmdline_user_args():
		print("STEP win offer")
		await _win_offer()
		var bad3 := checks.filter(func(c): return not c[1]).size()
		print("CAMPAIGN BATCH4 DONE: %d passed, %d failed" % [checks.size() - bad3, bad3])
		quit()
		return
	if "--only=victory" in OS.get_cmdline_user_args():
		print("STEP victory page")
		await _victory_page()
		var bad := checks.filter(func(c): return not c[1]).size()
		print("CAMPAIGN BATCH4 DONE: %d passed, %d failed" % [checks.size() - bad, bad])
		quit()
		return
	print("STEP map")
	await _map_shots()
	print("STEP boss")
	await _boss_shots()
	print("STEP win offer")
	await _win_offer()
	print("STEP defeat")
	await _defeat_and_retry()
	print("STEP transition")
	await _transition_after_abandon()
	var failed := checks.filter(func(c): return not c[1]).size()
	print("CAMPAIGN BATCH4 DONE: %d passed, %d failed" % [checks.size() - failed, failed])
	CampaignRun.delete_save()
	if FileAccess.file_exists(GEMS_FILE):
		DirAccess.remove_absolute(GEMS_FILE)
	quit()


# ---------------------------------------------------------------- the map

func _map_shots() -> void:
	var run := await _map_run("MAPQRST7")
	var map: CampaignMapScreen = main.menu
	# 1. The cog menu: the seed, Main menu, Quit, Abandon campaign (red).
	var dd := map._open_menu(map.find_child("MenuButton", true, false))
	await _wait(0.5)
	var labels := dd.rows.map(func(r): return String(r.label))
	_check("map menu: seed, Main menu, Quit, Abandon campaign", labels.slice(1) == ["Main menu", "Quit", "Abandon campaign"], labels)
	_check("map menu: only Abandon campaign is red", dd.rows.map(func(r): return r.danger) == [false, false, false, true])
	dd.close()
	await _wait(0.3)
	# 2. The player stands on a room; hovering that room (it lifts and grows) leaves the marker on top.
	var first: int = run.reachable()[0]
	run.current = first
	run.finish_unknown()
	run.just_done = -1
	main._show_campaign_map(run)
	await _wait(1.2)
	map = main.menu
	var stand: CampaignMapScreen.MapRoom = map.rooms[run.position]
	Input.warp_mouse(stand.get_global_rect().get_center() * map.get_viewport().get_screen_transform().get_scale())
	stand.set_hover(true)
	await _wait(0.5)
	var img := await _shot("b02_hover_under_marker.png")
	var mr := map.marker.get_global_rect()
	_zoom(img, Rect2(mr.position - Vector2(70, 30), Vector2(200, 250)), 3, "b02b_hover_under_marker_zoom.png")
	_check("the marker is drawn after every room (a hovered one too)", map.marker.get_index() > map.find_child("PinnedNodes", true, false).get_index()
		and map.marker.z_index == 0 and stand.z_index == 0)
	stand.set_hover(false)
	# Hovering a next-floor room near the marker as well.
	var nxt: CampaignMapScreen.MapRoom = map.rooms[run.reachable()[0]]
	nxt.set_hover(true)
	await _wait(0.4)
	await _shot("b02c_hover_next_room.png")
	nxt.set_hover(false)
	# 3. The ? room: the map with ? rooms and a close-up of one.
	var unknown := -1
	for r in run.map["rooms"]:
		if String(r["kind"]) == "unknown" and int(r["id"]) != run.position:
			unknown = int(r["id"])
			break
	if unknown == -1:
		unknown = run.reachable()[0]
	map.focus_on(map.room_centre(unknown).x, false)
	await _wait(0.4)
	img = await _shot("b03_map_unknown_room.png")
	var node: Control = map.rooms[unknown]
	var gr := node.get_global_rect()
	_zoom(img, gr.grow(6.0), 4, "b03b_unknown_room_zoom.png")
	node.set_hover(true)
	await _wait(0.4)
	img = await _shot("b03c_unknown_room_hover.png")
	_zoom(img, gr.grow(12.0), 4, "b03d_unknown_room_hover_zoom.png")
	node.set_hover(false)


# ---------------------------------------------------------------- the boss's mark (owner, 9 Dec 2026)

func _boss_shots() -> void:
	var run := await _map_run("MAPQRST7")
	var map: CampaignMapScreen = main.menu
	var dd := map._open_menu(map.find_child("MenuButton", true, false))
	await _wait(0.5)
	var img := await _shot("b01_map_menu_quit.png")
	_zoom(img, Rect2(560, 56, 480, 50), 3, "b01b_floor_track_zoom.png")
	_zoom(img, Rect2(40, 668, 210, 248), 3, "b01c_legend_zoom.png")
	dd.close()
	await _wait(0.3)
	var boss := int(run.map["boss"])
	map.focus_on(map.room_centre(boss).x - 200.0, false)
	await _wait(0.3)
	var node: CampaignMapScreen.MapRoom = map.rooms[boss]
	node.set_hover(true)
	await _wait(0.5)
	img = await _shot("b11_boss_room_hover.png")
	_zoom(img, node.get_global_rect().grow(16.0), 2, "b11b_boss_room_zoom.png")
	var badge := node.find_child("NodeBadge", true, false) as Control
	_check("boss: skull and crossbones, a bigger badge", CampaignMapScreen.KIND_ICON["boss"] == "skull-crossbones"
		and badge != null and badge.size.x > CampaignMapScreen.BADGE)
	var pv := map.preview as Control
	var stage_rect := Rect2(Vector2.ZERO, CampaignMapScreen.STAGE)
	_check("boss preview inside the screen", pv.visible and stage_rect.encloses(Rect2(pv.position, pv.size)), Rect2(pv.position, pv.size))
	node.set_hover(false)
	main.campaign = null
	main._go(main._show_menu)
	await _idle()


# ---------------------------------------------------------------- a won fight's card offer

func _win_offer() -> void:
	var run := await _map_run("WNFFR234")
	var id: int = run.reachable()[0]
	var map: CampaignMapScreen = main.menu
	map._on_room_pressed(id)
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(2.0)
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(4.0)
	await _shot("b04_win_card_offer.png")
	var offer: Array = main.local_host.series.rewards[0]["spoils"]
	var main_card := int(run.room(id)["art"])
	_check("the offer: 3 cards, the deck's main card in the middle", offer.size() == 3 and int(offer[1]) == main_card, [offer, main_card])
	var foe: Array = main.local_host.series.campaign["decks"][1]
	_check("the offer: cards of the beaten deck (basics included)", offer.all(func(c): return int(c) in foe))
	_check("the enemy is named after its deck", String(main.local_host.series.names[1]) == run.enemy_name(id), main.local_host.series.names)
	# Owner, 9 Dec 2026, batch 4: three separate options; Claim reward is free; spending the last gold shows the
	# finished rewards.
	var rp: GameRewardPanels = main.screen.overlays.rewards
	var rows: Array = main.screen.overlays.overlay_box.find_children("Reward_*", "RewardRow", true, false)
	_check("rewards: Claim reward, Draft a card, Remove a card", rows.map(func(r): return (r as RewardRow).key) == ["claim", "draft", "remove"], rows.map(func(r): return (r as RewardRow).key))
	_check("Claim reward shows no cost", rows.size() > 0 and not ((rows[0] as RewardRow).find_child("Cost", true, false) as Control).visible)
	rp.claim_card(1)
	await _wait(1.6)
	# Owner, 9 Dec 2026, batch 4: View map shows the run's map read-only, with a Rewards button back (since 10 Dec 2026
	# the page top bar's map icon).
	var vm := main.screen.find_child("ViewMapTool", true, false) as BaseButton
	_check("rewards: a View map button", vm != null)
	if vm != null:
		vm.pressed.emit()
		await _wait(1.2)
		var peek := main.find_child("CampaignMapPeek", false, false) as CampaignMapScreen
		_check("the map shows over the rewards, read-only", peek != null and peek.peek and not main.screen.visible)
		await _shot("b13_view_map_from_rewards.png")
		if peek != null:
			var before: String = main.local_host.series.stage
			var some: int = run.reachable()[0] if not run.reachable().is_empty() else -1
			if some != -1:
				peek._on_room_pressed(some)
			_check("a room click does nothing while viewing", not peek.walking and main.local_host.series.stage == before)
			var back := peek.find_child("RewardsButton", true, false) as BaseButton
			back.pressed.emit()
			await _wait(0.8)
			_check("Rewards returns to the rewards", main.find_child("CampaignMapPeek", false, false) == null and main.screen.visible)
	# Owner, 9 Dec 2026, batch 4: a hovered reward shows the gold now, an arrow and what it would leave.
	rp._preview_spend(100)
	await _wait(0.3)
	var pimg := await _shot("b04e_gold_preview.png")
	var purse: Array = main.screen.overlays.overlay_box.find_children("*", "GoldPurse", true, false)
	if not purse.is_empty():
		_zoom(pimg, (purse[0] as Control).get_global_rect().grow(24.0), 3, "b04f_gold_preview_zoom.png")
	_check("gold preview: now -> after", not purse.is_empty() and (purse[0].find_child("After", true, false) as Control).visible)
	rp._preview_spend(0)
	rp.choose_mode("draft")
	await _wait(1.0)
	await _shot("b04b_draft_all_cards_banner.png")
	main.local_host.handle(0, {"t": "reward_type", "category": "unit"})   # by category since 10 Dec 2026
	await _wait(1.8)
	await _shot("b04c_draft_offer_all_cards.png")
	main.local_host.handle(0, {"t": "reward_add", "index": 0})
	await _wait(1.2)
	var deck_ids: Array = main.local_host.series.decks[0]
	main.local_host.handle(0, {"t": "reward_remove", "deck_index": deck_ids.size() - 1})
	await _wait(1.6)
	await _shot("b04d_rewards_spent.png")
	var fin := main.screen.overlays.overlay_box.find_child("FinishRewards", true, false) as GiltButton
	_check("gold spent: the finished rewards with Continue", main.screen.overlays.overlay_box.find_child("RewardsSpent", true, false) != null
		and fin != null and fin.text == "Continue")
	# Leave the rewards as they stand (Save and leave) to drop the fight.
	main.local_host.handle(0, {"t": "leave_room"})
	await _until(func(): return main.menu is MainMenu or main.menu is CampaignMapScreen, 6.0)
	await _idle()


# ---------------------------------------------------------------- the end of a run

func _defeat_and_retry() -> void:
	var run := await _map_run("DFTRN789", 12)
	run.gems = 0
	var id: int = run.reachable()[0]
	(main.menu as CampaignMapScreen)._on_room_pressed(id)
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(4.5)   # the coin flip has played
	# The run earned gems before this fight (a room or two).
	run.gems = 120
	var t0 := Time.get_ticks_msec()
	main.local_host.handle(0, {"t": "concede"})
	await _wait(1.0)
	await _shot("b05a_defeat_presentation.png")
	await _until(func(): return main.screen != null and not main.screen.game_ending(), 10.0)
	var fx_done := Time.get_ticks_msec()
	await _wait(0.6)
	await _shot("b05b_field_held_after_presentation.png")
	_check("after the presentation the field stays (no series result modal)", main.screen != null and not main.screen.overlays.overlay.visible)
	await _wait(1.4)
	await _shot("b05c_field_held_2s.png")
	await _until(func(): return not (main.menu == null), 9.0)
	var shown := Time.get_ticks_msec()
	var waited := float(shown - fx_done) / 1000.0
	_check("the run's end waits ~%.2f s after the presentation" % main.CAMPAIGN_END_PAUSE, waited >= main.CAMPAIGN_END_PAUSE - 0.1, "%.2f s (%.2f s from the loss)" % [waited, float(shown - t0) / 1000.0])
	await _idle()
	await _wait(1.2)
	if main.menu is CampaignEventScreen:
		_check("no post-game screen class yet: gems banked directly", GemBank.total() == 120, GemBank.total())
	else:
		await _shot("b06_post_game_gems.png")
		_check("the post-game gem screen shows before the Defeat page", main.menu is PostGameScreen, main.menu)
		var pg := main.menu as PostGameScreen
		_check("post-game: defeat, 120 gems, floor 1 of 12, the deck that won", not pg.won and pg.gems == 120
			and pg.kicker == "FLOOR 1 OF 12" and pg.right_name == run.enemy_name(id), [pg.kicker, pg.right_name])
		var claim := _find("Claim") as BaseButton
		if claim != null:
			claim.pressed.emit()
		await _wait(1.0)
		await _shot("b06b_post_game_claiming.png")
		await _until(func(): return main.menu is CampaignEventScreen, 15.0)
		await _idle()
		await _wait(1.0)
		_check("post-game gems paid", GemBank.total() == 120, GemBank.total())
	await _shot("b07_defeat_page_buttons.png")
	var again := _find("TryAgain") as BaseButton
	var home := _find("Continue") as BaseButton
	_check("Defeat page: Try again and Main menu", again != null and home != null and (home as GiltButton).text.to_lower() == "main menu")
	if again != null and home != null:
		var mid := (main.menu as Control).get_global_rect().get_center().x
		var row := again.get_parent() as Control
		# Centred as a pair; each centred on the row's height (the primary is taller, as in ConfirmDialog).
		_check("the buttons are centred", absf(row.get_global_rect().get_center().x - mid) < 2.0
			and absf(again.get_global_rect().get_center().y - home.get_global_rect().get_center().y) < 1.0, [row.get_global_rect(), mid])
		again.pressed.emit()
		await _until(func(): return main.local_host != null and main.campaign != null and main.campaign != run, 6.0)
		await _idle()
		await _wait(1.0)
		await _shot("b08_try_again_draft.png")
		_check("Try again: a new run with a new seed at its draft", main.campaign.seed_code != run.seed_code and main.campaign.state == "draft"
			and main.local_host.series.stage == Series.STAGE_DECKS, main.campaign.seed_code)
	print("STEP victory page")
	await _victory_page()


## A won run's page (the boss beaten: the player stands on the boss's room): Main menu alone, the last floor.
func _victory_page() -> void:
	var win := CampaignRun.create("VICTORY2")
	var boss := int(win.map["boss"])
	win.position = boss
	win.visited = [boss]
	win.gold = 1350
	win.state = "won"
	win.deck = [1, 1, 2, 3, 26, 26, 71, 75]
	main._go(func(): main._show_run_over(win))
	await _idle()
	await _wait(0.8)
	await _shot("b09_victory_page.png")
	_check("Victory page: Main menu and Try again", _find("TryAgain") != null and _find("Continue") != null)
	var figs: Array = (main.menu as CampaignEventScreen)._figures
	_check("Victory page: the last floor", String(figs[0][1]) == "%d / %d" % [win.floors(), win.floors()], figs[0][1])
	main.campaign = null
	main._go(main._show_menu)
	await _idle()


# ---------------------------------------------------------------- Confirm deck -> map after an abandoned run

func _transition_after_abandon() -> void:
	# A run abandoned from a duel's game menu (the owner's case).
	var run := await _map_run("BNDNXY23")
	var id: int = run.reachable()[0]
	(main.menu as CampaignMapScreen)._on_room_pressed(id)
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(4.0)
	main.screen.menu.confirm_abandon_run()
	await _wait(0.3)
	main.screen.menu.dialog().press("Abandon")
	await _until(func(): return main.menu is MainMenu, 5.0)
	await _idle()
	# A new run: draft it and confirm.
	main._new_campaign("FLSHN234")
	await _until(func(): return main.local_host != null and main.screen != null, 5.0)
	await _idle()
	await _wait(0.8)
	var host: LocalHost = main.local_host
	for cat in ["unit", "spell", "trap", "power"]:
		host.handle(0, {"t": "draft_category", "category": cat})
		host.handle(0, {"t": "draft_pick", "index": 0})
	host.handle(0, {"t": "draft_basic", "basic_type": "Fire", "basic_race": "Mage"})
	await _wait(1.0)
	await _shot("b10_t0_draft_before_confirm.png")
	host.handle(0, {"t": "draft_confirm"})
	var flashes := 0
	var n := 0
	var t := 0.0
	while not (main.menu is CampaignMapScreen) or t < 0.9:
		var rt := _find("ResultTitle") as Control
		if rt != null and rt.is_visible_in_tree():
			flashes += 1
		if n % 6 == 0 and n <= 72:
			await _shot("b10_t%02d_after_confirm.png" % (n / 6 + 1))
		else:
			await process_frame
		n += 1
		t += 1.0 / 60.0
		if n > 600:
			break
	await _wait(1.0)
	await _shot("b10_z_map_after_draft.png")
	_check("Confirm deck -> map: no Defeat / series result in any frame", flashes == 0 and main.menu is CampaignMapScreen, flashes)
