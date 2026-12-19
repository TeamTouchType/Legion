class_name CampaignEventScreen
extends Control
## A campaign page over the dimmed map table: a ? room's result (owner, 8 Dec 2026: for now "Reward unlocked" and
## its gold; more kinds of room later) and the end of a run (Victory / Defeat). A gilt panel with the eyebrow, the
## title, the figures as icons and numbers (show, don't tell) and its buttons, centred: one (Continue), or at the end of
## a run Main menu and Save deck side by side with Try again under them (owner, 10 Dec 2026).

## The page's own button was pressed (Continue; Main menu at the end of a run).
signal done
## Try again was pressed (a Defeat page): a new run.
signal retry

const STAGE := Vector2(1600, 1000)
const PANEL := Vector2(620, 420)
## The end of a run's titles (won, lost).
const RUN_COMPLETE := "Run complete"
const RUN_OVER := "Run over"
## The buttons' least widths: one alone, or each of a pair; and the gap between a pair (ConfirmDialog's widths).
const BUTTON_W := 260.0
const BUTTON_W_PAIR := 220.0
## The height the second button row (Try again under Main menu and Save deck) adds to the panel (a button and the
## column's gap).
const SAVE_ROW_H := 70.0
const BUTTON_GAP := 20

var _eyebrow := ""
var _title := ""
var _figures: Array = []
var _button := ""
## Try again beside the button (a Defeat page).
var _can_retry := false
## The run's deck, offered as a custom deck by a Save deck button (run_over; [] for other pages).
var _save_cards: Array = []
var _icon := ""
var _icon_col := Gilt.GOLD_L
var stage: Control


## A ? room that paid `gold`.
static func reward_unlocked(gold: int) -> CampaignEventScreen:
	var s := CampaignEventScreen.new()
	s.name = "RewardUnlocked"
	s._eyebrow = "Unknown"
	s._title = "Reward unlocked"
	s._icon = "sparkles"
	s._icon_col = Color("c9a6f5")
	s._figures = [["coins", "+%d" % gold]]
	s._button = "Continue"
	return s


## The end of run `run`: won (the boss beaten) or lost. The page follows the game's own VICTORY / DEFEAT (and the
## post-game gems when the run earned any), so it does not say it a third time (design review 1, M11, 9 Dec 2026): the
## kicker CAMPAIGN, a calm title (RUN_OVER / RUN_COMPLETE), the outcome's icon, the floor reached and the gold. The
## seed lives in the map's menu only (m19).
static func run_over(run: CampaignRun) -> CampaignEventScreen:
	var s := CampaignEventScreen.new()
	var won := run.state == "won"
	s.name = "RunOver"
	s._eyebrow = "Campaign"
	s._title = RUN_COMPLETE if won else RUN_OVER
	s._icon = "trophy" if won else "skull"
	s._icon_col = Gilt.GOLD_L if won else Color("e0605a")
	# The floor reached: on a defeat the floor of the fight lost (owner, 9 Dec 2026, batch 4).
	s._figures = [["crown", "%d / %d" % [maxi(1, run.reached_floor()), run.floors()]], ["coins", GemBank.text(run.gold)]]
	s._button = "Main menu"
	s._can_retry = true
	s._save_cards = run.deck.duplicate()   # Save deck (owner, 9 Dec 2026, batch 4)   # owner, 9 Dec 2026, batch 4: Main menu and Try again on both pages
	return s


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("140f0b")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# The table and its dim cover the whole window (owner, 18 Dec 2026, #17: on the stage they left a border each side of
	# a wide window); the panel sits on the centred stage.
	var table := TextureRect.new()
	table.name = "Table"
	table.texture = load("res://assets/art/campaign/map_table.jpg")
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table.offset_left = -143
	table.offset_top = -47
	table.offset_bottom = 47
	table.modulate = Color(0.45, 0.42, 0.4)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)
	var dim := ColorRect.new()
	dim.color = Color(0.043, 0.035, 0.031, 0.55)
	dim.name = "Dim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var panel := GiltPanel.new(Vector4(40, 36, 40, 36), true)
	panel.name = "EventPanel"
	# Taller by the second button row on a run's end page.
	var psz := PANEL + (Vector2(0, SAVE_ROW_H) if not _save_cards.is_empty() else Vector2.ZERO)
	panel.position = ((STAGE - psz) / 2.0).floor()
	panel.size = psz
	stage.add_child(panel)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	var eb := Gilt.eyebrow(_eyebrow.to_upper(), 13, Gilt.GOLD, 5.0)
	eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(eb)
	var t := SeriesTitle.new(_title, 40, 6.0)
	t.name = "Title"
	v.add_child(t)
	var ic := Gilt.icon_rect(_icon, 52.0, _icon_col)
	ic.name = "Icon"
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var figs := HBoxContainer.new()
	figs.name = "Figures"
	figs.alignment = BoxContainer.ALIGNMENT_CENTER
	figs.add_theme_constant_override("separation", 30)
	for f in _figures:
		figs.add_child(MainMenu._run_stat(String(f[0]), String(f[1])))
	v.add_child(figs)
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", BUTTON_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	# The end of a run, won or lost (owner, 10 Dec 2026: "the main menu and save deck buttons should be side by side, and
	# try again should be at the bottom in the center"): Main menu (the Gilt secondary) and Save deck on one row, Try
	# again (the primary, the way on) alone under them. Any other page: its one button.
	var b := GiltButton.new(_button, "secondary" if _can_retry else "primary")
	b.name = "Continue"
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, BUTTON_W_PAIR if _can_retry else BUTTON_W)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(done.emit)
	row.add_child(b)
	# Owner, 14 Dec 2026 (#21): Enter presses the page's main button (Try again at the end of a run, else Continue).
	EnterKey.scope(self)
	if not _can_retry:
		EnterKey.flag(b)
	if not _save_cards.is_empty():
		var save := SaveDeckButton.new(_save_cards, "Campaign deck")
		save.custom_minimum_size.x = maxf(save.custom_minimum_size.x, BUTTON_W_PAIR)
		save.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(save)
	if _can_retry:
		var row2 := HBoxContainer.new()
		row2.name = "RetryRow"
		row2.alignment = BoxContainer.ALIGNMENT_CENTER
		row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row2)
		var again := GiltButton.new("Try again", "primary")
		again.name = "TryAgain"
		again.custom_minimum_size.x = maxf(again.custom_minimum_size.x, BUTTON_W_PAIR)
		again.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		again.set_meta(Sfx.BUTTON_META, "confirm")
		again.pressed.connect(retry.emit)
		row2.add_child(again)
		EnterKey.flag(again)
	resized.connect(_fit)
	_fit()
	if not UIStyle.reduce_motion:
		panel.modulate.a = 0.0
		panel.pivot_offset = PANEL / 2.0
		panel.scale = Vector2(0.94, 0.94)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(panel, "modulate:a", 1.0, 0.3)
		tw.tween_property(panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("reward_reveal")


func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()
