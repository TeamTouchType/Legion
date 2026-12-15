class_name EffectOps
extends EffectEngine
## The generic, card-agnostic ops of the effect language (log, choose, if, mode, status, stat,
## hp, ap, draw, move, destroy, stance, finish_card). The interpreter and trigger core stay in
## EffectEngine; ops are found by name ("_op_" + name), so they may live anywhere in the chain.


# ---------------------------------------------------------------- generic ops

func _op_log(f: Dictionary, op: Dictionary) -> int:
	add_log(op["text"])
	return R.CONT


## Choose cards matching a selector. Options: optional, n ("any" or int), as, prompt,
## random (no prompt), reveal (pile shown to chooser).
func _op_choose(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		f["vars"][op["as"]] = ans.filter(func(v): return v != -1)
		return R.CONT
	var cands := choose_candidates(f, op)
	var chooser: int = who(f, op.get("chooser", "self"))
	if op["sel"].get("kind", "unit") in ["hand", "draw", "spent", "exhaust", "extra", "spent_or_draw"]:
		cands.sort()
	if cands.is_empty():
		f["vars"][op["as"]] = []
		if not op.get("optional", false) and not op.get("quiet", false):
			# F02-09: a resolving effect with nothing to choose explains itself (toast + log).
			# Named publicly only when its source card is public.
			var msg := "%s: no legal target." % f["label"]
			add_log(msg if is_public_card(f["src"]) else "", {f["ctl"]: msg})
			log_entries[-1]["toast"] = true
			# G09: shown over the card whose effect found nothing (MatchView.log_for redacts the uid).
			log_entries[-1]["toast_src"] = f["src"]
			log_entries[-1]["toast_at"] = fx_pos(f["src"])
			# Owner, 14 Dec 2026 (#23): the effect fizzles (only when its card is public: the timing would give a
			# hidden card away).
			if is_public_card(f["src"]):
				fizzle_fx(f["src"], "no_target", int(f["ctl"]))
		return R.END if op.get("end_if_none", false) else R.CONT
	if op.get("random", false):
		f["vars"][op["as"]] = [cands[rng.randi_range(0, cands.size() - 1)]]
		return R.CONT
	var n = op.get("n", 1)
	var max_n: int = cands.size() if n is String else mini(n, cands.size())
	var min_n: int = 0 if (op.get("optional", false) or n is String) else max_n
	if op.has("min"):
		min_n = clampi(int(op["min"]), 0, max_n)
	# User feedback 2026-10-15: even a single legal target is picked by the player (no auto-pick).
	var opts := []
	if op.get("optional", false) and max_n == 1:
		opts.append({"v": -1, "label": "Skip"})
		min_n = 1
	for u in cands:
		opts.append(card_option(u, _target_label(u, chooser)))
	return ask(f, chooser, "select", op.get("prompt", "%s: choose." % f["label"]), opts, min_n, max_n, op.get("cancellable", false),
		{"reveal_pile": op["sel"].get("kind", "unit") in ["hand", "draw", "spent", "exhaust", "extra", "spent_or_draw"]})


## The cards a "choose" op of frame `f` offers: its selector minus the excluded ones. The one place
## this is decided, so the targeting preview (lead_targets) can never disagree with the real prompt.
func choose_candidates(f: Dictionary, op: Dictionary) -> Array:
	var cands := select(f, op["sel"])
	if op.has("exclude"):
		var ex := refs(f, op["exclude"])
		cands = cands.filter(func(u): return not (u in ex))
	if cards.has(f["src"]) and cards[f["src"]]["zone"] == "hand":
		cands = cands.filter(func(u): return u != f["src"])   # a Spell choosing before it is cast never picks itself
	return cands


## D9: the Field cards the first target choice of `ops` (an ability or set-Spell effect of card `uid`)
## offers right now, or [] when that choice is not about Field cards (or there is none). Read-only; it
## uses the same selector logic as the real prompt (choose_candidates), so a preview is never a guess.
func lead_targets(uid: int, ops: Array) -> Array:
	var f := make_frame(uid, cards[uid]["ctl"], ops, name_of(uid))
	for op in ops:
		if op["op"] != "choose":
			continue
		if not (String(op["sel"].get("kind", "unit")) in ["unit", "facedown", "backrow", "power", "field_card"]):
			return []
		if op.get("random", false):
			return []
		return choose_candidates(f, op)
	return []


func _target_label(uid: int, viewer: int) -> String:
	var inst: Dictionary = cards[uid]
	var owner_tag := "your" if inst["ctl"] == viewer else "opponent's"
	if inst["zone"] == "unit":
		return "%s %s (%d/%d, %s row col %d)" % [owner_tag, name_of(uid), atk_of(uid), def_of(uid),
			"front" if slot_row(inst["slot"]) == 0 else "back", slot_col(inst["slot"]) + 1]
	if inst["zone"] == "backrow" and not is_face_up(uid) and inst["ctl"] != viewer:
		return "%s set Spell/Trap (col %d)" % [owner_tag, inst["slot"] + 1]
	return "%s %s" % [owner_tag, name_of(uid)]


## Select all matching cards into a variable.
func _op_all(f: Dictionary, op: Dictionary) -> int:
	f["vars"][op["as"]] = select(f, op["sel"])
	return R.CONT


## Optional effect prompt ("You can ..."). "No" ends the frame.
func _op_confirm(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		if ans[0] == 1:
			return R.CONT
		add_log("%s declines %s." % [pname(f["ctl"]), f["label"]])
		return R.END
	if op.has("cond") and not eval_cond(f, op["cond"]):
		return R.END
	return ask(f, f["ctl"], "confirm", op.get("prompt", "Use %s?" % f["label"]),
		[{"v": 1, "label": "Yes"}, {"v": 0, "label": "No"}])


func _op_if(f: Dictionary, op: Dictionary) -> int:
	var branch: Array = op.get("then", []) if eval_cond(f, op["cond"]) else op.get("else", [])
	if not branch.is_empty():
		_splice(f, branch)
	return R.CONT


## Inserts ops right after the current op in this frame.
func _splice(f: Dictionary, ops: Array) -> void:
	var new_ops: Array = f["ops"].slice(0, f["pc"] + 1)
	new_ops += ops
	new_ops += f["ops"].slice(f["pc"] + 1)
	f["ops"] = new_ops


## Player picks one of several labelled op lists.
func _op_mode(f: Dictionary, op: Dictionary) -> int:
	var ans: Variant = take_answer(f)
	if ans != null:
		if int(ans[0]) == MODE_SKIP:
			add_log("%s: skipped." % f["label"])
			return R.END
		_take_mode(f, op, int(ans[0]))
		return R.CONT
	# Only options that can actually do something are offered (e.g. Auric's "Destroy a Spell/Trap"
	# while no Spell/Trap is set), so a cost is never paid for an impossible effect.
	var opts := []
	for i in op["options"].size():
		# An option may carry its own `cond` (Energy Dispel 140: "Destroy that card" only while that card is still
		# on the Field or resolving).
		if op["options"][i].has("cond") and not eval_cond(f, op["options"][i]["cond"]):
			continue
		if _option_possible(f, op["options"][i]["ops"]):
			opts.append({"v": i, "label": op["options"][i]["label"]})
	if opts.is_empty():
		add_log("%s: no effect can be applied." % f["label"])
		return R.END
	# Owner, 18 Nov: an optional effect's choice ("You can apply 1 of any Buff") offers Skip.
	if op.get("optional", false):
		opts.append({"v": MODE_SKIP, "label": "Skip"})
	# 2026-12-02 (owner: Heretic "brings up confirmation prompt when it doesn't need to, it should just let you
	# pick a card"): a choice with exactly one available effect and no Skip is not asked; that effect is taken.
	# A cancellable (lead) choice stays cancellable at the effect's own target choice (see _take_mode).
	if opts.size() == 1:
		_take_mode(f, op, int(opts[0]["v"]))
		return R.CONT
	return ask(f, f["ctl"], "mode", op.get("prompt", "Choose an effect."), opts, 1, 1, op.get("cancellable", false))


## Takes option `i` of mode op `op`. A deferred lead mode (MatchEngine._lead_choices) only records it for its
## mode_apply op; since 2026-12-02 the option's own leading target choices are asked now, with the mode's
## cancellability, so its card is picked (and can still be cancelled) before the cost is paid. mode_apply
## then applies the rest. Any other mode applies its option's ops at once.
func _take_mode(f: Dictionary, op: Dictionary, i: int) -> void:
	if not op.has("defer"):
		_splice(f, op["options"][i]["ops"])
		return
	f["vars"][op["defer"]] = i
	var opt_ops: Array = op["options"][i]["ops"]
	var lead := []
	while lead.size() < opt_ops.size() and opt_ops[lead.size()]["op"] == "choose" and not opt_ops[lead.size()].get("random", false):
		var c: Dictionary = opt_ops[lead.size()].duplicate()
		c["cancellable"] = op.get("cancellable", false)
		lead.append(c)
	if not lead.is_empty():
		f["vars"][op["defer"] + "_from"] = lead.size()
		_splice(f, lead)


## The answer value of the Skip option of an optional mode.
const MODE_SKIP := -1


## False when an option opens with a required target choice that has no legal target.
func _option_possible(f: Dictionary, ops: Array) -> bool:
	for o in ops:
		if o["op"] == "choose":
			return o.get("optional", false) or not select(f, o["sel"]).is_empty()
		return true
	return true


## Applies the option chosen earlier by a deferred lead mode (see MatchEngine._lead_choices).
func _op_mode_apply(f: Dictionary, op: Dictionary) -> int:
	var i: int = int(f["vars"].get(op["key"], -1))
	if i >= 0 and i < op["options"].size():
		_splice(f, (op["options"][i]["ops"] as Array).slice(int(f["vars"].get(op["key"] + "_from", 0))))
	return R.CONT


## Stop resolving unless the condition holds.
func _op_require(f: Dictionary, op: Dictionary) -> int:
	if op.has("var") and refs(f, "$" + op["var"]).is_empty():
		return R.END
	if op.has("cond") and not eval_cond(f, op["cond"]):
		add_log("%s: condition not met." % f["label"])
		return R.END
	return R.CONT


func _op_status(f: Dictionary, op: Dictionary) -> int:
	var n := eval_num(f, op.get("n", 1))
	var runes := false
	for u in refs(f, op["target"]):
		if op.get("unit_only", false) and not unit_on_field(u):
			continue                      # e.g. "the Unit that Destroyed it" when a Power/Trap did
		if on_field(u) or cards[u]["zone"] == "hand":
			if apply_status(u, op["s"], n, status_batch(f)) > 0 and op["s"] == "rune":
				runes = true
	# 2026-11-17 Energy Capture: applying a Rune opens a response window for the opponent.
	if runes:
		_splice(f, [{"op": "window", "event": {"name": "rune_applied", "player": f["ctl"],
			"text": "%s applies a Rune" % pname(f["ctl"])}}])
	return R.CONT


## Owner, 10 Dec 2026 (b) #9: Reveal (no longer a status): every target that is a set Spell/Trap is turned face up
## (GameCore.reveal_card); each one that was face down opens its "st_revealed" window (_queue_revealed).
func _op_reveal(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if reveal_card(u):
			_queue_revealed(f, u)
	return R.CONT


## 2026-12-09 sheet: Do Not Open Box (191, "If your opponent Reveals or Destroys this Trap") and Counter Transmutation
## (184, "If your Spell or Trap is Revealed or Destroyed") answer a set Spell/Trap `u` that an effect of frame `f` just
## turned face up with Reveal. The "st_revealed" response window mirrors "st_destroyed" (EffectEngine.destroy): one
## window per card revealed, opened for the player whose turn it is not (as every Trap window); the card is public now.
func _queue_revealed(f: Dictionary, u: int) -> void:
	window_queue.append({"name": "st_revealed", "self": u, "ctl": int(cards[u]["ctl"]), "by": int(f["src"]),
		"by_player": int(f["ctl"]), "player": active, "text": "%s revealed" % name_of(u),
		"slot": int(cards[u]["slot"]), "column": int(cards[u]["slot"])})


## 2026-11-17 (Pickpocket of the Marked Claw): removes `n` of status `s` from the targets.
func _op_unstatus(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op["target"]):
		if on_field(u) and status_count(u, op["s"]) > 0:
			decrement_status(u, op["s"], int(op.get("n", 1)))
			card_log(u, "§ loses %d %s." % [int(op.get("n", 1)), CardDB.status_name(String(op["s"]))])   # 2026-12-02: a face-down card stays unnamed
	return R.CONT


## 2026-11-17: sets a game-long mark on the frame's card (GameCore.mark).
func _op_mark(f: Dictionary, op: Dictionary) -> int:
	mark(f["src"], String(op["name"]))
	return R.CONT


## Gain/loss of ATK/DEF from a card effect; while Freaky Funday lasts, ATK and DEF are switched.
## L15: the modifier is stored as printed even while Sneaky Snunday is active. Snunday mirrors the
## unit's whole difference from base when its stats are read (GameCore.stat_breakdown), so the gain
## reads reversed this turn and as printed afterwards.
## Owner, 14 Dec 2026 (#25): where an ATK / DEF change of frame `f` comes from, kept on the change ("mods") so the
## details pane can merge the same effect's changes ("Krakeshin ×2 +12/+0") and show that effect's text on hover:
## "id" the source card's id, "fx" the effect (the frame's label: one per trigger or ability of the card) and "how"
## what set it off ("ability", the trigger's event name such as "summoned" or "moved", or "" for a played card).
func stat_mod_origin(f: Dictionary) -> Dictionary:
	var src: int = int(f["src"])
	if not cards.has(src):
		return {}
	var ev: Dictionary = f.get("event", {})
	var how := "ability" if f.get("is_ability", false) else String(ev.get("name", ""))
	return {"id": int(d(src)["id"]), "fx": String(f.get("label", "")), "how": how}


func _op_stat(f: Dictionary, op: Dictionary) -> int:
	var a := eval_num(f, op.get("atk", 0))
	var df := eval_num(f, op.get("def", 0))
	if swap_active():
		var t := a
		a = df
		df = t
	for u in refs(f, op["target"]):
		if not unit_on_field(u):
			continue
		var ua := a
		var ud := df
		if has_flag(u, "no_gain"):
			ua = mini(ua, 0)
			ud = mini(ud, 0)
		# `until`: "turn" (until the end of this turn), "field" (no stated duration: while it is on the Field, the
		# default) or "game" ("permanently": for the rest of this Duel, GameCore._reset_field_state keeps it).
		var mod := {"atk": ua, "def": ud, "until": op.get("until", "field"), "src": name_of(f["src"]) if f["src"] != -1 else "effect"}
		if f["src"] != -1:
			mod.merge(stat_mod_origin(f))   # owner, 14 Dec 2026: the details pane groups and explains the change by its effect
		cards[u]["mods"].append(mod)
		var rev := reversal_active()
		var span := " until end of turn" if op.get("until", "") == "turn" else (" permanently" if op.get("until", "") == "game" else "")
		add_log("%s %+d ATK / %+d DEF%s%s (now %d/%d)." % [name_of(u), ua, ud, span,
			", reversed by Sneaky Snunday this turn" if rev else "", atk_of(u), def_of(u)])
		var ev := {"k": "stat", "at": fx_pos(u), "atk": ua, "def": ud}
		if rev:
			ev["reversed"] = true                # presentation: the change reads mirrored this turn
		# F03-18: a chosen target shows a short arrow from the effect's source to it (both seats).
		if op["target"] is String and String(op["target"]).begins_with("$") and f["src"] != -1 and f["src"] != u:
			var from := fx_pos(f["src"])
			if not from.is_empty():
				ev["from"] = from
		add_fx(ev)
	return R.CONT


## Sets base ATK/DEF (and optionally Type/Race) for effect-determined units.
func _op_set_base(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op.get("target", "self")):
		if op.has("atk"):
			cards[u]["base_atk"] = eval_num(f, op["atk"])
		if op.has("def"):
			cards[u]["base_def"] = eval_num(f, op["def"])
		add_log("%s becomes %d/%d." % [name_of(u), atk_of(u), def_of(u)])
	return R.CONT


## HP change for a player from a card effect: negative = Damage, positive = Heal. Not reversed by
## Sneaky Snunday since 2026-10-18 (Damage and Healing are not "gains and losses").
func _op_hp(f: Dictionary, op: Dictionary) -> int:
	var n := eval_num(f, op["n"])
	var p := who(f, op.get("who", "self"))
	change_hp(p, n, " (%s)" % f["label"])
	return R.CONT


## AP gain/loss from a card effect. L15 (2026-11-05): Sneaky Snunday reverses ATK/DEF only, so AP is
## never reversed.
func _op_ap(f: Dictionary, op: Dictionary) -> int:
	var n := eval_num(f, op["n"])
	var p := who(f, op.get("who", "self"))
	if op.get("next_turn", false):
		# `uid`: the card whose effect it is (MatchView.persistent_effects shows its icon on the plate until the turn).
		players[p]["ap_next"].append({"n": n, "src": f["label"], "uid": int(f["src"])})
		add_log("%s will %s %d AP at the start of their next turn (%s)." % [pname(p), "gain" if n > 0 else "lose", absi(n), f["label"]])
	else:
		change_ap(p, n, " (%s)" % f["label"])
	return R.CONT


func _op_draw(f: Dictionary, op: Dictionary) -> int:
	draw_cards(who(f, op.get("who", "self")), eval_num(f, op.get("n", 1)))
	return R.CONT


func _op_move(f: Dictionary, op: Dictionary) -> int:
	# "Exhaust this unit: ..." (`cost`): a source that already left the Field cannot pay, so the
	# effect ends instead of pulling the card out of a pile (review 2026-10-17).
	if op.get("cost", false) and op["target"] == "self" and cards.has(f["src"]) and not on_field(f["src"]):
		add_log("%s is no longer on the Field, so its effect ends." % name_of(f["src"]))
		return R.END
	for u in refs(f, op["target"]):
		# `from_field` ("..., then Exhaust this Unit", Void Basilisk): a card that already left the Field
		# is not pulled out of a pile.
		if op.get("from_field", false) and not on_field(u):
			continue
		# FB-9 (Void Basilisk, owner 3 Dec 2026): `unless_material`: a card chosen as one of the frame's
		# Fusion materials is not moved here (the Tribute takes it); `from_zones`: only a card in one of
		# these zones moves (the "then Exhaust this Unit" after it was Tributed to Spent).
		if op.get("unless_material", false) and u in f["vars"].get("fmats", []):
			continue
		if op.has("from_zones") and not (String(cards[u]["zone"]) in op["from_zones"]):
			continue
		var from: String = cards[u]["zone"]
		var was_public := not (from in HIDDEN_PILES)
		if from == "backrow" and not is_face_up(u):
			was_public = false
		var label := public_label(u)
		var xfx := {}
		if op["to"] == "exhaust":
			# Presentation only (F03-16). A card in a hidden pile is identified to its owner and to the
			# effect's controller, who chose it from the revealed pile; everyone else sees a card back.
			var owner0: int = cards[u]["owner"]
			xfx = {"k": "exhaust", "p": owner0, "from": from, "at": fx_pos(u)}
			xfx.merge(fx_identity(u, [0, 1] if was_public else [owner0, f["ctl"]]))
		var hfx := {}
		if op["to"] == "hand":
			# QA final (L1 cue "card_return"): a card added to a Hand. Public: whose Hand and from where;
			# its identity only for the seats that could see it (everyone when it was public, else its
			# owner and the effect's controller, who chose it from the revealed pile).
			var owner1: int = cards[u]["owner"]
			hfx = {"k": "to_hand", "p": owner1, "from": from, "at": fx_pos(u)}
			hfx.merge(fx_identity(u, [0, 1] if was_public else ([owner1] if owner1 == f["ctl"] else [owner1, f["ctl"]])))
		if from == "unit" or from == "backrow" or from == "power":
			_leave_field(u, op["to"], "effect", f)
		else:
			move_to_pile(u, op["to"])
		if not hfx.is_empty() and cards[u]["zone"] != "hand":
			hfx = {}                          # an Extra Deck card goes back to the Extra Deck instead
		var owner: int = cards[u]["owner"]
		var dest_name: String = {"draw_top": "the top of Draw"}.get(op["to"], op["to"].capitalize())
		if op["to"] == "exhaust" and cards[u]["zone"] == "spent":
			xfx = {}                          # Dimension Traveller sent it to the bottom of Spent instead
			dest_name = "the bottom of Spent"
		if was_public:
			add_log("%s moves from %s to %s." % [label, from.capitalize(), dest_name])
		else:
			# Hidden source pile: the opponent learns only that a card moved.
			add_log("%s moves a card from %s to %s." % [pname(owner), from.capitalize(), dest_name],
				{owner: "%s moves from %s to %s." % [name_of(u), from.capitalize(), dest_name]})
		if not xfx.is_empty():
			add_fx(xfx)
		if not hfx.is_empty():
			add_fx(hfx)
	return R.CONT


## Destroys the target cards (`target`, then `and`: two lists destroyed as one, The Great Leviathan's Spells/Traps
## and Powers).
func _op_destroy(f: Dictionary, op: Dictionary) -> int:
	var targets := refs(f, op["target"])
	if op.has("and"):
		targets += refs(f, op["and"]).filter(func(u): return not (u in targets))
	if _dome_window(f, targets):
		return R.STAY                     # the Trap window first; this op then runs again
	# D13: a Warrior's controller first chooses whether its Man's Best Friend saves it (the op then runs again).
	if ask_guards(f, targets.filter(func(u): return unit_on_field(u)), "effect") == R.WAIT:
		return R.WAIT
	var guards := take_guards(f)
	if not guards.is_empty():
		# All are destroyed at the same time, so a Man's Best Friend this effect also destroys can still save
		# its Warrior: a Warrior it is saving goes first, before the dog itself leaves.
		var saved := targets.filter(func(u): return int(guards.get(u, -1)) != -1)
		targets = saved + targets.filter(func(u): return not (u in saved))
	var shield: Array = f["vars"].get("_dome_shield", [])
	# Owner, 14 Dec 2026 (#23): a chosen card that left the Field before this destruction resolved fizzles (one cue).
	if not targets.is_empty() and targets.all(func(u): return not on_field(u)) and String(op["target"]).begins_with("$"):
		fizzle_fx(-1, "gone", int(f["ctl"]))
	for u in targets:
		if on_field(u):
			if cards[u]["zone"] in ["backrow", "power"] and int(cards[u]["ctl"]) in shield:
				var lab := public_label(u)
				add_log("%s is not destroyed (Mithral Dome)." % (lab.substr(0, 1).to_upper() + lab.substr(1)))
				fizzle_fx(u, "dome")      # owner, 14 Dec 2026 (#23)
				continue
			var fizzles := fizzle_n
			var done := destroy(u, "effect", f["src"], f["ctl"], {}, int(guards.get(u, -1)))
			# "Destroy this Unit, ...": if the cost was prevented, nothing else happens. `keep_going`: the
			# destruction comes last ("..., then Destroy this Unit", Seppuku), so the rest still runs.
			if not done and op["target"] == "self" and not op.get("keep_going", false):
				add_log("%s was not destroyed, so its effect ends." % name_of(u))
				if fizzle_n == fizzles:
					fizzle_fx(u, "protected")   # #23: the effect fizzles (once: destroy() may have shown it already)
				return R.END
	return R.CONT



## Mithral Dome (192, 2026-11-18, a Trap): "If an Effect is activated that Destroys a Spell/Trap/Power: Destroy
## this card instead." Owner ruling: when an effect would destroy one or more of its controller's Spells, Traps
## or Powers, they ALL survive that effect and the Dome is destroyed instead (its controller's cards only).
## Before a destroy op of frame `f` destroys any Spell/Trap/Power of the Trap responder (the opponent of the
## active player, as every Trap window), a "st_would_destroy" response window opens for them; again later in
## the same effect only for cards not offered yet. Activating the Dome there (SpecialOps._op_dome_shield) adds
## its controller to the frame's `_dome_shield`, which every destroy op of this effect then honours. The window
## is matched to its frame by `_dome_id` (frames are deep-copied for the bot's look-ahead, so no shared
## reference is used). True when the window was pushed.
func _dome_window(f: Dictionary, targets: Array) -> bool:
	var p := opp(active)
	if int(f["ctl"]) == p or p in f["vars"].get("_dome_shield", []):
		return false                      # a Trap answers the opponent's effects only
	var seen: Array = f["vars"].get("_dome_seen", [])
	var victims := targets.filter(func(u): return on_field(u) and cards[u]["zone"] in ["backrow", "power"] and int(cards[u]["ctl"]) == p)
	if victims.filter(func(u): return not (u in seen)).is_empty():
		return false
	for u in victims:
		if not (u in seen):
			seen.append(u)
	f["vars"]["_dome_seen"] = seen

	dome_seq += 1
	f["vars"]["_dome_id"] = dome_seq
	var src: int = int(f["src"])
	var who_txt := public_label(src) if cards.has(src) else "An effect"
	var ev := {"name": "st_would_destroy", "player": int(f["ctl"]), "ctl": p, "card": src, "victims": victims,
		"dome_id": dome_seq, "text": "%s destroys your Spell/Trap/Power" % (who_txt.substr(0, 1).to_upper() + who_txt.substr(1))}
	push_frame(make_frame(-1, p, [{"op": "window", "event": ev}], "response window", ev))
	return true


func _op_stance(f: Dictionary, op: Dictionary) -> int:

	for u in refs(f, op["target"]):
		if unit_on_field(u):
			_flip_stance(u)
	return R.CONT


## 2026-12-09 status sheet, Paralyse: "This Unit cannot declare an Attack, change Stance or move Zone." Owner: a
## Paralysed unit cannot change its Stance even when an Effect would force it (was: a forced change still happened).
func _flip_stance(u: int) -> void:
	if status_count(u, "paralyse") > 0:
		add_log("%s is Paralysed and cannot change Stance." % name_of(u))
		return
	if has_flag(u, "no_defense") and cards[u]["stance"] == "atk":
		add_log("%s cannot be in Defense stance." % name_of(u))
		return
	if cards[u]["stance"] == "def" and attack_stance_locked(u):
		add_log("%s cannot be in Attack stance while it is protected by a Dragon." % name_of(u))
		return
	cards[u]["stance"] = "def" if cards[u]["stance"] == "atk" else "atk"
	add_log("%s changes to %s stance." % [name_of(u), "Defense" if cards[u]["stance"] == "def" else "Attack"])
	add_fx({"k": "stance", "at": fx_pos(u), "to": cards[u]["stance"]})


## Ends a used Spell/Trap: to Spent (or Exhaust if it says so).
func _op_finish_card(f: Dictionary, op: Dictionary) -> int:
	for u in refs(f, op.get("target", "self")):
		_finish_used_card(u, f)
	return R.CONT


## Sends used Spell/Trap `u` from the Field or from limbo (a cast Spell resolving) to Spent, or to
## Exhaust if it says so. A card already in a pile is left where it is.
func _finish_used_card(u: int, f: Dictionary) -> void:
	if on_field(u):
		var dest := "exhaust" if has_flag_raw(u, "exhaust_on_spent") else "spent"
		_leave_field(u, dest, "used", f)
	elif cards[u]["zone"] == "limbo":
		move_to_pile(u, "exhaust" if has_flag_raw(u, "exhaust_on_spent") else "spent")


## L19 (owner, 2026-11-05: "the fusion card should already be destroyed by the time the fusion
## happens"): when a Spell or Trap's own effect summons a unit (Fusion Ceremony, Ambush, Saviour
## Appears), the card is used up as the summon commits: it goes to its pile before the materials are
## tributed or the unit lands, so it is never a target of the summoned unit's On Summon effects. The
## rest of its effect still resolves; its closing finish_card then has nothing left to do.
func _release_resolving_source(f: Dictionary) -> void:
	var src: int = f["src"]
	if src == -1 or not cards.has(src) or not (category(src) in ["spell", "trap"]):
		return
	var z: String = cards[src]["zone"]
	if z == "limbo" or (z == "backrow" and is_face_up(src)):
		_finish_used_card(src, f)

