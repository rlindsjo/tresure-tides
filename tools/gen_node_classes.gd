# Generates tools/node_classes.txt, the list of engine classes that tools/check_layers.sh
# forbids in src/ (everything derived from Node, plus Node, SceneTree, Viewport, Window,
# MainLoop and the InputEvent family).
#
# Regenerate after every Godot upgrade (the class list changes between versions):
#   godot --headless --script tools/gen_node_classes.gd
# then commit the changed tools/node_classes.txt.
extends SceneTree


func _init() -> void:
	var names: Dictionary = {}
	for base in ["Node", "SceneTree", "Viewport", "Window", "MainLoop", "InputEvent"]:
		names[base] = true
		for cls in ClassDB.get_inheriters_from_class(base):
			names[String(cls)] = true
	var sorted: Array = names.keys()
	sorted.sort()
	var path: String = ProjectSettings.globalize_path("res://tools/node_classes.txt")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("cannot write " + path)
		quit(1)
		return
	for n in sorted:
		f.store_line(n)
	f.close()
	print("wrote %d classes to %s" % [sorted.size(), path])
	quit(0)
