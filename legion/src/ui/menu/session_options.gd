class_name SessionOptions
extends RefCounted
## The player's choices for the next series, shared by the main menu (which edits them) and the
## session launcher (which reads them). Lives as long as the Main scene, so the choices survive
## going back to the menu.

## Series lengths the host can offer (owner Q1, 6 Dec 2026: Best of 9 and 11 added).
const BEST_OF_CHOICES: Array[int] = [1, 3, 5, 7, 9, 11]

## Series config handed to LocalHost / NetSession (best_of, deck_mode, names, ...). Lobbies are
## friends-only (owner Q1): there is no public lobby option.
var series: Dictionary = {"best_of": 3, "deck_mode": "starter", "names": ["Player 1", "Player 2"]}


# ---------------------------------------------------------------- bot options (J24)

## J24 (owner, 22 Oct): Play vs Bot with Custom decks asks for the bot's deck after yours instead
## of giving it a random Structure deck. Remembered for this viewer (this profile's settings file,
## [bot] choose_deck); automated runs keep it in a test file, never the player's.
var choose_bot_deck: bool = load_choose_bot_deck()

## The settings file (tests may point it at one of their own) and the keys of the remembered choice.
static var PREFS_PATH := UserSettings.PATH
const BOT_SECTION := "bot"
const BOT_CHOOSE_KEY := "choose_deck"


## The remembered "Choose the bot's deck" choice (false until set).
static func load_choose_bot_deck() -> bool:
	return bool(UserSettings.value(BOT_SECTION, BOT_CHOOSE_KEY, false, PREFS_PATH))


## Sets the choice and remembers it.
func set_choose_bot_deck(on: bool) -> void:
	choose_bot_deck = on
	UserSettings.store(BOT_SECTION, {BOT_CHOOSE_KEY: on}, PREFS_PATH)


## The bot's difficulty in Versus Bot (a BotWeights.LEVELS name), remembered like choose_bot_deck ([bot] level).
var bot_level: String = load_bot_level()

const BOT_LEVEL_KEY := "level"


## The remembered difficulty; BotWeights.DEFAULT_LEVEL until one is chosen, or when the file holds no known level.
static func load_bot_level() -> String:
	var level := str(UserSettings.value(BOT_SECTION, BOT_LEVEL_KEY, BotWeights.DEFAULT_LEVEL, PREFS_PATH))
	return level if level in BotWeights.LEVELS else BotWeights.DEFAULT_LEVEL


## Sets the bot's difficulty and remembers it.
func set_bot_level(level: String) -> void:
	bot_level = level
	UserSettings.store(BOT_SECTION, {BOT_LEVEL_KEY: level}, PREFS_PATH)


# ---------------------------------------------------------------- host options

## Host Game also opens the game on the local network. On until the player switches it off; remembered like
## choose_bot_deck ([host] lan).
var host_lan: bool = load_host_lan()

const HOST_SECTION := "host"
const HOST_LAN_KEY := "lan"


static func load_host_lan() -> bool:
	return bool(UserSettings.value(HOST_SECTION, HOST_LAN_KEY, true, PREFS_PATH))


func set_host_lan(on: bool) -> void:
	host_lan = on
	UserSettings.store(HOST_SECTION, {HOST_LAN_KEY: on}, PREFS_PATH)


## True when a bot series with `cfg` lets the player choose the bot's deck: the option is on and
## the series uses custom decks (a draft has no deck to choose).
func bot_deck_pick(cfg: Dictionary) -> bool:
	return choose_bot_deck and String(cfg.get("deck_mode", "starter")) == "starter"
