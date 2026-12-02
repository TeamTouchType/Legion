extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for rewards v2, card upgrades and the draft bonus card (owner,
## 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md). Launched with
##   godot --path legion -- --rewardsv2-shots=<absolute dir>
## A hot-seat draft best-of-3 through the real main scene: the draft-complete pane with the bonus
## card slot, its choice and the bonus taken; the stamps on a card gallery (every size, active and
## used) and in the hand; then the rewards screen with every reward's pane, the upgrade roll, the
## out-of-reach rewards, the deck popup with stamps and the finished wait, at 1600x900 and 1280x720.
## Each rewards screen is checked for overflow (nothing outside the modal, the modal never scrolls).
## Where the authority does not yet send a rewards v2 field the view is completed with the fields
## the contract names (marked "injected" in the report). Writes PNGs prefixed "r_" and
## `rewardsv2_report.json`, then quits.

var injected: Array = []


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true   # in memory only
	await _frames(5)
	main._clear_screens()
	await _wait(0.4)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 5, "deck_mode": "draft", "names": ["Ana", "Ben"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	await _draft()
	await _gallery()
	# Game 1 (Ben concedes): every pane at 1600x900, Draft a card, Upgrade a card (the roll).
	await _concede(1)
	await _rewards("", Vector2i(1600, 900), ["panes", "draft", "upgrade"])
	# Game 2: the hand with the upgraded card's stamp (Innate: used once applied); Ana concedes.
	await _next_game()
	await _hand()
	await _concede(0)
	# Game 2's rewards at 1280x720: every pane, the roll, one point left, Draft a card.
	await _rewards("s_", Vector2i(1280, 720), ["panes", "upgrade", "one_point", "draft"])
	# Game 3 (Ben concedes): Duplicate, Remove, one point left at 1600x900, then Draft a card.
	await _next_game()
	await _concede(1)
	await _rewards("c_", Vector2i(1600, 900), ["duplicate", "remove", "one_point", "draft"])
	_finish()


# ---------------------------------------------------------------- draft bonus card
func _draft() -> void:
	_view_seat(0)
	await _wait(1.0)
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.5)
	_bonus_view(-1)
	await _wait(0.8)
	var box := gs.overlays.overlay_box
	_check("bonus slot shown", box.find_child("BonusSlot", true, false) != null)
	_check("Add bonus card button", _button(box, "Add bonus card") != null)
	_check("draft pane fits", _overflow().is_empty(), str(_overflow()))
	await _shot("r_01_draft_complete_bonus_empty")
	var add := _button(box, "Add bonus card")
	if add != null:
		add.pressed.emit()
	await _wait(0.8)
	var picker := gs.find_child("BonusPicker", true, false)
	_check("bonus choice opens", picker != null)
	if picker != null:
		var opt := picker.find_children("BonusOption_*", "", true, false)
		_check("bonus choice offers two cards", opt.size() == 2, str(opt.size()))
		if not opt.is_empty():
			await _move((opt[0] as Control).get_global_rect().get_center())
			await _wait(0.5)
	await _shot("r_02_bonus_choice")
	var real := host.series.has_method("draft_bonus") or _series_has("draft_bonus")
	if picker != null:
		var opt := picker.find_children("BonusOption_*", "", true, false)
		if real and not opt.is_empty():
			(opt[0] as CardWidget).pressed.emit(opt[0])
		else:
			gs.overlays.decks._close_picker()
	await _wait(0.6)
	_view_seat(0)
	await _wait(0.8)
	if int(gs.view.get("draft", {}).get("bonus", -1)) == -1:
		_bonus_view(82)
		await _wait(0.6)
	box = gs.overlays.overlay_box
	_check("bonus card shown", box.find_child("BonusCard", true, false) != null)
	_check("Remove button replaces Add", _button(box, "Remove") != null and _button(box, "Add bonus card") == null)
	await _move(Vector2(20, 880))
	await _shot("r_03_draft_complete_bonus_added")
	# Lock both drafts in and start game 1.
	host.handle(0, {"t": "draft_confirm"})
	while not host.series.draft_complete(1) and guard < 200:
		host.handle(1, {"t": "draft_pick", "index": 0})
		guard += 1
	host.handle(1, {"t": "draft_confirm"})
	await _wait(0.6)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_view_seat(0)
	await _wait(2.0)


## True when the series source handles command `t` (the rules agent's work has landed).
func _series_has(t: String) -> bool:
	var src: String = (host.series.get_script() as Script).source_code
	return src.contains('"%s"' % t)


## Completes the draft view with the bonus fields when the authority does not send them.
func _bonus_view(bonus: int) -> void:
	var v: Dictionary = gs.view.duplicate(true)
	var dr: Dictionary = v.get("draft", {})
	if dr.has("bonus_options") and bonus == -1:
		return
	if not dr.has("bonus_options"):
		dr["bonus_options"] = [82, 83]
		_note_injected("draft.bonus_options")
	dr["bonus"] = bonus
	if bonus != -1:
		_note_injected("draft.bonus")
	v["draft"] = dr
	gs._apply_view(v, true)
	gs.overlays.refresh()


func _note_injected(what: String) -> void:
	if not (what in injected):
		injected.append(what)


# ---------------------------------------------------------------- stamps
## A gallery of stamped cards over the screen: big, hand, mini and field sizes, with one to four
## stamps, active and used.
func _gallery() -> void:
	var layer := ColorRect.new()
	layer.color = Color(0.07, 0.06, 0.05, 1.0)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 200
	gs.add_child(layer)
	var flow := HFlowContainer.new()
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flow.offset_left = 24
	flow.offset_top = 24
	flow.add_theme_constant_override("h_separation", 18)
	flow.add_theme_constant_override("v_separation", 18)
	layer.add_child(flow)
	var unit := Series.card_summary(_first_of("unit"))
	var spell := Series.card_summary(_first_of("spell"))
	var fusion := Series.card_summary(_first_of("fusion"))
	for id in host.series.decks[0]:
		var c := Series.card_summary(int(id))
		if c["category"] == "unit":
			unit = c
		elif c["category"] == "spell":
			spell = c
		elif c["category"] in Series.EXTRA_CATEGORIES:
			fusion = c
	var sets := [
		[unit, "big", [{"key": "economy", "used": false}]],
		[unit, "big", [{"key": "innate", "used": true}, {"key": "vitality", "used": false}]],
		[spell, "hand", [{"key": "empower", "used": false}]],
		[spell, "hand", [{"key": "empower", "used": true}]],
		[unit, "hand", ["innate", "economy", "vitality"]],
		[unit, "hand", [{"key": "innate", "used": true}, {"key": "economy", "used": false}, {"key": "vitality", "used": true}, {"key": "empower", "used": false}]],
		[fusion, "hand", ["economy", "empower"]],
		[unit, "mini", ["vitality", "empower"]],
		[unit, "board", [{"key": "economy", "used": false}, {"key": "empower", "used": true}]],
		[spell, "power", ["vitality"]],
	]
	var widgets: Array = []
	for s in sets:
		var v := MatchView.summary_view(s[0])
		v["upgrades"] = s[2]
		var cw := CardWidget.new().setup(v, s[1])
		flow.add_child(cw)
		widgets.append(cw)
	await _wait(0.6)
	var hits := (widgets[0] as CardWidget).status_hits().filter(func(h): return h.has("stamp"))
	_check("stamp records a hover hit", hits.size() == 1, str(hits.size()))
	if not hits.is_empty():
		var w: CardWidget = widgets[0]
		w._update_status_tip((hits[0]["rect"] as Rect2).get_center())
		await _wait(0.4)
		_check("stamp tooltip names the upgrade", StatusTip.shown_text() == "Economy", StatusTip.shown_text())
		_check("stamp tooltip has its effect", StatusTip.shown_detail().contains("+1 AP"), StatusTip.shown_detail())
	await _shot("r_04_stamps_gallery")
	await _move(Vector2(1500, 880))
	layer.queue_free()
	await _wait(0.3)


func _first_of(cat: String) -> int:
	for d in CardDB.all():
		if String(d["category"]) == cat and Series.is_offerable(int(d["id"])):
			return int(d["id"])
	for d in CardDB.all():
		if String(d["category"]) == cat:
			return int(d["id"])
	return 1


## The hand with stamps (the view's own when the authority sends them, else added to three cards,
## one of them used).
func _hand() -> void:
	var v: Dictionary = gs.view.duplicate(true)
	var mv: Dictionary = v.get("match", {})
	if mv.is_empty():
		_check("game view for the hand shot", false)
		return
	var me := int(mv["you"])
	var hand: Array = mv["players"][me]["hand"]
	var any := hand.any(func(c): return c is Dictionary and not (c.get("upgrades", []) as Array).is_empty())
	if not any:
		var sets := [[{"key": "economy", "used": false}], [{"key": "innate", "used": true}, {"key": "vitality", "used": false}], [{"key": "empower", "used": true}]]
		for i in mini(3, hand.size()):
			hand[i]["upgrades"] = sets[i]
		_note_injected("match.hand[].upgrades")
		gs._apply_view(v, true)
	await _wait(1.0)
	await _shot("r_05_hand_stamps")


# ---------------------------------------------------------------- rewards
## The rewards after a game, through the real series, as a list of steps: "panes" (every pane before
## spending), "draft" (Draft a card: the type, the offer, a pick), "upgrade" (a copy, the roll, Innate
## when offered), "duplicate", "remove", "one_point" (the screen with one point left), then the
## finished wait and the deck popup. `pre` prefixes the shots.
func _rewards(pre: String, win: Vector2i, steps: Array) -> void:
	DisplayServer.window_set_size(win)
	await _wait(0.8)
	_check(pre + "rewards stage", String(host.series.stage) == "rewards", String(host.series.stage))
	_view_seat(0)
	await _wait(1.8)
	_check(pre + "the view is rewards v2", gs.view["rewards"].has("costs") and gs.view["rewards"].has("choose_ids"))
	for st in steps:
		match st:
			"panes": await _panes(pre, win)
			"draft": await _step_draft(pre)
			"upgrade": await _step_upgrade(pre)
			"duplicate": await _step_deck(pre, "duplicate", 2)
			"remove": await _step_deck(pre, "remove", 0)
			"one_point": await _step_one_point(pre)
	_check(pre + "rewards done", bool(host.series.rewards[0]["done"]))
	_fit_check(pre + "done wait")
	await _shot("r_%s22_done_wait" % pre)
	gs.overlays._show_deck()
	await _wait(0.8)
	await _shot("r_%s21_deck_popup_stamps" % pre)
	gs.overlays.pile_popup.visible = false


## Every reward's pane before anything is spent.
func _panes(pre: String, win: Vector2i) -> void:
	var rw := gs.overlays.rewards
	_fit_check(pre + "draft types")
	await _shot("r_%s10_draft_types" % pre)
	for key in ["add", "duplicate", "upgrade", "remove", "basic", "extra_basic"]:
		rw.choose_mode(key)
		await _wait(0.9)
		_fit_check(pre + key)
		var row := gs.overlays.overlay_box.find_child("Reward_" + key, true, false) as RewardRow
		_check(pre + key + " row lit", row != null and row.selected)
		match key:
			"add":
				await _shot("r_%s12_add_list" % pre)
				var b: CardBrowser = rw._browser
				if b != null:
					b.set_query("dragon")
					await _wait(0.3)
					var ids := b.visible_ids()
					if not ids.is_empty():
						b.select(int(ids[0]))
					await _wait(0.4)
					var ok := gs.overlays.overlay_box.find_child("RewardConfirm", true, false) as Button
					_check(pre + "add: picking a card enables Add", ok != null and not ok.disabled)
					if ok != null:
						await _move(ok.get_global_rect().get_center())
					await _wait(0.4)
				await _shot("r_%s13_add_search_selected" % pre)
				if b != null:
					b.set_query("")
			"duplicate", "upgrade", "remove":
				var cells := _deck_cells()
				_check(pre + key + ": deck grid built", cells.size() >= 4, str(cells.size()))
				if cells.size() >= 3:
					await _move((cells[2] as Control).get_global_rect().get_center())
					await _wait(0.3)
					(cells[1] as CardWidget).pressed.emit(cells[1])
					await _wait(0.4)
					_check(pre + key + ": a copy is picked", rw.remove_selection() != "")
				await _shot("r_%s%d_%s" % [pre, {"duplicate": 14, "upgrade": 15, "remove": 17}[key], key])
			"basic":
				await _shot("r_%s18_change_basics" % pre)
			"extra_basic":
				await _shot("r_%s19_add_basic" % pre)
	await _move(Vector2(10, win.y - 10))


## Draft a card (1 point): the type, the three cards, the first taken.
func _step_draft(pre: String) -> void:
	var left := int(host.series.rewards[0]["left"])
	gs.overlays.rewards.choose_mode("draft")
	await _wait(0.6)
	host.handle(0, {"t": "reward_type", "category": "unit"})
	_view_seat(0)
	await _wait(1.2)
	_fit_check(pre + "draft offer")
	var offer := gs.overlays.overlay_box.find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("reward_offer"))
	_check(pre + "draft offer: three cards", offer.size() == 3, str(offer.size()))
	await _shot("r_%s11_draft_offer" % pre)
	if not offer.is_empty():
		(offer[0] as CardWidget).pressed.emit(offer[0])
	await _wait(1.2)
	_view_seat(0)
	await _wait(0.8)
	_check(pre + "the drafted card was taken", int(host.series.rewards[0]["left"]) == left - 1 and String(host.series.rewards[0].get("pending_kind", "")) == "",
		str(host.series.rewards[0]["left"]))


