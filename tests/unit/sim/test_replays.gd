extends GutTest
## Runs every replay file in tests/replays/ and checks hash and results.

const DIR: String = "res://tests/replays"


func _files() -> Array[String]:
	var out: Array[String] = []
	for name: String in DirAccess.get_files_at(DIR):
		if name.ends_with(".json"):
			out.append(DIR + "/" + name)
	out.sort()
	return out


func _load(path: String) -> Replay:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Replay.from_dict(parsed) if parsed is Dictionary else null


func _scripted() -> Replay:
	return Replay.record(ValidMapBuilder.build().to_dict(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES, ScriptedVoyage.commands())


func test_there_is_at_least_one_replay() -> void:
	assert_gt(_files().size(), 0)


func test_every_replay_file_reproduces_its_expected_hash_and_results() -> void:
	for path: String in _files():
		var replay: Replay = _load(path)
		assert_not_null(replay, "%s parses" % path)
		if replay == null:
			continue
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_true(replay.run(), "%s runs (generator maps need MapGenerator)" % path)
		assert_eq(replay.verify(), "", path)
		assert_eq(StateHash.of(replay.to_dict()), StateHash.of(Replay.from_dict(raw).to_dict()))


func test_recorded_replay_survives_json_and_replays_the_same() -> void:
	var recorded: Replay = _scripted()
	assert_not_null(recorded)
	var parsed: Variant = JSON.parse_string(JSON.stringify(recorded.to_dict(), "", true, true))
	var loaded: Replay = Replay.from_dict(parsed)
	assert_not_null(loaded)
	assert_true(loaded.run())
	assert_eq(loaded.verify(), "")
	assert_eq(loaded.final_hash, recorded.expected_hash)
	assert_eq(StateHash.of(loaded.to_dict()), StateHash.of(recorded.to_dict()))
	assert_false(StateHash.has_unsupported(recorded.to_dict()))


func test_replay_result_matches_a_live_voyage() -> void:
	var recorded: Replay = _scripted()
	var v: Voyage = Voyage.create(ValidMapBuilder.build(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES)
	for cmd: Command in ScriptedVoyage.commands():
		v.submit(cmd)
	v.run_until_end()
	assert_eq(recorded.final_hash, StateHash.of(v.get_state().to_dict()))
	assert_eq(recorded.result.to_dict(), VoyageResult.from_state(v.get_state()).to_dict())
	assert_false(StateHash.has_unsupported(v.get_state().to_dict()))


func test_verify_reports_a_wrong_hash_or_result() -> void:
	var replay: Replay = _scripted()
	replay.expected_hash = "0000"
	assert_string_contains(replay.verify(), "final hash")
	replay.expected_hash = replay.final_hash
	replay.expected_results[0]["value"] += 1
	assert_string_contains(replay.verify(), "results")


func test_changed_command_changes_the_hash() -> void:
	var cmds: Array[Command] = ScriptedVoyage.commands()
	cmds.pop_back()
	var other: Replay = Replay.record(ValidMapBuilder.build().to_dict(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES, cmds)
	assert_ne(other.expected_hash, _scripted().expected_hash)


func test_generator_map_source_loads_but_cannot_run_until_the_generator_exists() -> void:
	var d: Dictionary = _scripted().to_dict()
	d["map"] = {"generator": "v1", "seed": 7, "captain_count": 4}
	var replay: Replay = Replay.from_dict(d)
	assert_not_null(replay)
	assert_eq(replay.map_source["generator"], "v1")
	assert_null(replay.build_map())  # HOOK in Replay._generate_map
	assert_false(replay.run())


func test_from_dict_rejects_malformed_replays() -> void:
	var good: Dictionary = _scripted().to_dict()
	assert_not_null(Replay.from_dict(good))
	assert_null(Replay.from_dict({}))
	for key: String in ["format_version", "map", "sim_seed", "duration_seconds",
			"ship_classes", "commands", "expected"]:
		var d: Dictionary = good.duplicate()
		d.erase(key)
		assert_null(Replay.from_dict(d), "missing %s" % key)
	var bad_version: Dictionary = good.duplicate()
	bad_version["format_version"] = 99
	assert_null(Replay.from_dict(bad_version))
	var bad_map: Dictionary = good.duplicate()
	bad_map["map"] = {"generator": "v9", "seed": 1, "captain_count": 4}
	assert_null(Replay.from_dict(bad_map))
	bad_map["map"] = {"foo": 1}
	assert_null(Replay.from_dict(bad_map))
	var bad_cmd: Dictionary = good.duplicate(true)
	bad_cmd["commands"][0] = {"type": "nope"}
	assert_null(Replay.from_dict(bad_cmd))
	var bad_expected: Dictionary = good.duplicate(true)
	bad_expected["expected"]["results"][0].erase("place")
	assert_null(Replay.from_dict(bad_expected))
	var bad_hash: Dictionary = good.duplicate(true)
	bad_hash["expected"]["final_hash"] = 5
	assert_null(Replay.from_dict(bad_hash))


func test_run_fails_for_unusable_inputs() -> void:
	var replay: Replay = _scripted()
	replay.ship_classes = [0] as Array[int]
	assert_false(replay.run())
	replay = _scripted()
	replay.commands[0].tick = 999999  # beyond the duration: submit refuses
	assert_false(replay.run())
