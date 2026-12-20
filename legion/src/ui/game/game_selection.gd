class_name GameSelection
extends RefCounted
## Clicks and my pending choice: maps cards / zones to prompt options, picks and confirms
## them, click-selects cards (F02-01) and cancels (Esc / right-click).

## Prompt kinds answered by picking cards/zones directly (board, hand or the pile tray) with
## the context banner (F02-07 / F02-10); others (responses, ordering, yes/no) use the banner list.
const PICK_KINDS := ["select", "attack_target", "slot"]
## Prompt zones that mean one of my unit zones.
const UNIT_ZONES := ["unit", "adjacent", "column", "orig", "beside"]

## The host screen this component works on.
var gs: GameScreen


## b #25: the card the last left press selected or deselected (-1: that press did something else).
var _last_press_uid: int = -1


func _init(screen: GameScreen) -> void:
	gs = screen


## Board zone a prompt "slot" option's zone refers to.
static func mapped_zone(oz: String) -> String:
	return "unit" if oz in UNIT_ZONES else oz


## True while one of my choices is answered by picking cards or zones directly (board, Hand or
## the pile tray) under the context banner, instead of from a list.
func board_targeting() -> bool:
	var pd := gs.pending()
	if pd.is_empty() or not pd["mine"] or not (String(pd["kind"]) in PICK_KINDS):
		return false
	for o in pd["options"]:
		if o.has("ref") or o.has("slot") or o.has("card"):
			return true
	return false


## Owner, 18 Dec 2026 (#10): "clicking on the card on the field should not count as activating it, only clicking inside the
## prompt accepts the response". True for a choice `pd` answered only in its prompt: a Trap response, and a reacting
## effect's Yes / No or order. The cards it names are then ordinary cards on the Field and in the Hand (a click selects
## them, nothing is drawn as a target). A reaction's pick of a target is still made on the board.
static func answered_in_prompt(pd: Dictionary) -> bool:
	var kind := String(pd.get("kind", ""))
	return kind == "trap_response" or (bool(pd.get("reaction", false)) and kind in ["confirm", "order"])


## Card options that are neither on the board nor in my Hand: shown in the pile tray (F02-10).
func tray_options(pd: Dictionary) -> Array:
	var items := gs.hand.items
	# F08: an exact-total material choice offers no 0-cost material and none costing more than the total.
	return pd.get("options", []).filter(func(o): return o.has("card") and not o.has("ref") and not items.has(int(o["card"].get("uid", -1))) \
		and PromptRules.payable_option(pd, o))


## My pending option for player p's zone slot, or -1.
func option_for_ref(p: int, zone: String, slot: int) -> int:
	var pd := gs.pending()
	if pd.is_empty() or not pd["mine"] or answered_in_prompt(pd):
		return -1
	for o in pd["options"]:
		if o.has("ref") and o["ref"]["p"] == p and o["ref"]["zone"] == zone and o["ref"]["slot"] == slot:
			return o["i"]
		if o.has("slot") and p == gs.me() and not o.has("ref"):
			if mapped_zone(o.get("zone", "")) == zone and o["slot"] == slot and pd["kind"] == "slot":
				return o["i"]
	return -1


## My pending option for a card by uid, or -1.
func option_for_uid(uid: int) -> int:
	var pd := gs.pending()
	if pd.is_empty() or not pd["mine"] or answered_in_prompt(pd):
		return -1
	for o in pd["options"]:
		if o.has("card") and o["card"].get("uid", -1) == uid:
			return o["i"]
	return -1


## 1-based pick order of a prompt option in an ordered multi-selection, else 0.
func order_no(opt: int) -> int:
	var pd := gs.pending()
	if opt == -1 or pd.is_empty() or int(pd.get("max", 1)) <= 1:
		return 0
	return gs.multi.find(opt) + 1


