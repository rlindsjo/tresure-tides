extends GutTest
## Tailwind lanes (spec M4 T5): the speed factor, its window, paint, drench and serialisation.

const SLOOP: int = ShipClass.Kind.SLOOP
const W: int = 60
const H: int = 21
## One horizontal lane along row 10 (centre line y = 10.5) from x = 10.5 to x = 30.5.
const LANE_FROM: Vector2i = Vector2i(10, 10)
const LANE_TO: Vector2i = Vector2i(30, 10)


func _lane(from: Vector2i = LANE_FROM, to: Vector2i = LANE_TO) -> Dictionary:
	return {"from": from, "to": to}


func _map() -> SeaMap:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(W - 1, H - 1)]
	return SimHelpers.map(SimHelpers.empty_sea(W, H), docks)


func _voyage(event: VoyageEvent) -> Voyage:
	var v: Voyage = Voyage.create(_map(), 1, 60.0, [SLOOP, SLOOP] as Array[int], event)
	return SimHelpers.quiet(v)


## A voyage whose tailwind (lanes given) is already active.
func _active(lanes: Array, start: int = 0) -> Voyage:
	var v: Voyage = _voyage(SimHelpers.tailwind_event(lanes, start))
	v.get_state().event.phase = VoyageEvent.PHASE_ACTIVE
	return v


func _factor(v: Voyage, at: Vector2, heading: float = 0.0) -> float:
	return Tailwind.factor(v.get_state(), at, heading)


func _hash(v: Voyage) -> String:
	return StateHash.of(v.get_state().to_dict())


# --- the factor ---

func test_factor_is_one_without_an_event() -> void:
	var v: Voyage = _voyage(null)
	v.get_state().event = null
	assert_eq(_factor(v, Vector2(15.5, 10.5)), 1.0)


func test_factor_is_one_for_other_event_kinds() -> void:
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(15, 10), 0))
	v.get_state().event.phase = VoyageEvent.PHASE_ACTIVE
	assert_eq(_factor(v, Vector2(15.5, 10.5)), 1.0)


func test_factor_in_lane_with_aligned_heading_is_the_lane_speed_factor() -> void:
	var v: Voyage = _active([_lane()])
	assert_eq(_factor(v, Vector2(15.5, 10.5)), SimConstants.LANE_SPEED_FACTOR)
	assert_eq(_factor(v, Vector2(15.5, 10.5), 0.3), SimConstants.LANE_SPEED_FACTOR)


func test_factor_is_one_before_start_and_after_end() -> void:
	var v: Voyage = _active([_lane()])
	v.get_state().event.phase = VoyageEvent.PHASE_PLANNED
	assert_eq(_factor(v, Vector2(15.5, 10.5)), 1.0)
	v.get_state().event.phase = VoyageEvent.PHASE_DONE
	assert_eq(_factor(v, Vector2(15.5, 10.5)), 1.0)


func test_factor_is_one_outside_the_band_and_in_it_exactly_at_the_edge() -> void:
	var v: Voyage = _active([_lane()])
	var edge: float = 10.5 + SimConstants.LANE_HALF_WIDTH_TILES
	assert_eq(_factor(v, Vector2(15.5, edge)), SimConstants.LANE_SPEED_FACTOR, "edge is inside")
	assert_eq(_factor(v, Vector2(15.5, 10.5 - SimConstants.LANE_HALF_WIDTH_TILES)),
		SimConstants.LANE_SPEED_FACTOR, "other edge is inside")
	assert_eq(_factor(v, Vector2(15.5, edge + 0.001)), 1.0, "just outside")
	assert_eq(_factor(v, Vector2(15.5, 3.5)), 1.0, "far outside")


func test_band_ends_at_the_lane_end_caps() -> void:
	var v: Voyage = _active([_lane()])
	assert_eq(_factor(v, Vector2(30.5 + SimConstants.LANE_HALF_WIDTH_TILES, 10.5)),
		SimConstants.LANE_SPEED_FACTOR)
	assert_eq(_factor(v, Vector2(30.5 + SimConstants.LANE_HALF_WIDTH_TILES + 0.01, 10.5)), 1.0)
	assert_eq(_factor(v, Vector2(10.5 - SimConstants.LANE_HALF_WIDTH_TILES - 0.01, 10.5)), 1.0)


func test_heading_exactly_sixty_degrees_off_qualifies_and_more_does_not() -> void:
	var v: Voyage = _active([_lane()])
	var at := Vector2(15.5, 10.5)
	var sixty: float = acos(SimConstants.LANE_ALIGN_COS)
	assert_eq(_factor(v, at, sixty), SimConstants.LANE_SPEED_FACTOR, "cos 0.5 qualifies")
	assert_eq(_factor(v, at, -sixty), SimConstants.LANE_SPEED_FACTOR)
	assert_eq(_factor(v, at, sixty + 0.01), 1.0, "more than 60 degrees off")
	assert_eq(_factor(v, at, PI), 1.0, "against the lane")
	assert_eq(_factor(v, at, PI / 2.0), 1.0, "across the lane")


