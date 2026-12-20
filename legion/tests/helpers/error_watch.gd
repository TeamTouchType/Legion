class_name ErrorWatch
extends Logger
## Collects the engine errors and warnings printed while it is registered, so a test can assert that a code path logs none
## (gdUnit passes a test that only logged an engine error).
##
##     var watch := ErrorWatch.begin()
##     ... code under test ...
##     assert_array(watch.end()).is_empty()

var _lines: Array[String] = []


## Starts watching.
static func begin() -> ErrorWatch:
	var w := ErrorWatch.new()
	OS.add_logger(w)
	return w


## Stops watching; the messages seen (the engine's text, one per error or warning).
func end() -> Array[String]:
	OS.remove_logger(self)
	return _lines


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	_lines.append("%s (%s:%d): %s %s" % [function, file, line, code, rationale])
