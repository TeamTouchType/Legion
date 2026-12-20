class_name HistoryText
extends RefCounted
## Game history records (RunHistory) in words, for the History screen.

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## "9 Dec 2026" for Unix time `t` (local time).
static func date_text(t: int) -> String:
	if t <= 0:
		return ""
	var d := Time.get_datetime_dict_from_unix_time(t + _tz_offset())
	return "%d %s %d" % [int(d["day"]), MONTHS[clampi(int(d["month"]), 1, 12) - 1], int(d["year"])]


static func _tz_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## "42 min", "1 h 5 min" for `secs` seconds (at least a minute).
static func duration_text(secs: int) -> String:
	var m := maxi(1, int(round(secs / 60.0)))
	if m < 60:
		return "%d min" % m
	return "%d h %d min" % [int(m / 60.0), m % 60]


## The record's kind as the list and the hero name it: "Campaign" or "Duel series".
static func kind_text(r: Dictionary) -> String:
	return "Campaign" if String(r["kind"]) == RunHistory.KIND_CAMPAIGN else "Duel series"


## The line under the hero's VICTORY / DEFEAT: the boss beaten, the enemy that ended the run, the series winner and the
## score; "" for an abandoned record.
static func subline(r: Dictionary) -> String:
	var res := String(r["result"])
	if res == "abandoned":
		return ""
	if String(r["kind"]) == RunHistory.KIND_CAMPAIGN:
		if res == "victory":
			return "%s defeated" % String(r["boss"]) if String(r["boss"]) != "" else ""
		return "Fell to %s" % String(r["foe"]) if String(r["foe"]) != "" else ""
	var games: Array = r["games"]
	if res == "victory" and not games.is_empty() and bool(games[-1]["forfeit"]):
		return "%s left" % String(r["opp"])
	var sc: Array = r["score"]
	var a := maxi(int(sc[0]), int(sc[1]))
	var b := mini(int(sc[0]), int(sc[1]))
	return "%s %d — %d" % ["You win" if res == "victory" else "%s wins" % String(r["opp"]), a, b]
