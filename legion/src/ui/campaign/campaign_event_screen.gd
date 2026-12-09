class_name CampaignEventScreen
extends Control
## A campaign page over the dimmed map table: a ? room's result (owner, 8 Dec 2026: for now "Reward unlocked" and
## its gold; more kinds of room later) and the end of a run (Victory / Defeat). A gilt panel with the eyebrow, the
## title, the figures as icons and numbers (show, don't tell) and one button.

## The button was pressed.
signal done

const STAGE := Vector2(1600, 1000)
const PANEL := Vector2(620, 420)

var _eyebrow := ""
var _title := ""
var _figures: Array = []
var _button := ""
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


## The end of run `run`: won (the boss beaten) or lost.
static func run_over(run: CampaignRun) -> CampaignEventScreen:
	var s := CampaignEventScreen.new()
	var won := run.state == "won"
	s.name = "RunOver"
	s._eyebrow = "Campaign"
	s._title = "Victory" if won else "Defeat"
	s._icon = "trophy" if won else "skull"
	s._icon_col = Gilt.GOLD_L if won else Color("e0605a")
	s._figures = [["crown", "%d / %d" % [mini(run.floor_no(), run.floors()), run.floors()]], ["coins", str(run.gold)],
		["shuffle", CampaignRun.pretty_code(run.seed_code)]]
	s._button = "Main menu"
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
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	add_child(stage)
	var table := TextureRect.new()
	table.texture = load("res://assets/art/campaign/map_table.jpg")
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.position = Vector2(-143, -47)
	table.size = Vector2(1743, 1094)
	table.modulate = Color(0.45, 0.42, 0.4)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(table)
	var dim := ColorRect.new()
	dim.color = Color(0.043, 0.035, 0.031, 0.55)
	dim.size = STAGE
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(dim)
	var panel := GiltPanel.new(Vector4(40, 36, 40, 36), true)
	panel.name = "EventPanel"
	panel.position = (STAGE - PANEL) / 2.0
	panel.size = PANEL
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
	var b := GiltButton.new(_button, "primary")
	b.name = "Continue"
	b.custom_minimum_size = Vector2(260, 54)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(done.emit)
	v.add_child(b)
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
