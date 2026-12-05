class_name Replay
extends RefCounted
## A recorded voyage: map source, sim seed, duration, ship classes and every
## command. Running it must reproduce the expected result and final state hash.
##
## File format (JSON, written with JSON.stringify(d, "", true, true)):
##   format_version: 1
##   map: either the full SeaMap dict ("tiles" key present), or
##        {"generator": "v1", "seed": N, "captain_count": C}
##   sim_seed, duration_seconds, ship_classes: [int], commands: [Command dicts]
##   expected: {final_hash: String, results: [{captain_id, value, place}]}
## The hash depends on exact float formatting, so it holds for the same build
## and rules only; regenerate it when rules change (tests/replays/README.md).

const FORMAT_VERSION: int = 1
const GENERATOR_V1: String = "v1"

var map_source: Dictionary = {}
var sim_seed: int = 0
var duration_seconds: float = 0.0
var ship_classes: Array[int] = []
var commands: Array[Command] = []
var expected_hash: String = ""
## Per captain in id order: {captain_id, value, place}.
var expected_results: Array[Dictionary] = []

## Filled by run().
var result: VoyageResult = null
var final_hash: String = ""


## Runs the commands on a fresh voyage and records the outcome as expected.
## Returns null if the replay cannot run (bad map, classes or commands).
static func record(map_source: Dictionary, sim_seed: int, duration_seconds: float,
		ship_classes: Array[int], commands: Array[Command]) -> Replay:
	var r := Replay.new()
	r.map_source = map_source
	r.sim_seed = sim_seed
	r.duration_seconds = duration_seconds
	r.ship_classes = ship_classes
	r.commands = commands
	if not r.run():
		return null
	r.expected_hash = r.final_hash
	r.expected_results = r._summary()
	return r


## Plays the voyage to its end and sets `result` and `final_hash`. False if
## the map cannot be built, the voyage cannot be created or a command is
## refused.
func run() -> bool:
	var map: SeaMap = build_map()
	if map == null:
		return false
	var voyage: Voyage = Voyage.create(map, sim_seed, duration_seconds, ship_classes)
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


## The map described by map_source, or null.
func build_map() -> SeaMap:
	if map_source.has("generator"):
		return _generate_map(map_source)
	return SeaMap.from_dict(map_source)


## HOOK: generated-map replays. MapGenerator is not merged yet; when it is,
## switch on map["generator"] == GENERATOR_V1 and return
## MapGenerator.generate(int(map["seed"]), int(map["captain_count"])) (adjust
## to its real API). Until then such replays cannot run.
static func _generate_map(_source: Dictionary) -> SeaMap:
	return null


## Empty string if run() reproduced the expectation, else what differed.
## Call after run().
func verify() -> String:
	if result == null:
		return "not run"
	var problems: Array[String] = []
	if final_hash != expected_hash:
		problems.append("final hash %s, expected %s" % [final_hash, expected_hash])
	if _summary() != expected_results:
		problems.append("results %s, expected %s" % [_summary(), expected_results])
	return "; ".join(problems)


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
	return {
		"format_version": FORMAT_VERSION, "map": map_source, "sim_seed": sim_seed,
		"duration_seconds": duration_seconds, "ship_classes": classes, "commands": cmds,
		"expected": {"final_hash": expected_hash, "results": results},
	}


## Returns null on any malformed part, an unknown format_version or an
## unknown map source.
static func from_dict(d: Dictionary) -> Replay:
	if not SimDict.has_num(d, "format_version") or int(d["format_version"]) != FORMAT_VERSION:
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
	var r := Replay.new()
	if not _read_map_source(r, d["map"]):
		return null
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