## Left click: answers my pending choice when the card/zone is one of its options; otherwise
## click-selects the card (F02-01) — details pinned, and for my own card while nothing is
## pending, its legal action buttons. Clicking the selected card again deselects it.
## D4 (owner, 7 Dec 2026): a click on the field, left or right, never cancels or declines my pending
## choice (an empty zone, the bare table, a card that answers nothing); only Esc and Cancel do.
func on_widget_pressed(w: CardWidget) -> void:
	_last_press_uid = -1
	if gs.game_ending():
		return   # J9: the kill was made; no further action, selection or skip
	if gs.sacrifice.on_widget(w):
		return   # L5: in sacrifice mode a click sacrifices a glowing unit and does nothing else
	var opt := -1
	var slots := gs.board.slots
	for k in slots.keys():
		if slots[k]["widget"] == w or slots[k]["bg"] == w:
			var parts: PackedStringArray = (k as String).split(":")
			var pidx := gs.me() if int(parts[0]) == 1 else 1 - gs.me()
			opt = option_for_ref(pidx, parts[1], int(parts[2]))
			break
	if opt == -1 and not w.view.is_empty():
		opt = option_for_uid(w.view.get("uid", -2))
	if opt != -1:
		pick_option(opt)
		return
	if w.view.is_empty():
		# P batch B5 (owner, 18 Nov): an empty zone (or the zone around a card) that answers nothing
		# is bare table: the click clears the selection and the passive pile list, as GameScreen's.
		gs.details.dismiss_passive()
		if gs.pending().is_empty() or not gs.pending().get("mine", false):
			deselect()
		return
	if w.view.get("hidden", false) or not w.view.has("uid"):
		if w.view.get("hidden", false):
			deselect()          # face-down/hidden cards are never selectable or inspectable
		return
	var uid: int = w.view["uid"]
	_last_press_uid = uid
	if uid == gs.selected_uid and gs.row_open:
		deselect()
		if not _choice_pending():
			Sfx.play("cancel")   # D4: with my choice up, the cancel cue would read as the choice cancelled
		return
	select(uid)


## Owner, 10 Dec 2026 (b #25): the second press of a double click on a card (CardWidget.double_pressed, sent instead of
## a second `pressed`, so the selection is never toggled back). A Unit or a Spell in the Hand plays its Summon Attack or
## Cast (#7, owner 14 Dec 2026: hand_play_action; refused with the deny cue when not legal now). Any other card: when
## its action row holds exactly one action and it can be used, that action runs; with several (or none) nothing
## happens. Only on the card the first press selected or deselected: a press that answered a choice, or one on another
## card, makes it nothing.
func on_widget_double(w: CardWidget) -> void:
	if gs.game_ending() or (gs.sacrifice != null and gs.sacrifice.is_active()):
		return
	if w.view.is_empty() or w.view.get("hidden", false) or not w.view.has("uid"):
		return
	var uid := int(w.view["uid"])
	if uid != _last_press_uid:
		return
	_last_press_uid = -1
	var play := hand_play_action(uid)
	if not play.is_empty():
		gs.action_row.run_action(uid, play)   # an illegal one is refused there with the deny cue, as the button's
		return
	var act := single_action(uid)
	if not act.is_empty():
		gs.action_row.run_action(uid, act)


