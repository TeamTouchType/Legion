class_name SeriesStore
extends RefCounted
## Between-game series saves (P-02: a series can be paused and resumed at a later date,
## at between-game checkpoints only). Saves live in user://saves/<save_id>.json.

## Save directory. Automated runs (RunMode) start in a directory of their own, so no test can create, list or delete the
## player's real saves even if it forgets to set DIR itself. Tests may still point DIR elsewhere.
static var DIR := _default_dir()
const PLAYER_DIR := "user://saves"
const TEST_DIR := "user://test_saves"
## Scripted screenshot runs (main.gd sets this too, for `--*-shots` arguments).
const DEV_DIR := "user://dev_saves"


## The save directory for this process: TEST_DIR under a test runner or `-s` script, DEV_DIR for
## a shots run, PLAYER_DIR otherwise.
static func _default_dir() -> String:
	return dir_for(OS.get_cmdline_args(), OS.get_cmdline_user_args())


## The save directory for these command-line arguments (see `_default_dir`).
static func dir_for(args: PackedStringArray, user_args: PackedStringArray) -> String:
	match RunMode.kind_of(args, user_args):
		RunMode.Kind.TEST:
			return TEST_DIR
		RunMode.Kind.SHOTS:
			return DEV_DIR
	return PLAYER_DIR


## The kinds of saved series (owner, 10 Dec 2026 (b), #53: the player keeps one of each, besides one campaign run):
## a series on this computer (against the bot) and a multiplayer series this player hosts (Steam, LAN).
const KIND_SERIES := "series"
const KIND_ONLINE := "online"
## The modes of a multiplayer series (a saved series' "mode").
const ONLINE_MODES := ["steam", "lan"]


## The kind of a series played in mode `mode` (KIND_ONLINE for ONLINE_MODES, else KIND_SERIES).
static func kind_of(mode: String) -> String:
	return KIND_ONLINE if mode in ONLINE_MODES else KIND_SERIES


## Writes series `s` at a between-game checkpoint. #53: one save per kind (kind_of), so writing it removes any other
## save of its kind (an older series of that kind, or saves from before the rule).
static func save(s: Series) -> void:
	if not s.at_checkpoint() or s.is_campaign():
		return                    # a campaign room is saved as part of its run (CampaignRun), never as a series
	DirAccess.make_dir_recursive_absolute(DIR)
	if AtomicFile.write_json("%s/%s.json" % [DIR, s.save_id], s.to_save()) != OK:
		push_warning("SeriesStore: cannot write save %s" % s.save_id)
		return
	if s.stage == Series.STAGE_OVER:
		return   # a finished series replaces nothing (list() removes its save)
	var kind := kind_of(String(s.cfg.get("mode", "")))
	for sv in list():
		if String(sv["id"]) != s.save_id and kind_of(String(sv["mode"])) == kind:
			delete(String(sv["id"]))


## Saved series that are not finished, newest first: [{id, names, scores, best_of, saved_at, stage,
## mode, game_no, kind, bot_level}]. Malformed files are skipped (one bad file must not hide the others) and saves
## of finished series are deleted.
static func list() -> Array:
	var out := []
	for fn in AtomicFile.files(DIR, ".json"):
		var path := "%s/%s" % [DIR, fn]
		var d: Variant = AtomicFile.read_json(path)
		if d is Dictionary and d.get("cfg") is Dictionary and String(d["cfg"].get("mode", "")) in Series.RETIRED_MODES:
			AtomicFile.remove(path)   # a hot-seat save of an older build can never be resumed
			continue
		if not Series.is_valid_save(d):
			continue
		if d["stage"] == Series.STAGE_OVER:
			AtomicFile.remove(path)
			continue
		# How the series was played, so Resume can reopen it the same way (older bot saves are
		# recognised by the "Bot" seat name).
		var mode: String = String(d["cfg"].get("mode", "bot" if String(d["names"][1]) == "Bot" else ""))
		out.append({"id": d["save_id"], "names": d["names"], "scores": d["scores"],
			"best_of": d["cfg"]["best_of"], "saved_at": d.get("saved_at", ""), "stage": d["stage"],
			"mode": mode, "game_no": int(d.get("game_no", 0)), "kind": kind_of(mode),
			"bot_level": str(d["cfg"].get("bot_level", ""))})
	out.sort_custom(func(a, b): return a["saved_at"] > b["saved_at"])
	return out


static func load_series(id: String) -> Series:
	var d: Variant = AtomicFile.read_json("%s/%s.json" % [DIR, id])
	if not Series.is_valid_save(d) or d["stage"] == Series.STAGE_OVER:
		return null
	return Series.from_save(d)


static func delete(id: String) -> void:
	RunHistory.record_abandoned_save(id)   # a series thrown away unfinished (game history, owner 10 Dec 2026 b, #13)
	AtomicFile.remove("%s/%s.json" % [DIR, id])
