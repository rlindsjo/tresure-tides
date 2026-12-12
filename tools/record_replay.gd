extends SceneTree
# Records or refreshes a replay file with its expected hash and results.
#
# Run from the project root (arguments after "--"):
#   godot --headless --path . --script tools/record_replay.gd -- --reason "why" [out_path]
#   godot --headless --path . --script tools/record_replay.gd -- --reason "why" --rerecord <file>
#   godot --headless --path . --script tools/record_replay.gd -- --reason "why" --generated [out_path]
#   godot --headless --path . --script tools/record_replay.gd -- --reason "why" --fleet [out_path]
#   godot --headless --path . --script tools/record_replay.gd -- --reason "why" --ai [out_path]
#   godot --headless --path . --script tools/record_replay.gd -- --reason "why" --m4 <name>
#
# With --m4 <name> it records one of the M4 replays (M4Voyages, tests/fixtures/m4_voyages.gd:
# AI voyage with a mode and an event kind) to tests/replays/<name>.json.
# With --ai it runs the M3 AI voyage (AiVoyageScript, tests/fixtures/ai_voyage.gd: three
# AI captains and an idle human) and records every command they issued; default output
# tests/replays/m3_ai_voyage.json. The replay plays back without the AI.
#
# Without --rerecord it records the scripted voyage (tests/fixtures/scripted_voyage.gd)
# on the ValidMapBuilder map; default output tests/replays/m1_basic_loop.json.
# With --generated it records ScriptedVoyage.generated_commands on the map
# MapGenerator makes from ScriptedVoyage.GENERATED_MAP_SEED (map source
# {"generator": "v1", ...}); default output tests/replays/m1_generated_map.json.
# With --fleet it records the M2b fleet voyage (FleetVoyage, tests/fixtures/fleet_voyage.gd:
# the player buys a second sloop) on the generated map of FleetVoyage.MAP_SEED;
# default output tests/replays/m2b_fleet.json.
# With --rerecord it re-runs the file's own map and commands and rewrites it.
# --reason is required and stored as "recorded_because". Before writing, the
# old and new results are printed per captain. A regeneration must also be
# explained in docs/decisions.md or the review log. Files are written with a tab
# indent, sorted keys and full float precision so diffs can be reviewed.

const DEFAULT_OUT: String = "res://tests/replays/m1_basic_loop.json"
const GENERATED_OUT: String = "res://tests/replays/m1_generated_map.json"
const FLEET_OUT: String = "res://tests/replays/m2b_fleet.json"
const AI_OUT: String = "res://tests/replays/m3_ai_voyage.json"