## Owner, 14 Dec 2026 (#7): "Double click on a unit in hand should summon attack, and on a spell should cast". The action
## a double click plays for hand card `uid`: a Unit's Summon Attack, a Spell's Cast, as the authority lists it (with its
## ok and reason) or, when it is not offered at all (not my move), a refused stand-in; {} for any other card (a Trap or
## a Power in the Hand keeps b #25's rule: its one action). Owner, 18 Dec 2026 (#15): a Spell that cannot be cast but can
## be Set is Set.
func hand_play_action(uid: int) -> Dictionary:
	if not gs.hand.items.has(uid):
		return {}
	var w: CardWidget = gs.hand.items[uid]["widget"]
	var cat := String(w.view.get("category", "")) if w != null else ""
	var want := {}
	if cat == "spell":
		want = {"t": "cast", "uid": uid}
	elif cat != "" and CardDB.is_unit_category(cat):
		want = {"t": "summon", "uid": uid, "stance": "atk"}
	else:
		return {}
	var set_act := {}
	if cat == "spell":
		for a in gs.mv.get("actions", []):
			if int(a.get("uid", -1)) == uid and String(a["t"]) == "set" and bool(a.get("ok", false)):
				set_act = a
	for a in gs.mv.get("actions", []):
		if int(a.get("uid", -1)) != uid or String(a["t"]) != String(want["t"]):
			continue
		if not set_act.is_empty() and not bool(a.get("ok", false)):
			return set_act
		for v in GameActionRow.stance_variants(a, gs.view.has("tutorial")):
			if String(v.get("stance", "")) == String(want.get("stance", "")):
				return v
	if not set_act.is_empty():
		return set_act
	want["ok"] = false
	return want


## The one usable action of card `uid`'s action row, or {} when it has none or several (b #25).
func single_action(uid: int) -> Dictionary:
	var acts := gs.action_row.actions_for_card(uid)
	if acts.size() != 1 or not bool(acts[0].get("ok", false)):
		return {}
	return acts[0]


## D4: true while a choice of mine is waiting for my answer.
func _choice_pending() -> bool:
	var pd := gs.pending()
	return not pd.is_empty() and bool(pd.get("mine", false))


## Right click on a card opens the read-only inspection (F03-01); it never selects, targets,
## plays or cancels. A hidden/face-down card does nothing; an empty zone is empty space and
## closes / clears like Esc, but keeps my pending choice (D4).
func on_widget_right(w: CardWidget) -> void:
	if gs.game_ending():
		return
	if gs.inspect.inspect_widget(w):
		return
	if w.view.get("hidden", false):
		return
	cancel(false, true)


## Click-selects a visible card: details pinned; the action row opens for my own card.
func select(uid: int) -> void:
	# Selecting a card on the field or in the hand replaces the pile list / log card with its details.
	gs.details.log_card = {}
	gs.piles.close_if_open()
	var prev := gs.selected_uid
	gs.selected_uid = uid
	gs.row_open = true
	gs.keyboard.drop_focus()
	Sfx.play("select")
	_restyle_selection(prev)
	gs.board.render()
	gs.details.render()
	gs.action_row.rebuild()


## L21 (owner feedback 2026-11-05): a click on one of my piles opens (or closes) its list in the
## details panel. Only one thing is selected at a time, so a click-selected card on the field or in
## the Hand is deselected first (its ring, lift and action row go); the pile then shows as selected.
func open_pile(zone: String) -> void:
	if gs.game_ending():
		return
	deselect()
	gs.piles.open(zone)


## Clears the click-selection (and its action row).
func deselect() -> void:
	if gs.selected_uid == -1 and not gs.row_open:
		return
	var prev := gs.selected_uid
	gs.selected_uid = -1
	gs.row_open = false
	_restyle_selection(prev)
	gs.board.render()
	gs.details.render()
	gs.action_row.clear()


## Selected hand cards stay lifted while their action row is open (GameHoverController.sync_kept); the previous one
## drops (unless the pointer is on it).
func _restyle_selection(prev: int) -> void:
	var hover := gs.hover
	if prev != -1 and prev != gs.selected_uid:
		var pit := item_for_uid(prev)
		if not pit.is_empty() and not (not hover.hv.is_empty() and hover.hv.get("uid", -9) == prev):
			hover.unlift(pit)
	hover.sync_kept()


## Hover-style item {key, w, holder, uid, kind, own} for a visible card by uid, or {}.
func item_for_uid(uid: int) -> Dictionary:
	if uid == -1:
		return {}
	var items := gs.hand.items
	if items.has(uid):
		var hi: Dictionary = items[uid]
		return GameHoverController.make_item("h:%d" % uid, hi["widget"], hi["holder"], uid, "hand", true)
	var slots := gs.board.slots
	for k in slots.keys():
		var sl: Dictionary = slots[k]
		var wd: CardWidget = sl["widget"]
		if wd.visible and not wd.view.is_empty() and not wd.view.get("hidden", false) and wd.view.get("uid", -9) == uid:
			return GameHoverController.make_item(k, wd, sl["holder"], uid, Zones.KIND[sl["zone"]], (k as String).begins_with("1:"))
	return {}


