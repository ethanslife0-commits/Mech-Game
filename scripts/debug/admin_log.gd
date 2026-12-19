class_name AdminLog
extends Logger
## Catches everything the game prints, warns or errors about, for the admin panel's Output window.
## Godot may call this from any thread, so lines go through a lock.

const KEEP := 300

var _lock := Mutex.new()
var _lines: Array[Dictionary] = []
var count := 0     # every line so far (so the window knows when there's something new)
var errors := 0


func _log_message(message: String, error: bool) -> void:
	_add(message.strip_edges(), "error" if error else "print")


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
	# Point at our script, not at the spot inside Godot that noticed.
	if not backtraces.is_empty() and backtraces[0].get_frame_count() > 0:
		file = backtraces[0].get_frame_file(0)
		line = backtraces[0].get_frame_line(0)
		function = backtraces[0].get_frame_function(0)
	var what := rationale if rationale != "" else code
	var kind := "warning" if error_type == ERROR_TYPE_WARNING else "error"
	_add("%s   (%s:%d, %s)" % [what, file.get_file(), line, function], kind)


func _add(text: String, kind: String) -> void:
	if text == "":
		return
	_lock.lock()
	count += 1
	if kind == "error":
		errors += 1
	_lines.append({"text": text, "kind": kind})
	if _lines.size() > KEEP:
		_lines.pop_front()
	_lock.unlock()


func lines() -> Array[Dictionary]:
	_lock.lock()
	var out := _lines.duplicate()
	_lock.unlock()
	return out


func clear() -> void:
	_lock.lock()
	_lines.clear()
	errors = 0
	count += 1
	_lock.unlock()
