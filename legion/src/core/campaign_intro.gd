class_name CampaignIntro
extends RefCounted
## The boss / elite intro (owner, 10 Dec 2026 b, #7): "if you click a boss or an elite on the campaign, before taking
## you straight to the fight we should transition to a intermediary screen where a cutout of the opponent animates in,
## says something in a text bubble at the bottom of the screen ... for now use a random cutout ... with some random text
## and we will align these to the actual decks later".
##
## What the intro of a room shows (`for_room`), from data/campaign_intros.json: the cutout and the line. A deck listed
## under "decks" / "deck_lines" (the hook for aligning cutouts and lines with the decks later) uses its own; any other
## draws both from the run's seed and the room (CampaignRun.derive("intro:<room>")), so a room always shows the same
## opponent and line, and a replayed seed too. The screen itself is CampaignIntroScreen.

## The data file (a test hook: a fixture file).
static var path := "res://data/campaign_intros.json"
## Where the cutouts live.
const CUTOUT_DIR := "res://assets/art/campaign/cutouts/"


## The intro data ({} when the file is missing or unreadable).
static func load_data() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## True when a room of kind `kind` ("combat", "elite", "boss", ...) opens with the intro.
static func shows(kind: String, data: Dictionary = {}) -> bool:
	var d := data if not data.is_empty() else load_data()
	return kind in (d.get("kinds", ["elite", "boss"]) as Array) and not (d.get("cutouts", {}) as Dictionary).is_empty()


## The intro of fight room `id` of run `run`: {"kind" ("elite" / "boss"), "name" (the enemy deck's name), "cutout"
## (its key), "texture" (the image's res:// path), "line"}. {} for a room without one.
static func for_room(run: CampaignRun, id: int, data: Dictionary = {}) -> Dictionary:
	var d := data if not data.is_empty() else load_data()
	var r := run.room(id)
	var kind := String(r.get("kind", ""))
	if not shows(kind, d):
		return {}
	return pick(d, kind, String(r.get("deck_id", "")), run.derive("intro:%d" % id), run.enemy_name(id))


## The intro for a room of kind `kind` whose deck is `deck_id`, drawn from `seed_value` (see the class doc). Pure.
static func pick(d: Dictionary, kind: String, deck_id: String, seed_value: int, enemy_name: String = "") -> Dictionary:
	var cutouts: Dictionary = d.get("cutouts", {})
	if cutouts.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var keys := cutouts.keys()
	keys.sort()
	var key := String((d.get("decks", {}) as Dictionary).get(deck_id, ""))
	var drawn := String(keys[rng.randi_range(0, keys.size() - 1)])   # always drawn, so the line's draw is stable
	if not cutouts.has(key):
		key = drawn
	var lines: Array = (d.get("deck_lines", {}) as Dictionary).get(deck_id, [])
	if lines.is_empty():
		lines = (d.get("lines", {}) as Dictionary).get(kind, [])
	var line := String(lines[rng.randi_range(0, lines.size() - 1)]) if not lines.is_empty() else ""
	var c: Dictionary = cutouts[key]
	return {"kind": kind, "name": enemy_name, "cutout": key, "texture": CUTOUT_DIR + String(c.get("file", key + ".webp")),
		"line": line}