func _init() -> void:
	var reason: String = ""
	var rerecord: String = ""
	var out_path: String = DEFAULT_OUT
	var generated: bool = false
	var fleet: bool = false
	var ai_voyage: bool = false
	var positional: bool = false
	var m4_name: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		if (args[i] == "--reason" or args[i] == "--rerecord") and i + 1 >= args.size():
			_fail(args[i] + " needs a value")
			return
		if args[i] == "--reason":
			reason = args[i + 1]
			i += 2
		elif args[i] == "--rerecord":
			rerecord = args[i + 1]
			i += 2
		elif args[i] == "--generated":
			generated = true
			out_path = GENERATED_OUT
			i += 1
		elif args[i] == "--m4":
			if i + 1 >= args.size() or not M4Voyages.SCRIPTS.has(args[i + 1]):
				_fail("--m4 needs one of " + ", ".join(M4Voyages.names()))
				return
			m4_name = args[i + 1]
			out_path = "res://tests/replays/%s.json" % m4_name
			i += 2
		elif args[i] == "--ai":
			ai_voyage = true
			out_path = AI_OUT
			i += 1
		elif args[i] == "--fleet":
			fleet = true
			out_path = FLEET_OUT
			i += 1
		elif args[i].begins_with("--"):
			_fail("unknown flag " + args[i])
			return
		elif positional:
			_fail("more than one output path given")
			return
		else:
			out_path = args[i]
			positional = true
			i += 1
	if reason.strip_edges().is_empty():
		_fail("--reason \"<why the expectation changes>\" is required")
		return
	var old: Replay = null
	var source: Replay = null
	if rerecord != "":
		source = _read(rerecord)
		if source == null:
			_fail("cannot read replay " + rerecord)
			return
		out_path = rerecord
		old = source
	elif fleet:
		old = _read(out_path) if FileAccess.file_exists(out_path) else null
		source = Replay.new()
		source.map_source = {"generator": Replay.GENERATOR_V1, "seed": FleetVoyage.MAP_SEED,
			"captain_count": FleetVoyage.CAPTAINS}
		var fleet_voyage := FleetVoyage.new()
		source.commands = fleet_voyage.commands(Replay.build_map_from(source.map_source))
		source.sim_seed = FleetVoyage.SIM_SEED
		source.duration_seconds = fleet_voyage.duration_seconds
		source.ship_classes = FleetVoyage.SHIP_CLASSES
	elif m4_name != "":
		old = _read(out_path) if FileAccess.file_exists(out_path) else null
		source = Replay.new()
		source.map_source = M4Voyages.map_source(m4_name)
		source.sim_seed = int(M4Voyages.SCRIPTS[m4_name]["sim_seed"])
		source.duration_seconds = M4Voyages.duration(m4_name)
		source.ship_classes = M4Voyages.SHIP_CLASSES
		source.commands = M4Voyages.run(m4_name, source.sim_seed).commands
	elif ai_voyage:
		old = _read(out_path) if FileAccess.file_exists(out_path) else null
		source = Replay.new()
		source.map_source = AiVoyageScript.map_source()
		source.sim_seed = AiVoyageScript.SIM_SEED
		source.duration_seconds = AiVoyageScript.DURATION_SECONDS
		source.ship_classes = AiVoyageScript.SHIP_CLASSES
		source.commands = AiVoyageScript.run().commands
	elif generated:
		old = _read(out_path) if FileAccess.file_exists(out_path) else null
		source = Replay.new()
		source.map_source = {"generator": Replay.GENERATOR_V1,
			"seed": ScriptedVoyage.GENERATED_MAP_SEED,
			"captain_count": ScriptedVoyage.GENERATED_CAPTAINS}
		var map: SeaMap = Replay.build_map_from(source.map_source)
		source.sim_seed = ScriptedVoyage.GENERATED_SIM_SEED
		source.duration_seconds = ScriptedVoyage.GENERATED_DURATION_SECONDS
		source.ship_classes = ScriptedVoyage.GENERATED_SHIP_CLASSES
		source.commands = ScriptedVoyage.generated_commands(map)
	else:
		old = _read(out_path) if FileAccess.file_exists(out_path) else null
		source = Replay.new()
		source.map_source = ValidMapBuilder.build().to_dict()
		source.sim_seed = ScriptedVoyage.SIM_SEED
		source.duration_seconds = ScriptedVoyage.DURATION_SECONDS
		source.ship_classes = ScriptedVoyage.SHIP_CLASSES
		source.commands = ScriptedVoyage.commands()
	var fresh: Replay = Replay.record(source.map_source, source.sim_seed,
		source.duration_seconds, source.ship_classes, source.commands, source.bonuses)
	if fresh == null:
		_fail("the voyage could not run")
		return
	var version: Dictionary = Engine.get_version_info()
	fresh.recorded_with = {"godot": "%d.%d.%d" % [version["major"], version["minor"],
		version["patch"]]}
	fresh.recorded_because = reason
	_print_comparison(old, fresh)
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		_fail("cannot write " + out_path)
		return
	file.store_string(JSON.stringify(fresh.to_dict(), "\t", true, true) + "\n")
	file.close()
	print("Wrote ", out_path)
	quit(0)


func _read(path: String) -> Replay:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Replay.from_dict(parsed) if parsed is Dictionary else null


func _print_comparison(old: Replay, fresh: Replay) -> void:
	print("hash old ", old.expected_hash if old != null else "(none)")
	print("hash new ", fresh.expected_hash)
	for i: int in fresh.expected_results.size():
		var row: Dictionary = fresh.expected_results[i]
		var line: String = "captain %d: value %d place %d" % [row["captain_id"], row["value"],
			row["place"]]
		if old != null and i < old.expected_results.size():
			var was: Dictionary = old.expected_results[i]
			line += "   (was value %d place %d)" % [was["value"], was["place"]]
		print(line)


func _fail(message: String) -> void:
	printerr("record_replay: ", message)
	quit(1)
