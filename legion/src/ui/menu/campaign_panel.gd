class_name CampaignPanel
extends MenuLeaf
## The Campaign page's panel. No run saved: "New campaign" with Options and Start run. A run saved: "Current campaign", its
## floor, HP and gold as icons and figures, and Abandon and Continue. The seed of the next run lives in the Options dialog
## (`seed_dialog`) only.

signal options_pressed
## Start run.
signal start_pressed
## Continue (the saved run).
signal continue_pressed
signal abandon_pressed

const SAVED_TITLE := "Current campaign"
const SAVED_RECT := Rect2(500, 330, 600, 220)
## How far right of its node-bound centre the pair of buttons sits: the primary's text and bright hairlines stop short of its
## node, so this centres what is seen of the pair on the panel.
const PAIR_NUDGE := 18.0


func _init() -> void:
	super()
	dress("campaign")
	body.add_theme_constant_override("separation", SeriesRows.GAP)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_nudge_buttons()
	var run := CampaignRun.saved_summary()
	if run.is_empty():
		_add_secondary("Options", "secondary", options_pressed.emit)
		_add_primary("StartRun", "Start run", start_pressed.emit)
	else:
		set_title(SAVED_TITLE)
		set_rect(SAVED_RECT)
		_add_figures(run)
		_add_secondary("Abandon", "danger", abandon_pressed.emit).set_meta(Sfx.FAMILY_META, "danger")
		_add_primary("Continue", "Continue", continue_pressed.emit)
	fit_content()


func _add_figures(run: Dictionary) -> void:
	var well := HBoxContainer.new()
	well.name = "SavedRun"
	well.alignment = BoxContainer.ALIGNMENT_CENTER
	well.add_theme_constant_override("separation", 36)
	for f in [["Floor", "crown", "%d / %d" % [int(run["floor"]), int(run["floors"])]],
			["HP", "heart", "%d / %d" % [int(run["hp"]), int(run["max_hp"])]], ["Gold", "coins", GemBank.text(int(run["gold"]))]]:
		var stat := RunStat.make(f[1], f[2])
		stat.name = f[0]
		well.add_child(stat)
	body.add_child(well)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 2)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(gap)


## A fixed lead-in before the centred pair moves it PAIR_NUDGE right (the footer's separation counts in it).
func _nudge_buttons() -> void:
	var lead := Control.new()
	lead.name = "Nudge"
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.custom_minimum_size.x = maxf(0.0, PAIR_NUDGE * 2.0 - float(footer.get_theme_constant("separation")))
	footer.add_child(lead)


func _add_secondary(text: String, kind: String, fn: Callable) -> GiltButton:
	var b := GiltButton.new(text, kind)
	b.name = text
	b.custom_minimum_size = Vector2(170, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(fn)
	footer.add_child(b)
	return b


func _add_primary(node_name: String, text: String, fn: Callable) -> void:
	var b := GiltButton.new(text, "primary")
	b.name = node_name
	EnterKey.flag(b)
	b.custom_minimum_size = Vector2(220, START_SIZE.y)
	b.set_meta(Sfx.FAMILY_META, "primary")
	b.pressed.connect(fn)
	footer.add_child(b)


## The Options dialog: the seed code of the next new run, starting from `code` ("" = random), handed to `on_change` as it is
## typed (Done, Enter, Esc and the close button all keep it). The same seed gives the same map, rooms and offers, so players
## can share a run. Its field is named "Seed".
static func seed_dialog(code: String, on_change: Callable) -> GiltModal:
	var m := GiltModal.new("", "Options", Vector2(460, 240), true)
	m.name = "CampaignOptions"
	m.scrim_closes = true
	var seed_field := GiltField.new("Random", "shuffle", 300.0)
	seed_field.name = "Seed"
	seed_field.max_length = 12
	seed_field.set_value(CampaignRun.pretty_code(code))
	seed_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.body.add_child(MenuLeaf.field("Seed", seed_field))
	seed_field.text_changed.connect(func(t: String) -> void: on_change.call(CampaignRun.normalise_code(t)))
	seed_field.text_submitted.connect(func(_t): m.close())
	var done := GiltButton.new("Done", "primary")
	done.name = "Done"
	EnterKey.flag(done)
	done.custom_minimum_size = Vector2(160, 48)
	done.set_meta(Sfx.FAMILY_META, "primary")
	done.pressed.connect(m.close)
	m.footer.add_child(done)
	m.panel_size.y = ceilf(m.panel.get_combined_minimum_size().y)
	return m
