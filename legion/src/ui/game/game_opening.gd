class_name GameOpening
extends RefCounted
## What plays as a game of a series opens: the coin flip that names who goes first (game 1), the call to battle (later
## games; game 1 plays it as its coin lands), then the deck shuffle and the deal of the opening hands. Each plays once
## per game. The hands stay hidden until they are dealt.

## Seconds from the first view of a later game to its opening deal (the series screen leaves meanwhile).
const DEAL_DELAY := 0.3
## The shuffle cue's head start on the deal (s), so the deck is heard shuffling first.
const SHUFFLE_LEAD := 0.45

## Series (save id) whose coin flip has been shown. Static: a screen rebuilt for the same series does not repeat it.
static var coin_shown: Dictionary = {}
## Games ("<save id>#<game no>") whose call to battle has played (static, as coin_shown).
static var _battle_called: Dictionary = {}

## The host screen this component works on.
var gs: GameScreen
## The coin flip while it plays (null otherwise).
var coin: CoinFlip
## Games whose opening deal this screen has played. Per screen: a series resumed at a game's first turn deals again.
var _dealt: Dictionary = {}
## True while the opening shuffle plays before the deal (the hands are still hidden).
var _shuffling := false
## True from the moment the hands are hidden for an opening deal until they are dealt.
var _deal_pending := false


func _init(screen: GameScreen) -> void:
	gs = screen


## Called after every new view is rendered: plays what its game's opening still owes.
func play() -> void:
	if gs.mv.is_empty() or String(gs.view.get("stage", "")) != Series.STAGE_GAME or int(gs.mv.get("turn", 0)) != 1:
		return
	var game_no := int(gs.view.get("game_no", 0))
	if game_no == 1:
		_flip_coin()
	elif game_no >= 2:
		var key := "%s#%d" % [_series_key(), game_no]
		_call_to_battle(key)
		_deal_later_game(key)


## True while the coin flip plays (the top strip stays raised above its dim).
func coin_playing() -> bool:
	return coin != null and is_instance_valid(coin) and not coin.is_queued_for_deletion()


## True until the player has seen live series `s` open: its coin flip not yet shown, playing, or its hands not yet dealt.
## The bot waits for this before its first move (owner, 20 Dec 2026: "he should wait for the result").
func holds_play(s: Series) -> bool:
	if coin_playing() or _shuffling or _deal_pending:
		return true
	return s != null and s.stage == Series.STAGE_GAME and s.game_no == 1 and s.game != null and s.game.turn == 1 \
		and not coin_shown.has(s.save_id)


## The coin flip covers the whole window: its dim fills every edge, like the series modal's, and the coin and its title
## are centred on the window, not the field (an empty focus_rect).
func place_coin() -> void:
	if coin == null or not is_instance_valid(coin):
		return
	coin.position = Vector2.ZERO
	coin.size = gs.size
	coin.focus_rect = Rect2()


func _series_key() -> String:
	return String(gs.view.get("save_id", "local"))


## Game 1 starts with a coin flip naming who goes first, once per series. The opening hands are dealt after it.
func _flip_coin() -> void:
	var key := _series_key()
	if coin_shown.has(key):
		return
	coin_shown[key] = true
	var first: int = int(gs.mv["active"])
	var flip := CoinFlip.new()
	coin = flip
	gs.add_child(flip)
	place_coin()
	# The coin's dim fills the window, so the top strip (Menu, Chat) is raised above it, as over the series modal.
	gs.menu.raise_top_strip(true)
	flip.tree_exiting.connect(_coin_gone)
	_hide_hands()
	flip.finished.connect(_shuffle_and_deal)
	flip.tree_exiting.connect(_shuffle_and_deal)   # backstop: the coin removed early
	flip.play(String(gs.pv(first)["name"]), String(gs.pv(1 - first)["name"]), first == gs.me() and not gs.is_spectator(), first)


## The coin flip has left: the top strip returns to its in-game layer (unless a series modal, which raises it too, is up
## by then).
func _coin_gone() -> void:
	coin = null
	if String(gs.view.get("stage", "")) in ["", Series.STAGE_GAME]:
		gs.menu.raise_top_strip(false)


func _call_to_battle(key: String) -> void:
	if _battle_called.has(key):
		return
	_battle_called[key] = true
	Sfx.play("game_start", 0.0, 0.0)


## A later game has no coin: its hands wait hidden while the series screen leaves, then are dealt as after the coin. Once
## per game, for the player going first, the one going second (an empty hand; the opponent's fades in) and spectators.
func _deal_later_game(key: String) -> void:
	if coin_playing() or _dealt.has(key):
		return
	_dealt[key] = true
	if UIStyle.reduce_motion:
		return
	_hide_hands()
	gs.get_tree().create_timer(UIStyle.dur(DEAL_DELAY)).timeout.connect(_shuffle_and_deal, CONNECT_ONE_SHOT)


func _hide_hands() -> void:
	_deal_pending = true
	gs.hand.layer.modulate.a = 0.0
	gs.board.opp_hand_box.modulate.a = 0.0


## Shuffles the deck while the hands stay hidden, then deals them. Runs once per opening, however it is reached.
func _shuffle_and_deal() -> void:
	if not is_instance_valid(gs) or not gs.is_inside_tree() or gs.hand.layer.modulate.a >= 1.0 or _shuffling:
		if is_instance_valid(gs) and gs.hand.layer.modulate.a >= 1.0:
			_deal_pending = false   # already dealt
		return
	_shuffling = true
	Sfx.play("card_shuffle", 0.0, 0.0)
	gs.get_tree().create_timer(UIStyle.dur(SHUFFLE_LEAD)).timeout.connect(_deal, CONNECT_ONE_SHOT)


## My hand is dealt in from the draw pile; the opponent's fades in.
func _deal() -> void:
	_shuffling = false
	_deal_pending = false
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	gs.hand.layer.modulate.a = 1.0
	gs.hand.deal_all()
	gs.create_tween().tween_property(gs.board.opp_hand_box, "modulate:a", 1.0, UIStyle.dur(0.3))
