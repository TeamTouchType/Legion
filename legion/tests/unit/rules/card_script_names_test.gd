extends GdUnitTestSuite
## Every name a card script uses is one the engine knows: ops, selectors, conditions, numbers, flags, events, statuses.
## Card scripts name these in strings, and the engine skips a name it does not know, so after a rename the card would
## quietly do nothing (or pick from everything). Reads the live table and the engine's own source, not a list kept here.

const SourceScan := preload("res://tests/helpers/source_scan.gd")
const TABLE := "res://src/core/card_scripts.gd"
## Keys of a card script that hold a selector, a condition or a number expression, wherever they stand.
const SELECTORS := ["sel", "count", "sum_atk", "sum_def", "min_atk"]
const CONDITIONS := ["cond", "spell_cond"]
## Op arguments nothing reads: card 36's "payment" only says what its AP loss is for.
const UNREAD := ["payment"]
const READ_DEPTH := 2
## Labels shown cut ("Draw a card, then…"): they have no short form yet.
const CUT_LABELS := ["Draw a card, then you can discard a card", "Switch ATK/DEF of your units until end of turn"]

## What the walk found: name -> card ids using it.
var _ops := {}
## op -> argument -> card ids.
var _op_args := {}
var _selectors := {}
var _conditions := {}
var _numbers := {}
var _kinds := {}
var _sides := {}
var _statuses := {}
var _engine: Array = []
var _condition_arms := {}


func before() -> void:
	CardDB.ensure_loaded()
	CardScripts.get_entry(1)
	_engine = SourceScan.scripts("res://src/core").filter(func(p): return p != TABLE)
	_condition_arms = SourceScan.match_arms("eval_cond", _engine)
	for id in CardScripts._table:
		_walk(CardScripts._table[id], "", id)


func _note(into: Dictionary, name: Variant, id: int) -> void:
	if not into.has(name):
		into[name] = []
	if not (id in into[name]):
		into[name].append(id)


func _walk(v: Variant, key: String, id: int) -> void:
	if v is Array:
		for x in v:
			_walk(x, key, id)
		return
	if not (v is Dictionary):
		return
	var role := ""
	if v.has("op"):
		role = "op"
		_note(_ops, v["op"], id)
		if not _op_args.has(v["op"]):
			_op_args[v["op"]] = {}
		for k in v:
			_note(_op_args[v["op"]], k, id)
		if v["op"] == "status" and v["s"] is String:
			_note(_statuses, v["s"], id)
	elif key in SELECTORS or (key == "filter" and v.keys().any(func(k): return not _condition_arms.has(k))):
		role = "selector"
		for k in v:
			_note(_selectors, k, id)
		_note(_kinds, v.get("kind", "unit"), id)
		_note(_sides, v.get("side", "any"), id)
		if v.has("has_status"):
			_note(_statuses, v["has_status"], id)
	elif key in CONDITIONS or key == "filter" or key == "and":
		role = "condition"
		for k in v:
			_note(_conditions, k, id)
	elif _is_number(v):
		role = "number"
		for k in v:
			_note(_numbers, k, id)
	for k in v:
		# A condition's "count" is a selector, its "num" a number; "and" holds conditions there and a target elsewhere.
		_walk(v[k], String(k) if not (role == "op" and k == "and") else "", id)


func _is_number(v: Dictionary) -> bool:
	return ["count", "stat", "status", "pile", "sum_atk", "sum_def", "value", "runes_used", "event_num", "cost_of",
		"unique_races", "min_atk"].any(func(k): return v.has(k)) and not v.has("ops") and not v.has("when")


## The entries of `used` that are not in `known`, with the cards that use them.
func _unknown(used: Dictionary, known: Dictionary) -> Array:
	var out := []
	for name in used:
		if not known.has(name):
			out.append("%s (cards %s)" % [name, used[name].slice(0, 5)])
	return out


func _all_known(used: Dictionary, known: Dictionary, what: String, at_least: int) -> void:
	assert_int(known.size()).override_failure_message("the engine's %s were not found: did the function move?" % what).is_greater(0)
	assert_int(used.size()).override_failure_message("only %d %s found in the card scripts" % [used.size(), what]).is_greater_equal(at_least)
	var bad := _unknown(used, known)
	assert_array(bad).override_failure_message("%s the engine does not handle: %s" % [what, ", ".join(bad)]).is_empty()


# ---------------------------------------------------------------- ops

func test_every_op_of_every_card_has_its_method() -> void:
	var m := MatchEngine.new()
	var methods := {}
	for name in _ops:
		if m.has_method("_op_" + String(name)):
			methods[name] = true
	_all_known(_ops, methods, "ops", 55)


