extends SceneTree
# Parse-checks every .gd file under src/ and presentation/ by loading it.
# Run: godot --headless --path . --script tools/check_scripts.gd


func _init() -> void:
	var failures: int = 0
	var count: int = 0
	for root in ["res://src", "res://presentation"]:
		for path in _find_scripts(root):
			count += 1
			var script: Resource = load(path)
			if script == null or (script is GDScript and not (script as GDScript).can_instantiate() and not (script as GDScript).is_abstract()):
				printerr("SCRIPT CHECK FAILED: ", path)
				failures += 1
	print("Checked %d scripts, %d failed" % [count, failures])
	quit(1 if failures > 0 else 0)


func _find_scripts(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	var names: PackedStringArray = dir.get_files()
	names.sort()
	for file_name in names:
		if file_name.ends_with(".gd"):
			found.append(dir_path.path_join(file_name))
	var subdirs: PackedStringArray = dir.get_directories()
	subdirs.sort()
	for sub in subdirs:
		found.append_array(_find_scripts(dir_path.path_join(sub)))
	return found