func test_diagonal_lane_direction_is_respected() -> void:
	var v: Voyage = _active([_lane(Vector2i(10, 5), Vector2i(20, 15))])
	var at := Vector2(15.5, 10.5)
	assert_eq(_factor(v, at, PI / 4.0), SimConstants.LANE_SPEED_FACTOR)
	assert_eq(_factor(v, at, 0.0), SimConstants.LANE_SPEED_FACTOR, "45 degrees off still qualifies")
	assert_eq(_factor(v, at, -PI / 4.0), 1.0, "90 degrees off")


func test_two_overlapping_lanes_do_not_stack() -> void:
	var v: Voyage = _active([_lane(), _lane(Vector2i(12, 10), Vector2i(28, 10))])
	assert_eq(_factor(v, Vector2(15.5, 10.5)), SimConstants.LANE_SPEED_FACTOR)


func test_second_lane_applies_when_only_it_qualifies() -> void:
	var v: Voyage = _active([_lane(), _lane(Vector2i(40, 3), Vector2i(40, 15))])
	assert_eq(_factor(v, Vector2(40.5, 8.5), PI / 2.0), SimConstants.LANE_SPEED_FACTOR)
	assert_eq(_factor(v, Vector2(40.5, 8.5), 0.0), 1.0)


# --- movement ---

func _ship_with_path(at: Vector2, target: Vector2i, coverage: int = 0) -> Ship:
	var ship := Ship.new()
	ship.ship_class = SLOOP
	ship.position = at
	ship.heading = 0.0
	ship.paint_coverage = coverage
	ship.path = [target] as Array[Vector2i]
	return ship


func test_move_with_lane_factor_is_that_much_faster_per_tick() -> void:
	var plain: Ship = _ship_with_path(Vector2(15.5, 10.5), Vector2i(50, 10))
	var boosted: Ship = _ship_with_path(Vector2(15.5, 10.5), Vector2i(50, 10))
	MovementSystem._move(plain)
	MovementSystem._move(boosted, SimConstants.LANE_SPEED_FACTOR)
	var step: float = ShipClass.speed(SLOOP) * MovementSystem.TICK_SECONDS
	assert_almost_eq(plain.position.x - 15.5, step, 0.0001)
	assert_almost_eq(boosted.position.x - 15.5, step * 1.3, 0.0001)


func test_paint_coverage_fifty_and_lane_give_one_point_zero_four_of_class_speed() -> void:
	var ship: Ship = _ship_with_path(Vector2(15.5, 10.5), Vector2i(50, 10), 50)
	assert_almost_eq(PaintRules.speed_factor(50), 0.8, 0.0001)
	MovementSystem._move(ship, SimConstants.LANE_SPEED_FACTOR)
	var step: float = ShipClass.speed(SLOOP) * MovementSystem.TICK_SECONDS
	assert_almost_eq(ship.position.x - 15.5, step * 1.04, 0.0001)


func test_lane_factor_multiplies_after_the_turn_floor() -> void:
	# Heading away from the target: the turn factor is floored at MIN_SPEED_FACTOR,
	# then the lane factor multiplies.
	var ship: Ship = _ship_with_path(Vector2(15.5, 10.5), Vector2i(15, 20))
	ship.heading = -PI / 2.0
	var before: Vector2 = ship.position
	MovementSystem._move(ship, SimConstants.LANE_SPEED_FACTOR)
	var moved: float = ship.position.distance_to(before)
	var cap: float = ShipClass.speed(SLOOP) * MovementSystem.TICK_SECONDS * SimConstants.LANE_SPEED_FACTOR
	var floor_move: float = ShipClass.speed(SLOOP) * MovementSystem.MIN_SPEED_FACTOR \
		* MovementSystem.TICK_SECONDS * SimConstants.LANE_SPEED_FACTOR
	assert_lte(moved, cap + 0.0001)
	assert_gte(moved, floor_move - 0.0001)


func test_drenched_ship_in_a_lane_does_not_move() -> void:
	var v: Voyage = _active([_lane()])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 10))
	ship.path = [Vector2i(40, 10)] as Array[Vector2i]
	ship.drenched_ticks = 100
	var before: Vector2 = ship.position
	SimHelpers.step_n(v, 5)
	assert_eq(ship.position, before)
	assert_eq(_factor(v, ship.position, ship.heading), SimConstants.LANE_SPEED_FACTOR)


func _sail_distance(lane: Dictionary, ticks: int) -> float:
	var v: Voyage = _voyage(SimHelpers.tailwind_event([lane], 0))
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(10, 10))
	assert_true(v.submit(SimHelpers.sail(v, 1, 0, Vector2i(55, 10))))
	SimHelpers.step_n(v, ticks)
	return ship.position.x - 10.5


func test_ship_covers_more_distance_in_a_lane_than_outside_over_100_ticks() -> void:
	var inside: float = _sail_distance(_lane(Vector2i(10, 10), Vector2i(50, 10)), 100)
	var outside: float = _sail_distance(_lane(Vector2i(10, 2), Vector2i(50, 2)), 100)
	assert_gt(inside, outside * 1.2)
	assert_lt(inside, outside * 1.4)


