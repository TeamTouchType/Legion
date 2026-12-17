class_name MatchView
extends RefCounted
## Builds the redacted state a given player may see. This is what is sent over the
## network and what the UI renders, so hidden information never leaves the authority:
## opponent Hand/Draw/Spent/Exhaust/Extra contents and unrevealed set cards are
## reduced to counts or anonymous placeholders, and choice options are referred to
## by index rather than by card uid.


static func build(m: MatchEngine, viewer: int) -> Dictionary:
	var ps := []
	for p in 2:
		ps.append(_player_view(m, p, viewer))
	var v := {
		"you": viewer, "turn": m.turn, "active": m.active, "phase": m.phase, "winner": m.winner,
		"first_turn": m.turn == 1, "reversal": m.reversal_active(), "players": ps,
		"battle_blocked": m.battle_blocked(m.active),   # FB-11 (3 Dec): Instant Gratification's next turn
		"pending": _pending_view(m, viewer), "log": log_for(m, viewer),
		"resolving": not m.stack.is_empty(),
	}
	v["actions"] = actions_for(m, viewer)
	v["extra_avail"] = extra_availability(m, viewer, v["actions"])
	if viewer == 0 or viewer == 1:
		v["mastery_plays"] = mastery_plays(m, viewer)
	return v


## Card collection (10 Dec 2026): seat p's card mastery plays this game, card id (String) -> plays: the cards it played
## from its Hand (GameCore.played) and the units it summoned from its Extra Deck. A network client counts these for
## its own seat (StatsObserver).
static func mastery_plays(m: GameCore, p: int) -> Dictionary:
	var out := {}
	for src in [m.played, m.summoned_extra]:
		if p < src.size():
			for id in src[p]:
				out[str(int(id))] = int(out.get(str(int(id)), 0)) + int(src[p][id])
	return out


## A2: the view of a spectator, the third redaction mode. `orient` is the seat drawn at the bottom
## (sent as "you"). `as_seat` is the player who allowed this spectator to see their cards, or -1:
## with -1 nothing hidden from either player is included (no hand, pile contents, face-down
## identities or private log lines: exactly what is public to everyone); with a seat it shows that
## player's hidden information too, in their orientation. Either way it carries no prompt (choice
## options, effect descriptions) and no actions: a spectator only watches.
static func build_spectator(m: MatchEngine, orient: int, as_seat: int = -1) -> Dictionary:
	var vis := as_seat if as_seat in [0, 1] else -1
	if vis != -1:
		orient = vis
	var ps := []
	for p in 2:
		ps.append(_player_view(m, p, vis))
	return {
		"you": clampi(orient, 0, 1), "turn": m.turn, "active": m.active, "phase": m.phase, "winner": m.winner,
		"first_turn": m.turn == 1, "reversal": m.reversal_active(), "players": ps,
		"battle_blocked": m.battle_blocked(m.active),
		"pending": _spectator_pending(m, vis), "log": log_for(m, vis),
		"resolving": not m.stack.is_empty(), "actions": [], "extra_avail": {"any": false, "methods": []},
		"spectator": true, "sees": vis,
	}


## A pending choice as a spectator sees it: who is deciding and what kind of decision (public),
## never its options or text, and never "mine".
static func _spectator_pending(m: MatchEngine, vis: int) -> Dictionary:
	var pd: Dictionary = m.pending
	if pd.is_empty():
		return {}
	var wait := {"id": pd["id"], "mine": false, "player": pd["player"], "kind": pd["kind"],
		"prompt": "%s is %s" % [m.pname(pd["player"]), _public_kind(pd["kind"])]}
	_add_source(m, pd, vis, wait)
	return wait


## F03-08: what can be summoned from the viewer's Extra Deck right now, by method, so the Extra
## pile cue is never mistaken for Fusion-specific proof. {"any": bool, "methods": [...]} where a
## method is {"kind": "arcane" | "spirit", "uid": Extra unit} or {"kind": "fusion", "t": command,
## "via": method card, "idx": ability index, "targets": [Fusion units]}. Only the viewer's own
## cards appear, and only while the viewer can act.
static func extra_availability(m: MatchEngine, viewer: int, actions: Array) -> Dictionary:
	var methods := []
	var seen := {}
	var extra: Array = m.players[viewer]["extra"]
	for a in actions:
		if a.get("ok", false) and String(a["t"]) in ["arcane", "spirit"] and int(a["uid"]) in extra and not seen.has(a["uid"]):
			seen[a["uid"]] = true
			methods.append({"kind": a["t"], "uid": a["uid"]})
	var can_act := m.winner == -1 and m.pending.is_empty() and m.stack.is_empty() and m.active == viewer
	if can_act:
		for fm in m.fusion_methods(viewer):
			methods.append({"kind": "fusion", "t": fm["t"], "via": fm["uid"], "idx": fm.get("idx", -1), "targets": fm["targets"]})
	return {"any": not methods.is_empty(), "methods": methods}


## Whether `viewer` may see the identity of card `uid`.
static func can_see(m: MatchEngine, uid: int, viewer: int) -> bool:
	var inst: Dictionary = m.cards[uid]
	match inst["zone"]:
		"unit", "power", "limbo":
			return true
		"backrow":
			return inst["ctl"] == viewer or m.is_face_up(uid)
		_:
			return inst["owner"] == viewer


