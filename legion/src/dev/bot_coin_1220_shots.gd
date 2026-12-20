extends SceneTree
## Dev-only windowed evidence that the bot waits for the coin flip (owner, 20 Dec 2026): a bot series where the bot goes
## first, shot as the coin shows its result (the board untouched) and at the bot's first move (the coin gone, the hands
## dealt). Uses its own saves. Run NOT headless:
##   GODOT_BG_HOME=<empty dir> tools/godot_bg.sh --path legion -s res://src/dev/bot_coin_1220_shots.gd -- <absolute output dir>

const SAVES := "user://dev_saves_bot_coin"
## A seed where the bot goes first in game 1.
const SEED := 70

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SAVES
	PlayerProgress.persist = false
	SteamBridge._ok = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	run.call_deferred()
	create_timer(60.0).timeout.connect(func() -> void: quit(1))


func _shot(n: String) -> void:
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	while not (main.menu is MainMenu):
		await process_frame
	main._start_bot({"seed": SEED, "best_of": 1, "deck_mode": "starter"})
	var sessions: SessionLauncher = main._sessions
	var host := sessions.local_host
	var bot: BotPlayer = null
	for n in host.get_children():
		if n is BotPlayer:
			bot = n
	var first_move := [false]
	bot.moved.connect(func(cmd: Dictionary) -> void:
		if host.series.stage == Series.STAGE_GAME and String(cmd.get("t", "")) != "pick_starter":
			first_move[0] = true)
	await process_frame
	host.handle(0, {"t": "pick_starter", "index": 0})
	while sessions.screen.opening.coin == null:
		await process_frame
	var coin := sessions.screen.opening.coin
	while coin.result_a < 1.0 and is_instance_valid(coin):
		await process_frame
	print("FIRST ", host.series.first_player, " bot moved during coin: ", first_move[0])
	_shot("1_coin_result_bot_waiting")
	while not first_move[0]:
		await process_frame
	await process_frame
	print("AT FIRST MOVE coin playing: ", sessions.screen.opening.coin_playing(), " hand alpha: ", sessions.screen.hand.layer.modulate.a)
	_shot("2_bot_first_move_after_deal")
	print("DONE")
	quit(0)
