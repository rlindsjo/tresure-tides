extends GutTest
## Sea serpent (spec M4 T5): swallowing, cooldown, staying on water and away from docks.

const SLOOP: int = ShipClass.Kind.SLOOP
const START: Vector2i = Vector2i(30, 5)


## 60x21 sea with a sand block at x 40 to 44, rows 0 to 14.
func _rows() -> Array[String]:
	var rows: Array[String] = SimHelpers.empty_sea(60, 21)
	for y: int in range(0, 15):
		rows[y] = rows[y].substr(0, 40) + "#####" + rows[y].substr(45)
	return rows


func _docks() -> Array[Vector2i]:
	return [Vector2i(0, 20), Vector2i(59, 20)] as Array[Vector2i]


func _voyage(crates: Array[Vector2i] = [] as Array[Vector2i], event: VoyageEvent = null,
		rows: Array[String] = _rows()) -> Voyage:
	var m: SeaMap = SimHelpers.map(rows, _docks())
	m.crate_points = crates
	var e: VoyageEvent = event if event != null else SimHelpers.serpent_event(START, 0)
	return SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int], e))


func _event(v: Voyage) -> VoyageEvent:
	return v.get_state().event


func _swallowed(events: Array[GameEvent]) -> Array[GameEvent]:
	return SimHelpers.of_type(events, SerpentEvent.EVENT_CRATE_SWALLOWED)


func _hash(v: Voyage) -> String:
	return StateHash.of(v.get_state().to_dict())


# --- swallowing ---

func test_nearest_fish_crate_is_swallowed_and_respawns_later() -> void:
	var v: Voyage = _voyage([Vector2i(30, 6), Vector2i(30, 5)] as Array[Vector2i])
	_event(v).end_tick = 20
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var got: Array[GameEvent] = _swallowed(events)
	assert_eq(got.size(), 1)
	assert_eq(got[0].data["kind"], SerpentEvent.KIND_FISH)
	assert_eq(got[0].data["crate_id"], 1, "the nearer crate")
	var s: VoyageState = v.get_state()
	assert_true(s.crates[0].is_present())
	assert_false(s.crates[1].is_present())
	assert_eq(s.crates[1].respawn_at, CrateSystem.RESPAWN_TICKS)
	SimHelpers.step_n(v, CrateSystem.RESPAWN_TICKS - 1)  # ticks 1 to 299 have run
	assert_false(s.crates[1].is_present())
	SimHelpers.step_n(v, 1)  # tick 300
	assert_true(s.crates[1].is_present(), "back after RESPAWN_TICKS")


func test_equally_near_crates_swallow_the_lowest_id() -> void:
	var v: Voyage = _voyage([START, START] as Array[Vector2i])
	_event(v).end_tick = 5
	SimHelpers.step_n(v, 1)
	var s: VoyageState = v.get_state()
	assert_false(s.crates[0].is_present())
	assert_true(s.crates[1].is_present())


func test_crate_outside_the_swallow_radius_is_left_alone() -> void:
	var v: Voyage = _voyage([Vector2i(30, 8)] as Array[Vector2i])
	_event(v).end_tick = 5
	var events: Array[GameEvent] = SimHelpers.run_events(v, 3)
	assert_eq(_swallowed(events).size(), 0)
	assert_true(v.get_state().crates[0].is_present())


func test_dropped_crate_is_removed_when_no_fish_crate_is_near() -> void:
	var v: Voyage = _voyage()
	_event(v).end_tick = 20
	var drop: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), Vector2(30.5, 5.5), "wood",
		DroppedCrate.SOURCE_SHIP, 2)
	drop.position = Vector2(30.5, 5.5)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_true(v.get_state().dropped.is_empty())
	var got: Array[GameEvent] = _swallowed(events)
	assert_eq(got.size(), 1)
	assert_eq(got[0].data["kind"], SerpentEvent.KIND_DROPPED)
	assert_eq(got[0].data["crate_id"], drop.id)