func test_every_op_the_engine_builds_itself_has_its_method() -> void:
	# Arrange
	var m := MatchEngine.new()
	var built := SourceScan.find("\"op\": *\"([a-z_]+)\"", SourceScan.scripts("res://src"))
	# Act
	var bad := built.filter(func(f): return not m.has_method("_op_" + f["m"].get_string(1)))
	# Assert
	assert_int(built.size()).is_greater(300)
	assert_array(bad.map(func(f): return "%s:%d %s" % [f["path"], f["line"], f["m"].get_string(1)])).is_empty()


## Every argument a card gives an op is read by that op's method, by what it calls, or by a function that names the op
## (the match rewrites some before they run): a renamed one ("optional", "until") is ignored, and the card then does
## something else.
func test_every_op_argument_is_read_by_its_op() -> void:
	# Arrange
	var bodies := _bodies()
	assert_int(_op_args.size()).is_greater(50)
	# Act
	var bad := []
	for op in _op_args:
		var read := _read_by("_op_" + String(op), bodies)
		for f in bodies:
			if bodies[f].contains("\"%s\"" % op) or (op == "fusion" and bodies[f].contains("_fusion_op(")):
				read.merge(_read_by(f, bodies, 0))
		for k in _op_args[op]:
			if k != "op" and not read.has(k) and not (k in UNREAD):
				bad.append("%s.%s (cards %s)" % [op, k, _op_args[op][k].slice(0, 4)])
	# Assert
	assert_array(bad).override_failure_message("op arguments nothing reads: " + ", ".join(bad)).is_empty()
	for k in UNREAD:   # nowhere in the engine
		assert_bool(_literals(_engine).has(k)).override_failure_message("%s is read now: take it off UNREAD" % k).is_false()


## Every function of the engine: name -> its source.
func _bodies() -> Dictionary:
	var out := {}
	for p in _engine:
		var text := SourceScan.code(p)
		var heads := RegEx.create_from_string("(?m)^(?:static )?func (\\w+)\\(").search_all(text)
		for i in heads.size():
			var end: int = heads[i + 1].get_start() if i + 1 < heads.size() else text.length()
			out[heads[i].get_string(1)] = String(out.get(heads[i].get_string(1), "")) + text.substr(heads[i].get_start(), end - heads[i].get_start())
	return out


## The strings in function `name` and in the functions it calls, `calls` calls down.
func _read_by(name: String, bodies: Dictionary, calls: int = READ_DEPTH) -> Dictionary:
	var out := {}
	var done := {}
	var level := [name]
	for depth in calls + 1:
		var next := []
		for f in level:
			if done.has(f) or not bodies.has(f):
				continue
			done[f] = true
			for m in RegEx.create_from_string("\"([a-z_]+)\"").search_all(bodies[f]):
				out[m.get_string(1)] = true
			for m in RegEx.create_from_string("\\b(\\w+)\\(").search_all(bodies[f]):
				next.append(m.get_string(1))
		level = next
	return out


# ---------------------------------------------------------------- selectors, conditions, numbers

func test_every_selector_key_is_handled() -> void:
	_all_known(_selectors, SourceScan.match_arms("_matches", _engine), "selector keys", 25)


func test_every_selector_kind_and_side_is_handled() -> void:
	var arms := SourceScan.match_arms("select", _engine)
	arms["any"] = true   # the side every selector without one has: both players
	_all_known(_kinds, arms, "selector kinds", 8)
	_all_known(_sides, arms, "selector sides", 3)


func test_every_condition_key_is_handled() -> void:
	_all_known(_conditions, SourceScan.match_arms("eval_cond", _engine), "condition keys", 25)


func test_every_number_key_is_handled() -> void:
	var read := {}
	for m in RegEx.create_from_string("x\\.(?:has|get)\\(\"([a-z_]+)\"").search_all(SourceScan.body("eval_num", _engine)):
		read[m.get_string(1)] = true
	_all_known(_numbers, read, "number keys", 10)


## A name the engine does not know is an error as it is read and matches nothing, whoever built the selector or condition.
func test_an_unknown_selector_or_condition_key_is_an_error_and_matches_nothing() -> void:
	# Arrange
	var m := TB.make()
	var u := TB.unit(m, 0, 1, 0)
	var f := m.make_frame(u, 0, [], "")
	assert_array(m.select(f, {"kind": "unit", "race": "Mage"})).is_not_empty()
	# Act / Assert
	await assert_error(func() -> void: assert_array(m.select(f, {"kind": "unit", "rase": "Mage"})).is_empty()) \
		.is_push_error("unknown selector key \"rase\"")
	await assert_error(func() -> void: assert_bool(m.eval_cond(f, {"my_tern": true})).is_false()) \
		.is_push_error("unknown condition key \"my_tern\"")


# ---------------------------------------------------------------- button labels