static func card_view(m: MatchEngine, uid: int, viewer: int) -> Dictionary:
	var inst: Dictionary = m.cards[uid]
	if not can_see(m, uid, viewer):
		return {"hidden": true, "zone": inst["zone"], "slot": inst["slot"], "ctl": inst["ctl"]}
	var df := m.d(uid)
	var v := {
		"uid": uid, "id": df["id"], "name": df["name"], "category": df["category"],
		"cost_kind": df["cost_kind"], "cost_text": m.cost_text(uid),
		"cost": m.extra_cost(uid) if df["cost_kind"] in ["arcane", "spirit"] else m.current_cost(uid),
		"printed_cost": df["cost"], "zone": inst["zone"], "slot": inst["slot"], "owner": inst["owner"], "ctl": inst["ctl"],
		# Owner, 18 Nov: status help reads "your turn" / "your opponent's turn" (null for a spectator).
		"mine": (int(inst["ctl"]) == viewer) if viewer in [0, 1] else null,
		"face_up": m.is_face_up(uid), "statuses": inst["st"].duplicate(), "runes": inst["runes"],
		"text": _rules_text(df), "text_parts": rules_parts(df), "support": CardScripts.support_status(df["id"]), "art": df["art"],
		"keywords": df["keywords"],
	}
	_add_transform(v, df)
	# Owner, 11 Dec 2026: where the cost's changes come from (the details pane lists them as it lists ATK / DEF's).
	var cp := m.cost_parts(uid)
	if not cp.is_empty():
		v["cost_parts"] = cp
	# Card collection (10 Dec 2026): the owner's copy cosmetics (finish, alt art, border), seen by every viewer.
	if inst.has("look"):
		v.merge(inst["look"])
	# L11: a unit on the Field showing a copied unit's art (Loak / Mimic): every renderer draws `art_id`.
	if inst["zone"] == "unit" and m.art_id(uid) != int(df["id"]):
		v["art_id"] = m.art_id(uid)
	var abs: Array = m.script_of(uid).get("abilities", [])
	if not abs.is_empty():
		v["abilities"] = ability_views(abs)
	if m.is_unit(uid):
		v["race"] = m.unit_race(uid)
		v["type"] = m.unit_type(uid)
		v["printed_atk"] = df["atk"]
		v["printed_def"] = df["def"]
		# The base an effect set (Loak / Mimic copying a unit, Roma, Mirrorflesh, set_base), only when
		# one did: the details pane's "Base" reads it. Safe: a card the viewer cannot see returned above.
		if inst["base_atk"] != null:
			v["base_atk"] = m.base_atk(uid)
		if inst["base_def"] != null:
			v["base_def"] = m.base_def(uid)
		if inst["zone"] == "unit":
			var items := []
			var b := m.stat_breakdown(uid, items)
			v["atk"] = b["atk"]
			v["def"] = b["def"]
			v["stat_parts"] = b["parts"]
			v["stat_items"] = items   # owner, 14 Dec 2026 (#25): the same changes by source and effect (details pane)
			v["stance"] = inst["stance"]
			v["protected"] = m.is_protected(uid)
			v["protecting"] = m.protected_by(uid) != -1   # F03-23: front unit with a friendly unit right behind it
			v["attacked"] = inst["attacked_turn"] == m.turn
			v["new"] = inst["summoned_turn"] == m.turn
			v["controlled_until"] = inst["control_until"]
		else:
			v["atk"] = m.base_atk(uid) if df["atk"] != null or inst["base_atk"] != null else null
			v["def"] = m.base_def(uid) if df["def"] != null or inst["base_def"] != null else null
	if inst["zone"] == "backrow":
		v["set_by_you"] = inst["ctl"] == viewer
	# Rewards v2 (design/quick-specs/rewards-v2-upgrades.md): the copy's upgrade stamps and whether each
	# was used this game. Only here, past the can_see check above, so a hidden card never shows them.
	var used: Array = inst.get("upgrades_used", [])
	v["upgrades"] = inst.get("upgrades", []).map(func(k): return {"key": String(k), "used": k in used})
	return v


## A card definition shown outside a match instance (e.g. opened from the game log), with the
## same fields card_view() gives a visible card so it renders identically.
static func def_view(id: int) -> Dictionary:
	var df := CardDB.get_def(id)
	var v := {
		"uid": -2000 - id, "id": id, "name": df["name"], "category": df["category"],
		"cost_kind": df["cost_kind"], "cost_text": CardDB.cost_label(df), "cost": df["cost"],
		"printed_cost": df["cost"], "zone": "pile", "slot": -1, "owner": -1, "ctl": -1,
		"face_up": true, "statuses": {}, "runes": 0,
		"text": _rules_text(df), "text_parts": rules_parts(df), "support": CardScripts.support_status(id), "art": df["art"],
		"keywords": df["keywords"],
	}
	_add_transform(v, df)
	var abs: Array = CardScripts.get_entry(id).get("abilities", [])
	if not abs.is_empty():
		v["abilities"] = ability_views(abs)
	if CardDB.is_unit_category(df["category"]):
		v["race"] = df["race"]
		v["type"] = df["type"]
		v["printed_atk"] = df["atk"]
		v["printed_def"] = df["def"]
		v["atk"] = df["atk"]
		v["def"] = df["def"]
	return v


## Display view of a card summary (Series.card_summary) for menus, rewards, decks and the
## spotlight: a full card face with no game instance behind it. Carries the same `text_parts`
## (rules by timing) and `abilities` as def_view, so its details read identically (M6).
static func summary_view(c: Dictionary) -> Dictionary:
	var kind := "ap"
	match c["category"]:
		"fusion": kind = "fusion"
		"arcane": kind = "arcane"
		"spirit": kind = "spirit"
	var d := CardDB.get_def(c["id"])
	var printed = d["cost"]
	var v := {"uid": -1000 - c["id"], "id": c["id"], "name": c["name"], "category": c["category"], "cost_kind": kind,
		"cost_text": c["cost_text"], "cost": printed if printed != null else 0, "printed_cost": printed,
		"race": c["race"], "type": c["type"], "atk": c["atk"], "def": c["def"], "printed_atk": c["atk"], "printed_def": c["def"],
		"text": c["text"], "text_parts": rules_parts(d), "keywords": d["keywords"], "support": c["support"],
		"art": d["art"], "statuses": {}, "runes": 0, "zone": "pile"}
	_add_transform(v, d)
	# M6: the rules split by timing and the activated abilities, exactly as def_view / card_view give
	# them, so every inspect entry point draws the same coloured sections for a card.
	var abs: Array = CardScripts.get_entry(int(c["id"])).get("abilities", [])
	if not abs.is_empty():
		v["abilities"] = ability_views(abs)
	return v


## L23: `transforms_into` (the id of the card it transforms into) on a view of a card with a Transform section.
## 2026-12-09 batch 4: a card with several versions (a Domain Tesseract base) has `transform_options` (their ids)
## instead.
static func _add_transform(v: Dictionary, df: Dictionary) -> void:
	var nxt = df.get("transforms_into")
	if nxt != null:
		v["transforms_into"] = int(nxt)
	var opts: Array = df.get("transform_options", [])
	if nxt == null and not opts.is_empty():
		v["transform_options"] = opts.map(func(o): return int(o))


static func _rules_text(df: Dictionary) -> String:
	var lines := []
	for part in rules_parts(df):
		lines.append("%s: %s" % [part["k"], part["t"]])
	return "\n".join(lines)


## Rules text split by timing (F02-08): [{"k": "On Summon", "t": "..."}, ...] in the sheet's column
## order. 2026-12-03 (owner): one titled block per sheet column, no "[On Field]" prefix: Condition,
## Tribute Materials (Fusion), On Activation (Spell, Trap, Power) or On Summon (Units), Start of Turn,
## Once Per Turn, Ongoing, On Leave (was On Destruction), then Transform. A definition without the split
## timings (an older test fixture) keeps its On Field text under "Ongoing".
static func rules_parts(df: Dictionary) -> Array:
	var out := []
	var cat := String(df.get("category", ""))
	var material := String(df.get("material", ""))
	if df["condition"] != "" and not (cat == "fusion" and df["condition"] == material):
		out.append({"k": PART_CONDITION, "t": df["condition"]})
	if cat == "fusion" and material != "":
		out.append({"k": PART_MATERIALS, "t": material})
	if df["on_summon"] != "":
		out.append({"k": PART_ACTIVATION if cat in ["spell", "trap", "power"] else PART_SUMMON, "t": df["on_summon"]})
	if df.has("ongoing"):
		for pair in [[PART_START, "start_turn"], [PART_ONCE, "once_per_turn"], [PART_ONGOING, "ongoing"]]:
			if String(df.get(pair[1], "")) != "":
				out.append({"k": pair[0], "t": String(df[pair[1]])})
	elif df["on_field"] != "":
		out.append({"k": PART_ONGOING, "t": df["on_field"]})
	if df["on_destruction"] != "":
		out.append({"k": PART_LEAVE, "t": df["on_destruction"]})
	# L23: the Transform section, apart from the timings (like a Fusion's Materials), last.
	if String(df.get("transform", "")) != "":
		out.append({"k": TRANSFORM_PART, "t": String(df["transform"])})
	return out


## L23: the caption of a card's Transform section in text_parts.
const TRANSFORM_PART := "Transform"
## 2026-12-03: the rules section captions (rules_parts), one per sheet column.
const PART_CONDITION := "Condition"
const PART_MATERIALS := "Tribute Materials"
const PART_ACTIVATION := "On Activation"
const PART_SUMMON := "On Summon"
const PART_START := "Start of Turn"
const PART_ONCE := "Once Per Turn"
const PART_ONGOING := "Ongoing"
const PART_LEAVE := "On Leave"


## Activated abilities with their short button label and full description (F02-04).
static func ability_views(abs: Array) -> Array:
	var shorts := []
	for ab in abs:
		shorts.append(CardScripts.short_label(String(ab["label"])))
	var out := []
	for i in abs.size():
		var sh: String = shorts[i]
		if shorts.count(sh) > 1:
			sh = "%s %d" % [sh, shorts.slice(0, i + 1).count(shorts[i])]
		var cost: Dictionary = abs[i].get("cost", {})
		out.append({"label": String(abs[i]["label"]), "short": sh, "opt": abs[i].get("opt", false),
			"ap": int(cost.get("ap", 0)), "hp": int(cost.get("hp", 0))})
	return out


static func _player_view(m: MatchEngine, p: int, viewer: int) -> Dictionary:
	var pl: Dictionary = m.players[p]
	var v := {
		"name": pl["name"], "hp": pl["hp"], "max_hp": int(pl.get("max_hp", GameCore.START_HP)), "ap": pl["ap"],
		"ap_start": pl.get("ap_start", pl["ap"]), "ap_peak": pl.get("ap_peak", pl["ap"]),
		"counts": {"hand": pl["hand"].size(), "draw": pl["draw"].size(), "spent": pl["spent"].size(),
			"exhaust": pl["exhaust"].size(), "extra": pl["extra"].size()},
		"units": [], "backrow": [], "powers": [],
		"ap_next": pl["ap_next"].duplicate(true) if p == viewer else [],
		"effects": persistent_effects(m, p),
	}
	if p == viewer:
		v["trap_pass"] = m.passing_traps(p)   # D13: own seat only (the opponent never learns it)
		v["trap_prompts"] = m.trap_prompt_mode(p)   # J6: own seat only too
	for z in ["units", "backrow", "powers"]:
		for uid in pl[z]:
			v[z].append(null if uid == -1 else card_view(m, uid, viewer))
	if p == viewer:
		for z in ["hand", "spent", "exhaust"]:
			v[z] = pl[z].map(func(u): return card_view(m, u, viewer))
		# 2026-12-10 (owner): the Hand cards an effect forbids playing (GameCore.effect_block_reason), own seat only;
		# the hand draws them with a steady red border.
		v["hand_blocked"] = pl["hand"].filter(func(u): return m.effect_block_reason(p, u) != "")
		# M8: the Extra Deck has no order of its own; it lists in catalogue order (kind first).
		v["extra"] = _catalogue_uids(m, pl["extra"]).map(func(u): return card_view(m, u, viewer))
		# Own Draw inspection: contents in a display order unrelated to the real order.
		var shown: Array = pl["draw"].duplicate()
		shown.sort()
		v["draw_inspect"] = shown.map(func(u): return card_view(m, u, viewer))
	return v


## Owner, 10 Dec 2026: the cards whose Ongoing effect restricts the OPPONENT of their controller while they are on
## the Field (and not Debilitated): Demented Apparition (147, attacks must go to it), Owlbear Druid (189, units of
## its Race cannot attack), Succubus Harpie (221, a Sacrifice costs 1 AP).
const OPP_ONGOING_IDS := [147, 189, 221]


## Owner, 10 Dec 2026: the effects affecting player `p` that the Field does not show, for the icons beside their
## plate (PlayerPlate.effects). Every one is public (each was logged as it began):
##   "next_turn": an effect waiting for the start of p's next turn: a delayed effect (Instant Gratification), an AP
##                change promised for it (Delayed Gratification, a destroyed Succubus Harpie) or a revive (Dante);
##   "this_turn": Instant Gratification's "cannot enter Battle Phase this turn" after it resolved;
##   "ongoing":   an OPP_ONGOING_IDS card of p's opponent on the Field.
## Entries {"id": card id, "uid", "name", "when"} (plus "race" for Owlbear Druid), one per card and timing, in that
## order. Read-only.
static func persistent_effects(m: MatchEngine, p: int) -> Array:
	var out := []
	var seen := {}
	var pl: Dictionary = m.players[p]
	var add := func(uid: int, when: String) -> void:
		var k := "%d|%s" % [uid, when]
		if uid < 0 or not m.cards.has(uid) or seen.has(k):
			return
		seen[k] = true
		out.append({"id": int(m.cards[uid]["id"]), "uid": uid, "name": m.name_of(uid), "when": when})
	for later in pl.get("delayed_ops", []):
		add.call(int(later.get("src", -1)), "next_turn")
	for item in pl.get("delayed", []):
		add.call(int(item.get("uid", -1)), "next_turn")
	for mod in pl.get("ap_next", []):
		add.call(int(mod.get("uid", -1)), "next_turn")
	if m.battle_blocked(p):
		add.call(int(pl.get("no_battle_src", -1)), "this_turn")
	for u in m.field_units(1 - p):
		if int(m.cards[u]["id"]) in OPP_ONGOING_IDS and not m.is_debilitated(u):
			add.call(u, "ongoing")
			if int(m.cards[u]["id"]) == 189:
				out[-1]["race"] = m.unit_race(u)
	return out


## M8: instance uids sorted by their card's catalogue position (CardDB.catalogue_rank), then uid.
static func _catalogue_uids(m: MatchEngine, uids: Array) -> Array:
	var rank := CardDB.catalogue_rank()
	var out := uids.duplicate()
	out.sort_custom(func(a, b):
		var ra: int = rank.get(int(m.cards[a]["id"]), 1 << 30)
		var rb: int = rank.get(int(m.cards[b]["id"]), 1 << 30)
		return ra < rb if ra != rb else int(a) < int(b))
	return out


static func _pending_view(m: MatchEngine, viewer: int) -> Dictionary:
	var pd: Dictionary = m.pending
	if pd.is_empty():
		return {}
	if pd["player"] != viewer:
		var wait := {"id": pd["id"], "mine": false, "player": pd["player"], "kind": pd["kind"],
			"prompt": "Waiting for %s: %s" % [m.pname(pd["player"]), _public_kind(pd["kind"])]}
		_add_source(m, pd, viewer, wait)
		return wait
	var opts := []
	for i in pd["options"].size():
		var o: Dictionary = pd["options"][i]
		var ov := {"i": i, "label": o["label"]}
		if o.has("preview"):
			ov["preview"] = o["preview"]
		if o.has("value"):
			ov["value"] = o["value"]          # e.g. a Spirit material's current cost (F03-04)
		if o.has("slot"):
			ov["slot"] = o["slot"]
			ov["zone"] = o["zone"]
		# Owner bug of 8 Dec 2026 (An Auspicious Premonition 235): a declared card name shows the card of that name in
		# the chooser's own deck (SpecialOps.declarable_cards), e.g. the Fire Basic Mage rather than the Water one.
		if int(o.get("def_id", -1)) >= 0:
			ov["card"] = def_view(int(o["def_id"]))
		if o.has("uid") and m.cards.has(o["uid"]):
			var u: int = o["uid"]
			var inst: Dictionary = m.cards[u]
			if inst["zone"] in ["unit", "backrow", "power"]:
				ov["ref"] = {"p": inst["ctl"], "zone": inst["zone"], "slot": inst["slot"]}
			# The chooser sees the card itself (whole hidden pile shown for the selection).
			if can_see(m, u, viewer) or pd.get("reveal_pile", false):
				var cv := card_view(m, u, viewer) if can_see(m, u, viewer) else _forced_view(m, u, viewer)
				ov["card"] = cv
			# Owner, 17 Dec 2026 (#2): an order of triggered effects names the text each card reacts with.
			if pd.get("reaction", false) and can_see(m, u, viewer):
				ov["effect"] = reaction_text(m, u, String(o.get("when", "")), String(o.get("upgrade", "")))
		opts.append(ov)
	var out := {"id": pd["id"], "mine": true, "player": viewer, "kind": pd["kind"], "prompt": pd["prompt"],
		"options": opts, "min": pd["min"], "max": pd["max"], "cancellable": pd["cancellable"],
		"min_total": pd.get("min_total", 0)}
	_add_source(m, pd, viewer, out)
	_add_placing(m, pd, viewer, out)
	if pd.has("total_required"):
		out["total_required"] = pd["total_required"]
		out["total_exact"] = pd.get("total_exact", false)
	if pd["kind"] == "trap_response" and pd.has("event"):
		out["cause"] = _cause_refs(m, pd["event"])
		var tgts := event_targets(m, pd)
		if not tgts.is_empty():
			out["cause"]["targets"] = tgts   # N batch: the answered effect's chosen targets (public)
		out["mentions"] = event_cards(m, pd["event"], viewer)
	# #2 (owner, 17 Dec 2026): effects reacting to an event (an order of triggered effects, a triggered effect's choice to
	# be used, Man's Best Friend's guard) show what they react to and the reacting card, as a Trap prompt does.
	if pd.get("reaction", false):
		out["reaction"] = true
		var rev: Dictionary = pd.get("event", {})
		if not rev.is_empty():
			out["cause"] = _cause_refs(m, rev)
			out["mentions"] = event_cards(m, rev, viewer)
		var r := int(pd.get("reactor", -1))
		if m.cards.has(r) and can_see(m, r, viewer):
			out["reactor"] = card_view(m, r, viewer)
			out["reactor_effect"] = reaction_text(m, r, String(pd.get("react_when", "")), String(pd.get("react_upgrade", "")))
	# L23: a Transform prompt shows the unit beside the card it becomes (both public information).
	if pd["kind"] == "transform" and m.cards.has(int(pd.get("source", -1))) and pd.has("transform_to"):
		out["transform_to"] = int(pd["transform_to"])
		out["mentions"] = [{"role": "transform_from", "card": card_view(m, int(pd["source"]), viewer)},
			{"role": "transform_to", "card": def_view(int(pd["transform_to"]))}]
	# The card itself, so the input panel can show it wherever it is (a resolving Spell is in no
	# pile the viewer's player view lists). Given only with source_uid, i.e. when visible.
	if out.has("source_uid"):
		out["source_card"] = card_view(m, int(out["source_uid"]), viewer)
	return out


## G03: the cards a response window is about, in reading order, each {"role", "card"}: the attacker
## and its target ({"role": "direct", "p": the defending seat} for a direct attack), or the card
## summoned / activated / destroyed. A card the viewer may not see is its hidden view (the back,
## never its identity), so the panel shows it without revealing it.
static func event_cards(m: MatchEngine, ev: Dictionary, viewer: int) -> Array:
	var out := []
	var add := func(uid: int, role: String) -> void:
		if uid != -1 and m.cards.has(uid):
			out.append({"role": role, "card": card_view(m, uid, viewer)})
	var what := String(ev.get("name", ""))
	if what == "attack":
		add.call(int(ev.get("attacker", -1)), "attacker")
		var t := int(ev.get("target", -1))
		if t != -1:
			add.call(t, "target")
		else:
			out.append({"role": "direct", "p": m.opp(int(ev.get("player", 0)))})
	elif what == "destroyed":
		add.call(int(ev.get("self", -1)), "destroyed")
	elif what == "st_destroyed":
		# Counter Transmutation: the destroyed Spell/Trap is named only if it was public when it was
		# destroyed (or is the viewer's own); a card destroyed face down shows as a set card back.
		var u := int(ev.get("self", -1))
		if m.cards.has(u):
			var cv := card_view(m, u, viewer)
			if cv.get("hidden", false) and ev.get("was_public", false):
				cv = _forced_view(m, u, viewer)
			elif cv.get("hidden", false):
				cv = {"hidden": true, "zone": "backrow", "slot": int(ev.get("slot", -1)), "ctl": int(ev.get("ctl", -1))}
			out.append({"role": "destroyed", "card": cv})
	elif what == "st_revealed":
		add.call(int(ev.get("self", -1)), "revealed")   # 2026-12-09: face up now, so public
	elif what in ["summon", "activate"]:
		add.call(int(ev.get("card", -1)), "summoned" if what == "summon" else "activated")
	# #2 (owner, 17 Dec 2026): the events triggered effects react to: the card each is about.
	elif what in ["moved", "own_unit_moved"]:
		add.call(int(ev.get("self", ev.get("unit", -1))), "moved")
	elif what in ["summoned", "any_summoned"]:
		add.call(int(ev.get("self", ev.get("unit", -1))), "summoned")
	elif what in ["unit_destroyed", "destroyed_opp_unit"]:
		add.call(int(ev.get("victim", -1)), "destroyed")
	elif what == "would_destroy":
		add.call(int(ev.get("self", -1)), "destroyed")
	elif what in ["sacrificed", "any_sacrificed", "tribute_or_sacrifice"]:
		add.call(int(ev.get("self", ev.get("unit", -1))), "sacrificed")
	elif what in ["spell_activated", "trap_activated", "effect_activated", "power_played"]:
		add.call(int(ev.get("card", -1)), "activated")
	elif what == "played":
		add.call(int(ev.get("self", -1)), "activated")
	elif what == "attack_not_destroyed":
		add.call(int(ev.get("self", -1)), "attacker")
	return out