func test_fish_crate_is_preferred_over_a_dropped_crate() -> void:
	var v: Voyage = _voyage([Vector2i(30, 5)] as Array[Vector2i])
	_event(v).end_tick = 20
	var drop: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), Vector2(30.5, 5.5), "wood",
		DroppedCrate.SOURCE_SHIP, 2)
	drop.position = Vector2(30.5, 5.5)
	SimHelpers.step_n(v, 1)
	assert_false(v.get_state().crates[0].is_present())
	assert_eq(v.get_state().dropped.size(), 1)


func test_cooldown_blocks_a_second_swallow_for_serpent_cooldown_ticks() -> void:
	var v: Voyage = _voyage([START, START] as Array[Vector2i])
	_event(v).end_tick = 100
	assert_eq(_event(v).params["cooldown_until"], 0)
	SimHelpers.step_n(v, 1)
	assert_eq(_event(v).params["cooldown_until"], SimConstants.SERPENT_COOLDOWN_TICKS)
	SimHelpers.step_n(v, 8)
	var pos: Vector2 = _event(v).params["pos"]
	assert_lt(pos.distance_to(Vector2(START) + Vector2(0.5, 0.5)), SimConstants.SERPENT_SWALLOW_RADIUS_TILES)
	assert_true(v.get_state().crates[1].is_present(), "still in range but cooling down")


func test_beach_crate_and_cargo_are_untouched() -> void:
	var v: Voyage = _voyage()
	var beach := Crate.new()
	beach.id = 50
	beach.tile = START
	beach.landing = START + Vector2i(1, 0)
	beach.kind = "wood"
	assert_true(beach.is_beach())
	v.get_state().crates.append(beach)
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(34, 5))
	ship.cargo = ["wood"] as Array[String]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(_swallowed(events).size(), 0)
	assert_true(beach.is_present())
	assert_eq(ship.cargo, ["wood"] as Array[String])


func test_ship_on_the_crate_takes_it_before_the_serpent() -> void:
	var v: Voyage = _voyage([START] as Array[Vector2i])
	var ship: Ship = SimHelpers.put(v, 1, START)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(ship.cargo, ["fish"] as Array[String])
	assert_eq(_swallowed(events).size(), 0)
	assert_eq(SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED).size(), 1)


func test_serpent_does_nothing_before_its_start_tick() -> void:
	var v: Voyage = _voyage([START] as Array[Vector2i], SimHelpers.serpent_event(START, 30))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 30)
	assert_eq(_swallowed(events).size(), 0)
	assert_true(v.get_state().crates[0].is_present())


# --- movement ---

func test_serpent_moves_at_most_step_tiles_per_tick_and_stays_on_water() -> void:
	var v: Voyage = _voyage()
	var m: SeaMap = v.get_state().map
	var last: Vector2 = Vector2(START) + Vector2(0.5, 0.5)
	for i: int in SimConstants.SERPENT_TICKS:
		v.step()
		var e: VoyageEvent = _event(v)
		var pos: Vector2 = e.params["pos"]
		assert_lte(pos.distance_to(last), SerpentEvent.STEP_TILES + 0.0001)
		last = pos
		if not Passability.is_open(m, Vector2i(pos.floor())) \
				or not Passability.is_open(m, e.params["waypoint"]):
			fail_test("serpent or waypoint on land at tick %d" % i)
			return
	assert_gt(last.distance_to(Vector2(START) + Vector2(0.5, 0.5)), 0.5, "it did move")


func test_serpent_in_a_narrow_strip_never_enters_land() -> void:
	var rows: Array[String] = []
	for y: int in 21:
		rows.append("#########....#########" + ".".repeat(38))
	var v: Voyage = _voyage([] as Array[Vector2i], SimHelpers.serpent_event(Vector2i(11, 3), 0), rows)
	var m: SeaMap = v.get_state().map
	for i: int in SimConstants.SERPENT_TICKS:
		v.step()
		var pos: Vector2 = _event(v).params["pos"]
		assert_true(Passability.is_open(m, Vector2i(pos.floor())), "tick %d pos %s" % [i, pos])


