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


var _recorded: Replay = null


## The scripted voyage is run once for the whole file.
func before_all() -> void:
	_recorded = Replay.record(ValidMapBuilder.build().to_dict(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES, ScriptedVoyage.commands())


## A fresh, independently editable copy of the recorded replay, with the
## outcome of its run already filled in (it is not run again).
func _scripted() -> Replay:
	var copy: Replay = Replay.from_dict(_recorded.to_dict())
	copy.result = _recorded.result
	copy.final_hash = _recorded.final_hash
	return copy


func test_there_is_at_least_one_replay() -> void:
	assert_gt(_files().size(), 0)


func test_every_replay_file_reproduces_its_expected_hash_and_results() -> void:
	for path: String in _files():
		var replay: Replay = _load(path)
		assert_not_null(replay, "%s parses" % path)
		if replay == null:
			continue
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_true(replay.run(), "%s runs" % path)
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


func test_verify_names_the_captain_whose_result_changed() -> void:
	var replay: Replay = _scripted()
	var row: Dictionary = replay.expected_results[2]
	row["value"] += 1
	row["place"] -= 1
	assert_eq(replay.verify(), "captain 3: value %d→%d, place %d→%d" % [
		row["value"], row["value"] - 1, row["place"], row["place"] + 1])


func test_verify_says_so_when_only_the_hash_differs() -> void:
	var replay: Replay = _scripted()
	replay.expected_hash = "0000"
	assert_string_contains(replay.verify(), "results unchanged; final state differs")


func test_verify_reports_a_captain_count_mismatch() -> void:
	var replay: Replay = _scripted()
	replay.expected_results.pop_back()
	assert_string_contains(replay.verify(), "captain count 4, expected 3")


func test_provenance_survives_a_file_round_trip() -> void:
	var replay: Replay = _scripted()
	replay.recorded_with = {"godot": "4.7.2"}
	replay.recorded_because = "test"
	var parsed: Variant = JSON.parse_string(JSON.stringify(replay.to_dict(), "\t", true, true))
	var loaded: Replay = Replay.from_dict(parsed)
	assert_eq(loaded.recorded_with, {"godot": "4.7.2"})
	assert_eq(loaded.recorded_because, "test")


## Commands of the script that start in the first 2 s, for cheap recordings.
func _early_commands() -> Array[Command]:
	var out: Array[Command] = []
	for cmd: Command in ScriptedVoyage.commands():
		if cmd.tick < 40:
			out.append(cmd)
	return out


func _record_short(cmds: Array[Command], classes: Array[int]) -> Replay:
	return Replay.record(ValidMapBuilder.build().to_dict(), ScriptedVoyage.SIM_SEED, 2.0,
		classes, cmds)


func test_record_copies_its_inputs() -> void:
	var cmds: Array[Command] = _early_commands()
	var classes: Array[int] = ScriptedVoyage.SHIP_CLASSES.duplicate()
	var replay: Replay = _record_short(cmds, classes)
	cmds[0].tick = 5
	classes[0] = 2
	assert_eq(replay.commands[0].tick, 0)
	assert_eq(replay.ship_classes[0], ShipClass.Kind.SLOOP)
	assert_ne(replay.commands[0], cmds[0])


func test_changed_command_changes_the_hash() -> void:
	var cmds: Array[Command] = _early_commands()
	var base: Replay = _record_short(cmds, ScriptedVoyage.SHIP_CLASSES)
	cmds.pop_back()
	var other: Replay = _record_short(cmds, ScriptedVoyage.SHIP_CLASSES)
	assert_ne(other.expected_hash, base.expected_hash)


func test_generator_replay_loads_builds_the_generated_map_and_runs() -> void:
	var d: Dictionary = _scripted().to_dict()
	d["map"] = {"generator": "v1", "seed": 7, "captain_count": 4}
	var replay: Replay = Replay.from_dict(d)
	assert_not_null(replay)
	assert_eq(replay.map_source, {"generator": "v1", "seed": 7, "captain_count": 4})
	var map: SeaMap = replay.build_map()
	assert_not_null(map)
	assert_eq(StateHash.of(map.to_dict()), StateHash.of(MapGenerator.generate(7, 4).to_dict()))
	replay.commands.clear()
	assert_true(replay.run())
	assert_eq(replay.result.rows.size(), 4)


func test_generator_with_unusable_captain_count_cannot_run() -> void:
	var d: Dictionary = _scripted().to_dict()
	d["map"] = {"generator": "v1", "seed": 7, "captain_count": 9}
	var replay: Replay = Replay.from_dict(d)
	assert_not_null(replay)
	assert_null(replay.build_map())
	assert_false(replay.run())


func test_unknown_generator_name_is_rejected() -> void:
	var d: Dictionary = _scripted().to_dict()
	d["map"] = {"generator": "v2", "seed": 7, "captain_count": 4}
	assert_null(Replay.from_dict(d))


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
	for key: String in ["recorded_with", "recorded_because"]:
		var no_provenance: Dictionary = good.duplicate()
		no_provenance.erase(key)
		assert_null(Replay.from_dict(no_provenance), "missing %s" % key)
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


func test_version_1_replays_are_refused_with_a_clear_error() -> void:
	var d: Dictionary = _scripted().to_dict()
	d["format_version"] = 1
	assert_null(Replay.from_dict(d))
	var message: String = Replay.format_error(d)
	assert_string_contains(message, "format_version 1")
	assert_string_contains(message, "re-record")


func test_format_error_is_empty_for_the_current_version_and_names_other_problems() -> void:
	var d: Dictionary = _scripted().to_dict()
	assert_eq(Replay.FORMAT_VERSION, 2)
	assert_eq(Replay.format_error(d), "")
	d["format_version"] = 3
	assert_string_contains(Replay.format_error(d), "newer")
	d.erase("format_version")
	assert_string_contains(Replay.format_error(d), "no format_version")


# --- M2b fleet replay -------------------------------------------------------

const FLEET_REPLAY: String = "res://tests/replays/m2b_fleet.json"


## Runs the fleet replay's own map and commands, collecting every event.
func _fleet_events() -> Array[GameEvent]:
	var replay: Replay = _load(FLEET_REPLAY)
	var v: Voyage = replay.create_voyage()
	for cmd: Command in replay.commands:
		v.submit(cmd)
	var out: Array[GameEvent] = []
	while not v.get_state().ended:
		v.step()
		out.append_array(v.drain_events())
	return out


func test_fleet_replay_exists_uses_a_generated_map_and_no_rival_commands() -> void:
	var replay: Replay = _load(FLEET_REPLAY)
	assert_not_null(replay)
	assert_eq(replay.map_source["generator"], "v1")
	for cmd: Command in replay.commands:
		assert_eq(cmd.captain_id, FleetVoyage.PLAYER, "rivals stay idle")


func test_fleet_replay_has_the_player_buying_a_ship() -> void:
	var bought: Array[GameEvent] = SimHelpers.of_type(_fleet_events(), ShipPurchase.EVENT_SHIP_BOUGHT)
	assert_eq(bought.size(), 1)
	assert_eq(bought[0].data["captain_id"], FleetVoyage.PLAYER)
	assert_eq(bought[0].data["ship_id"], FleetVoyage.bought_ship_id())
	assert_eq(bought[0].data["buyer_ship_id"], FleetVoyage.first_ship_id())


func test_fleet_replay_has_the_bought_ship_banking_something() -> void:
	var banked_by_new_ship: int = 0
	for e: GameEvent in SimHelpers.of_type(_fleet_events(), BankingSystem.EVENT_ITEM_BANKED):
		if e.data["ship_id"] == FleetVoyage.bought_ship_id():
			banked_by_new_ship += 1
	assert_gt(banked_by_new_ship, 0)


func test_fleet_replay_orders_both_ships_after_the_purchase() -> void:
	var replay: Replay = _load(FLEET_REPLAY)
	var bought_tick: int = -1
	for e: GameEvent in SimHelpers.of_type(_fleet_events(), ShipPurchase.EVENT_SHIP_BOUGHT):
		bought_tick = e.tick
	var ordered: Dictionary = {}
	for cmd: Command in replay.commands:
		if cmd is SailToCommand and cmd.tick >= bought_tick:
			ordered[cmd.ship_id] = true
	assert_true(ordered.has(FleetVoyage.first_ship_id()))
	assert_true(ordered.has(FleetVoyage.bought_ship_id()))


## Game events of a replay played back with commands only (no AI).
func _events_of(path: String) -> Array[GameEvent]:
	var replay: Replay = _load(path)
	var voyage: Voyage = replay.create_voyage()
	for cmd: Command in replay.commands:
		voyage.submit(cmd)
	var out: Array[GameEvent] = []
	while not voyage.get_state().ended:
		voyage.step()
		out.append_array(voyage.drain_events())
	return out


func test_m4_replays_cover_every_mode_and_every_event_kind() -> void:
	var modes: Dictionary = {}
	var kinds: Dictionary = {}
	for name: String in M4Voyages.names():
		var path: String = "%s/%s.json" % [DIR, name]
		assert_true(FileAccess.file_exists(path), name + " exists")
		var replay: Replay = _load(path)
		modes[VoyageMode.from_seconds(replay.duration_seconds)] = true
		var started: Array[GameEvent] = SimHelpers.of_type(_events_of(path),
			EventSystem.EVENT_STARTED)
		assert_eq(started.size(), 1, name + " starts exactly one event")
		if not started.is_empty():
			assert_eq(started[0].data["kind"], M4Voyages.SCRIPTS[name]["kind"], name)
			kinds[started[0].data["kind"]] = true
	for mode: int in VoyageMode.ALL:
		assert_true(modes.has(mode), "mode %s covered" % VoyageMode.name_of(mode))
	for kind: String in EventPlanner.KINDS:
		assert_true(kinds.has(kind), "event %s covered" % kind)


func test_m4_reveal_replay_has_a_bottle_pickup() -> void:
	var events: Array[GameEvent] = _events_of(DIR + "/m4_standard_reveal.json")
	assert_gt(SimHelpers.of_type(events, BottleSystem.EVENT_BOTTLE_COLLECTED).size(), 0)


func test_m4_serpent_replay_swallows_a_crate() -> void:
	var events: Array[GameEvent] = _events_of(DIR + "/m4_standard_serpent.json")
	assert_gt(SimHelpers.of_type(events, SerpentEvent.EVENT_CRATE_SWALLOWED).size(), 0)
