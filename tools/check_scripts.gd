extends Node
## Loads every script in the project so parse errors show up in one headless run:
## godot --headless res://tools/check_scripts.tscn


func _ready() -> void:
	var n := 0
	for f in _walk("res://"):
		var s: Variant = load(f)
		n += 1
		if s == null:
			print("CHECK FAIL ", f)
	print("CHECK done, %d scripts" % n)
	get_tree().quit()


func _walk(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if not sub.begins_with("."):
			out += _walk(dir.path_join(sub))
	return out
