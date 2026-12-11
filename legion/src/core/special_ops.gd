class_name SpecialOps
extends EffectOps
## Operations with card-specific semantics that do not reduce to the generic ops:
## special summons, Fusion, control change, stat copying and the two rule-bending
## Spells (Freaky Funday, Sneaky Snunday). Each is explicit and named.


## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md; owner's CSV of 11 Dec 2026): card `uid`
## was just "played" by player p (a Unit Summoned, a Spell or Trap resolved, a Power placed): each of its play-time
## upgrades (CardUpgrades.PLAY_KEYS) not yet used this game fires once, in data order, and is marked used
## (GameCore.upgrade_fire: a log line and an "upgrade" fx). Economy gains AP, Vitality heals HP, Empower gives every
## Unit p controls permanent +ATK, Gold Stash adds campaign Gold (players[p]["gold_gain"], paid by the campaign when
## the fight ends); Tag Team (a card of its category from Draw to Hand) and Supplies (draw 2, discard 1) ask, so each
## resolves in its own frame, pushed here, before the rest of the frame that played the card. Callers run it after
## the card's own effect. Returns true when the game ended.
func fire_play_upgrades(uid: int, p: int) -> bool:
	if not cards.has(uid) or winner != -1:
		return winner != -1
	var asks := []
	for key in CardUpgrades.keys():
		if not (key in CardUpgrades.PLAY_KEYS) or not upgrade_ready(uid, key):
			continue
		var n := CardUpgrades.amount(key)
		var label := CardUpgrades.display_name(key)
		upgrade_fire(uid, key, p)
		match key:
			"economy":
				change_ap(p, n, " (%s: %s)" % [label, name_of(uid)])
			"vitality":
				if change_hp(p, n, " (%s: %s)" % [label, name_of(uid)]):
					return true
			"empower":
				var units := field_units(p)
				if not units.is_empty():
					var fr := make_frame(-1, p, [], label)
					# "permanently gain" (owner's CSV, 11 Dec 2026): for the rest of the duel (the 3 Dec 2026 rule), kept
					# when the Unit leaves the Field.
					_op_stat(fr, {"op": "stat", "target": units, "atk": n, "until": "game"})
					for u in units:
						var mods: Array = cards[u]["mods"]
						if not mods.is_empty() and String(mods[-1].get("src", "")) == "effect":
							mods[-1]["src"] = label   # the stat breakdown names the upgrade
			"gold_stash":
				players[p]["gold_gain"] = int(players[p].get("gold_gain", 0)) + n
				add_log("%s gains %d Gold (%s: %s)." % [pname(p), n, label, name_of(uid)])
			"tag_team":
				asks.append(make_frame(uid, p, tag_team_ops(uid), label))
			"supplies":
				asks.append(make_frame(uid, p, [{"op": "draw", "n": n},
					CardScripts.ch({"kind": "hand", "side": "self"}, "h", false, "Supplies: discard a card (Hand to Spent)."),
					{"op": "move", "target": "$h", "to": "spent"}], label))
	# The stack is last in, first out: the first upgrade in data order resolves first.
	for i in range(asks.size() - 1, -1, -1):
		push_frame(asks[i])
	return false


## Tag Team (owner's CSV, 11 Dec 2026): "add a card in its category from Draw to Hand": the player picks one (the Draw
## pile shown, as the Tag Team Units' searches). Its category: a Unit (Basic, Main or Extra Deck) takes any Unit card,
## a Spell a Spell, a Trap a Trap, a Power a Power. Nothing to take: the usual "no legal target" notice.
func tag_team_ops(uid: int) -> Array:
	var cat := category(uid)
	var sel := {"kind": "draw", "side": "self"}
	var word := "Unit"
	if CardDB.is_unit_category(cat):
		sel["unit_card"] = true
	else:
		sel["category"] = [cat]
		word = cat.capitalize()
	return [CardScripts.ch(sel, "c", false, "Tag Team: add a %s from Draw to Hand." % word),
		{"op": "move", "target": "$c", "to": "hand"}]


## The op form of fire_play_upgrades: {"op": "upgrades", "target": uid, "p": player}.
func _op_upgrades(f: Dictionary, op: Dictionary) -> int:
	if fire_play_upgrades(int(op["target"]), int(op.get("p", f["ctl"]))):
		return R.END
	return R.CONT


## {"op": "upgrade_fire", "key", "target": uid}: the first op of an upgrade's own triggered frame (Cursed Idol, Dead
## Mans Switch; queued by EffectEngine): marks it used and logs it, then the frame's ops apply it. `needs`: a card that
## must still be on the Field for it to fire (Dead Mans Switch's attacker); gone, the upgrade stays unused.
func _op_upgrade_fire(f: Dictionary, op: Dictionary) -> int:
	var uid := int(op["target"])
	if not upgrade_ready(uid, String(op["key"])):
		return R.END
	if op.has("needs") and not on_field(int(op["needs"])):
		return R.END
	upgrade_fire(uid, String(op["key"]), int(f["ctl"]), not f.get("hidden_src", false))
	return R.CONT


## Replay (owner's CSV, 11 Dec 2026): "First time this card's effect is activated, replay that effect (excludes
## Ongoing Effects)". {"op": "replay", "ops": the effect's ops, "gate"?}: placed after the effect of a Spell, a Trap, an
## activated ability or a triggered effect of card f.src (never an Ongoing one, which has no frame). Once that effect
## has resolved, an unused Replay fires and the same effect resolves again in its own frame (pushed now, so it
## resolves before whatever followed the effect: its play upgrades, the used Spell or Trap going to Spent). Its
## choices are asked again (not cancellable), its costs are not paid again and no response window opens: it is the
## same activation. `gate`: the effect's optional choice variable; nothing chosen (declined), it was not activated and
## Replay waits for the next one. A negated or declined effect ends its frame before this op, so it never fires.
func _op_replay(f: Dictionary, op: Dictionary) -> int:
	var uid := int(f["src"])
	if not upgrade_ready(uid, CardUpgrades.REPLAY) or winner != -1:
		return R.CONT
	if op.has("gate") and refs(f, "$" + String(op["gate"])).is_empty():
		return R.CONT
	upgrade_fire(uid, CardUpgrades.REPLAY, int(f["ctl"]), not frame_source_hidden(f))
	var ops := []
	for o in _dup_ops(op["ops"]):
		o.erase("cancellable")
		ops.append(o)
	var rf := make_frame(uid, int(f["ctl"]), ops, "%s (%s)" % [String(f["label"]), CardUpgrades.display_name(CardUpgrades.REPLAY)], f["event"])
	rf["committed"] = true
	rf["hidden_src"] = f.get("hidden_src", false)
	if f.has("is_ability"):
		rf["is_ability"] = f["is_ability"]
	push_frame(rf)
	return R.CONT


