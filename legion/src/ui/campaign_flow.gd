class_name CampaignFlow
extends Node
## A campaign run from screen to screen: its map, the opening draft, the rooms, the intros, the read-only map over a room, and
## the run's end (its gems, then the Victory / Defeat page). Main's child; the rules of a run are CampaignRun's.

## Seconds the field stays after the victory / defeat presentation of the fight that ends a run, before the run's end. The
## presentation itself (FxGameEnd) is waited for first.
const END_PAUSE := 1.0
## The longest wait for that presentation (its own safety net releases it after 8 s and a little more).
const END_FX_MAX := 12.0
## The longest wait for that presentation to start once the fight's Series has ended.
const END_FX_START := 0.5
## Seconds between a room's end (the draft's deck confirmed, the rewards finished) and the fade to the map.
const NEXT_DELAY := 0.3

## The run being played (null outside the campaign).
var run: CampaignRun

var _main: Main
var _sessions: SessionLauncher


func _init(main: Main, sessions: SessionLauncher) -> void:
	_main = main
	_sessions = sessions
	name = "CampaignFlow"


## Quitting mid-run still pays the run's gems so far.
func _exit_tree() -> void:
	bank()


## Leaves the run being played, if any: it is saved at its last checkpoint, so a fight's pending end cannot show later over
## the menu or a new run. Its gems so far are banked.
func leave() -> void:
	bank()
	run = null


## A new run from seed code `code` ("" = random); a saved run is abandoned first, after asking.
func start_new(code: String) -> void:
	var start := func(): _main.go(func(): show_map(CampaignRun.create(code)))
	if not CampaignRun.has_saved():
		start.call()
		return
	_main.confirm_leave("Abandon campaign?", "", func():
		CampaignRun.abandon_saved()   # its gems are still paid
		start.call(), "Abandon", "Keep run")


## Carries the saved run on from its map. False when it cannot be read.
func resume() -> bool:
	var saved := CampaignRun.load_saved()
	if saved == null:
		return false
	_main.go(func(): show_map(saved))
	return true


## The map of run `r` (saved first: every visit to the map is a checkpoint). A run still without a deck waits on its Draft
## node.
func show_map(r: CampaignRun) -> void:
	run = r
	Music.set_mode("menu")
	if r.state == "draft" and not r.deck.is_empty():
		r.state = "map"
	r.current = -1
	r.save()
	var m := CampaignMapScreen.new(r)
	_main.show_screen(m)
	m.draft_chosen.connect(func(): _main.go(func(): _play_draft(r)))
	m.room_chosen.connect(func(id: int): enter_room(r, id))
	m.leave_requested.connect(func(): _main.go(_main.show_menu))
	m.quit_requested.connect(func(): _main.quit_to_desktop(func(): r.save()))
	m.abandon_requested.connect(func(): _main.confirm_leave("Abandon campaign?", "", _abandon.bind(r), "Abandon", "Keep run"))


## Drops run `r` from its map; its gems are still paid.
func _abandon(r: CampaignRun) -> void:
	r.bank_gems()
	RunHistory.record_campaign(r, "abandoned")
	CampaignRun.delete_save()
	run = null
	_main.go(_main.show_menu)


## The run's opening draft (a Series that ends when the deck is confirmed), from the map's Draft node; then the map. The run
## is saved before a card is picked and its seed gives the same offers again, so leaving cannot re-roll a draft.
func _play_draft(r: CampaignRun) -> void:
	r.state = "draft"
	r.save()
	_play(r, r.series_config("draft"))


## Enters room `id` of `r` from the map: a ? room pays at once (Reward unlocked), an elite or the boss first shows its
## intro, a fight or a rest starts its Series.
func enter_room(r: CampaignRun, id: int) -> void:
	if not r.enter(id):
		return
	var kind := String(r.room(id)["kind"])
	if kind == "unknown":
		var paid := r.finish_unknown()
		r.save()
		_main.go(func(): _show_event(CampaignEventScreen.reward_unlocked(paid), func(): _main.go(func(): show_map(r))))
	elif CampaignIntro.shows(kind):
		_main.go(func(): _show_intro(r, id))
	else:
		_main.go(func(): play_room(r, id, "rest" if kind == "rest" else "combat"))


## The intro of elite or boss room `id`: the opponent's cutout and line, then (by itself, or at once on Skip) the fight.
func _show_intro(r: CampaignRun, id: int) -> void:
	run = r
	var page := CampaignIntroScreen.new(CampaignIntro.for_room(r, id))
	_main.show_screen(page)
	page.finished.connect(func(_skipped: bool): _go_next(r, func(): play_room(r, id, "combat")), CONNECT_ONE_SHOT)


## Plays room `id` of `r` as a Series of kind `kind` ("combat" or "rest").
func play_room(r: CampaignRun, id: int, kind: String) -> void:
	_play(r, r.series_config(kind, id))


func _play(r: CampaignRun, cfg: Dictionary) -> void:
	_main.clear_screens()
	run = r
	var s := _sessions.start_campaign_room(cfg)
	_watch(r, s)
	if _sessions.screen != null:
		_sessions.screen.view_map_requested.connect(func(): _open_map_over(r, s))