## L7 (owner feedback 2026-11-05): the choice I last answered, {id: its pending id, view: the view
## shown when the answer was sent}; {} when none is outstanding.
var _answered: Dictionary = {}


## L7: true while the choice shown is one I have already answered: its reply has not arrived yet
## (online), or a Spell/Trap spotlight still holds the board as it was before the answer. The
## targeting arrow, the combat preview and further picks stay off meanwhile. A reply that still
## shows the same choice (the answer was refused) ends it, so the choice can be answered again.
func answered() -> bool:
	if _answered.is_empty():
		return false
	var pd := gs.pending()
	if pd.is_empty() or not pd.get("mine", false) or int(pd.get("id", -1)) != int(_answered["id"]):
		_answered = {}
		return false
	if is_same(gs.view, _answered["view"]):
		return true            # no reply yet
	# A newer view arrived: only a held spotlight (the board still shows the old state) keeps it.
	if not is_same(gs.mv, gs.view.get("match")):
		return true
	_answered = {}
	return false


## L7: marks my pending choice `pd` answered and hides the targeting arrow at once, before the
## answer is sent (a local host replies, and its effects start, inside the send).
func _answering(pd: Dictionary) -> void:
	_answered = {"id": int(pd.get("id", -1)), "view": gs.view}
	gs.targeting.hide_arrow()


## Picks option `i` of my choice `id`, for a pick that is made a moment after it was decided: when another choice has
## taken its place meanwhile, nothing is answered.
func pick_option_of(id: int, i: int) -> void:
	if int(gs.pending().get("id", -1)) == id:
		pick_option(i)


## Picks option i of my choice: toggles it in a multi-selection, else answers at once.
func pick_option(i: int) -> void:
	var pd := gs.pending()
	if pd.is_empty() or not pd.get("mine", false) or answered():
		return                 # L7: already answered (a double click while the reply is on its way)
	if pd["max"] > 1:
		# F08: never silently overpay an exact total; an unofferable option cannot be picked either.
		if not (i in gs.multi) and bool(pd.get("total_exact", false)):
			var o: Dictionary = {}
			for oo in pd.get("options", []):
				if int(oo["i"]) == i:
					o = oo
			if o.is_empty() or not PromptRules.payable_option(pd, o) or PromptRules.would_overpay(pd, gs.multi, i):
				Sfx.play("deny")
				# G09: over the material that was refused.
				gs.notices.show_toast("Cannot overpay", UIStyle.BAD, 2.0, {"uid": int(o.get("card", {}).get("uid", -1))} if not o.is_empty() else {})
				return
		if i in gs.multi:
			gs.multi.erase(i)
			Sfx.play("cancel")
		else:
			gs.multi.append(i)
			Sfx.play("select")
		gs.render_all()
		return
	# L7: a card or zone picked on the board locks in (target_lock); a banner answer confirms.
	var on_board := board_targeting() and _is_board_option(pd, i)
	_answering(pd)
	Sfx.play(GameSelection.pick_sound(pd, on_board))
	gs.send({"t": "choose", "id": pd["id"], "indices": [i]})


## L1: the sound of answering choice `pd` with one option: a zone to place a card in sets a token on
## the board (zone_pick), any other board pick locks in (target_lock), a banner answer confirms.
static func pick_sound(pd: Dictionary, on_board: bool) -> String:
	if not on_board:
		return "confirm"
	return "zone_pick" if String(pd.get("kind", "")) == "slot" else "target_lock"


