class_name BotConfig
extends RefCounted
## The bot's tunable weights and budgets, from res://data/bot_config.json (owner, 14 Dec 2026: "we shouldn't be
## hardcoding anything"). Read once; a missing file or key falls back to the default the caller gives, so the bot
## always runs.

const PATH := "res://data/bot_config.json"

static var _data: Dictionary = {}
static var _loaded := false


## The number at `section`.`key` of the config, else `default`.
static func num(section: String, key: String, default: float) -> float:
	if not _loaded:
		_load()
	var sec = _data.get(section, {})
	if sec is Dictionary and (sec.get(key, null) is float or sec.get(key, null) is int):
		return float(sec[key])
	return default


static func _load() -> void:
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed
