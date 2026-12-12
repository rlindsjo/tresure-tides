extends SceneTree
# Finds the sim seeds for the M4 replays (tests/fixtures/m4_voyages.gd) and prints them.
#   godot --headless --path . --script tools/scan_m4_seeds.gd


func _init() -> void:
	for name: String in M4Voyages.names():
		print(name, " sim_seed ", M4Voyages.scan(name))
	quit(0)
