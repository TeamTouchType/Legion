class_name TutorialTargets
extends RefCounted
## Where on the match screen the tutorial's current step points: its focus list, or for a "do" step the expected card,
## then its action button, the phase button or the choice's option. All rects are global; one without area is not on
## screen.

## The guided screen and the tutorial's authority.
var gs: GameScreen
var host: TutorialHost


func _init(screen: GameScreen, tutorial_host: TutorialHost) -> void:
	gs = screen
	host = tutorial_host


## Screen rects the current step highlights: its focus list, or for a `do` step the expected
## card, its action button once the card is selected, the phase button or the expected option.
func rects() -> Array:
	var st := host.current_step()
	if st.is_empty() or gs.mv.is_empty():
		return []
	var out := []
	for f in st.get("focus", []):
		out.append(_focus_rect(f))
	if st.get("kind", "") == "do" and out.is_empty():
		var multi := _multi_rects(st.get("expect", []))
		if not multi.is_empty():
			return multi.filter(func(r): return (r as Rect2).has_area())
		for pat in st.get("expect", []):
			out.append(_expect_rect(pat))
			if String(pat.get("t", "")) == "choose":
				# A card option that also has a banner button (e.g. "Activate <Trap>"): ring both,
				# the button first (it carries the arrow).
				var b := _option_button_rect(TutorialScript.option_index(host.game(), host.keys, pat.get("opt", {})))
				if b.has_area() and b != out[-1]:
					out.insert(out.size() - 1, b)
	return out.filter(func(r): return (r as Rect2).has_area())


## A multi-pick step (opt.cards, e.g. Spirit materials): the expected cards not yet selected of
## every combination the current selection can still complete; Confirm once a combination is
## complete; the picks to deselect when none can be completed. [] when the step has no multi-pick.
func _multi_rects(pats: Array) -> Array:
	var sets := []
	for pat in pats:
		if String(pat.get("t", "")) == "choose" and pat.get("opt", {}).has("cards"):
			var w := TutorialScript.option_indices(host.game(), host.keys, pat["opt"])
			if not w.is_empty():
				sets.append(w)
	if sets.is_empty():
		return []
	var sel: Array = gs.multi.duplicate()
	sel.sort()
	for w in sets:
		if w == sel:
			return [_banner_button_rect("Confirm")]
	var out := []
	var seen := {}
	for w in sets:
		if sel.all(func(i): return i in w):
			for i in w:
				if not (i in sel) and not seen.has(i):
					seen[i] = true
					out.append(_option_rect(i))
	if out.is_empty():
		# No combination can be completed (e.g. both Dragons, an over-pay): ring the picks to
		# deselect, measured against the combination sharing the most picks.
		var best: Array = sets[0]
		for w in sets:
			if sel.filter(func(i): return i in w).size() > sel.filter(func(i): return i in best).size():
				best = w
		for i in sel:
			if not (i in best):
				out.append(_option_rect(i))
	return out


func _banner_button_rect(text: String) -> Rect2:
	if gs.prompt.banner_btns == null:
		return Rect2()
	for b in (gs.prompt.banner_btns as Node).get_children():
		if b is Button and String((b as Button).text) == text:
			return rect_of(b)
	return Rect2()


## An Arcane / Spirit summon of an Extra Deck unit: the Extra Deck pile until its list is open, then the unit's row
## until it is selected, then the row's Summon button.
func _extra_action_rect(uid: int) -> Rect2:
	if gs.piles.zone != "extra":
		return rect_of(gs.board.piles[gs.board.side_of(gs.me())]["extra"])
	var row := gs.piles.row_of(uid)
	if row == null:
		return Rect2()
	if gs.piles.selected() != uid:
		return rect_of(row)
	for b in row.find_children("*", "Button", true, false):
		if String((b as Button).text) == "Summon":
			return rect_of(b)
	return rect_of(row)


func _seat(who: String) -> int:
	return gs.me() if who == "me" else 1 - gs.me()


## Global rect of a control on screen (none: no area).
static func rect_of(c: Control) -> Rect2:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return Rect2()
	return c.get_global_transform() * Rect2(Vector2.ZERO, c.size)