func test_serpent_never_comes_within_dock_clear_tiles_of_a_dock_over_a_whole_event() -> void:
	var docks: Array[Vector2i] = [Vector2i(20, 14), Vector2i(0, 0)] as Array[Vector2i]
	for seed_value: int in 4:
		var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 21), docks)
		var e: VoyageEvent = SimHelpers.serpent_event(Vector2i(20, 5), 0)
		e.seed = seed_value * 977 + 3
		var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int], e))
		var closest: float = 1000.0
		for i: int in SimConstants.SERPENT_TICKS:
			v.step()
			var pos: Vector2 = _event(v).params["pos"]
			for dock: Vector2i in docks:
				closest = minf(closest, pos.distance_to(Vector2(dock) + Vector2(0.5, 0.5)))
		assert_gte(closest, SimConstants.EVENT_DOCK_CLEAR_TILES, "seed %d" % seed_value)


# --- determinism and serialisation ---

func test_same_setup_gives_the_same_hash() -> void:
	var a: Voyage = _voyage([Vector2i(31, 6), Vector2i(33, 4)] as Array[Vector2i])
	var b: Voyage = _voyage([Vector2i(31, 6), Vector2i(33, 4)] as Array[Vector2i])
	SimHelpers.step_n(a, 500)
	SimHelpers.step_n(b, 500)
	assert_eq(_hash(a), _hash(b))


func test_json_round_trip_keeps_the_state_hash_and_resumes_identically() -> void:
	var crates: Array[Vector2i] = [Vector2i(31, 6), Vector2i(33, 4)] as Array[Vector2i]
	var v: Voyage = _voyage(crates, SimHelpers.serpent_event(START, 100))
	var resumed: Voyage = null
	for at: int in [50, 100, 101, 350, 1000]:
		SimHelpers.step_n(v, at - v.get_state().tick)
		var parsed: Variant = JSON.parse_string(JSON.stringify(v.get_state().to_dict(), "", true, true))
		var back: VoyageState = VoyageState.from_dict(parsed)
		assert_not_null(back, "tick %d" % at)
		assert_eq(StateHash.of(back.to_dict()), _hash(v), "tick %d" % at)
		if at == 350:
			resumed = Voyage.from_state(back)
	var reference: Voyage = _voyage(crates, SimHelpers.serpent_event(START, 100))
	reference.run_until_end()
	resumed.run_until_end()
	assert_eq(_hash(resumed), _hash(reference))


func _good_dict() -> Dictionary:
	return _voyage([] as Array[Vector2i], SimHelpers.serpent_event(START, 100)).get_state().to_dict()


func test_from_dict_rejects_bad_serpent_params() -> void:
	var mutations: Array[Callable] = [
		func(e: Dictionary) -> void: e["params"]["pos"] = [41.5, 3.5],  # sand
		func(e: Dictionary) -> void: e["params"]["pos"] = [-1.5, 3.5],
		func(e: Dictionary) -> void: e["params"]["pos"] = "here",
		func(e: Dictionary) -> void: e["params"]["waypoint"] = [41, 3],
		func(e: Dictionary) -> void: e["params"]["start"] = [41, 3],
		func(e: Dictionary) -> void: e["params"]["cooldown_until"] = -1,
		func(e: Dictionary) -> void: e["params"].erase("pos"),
		func(e: Dictionary) -> void: e["end_tick"] = e["start_tick"] + 5,
	]
	for i: int in mutations.size():
		var d: Dictionary = _good_dict()
		mutations[i].call(d["event"])
		assert_null(VoyageState.from_dict(d), "mutation %d" % i)
	assert_not_null(VoyageState.from_dict(_good_dict()))