## The replay op of an effect (`ops`) of card `uid`, or [] when the card has no unused Replay: the ops to replay (costs
## and Fusion-method self-costs left out: "Exhaust this Unit: ..." is paid once) and the gate (see _op_replay).
func replay_op(uid: int, ops: Array) -> Array:
	if not upgrade_ready(uid, CardUpgrades.REPLAY):
		return []
	var body := []
	var has_fusion := ops.any(func(o): return String(o.get("op", "")) == "fusion")
	var before_fusion := true
	for o in ops:
		if String(o.get("op", "")) == "fusion":
			before_fusion = false
		if o.get("cost", false):
			continue
		if has_fusion and before_fusion and String(o.get("op", "")) in ["move", "destroy"] and o.get("target", "") == "self":
			continue
		body.append(o)
	var r := {"op": "replay", "ops": body}
	for o in body:
		var kind := String(o.get("op", ""))
		if kind == "choose" and o.get("optional", false):
			r["gate"] = String(o["as"])
			break
		if not (kind in EffectEngine.PRE_USE_OPS):
			break
	return [r]


## Ops appended after a unit lands: trap response window, then On Summon triggers.
## Rewards v2: the unit's play-time upgrades fire after its own On Summon effects (the `upgrades` op
## runs once the triggers queued by `summoned` have resolved), before the summon-response window.
func summon_tail(uid: int, p: int = -1) -> Array:
	if p == -1:
		p = cards[uid]["owner"]
	# P-22: the unit's own On Summon effects resolve before summon-response Traps.
	return [{"op": "summoned", "target": uid},
		{"op": "upgrades", "target": uid, "p": p},
		{"op": "window", "event": {"name": "summon", "player": p, "card": uid, "text": "%s summons %s" % [pname(p), name_of(uid)]}}]


func _op_let(f: Dictionary, op: Dictionary) -> int:
	f["vars"][op["as"]] = eval_num(f, op["n"])
	return R.CONT


