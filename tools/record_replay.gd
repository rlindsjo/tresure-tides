extends SceneTree
# Records the scripted voyage (tests/unit/sim/scripted_voyage.gd) on the
# ValidMapBuilder map into a replay file, with its expected hash and results.
# Run from the project root:
#   godot --headless --path . --script tools/record_replay.gd [-- out_path]
# Default output: tests/replays/m1_basic_loop.json. Re-run it whenever rules
# change on purpose, review the diff of the result, and commit the new file.


func _init() -> void:
	var out_path: String = "res://tests/replays/m1_basic_loop.json"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = args[0]
	var map: SeaMap = ValidMapBuilder.build()
	var replay: Replay = Replay.record(map.to_dict(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES, ScriptedVoyage.commands())
	if replay == null:
		printerr("record_replay: the scripted voyage could not run")
		quit(1)
		return
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		printerr("record_replay: cannot write ", out_path)
		quit(1)
		return
	file.store_string(JSON.stringify(replay.to_dict(), "", true, true) + "\n")
	file.close()
	print("Wrote ", out_path, " hash ", replay.expected_hash)
	for row: Dictionary in replay.result.rows:
		print(row)
	quit(0)