func test_event_from_dict_rejects_non_finite_pos() -> void:
	var d: Dictionary = SimHelpers.serpent_event(START, 100).to_dict()
	assert_not_null(VoyageEvent.from_dict(d))
	d["params"]["pos"] = [NAN, 5.5]
	assert_null(VoyageEvent.from_dict(d))
	d["params"]["pos"] = [INF, 5.5]
	assert_null(VoyageEvent.from_dict(d))


# --- planning ---

func test_planning_serpent_starts_are_deterministic_and_clear_of_docks() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(50, 24),
		[Vector2i(0, 0), Vector2i(49, 23)] as Array[Vector2i])
	var found: int = 0
	for seed_value: int in 600:
		var a: VoyageEvent = EventPlanner.plan(m, seed_value, 1200)
		var b: VoyageEvent = EventPlanner.plan(m, seed_value, 1200)
		if a == null or a.kind != VoyageEvent.KIND_SERPENT:
			continue
		found += 1
		assert_eq(a.to_dict(), b.to_dict())
		var start: Vector2i = a.params["start"]
		assert_eq(a.params["pos"], Vector2(start) + Vector2(0.5, 0.5))
		assert_eq(a.params["waypoint"], start)
		assert_eq(a.params["cooldown_until"], 0)
		assert_eq(a.end_tick, a.start_tick + SimConstants.SERPENT_TICKS)
		assert_true(EventPlanner.is_clear_of_docks(m, Vector2(start) + Vector2(0.5, 0.5)))
	assert_gt(found, 50)


# --- blocked steps, RNG isolation, grab order (review M4-T5) ---

func test_a_step_onto_land_is_not_taken_and_the_waypoint_is_dropped() -> void:
	var v: Voyage = _voyage()
	v.step()  # tick 0 picks a waypoint; later ticks keep it
	var e: VoyageEvent = _event(v)
	e.params["pos"] = Vector2(39.95, 5.5)
	e.params["waypoint"] = Vector2i(41, 5)
	v.step()
	assert_eq(e.params["pos"], Vector2(39.95, 5.5), "the step onto sand is refused")
	assert_eq(e.params["waypoint"], Vector2i(39, 5), "waypoint dropped to its own cell")


func test_a_step_into_the_dock_circle_is_not_taken() -> void:
	var docks: Array[Vector2i] = [Vector2i(20, 14), Vector2i(0, 0)] as Array[Vector2i]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 21), docks)
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int],
		SimHelpers.serpent_event(Vector2i(20, 3), 0)))
	v.step()
	var e: VoyageEvent = _event(v)
	var edge := Vector2(20.5, 14.5 - SimConstants.EVENT_DOCK_CLEAR_TILES - 0.02)
	e.params["pos"] = edge
	e.params["waypoint"] = Vector2i(20, 12)
	v.step()
	assert_eq(e.params["pos"], edge, "the step inside the dock circle is refused")
	assert_eq(e.params["waypoint"], Vector2i(edge.floor()))


func test_serpent_never_draws_from_the_voyage_generators() -> void:
	var with_event: Voyage = _voyage()
	var without: Voyage = _voyage()
	without.get_state().event = null
	SimHelpers.step_n(with_event, 400)  # several waypoint picks
	SimHelpers.step_n(without, 400)
	assert_eq(with_event.get_state().rng.to_dict(), without.get_state().rng.to_dict())
	assert_eq(with_event.get_state().bottle_rng.to_dict(), without.get_state().bottle_rng.to_dict())


func test_a_ship_grabbing_a_dropped_crate_wins_the_same_tick_race() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, START)
	var drop: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), ship.position, "wood",
		DroppedCrate.SOURCE_SHIP, 2)
	drop.position = ship.position
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_swallowed(events).size(), 0, "grab runs before the serpent")
	assert_eq(ship.cargo, ["wood"] as Array[String])