## Cost change limited to this turn (Tag Team, Akiramari and Drako searches; Yamata's On Destruction).
## 2026-12-02 (owner: a card searched by Tag Team B "played from a trap on your opponents turn should keep the
## cheaper cost for your turn"): when the card's owner is not the active player, the change lasts until the end of
## the owner's next turn (`until`, read by GameCore.cost_t_live). Turns alternate, so that is the next turn.
func _op_cost_turn(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		# `zero`: the card costs 0 AP this turn (Yamata's On Destruction): minus its current cost.
		var n: int = -maxi(current_cost(u), 0) if op.get("zero", false) else eval_num(f, op["n"])
		var owner: int = cards[u]["owner"]
		var off_turn := owner != active
		cards[u]["cost_t"].append({"n": n, "turn": turn, "until": turn + 1 if off_turn else turn, "src": _cost_src(f)})
		var span := "until the end of %s next turn" % possessive(pname(owner)) if off_turn else "this turn"
		add_log("%s costs %+d AP %s." % [public_label(u) if cards[u]["zone"] != "hand" else "That card", n, span],
			{owner: "%s costs %+d AP %s." % [name_of(u), n, span]})
	return R.CONT


## 2026-12-02 Obsessive Gratification (229): "Until the end of this turn: your cards cost -1 AP." A player-wide
## change of `n` AP (frame controller, or `who`) to every card that player has in Hand this turn, the cards
## drawn or searched later in the turn included (GameCore.hand_cost_turn; floored at 0 by current_cost).
func _op_cost_turn_all(f: Dictionary, op: Dictionary) -> int:
	var p := who(f, op.get("who", "self"))
	var n := eval_num(f, op["n"])
	if not players[p].has("cost_all_t"):
		players[p]["cost_all_t"] = []
	players[p]["cost_all_t"].append({"n": n, "turn": turn, "src": _cost_src(f)})
	add_log("%s cards cost %+d AP until the end of this turn." % [possessive(pname(p)), n])
	return R.CONT


## Persistent cost change for the rest of this game (resets between games). L15 (2026-11-05): no
## longer reversed by Sneaky Snunday (it reverses ATK/DEF only).
func _op_cost_perm(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		change_cost_perm(u, op["n"], false, _cost_src(f))
	return R.CONT


## The name of the card behind frame `f`'s cost change (GameCore.cost_parts), or "Effect".
func _cost_src(f: Dictionary) -> String:
	return name_of(int(f["src"])) if int(f.get("src", -1)) >= 0 else "Effect"


func _op_near_self(f: Dictionary, op: Dictionary) -> int:
	f["vars"][op["as"]] = [f["src"]] + adjacent_units(f["src"])
	return R.CONT


func _op_declare_type(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = op["types"][ans[0]]
		return R.CONT
	var opts := []
	for i in op["types"].size():
		var ty: String = op["types"][i]
		opts.append({"v": i, "label": ty if ty != "" else "No type"})
	# `prompt`: the same declaration picks a Race for Owlbear Druid (189).
	return ask(f, f["ctl"], "mode", String(op.get("prompt", "Choose a Type.")), opts, 1, 1, op.get("cancellable", false))


func _type_name(t: String) -> String:
	return t if t != "" else "no type"


func _op_set_type(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if unit_on_field(u):
			cards[u]["type_o"] = f["vars"][op["var"]]
			add_log("%s becomes %s." % [name_of(u), _type_name(f["vars"][op["var"]])])
	return R.CONT


## Owlbear Druid (189): the units become the Race declared into var `var`, one-shot (they keep it
## until something changes it again, like Chaos Witch's Type change).
func _op_set_race(f: Dictionary, op: Dictionary) -> int:
	var race := String(f["vars"].get(op["var"], ""))
	for u in refs(f, op["target"]):
		if unit_on_field(u) and race != "":
			cards[u]["race_o"] = race
			add_log("%s becomes a %s." % [name_of(u), race])
	return R.CONT


## Mirror of Metamorphosis (212, owner 2026-12-03): "All Units on the Field become that Race" is continuous
## while the Power is on the Field (GameCore.looking_glass_race, read live). The declared Race in var `var` replaces
## any earlier declaration.
func _op_glass_race(f: Dictionary, op: Dictionary) -> int:
	var race := String(f["vars"].get(op["var"], ""))
	var pw: int = f["src"]
	if race == "" or not cards.has(pw) or not on_field(pw):
		return R.CONT
	cards[pw]["glass_race"] = race
	cards[pw]["glass_at"] = log_entries.size() + 1
	add_log("%s: every unit on the Field is a %s while it stays on the Field." % [name_of(pw), race])
	return R.CONT


## Snow Tiger Paladin (190): starts a player effect of the frame's controller that lasts until the
## start of their next turn (GameCore.start_turn_effect). `text` is logged.
func _op_turn_effect(f: Dictionary, op: Dictionary) -> int:
	var p: int = f["ctl"]
	start_turn_effect(p, String(op["effect"]))
	add_log("%s: %s %s until the start of their next turn." % [name_of(f["src"]) if f["src"] != -1 else "Effect", possessive(pname(p)), String(op["text"])])
	return R.CONT


## ATK/DEF (and Race or Type) become those of another unit — a snapshot copy.
func _op_copy_stats(f: Dictionary, op: Dictionary) -> int:
	var from := refs(f, op["from"])
	if from.is_empty() or not unit_on_field(f["src"]):
		return R.CONT
	var s: int = from[0]
	var me: int = f["src"]
	cards[me]["base_atk"] = atk_of(s)
	cards[me]["base_def"] = def_of(s)
	if op.get("race", false):
		cards[me]["race_o"] = unit_race(s)
	if op.get("type", false):
		cards[me]["type_o"] = unit_type(s)
	add_log("%s copies %s: now %d/%d." % [name_of(me), name_of(s), atk_of(me), def_of(me)])
	if op.get("art", false):
		copy_art(me, s)                   # L11: it shows the copied unit's art while on the Field
	return R.CONT


## Spirit Bomb: gains a copy of every Buff stack on other units on the Field.
func _op_copy_all_buffs(f: Dictionary, op: Dictionary) -> int:
	var me: int = f["src"]
	var totals := {}
	for u in all_field_units():
		if u == me:
			continue
		for s in cards[u]["st"]:
			if CardDB.is_buff(s):
				totals[s] = totals.get(s, 0) + cards[u]["st"][s]
	for s in CardDB.STATUS_ORDER:
		if totals.has(s):
			apply_status(me, s, totals[s], status_batch(f))
	if totals.is_empty():
		add_log("%s: no Buffs on the Field to copy." % name_of(me))
	return R.CONT


## Necro, the Loathsome: gains a copy of every Debuff stack on the other units on the Field.
func _op_copy_all_debuffs(f: Dictionary, op: Dictionary) -> int:
	var me: int = f["src"]
	if not unit_on_field(me):
		return R.CONT
	var totals := {}
	for u in all_field_units():
		if u == me:
			continue
		for s in cards[u]["st"]:
			if CardDB.is_debuff(s):
				totals[s] = totals.get(s, 0) + cards[u]["st"][s]
	for s in CardDB.STATUS_ORDER:
		if totals.has(s):
			apply_status(me, s, totals[s], status_batch(f))
	if totals.is_empty():
		add_log("%s: no Debuffs on the Field to copy." % name_of(me))
	return R.CONT


## Necro, the Loathsome: doubles the Debuffs on itself, then applies those (doubled) stacks to the
## target. The doubling is not a new application (Cleanse on itself does not intervene); the copy
## to the target is, so the target's Cleanse can prevent it.
func _op_spread_debuffs(f: Dictionary, op: Dictionary) -> int:
	var me: int = f["src"]
	if not unit_on_field(me):
		add_log("%s is no longer on the Field, so its effect ends." % name_of(me))
		return R.END
	var have := {}
	for s in CardDB.STATUS_ORDER:
		if CardDB.is_debuff(s) and status_count(me, s) > 0:
			cards[me]["st"][s] *= 2
			have[s] = cards[me]["st"][s]
	if have.is_empty():
		add_log("%s has no Debuffs to spread." % name_of(me))
		return R.CONT
	add_log("%s doubles its Debuffs (%s)." % [name_of(me), ", ".join(have.keys().map(func(s): return "%d %s" % [have[s], CardDB.status_name(String(s))]))])
	for s in have:
		_doubled_fx(me, s, int(have[s]) / 2)
	for u in refs(f, op["target"]):
		if unit_on_field(u):
			for s in have:
				apply_status(u, s, have[s], status_batch(f))
	return R.CONT


## Dante: revive at the start of its controller's next turn.
func _op_delay_revive(f: Dictionary, op: Dictionary) -> int:
	players[f["ctl"]]["delayed"].append({"uid": f["src"]})
	return R.CONT


func _op_wukong_swap(f: Dictionary, op: Dictionary) -> int:
	var me: int = f["src"]
	if not unit_on_field(me) or status_count(me, "paralyse") > 0:
		return R.CONT
	var slot: int = cards[me]["slot"]
	var other := slot + 3 if slot < 3 else slot - 3
	if players[cards[me]["ctl"]]["units"][other] != -1:
		add_log("%s cannot move: the other zone in its column is occupied." % name_of(me))
		return R.CONT
	_splice(f, [{"op": "move_slot", "target": me, "slot": other}])
	return R.CONT


## Moves a unit to an adjacent or any free zone chosen by the controller.
func _op_move_unit(f: Dictionary, op: Dictionary) -> int:
	var t := refs(f, op["target"])
	if t.is_empty() or not unit_on_field(t[0]):
		return R.CONT
	var u: int = t[0]
	if status_count(u, "paralyse") > 0 or has_flag(u, "cant_move"):
		add_log("%s cannot move zone." % name_of(u))
		return R.CONT
	var ans: Variant = take_answer(f)
	if ans != null:
		_splice(f, [{"op": "move_slot", "target": u, "slot": ans[0]}])
		return R.CONT
	var p: int = cards[u]["ctl"]
	var slots: Array = adjacent_slots(cards[u]["slot"]) if op["to"] == "adjacent" else range(UNIT_SLOTS)
	slots = slots.filter(func(s): return players[p]["units"][s] == -1)
	if slots.is_empty():
		add_log("No free zone to move %s to." % name_of(u))
		return R.CONT
	var opts := []
	for s in slots:
		opts.append({"v": s, "label": "%s row, column %d" % ["Front" if slot_row(s) == 0 else "Back", slot_col(s) + 1], "slot": s, "zone": "unit"})
	return ask(f, f["ctl"], "slot", "Move %s to which zone?" % name_of(u), opts, 1, 1, false, {"placing": u})


## Special summon of a chosen card from a pile.
func _op_summon(f: Dictionary, op: Dictionary) -> int:
	var t := refs(f, op["target"])
	if t.is_empty():
		return R.CONT
	var u: int = t[0]
	if on_field(u):
		return R.CONT
	if _summon_blocked(f["ctl"], unit_type(u)):
		card_log(u, "§ cannot be summoned (%s)." % ("Domain Tesseract - Type" if domain_summon_locked(f["ctl"]) else "Bahatia"))   # 2026-12-02: a card still in a pile is named to its owner only
		return R.CONT
	var ops := [{"op": "pick_slot", "zone": op.get("place", "any") if op.get("place", "any") != "any" else "unit", "as": "sslot", "for": u},
		# Owner, 10 Dec 2026: an effect summon offers Attack or Defense (`ask`) unless the card text fixes the stance.
		{"op": "pick_stance", "as": "stance", "fixed": "atk" if op.get("stance", "choose") == "atk" else "", "ask": true, "for": u, "slot": "$sslot"},
		{"op": "place", "target": u, "slot": "$sslot", "stance": "$stance"}]
	ops += summon_tail(u, f["ctl"])
	_splice(f, ops)
	return R.CONT


## 2026-12-09 batch 4: also true for every Unit while a Domain Tesseract - Type, Water line stops player p Summoning.
func _summon_blocked(p: int, t: String) -> bool:
	if domain_summon_locked(p):
		return true
	for u in field_units(opp(p)):
		if has_flag(u, "type_summon_lock") and unit_type(u) == t and t != "":
			return true
	return false


## Basic Units player p could summon with Ambush now: Hand first, then Draw. A Type that Bahatia
## locks uses no zone, so it is left out.
func ambush_pool(p: int) -> Array:
	var pool: Array = players[p]["hand"].filter(func(u): return category(u) == "basic_unit") \
		+ players[p]["draw"].filter(func(u): return category(u) == "basic_unit")
	return pool.filter(func(u): return not _summon_blocked(p, unit_type(u)))


## Ambush: "Summon as many Basic Units as possible from your Hand and Draw." B4 (owner feedback
## 2026-10-20): one unit at a time, each with its own zone choice (the ordinary summon zone prompt)
## and, where B3 asks it, its stance; its On Summon effects and summon-response window resolve
## before the next unit is placed. The op re-splices itself until no unit or zone is left (bounded
## by the number of unit zones).
func _op_ambush(f: Dictionary, op: Dictionary) -> int:
	var p: int = f["ctl"]
	var done: int = int(f["vars"].get("ambush_n", 0))
	var pool := ambush_pool(p)
	if pool.is_empty() or free_unit_slots(p).is_empty() or done >= players[p]["units"].size():
		if done == 0:
			add_log("Ambush: no Basic Units could be summoned.")
		return R.CONT
	f["vars"]["ambush_n"] = done + 1
	var u: int = pool[0]
	# 2026-12-10 (owner): Ambush summons "in Attack Stance": no stance choice.
	var ops := [{"op": "pick_slot", "zone": "unit", "as": "sslot", "for": u},
		{"op": "place", "target": u, "slot": "$sslot", "stance": "atk"}]
	ops += summon_tail(u, p)
	ops.append({"op": "ambush"})
	_splice(f, ops)
	return R.CONT


## Freaky Funday: until end of turn, switch ATK/DEF of all units currently on the Field, and the
## ATK/DEF in card effects (ruling 2026-10-16). A second copy switches everything back.
func _op_swap_all(f: Dictionary, op: Dictionary) -> int:
	if swap_turn != turn:
		swap_turn = turn
		swap_count = 0
		swapped = {}
	swap_count += 1
	# Typhoon Simorgh (143, 2026-11-10): "your Units" only (`side: self`); Freaky Funday: every unit.
	var units := all_field_units() if op.get("side", "") != "self" else field_units(f["ctl"])
	for u in units:
		if swapped.has(u):
			swapped.erase(u)
			for m in cards[u]["mods"]:
				m.erase("pre_swap")
		else:
			swapped[u] = true
			for m in cards[u]["mods"]:
				m["pre_swap"] = true
	if swap_active():
		add_log("Freaky Funday: ATK and DEF of %d unit(s), and in card effects, are switched until end of turn." % units.size())
	else:
		add_log("Freaky Funday: a second switch cancels the first; ATK and DEF are back to normal.")
	return R.CONT


## Sneaky Snunday (L15, owner 2026-11-05): "Until the end of this turn: all new and ongoing ATK/DEF
## gains and losses are reversed." Only switches the reversal on: every unit's ATK/DEF is mirrored
## around its base while it lasts (GameCore.stat_breakdown), so every rule reading ATK/DEF (battle,
## thresholds, Fusion materials, comparisons) and the view see the reversed values, and it ends with
## the turn. Costs, AP, Damage and Healing are not touched. A second copy cancels the first (S-01).
func _op_reversal(f: Dictionary, op: Dictionary) -> int:
	if reversal_turn != turn:
		reversal_turn = turn
		reversal_count = 0
	reversal_count += 1
	if reversal_active():
		add_log("Sneaky Snunday: all ATK/DEF gains and losses are reversed until end of turn.")
	else:
		add_log("Sneaky Snunday: a second reversal cancels the first; ATK/DEF gains and losses are normal again.")
	return R.CONT


## Hypnotise: take control of a unit until end of turn; it cannot be sacrificed. L9 (owner,
## 2026-11-05): it goes to the empty zone the caster chose (`slot`, a var set by the lead pick_slot);
## if that zone was filled meanwhile, to their first free zone. It remembers its own zone
## (control_slot) for the return at end of turn (MatchEngine._return_control). Presentation event:
## {"k": "control", "from": its old position, "to": its new one, "p": the new controller,
## "id": card id (a face-up unit is public), "back": false}.
func _op_take_control(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if not unit_on_field(u):
			continue
		var free := free_unit_slots(f["ctl"])
		if free.is_empty():
			add_log("No free zone: control of %s cannot be taken." % name_of(u))
			continue
		var slot: int = eval_num(f, op["slot"]) if op.has("slot") and f["vars"].has(String(op["slot"]).substr(1)) else -1
		if not (slot in free):
			slot = free[0]
		var prev: int = cards[u]["ctl"]
		var from := fx_pos(u)
		cards[u]["control_slot"] = cards[u]["slot"]
		players[prev]["units"][cards[u]["slot"]] = -1
		cards[u]["ctl"] = f["ctl"]
		cards[u]["slot"] = slot
		cards[u]["control_until"] = turn
		players[f["ctl"]]["units"][slot] = u
		add_log("%s takes control of %s until end of turn (%s row, column %d)." % [pname(f["ctl"]), name_of(u),
			"front" if slot_row(slot) == 0 else "back", slot_col(slot) + 1])
		add_fx({"k": "control", "from": from, "to": fx_pos(u), "p": f["ctl"], "id": d(u)["id"], "back": false})
	return R.CONT


## Plan B: destroy any number of your cards, Heal 10 HP for each destroyed.
## Plan B: targets were chosen together, in order. Each destruction and its whole
## chain (own On Destruction effects, then listening Traps and their knock-ons)
## resolves before the next target; healing for cards actually destroyed comes last.
func _op_plan_b(f: Dictionary, op: Dictionary) -> int:
	f["vars"]["planb_count"] = 0
	var ops := []
	for u in refs(f, "$u"):
		ops.append({"op": "planb_destroy", "target": u})
	ops.append({"op": "planb_heal"})
	_splice(f, ops)
	return R.CONT


func _op_planb_destroy(f: Dictionary, op: Dictionary) -> int:
	var u: int = op["target"]
	if cards.has(u) and ask_guards(f, [u], "effect") == R.WAIT:
		return R.WAIT                     # D13: Man's Best Friend's Yes/No first
	var guards := take_guards(f)
	if cards.has(u) and on_field(u) and destroy(u, "effect", f["src"], f["ctl"], {}, int(guards.get(u, -1))):
		f["vars"]["planb_count"] += 1
	return R.CONT


func _op_planb_heal(f: Dictionary, op: Dictionary) -> int:
	var count: int = f["vars"].get("planb_count", 0)
	var gain := 10 * count             # Healing: never reversed by Sneaky Snunday (2026-10-18)
	if count > 0:
		change_hp(f["ctl"], gain, " (Plan B, %d destroyed)" % count)
	return R.CONT


## A Great Heist (193, 2026-11-10): "Take Control of an opponent's Power." The Power moves to a free
## Power zone of the frame's controller; its owner is unchanged, so it goes to its owner's piles when it
## leaves the Field. 2026-11-18: `until: "turn"`: only until the end of this turn, then it returns to its
## owner's control (MatchEngine._return_power), like Hypnotise's unit.
func _op_take_power(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if cards[u]["zone"] != "power" or int(cards[u]["ctl"]) == int(f["ctl"]):
			continue
		var free := free_power_slots(f["ctl"])
		if free.is_empty():
			add_log("No free Power zone: control of %s cannot be taken." % name_of(u))
			continue
		var from := fx_pos(u)
		var prev: int = cards[u]["ctl"]
		if String(op.get("until", "")) == "turn":
			cards[u]["control_until"] = turn
			cards[u]["control_slot"] = cards[u]["slot"]
		players[prev]["powers"][cards[u]["slot"]] = -1
		cards[u]["ctl"] = f["ctl"]
		cards[u]["slot"] = free[0]
		players[f["ctl"]]["powers"][free[0]] = u
		add_log("%s takes control of %s%s." % [pname(f["ctl"]), name_of(u), " until end of turn" if String(op.get("until", "")) == "turn" else ""])
		add_fx({"k": "control", "from": from, "to": fx_pos(u), "p": f["ctl"], "id": d(u)["id"], "back": false})
	return R.CONT


## Mithral Dome (192, 2026-11-18): the Trap's effect. Every Spell, Trap and Power of its controller survives the
## effect whose "st_would_destroy" window it answered (the frame with that `_dome_id`, EffectOps._dome_window),
## and the Dome is destroyed instead.
func _op_dome_shield(f: Dictionary, op: Dictionary) -> int:
	var id: int = int(f["event"].get("dome_id", -1))
	var p: int = int(f["ctl"])
	for fr in stack:
		if fr != f and int(fr["vars"].get("_dome_id", -2)) == id:
			var sh: Array = fr["vars"].get("_dome_shield", [])
			if not (p in sh):
				sh.append(p)
			fr["vars"]["_dome_shield"] = sh
	add_log("%s: %s Spells, Traps and Powers are not destroyed by this effect; Mithral Dome is destroyed instead." % [name_of(f["src"]), possessive(pname(p))])
	if on_field(f["src"]):
		destroy(f["src"], "effect", f["src"], p)
	return R.CONT


## Tyrant's Lantern (179, 2026-11-10): the units become `type` until the end of this turn.

## FB-15 (owner, 3 Dec 2026, sheet 2026-12-03b): Tyrant's Lantern (179) affects its unit until the end of
## this turn; records the turn and the player whose Lantern it was (`lantern_t`, cleared when the unit
## leaves the Field) for the "If your 'Tyrant's Lantern' affects this Unit" Transforms (cond self_lantern).
func _op_lantern_mark(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if unit_on_field(u):
			cards[u]["lantern_t"] = {"turn": turn, "by": int(f["ctl"])}
	return R.CONT


func _op_type_turn(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if unit_on_field(u):
			cards[u]["type_t"] = {"type": String(op["type"]), "turn": turn}
			add_log("%s is %s Type this turn." % [name_of(u), String(op["type"])])
	return R.CONT


## No Loyalty: attacked unit gains ATK/DEF of an adjacent unit, which is sent to Spent.
func _op_no_loyalty(f: Dictionary, op: Dictionary) -> int:
	var tgt := refs(f, "event.target")
	if tgt.is_empty() or not unit_on_field(tgt[0]):
		return R.CONT
	var u: int = tgt[0]
	var ans: Variant = take_answer(f)
	var adj := adjacent_units(u)
	if adj.is_empty():
		add_log("No Loyalty: no adjacent unit.")
		return R.CONT
	if ans == null and adj.size() > 1:
		var opts := []
		for a in adj:
			opts.append(card_option(a))
		return ask(f, f["ctl"], "select", "Choose the adjacent unit to send to Spent.", opts)
	var a: int = adj[0] if ans == null else ans[0]
	var ga := atk_of(a)
	var gd := def_of(a)
	_leave_field(a, "spent", "effect")
	add_log("%s is sent to Spent." % name_of(a))
	# 2026-11-10: the gain lasts until the end of this turn (was permanent).
	_splice(f, [{"op": "stat", "target": u, "atk": ga, "def": gd, "until": "turn"}])
	return R.CONT


## Mirrorflesh Construct (94): ATK/DEF/Type become the combined values of its materials (their
## stats as they were tributed). Ultimate Dragon (151, 2026-11-03) passes `keep_type`: only its
## ATK/DEF change. A unit that was not Fusion Summoned has no materials and becomes 0/0.
func _op_mirrorflesh(f: Dictionary, op: Dictionary) -> int:
	var me: int = f["src"]
	if not unit_on_field(me):
		return R.CONT
	var mats: Array = cards[me].get("fusion_mats", [])
	var a := 0
	var df := 0
	for m in mats:
		a += m["atk"]
		df += m["def"]
	cards[me]["base_atk"] = a
	cards[me]["base_def"] = df
	if op.get("keep_type", false):
		add_log("%s becomes %d/%d." % [name_of(me), a, df])
		return R.CONT
	cards[me]["type_o"] = mats[0]["type"] if not mats.is_empty() else ""
	add_log("%s becomes %d/%d, %s." % [name_of(me), a, df, _type_name(cards[me]["type_o"])])
	return R.CONT


## QA final: a doubling in place shows like an application of the stacks it added (L8 "status"
## presentation event; the rules treat it as no new application).
func _doubled_fx(u: int, s: String, added: int) -> void:
	var pos := fx_pos(u)
	if added > 0 and not pos.is_empty():
		add_fx({"k": "status", "at": pos, "s": s, "n": added})


## Doubles debuff stacks directly (not a new application, so Cleanse does not intervene).
func _op_double_debuffs(f: Dictionary, op: Dictionary) -> int:
	var units: Array = all_field_units() if op["side"] == "any" else field_units(opp(f["ctl"]))
	var added := []
	for u in units:
		for s in cards[u]["st"].keys():
			if CardDB.is_debuff(s):
				added.append([u, s, int(cards[u]["st"][s])])
				cards[u]["st"][s] *= 2
	add_log("All Debuffs on %s are doubled." % ("the Field" if op["side"] == "any" else "the opponent's units"))
	for a in added:
		_doubled_fx(a[0], a[1], a[2])
	return R.CONT


## Akiramari (146, 2026-11-24): "This Unit's Type becomes the Type of the Units Tributed" (its materials are 3 Basic
## Units with the same Type; their Type as tributed, SummonOps/FusionOps `fusion_mats`). Not Fusion Summoned: no change.
func _op_type_from_mats(f: Dictionary, op: Dictionary) -> int:
	var me: int = f["src"]
	if not unit_on_field(me):
		return R.CONT
	var mats: Array = cards[me].get("fusion_mats", [])
	if mats.is_empty() or String(mats[0]["type"]) == "":
		return R.CONT
	cards[me]["type_o"] = String(mats[0]["type"])
	add_log("%s becomes %s." % [name_of(me), _type_name(cards[me]["type_o"])])
	return R.CONT


# ---------------------------------------------------------------- 2026-11-24 new cards (data/cards.json 210-231)

## A Power was played (placed by its controller's command or put into play by an effect): its "On Summon/Play"
## effects (trigger "played", Prophecy of FATE 211) resolve now, like a unit's On Summon.
func _op_played(f: Dictionary, op: Dictionary) -> int:
	var u: int = int(op["target"]) if op["target"] is int else (refs(f, op["target"]) + [-1])[0]
	if cards.has(u) and on_field(u):
		emit("played", {"self": u, "ctl": int(cards[u]["ctl"]), "player": int(cards[u]["ctl"])})
		# 2026-12-09 batch 4 (Domain Tesseract - Lightning 240): "If your opponent activates a ... Power".
		if category(u) == "power":
			emit("power_played", {"player": int(cards[u]["ctl"]), "card": u})
	return R.CONT


## Prophecy of FATE (211): "you win the duel": the frame's controller wins through the normal game-over path.
func _op_win_game(f: Dictionary, op: Dictionary) -> int:
	end_game(int(f["ctl"]), "%s (%s)" % [String(op.get("reason", "won the duel")), f["label"]])
	return R.END


## Draconic Outcast (216) "double the Burn on a Unit", Noble Arthur (222) "double the Rune on a Unit": the target's
## stacks of status `s` are doubled in place. As every doubling (Necro, Ultimate Dragon), not a new application:
## Cleanse / Curse do not intervene and no "rune_applied" window opens.
func _op_double_status(f: Dictionary, op: Dictionary) -> int:
	var s := String(op["s"])
	for u in refs(f, op["target"]):
		if not on_field(u):
			continue
		var n := status_count(u, s)
		if n <= 0:
			continue
		_set_status(u, s, n * 2)
		card_log(u, "%s on § is doubled (now %d)." % [CardDB.status_name(s), n * 2])
		_doubled_fx(u, s, n)
	return R.CONT


## Parasitic Carnivore Plant (220): the target units become Type `type`, permanently (until changed again; owner
## ruling), as Chaos Witch's (13) one-shot change.
func _op_set_type_to(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if unit_on_field(u):
			cards[u]["type_o"] = String(op["type"])
			add_log("%s becomes %s." % [name_of(u), _type_name(String(op["type"]))])
	return R.CONT


## Demolitions Gremlin (214): the frame controller's units adjacent to the zone the frame's card left (its On
## Destruction: "your Adjacent Units"), into var `as`.
func _op_adjacent_of_orig(f: Dictionary, op: Dictionary) -> int:
	var src: int = int(f["src"])
	var o: int = int(f["event"].get("orig_slot", cards[src]["orig_slot"] if cards.has(src) else -1))
	var out := []
	if o >= 0:
		for s in adjacent_slots(o):
			var u: int = players[f["ctl"]]["units"][s]
			if u != -1 and u != src:
				out.append(u)
	f["vars"][String(op["as"])] = out
	return R.CONT


## Instant Gratification (228): `ops` resolve "at the start of your next turn" (the frame controller's), as one
## effect of the frame's card (MatchEngine._start_turn pushes them).
func _op_delay(f: Dictionary, op: Dictionary) -> int:
	var p: int = int(f["ctl"])
	var later: Array = players[p].get("delayed_ops", [])
	later.append({"src": int(f["src"]), "ops": (op["ops"] as Array).duplicate(true), "label": "%s (start of turn)" % f["label"]})
	players[p]["delayed_ops"] = later
	add_log("%s: at the start of %s next turn, its effect continues." % [f["label"], possessive(pname(p))])
	return R.CONT


## Instant Gratification (228): the frame's controller cannot enter the Battle Phase this turn
## (GameCore.battle_blocked, MatchEngine._advance_phase).
func _op_no_battle(f: Dictionary, op: Dictionary) -> int:
	players[int(f["ctl"])]["no_battle_turn"] = turn
	players[int(f["ctl"])]["no_battle_src"] = int(f["src"])   # read by MatchView.persistent_effects (the plate icon)
	add_log("%s cannot enter the Battle Phase this turn." % pname(int(f["ctl"])))
	return R.CONT


## Obsessive Gratification (229, owner 24 Nov 2026): "This card is played" transformation. The resolving Spell (cast
## from Hand or activated from a set zone) becomes the card it transforms into (Shameful Regret, 232) for the rest of
## this game, as a transformed unit keeps its new card, and is played into a free Power zone of its controller
## (chosen like Counter Transmutation's; no AP paid; its "played" triggers and play upgrades follow). Its frame's
## closing finish_card is dropped, so the Power stays on the Field. With no free Power zone the Spell simply finishes
## as a Spell, unless `replace` (2026-12-10, owner): every Power zone taken, its controller must pick one of their
## Powers (a mandatory prompt; never one whose card id is in `keep_ids`, a Shameful Regret already there) and that
## Power goes to Spent to make room (replacement_power_ops). Not a Destroy: no protection stops it and no Destroy
## trigger fires.
func _op_become_power(f: Dictionary, op: Dictionary) -> int:
	var u: int = int(f["src"])
	var tos: Array[int] = CardDB.transform_targets(int(cards[u]["id"])) if cards.has(u) else ([] as Array[int])
	var to: int = tos[0] if not tos.is_empty() else -1
	if to == -1 or not (cards[u]["zone"] in ["limbo", "backrow"]):
		return R.CONT
	if free_power_slots(int(f["ctl"])).is_empty():
		var room := replacement_power_ops(f, op) if op.get("replace", false) else []
		if not room.is_empty():
			f["ops"] = f["ops"].slice(0, f["pc"] + 1) + room + f["ops"].slice(f["pc"] + 1)
		return R.CONT
	var from_name := name_of(u)
	var from_id := int(cards[u]["id"])
	_remove_from_zone(u)
	cards[u]["zone"] = "limbo"
	cards[u]["id"] = to
	cards[u]["face_up"] = true
	add_log("%s transforms into %s and is played." % [from_name, name_of(u)])
	note("transform", {"uid": u, "p": int(f["ctl"]), "to": to})
	var rest: Array = f["ops"].slice(f["pc"] + 1).filter(func(o): return not (String(o["op"]) == "finish_card" and o.get("target", "self") == "self"))
	# b #16 (owner, 10 Dec 2026): it lands in its Power zone through the Transform set piece (from the Spell it was).
	f["ops"] = f["ops"].slice(0, f["pc"] + 1) + [{"op": "pick_slot", "zone": "power", "as": "pslot", "for": u},
		{"op": "place_power", "slot": "$pslot", "target": u, "transformed_from": from_id}, {"op": "played", "target": u}] + rest
	return R.CONT


## Obsessive Gratification (229, 2026-12-10): the ops that make room for the transformed Power when every Power zone
## of the frame's controller is taken: a mandatory pick of one of their Powers on the Field (`keep_ids` excluded),
## that Power to Spent (a move, not a Destroy), then become_power again. [] when no Power may be picked.
func replacement_power_ops(f: Dictionary, op: Dictionary) -> Array:
	var p: int = int(f["ctl"])
	var keep: Array = op.get("keep_ids", [])
	var pickable := power_cards(p).filter(func(w): return not (int(cards[w]["id"]) in keep))
	if pickable.is_empty():
		add_log("%s: every Power zone is taken, so it stays a Spell." % f["label"])
		return []
	var again := op.duplicate(true)
	again["replace"] = false
	return [{"op": "choose", "sel": {"kind": "power", "side": "self", "not_card_id": keep}, "as": "regret_room", "optional": false,
			"prompt": "Choose one of your Powers to send to Spent."},
		{"op": "move", "target": "$regret_room", "to": "spent"}, again]


## Taunt (231): the controller's Defense-stance unit `mine` against the opponent's Attack-stance unit `theirs`.
## DEF >= ATK: the opponent takes the difference; DEF lower: no Damage and `mine` is destroyed. Current values;
## nothing happens unless both are still on the Field in those stances.
func _op_taunt(f: Dictionary, op: Dictionary) -> int:
	var a := refs(f, op["mine"])
	var b := refs(f, op["theirs"])
	if a.is_empty() or b.is_empty():
		return R.CONT
	var mine: int = a[0]
	var theirs: int = b[0]
	if not unit_on_field(mine) or not unit_on_field(theirs) or cards[mine]["stance"] != "def" or cards[theirs]["stance"] != "atk" \
			or int(cards[mine]["ctl"]) != int(f["ctl"]) or int(cards[theirs]["ctl"]) == int(f["ctl"]):
		add_log("%s: the units are no longer in place, so nothing happens." % f["label"])
		return R.CONT
	var dv := def_of(mine)
	var av := atk_of(theirs)
	# D13: Man's Best Friend's Yes/No before anything happens (the op then runs again).
	if dv < av and ask_guards(f, [mine], "effect") == R.WAIT:
		return R.WAIT
	var guards := take_guards(f)
	add_log("%s: %s %d DEF against %s %d ATK." % [f["label"], name_of(mine), dv, name_of(theirs), av])
	if dv >= av:
		change_hp(opp(int(f["ctl"])), -(dv - av), " (%s)" % f["label"])
	else:
		destroy(mine, "effect", int(f["src"]), int(f["ctl"]), {}, int(guards.get(mine, -1)))
	return R.CONT


# ---------------------------------------------------------------- 2026-12-03 sheet

## Muscle of the Marked Claw (198, 2026-12-03 sheet): "switch the ATK/DEF of one of your opponent's Unprotected Units
## in this Column until the end of this turn". Freaky Funday's switch (GameCore.stat_breakdown, `swapped`) for the
## target units only: ATK/DEF in card effects are not switched (swap_count is untouched). A unit switched twice is
## switched back. Freaky Funday's own bookkeeping starts this turn here, so a later Funday does not clear it.
func _op_swap_unit(f: Dictionary, op: Dictionary) -> int:
	if swap_turn != turn:
		swap_turn = turn
		swap_count = 0
	for u in refs(f, op["target"]):
		if not unit_on_field(u):
			continue
		if swapped.has(u):
			swapped.erase(u)
			for m in cards[u]["mods"]:
				m.erase("pre_swap")
		else:
			swapped[u] = true
			for m in cards[u]["mods"]:
				m["pre_swap"] = true
		add_log("%s: the ATK and DEF of %s are switched until the end of this turn (now %d/%d)." % [f["label"], name_of(u), atk_of(u), def_of(u)])
	return R.CONT


## The card names player p may declare (An Auspicious Premonition, 235): every name in their own deck that can be
## drawn (Extra Deck cards are never drawn), each once, in alphabetical order.
func declarable_names(p: int) -> Array:
	var seen := {}
	for u in cards:
		if int(cards[u]["owner"]) == p and not CardDB.is_extra_category(String(d(u)["category"])):
			seen[String(d(u)["name"])] = true
	var out: Array = seen.keys()
	out.sort()
	return out


## Owner bug of 8 Dec 2026: the card each declarable name stands for (name -> card id), from player p's own deck. Basic
## Units of one Race share a name across seven Types ("Basic Mage" is Water 1, Light 105, Fire 110...), so a name alone
## resolved to the Water one. The id is the card of that name with the most copies in p's deck (ties: catalogue order).
## The declared name is still what counts when the card is drawn (_op_premonition compares names).
func declarable_cards(p: int) -> Dictionary:
	var copies := {}
	for u in cards:
		if int(cards[u]["owner"]) == p and not CardDB.is_extra_category(String(d(u)["category"])):
			var id := int(cards[u]["id"])
			copies[id] = int(copies.get(id, 0)) + 1
	var rank := CardDB.catalogue_rank()
	var out := {}
	for id in copies:
		var nm := String(CardDB.get_def(id)["name"])
		if not out.has(nm):
			out[nm] = id
			continue
		var cur: int = out[nm]
		if copies[id] > copies[cur] or (copies[id] == copies[cur] and int(rank.get(id, 1 << 30)) < int(rank.get(cur, 1 << 30))):
			out[nm] = id
	return out


## An Auspicious Premonition (235): "Declare a card name". The frame's controller picks one of the names in their
## own deck (declarable_names) into var `as`. A "mode" prompt (a list of labelled options) marked `declare_name`
## for the bot (BotBrain.choose). The declared name is public. Each option carries `def_id`, the card of that name
## in the player's own deck (declarable_cards), so the choice shows the right card (MatchView: the option's `card`).
func _op_declare_name(f: Dictionary, op: Dictionary) -> int:
	var names := declarable_names(int(f["ctl"]))
	var ans: Variant = take_answer(f)
	if ans != null:
		var i := int(ans[0])
		f["vars"][String(op["as"])] = String(names[i]) if i >= 0 and i < names.size() else ""
		add_log("%s declares %s." % [pname(int(f["ctl"])), f["vars"][String(op["as"])]])
		return R.CONT
	if names.is_empty():
		f["vars"][String(op["as"])] = ""
		return R.CONT
	var ids := declarable_cards(int(f["ctl"]))
	var opts := []
	for i in names.size():
		opts.append({"v": i, "label": String(names[i]), "def_id": int(ids.get(String(names[i]), -1))})
	return ask(f, f["ctl"], "mode", String(op.get("prompt", "Declare a card name.")), opts, 1, 1, false, {"declare_name": true})


## An Auspicious Premonition (235): "..., then draw a card. If it is the declared card: that card costs -2 AP until
## the end of this turn. If it is not: discard that card and take -10 HP Damage." The declared name is var `var`;
## a card with the same name is "the declared card". With no card to draw (fatigue) nothing else happens.
func _op_premonition(f: Dictionary, op: Dictionary) -> int:
	var p := int(f["ctl"])
	var declared := String(f["vars"].get(String(op["var"]), ""))
	var drawn := draw_cards(p, 1)
	if drawn.is_empty():
		return R.CONT
	var u: int = drawn[0]
	if declared != "" and String(d(u)["name"]) == declared:
		add_log("%s draws the declared card, %s." % [pname(p), name_of(u)])
		_splice(f, [{"op": "cost_turn", "target": u, "n": int(op.get("n", -2))}])
		return R.CONT
	add_log("%s does not draw the declared card." % pname(p))
	_splice(f, [{"op": "move", "target": u, "to": "spent"}, {"op": "hp", "who": "self", "n": int(op.get("hp", -10))}])
	return R.CONT
