extends GdUnitTestSuite
## Everything the game reaches through a name in a string exists: methods behind has_method / call / call_deferred,
## signals, groups, animated properties, input actions, sounds, and the network's remote calls. A has_method guard skips
## the call when the method was renamed (Quit would just stop working), and the compiler never sees these names. The
## names are read from the source each time; only which class answers a call on another object is written here.
## Card scripts: tests/unit/rules/card_script_names_test.gd.

const SourceScan := preload("res://tests/helpers/source_scan.gd")
const MAIN := "res://src/ui/main.gd"
const COG := "res://src/ui/menu/menu_cog.gd"

## Method or signal called by name on another object -> the scripts that must have it (each of them, or one of their
## inner classes). A call not listed only has to name something declared somewhere under src: list it to pin its class.
const ANSWERED_BY := {
	"quit_to_desktop": [MAIN],
	"return_to_menu": [MAIN],
	"guard_quit": ["res://src/ui/deck_builder.gd"],
	"close_requested": ["res://src/ui/menu/menu_leaf.gd", "res://src/ui/menu/stats_dialog.gd"],
	"count_from": ["res://src/ui/menu/gilt_top_bar.gd"],
	"is_closing": ["res://src/ui/gilt/gilt_modal.gd", COG],
	"field_scale": ["res://src/ui/game_screen.gd"],
	"is_spectator": ["res://src/ui/game_screen.gd"],
	"invite_friend": ["res://src/net/net_session.gd"],
}
## Property read or written by name on another object -> who has it.
const PROPERTIES := {
	"lobby_id": ["res://src/net/net_session.gd"],
}
## Methods of the Steam extension asked for with has_method: older versions lack them, and nothing else would tell.
const STEAM := ["initRelayNetworkAccess", "loggedOn"]

var _src: Array = []


func before() -> void:
	_src = SourceScan.scripts()


## The names script `path` declares itself, its inner classes included: {"method": {}, "signal": {}, "property": {}}.
func _declared(path: String) -> Dictionary:
	var out := {"method": {}, "signal": {}, "property": {}}
	for m in RegEx.create_from_string("(?m)^\\t*(?:@\\w+(?:\\([^)]*\\))? +)*(?:static )?(func|signal|var) +([A-Za-z_]\\w*)").search_all(SourceScan.code(path)):
		out[{"func": "method", "signal": "signal", "var": "property"}[m.get_string(1)]][m.get_string(2)] = true
	return out


## True when the engine has a `what` ("method", "signal", "property") called `name` in any of its classes.
func _engine_has(what: String, name: String) -> bool:
	for c in ClassDB.get_class_list():
		if (what == "method" and ClassDB.class_has_method(c, name, true)) or (what == "signal" and ClassDB.class_has_signal(c, name)):
			return true
		if what == "property" and ClassDB.class_get_property_list(c, true).any(func(p): return p["name"] == name):
			return true
	return false


func _places(found: Array) -> String:
	return "\n".join(found.map(func(f): return "%s:%d %s" % [f["path"], f["line"], f["m"].get_string()]))


# ---------------------------------------------------------------- methods and signals

func test_the_classes_that_answer_calls_by_name_have_the_methods() -> void:
	for name in ANSWERED_BY:
		for path in ANSWERED_BY[name]:
			var d := _declared(path)
			assert_bool(d["method"].has(name) or d["signal"].has(name)).override_failure_message("%s has no \"%s\"" % [path, name]).is_true()
	for name in PROPERTIES:
		for path in PROPERTIES[name]:
			assert_bool(_declared(path)["property"].has(name)).override_failure_message("%s has no \"%s\"" % [path, name]).is_true()