## The rewards' and the opening draft's View map: the run's map over the room, read-only (CampaignMapScreen.peek) with the
## room's live HP, gold and deck; its Rewards (or Draft) button, or Esc, closes it and shows the room again.
func _open_map_over(r: CampaignRun, s: Series) -> void:
	if _sessions.screen == null or _map_over() != null:
		return
	# A copy of the run standing on the room being played (the next floor's rooms ahead), so the real run is never
	# changed by the view. During the opening draft the copy stays in its draft (the first floor locked).
	var view := CampaignRun.from_save(r.to_save())
	var drafting := r.drafting()
	view.state = "draft" if drafting else "map"
	if r.current != -1:
		view.position = r.current
		if not (r.current in view.visited):
			view.visited.append(r.current)
	view.just_done = -1
	if drafting:
		view.deck = _sessions.screen.overlays.deck_modal.drafted_ids()
	elif not (s.decks[0] as Array).is_empty():
		view.deck = (s.decks[0] as Array).duplicate()
		view.upgrades = (s.deck_upgrades[0] as Array).duplicate(true)
	var m := CampaignMapScreen.new(view)
	m.name = "CampaignMapPeek"
	m.peek = true
	m.peek_back = "draft" if drafting else "rewards"
	m.open_room = r.current   # its rewards are still being picked
	m.peek_hp = s.campaign_hp
	m.peek_gold = s.campaign_gold
	_main.add_child(m)
	var gs := _sessions.screen
	gs.visible = false
	m.peek_closed.connect(func():
		if is_instance_valid(gs):
			gs.visible = true
		m.queue_free())


func _map_over() -> Node:
	return _main.find_child("CampaignMapPeek", false, false)


## Takes the map over a room away with the screens under it (it covers the window).
func close_map_over() -> void:
	var m := _map_over()
	if m != null:
		_main.remove_child(m)
		m.queue_free()


## Waits for room Series `s` to end, then takes its result into the run (saved) and goes on: to the map after NEXT_DELAY, or
## to the end of the run once the fight that ended it has played out. Leaving meanwhile (the run no longer current) moves
## nothing on.
func _watch(r: CampaignRun, s: Series) -> void:
	var handled := [false]
	var check := func():
		if handled[0] or s.stage != Series.STAGE_OVER or run != r:
			return
		handled[0] = true
		r.finish_series(s)
		var ended := r.state in ["won", "lost"]
		var paid := r.bank_gems() if ended else 0   # before the save goes, so a crash from here on loses none
		r.save()
		if ended:
			RunHistory.record_campaign(r)
			await _end_pause()
			if run == r:
				_end(r, paid)
			return
		await get_tree().create_timer(NEXT_DELAY).timeout
		_go_next(r, func(): show_map(r))
	s.changed.connect(check)
	s.checkpoint.connect(check)


## Main.go_next for a step of run `r`: dropped when the player has left the run by then.
func _go_next(r: CampaignRun, build: Callable) -> void:
	@warning_ignore("missing_await")   # fire and forget: it moves on once the change running now is over
	_main.go_next(build, func() -> bool: return run == r)


## Waits for the game screen's victory / defeat presentation to finish (at most END_FX_MAX seconds), then END_PAUSE more.
func _end_pause() -> void:
	var until := Time.get_ticks_msec() + int(END_FX_MAX * 1000.0)
	# The view that ended the game reaches the screen and its presentation starts (a frame or so).
	var start_by := Time.get_ticks_msec() + int(END_FX_START * 1000.0)
	while is_instance_valid(_sessions.screen) and not _sessions.screen.game_ending() and Time.get_ticks_msec() < start_by:
		await get_tree().process_frame
	while is_instance_valid(_sessions.screen) and _sessions.screen.game_ending() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await get_tree().create_timer(END_PAUSE).timeout


## The end of run `r` (won or lost), which was `paid` gems for it: the post-game gem screen when there were any, then the
## Victory / Defeat page.
func _end(r: CampaignRun, paid: int) -> void:
	var page := func(): _go_next(r, func(): show_run_over(r))
	if paid > 0:
		_go_next(r, func(): _show_gems(r, paid, page))
	else:
		page.call()


## The post-game screen of run `r`, showing the `paid` gems land: GemBank has had them since the run ended. `next` runs when
## it is done. Kicker: the floor reached; "You" vs the last opponent (the boss on a win).
func _show_gems(r: CampaignRun, paid: int, next: Callable) -> void:
	_main.clear_screens()
	var foe_room := r.current if r.state == "lost" and r.current != -1 else r.position
	var pg := PostGameScreen.open(_main, {"won": r.state == "won", "gems": paid, "banked": true,
		"kicker": "FLOOR %d OF %d" % [maxi(1, r.reached_floor()), r.floors()],
		"left": "You", "score": "vs", "right": r.enemy_name(foe_room) if foe_room != -1 else ""})
	_main.menu = pg
	pg.finished.connect(func(): next.call(), CONNECT_ONE_SHOT)


## Banks the gems of the run being played, if any (CampaignRun.bank_gems: nothing twice; a run that has ended is paid
## already).
func bank() -> void:
	if run != null and not run.gems_paid:
		run.bank_gems()


## The Victory / Defeat page of run `r`: Main menu and Try again (a new run with a new random seed, after a win too).
func show_run_over(r: CampaignRun) -> void:
	var page := CampaignEventScreen.run_over(r)
	_show_event(page, func():
		run = null
		_main.go(_main.show_menu))
	page.retry.connect(func(): _main.go(func(): show_map(CampaignRun.create())))


## A campaign page (a ? room's reward, the end of the run); `next` runs on its button.
func _show_event(page: CampaignEventScreen, next: Callable) -> void:
	_main.show_screen(page)
	page.done.connect(func(): next.call())
