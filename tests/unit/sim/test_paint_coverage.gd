extends GutTest
## Paint coverage, drenching, scrubbing and cleaning (spec M3 T2).

const SLOOP: int = ShipClass.Kind.SLOOP
const HOME: Vector2i = Vector2i(0, 1)
const AT_SEA: Vector2i = Vector2i(5, 1)


func _voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[HOME, Vector2i(11, 1)] as Array[Vector2i])
	return Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])


## Captain 1's ship with `coverage` points painted by captain 2, at `cell`.
func _painted(v: Voyage, coverage: int, cell: Vector2i = AT_SEA) -> Ship:
	var ship: Ship = SimHelpers.put(v, 1, cell)
	_paint(ship, coverage)
	return ship


func _paint(ship: Ship, coverage: int) -> void:
	ship.paint_coverage = coverage
	ship.paint_layers.clear()
	for i: int in coverage / 5:
		ship.paint_layers.append(2)


func _hit(ship: Ship, events: Array[GameEvent] = [] as Array[GameEvent]) -> Array[String]:
	return PaintRules.apply_hit(ship, 2, events, 0)


func _layers_in_step(ship: Ship) -> bool:
	return ship.paint_layers.size() == ship.paint_coverage / 5


# --- speed factor ---

func test_speed_factor_steps_at_25_points() -> void:
	assert_eq(PaintRules.speed_factor(0), 1.0)
	assert_eq(PaintRules.speed_factor(24), 1.0)
	assert_almost_eq(PaintRules.speed_factor(25), 0.9, 0.0001)
	assert_almost_eq(PaintRules.speed_factor(50), 0.8, 0.0001)
	assert_almost_eq(PaintRules.speed_factor(74), 0.8, 0.0001)
	assert_almost_eq(PaintRules.speed_factor(75), 0.7, 0.0001)


# --- hits and drench thresholds ---

func test_hit_adds_25_points_and_five_layers_of_the_shooter() -> void:
	var ship: Ship = _painted(_voyage(), 0)
	_hit(ship)
	assert_eq(ship.paint_coverage, 25)
	assert_eq(ship.paint_layers, [2, 2, 2, 2, 2] as Array[int])
	assert_eq(ship.drenched_ticks, 0)


func test_hit_at_0_and_25_and_50_does_not_drench_but_a_hit_at_75_does() -> void:
	for start: int in [0, 25, 50]:
		var ship: Ship = _painted(_voyage(), start)
		_hit(ship)
		assert_eq(ship.drenched_ticks, 0, "start %d" % start)
		assert_eq(ship.paint_coverage, start + 25)
	var ship75: Ship = _painted(_voyage(), 75)
	var events: Array[GameEvent] = []
	_hit(ship75, events)
	assert_eq(ship75.drenched_ticks, SimConstants.DRENCH_TICKS)
	assert_eq(ship75.paint_coverage, SimConstants.DRENCH_COVERAGE_AFTER)
	assert_eq(events.size(), 1)
	assert_eq(events[0].type, PaintRules.EVENT_SHIP_DRENCHED)
	assert_eq(events[0].data["ship_id"], ship75.id)
	assert_eq(events[0].data["captain_id"], 1)
	assert_true(_layers_in_step(ship75))


func test_drench_caps_at_100_then_trims_oldest_layers_first() -> void:
	var ship: Ship = _painted(_voyage(), 75)
	ship.paint_layers.clear()
	for i: int in 15:
		ship.paint_layers.append(1)
	_hit(ship)
	assert_eq(ship.paint_layers.size(), 15)
	var expected: Array[int] = []
	for i: int in 10:
		expected.append(1)
	for i: int in 5:
		expected.append(2)
	assert_eq(ship.paint_layers, expected)


func test_drench_stops_the_ship_and_clears_order_and_action() -> void:
	var ship: Ship = _painted(_voyage(), 75)
	ship.path = [Vector2i(6, 1)] as Array[Vector2i]
	ship.order_kind = Ship.OrderKind.SAIL
	ship.action_kind = Ship.ActionKind.SALVAGE
	ship.action_total_ticks = 10
	ship.action_landing = AT_SEA
	_hit(ship)
	assert_true(ship.is_stopped())
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_false(ship.can_fire())


func test_drench_resets_scrub_and_clean_timers() -> void:
	var ship: Ship = _painted(_voyage(), 75)
	ship.scrub_ticks = 50
	ship.clean_ticks = 2
	_hit(ship)
	assert_eq(ship.scrub_ticks, 0)
	assert_eq(ship.clean_ticks, 0)