## Upgrade a card (3 points): a unit copy, Upgrade, the roll (one stamp hovered), Innate taken when
## offered (the card then starts the next game in hand), else the first.
func _step_upgrade(pre: String) -> void:
	gs.overlays.rewards.choose_mode("upgrade")
	await _wait(0.8)
	var pickc: CardWidget = null
	for c in _deck_cells():
		if String((c as CardWidget).view.get("category", "")) == "unit" and (c as CardWidget).view.get("upgrades", []).is_empty():
			pickc = c
			break
	if pickc != null:
		pickc.pressed.emit(pickc)
		await _wait(0.3)
	var ok := gs.overlays.overlay_box.find_child("RewardConfirm", true, false) as Button
	_check(pre + "Upgrade enabled with a copy picked", ok != null and not ok.disabled)
	if ok != null:
		ok.pressed.emit()
	await _wait(0.5)
	_view_seat(0)
	await _wait(1.2)
	_check(pre + "the roll is pending", String(gs.view["rewards"].get("pending_kind", "")) == "upgrade")
	_fit_check(pre + "upgrade roll")
	var stamps := gs.overlays.overlay_box.find_children("Stamp_*", "", true, false)
	_check(pre + "upgrade roll: three stamps", stamps.size() == 3, str(stamps.size()))
	var rows := gs.overlays.overlay_box.find_children("Reward_*", "RewardRow", true, false)
	_check(pre + "the other rewards are locked during the roll", rows.all(func(r): return (r as RewardRow).selected or (r as RewardRow).disabled))
	if stamps.size() == 3:
		await _move((stamps[1] as Control).get_global_rect().get_center())
		await _wait(0.5)
	await _shot("r_%s16_upgrade_roll" % pre)
	var pick := 0
	for i in stamps.size():
		if String((stamps[i] as Node).name) == "Stamp_innate":
			pick = i
	var before := _upgrade_count()
	if not stamps.is_empty():
		(stamps[pick] as Control).emit_signal("pressed")
	await _wait(0.6)
	_view_seat(0)
	await _wait(1.4)
	_check(pre + "the copy holds its new upgrade", _upgrade_count() == before + 1, "%d -> %d" % [before, _upgrade_count()])