func test_boost_applies_on_ticks_start_plus_one_to_end_minus_one_only() -> void:
	var e: VoyageEvent = SimHelpers.tailwind_event([_lane(Vector2i(5, 10), Vector2i(55, 10))], 10)
	e.end_tick = 14
	var v: Voyage = _voyage(e)
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(6, 10))
	assert_true(v.submit(SimHelpers.sail(v, 1, 0, Vector2i(55, 10))))
	var steps: Array[float] = []
	for i: int in 20:
		var before: float = ship.position.x
		v.step()
		steps.append(ship.position.x - before)
	var base: float = steps[5]
	for i: int in range(3, 20):
		var boosted: bool = i >= 11 and i <= 13
		assert_almost_eq(steps[i] / base, 1.3 if boosted else 1.0, 0.001, "tick %d" % i)


# --- observation ---

func test_observation_speed_includes_the_lane_factor() -> void:
	var v: Voyage = _active([_lane()])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 10))
	ship.paint_coverage = 50
	var obs: Observation = Observation.build(v.get_state(), 1)
	assert_almost_eq(float(obs.own_ship(ship.id)["speed"]),
		ShipClass.speed(SLOOP) * 0.8 * 1.3, 0.0001)
	ship.position = Vector2(15.5, 3.5)
	obs = Observation.build(v.get_state(), 1)
	assert_almost_eq(float(obs.own_ship(ship.id)["speed"]), ShipClass.speed(SLOOP) * 0.8, 0.0001)


# --- planning and serialisation ---

func _seeds_with_tailwind(count: int) -> Array[int]:
	var out: Array[int] = []
	var seed_value: int = 0
	while out.size() < count and seed_value < 2000:
		var e: VoyageEvent = EventPlanner.plan(_map(), seed_value, 1200)
		if e != null and e.kind == VoyageEvent.KIND_TAILWIND:
			out.append(seed_value)
		seed_value += 1
	return out


func test_planning_draws_are_deterministic_and_lanes_are_valid() -> void:
	var seeds: Array[int] = _seeds_with_tailwind(20)
	assert_eq(seeds.size(), 20)
	var m: SeaMap = _map()
	for seed_value: int in seeds:
		var a: VoyageEvent = EventPlanner.plan(m, seed_value, 1200)
		var b: VoyageEvent = EventPlanner.plan(m, seed_value, 1200)
		assert_eq(a.to_dict(), b.to_dict())
		assert_eq(a.end_tick, a.start_tick + SimConstants.LANE_TICKS)
		var lanes: Array = a.params["lanes"]
		assert_between(lanes.size(), 1, SimConstants.LANE_COUNT)
		for lane: Dictionary in lanes:
			assert_true(m.in_bounds(lane["from"]))
			assert_true(m.in_bounds(lane["to"]))
			assert_ne(lane["from"], lane["to"])
			assert_true(Passability.is_open(m, lane["from"]))


func test_json_round_trip_keeps_the_state_hash_in_every_phase() -> void:
	var v: Voyage = _voyage(SimHelpers.tailwind_event(
		[_lane(), _lane(Vector2i(40, 3), Vector2i(40, 15))], 100))
	for at: int in [50, 100, 300, 1000]:
		SimHelpers.step_n(v, at - v.get_state().tick)
		var parsed: Variant = JSON.parse_string(JSON.stringify(v.get_state().to_dict(), "", true, true))
		var back: VoyageState = VoyageState.from_dict(parsed)
		assert_not_null(back, "tick %d" % at)
		assert_eq(StateHash.of(back.to_dict()), _hash(v), "tick %d" % at)


func test_from_dict_rejects_bad_lanes() -> void:
	var good: Dictionary = _voyage(SimHelpers.tailwind_event([_lane()], 100)).get_state().to_dict()
	var mutations: Array[Callable] = [
		func(e: Dictionary) -> void: e["params"]["lanes"] = [],
		func(e: Dictionary) -> void: e["params"]["lanes"] = [{"from": [3, 3], "to": [3, 3]}],
		func(e: Dictionary) -> void: e["params"]["lanes"] = [{"from": [3, 3], "to": [999, 3]}],
		func(e: Dictionary) -> void: e["params"]["lanes"] = [{"from": [3, 3]}],
		func(e: Dictionary) -> void:
			e["params"]["lanes"] = [{"from": [3, 3], "to": [9, 3]}, {"from": [3, 4], "to": [9, 4]},
				{"from": [3, 5], "to": [9, 5]}],
		func(e: Dictionary) -> void: e["end_tick"] = e["start_tick"] + 5,
	]
	for i: int in mutations.size():
		var d: Dictionary = good.duplicate(true)
		mutations[i].call(d["event"])
		assert_null(VoyageState.from_dict(d), "mutation %d" % i)
	assert_not_null(VoyageState.from_dict(good.duplicate(true)))
