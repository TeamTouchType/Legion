class_name GameKeyboard
extends RefCounted
## Keyboard fallback for the match. Accept (Space or Enter unless rebound, KeyBinds) answers my prompt (enter_prompt) or
## ends the phase, Cancel (Esc) skips (F11) or cancels, Tab / Shift+Tab walk your actionable cards (opening the card's
## action row) and the arrow keys + Accept choose an action.

## Game keys (these, Accept and Cancel: `takes`) are handled before GUI focus navigation, so a focused button can neither
## swallow Tab/arrows nor double-handle Accept (the board has its own keyboard scheme).
const GAME_KEYS := [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]

## The host screen this component works on.
var gs: GameScreen
## Keyboard-focused card (-1: none; the mouse takes over when it moves).
var kb_uid: int = -1
## Keyboard-focused action in its row.
var kb_idx: int = 0


func _init(screen: GameScreen) -> void:
	gs = screen


## Drops the keyboard's card: the mouse, a click or a screen over the board takes over.
func drop_focus() -> void:
	kb_uid = -1


## True for a key the match handles before the GUI: GAME_KEYS and the bound Accept and Cancel keys.
static func takes(e: InputEventKey) -> bool:
	return e.keycode in GAME_KEYS or KeyBinds.is_accept(e) or KeyBinds.is_cancel(e)


## Handles a key press; returns true when the key was used.
func handle_key(e: InputEventKey) -> bool:
	var k: int = e.keycode
	var overlays := gs.overlays
	var accept := KeyBinds.is_accept(e)
	if KeyBinds.is_cancel(e):
		if overlays.decks.bot_stage() and overlays.is_open() and not gs.menu.covers_board():
			overlays.decks.back_to_own()   # J24: Esc on "Choose the bot's deck" goes back to your own
			return true
		# F11: Esc skips a choice that offers Skip / No (and cancels one that can be cancelled).
		if not gs.selection.cancel(true) and not overlays.pause.is_open():
			if overlays.close_results():
				return true   # group M (owner, 11 Dec 2026): Esc closes the series result, as its round x
			gs.menu.toggle()   # nothing to close or cancel: Esc opens the game menu
		return true
	if gs.menu.nav_key(k, accept):   # the open in-game menu: Up / Down / Accept (owner, 9 Dec 2026)
		return true
	var view := gs.view
	var mv := gs.mv
	if overlays.deck_modal.is_open() or gs.menu.settings_popup.visible or overlays.pause.is_open() or view.is_empty():
		return false
	if accept and (EnterKey.top(gs.get_tree()) != null or gs.appendix.is_open()):
		return false   # owner, 14 Dec 2026 (#21): an open modal or series page answers Accept (EnterKey), not the board
	if view.get("stage", "") != "game":
		return false
	if mv.is_empty() or mv["winner"] != -1:
		return false
	var pd := gs.pending()
	if not pd.is_empty():
		if not pd["mine"]:
			return false
		if accept:
			enter_prompt(pd)
			return true   # the prompt owns Enter (it never ends the phase under a choice)
		return false
	if gs.hover_blocked() or mv.get("resolving", false):
		return false
	if gs.sacrifice.active:
		return _sacrifice_key(k, e.shift_pressed, accept)
	if k == KEY_TAB:
		cycle(-1 if e.shift_pressed else 1)
		return true
	var row := gs.action_row
	if kb_uid != -1 and row.stack != null:
		var acts := row.actions_for_card(kb_uid)
		if k == KEY_UP or k == KEY_LEFT or k == KEY_DOWN or k == KEY_RIGHT:
			var step := -1 if (k == KEY_UP or k == KEY_LEFT) else 1
			kb_idx = clampi(kb_idx + step, 0, maxi(acts.size() - 1, 0))
			row.rebuild()
			return true
		if accept:
			if kb_idx < acts.size() and acts[kb_idx]["ok"]:
				row.run_action(kb_uid, acts[kb_idx])
			return true
	if accept and mv["active"] == gs.me():
		for a in mv.get("actions", []):
			if a["t"] == "next_phase" and a["ok"]:
				gs.request_next_phase()
				return true
	return false