func _upgrade_count() -> int:
	var n := 0
	for u in host.series.deck_upgrades[0]:
		n += (u as Array).size()
	return n


## Duplicate / Remove a card through its grid (the cell `at`) and its button.
func _step_deck(pre: String, kind: String, at: int) -> void:
	var size_before: int = host.series.decks[0].size()
	gs.overlays.rewards.choose_mode(kind)
	await _wait(0.8)
	var cells := _deck_cells()
	if cells.size() > at:
		(cells[at] as CardWidget).pressed.emit(cells[at])
		await _wait(0.3)
	var ok := gs.overlays.overlay_box.find_child("RewardConfirm", true, false) as Button
	_check(pre + kind + ": the button is enabled", ok != null and not ok.disabled)
	if ok != null:
		ok.pressed.emit()
	await _wait(0.5)
	_view_seat(0)
	await _wait(1.4)
	_check(pre + kind + " changed the deck", host.series.decks[0].size() == size_before + (1 if kind == "duplicate" else -1),
		"%d -> %d" % [size_before, host.series.decks[0].size()])


## The rewards with one point left: the 2- and 3-point rewards out of reach, Remove hovered.
func _step_one_point(pre: String) -> void:
	_check(pre + "one point left", int(gs.view["rewards"]["left"]) == 1, str(gs.view["rewards"]["left"]))
	_fit_check(pre + "one point left")
	for k in ["add", "duplicate", "upgrade"]:
		var row := gs.overlays.overlay_box.find_child("Reward_" + k, true, false) as RewardRow
		_check(pre + k + " out of reach at 1 point", row != null and row.disabled)
	var dr := gs.overlays.overlay_box.find_child("Reward_remove", true, false) as RewardRow
	if dr != null:
		await _move(dr.get_global_rect().get_center())
		await _wait(0.4)
	await _shot("r_%s20_one_point_left" % pre)


