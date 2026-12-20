class_name SeriesRows
extends VBoxContainer
## The two choices every panel that starts a series shares (Versus Bot, the lobby; host-game.png): Best of, one segment per
## length, and the player's own deck mode (Custom decks or Draft). It edits the shared SessionOptions. No deck mode is
## chosen as it opens, so the panel's start button waits for the player to pick one.

## Best of or the deck mode changed.
signal changed

## The gap between the fields of a panel with these rows.
const GAP := 22

var best_of: GiltSegments
var decks: DeckModePicker
var _series: Dictionary


## `keep_choice`: the deck mode chosen before stays (Try again after a series).
func _init(options: SessionOptions, keep_choice: bool = false) -> void:
	name = "SeriesRows"
	add_theme_constant_override("separation", GAP)
	_series = options.series
	if not (keep_choice and has_deck_mode(options)):
		_series["deck_mode"] = ""
	best_of = GiltSegments.new(SessionOptions.BEST_OF_CHOICES.map(func(n: int) -> String: return str(n)),
		maxi(0, SessionOptions.BEST_OF_CHOICES.find(int(_series["best_of"]))))
	best_of.name = "SeriesLength"
	for b in best_of.buttons:
		b.font_size = 17
		b.track = 1.0
		b.pad_x = 10.0
	best_of.chosen.connect(func(i: int) -> void:
		_series["best_of"] = SessionOptions.BEST_OF_CHOICES[i]
		changed.emit())
	add_child(MenuLeaf.field("Best of", best_of))
	decks = DeckModePicker.new(DeckModePicker.index_of(String(_series["deck_mode"])))
	decks.chosen.connect(func(i: int) -> void:
		_series["deck_mode"] = DeckModePicker.mode_of(i)
		changed.emit())
	add_child(MenuLeaf.field("Your deck", decks))


## True once the player has chosen a deck mode.
static func has_deck_mode(options: SessionOptions) -> bool:
	return String(options.series.get("deck_mode", "")) in Series.DECK_MODES


## Shows deck mode `mode` as the chosen one ("" none), without changing the options.
func show_decks(mode: String) -> void:
	decks.select(DeckModePicker.index_of(mode))


## Shows Best of `n` and locks it: the other lengths fade and nothing takes clicks. While it is not `known` yet (the host's
## lobby has not arrived) every length fades.
func lock_best_of(n: int, known: bool) -> void:
	var at := SessionOptions.BEST_OF_CHOICES.find(n)
	if at >= 0:
		best_of.select(at)
	for i in best_of.buttons.size():
		var b := best_of.buttons[i]
		b.disabled = not known or i != best_of.selected
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE


## Locks the deck mode (the chosen tile stays lit, the other fades) or frees it.
func lock_decks(locked: bool) -> void:
	for i in decks.buttons.size():
		var t := decks.buttons[i]
		t.disabled = locked
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
		t.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
		t.chosen = i == decks.selected
		t.modulate.a = 1.0 if (t.chosen or not locked) else 0.42