## A reworded ability must keep its short button label: every listed label is some card's, and no other is cut short.
func test_every_ability_has_its_short_label() -> void:
	# Arrange
	var labels := {}
	for id in CardScripts._table:
		for ab in CardScripts._table[id].get("abilities", []):
			_note(labels, String(ab["label"]), id)
	# Act
	var stale := CardScriptText.SHORT_LABELS.keys().filter(func(l): return not labels.has(l))
	var cut := labels.keys().filter(func(l): return CardScriptText.short_label(l).ends_with("…") and not (l in CUT_LABELS))
	# Assert
	assert_array(stale).override_failure_message("short labels of no card: %s" % [stale]).is_empty()
	assert_array(cut).override_failure_message("abilities with a cut label: %s" % [cut]).is_empty()


# ---------------------------------------------------------------- entries, flags, events, statuses

## Every string literal in `paths`.
func _literals(paths: Array) -> Dictionary:
	var out := {}
	for f in SourceScan.find("\"([A-Za-z_]+)\"", paths):
		out[f["m"].get_string(1)] = true
	return out


func test_every_part_of_a_card_entry_is_read_by_the_engine() -> void:
	# Arrange: the keys of the entries themselves and of their triggers, abilities, traps, auras, domains and materials.
	var used := {}
	for id in CardScripts._table:
		var e: Dictionary = CardScripts._table[id]
		for k in e:
			_note(used, k, id)
		for part in ["on", "abilities", "aura", "domains", "fusion"]:
			for x in e.get(part, []):
				for k in x:
					_note(used, k, id)
		for k in e.get("trap", {}):
			_note(used, k, id)
	# Act / Assert: read anywhere in the game but the table's own body ("aura" is read by CardScripts itself).
	var known := _literals(_engine)
	for m in RegEx.create_from_string("\\.(get|has)\\(\"([a-z_]+)\"|\\w\\[\"([a-z_]+)\"\\]").search_all(SourceScan.code(TABLE)):
		known[m.get_string(2) + m.get_string(3)] = true
	_all_known(used, known, "entry keys", 40)


func test_every_card_flag_is_asked_for_by_the_engine() -> void:
	# Arrange
	var flags := {}
	for id in CardScripts._table:
		for f in CardScripts._table[id].get("flags", []):
			_note(flags, f, id)
	# Act: the flags the game's code names, however it asks for them
	var asked := _literals(SourceScan.scripts("res://src").filter(func(p): return p != TABLE))
	# Assert
	_all_known(flags, asked, "flags", 20)


func test_every_event_a_card_listens_for_is_emitted() -> void:
	# Arrange
	var whens := {}
	var scopes := {}
	for id in CardScripts._table:
		for t in CardScripts._table[id].get("on", []):
			_note(whens, t["when"], id)
			_note(scopes, t["scope"], id)
	# Act
	var emitted := {}
	for f in SourceScan.find("\\bemit\\(\"([a-z_]+)\"", _engine):
		emitted[f["m"].get_string(1)] = true
	var known := SourceScan.match_arms("_listener_ok", _engine)
	known["self"] = true
	known["any"] = true
	# Assert
	_all_known(whens, emitted, "trigger events", 12)
	_all_known(scopes, known, "trigger scopes", 4)


func test_every_window_a_trap_answers_is_opened() -> void:
	# Arrange
	var whens := {}
	for id in CardScripts._table:
		var w: Variant = CardScripts._table[id].get("trap", {}).get("when", [])
		for name in (w if w is Array else [w]):
			_note(whens, name, id)
	# Act: a window is an event with its name
	var opened := {}
	for f in SourceScan.find("\"name\": *\"([a-z_]+)\"", _engine):
		opened[f["m"].get_string(1)] = true
	# Assert
	_all_known(whens, opened, "trap windows", 5)


func test_every_status_a_card_applies_exists() -> void:
	var known := {}
	for s in CardDB.STATUS_ORDER:
		known[s] = true
	known["rune"] = true   # counted apart from the statuses (GameCore.status_count)
	_all_known(_statuses, known, "statuses", 10)


## A play upgrade is one the data marks so; each has its arm in the engine, or it would fire and do nothing.
func test_every_play_upgrade_of_the_data_has_its_effect() -> void:
	var body := SourceScan.body("fire_play_upgrades", _engine)
	var consts: Dictionary = (CardUpgrades as Script).get_script_constant_map()
	assert_int(CardUpgrades.play_keys().size()).is_greater(5)
	for key in CardUpgrades.play_keys():
		var by_name: Variant = consts.find_key(key)
		var found: bool = body.contains("\"%s\":" % key) or (by_name != null and body.contains("CardUpgrades.%s:" % by_name))
		assert_bool(found).override_failure_message("play upgrade \"%s\" has no effect" % key).is_true()


## The upgrades the engine names one by one are in the owner's data.
func test_every_upgrade_the_engine_names_is_in_the_data() -> void:
	var consts: Dictionary = (CardUpgrades as Script).get_script_constant_map()
	var named := []
	for c in consts:
		if consts[c] is String and c != "PATH":
			named.append(consts[c])
	assert_int(named.size()).is_greater(6)
	for key in named:
		assert_bool(key in CardUpgrades.keys()).override_failure_message("upgrade \"%s\" is not in the data" % key).is_true()
