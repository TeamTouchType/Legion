extends Logger
## Collects the errors the engine logs (a lookup of missing meta, a lambda whose capture was freed): the game goes on after
## them, so no other check sees them.
##
##   var errors := EngineErrors.start()
##   ...
##   assert_array(errors.stop()).is_empty()

var found: Array = []


static func start() -> Logger:
	var l: Logger = load("res://tests/helpers/engine_errors.gd").new()
	OS.add_logger(l)
	return l


## Stops listening and returns the messages logged since start().
func stop() -> Array:
	OS.remove_logger(self)
	return found


func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_WARNING:
		found.append(rationale if rationale != "" else code)
