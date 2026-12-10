class_name DeckTile
extends DeckListTile
## One deck of "Choose your deck" before a game (B33, owner 7 Dec 2026): exactly the Decks page's tile
## (DeckListTile: the showcase card's art, the name, a line of the description, Main / Extra counts with the
## record or why the deck cannot be played) plus a footer with View full list. Click the tile to choose it
## (`picked`; the chosen tile has the pale gold line and glow, its name in gold), double-click it to confirm
## (`chosen`, as READY). A deck that cannot be used (`blocked`: an invalid saved deck, the reason in its counts
## line) or that another locked-in deck excludes (`locked`) is veiled and cannot be chosen.
## B32: the cover art comes from DeckFacts.showcase, which falls back to a Basic unit, so a deck of Basic units
## only (8 Basic Mages) has its preview too.
##
## Signals: `picked` (this deck becomes the selection), `chosen` (the choice is confirmed: a double click),
## `list_requested` (View full list).

signal chosen
signal picked
signal list_requested

## Height of the View full list footer under the deck list tile.
const FOOT_H := 46.0

## Another deck is locked in: this one cannot be chosen.
var locked: bool = false:
	set(v):
		locked = v
		_sync()
## Why the deck cannot be used ("" when it can).
var blocked := ""
## The deck's name.
var title := ""
var list_button: GiltButton


## `d`: {name, cards (ids), description, structure}; `st`: its record (DeckFacts.by_deck); `p_blocked`: why it
## cannot be used ("" when it can).
func _init(d: Dictionary = {}, st: Dictionary = {}, p_blocked: String = "") -> void:
	super(d, st)
	title = String(d.get("name", ""))
	blocked = p_blocked
	tooltip_text = p_blocked   # why the deck cannot be chosen (its counts line says it short: "3 missing")
	foot_h = FOOT_H
	var foot := CenterContainer.new()
	foot.name = "Foot"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.anchor_top = 1.0
	foot.anchor_right = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_top = -FOOT_H
	add_child(foot)
	list_button = GiltButton.new("View full list", "ghost", "list", 14)
	list_button.name = "ViewFullList"
	list_button.height = 34.0
	list_button.pressed.connect(func(): list_requested.emit())
	foot.add_child(list_button)
	pressed.connect(_on_pressed)
	double_clicked.connect(func():
		if can_choose():
			chosen.emit())
	_sync()


## True when this deck can be chosen here (not blocked, not excluded by a locked-in deck).
func can_choose() -> bool:
	return blocked == "" and not locked


## Kept for older callers: the full list is the View full list modal.
func set_open(_v: bool) -> void:
	pass


func _on_pressed() -> void:
	if can_choose() and not selected:
		picked.emit()


func _sync() -> void:
	dimmed = not can_choose()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_choose() else Control.CURSOR_ARROW