func test_drenched_ship_ignores_hits() -> void:
	var ship: Ship = _painted(_voyage(), 75)
	_hit(ship)
	ship.cargo = ["wood", "fish"] as Array[String]
	var events: Array[GameEvent] = []
	var dropped: Array[String] = _hit(ship, events)
	assert_eq(dropped.size(), 0)
	assert_eq(ship.cargo.size(), 2)
	assert_eq(ship.paint_coverage, 75)
	assert_eq(ship.drenched_ticks, SimConstants.DRENCH_TICKS)
	assert_eq(events.size(), 0)


# --- cargo drops ---

func test_cargo_dropped_by_a_drenching_hit_for_0_1_2_3_6_items() -> void:
	var expected_dropped: Array[int] = [0, 1, 1, 2, 3]
	var expected_left: Array[int] = [0, 0, 1, 1, 3]
	var counts: Array[int] = [0, 1, 2, 3, 6]
	for i: int in counts.size():
		var ship: Ship = _painted(_voyage(), 75)
		for n: int in counts[i]:
			ship.cargo.append("wood")
		ship.purse = 9
		var dropped: Array[String] = _hit(ship)
		assert_eq(dropped.size(), expected_dropped[i], "cargo %d" % counts[i])
		assert_eq(ship.cargo.size(), expected_left[i], "cargo %d" % counts[i])
		assert_eq(ship.purse, 9, "purse is never dropped")


func test_non_drenching_hit_drops_one_item_from_the_end() -> void:
	var ship: Ship = _painted(_voyage(), 0)
	ship.cargo = ["wood", "fish", "wood"] as Array[String]
	var dropped: Array[String] = _hit(ship)
	assert_eq(dropped, ["wood"] as Array[String])
	assert_eq(ship.cargo, ["wood", "fish"] as Array[String])


func test_drenching_hit_drops_the_last_item_then_half_of_the_rest() -> void:
	var ship: Ship = _painted(_voyage(), 75)
	ship.cargo = ["wood", "fish", "fish"] as Array[String]
	var dropped: Array[String] = _hit(ship)
	assert_eq(dropped, ["fish", "fish"] as Array[String])
	assert_eq(ship.cargo, ["wood"] as Array[String])


# --- scrubbing at sea ---

func test_scrub_removes_5_points_exactly_at_80_ticks() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 25)
	SimHelpers.step_n(v, 79)
	assert_eq(ship.paint_coverage, 25)
	v.step()
	assert_eq(ship.paint_coverage, 20)
	assert_eq(ship.scrub_ticks, 0)
	assert_true(_layers_in_step(ship))


func test_scrubbing_pops_the_oldest_layer() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 10)
	ship.paint_layers = [1, 2] as Array[int]
	SimHelpers.step_n(v, 80)
	assert_eq(ship.paint_layers, [2] as Array[int])


func test_scrub_does_not_run_at_the_home_dock() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 50, HOME)
	SimHelpers.step_n(v, 10)
	assert_eq(ship.scrub_ticks, 0)


func test_scrub_ticks_reset_when_coverage_is_zero() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 0)
	ship.scrub_ticks = 30
	v.step()
	assert_eq(ship.scrub_ticks, 0)


# --- cleaning at the home dock ---

func test_cleaning_takes_60_ticks_from_100_points() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 100, HOME)
	SimHelpers.step_n(v, 59)
	assert_eq(ship.paint_coverage, 5)
	v.step()
	assert_eq(ship.paint_coverage, 0)
	assert_true(_layers_in_step(ship))


func test_cleaning_removes_5_points_every_3_ticks_even_with_an_empty_hold() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 50, HOME)
	assert_true(ship.cargo.is_empty())
	SimHelpers.step_n(v, 2)
	assert_eq(ship.paint_coverage, 50)
	v.step()
	assert_eq(ship.paint_coverage, 45)
	SimHelpers.step_n(v, 3)
	assert_eq(ship.paint_coverage, 40)


func test_cleaning_runs_beside_banking() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 25, HOME)
	ship.cargo = ["wood"] as Array[String]
	SimHelpers.step_n(v, 15)
	assert_eq(v.get_state().get_captain(1).banked_wood, 1)
	assert_eq(ship.paint_coverage, 0)


func test_interrupted_cleaning_keeps_the_coverage_reached() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 50, HOME)
	SimHelpers.step_n(v, 4)  # one step removed, one tick into the next
	assert_eq(ship.paint_coverage, 45)
	assert_eq(ship.clean_ticks, 1)
	SimHelpers.put(v, 1, AT_SEA)
	v.step()
	assert_eq(ship.paint_coverage, 45)
	assert_eq(ship.clean_ticks, 0)


# --- drench timer ---