## True when option i of choice `pd` is a card or zone (picked on the board, in the Hand or the tray).
static func _is_board_option(pd: Dictionary, i: int) -> bool:
	for o in pd.get("options", []):
		if int(o["i"]) == i:
			return o.has("ref") or o.has("slot") or o.has("card")
	return false


## Sends the multi-selection once it has at least the minimum number of picks.
func confirm_multi() -> void:
	var pd := gs.pending()
	if pd.is_empty() or answered() or MatchView.multi_pick_error(pd, gs.multi) != "":   # F03-04 exact totals
		return
	_answering(pd)             # L7: the arrow goes with the final pick
	Sfx.play("confirm")
	var picks := gs.multi.duplicate()
	gs.multi = []
	gs.send({"t": "choose", "id": pd["id"], "indices": picks})


## F11 (owner, 7 Dec 2026): the option Esc answers my choice `pd` with: its declining answer (Skip,
## No, Pass), the plain one when there are several (Skip, not "Skip for the rest of this turn"), or
## -1 when the choice cannot be declined.
static func skip_option(pd: Dictionary) -> int:
	if pd.is_empty() or not bool(pd.get("mine", false)):
		return -1
	var best := -1
	for o in pd.get("options", []):
		var label := String(o.get("label", ""))
		if not PromptRules.is_decline(label) or o.has("card") or o.has("ref") or o.has("slot"):
			continue
		if label == EffectEngine.TRAP_PASS_TURN:
			continue
		if best == -1 or label in PromptRules.DECLINE_LABELS:
			best = int(o["i"])
			if label in PromptRules.DECLINE_LABELS:
				break
	return best


## What Esc and a right-click close before they touch the choice or the selection, the topmost first: [close it, true when
## it was open; whether closing it plays the "back" cue (the others close with their own sound)]. A new panel over the
## match adds its line here.
func _layers() -> Array:
	return [
		[gs.inspect.close_top, true],
		[gs.prompt.well.close_options, true],      # the big list of the choice's cards; the choice itself stays
		[gs.fusion.close, true],
		[gs.leave.close_dialog, true],
		[gs.menu.close_menu, false],               # a menu already closing lets the key through: a second Esc reopens it
		[gs.overlays.deck_modal.close, true],
		[_close_pile, true],
		[gs.menu.close_settings, false],
		[gs.spectate.close_list, false],
		[_end_sacrifice, false],
	]


## The pile list; it stays while a choice is pending.
func _close_pile() -> bool:
	return gs.pending().is_empty() and gs.piles.close_if_open()


func _end_sacrifice() -> bool:
	if not gs.sacrifice.active:
		return false
	gs.sacrifice.stop()
	gs.hover.clear()
	return true


## Esc / right-click: close popups, cancel a cancellable prompt, otherwise unpin and clear the
## hover. Returns true when it closed or cancelled something. `skip` (F11, Esc): a choice that can be
## declined (Skip, No, Pass) is answered with that, rather than cancelled. `keep_choice` (D4, a
## right-click on the field): popups still close and the selection clears, but my pending choice stays.
func cancel(skip: bool = false, keep_choice: bool = false) -> bool:
	for layer in _layers():
		if (layer[0] as Callable).call():
			if layer[1]:
				Sfx.play("back")
			return true
	var did := false
	var pd := gs.pending()
	if keep_choice and _choice_pending():
		pd = {}
	var skip_i := skip_option(pd) if skip else -1
	if skip_i != -1 and not answered() and int(pd.get("max", 1)) <= 1:
		gs.multi = []
		pick_option(skip_i)    # F11: Esc skips the effect (the Skip button's own answer and sound)
		did = true
	elif not pd.is_empty() and pd["mine"] and pd["cancellable"] and not answered():
		gs.multi = []
		_answering(pd)         # L7: the arrow goes at once
		Sfx.play("cancel")
		gs.send({"t": "cancel", "id": pd["id"]})
		did = true
	elif gs.selected_uid != -1 or gs.row_open:
		deselect()
		did = true
	gs.hover.clear()
	return did