## `x.call("name")`, `x.has_method("name")`, `x.connect("name", ...)`...: declared here, the engine's own, or an argument of
## a Callable (emit_item.call("draft", ...) names no method).
func test_every_call_by_name_on_another_object_names_something_declared() -> void:
	# Arrange
	var found := SourceScan.find("(\\w+)\\)?\\.(call|callv|call_deferred|has_method|has_signal|connect|disconnect|is_connected|emit_signal|propagate_call)\\(&?\"(\\w+)\"", _src)
	found.append_array(SourceScan.find("(\\w+)\\.(call_group)\\(&?\"\\w+\", *&?\"(\\w+)\"", _src))
	assert_int(found.size()).is_greater(30)
	var ours := {}
	for p in _src + SourceScan.scripts("res://src/dev"):   # main.gd calls the development drivers by name
		var d := _declared(p)
		ours.merge(d["method"])
		ours.merge(d["signal"])
	# Act
	var bad := found.filter(func(f):
		var name: String = f["m"].get_string(3)
		if ours.has(name) or name in STEAM or _is_callable(f["path"], f["m"].get_string(1)):
			return false
		return not _engine_has("method", name) and not _engine_has("signal", name))
	# Assert
	assert_array(bad).override_failure_message("called by name, and nothing under src declares it:\n" + _places(bad)).is_empty()


## True when `name` is a Callable in script `path`: its .call takes arguments, not a method name.
func _is_callable(path: String, name: String) -> bool:
	return RegEx.create_from_string("\\b%s *(: *Callable\\b|:?= *func\\b)" % name).search(SourceScan.code(path)) != null


## `call("name")`, `has_method("name")`, `call_deferred("name")` with nothing before them: the script's own method, one of
## its inner classes' or the engine's.
func test_every_call_by_name_on_itself_is_its_own_method() -> void:
	var found := SourceScan.find("(?<![.\\w])(call|callv|call_deferred|has_method)\\(&?\"(\\w+)\"", _src)
	assert_int(found.size()).is_greater(5)
	for f in found:
		var name: String = f["m"].get_string(2)
		assert_bool(_declared(f["path"])["method"].has(name) or _has_own_method(load(f["path"]), name) or _descendant_has(f["path"], name)
				or _engine_has("method", name)) \
			.override_failure_message("%s:%d calls \"%s\", which it does not have" % [f["path"], f["line"], name]).is_true()


func _has_own_method(script: Script, name: String) -> bool:
	return script.get_script_method_list().any(func(m): return m["name"] == name) \
		or ClassDB.class_has_method(script.get_instance_base_type(), name)


## EffectEngine calls ops and replay_op of the classes that extend it: the match is a MatchEngine.
func _descendant_has(path: String, name: String) -> bool:
	return path.begins_with("res://src/core/") and MatchEngine.new().has_method(name)


func test_every_callable_made_from_a_name_exists() -> void:
	var found := SourceScan.find("\\bCallable\\((\\w+), *&?\"(\\w+)\"\\)", _src)
	var bad := found.filter(func(f):
		var name: String = f["m"].get_string(2)
		var own: bool = f["m"].get_string(1) == "self" and _has_own_method(load(f["path"]), name)
		return not own and not ANSWERED_BY.has(name) and not _engine_has("method", name))
	assert_array(bad).override_failure_message(_places(bad)).is_empty()


func test_every_group_called_or_searched_has_members() -> void:
	var joined := {}
	for f in SourceScan.find("add_to_group\\(&?\"(\\w+)\"", _src):
		joined[f["m"].get_string(1)] = true
	var asked := SourceScan.find("(call_group|get_nodes_in_group|get_first_node_in_group|is_in_group)\\(&?\"(\\w+)\"", _src)
	assert_int(asked.size()).is_greater(0)
	var bad := asked.filter(func(f): return not joined.has(f["m"].get_string(2)))
	assert_array(bad).override_failure_message(_places(bad)).is_empty()


func test_the_steam_extension_has_the_methods_asked_for() -> void:
	if not Engine.has_singleton("Steam"):
		return   # a build without the extension runs without Steam
	for name in STEAM:
		assert_bool(Engine.get_singleton("Steam").has_method(name)).override_failure_message("Steam has no " + name).is_true()


# ---------------------------------------------------------------- properties, actions, sounds