## The cards of the Duplicate / Upgrade / Remove grid.
func _deck_cells() -> Array:
	return gs.overlays.overlay_box.find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("deck_group"))


## Ben finishes his rewards, the next game starts (the loser lets Ana go first).
func _next_game() -> void:
	host.handle(1, {"t": "reward_finish"})
	await _wait(0.3)
	host.handle(int(host.series.last_loser), {"t": "first_player", "who": 0})
	host.handle(0, {"t": "start_duel"})
	host.handle(1, {"t": "start_duel"})
	await _wait(0.5)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_view_seat(0)
	await _wait(2.0)


## Seat `p` concedes the game in progress; the rewards follow.
func _concede(p: int) -> void:
	host.handle(p, {"t": "concede"})
	await _wait(0.3)
	_view_seat(0)
	await _wait(6.0)


## Checks the rewards modal: nothing drawn outside it, and its content never makes it scroll.
func _fit_check(name: String) -> void:
	var bad := _overflow()
	_check(name + ": nothing outside the modal", bad.is_empty(), str(bad.slice(0, 6)))
	var wrap := gs.overlays.overlay_box.get_parent() as Control
	var sc := wrap.get_parent() as Control
	_check(name + ": the modal does not scroll", wrap.get_combined_minimum_size().y <= sc.size.y + 1.0,
		"content %.0f, room %.0f" % [wrap.get_combined_minimum_size().y, sc.size.y])