## Owner, 14 Dec 2026 (#10): "pressing enter should accept a prompt when it is shown in game". Enter answers my
## pending choice `pd`: a multi-choice's Confirm once it may be confirmed; a pick-one choice takes the option under the
## pointer (a highlighted card, zone or answer button), else its main answer (GamePromptBanner.enter_button: Yes, a
## lone Activate, Transform). Nothing else: a pick-one choice with nothing highlighted and no main answer waits.
## Returns true when it answered.
func enter_prompt(pd: Dictionary) -> bool:
	if gs.selection.answered():
		return false
	if int(pd.get("max", 1)) > 1:
		if MatchView.multi_pick_error(pd, gs.multi) != "":
			return false
		gs.selection.confirm_multi()
		return true
	var opt := gs.prompt.enter_option()
	if opt != -1:
		gs.selection.pick_option(opt)
		return true
	var b := gs.prompt.enter_button()
	if b != null:
		b.pressed.emit()
		return true
	return false


## L5 sacrifice mode's keys: Tab / Shift+Tab and the arrows walk the sacrificable units, Accept
## sacrifices the focused one (nothing without a focus: Accept never ends the phase from the
## mode). Esc is handled before (it ends the mode). Every other key is left alone.
func _sacrifice_key(k: int, shift: bool, accept: bool) -> bool:
	var sac := gs.sacrifice
	if k == KEY_TAB:
		sac.cycle(-1 if shift else 1)
		return true
	if k in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
		sac.cycle(-1 if (k == KEY_UP or k == KEY_LEFT) else 1)
		return true
	if accept:
		if sac.kb_uid != -1:
			sac.try_sacrifice(sac.kb_uid)
		else:
			Sfx.play("deny")
		return true
	return false


## Cards of yours that currently have at least one legal action (hand first, then the field).
func _kb_cards() -> Array:
	var out := []
	if gs.locked():
		return out
	var hand := gs.hand
	for uid in hand.order:
		if _has_ok_action(uid):
			var it: Dictionary = hand.items[uid]
			out.append(GameHoverController.make_item("h:%d" % uid, it["widget"], it["holder"], uid, "hand", true))
	var slots := gs.board.slots
	for zone in GameBoardView.ZONE_SLOTS:
		for slot in GameBoardView.ZONE_SLOTS[zone]:
			var key := GameBoardView.key(1, zone, slot)
			var sl: Dictionary = slots[key]
			var wd: CardWidget = sl["widget"]
			if wd.view.is_empty() or wd.view.get("hidden", false):
				continue
			var uid2: int = wd.view.get("uid", -1)
			if uid2 != -1 and _has_ok_action(uid2):
				out.append(GameHoverController.make_item(key, wd, sl["holder"], uid2, Zones.KIND[zone], true))
	return out


func _has_ok_action(uid: int) -> bool:
	# The card's row actions (J11: a sacrifice alone does not make a card Tab-selectable).
	return not gs.action_row.actions_for_card(uid).is_empty()


## Tab / Shift+Tab: click-select the next/previous card of yours that can act, opening its
## action row (keyboard equivalent of a click, F02-01).
func cycle(dir: int) -> void:
	var list := _kb_cards()
	if list.is_empty():
		return
	var cur := -1
	for i in list.size():
		if list[i]["uid"] == gs.selected_uid:
			cur = i
	var nxt := 0
	if cur == -1:
		nxt = 0 if dir > 0 else list.size() - 1
	else:
		nxt = wrapi(cur + dir, 0, list.size())
	var uid: int = list[nxt]["uid"]
	gs.selection.select(uid)
	kb_uid = uid
	kb_idx = 0
	gs.hover.sync_kept()
	gs.action_row.rebuild()