## Tweens and set_deferred name a property in a string; a tween on a missing one prints an error and moves nothing.
func test_every_property_animated_by_name_exists() -> void:
	# Arrange
	var found := SourceScan.find("tween_property\\([^\\n]*?, *\\^?\"(\\w+)(?:[:\\w]*)\"", _src)
	found.append_array(SourceScan.find("\\bset(?:_deferred|_indexed)?\\(\"(\\w+)(?:[:\\w]*)\"", _src))
	assert_int(found.size()).is_greater(250)
	var ours := {}
	for p in _src:
		ours.merge(_declared(p)["property"])
	# Act
	var names := {}
	for f in found:
		names[f["m"].get_string(1)] = f
	var bad := names.keys().filter(func(n): return not ours.has(n) and not _engine_has("property", n))
	# Assert
	assert_array(bad.map(func(n): return "%s:%d %s" % [names[n]["path"], names[n]["line"], n])).is_empty()


func test_every_input_action_named_exists() -> void:
	var found := SourceScan.find("(?:is_action\\w*\\(|&)\"(ui_\\w+)\"", _src)
	assert_int(found.size()).is_greater(1)
	var bad := found.filter(func(f): return not InputMap.has_action(f["m"].get_string(1)))
	assert_array(bad).override_failure_message(_places(bad)).is_empty()


## Sfx.play of an unknown name is silent.
func test_every_sound_played_by_name_exists() -> void:
	var found := SourceScan.find("\\bSfx\\.play\\w*\\(\"(\\w+)\"", _src)
	assert_int(found.size()).is_greater(100)
	var bad := found.filter(func(f): return not Sfx.NAMES.has(f["m"].get_string(1)))
	assert_array(bad).override_failure_message(_places(bad)).is_empty()


# ---------------------------------------------------------------- remote calls

## Every function called on the other side of the network is marked @rpc in the script that calls it: without the mark the
## call only prints an error on the sender. Read from the code, so calls may be added, renamed or removed freely.
func test_every_remote_call_is_declared() -> void:
	var sent := 0
	for path in SourceScan.scripts("res://src/net"):
		var config: Variant = (load(path) as Script).get_rpc_config()
		var declared: Dictionary = config if config is Dictionary else {}
		var calls := SourceScan.find("\\b(\\w+)\\.rpc(?:_id)?\\(", [path])
		calls.append_array(SourceScan.find("(?<![.@\\w])rpc(?:_id)?\\((?:[^\"\\n]*, *)?&?\"(\\w+)\"", [path]))
		for f in calls:
			sent += 1
			assert_bool(declared.has(StringName(f["m"].get_string(1)))).override_failure_message(
				"%s:%d sends %s, which is not marked @rpc" % [path, f["line"], f["m"].get_string(1)]).is_true()
	assert_int(sent).override_failure_message("no remote call found under src/net").is_greater(5)


## The other way round: a declared remote call nobody sends is dead, or its sender was renamed. And its name says who may
## send it: _c2s_ (client to host) takes any peer, _s2c_ only the host.
func test_every_declared_remote_call_is_sent_and_open_to_the_right_side() -> void:
	for path in SourceScan.scripts("res://src/net"):
		var config: Variant = (load(path) as Script).get_rpc_config()
		if not (config is Dictionary):
			continue
		for name in config:
			var n := String(name)
			var uses := SourceScan.find("\\b%s\\.(rpc|rpc_id|bind|bindv)\\b|\"%s\"" % [n, n], SourceScan.scripts("res://src/net"))
			assert_int(uses.size()).override_failure_message("%s declares %s and nobody sends it" % [path, n]).is_greater(0)
			var mode := int(config[name]["rpc_mode"])
			if n.begins_with("_c2s_"):
				assert_int(mode).override_failure_message(n + " must take calls from a client").is_equal(MultiplayerAPI.RPC_MODE_ANY_PEER)
			elif n.begins_with("_s2c_"):
				assert_int(mode).override_failure_message(n + " must take calls from the host only").is_equal(MultiplayerAPI.RPC_MODE_AUTHORITY)
