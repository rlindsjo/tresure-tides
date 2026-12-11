class_name Replay
extends RefCounted
## A recorded voyage: map source, sim seed, duration, ship classes and every
## command. Running it must reproduce the expected result and final state hash.
##
## File format (JSON, written with JSON.stringify(d, "\t", true, true): tab
## indent, sorted keys, full float precision, so diffs can be reviewed):
##   format_version: 2 (1 is refused: its commands have no ship_id; see format_error)
##   map: either the full SeaMap dict ("tiles" key present), or
##        {"generator": "v1", "seed": N, "captain_count": C}
##   sim_seed, duration_seconds, ship_classes: [int], commands: [Command dicts]
##   bonuses: the player's harbour bonuses (VoyageBonuses); optional, written only
##        when not default, so a replay carries its own bonuses and never reads a harbour
##   expected: {final_hash: String, results: [{captain_id, value, place}]}
##   recorded_with: {godot: "4.7.2"}, recorded_because: String (why the
##   expectation was last regenerated; both set by tools/record_replay.gd)
## The hash depends on exact float formatting, so it holds for the same build
## and rules only; regenerate it when rules change (tests/replays/README.md).

const FORMAT_VERSION: int = 2
const GENERATOR_V1: String = "v1"

var map_source: Dictionary = {}
var sim_seed: int = 0
var duration_seconds: float = 0.0
var ship_classes: Array[int] = []
var commands: Array[Command] = []
## VoyageBonuses dictionary; empty means none.
var bonuses: Dictionary = {}
var expected_hash: String = ""
## Per captain in id order: {captain_id, value, place}.
var expected_results: Array[Dictionary] = []

## Provenance, written by the recording tool (src/ cannot read the engine).
var recorded_with: Dictionary = {}
var recorded_because: String = ""

## Filled by run().
var result: VoyageResult = null
var final_hash: String = ""


## Runs the commands on a fresh voyage and records the outcome as expected.
## Returns null if the replay cannot run (bad map, classes or commands).
static func record(map_source: Dictionary, sim_seed: int, duration_seconds: float,
		ship_classes: Array[int], commands: Array[Command], bonuses: Dictionary = {}) -> Replay:
	var r := Replay.new()
	var clean: Variant = VoyageBonuses.normalised(bonuses)
	if clean == null:
		return null
	r.bonuses = {} if VoyageBonuses.is_default(clean) else clean
	r.map_source = map_source
	r.sim_seed = sim_seed
	r.duration_seconds = duration_seconds
	r.ship_classes = ship_classes.duplicate()
	for cmd: Command in commands:
		var copy: Command = Command.from_dict(cmd.to_dict())
		if copy == null:
			return null
		r.commands.append(copy)
	if not r.run():
		return null
	r.expected_hash = r.final_hash
	r.expected_results = r._summary()
	return r


## Plays the voyage to its end and sets `result` and `final_hash`. False if
## the map cannot be built, the voyage cannot be created or a command is
## refused.
func run() -> bool:
	var voyage: Voyage = create_voyage()
	if voyage == null:
		return false
	for cmd: Command in commands:
		if not voyage.submit(cmd):
			return false
	voyage.run_until_end()
	var state: VoyageState = voyage.get_state()
	result = VoyageResult.from_state(state)
	final_hash = StateHash.of(state.to_dict())
	return true


## A fresh voyage at tick 0 with this replay's map, seed, duration, classes and
## bonuses (no commands submitted), or null if the map or voyage cannot be built.
func create_voyage() -> Voyage:
	var map: SeaMap = build_map()
	if map == null:
		return null
	return Voyage.create(map, sim_seed, duration_seconds, ship_classes, null, bonuses)


## The map described by map_source, or null.
func build_map() -> SeaMap:
	return build_map_from(map_source)


## The map for a normalised map source (full SeaMap dict or generator form).
static func build_map_from(source: Dictionary) -> SeaMap:
	if source.has("generator"):
		return _generate_map(source)
	return SeaMap.from_dict(source)


## Generated-map sources: {"generator": "v1", "seed": N, "captain_count": C}.
static func _generate_map(source: Dictionary) -> SeaMap:
	if str(source["generator"]) != GENERATOR_V1:
		return null
	return MapGenerator.generate(int(source["seed"]), int(source["captain_count"]))


## Empty string if run() reproduced the expectation, else what differed:
## results per captain first, and if only the hash differs, a note saying so.
## Call after run().
func verify() -> String:
	if result == null:
		return "not run"
	var changes: Array[String] = describe_changes(expected_results, _summary())
	if not changes.is_empty():
		return "; ".join(changes)
	if final_hash != expected_hash:
		return "results unchanged; final state differs (hash %s, expected %s)" \
			% [final_hash, expected_hash]
	return ""