## #2 (owner, 17 Dec 2026): the card text card `uid` reacts with, verbatim: the section of its rules the triggering
## event `when` belongs to (On Summon for its own Summon, Start of Turn, On Leave when it leaves the Field, On
## Activation for a played Power, else Ongoing), or upgrade `upgrade`'s text. Falls back to its effect text without
## the Condition. "" when it has none.
static func reaction_text(m: MatchEngine, uid: int, when: String, upgrade: String = "") -> String:
	if upgrade != "":
		return String(CardUpgrades.info(upgrade).get("text", ""))
	if not m.cards.has(uid):
		return ""
	var parts := rules_parts(m.d(uid))
	var key := PART_ONGOING
	match when:
		"summoned": key = PART_SUMMON
		"start_turn": key = PART_START
		"destroyed", "sacrificed", "tribute_or_sacrifice": key = PART_LEAVE
		"played": key = PART_ACTIVATION
	for k in [key, PART_ONGOING, PART_ONCE]:
		for pt in parts:
			if String(pt["k"]) == k:
				return String(pt["t"]).strip_edges()
	var lines := []
	for pt in parts:
		if String(pt["k"]) != PART_CONDITION:
			lines.append(String(pt["t"]).strip_edges())
	return "\n".join(lines)


## F03-18: the card whose effect asks for this choice, so its targeting arrow starts there (e.g.
## Overextend in its Trap zone) rather than at a selected or attacking unit. `source` is the
## board position (public); `source_uid` is given only when the viewer may see that card.
## Trap-response prompts carry no source: which face-down card may respond is not revealed.
static func _add_source(m: MatchEngine, pd: Dictionary, viewer: int, out: Dictionary) -> void:
	var src: int = int(pd.get("source", -1))
	if pd["kind"] == "trap_response" or not m.cards.has(src):
		return
	if not can_see(m, src, viewer):
		return
	var pos := m.fx_pos(src)
	if not pos.is_empty():
		out["source"] = pos
	out["source_uid"] = src


## G08: the card a zone choice places (the summoned unit, the moved unit), so its arrow starts
## at that card, not at the effect's card. `placing` is its board position while it is on the
## Field (a moving unit); `placing_uid` is given only when the viewer may see the card.
static func _add_placing(m: MatchEngine, pd: Dictionary, viewer: int, out: Dictionary) -> void:
	var u: int = int(pd.get("placing", -1))
	if not m.cards.has(u) or not can_see(m, u, viewer):
		return
	out["placing_uid"] = u
	out["placing_zone"] = String(m.cards[u]["zone"])
	var pos := m.fx_pos(u)
	if not pos.is_empty():
		out["placing"] = pos


## Why picking option indices `picks` would be rejected for the viewer's pending choice `pd`
## (a _pending_view result), or "" when the authority will accept the count and total. The
## material picker uses this so its Confirm agrees with the authority (F03-04).
static func multi_pick_error(pd: Dictionary, picks: Array) -> String:
	if pd.is_empty():
		return "No choice."
	if picks.size() < int(pd.get("min", 1)) or picks.size() > int(pd.get("max", 1)):
		return "Choose between %d and %d options." % [int(pd.get("min", 1)), int(pd.get("max", 1))]
	if pd.has("total_required") or int(pd.get("min_total", 0)) > 0:
		var total := 0
		for i in picks:
			for o in pd.get("options", []):
				if int(o["i"]) == int(i):
					total += maxi(int(o.get("value", o.get("card", {}).get("cost", 0))), 0)
		if pd.get("total_exact", false):
			if total != int(pd["total_required"]):
				return "Selected total %d; exactly %d required." % [total, int(pd["total_required"])]
		elif total < int(pd.get("min_total", 0)):
			return "Selected total %d; %d required." % [total, int(pd["min_total"])]
	return ""


## Public board positions of what a Trap is responding to: the attacker and its target (or the
## defending player for a direct attack), or the card whose summon / activation opened the window.
static func _cause_refs(m: MatchEngine, ev: Dictionary) -> Dictionary:
	if ev.get("name", "") == "attack":
		var t: int = int(ev.get("target", -1))
		return {"attacker": m.fx_pos(int(ev.get("attacker", -1))),
			"target": m.fx_pos(t) if t != -1 else {}, "direct_p": m.opp(int(ev.get("player", 0)))}
	var c: int = int(ev.get("card", -1))
	return {"card": m.fx_pos(c)} if c != -1 and m.cards.has(c) else {}


## N batch (owner, 16 Nov): the board positions ({p, zone, slot}) of the Field cards the effect a Trap
## response window `pd` answers has already chosen as its targets (Assassinate's unit, chosen before
## the window opens), so the responder sees its targeting arrow. Public: the choice was made on the
## open board. Read from the waiting activation frame (the card the event names) and its "choose"
## ops already passed; [] when it has chosen nothing on the Field yet (a triggered effect chooses
## after its window) or for any other event.
static func event_targets(m: MatchEngine, pd: Dictionary) -> Array:
	var ev: Dictionary = pd.get("event", {})
	if String(ev.get("name", "")) != "activate":
		return []
	var src := int(ev.get("card", -1))
	var out := []
	for f in m.stack:
		if int(f.get("src", -2)) != src or int(pd.get("source", -3)) != src or not f.get("_waiting", false):
			continue
		var ops: Array = f.get("ops", [])
		for i in mini(int(f.get("pc", 0)), ops.size()):
			var op: Dictionary = ops[i]
			if String(op.get("op", "")) != "choose":
				continue
			var picked = f["vars"].get(String(op.get("as", "")), [])
			if not (picked is Array):
				continue
			for u in picked:
				var pos := m.fx_pos(int(u))
				if not pos.is_empty() and not (pos in out):
					out.append(pos)
	return out


## A selection effect may reveal a normally hidden card to the chooser only.
static func _forced_view(m: MatchEngine, uid: int, viewer: int) -> Dictionary:
	var inst: Dictionary = m.cards[uid]
	var real_owner: int = inst["owner"]
	inst["owner"] = viewer
	var v := card_view(m, uid, viewer)
	inst["owner"] = real_owner
	v["owner"] = real_owner
	return v


