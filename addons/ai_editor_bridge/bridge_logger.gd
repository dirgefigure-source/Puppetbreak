@tool
extends Logger

const MAX_ENTRIES := 500

var _mutex := Mutex.new()
var _entries: Array[Dictionary] = []


func _log_message(message: String, error: bool) -> void:
	_push({
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"level": "error" if error else "info",
		"message": message.strip_edges(false, true),
	})


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	var level := "error"
	if error_type == ERROR_TYPE_WARNING:
		level = "warning"
	elif error_type == ERROR_TYPE_SCRIPT:
		level = "script_error"
	elif error_type == ERROR_TYPE_SHADER:
		level = "shader_error"
	var text := rationale if not rationale.is_empty() else code
	_push({
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"level": level,
		"message": text,
		"function": function,
		"file": file,
		"line": line,
	})


func _push(entry: Dictionary) -> void:
	_mutex.lock()
	_entries.append(entry)
	if _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	_mutex.unlock()


func get_entries(limit: int = 100, errors_only: bool = false, clear: bool = false) -> Array[Dictionary]:
	_mutex.lock()
	var result: Array[Dictionary] = []
	for entry in _entries:
		if errors_only and entry.get("level", "info") == "info":
			continue
		result.append(entry)
	if clear:
		_entries.clear()
	_mutex.unlock()

	if limit > 0 and result.size() > limit:
		result = result.slice(result.size() - limit)
	return result
