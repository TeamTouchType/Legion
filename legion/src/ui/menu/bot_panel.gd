class_name BotPanel
extends MenuLeaf
## Versus Bot's panel "New series": Best of, the bot's difficulty and the deck mode, the two seats, "Choose the bot's deck" and Start duel. Start
## waits for a deck mode; the panel fits its content, so it closes up when the bot's deck check hides.

## Start duel.
signal start_pressed

const START_TEXT := "Start duel"
## The no-gems warning beside "Choose the bot's deck".
const NO_GEMS_ICON := "triangle-alert"
const NO_GEMS_COLOR := Color("f09a6a")

## The Expert bot plays with open cards: its segment wears an eye and says so on hover.
const OPEN_CARDS_LEVEL := "expert"
const OPEN_CARDS_ICON := "eye"
const OPEN_CARDS_TIP := "Sees your cards"

var rows: SeriesRows
## The difficulty, one segment per BotWeights.LEVELS.
var levels: GiltSegments


func _init(options: SessionOptions, keep_choice: bool = false) -> void:
	super()
	dress("bot")
	body.add_theme_constant_override("separation", SeriesRows.GAP)
	rows = SeriesRows.new(options, keep_choice)
	body.add_child(rows)
	_add_level_row(options)
	body.add_child(GiltSeat.pair(GiltSeat.yours(), GiltSeat.new("Bot", "", null, "swords")))
	_add_bot_deck_row(options)
	var start := add_start(START_TEXT, start_pressed.emit)
	var sync := func() -> void: start.disabled = not SeriesRows.has_deck_mode(options)
	rows.changed.connect(sync)
	sync.call()
	fit_content()


## The "Difficulty" row, under Best of; the choice is remembered (SessionOptions.set_bot_level).
func _add_level_row(options: SessionOptions) -> void:
	levels = GiltSegments.new(BotWeights.LEVELS.map(func(l: String) -> String: return l.capitalize()),
		BotWeights.LEVELS.find(options.bot_level))
	levels.name = "BotLevel"
	var open_cards := levels.buttons[BotWeights.LEVELS.find(OPEN_CARDS_LEVEL)]
	open_cards.icon_name = OPEN_CARDS_ICON
	open_cards.tooltip_text = OPEN_CARDS_TIP
	levels.chosen.connect(func(i: int) -> void: options.set_bot_level(BotWeights.LEVELS[i]))
	var field := MenuLeaf.field("Difficulty", levels)
	rows.add_child(field)
	rows.move_child(field, 1)


## The "Choose the bot's deck" check, shown while Custom decks is chosen (a draft has no deck to choose) and remembered
## (SessionOptions). While it is on, the row also says in ember that the duel pays no gems and no card progress
## (SeriesGems.pays_view, StatsObserver.counts_mastery).
func _add_bot_deck_row(options: SessionOptions) -> void:
	var row := HBoxContainer.new()
	row.name = "BotDeckRow"
	row.add_theme_constant_override("separation", 18)
	var warn := _no_gems_warning()
	var show_warning := func(on: bool, animate: bool) -> void:
		warn.visible = on
		warn.modulate.a = 1.0
		if on and animate:
			warn.modulate.a = 0.0
			UIStyle.fade(warn, 1.0, 0.2)
	var check := GiltCheck.new("Choose the bot's deck", options.choose_bot_deck)
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	SettingsForm.toggle_sound(check)
	check.toggled.connect(func(on: bool) -> void:
		options.set_choose_bot_deck(on)
		show_warning.call(on, true))
	check.name = "ChooseBotDeck"
	check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(check)
	row.add_child(warn)
	show_warning.call(options.choose_bot_deck, false)
	var sync := func() -> void:
		check.visible = String(options.series["deck_mode"]) == "starter"
		row.visible = check.visible
	rows.changed.connect(sync)
	sync.call()
	body.add_child(row)
	check.visibility_changed.connect(func(): fit_content.call_deferred())


static func _no_gems_warning() -> HBoxContainer:
	var warn := HBoxContainer.new()
	warn.name = "NoGemsWarning"
	warn.add_theme_constant_override("separation", 8)
	warn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn.alignment = BoxContainer.ALIGNMENT_END
	var icon := Gilt.icon_rect(NO_GEMS_ICON, 16.0, NO_GEMS_COLOR)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn.add_child(icon)
	var text := Gilt.eyebrow(SeriesGems.NO_GEMS_WARNING, 16, NO_GEMS_COLOR, 0.5)
	text.name = "Text"
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn.add_child(text)
	return warn