## One line per captain whose value or place differs, such as
## "captain 3: value 7→8, place 4→3". Both arrays hold {captain_id, value, place}.
static func describe_changes(old: Array[Dictionary], now: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	if old.size() != now.size():
		out.append("captain count %d, expected %d" % [now.size(), old.size()])
		return out
	for i: int in old.size():
		var parts: Array[String] = []
		for key: String in ["value", "place"]:
			if old[i][key] != now[i][key]:
				parts.append("%s %d→%d" % [key, old[i][key], now[i][key]])
		if not parts.is_empty():
			out.append("captain %d: %s" % [old[i]["captain_id"], ", ".join(parts)])
	return out


func _summary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in result.rows:
		out.append({"captain_id": row["captain_id"], "value": row["value"],
			"place": row["place"]})
	return out


func to_dict() -> Dictionary:
	var cmds: Array = []
	for cmd: Command in commands:
		cmds.append(cmd.to_dict())
	var classes: Array = []
	for kind: int in ship_classes:
		classes.append(kind)
	var results: Array = []
	for row: Dictionary in expected_results:
		results.append(row.duplicate())
	var out: Dictionary = {
		"format_version": FORMAT_VERSION, "map": map_source, "sim_seed": sim_seed,
		"duration_seconds": duration_seconds, "ship_classes": classes, "commands": cmds,
		"expected": {"final_hash": expected_hash, "results": results},
		"recorded_with": recorded_with.duplicate(), "recorded_because": recorded_because,
	}
	if not VoyageBonuses.is_default(bonuses):
		out["bonuses"] = bonuses.duplicate(true)
	return out


## Empty if the dictionary's format_version is the supported one, else a
## message saying what is wrong (from_dict returns null for those).
static func format_error(d: Dictionary) -> String:
	if not SimDict.has_num(d, "format_version"):
		return "replay has no format_version"
	var version: int = int(d["format_version"])
	if version == FORMAT_VERSION:
		return ""
	if version < FORMAT_VERSION:
		return "replay format_version %d is no longer supported (need %d; commands now carry ship_id): re-record it" \
			% [version, FORMAT_VERSION]
	return "replay format_version %d is newer than this build supports (%d)" \
		% [version, FORMAT_VERSION]


## Returns null on any malformed part, an unsupported format_version (see
## format_error) or an unknown map source.
static func from_dict(d: Dictionary) -> Replay:
	if format_error(d) != "":
		return null
	for key: String in ["sim_seed", "duration_seconds"]:
		if not SimDict.has_num(d, key):
			return null
	for key: String in ["map", "expected"]:
		if not d.get(key, null) is Dictionary:
			return null
	for key: String in ["ship_classes", "commands"]:
		if not d.get(key, null) is Array:
			return null
	if not d.get("recorded_with", null) is Dictionary or not d.get("recorded_because", null) is String:
		return null
	var r := Replay.new()
	r.recorded_with = d["recorded_with"].duplicate()
	r.recorded_because = d["recorded_because"]
	if not _read_map_source(r, d["map"]):
		return null
	if d.has("bonuses"):
		var b: Variant = null
		if d["bonuses"] is Dictionary and not (d["bonuses"] as Dictionary).is_empty():
			b = VoyageBonuses.normalised(d["bonuses"])
		if b == null:
			return null
		r.bonuses = {} if VoyageBonuses.is_default(b) else b
	r.sim_seed = int(d["sim_seed"])
	r.duration_seconds = float(d["duration_seconds"])
	for kind: Variant in d["ship_classes"]:
		if not SimDict.is_num(kind):
			return null
		r.ship_classes.append(int(kind))
	for cd: Variant in d["commands"]:
		var cmd: Command = Command.from_dict(cd) if cd is Dictionary else null
		if cmd == null:
			return null
		r.commands.append(cmd)
	return r if r._read_expected(d["expected"]) else null


## Stores the map source normalised (ints are ints again after JSON), so the
## replay hashes the same before and after a file round trip.
static func _read_map_source(r: Replay, source: Dictionary) -> bool:
	if source.has("generator"):
		if str(source["generator"]) != GENERATOR_V1 or not SimDict.has_num(source, "seed") \
				or not SimDict.has_num(source, "captain_count"):
			return false
		r.map_source = {"generator": GENERATOR_V1, "seed": int(source["seed"]),
			"captain_count": int(source["captain_count"])}
		return true
	var map: SeaMap = SeaMap.from_dict(source)
	if map == null:
		return false
	r.map_source = map.to_dict()
	return true


func _read_expected(e: Dictionary) -> bool:
	if not e.get("final_hash", null) is String or not e.get("results", null) is Array:
		return false
	expected_hash = e["final_hash"]
	for v: Variant in e["results"]:
		if not v is Dictionary:
			return false
		for key: String in ["captain_id", "value", "place"]:
			if not SimDict.has_num(v, key):
				return false
		expected_results.append({"captain_id": int(v["captain_id"]), "value": int(v["value"]),
			"place": int(v["place"])})
	return true