func _focus_rect(f: Dictionary) -> Rect2:
	if f.has("plate"):
		return rect_of(gs.board.plate_of(_seat(String(f["plate"]))))
	if f.has("hand"):
		var u := Rect2()
		for uid in gs.hand.items:
			var r := rect_of(gs.hand.items[uid]["widget"])
			u = r if not u.has_area() else u.merge(r)
		return u
	if f.has("pips"):
		return rect_of(gs.sidebar.pips)
	if f.has("pile"):
		var who: String = f["pile"][0]
		var side := gs.board.side_of(_seat(who))
		var ps = gs.board.piles[side].get(String(f["pile"][1]))
		return rect_of(ps)
	if f.has("slot"):
		return gs.board.slot_global_rect(_seat(String(f["slot"][0])), String(f["slot"][1]), int(f["slot"][2]))
	if f.has("card"):
		return card_rect(int(host.keys.get(String(f["card"]), -1)))
	return Rect2()


## Rect of a visible card by uid: in my Hand, on the board or in the choice tray.
func card_rect(uid: int) -> Rect2:
	if uid == -1:
		return Rect2()
	if gs.hand.items.has(uid):
		return rect_of(gs.hand.items[uid]["widget"])
	var m := host.game()
	if m != null and m.cards.has(uid) and m.cards[uid]["zone"] in ["unit", "backrow", "power"]:
		var inst: Dictionary = m.cards[uid]
		return gs.board.slot_global_rect(int(inst["ctl"]), String(inst["zone"]), int(inst["slot"]))
	for w in _tray_widgets():
		if int((w as CardWidget).view.get("uid", -9)) == uid:
			return rect_of(w)
	return Rect2()


func _tray_widgets() -> Array:
	var out := []
	if gs.prompt.well.tray == null or not gs.prompt.well.tray.visible:
		return out
	var stack := [gs.prompt.well.tray]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CardWidget:
			out.append(n)
		stack.append_array(n.get_children())
	return out


func _expect_rect(pat: Dictionary) -> Rect2:
	var t: String = String(pat.get("t", ""))
	if t == "next_phase":
		return rect_of(gs.sidebar.phase_btn)
	if t == "choose":
		var i := TutorialScript.option_index(host.game(), host.keys, pat.get("opt", {}))
		var r := _option_rect(i)
		return r if r.has_area() else _option_button_rect(i)
	var uid: int = int(host.keys.get(String(pat.get("card", "")), -1))
	if t in ["arcane", "spirit"]:
		return _extra_action_rect(uid)
	if uid == gs.selected_uid and gs.action_row.stack != null and is_instance_valid(gs.action_row.stack) \
			and gs.action_row.stack.get_child_count() > 0:
		return rect_of(gs.action_row.stack)
	return card_rect(uid)


## Rect of my pending option i: its board zone / card, its tray card or its banner button.
func _option_rect(i: int) -> Rect2:
	var pd := gs.pending()
	if i < 0 or pd.is_empty() or not pd.get("mine", false):
		return Rect2()
	var o: Dictionary = {}
	for x in pd["options"]:
		if int(x["i"]) == i:
			o = x
	if o.is_empty():
		return Rect2()
	if o.has("ref"):
		return gs.board.slot_global_rect(int(o["ref"]["p"]), String(o["ref"]["zone"]), int(o["ref"]["slot"]))
	if o.has("slot"):
		return gs.board.slot_global_rect(gs.me(), GameSelection.mapped_zone(String(o.get("zone", ""))), int(o["slot"]))
	if o.has("card"):
		return card_rect(int(o["card"].get("uid", -1)))
	return Rect2()


## Rect of the banner button of my pending option i (Rect2() when it has none).
func _option_button_rect(i: int) -> Rect2:
	var pd := gs.pending()
	if i < 0 or pd.is_empty() or not pd.get("mine", false):
		return Rect2()
	var label := ""
	for x in pd["options"]:
		if int(x["i"]) == i:
			label = String(x.get("label", ""))
	if label == "":
		return Rect2()
	# A Trap's Activate is its choice tile in the prompt.
	if gs.prompt.strip.trap_tiles != null:
		for t in gs.prompt.strip.trap_tiles.get_children():
			if int((t as Node).get_meta("option", -1)) == i and (t as Control).is_visible_in_tree():
				return rect_of(t)
	for box in [gs.prompt.banner_btns, gs.prompt.banner_flow, gs.prompt.banner_list]:
		if box == null:
			continue
		# find_children: a Trap window's Skip / Pass pair sits in a row of its own.
		for b in (box as Node).find_children("*", "Button", true, false):
			if String((b as Button).text).contains(label):
				return rect_of(b)
	return Rect2()