static func _public_kind(kind: String) -> String:
	match kind:
		"trap_response": return "deciding whether to respond"
		"order": return "ordering triggered effects"
		"slot": return "choosing a zone"
		"stance": return "choosing a stance"
		"attack_target": return "choosing an attack target"
		"confirm": return "deciding whether to use an effect"
		"transform": return "deciding whether to transform a unit"
	return "making a choice"


## The log as seat `viewer` sees it (-1: a spectator who sees nothing hidden): one row per entry with
## text for them or with presentation events, after `since` (a seq). The result equals log_for_full.
## J31 (performance): every view used to rebuild a row for every entry of the game, for each seat, so
## a long game cost more on every command. The rows of settled entries (all but the last: only the
## latest entry ever gains fx or a toast) are kept per viewer in `m.log_view_cache` and reused; a toast
## row is rebuilt every time, because whether its card's uid may be shown changes with the board.
static func log_for(m: MatchEngine, viewer: int, since: int = 0) -> Array:
	if since > 0:
		return log_for_full(m, viewer, since)
	var entries: Array = m.log_entries
	var c: Dictionary = m.log_view_cache.get(viewer, {})
	if c.is_empty() or not is_same(c["src"], entries) or int(c["n"]) > entries.size():
		c = {"src": entries, "n": 0, "rows": [], "toasts": []}
		m.log_view_cache[viewer] = c
	var rows: Array = c["rows"]
	var settled := entries.size() - 1
	for i in range(int(c["n"]), settled):
		var row := _log_row(m, entries[i], viewer)
		if row.is_empty():
			continue
		if row.has("toast"):
			c["toasts"].append([rows.size(), i])
		rows.append(row)
	c["n"] = maxi(int(c["n"]), settled)
	var out := rows.duplicate()
	for t in c["toasts"]:
		out[t[0]] = _log_row(m, entries[t[1]], viewer)
	if not entries.is_empty():
		var last := _log_row(m, entries[-1], viewer)
		if not last.is_empty():
			out.append(last)
	return out


## The redacted log built from scratch (no cache): the reference log_for must equal.
static func log_for_full(m: MatchEngine, viewer: int, since: int = 0) -> Array:
	var out := []
	for e in m.log_entries:
		if e["seq"] <= since:
			continue
		var row := _log_row(m, e, viewer)
		if not row.is_empty():
			out.append(row)
	return out


# The row of log entry `e` for `viewer`, or {} when it shows them nothing.
static func _log_row(m: MatchEngine, e: Dictionary, viewer: int) -> Dictionary:
	var text: String = e["priv"].get(viewer, e["pub"])
	if text != "":
		var row := {"seq": e["seq"], "turn": e["turn"], "text": text, "fx": redact_fx(e.get("fx", []), viewer)}
		if e.get("toast", false):
			row["toast"] = true
			# G09: the card the toast is about, so it can appear over that card: its board position
			# when the entry was made (public), and its uid while this seat may see the card.
			if not (e.get("toast_at", {}) as Dictionary).is_empty():
				row["toast_at"] = e["toast_at"]
			var tu := int(e.get("toast_src", -1))
			if m.cards.has(tu) and can_see(m, tu, viewer):
				row["toast_uid"] = tu
		return row
	if e["pub"] != "" and not e.get("fx", []).is_empty():
		# Presentation-only events carry public board positions/amounts, never identities.
		return {"seq": e["seq"], "turn": e["turn"], "text": "", "fx": redact_fx(e["fx"], viewer)}
	return {}


## Presentation events naming a card (`id` + `seen_by`) keep the identity only for the seats allowed to
## see it; for every other viewer both fields are removed. Returns `events` itself when nothing needs it.
static func redact_fx(events: Array, viewer: int) -> Array:
	var need := false
	for e in events:
		if e.has("seen_by"):
			need = true
			break
	if not need:
		return events
	var out := []
	for e in events:
		if e.has("seen_by"):
			var c: Dictionary = e.duplicate()
			var seen: Array = c["seen_by"]
			c.erase("seen_by")
			if not (viewer in seen):
				c.erase("id")
			out.append(c)
		else:
			out.append(e)
	return out


## Tooltip of a Summon button (B3): the unit enters in Attack stance, changed afterwards.
const SUMMON_FULL := "Summon in Attack stance (change stance afterwards with To Defense)"
## F8 (owner, 7 Dec 2026): the two summon actions' labels and descriptions, by stance.
const SUMMON_LABELS := {"atk": "Summon Attack", "def": "Summon Defense"}
const SUMMON_STANCE_FULL := {"atk": "Summon in Attack stance", "def": "Summon in Defense stance"}


## F8: the "Summon Attack" and "Summon Defense" actions of unit `uid` for command kind `t` ("summon" from the
## Hand, "arcane" / "spirit" from the Extra Deck). Each is validated on its own, so a unit that cannot be in
## Defense stance gets a refused "Summon Defense" with its reason.
static func summon_actions(t: String, uid: int) -> Array:
	var out := []
	for st in ["atk", "def"]:
		out.append({"t": t, "uid": uid, "stance": st, "label": SUMMON_LABELS[st],
			"full": (t.capitalize() + " " if t != "summon" else "") + String(SUMMON_STANCE_FULL[st])})
	return out


