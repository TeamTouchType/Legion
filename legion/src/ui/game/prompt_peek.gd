class_name PromptPeek
extends RefCounted
## Pointing at a card of the prompt pane (its source card, a choice tile, a list card) shows that card in the right
## pane's Card details. It outranks the selected card while hovered (the acting card stays selected through its own
## prompt and would otherwise hold the panel); the selection, or an open log card, comes back when the hover ends.

var _gs: GameScreen
var _on := false
var _card: CardWidget = null
## The selection and log card the peek stands in for.
var _was_selected: int = -1
var _was_log: Dictionary = {}


func _init(screen: GameScreen) -> void:
	_gs = screen


## Shows card `w` of the pane (`on`), or ends its peek. An open pile list keeps the panel, and a hidden card shows
## nothing.
func peek(w: CardWidget, on: bool) -> void:
	if _gs == null or _gs.details == null:
		return
	if not on:
		if _on and w == _card:
			end()
		return
	if not is_instance_valid(w) or not PromptRules.can_peek(w.view) or _gs.piles.is_open():
		return
	if not _on:
		_on = true
		_was_selected = _gs.selected_uid
		_was_log = _gs.details.log_card
	_card = w
	_gs.selected_uid = -1
	_gs.details.log_card = w.view.duplicate()
	_gs.details.render()


## Ends the peek: the selected card (when still in play) or the log card shows again.
func end() -> void:
	if not _on:
		return
	_on = false
	_card = null
	if _gs.selected_uid == -1 and _was_selected != -1 and not _gs.details.find_card(_was_selected).is_empty():
		_gs.selected_uid = _was_selected
	_gs.details.log_card = _was_log
	_was_selected = -1
	_was_log = {}
	_gs.details.render()


## True while a pane card's details show.
func active() -> bool:
	return _on


## The pane card hovered right now (its details show), or null.
func card() -> CardWidget:
	return _card if _on and is_instance_valid(_card) else null


## A card of `panel` rebuilt under a still pointer (a pick in a multi-choice builds the pane again) takes the peek over,
## so the right pane keeps showing it; a peek whose card is gone ends.
func retake(panel: Control) -> void:
	if not is_instance_valid(_gs) or not _gs.is_inside_tree() or not panel.visible:
		return
	if _on and is_instance_valid(_card) and _card.is_inside_tree():
		return
	var mouse := panel.get_global_mouse_position()
	for w in panel.find_children("*", "CardWidget", true, false):
		var cw := w as CardWidget
		if cw.is_visible_in_tree() and cw.get_global_rect().has_point(mouse) and PromptRules.can_peek(cw.view):
			peek(cw, true)
			return
	end()