## Visible controls of the series modal that reach outside it (those inside a scroll area are clipped
## by it and are not counted).
func _overflow() -> Array:
	var out: Array = []
	var frame := gs.overlays.overlay.get_global_rect().grow(1.0)
	_walk(gs.overlays.overlay_box, frame, out)
	return out


func _walk(n: Node, frame: Rect2, out: Array) -> void:
	if n is ScrollContainer and n != gs.overlays.overlay_box.get_parent().get_parent():
		var rc := (n as Control).get_global_rect()
		if not frame.encloses(rc):
			out.append("%s %s" % [n.name, rc])
		return
	if n is Control and (n as Control).is_visible_in_tree():
		var rc := (n as Control).get_global_rect()
		if rc.size.x > 0.5 and rc.size.y > 0.5 and not frame.encloses(rc):
			out.append("%s %s" % [n.name, rc])
	for ch in n.get_children():
		_walk(ch, frame, out)


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text == text and (b as Button).is_visible_in_tree():
			return b
	return null


func _finish() -> void:
	var fails := checks.filter(func(c): return not c["ok"])
	var f := FileAccess.open(out_dir.path_join("rewardsv2_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "injected": injected, "passed": checks.size() - fails.size(), "failed": fails.size()}, "  "))
	f.close()
	print("REWARDS V2 DRIVER DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	for c in fails:
		print("FAIL: ", c)
	print("injected: ", injected)
	get_tree().quit()
