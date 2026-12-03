class_name ErrorCatcher
extends Logger
## Counts the engine and script errors raised while a test runs, so a test
## can fail on an error that would otherwise only scroll past in the log.
## Warnings are not counted.

var errors: Array[String] = []
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	errors.append("%s (%s:%d in %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
	_lock.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


func taken() -> Array[String]:
	_lock.lock()
	var out := errors.duplicate()
	_lock.unlock()
	return out
