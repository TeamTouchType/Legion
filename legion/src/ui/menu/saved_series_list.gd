class_name SavedSeriesList
extends RefCounted
## The rows of the Saved games list (owner, 10 Dec 2026 (b), #53; was the saved series list, P-02), the most recently
## played first, in the Gilt row style. A series (between games): the two sides, how it was played (unless the names
## already say it: "vs Bot"), its length and the next game, when it was saved ("9 Dec · 08:05"), the score in Cinzel
## (numbers only), a Resume button (reopens it the same way; a multiplayer series reopens its lobby) and Abandon
## (asks "Abandon series?" first). A campaign run: the route's name, its floor, HP and gold as icons and figures (as on
## the Campaign page), when it was saved, Resume and Abandon (it asks "Abandon campaign?" first). Owner, 9 Dec 2026,
## batch 4 (design review N2): no win pips beside the score, no "Against the bot" under "Player vs Bot", and a readable
## date. Owner, 11 Dec 2026, #15: the drop button says Abandon, never Delete (its tooltip; the in-game menu's Abandon
## flag in place of the trash can), and so does its question.

## At most one game of each kind (SavedGames).
const MAX_SHOWN := 3
const MODE_NAMES := {"bot": "Against the bot", "lan": "LAN (you host)", "steam": "Online"}
## The `mode` a campaign row hands to on_resume / on_delete (with an empty id).
const CAMPAIGN_MODE := "campaign"
const DEFAULT_MODE := "bot"
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const ROW_H := 92.0
## The row's abandon button (#15): its icon (the in-game menu's Abandon campaign flag) and tooltip.
const ABANDON_ICON := "flag"
const ABANDON_TIP := "Abandon"


## Adds one row per game in `saves` (SavedGames.entries() or SeriesStore.list(); at most MAX_SHOWN) to `box`, or a
## quiet "No saved games." line. `on_resume(id, mode)` and `on_delete(id, mode)` run when the row's buttons are
## pressed (a campaign row: id "" and mode CAMPAIGN_MODE). A one-argument `on_delete(id)` gets the id only.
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
			# Owner, 14 Dec 2026 (#21): Enter resumes the most recently played game (the top row).
			EnterKey.flag(tile.find_child("Resume", true, false) as BaseButton)
			first = false


## Calls `on_delete` with (id, mode), or (id) when it takes one argument.
static func _delete(on_delete: Callable, id: String, mode: String) -> void:
	if on_delete.get_argument_count() == 1:
		on_delete.call(id)
	else:
		on_delete.call(id, mode)


## "Best of 3  ·  Game 2" for a series against the bot (its names say so), "Online  ·  Best of 3  ·  Game 2"
## for the other modes, for save `sv`.
static func info_line(sv: Dictionary) -> String:
	var mode := String(sv.get("mode", DEFAULT_MODE))
	var bo := int(sv["best_of"])
	var length := "Single game" if bo <= 1 else "Best of %d" % bo
	var line := "%s  ·  Game %d" % [length, int(sv.get("game_no", 0)) + 1]
	return line if mode == "bot" else "%s  ·  %s" % [MODE_NAMES.get(mode, MODE_NAMES[DEFAULT_MODE]), line]


## "9 Dec · 08:05" for ISO timestamp `iso` ("2026-12-09T08:05:31"); the text as given when it does not parse.
static func when_text(iso: String) -> String:
	var d := iso.get_slice("T", 0).split("-")
	var t := iso.get_slice("T", 1) if iso.contains("T") else iso.get_slice(" ", 1)
	if d.size() < 3 or not d[1].is_valid_int() or not d[2].is_valid_int() or t.length() < 5:
		return iso
	var m := clampi(int(d[1]), 1, 12)
	return "%d %s  ·  %s" % [int(d[2]), MONTHS[m - 1], t.substr(0, 5)]


static func _row(sv: Dictionary, on_resume: Callable, on_delete: Callable) -> Control:
	var tile := Row.new()
	tile.name = "SavedOnline" if String(sv.get("kind", "")) == SavedGames.KIND_ONLINE else "SavedSeries"
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(k, 18)
	tile.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	m.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	var mode := String(sv.get("mode", DEFAULT_MODE))
	var names := Gilt.heading("%s  vs  %s" % [sv["names"][0], sv["names"][1]], 17, Gilt.IVORY, 1.0)
	names.name = "Names"
	names.clip_text = true
	info.add_child(names)
	info.add_child(Gilt.eyebrow(info_line(sv), 13, Gilt.MUTED, 0.5))
	var when := Gilt.eyebrow(when_text(String(sv["saved_at"])), 12, Gilt.DIM, 0.5)
	when.name = "When"
	info.add_child(when)
	var score_box := VBoxContainer.new()
	score_box.alignment = BoxContainer.ALIGNMENT_CENTER
	score_box.add_theme_constant_override("separation", 4)
	row.add_child(score_box)
	var score := Gilt.heading("%d — %d" % [int(sv["scores"][0]), int(sv["scores"][1])], 26, Gilt.GOLD_L, 2.0, true, 700)
	score.name = "Score"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(score)
	var id: String = sv["id"]
	var res := GiltButton.new("Resume", "secondary", "play")
	res.name = "Resume"
	res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	res.set_meta(Sfx.FAMILY_META, "primary")
	# #53: a multiplayer series reopens its lobby, which shows by itself when Steam is off (no longer disabled here).
	res.pressed.connect(func(): on_resume.call(id, mode))
	row.add_child(res)
	var del := GiltButton.new("", "danger", ABANDON_ICON)
	del.name = "Abandon"
	del.pad_x = 12.0
	del.tooltip_text = ABANDON_TIP
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del.pressed.connect(func(): SavedSeriesList._delete(on_delete, id, mode))
	row.add_child(del)
	return tile


## A campaign run's row: the route's name, its floor, HP and gold, when it was saved; Resume and Delete.
static func _campaign_row(run: Dictionary, on_resume: Callable, on_delete: Callable) -> Control:
	var tile := Row.new()
	tile.name = "SavedCampaign"
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(k, 18)
	tile.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	m.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	var title := Gilt.heading(String(run.get("title", CampaignRun.TITLE)), 17, Gilt.IVORY, 1.0)
	title.name = "Names"
	title.clip_text = true
	info.add_child(title)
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
	info.add_child(stats)
	var when := Gilt.eyebrow(when_text(String(run.get("saved_at", ""))), 12, Gilt.DIM, 0.5)
	when.name = "When"
	info.add_child(when)
	var res := GiltButton.new("Resume", "secondary", "play")
	res.name = "Resume"
	res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	res.set_meta(Sfx.FAMILY_META, "primary")
	res.pressed.connect(func(): on_resume.call("", CAMPAIGN_MODE))
	row.add_child(res)
	var del := GiltButton.new("", "danger", ABANDON_ICON)
	del.name = "Abandon"
	del.pad_x = 12.0
	del.tooltip_text = ABANDON_TIP
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del.pressed.connect(func(): SavedSeriesList._delete(on_delete, "", CAMPAIGN_MODE))
	row.add_child(del)
	return tile


## A saved-series row: a dark well with a thin gold line that warms while hovered.
class Row extends Control:
	var _hover := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, ROW_H)
		mouse_filter = Control.MOUSE_FILTER_PASS
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Gilt.INK_SOFT, Gilt.LINE_SOFT.lerp(Gilt.LINE, 1.0 if _hover else 0.0), 3.0)
