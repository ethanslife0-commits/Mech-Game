extends Node
## Loads every script so parse errors show up: godot --headless --path . res://tests/compile_check.tscn

func _ready() -> void:
	var bad := 0
	for dir in ["res://scripts", "res://tests"]:
		bad += _scan(dir)
	print("COMPILE: ", "OK" if bad == 0 else "%d scripts failed" % bad)
	get_tree().quit(bad)


func _scan(path: String) -> int:
	var bad := 0
	for f in DirAccess.get_files_at(path):
		if f.ends_with(".gd"):
			var s := load(path + "/" + f) as GDScript
			if s == null or not s.can_instantiate() and not f.begins_with("compile_check"):
				print("  failed: ", path + "/" + f)
				bad += 1
	for d in DirAccess.get_directories_at(path):
		bad += _scan(path + "/" + d)
	return bad