func test_drench_stands_still_exactly_60_ticks_then_recovers() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 75)
	_hit(ship)
	ship.path = [Vector2i(8, 1)] as Array[Vector2i]
	var start: Vector2 = ship.position
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(ship.position, start)
	assert_eq(ship.drenched_ticks, 0)
	var recovered: Array[GameEvent] = SimHelpers.of_type(events, PaintSystem.EVENT_SHIP_RECOVERED)
	assert_eq(recovered.size(), 1)
	assert_eq(recovered[0].tick, 59)
	assert_eq(recovered[0].data["ship_id"], ship.id)
	v.step()
	assert_ne(ship.position, start)


func test_drenched_ship_neither_scrubs_nor_cleans() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 75, HOME)
	_hit(ship)
	SimHelpers.step_n(v, 30)
	assert_eq(ship.paint_coverage, 75)
	assert_eq(ship.clean_ticks, 0)
	assert_eq(ship.scrub_ticks, 0)


func test_drenched_ship_rejects_ship_commands_except_cancel() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 75)
	_hit(ship)
	var sail: SailToCommand = SimHelpers.sail(v, 1, 0, Vector2i(8, 1))
	assert_true(v.submit(sail))
	var claim: ClaimCommand = SimHelpers.claim(v, 1, 0, 0)
	assert_true(v.submit(claim))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var rejected: Array[GameEvent] = SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED)
	assert_eq(rejected.size(), 2)
	for e: GameEvent in rejected:
		assert_eq(e.data["reason"], "drenched")
	assert_true(ship.is_stopped())
	ship.order_kind = Ship.OrderKind.SAIL
	var cancel := CancelCommand.new()
	cancel.captain_id = 1
	cancel.ship_id = ship.id
	cancel.tick = 1
	assert_true(v.submit(cancel))
	events = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED).size(), 0)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)


func test_sail_command_is_accepted_again_after_recovery() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _painted(v, 75)
	_hit(ship)
	SimHelpers.step_n(v, 60)
	assert_true(v.submit(SimHelpers.sail(v, 1, 60, Vector2i(8, 1))))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED).size(), 0)
	assert_eq(ship.order_kind, Ship.OrderKind.SAIL)


# --- movement ---

func test_paint_slows_movement_by_the_speed_factor() -> void:
	var clean: Voyage = _voyage()
	var slow: Voyage = _voyage()
	_paint(slow.get_state().first_ship_of(1), 25)
	for v: Voyage in [clean, slow]:
		assert_true(v.submit(SimHelpers.sail(v, 1, 0, Vector2i(10, 1))))
		SimHelpers.step_n(v, 20)
	var d_clean: float = clean.get_state().first_ship_of(1).position.x - 0.5
	var d_slow: float = slow.get_state().first_ship_of(1).position.x - 0.5
	assert_gt(d_clean, 0.0)
	assert_almost_eq(d_slow, d_clean * 0.9, 0.001)


# --- from_dict ---

func test_from_dict_rejects_bad_paint_fields() -> void:
	var ship: Ship = _painted(_voyage(), 10)
	var good: Dictionary = ship.to_dict()
	assert_not_null(Ship.from_dict(good))
	var cases: Array[Dictionary] = [
		{"coverage": 105, "layers": [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2]},
		{"coverage": -5, "layers": []},
		{"coverage": 7, "layers": [2]},
		{"coverage": 10, "layers": [2]},
		{"coverage": 10, "layers": [2, 2, 2]},
		{"coverage": 10, "layers": [2, "x"]},
		{"scrub_ticks": -1},
		{"clean_ticks": -1},
		{"drenched_ticks": -1},
	]
	for patch: Dictionary in cases:
		var bad: Dictionary = good.duplicate(true)
		for key: String in patch:
			bad["paint"][key] = patch[key]
		assert_null(Ship.from_dict(bad), str(patch))
	var missing: Dictionary = good.duplicate(true)
	missing.erase("paint")
	assert_null(Ship.from_dict(missing))


# --- determinism ---

func _scripted_run() -> String:
	var v: Voyage = _voyage()
	assert_true(v.submit(SimHelpers.sail(v, 1, 0, Vector2i(9, 1))))
	var ship: Ship = v.get_state().first_ship_of(1)
	ship.cargo = ["wood", "fish", "wood", "fish"] as Array[String]
	var hits: Array[int] = [5, 20, 30, 45, 200]
	var sink: Array[GameEvent] = []
	for t: int in 260:
		if hits.has(t):
			PaintRules.apply_hit(ship, 2, sink, v.get_state().tick)
		v.step()
	return StateHash.of(v.get_state().to_dict())


func test_same_script_gives_the_same_state_hash() -> void:
	assert_eq(_scripted_run(), _scripted_run())


func test_hits_change_the_state_hash() -> void:
	var v: Voyage = _voyage()
	SimHelpers.step_n(v, 10)
	var before: String = StateHash.of(v.get_state().to_dict())
	_hit(v.get_state().first_ship_of(1))
	assert_ne(StateHash.of(v.get_state().to_dict()), before)
