class_name SavedSeriesList
extends RefCounted
## The rows of the Saved games list, the most recently played first. A series (between games): the two sides, how it was
## played (unless the names already say it: "vs Bot"), its length and the next game, when it was saved, the score, a Resume
## button (a multiplayer series reopens its lobby) and Abandon. A campaign run: the route's name, its floor, HP and gold as
## icons and figures, when it was saved, Resume and Abandon. Both ask before anything is dropped.

## At most one game of each kind (SavedGames).
const MAX_SHOWN := 3
const MODE_NAMES := {"bot": "Against the bot", "lan": "LAN", "steam": "Online"}
## The `mode` a campaign row hands to on_resume / on_delete (with an empty id).
const CAMPAIGN_MODE := "campaign"
const DEFAULT_MODE := "bot"
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const ROW_H := 92.0
## The row's abandon button: its icon (the in-game menu's Abandon campaign flag) and tooltip.
const ABANDON_ICON := "flag"
const ABANDON_TIP := "Abandon"


## Adds one row per game in `saves` (SavedGames.entries() or SeriesStore.list(); at most MAX_SHOWN) to `box`, or a quiet
## "No saved games." line. `on_resume(id, mode)` and `on_delete(id, mode)` run when the row's buttons are pressed (a
## campaign row: id "" and mode CAMPAIGN_MODE).
static func add_to(box: VBoxContainer, saves: Array, on_resume: Callable, on_delete: Callable) -> void:
	if saves.is_empty():
		var e := Gilt.eyebrow("No saved games.", 15, Gilt.DIM, 1.0)
		e.name = "Empty"
		box.add_child(e)
	var first := true
	for sv in saves.slice(0, MAX_SHOWN):
		var tile: Control
		if String(sv.get("kind", "")) == SavedGames.KIND_CAMPAIGN:
			tile = _campaign_row(sv, on_resume, on_delete)
		else:
			tile = _row(sv, on_resume, on_delete)
		box.add_child(tile)
		if first:
			# Enter resumes the most recently played game (the top row).
			EnterKey.flag(tile.find_child("Resume", true, false) as BaseButton)
			first = false


## "Best of 3  ·  Game 2  ·  Hard" for a series against the bot (its names say so; no difficulty in a save from before
## there were any), "Online  ·  Best of 3  ·  Game 2"
## for the other modes, for save `sv`.
static func info_line(sv: Dictionary) -> String:
	var mode := String(sv.get("mode", DEFAULT_MODE))
	var bo := int(sv["best_of"])
	var length := "Single game" if bo <= 1 else "Best of %d" % bo
	var line := "%s  ·  Game %d" % [length, int(sv.get("game_no", 0)) + 1]
	if mode == "bot":
		var level := String(sv.get("bot_level", ""))
		return "%s  ·  %s" % [line, level.capitalize()] if level in BotWeights.LEVELS else line
	return "%s  ·  %s" % [MODE_NAMES.get(mode, MODE_NAMES[DEFAULT_MODE]), line]


## "9 Dec · 08:05" for ISO timestamp `iso` ("2026-12-09T08:05:31"); the text as given when it does not parse.
static func when_text(iso: String) -> String:
	var d := iso.get_slice("T", 0).split("-")
	var t := iso.get_slice("T", 1) if iso.contains("T") else iso.get_slice(" ", 1)
	if d.size() < 3 or not d[1].is_valid_int() or not d[2].is_valid_int() or t.length() < 5:
		return iso
	var m := clampi(int(d[1]), 1, 12)
	return "%d %s  ·  %s" % [int(d[2]), MONTHS[m - 1], t.substr(0, 5)]


static func _row(sv: Dictionary, on_resume: Callable, on_delete: Callable) -> ListRow:
	var tile := ListRow.new(ROW_H)
	tile.name = "SavedOnline" if String(sv.get("kind", "")) == SavedGames.KIND_ONLINE else "SavedSeries"
	_add_title(tile, "%s  vs  %s" % [sv["names"][0], sv["names"][1]])
	tile.info.add_child(Gilt.eyebrow(info_line(sv), 13, Gilt.MUTED, 0.5))
	_add_when(tile, String(sv["saved_at"]))
	var score_box := VBoxContainer.new()
	score_box.alignment = BoxContainer.ALIGNMENT_CENTER
	score_box.add_theme_constant_override("separation", 4)
	tile.row.add_child(score_box)
	var score := Gilt.heading("%d — %d" % [int(sv["scores"][0]), int(sv["scores"][1])], 26, Gilt.GOLD_L, 2.0, true, 700)
	score.name = "Score"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(score)
	_add_buttons(tile, String(sv["id"]), String(sv.get("mode", DEFAULT_MODE)), on_resume, on_delete)
	return tile


static func _campaign_row(run: Dictionary, on_resume: Callable, on_delete: Callable) -> ListRow:
	var tile := ListRow.new(ROW_H)
	tile.name = "SavedCampaign"
	_add_title(tile, String(run.get("title", CampaignRun.TITLE)))
	var stats := HBoxContainer.new()
	stats.name = "Stats"
	stats.add_theme_constant_override("separation", 22)
	for st in MenuSeriesPanel.campaign_stats(run):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var ic := Gilt.icon_rect(String(st[0]), 14.0, Gilt.GOLD)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var l := Gilt.heading(String(st[1]), 14, Gilt.PARCH, 1.0, false)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		stats.add_child(h)
	tile.info.add_child(stats)
	_add_when(tile, String(run.get("saved_at", "")))
	_add_buttons(tile, "", CAMPAIGN_MODE, on_resume, on_delete)
	return tile


static func _add_title(tile: ListRow, text: String) -> void:
	var t := Gilt.heading(text, 17, Gilt.IVORY, 1.0)
	t.name = "Names"
	t.clip_text = true
	tile.info.add_child(t)


static func _add_when(tile: ListRow, iso: String) -> void:
	var when := Gilt.eyebrow(when_text(iso), 12, Gilt.DIM, 0.5)
	when.name = "When"
	tile.info.add_child(when)


## Resume and Abandon of game `id` played in `mode`, at the row's right end.
static func _add_buttons(tile: ListRow, id: String, mode: String, on_resume: Callable, on_delete: Callable) -> void:
	var res := GiltButton.new("Resume", "secondary", "play")
	res.name = "Resume"
	res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	res.set_meta(Sfx.FAMILY_META, "primary")
	res.pressed.connect(func(): on_resume.call(id, mode))
	tile.row.add_child(res)
	var del := GiltButton.new("", "danger", ABANDON_ICON)
	del.name = "Abandon"
	del.pad_x = 12.0
	del.tooltip_text = ABANDON_TIP
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del.pressed.connect(func(): on_delete.call(id, mode))
	tile.row.add_child(del)
