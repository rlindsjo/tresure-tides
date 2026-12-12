extends GutTest
## AiVoyage (spec M3 T11): AI captains wired into a Voyage through the normal
## command path, plus VoyageSetup validation.

const SLOOP: int = ShipClass.Kind.SLOOP
const MAP_SEED: int = 85
const TICKS: int = 3000


func _classes(n: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in n:
		out.append(SLOOP)
	return out


func _run(captains: int, sim_seed: int, setup: Array[Dictionary]) -> AiVoyage:
	var av: AiVoyage = AiVoyage.create_from_seed(MAP_SEED, sim_seed, captains, 600.0,
			_classes(captains), setup)
	for i: int in TICKS:
		av.step()
	return av


func _hash(av: AiVoyage) -> String:
	return StateHash.of(av.voyage.get_state().to_dict())


func test_two_ai_captains_run_without_refused_commands() -> void:
	var av: AiVoyage = _run(3, 5, VoyageSetup.default_setup(3))
	assert_not_null(av)
	assert_eq(av.ai_captain_ids().size(), 2)
	assert_eq(av.voyage.get_state().tick, TICKS)
	assert_eq(av.refused_ai_commands, 0)
	assert_gt(av.commands.size(), 0, "the AI issued orders")


func test_three_ai_captains_run_without_refused_commands() -> void:
	var av: AiVoyage = _run(4, 5, VoyageSetup.default_setup(4))
	assert_eq(av.ai_captain_ids().size(), 3)
	assert_eq(av.refused_ai_commands, 0)


func test_same_seed_same_hash_other_sim_seed_differs() -> void:
	var setup: Array[Dictionary] = VoyageSetup.default_setup(3)
	var a: AiVoyage = _run(3, 5, setup)
	var b: AiVoyage = _run(3, 5, setup)
	var c: AiVoyage = _run(3, 6, setup)
	assert_eq(_hash(a), _hash(b))
	assert_ne(_hash(a), _hash(c))


func test_ai_commands_belong_to_the_issuing_captains_ships() -> void:
	var av: AiVoyage = _run(4, 5, VoyageSetup.default_setup(4))
	var state: VoyageState = av.voyage.get_state()
	var human_id: int = state.captain_for_slot(0).id
	for cmd: Command in av.commands:
		assert_ne(cmd.captain_id, human_id, "the human slot gets no AI orders")
		var ship: Ship = state.get_ship((cmd as ShipCommand).ship_id)
		assert_not_null(ship)
		if ship != null:
			assert_eq(ship.captain_id, cmd.captain_id)
		assert_lt(cmd.tick, TICKS)


func test_every_ai_captain_issues_commands_tagged_with_the_tick_they_were_made() -> void:
	var av: AiVoyage = AiVoyage.create_from_seed(MAP_SEED, 5, 4, 600.0, _classes(4),
			VoyageSetup.default_setup(4))
	var seen: Dictionary = {}
	for i: int in 600:
		var tick: int = av.voyage.get_state().tick
		var before: int = av.commands.size()
		av.step()
		for j: int in range(before, av.commands.size()):
			assert_eq(av.commands[j].tick, tick)
			seen[av.commands[j].captain_id] = true
	assert_eq(seen.size(), 3, "each of the three AI captains gave orders")


func test_rivals_leave_home() -> void:
	var av: AiVoyage = _run(3, 5, VoyageSetup.default_setup(3))
	var state: VoyageState = av.voyage.get_state()
	var human: Captain = state.captain_for_slot(0)
	# Counted per captain: an AI may have bought a second ship by now (M3-T19).
	var moved: Dictionary = {}
	for ship: Ship in state.ships:
		var start: Vector2 = Vector2(state.get_captain(ship.captain_id).home_dock) \
				+ Vector2(0.5, 0.5)
		if ship.captain_id != human.id and ship.position.distance_to(start) > 1.0:
			moved[ship.captain_id] = true
	assert_eq(moved.size(), 2, "both AI captains sailed away")


func test_all_human_setup_equals_a_plain_voyage() -> void:
	var av: AiVoyage = _run(3, 5, VoyageSetup.all_human(3))
	var plain: Voyage = Voyage.create_from_seed(MAP_SEED, 5, 3, 600.0, _classes(3))
	for i: int in TICKS:
		plain.step()
	assert_eq(av.ai_captain_ids().size(), 0)
	assert_eq(av.commands.size(), 0)
	assert_eq(_hash(av), StateHash.of(plain.get_state().to_dict()))


func test_recorded_ai_commands_replay_without_the_ai() -> void:
	var av: AiVoyage = AiVoyage.create_from_seed(MAP_SEED, 5, 3, 120.0, _classes(3),
			VoyageSetup.default_setup(3))
	av.run_until_end()
	var plain: Voyage = Voyage.create_from_seed(MAP_SEED, 5, 3, 120.0, _classes(3))
	for cmd: Command in av.commands:
		assert_true(plain.submit(cmd))
	plain.run_until_end()
	assert_eq(StateHash.of(plain.get_state().to_dict()), _hash(av))


func test_the_recorded_replay_file_matches_the_script_and_has_ai_commands_only() -> void:
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://tests/replays/m3_ai_voyage.json"))
	var replay: Replay = Replay.from_dict(parsed)
	assert_not_null(replay)
	assert_eq(replay.map_source, AiVoyageScript.map_source())
	assert_eq(replay.sim_seed, AiVoyageScript.SIM_SEED)
	assert_eq(replay.duration_seconds, AiVoyageScript.DURATION_SECONDS)
	assert_eq(replay.ship_classes, AiVoyageScript.SHIP_CLASSES)
	var map: SeaMap = Replay.build_map_from(replay.map_source)
	var human: Captain = Voyage.create(map, 1, 60.0, AiVoyageScript.SHIP_CLASSES) \
			.get_state().captain_for_slot(0)
	var by_captain: Dictionary = {}
	for cmd: Command in replay.commands:
		by_captain[cmd.captain_id] = true
	assert_false(by_captain.has(human.id), "the human gives no orders")
	assert_eq(by_captain.size(), 3)


func test_human_commands_are_logged_and_reach_the_voyage() -> void:
	var av: AiVoyage = AiVoyage.create_from_seed(MAP_SEED, 5, 3, 120.0, _classes(3),
			VoyageSetup.default_setup(3))
	var state: VoyageState = av.voyage.get_state()
	var cmd := CancelCommand.new()
	cmd.captain_id = state.captain_for_slot(0).id
	cmd.ship_id = state.ships[0].id
	cmd.tick = 0
	assert_true(av.submit_human(cmd))
	assert_eq(av.commands.size(), 1)
	cmd.tick = -1
	assert_false(av.submit_human(cmd), "past ticks are refused and not logged")
	assert_eq(av.commands.size(), 1)


func test_setup_errors() -> void:
	var good: Array[Dictionary] = VoyageSetup.default_setup(3)
	assert_eq(VoyageSetup.error(good, 3), "")
	assert_ne(VoyageSetup.error(good, 4), "", "wrong slot count")
	var bad: Array[Dictionary] = VoyageSetup.default_setup(3)
	bad[1]["personality"] = "pirate_king"
	assert_ne(VoyageSetup.error(bad, 3), "")
	bad = VoyageSetup.default_setup(3)
	bad[2]["difficulty"] = "impossible"
	assert_ne(VoyageSetup.error(bad, 3), "")
	bad = VoyageSetup.default_setup(3)
	bad[1]["controller"] = "robot"
	assert_ne(VoyageSetup.error(bad, 3), "")
	bad = VoyageSetup.default_setup(3)
	bad[1].erase("name")
	assert_ne(VoyageSetup.error(bad, 3), "")


func test_wrap_rejects_a_bad_setup() -> void:
	var bad: Array[Dictionary] = VoyageSetup.default_setup(3)
	bad[1]["personality"] = "nope"
	assert_null(AiVoyage.create_from_seed(MAP_SEED, 5, 3, 120.0, _classes(3), bad))
	assert_null(AiVoyage.create_from_seed(MAP_SEED, 5, 3, 120.0, _classes(3),
			VoyageSetup.default_setup(4)))


func test_default_setup_shape() -> void:
	var s: Array[Dictionary] = VoyageSetup.default_setup(4)
	assert_eq(s[0]["controller"], "human")
	assert_eq([s[1]["personality"], s[2]["personality"], s[3]["personality"]],
			["trader", "bully", "turtle"])
	assert_eq(s[1]["difficulty"], "normal")


func test_harbour_bonuses_reach_the_player_and_not_the_ai_captains() -> void:
	var full: Dictionary = {
		"vision_bonus": 2, "trade_fee_percent": 150, "clean_ticks": 20,
		"buyable_classes": ["sloop", "brigantine", "galleon"], "start_map_pieces": 1,
		"reload_percent": 70, "salvage_percent": 55, "claim_percent": 55,
	}
	var av: AiVoyage = AiVoyage.create_from_seed(MAP_SEED, 5, 3, 600.0, _classes(3),
			VoyageSetup.default_setup(3), full)
	assert_not_null(av)
	var state: VoyageState = av.voyage.get_state()
	assert_eq(state.bonuses, full)
	var player: Captain = state.captain_for_slot(0)
	assert_eq(VoyageBonuses.value(state, player.id, VoyageBonuses.RELOAD_PERCENT), 70)
	assert_eq(VoyageBonuses.dock_level(state, player.id), 3)
	assert_eq(av.ai_captain_ids().size(), 2)
	for id: int in av.ai_captain_ids():
		assert_ne(state.get_captain(id).slot, 0)
		for key: String in VoyageBonuses.RANGES:
			assert_eq(VoyageBonuses.value(state, id, key), VoyageBonuses.DEFAULTS[key], key)
		assert_eq(VoyageBonuses.buyable_kinds(state, id), [ShipClass.Kind.SLOOP] as Array[int])
		assert_eq(VoyageBonuses.vision_radius(state, id), FogSystem.VISION_RADIUS)
		assert_eq(VoyageBonuses.dock_level(state, id), 1)
		assert_true(state.get_captain(id).known_treasure.is_empty(), "no start map piece")
	assert_null(AiVoyage.create_from_seed(MAP_SEED, 5, 3, 600.0, _classes(3),
			VoyageSetup.default_setup(3), {"vision_bonus": 9}), "malformed bonuses refused")