## Actions for each of the viewer's cards, with a reason when currently illegal.
static func actions_for(m: MatchEngine, viewer: int) -> Array:
	var out := []
	if m.winner != -1:
		return out
	var can_act := m.pending.is_empty() and m.stack.is_empty() and m.active == viewer
	var pl: Dictionary = m.players[viewer]
	var phase_label := {"main1": "Go to Battle Phase" if m.turn != 1 and not m.battle_blocked(m.active) else "Go to Recovery", "battle": "Go to Recovery", "main2": "End turn"}
	out.append({"t": "next_phase", "label": phase_label.get(m.phase, "Next"), "ok": can_act, "reason": "" if can_act else "Not your move."})
	if not can_act:
		return out
	# J11 (owner feedback 2026-10-22): the Sacrifice Unit button under the player plate (no uid; it
	# picks the unit). Per-unit "sacrifice" actions stay for the bot and the details notes, but the
	# card action row no longer shows them (GameActionRow.ROW_HIDDEN).
	var cands := [{"t": "sacrifice_pick", "label": "Sacrifice Unit", "full": "Sacrifice one of your units for +1 AP"}]
	# Labels are short on-card button texts (F02-04); "full" is the longer description.
	for u in pl["hand"]:
		match m.category(u):
			"spell": cands += [{"t": "cast", "uid": u, "label": "Cast", "full": "Cast this Spell"},
				{"t": "set", "uid": u, "label": "Set", "full": "Set face-down in a Trap/Spell zone"}]
			"trap": cands.append({"t": "set", "uid": u, "label": "Set", "full": "Set face-down in a Trap/Spell zone"})
			"power": cands.append({"t": "power", "uid": u, "label": "Play Power", "full": "Play this Power in a Power zone"})
			_:
				# B3 (owner feedback 2026-10-20): one Summon button; the unit enters in Attack stance
				# and its stance is changed afterwards with To Defense.
				# F8 (owner, 7 Dec 2026): two, "Summon Attack" and "Summon Defense" (each carries its stance).
				cands += summon_actions("summon", u)
	for u in m.field_units(viewer):
		# Owner, 14 Dec 2026 (#1): a direct attack carries its battle forecast (BattleOps.battle_preview: public values
		# only), so hovering its button shows the attack indicator with the HP result, as aiming at a unit does.
		if m.attack_targets(u) == [-1]:
			cands.append({"t": "attack", "uid": u, "label": "Attack Direct", "full": "Attack the opponent directly",
				"preview": m.battle_preview(u, -1)})
		elif not m.attack_modes(u).is_empty():
			# G07: a unit that may attack directly chooses how to attack with two actions.
			cands.append({"t": "attack", "uid": u, "mode": "unit", "label": "Attack", "full": "Attack an opposing unit"})
			cands.append({"t": "attack", "uid": u, "mode": "direct", "label": "Attack Direct",
				"full": "Attack the opponent directly, bypassing their units", "preview": m.battle_preview(u, -1)})
		else:
			cands.append({"t": "attack", "uid": u, "label": "Attack", "full": "Declare an attack"})
		var to_def: bool = m.cards[u]["stance"] == "atk"
		cands.append({"t": "stance", "uid": u, "label": "To Defense" if to_def else "To Attack",
			"full": "Change to %s stance" % ("Defense" if to_def else "Attack")})
		cands.append({"t": "sacrifice", "uid": u, "label": "Sacrifice", "full": "Sacrifice this unit (+1 AP)"})
		if m.status_count(u, "nimble") > 0:
			cands.append({"t": "move", "uid": u, "label": "Move", "full": "Move to an adjacent empty zone (Nimble)"})
	for u in m.field_units(viewer) + m.power_cards(viewer):
		var abs: Array = m.script_of(u).get("abilities", [])
		var views := ability_views(abs)
		for i in abs.size():
			var full: String = abs[i]["label"]
			if abs[i].get("opt", false):
				full += " (once per turn)"
			cands.append({"t": "ability", "uid": u, "idx": i, "label": views[i]["short"], "full": full})
	for u in m.backrow_cards(viewer):
		if m.category(u) == "spell":
			cands.append({"t": "activate_set", "uid": u, "label": "Activate", "full": "Activate this set Spell"})
	# Owner feedback 2026-10-18: a unit with enough Runes for an Arcane unit it could summon now
	# offers the Arcane summon itself (only while legal). J14 (2026-10-22): one "Arcane Summon"
	# button whatever the number of Arcane units; the player picks the unit in the card select tray.
	for u in m.field_units(viewer):
		var ok_r := m.arcane_tribute_targets(viewer, u)
		if not ok_r.is_empty():
			cands.append({"t": "arcane_tribute", "uid": u, "label": "Arcane Summon",
				"full": "Tribute this unit to Arcane Summon %s" % " or ".join(ok_r.map(func(r): return m.name_of(r)))})
	for u in pl["extra"]:
		if m.category(u) in ["arcane", "spirit"]:
			cands += summon_actions(m.category(u), u)     # F8: Summon Attack / Summon Defense
	for c in cands:
		var reason := m.validate(viewer, c)
		c["ok"] = reason == ""
		c["reason"] = reason
		# D9: where the effect's first target choice could land (field zones only), for the hover preview.
		if c["ok"] and c["t"] in ["ability", "activate_set"]:
			var tg := _lead_target_refs(m, c)
			if not tg.is_empty():
				c["targets"] = tg
		out.append(c)
	return out


## D9: Field zones ({p, zone, slot}) the first target choice of ability / set-Spell action `c` offers
## now, from the engine's own selector. Zones only (no identity): a set card's slot is public anyway.
static func _lead_target_refs(m: MatchEngine, c: Dictionary) -> Array:
	var u: int = c["uid"]
	var sc: Dictionary = m.script_of(u)
	var ops: Array = []
	if c["t"] == "ability":
		var abs: Array = sc.get("abilities", [])
		if int(c["idx"]) < abs.size():
			ops = abs[int(c["idx"])]["ops"]
	else:
		ops = sc.get("spell", [])
	var refs := []
	for t in m.lead_targets(u, ops):
		var inst: Dictionary = m.cards[t]
		if inst["zone"] in ["unit", "backrow", "power"]:
			refs.append({"p": inst["ctl"], "zone": inst["zone"], "slot": inst["slot"]})
	return refs
