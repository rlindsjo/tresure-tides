extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
## A rock pair at (4,2),(5,2) with a harbour dock at (6,2), approached from (7,2).
const CLAIM_ROWS: Array[String] = [".........", ".........", "....##...", ".........", "........."]
const CLAIM_DOCK: Vector2i = Vector2i(6, 2)


func _line(classes: Array[int] = [SLOOP], seconds: float = 60.0) -> Voyage:
	var v: Voyage = SimHelpers.voyage(["..........", "..........", ".........."] as Array[String],
		[Vector2i(0, 1)] as Array[Vector2i], classes, seconds)
	v.get_state().event = null  # the seeded event plan would add events to these tests
	return v


func test_create_gives_each_slot_a_captain_and_a_ship_on_its_dock() -> void:
	var m: SeaMap = MapFixtures.from_rows(SimHelpers.empty_sea(20, 10))
	m.home_docks = [Vector2i(0, 0), Vector2i(19, 0), Vector2i(19, 9)] as Array[Vector2i]
	var v: Voyage = Voyage.create(m, 5, 10.0, [0, 1, 2] as Array[int])
	var s: VoyageState = v.get_state()
	assert_eq(s.captains.size(), 3)
	assert_eq(s.ships.size(), 3)
	assert_eq(s.ships[1].position, Vector2(19.5, 0.5))
	assert_eq(s.ships[2].ship_class, ShipClass.Kind.GALLEON)
	assert_eq(s.captains[2].slot, 2)
	assert_eq(s.duration_ticks, 200)
	# Heading points toward the map centre (down and left from the top right).
	assert_true(cos(s.ships[1].heading) < 0.0)
	assert_true(sin(s.ships[1].heading) > 0.0)


func test_create_rejects_wrong_class_count_or_invalid_class() -> void:
	var m: SeaMap = MapFixtures.from_rows(SimHelpers.empty_sea(10, 5))
	m.home_docks = [Vector2i(0, 0)] as Array[Vector2i]
	assert_null(Voyage.create(m, 1, 5.0, [0, 0] as Array[int]))
	assert_null(Voyage.create(m, 1, 5.0, [9] as Array[int]))


func test_submit_rejects_past_ticks_unknown_captains_and_after_end() -> void:
	var v: Voyage = _line([SLOOP], 1.0)
	SimHelpers.step_n(v, 3)
	assert_false(v.submit(SimHelpers.sail(v, 1, 2, Vector2i(5, 1))))
	assert_true(v.submit(SimHelpers.sail(v, 1, 3, Vector2i(5, 1))))
	assert_false(v.submit(SimHelpers.sail(v, 99, 3, Vector2i(5, 1))))
	v.run_until_end()
	assert_false(v.submit(SimHelpers.sail(v, 1, 100, Vector2i(5, 1))))


func test_command_applies_at_its_tick_not_before() -> void:
	var v: Voyage = _line()
	assert_true(v.submit(SimHelpers.sail(v, 1, 5, Vector2i(9, 1))))
	SimHelpers.step_n(v, 5)
	assert_true(v.get_state().ships[0].is_stopped())
	assert_eq(v.get_state().ships[0].position, Vector2(0.5, 1.5))
	v.step()  # tick 5 runs
	assert_false(v.get_state().ships[0].is_stopped())
	assert_eq(v.get_state().pending.size(), 0)


func test_sailing_seven_tiles_takes_about_forty_ticks() -> void:
	var v: Voyage = _line()
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(7, 1)))
	var ticks: int = 0
	while not v.get_state().ships[0].is_stopped() or ticks == 0:
		v.step()
		ticks += 1
		assert_lt(ticks, 60)
	assert_between(ticks, 40, 42)
	assert_eq(v.get_state().ships[0].position, Vector2(7.5, 1.5))
	assert_eq(v.get_state().ships[0].order_kind, Ship.OrderKind.NONE)


func test_arrival_emits_ship_arrived_once() -> void:
	var v: Voyage = _line()
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(3, 1)))
	v.run_until_end()
	var arrivals: int = 0
	for e: GameEvent in v.drain_events():
		if e.type == MovementSystem.EVENT_SHIP_ARRIVED:
			arrivals += 1
	assert_eq(arrivals, 1)
	assert_eq(v.drain_events().size(), 0)


func test_each_ship_class_moves_at_its_speed() -> void:
	for kind: int in [0, 1, 2]:
		var v: Voyage = SimHelpers.voyage(["....................", "...................."] as Array[String],
			[Vector2i(0, 0)] as Array[Vector2i], [kind] as Array[int])
		v.get_state().ships[0].heading = 0.0
		v.submit(SimHelpers.sail(v, 1, 0, Vector2i(19, 0)))
		SimHelpers.step_n(v, 20)  # one second
		var travelled: float = v.get_state().ships[0].position.x - 0.5
		assert_almost_eq(travelled, ShipClass.speed(kind), 0.001, "class %d" % kind)


func test_turning_slows_the_ship() -> void:
	var straight: Voyage = _line()
	straight.get_state().ships[0].heading = 0.0
	straight.submit(SimHelpers.sail(straight, 1, 0, Vector2i(9, 1)))
	var turned: Voyage = _line()
	turned.get_state().ships[0].heading = PI  # facing away
	turned.submit(SimHelpers.sail(turned, 1, 0, Vector2i(9, 1)))
	SimHelpers.step_n(straight, 10)
	SimHelpers.step_n(turned, 10)
	assert_lt(turned.get_state().ships[0].position.x, straight.get_state().ships[0].position.x - 0.3)


func test_ship_never_enters_land_on_a_winding_path() -> void:
	# Walls one tile thick between lanes three tiles wide (the shore buffer leaves
	# the middle row of each lane open): a serpentine route to the far corner.
	var rows: Array[String] = [
		"..............",
		"..............",
		"##########....",
		"..............",
		"..............",
		"..............",
		"....##########",
		"..............",
		"..............",
		"..............",
	]
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(0, 0)] as Array[Vector2i], [2] as Array[int], 600.0)
	var s: VoyageState = v.get_state()
	var nav := NavGrid.new(s.map)
	var target := Vector2i(13, 8)
	assert_false(nav.find_path(Vector2i(0, 0), target).is_empty())
	v.submit(SimHelpers.sail(v, 1, 0, target))
	var moved: int = 0
	while not v.get_state().ended and moved < 3000 and s.ships[0].cell() != target:
		v.step()
		moved += 1
		assert_true(nav.is_sailable(s.ships[0].cell()), "on land at tick %d" % moved)
	assert_eq(s.ships[0].cell(), target)


func test_ship_never_enters_land_along_a_diagonal_squeeze() -> void:
	var rows: Array[String] = [
		"....#...",
		"...#....",
		"..#.....",
		".#......",
		"........",
	]
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(0, 0)] as Array[Vector2i], [0] as Array[int], 30.0)
	var nav := NavGrid.new(v.get_state().map)
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(7, 0)))
	for i: int in 400:
		v.step()
		assert_true(nav.is_sailable(v.get_state().ships[0].cell()), "tick %d" % i)


func test_commands_apply_in_captain_id_order() -> void:
	var m: SeaMap = MapFixtures.from_rows(SimHelpers.empty_sea(20, 10))
	m.home_docks = [Vector2i(0, 0), Vector2i(19, 0)] as Array[Vector2i]
	var v: Voyage = Voyage.create(m, 1, 5.0, [0, 0] as Array[int])
	# Captain 2's command submitted first; captain 1's order must still be handled first.
	v.submit(SimHelpers.sail(v, 2, 0, Vector2i(5, 5)))
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(30, 5)))  # out of bounds: rejected
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(5, 5)))
	v.step()
	var events: Array[GameEvent] = v.drain_events()
	assert_eq(events.size(), 1)
	assert_eq(events[0].data["captain_id"], 1)
	assert_false(v.get_state().ships[0].is_stopped())
	assert_false(v.get_state().ships[1].is_stopped())


func test_same_captain_commands_apply_in_submission_order() -> void:
	var v: Voyage = _line()
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(9, 1)))
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(4, 1)))
	v.step()
	var path: Array[Vector2i] = v.get_state().ships[0].path
	assert_eq(path[path.size() - 1], Vector2i(4, 1))


func test_cancel_stops_the_ship_and_clears_the_order() -> void:
	var v: Voyage = _line()
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(9, 1)))
	SimHelpers.step_n(v, 10)
	var cancel := CancelCommand.new()
	cancel.captain_id = 1
	cancel.ship_id = SimHelpers.ship_id_of(v, 1)
	cancel.tick = 10
	v.submit(cancel)
	v.step()
	var s: Ship = v.get_state().ships[0]
	assert_true(s.is_stopped())
	assert_eq(s.order_kind, Ship.OrderKind.NONE)
	var x: float = s.position.x
	SimHelpers.step_n(v, 5)
	assert_eq(s.position.x, x)


func test_unreachable_target_is_rejected_with_event_and_order_unchanged() -> void:
	var rows: Array[String] = [
		"....#..",
		"....#..",
		"....#..",
	]
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(0, 0)] as Array[Vector2i], [0] as Array[int])
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(6, 1)))
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(4, 1)))  # land
	v.step()
	var events: Array[GameEvent] = v.drain_events()
	assert_eq(events.size(), 2)
	assert_eq(events[0].type, CommandSystem.EVENT_ORDER_REJECTED)
	assert_eq(events[0].data["reason"], "unreachable")
	assert_true(v.get_state().ships[0].is_stopped())
	assert_eq(v.get_state().ships[0].order_kind, Ship.OrderKind.NONE)


func test_rejected_order_keeps_the_previous_order() -> void:
	var v: Voyage = _line()
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(9, 1)))
	v.step()
	v.submit(SimHelpers.sail(v, 1, 1, Vector2i(50, 50)))
	v.step()
	assert_eq(v.get_state().ships[0].order_kind, Ship.OrderKind.SAIL)
	assert_false(v.get_state().ships[0].is_stopped())


func test_claim_of_a_harbour_island_paths_to_its_dock() -> void:
	var m: SeaMap = MapFixtures.from_rows(CLAIM_ROWS)
	m.home_docks = [Vector2i(0, 0)] as Array[Vector2i]
	var harbour := IslandSite.new()
	harbour.id = 3
	harbour.harbour = true
	harbour.dock = CLAIM_DOCK
	var plain := IslandSite.new()
	plain.id = 4
	m.islands = [harbour, plain] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 20.0, [0] as Array[int])
	var claim := ClaimCommand.new()
	claim.captain_id = 1
	claim.ship_id = SimHelpers.ship_id_of(v, 1)
	claim.island_id = 3
	v.submit(claim)
	var bad := ClaimCommand.new()
	bad.captain_id = 1
	bad.ship_id = SimHelpers.ship_id_of(v, 1)
	bad.island_id = 4
	bad.tick = 1
	v.submit(bad)
	v.step()
	var s: Ship = v.get_state().ships[0]
	assert_eq(s.order_kind, Ship.OrderKind.CLAIM)
	assert_eq(s.order_island_id, 3)
	assert_eq(s.path[s.path.size() - 1], CLAIM_DOCK)
	v.step()
	var events: Array[GameEvent] = v.drain_events()
	assert_eq(events.size(), 1)
	assert_eq(events[0].data["reason"], "not_a_harbour_island")
	assert_eq(s.order_island_id, 3)


func test_fog_reveals_the_vision_octagon_and_not_beyond() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 30),
		[Vector2i(10, 10)] as Array[Vector2i], [0] as Array[int])
	var c: Captain = v.get_state().captains[0]
	assert_eq(c.fog[10 * 30 + 15], 1)
	assert_eq(c.fog[10 * 30 + 5], 1)
	assert_eq(c.fog[10 * 30 + 16], 0)
	assert_eq(c.fog[16 * 30 + 10], 0)
	assert_eq(c.fog[10 * 30 + 4], 0)
	# Cut corner: (4,3) is inside (7 <= 7.78), (4,4) is outside (8 > 7.78).
	assert_eq(c.fog[13 * 30 + 14], 1)
	assert_eq(c.fog[14 * 30 + 14], 0)


func test_fog_follows_the_ship_and_stays_revealed() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 5),
		[Vector2i(0, 2)] as Array[Vector2i], [0] as Array[int])
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(20, 2)))
	assert_eq(v.get_state().captains[0].fog[2 * 30 + 15], 0)
	v.run_until_end()
	assert_eq(v.get_state().captains[0].fog[2 * 30 + 25], 1)
	assert_eq(v.get_state().captains[0].fog[2 * 30 + 5], 1)


func test_voyage_ends_at_exactly_the_duration() -> void:
	var v: Voyage = _line([SLOOP], 1.0)
	SimHelpers.step_n(v, 19)
	assert_false(v.get_state().ended)
	v.step()
	assert_true(v.get_state().ended)
	assert_eq(v.get_state().tick, 20)
	var ended: Array[GameEvent] = v.drain_events()
	assert_eq(ended.size(), 1)
	assert_eq(ended[0].type, TimerSystem.EVENT_VOYAGE_ENDED)
	assert_eq(ended[0].tick, 19)


func test_steps_after_the_end_change_nothing() -> void:
	var v: Voyage = _line([SLOOP], 1.0)
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(9, 1)))
	v.run_until_end()
	v.drain_events()
	var before: String = StateHash.of(v.get_state().to_dict())
	SimHelpers.step_n(v, 10)
	assert_eq(StateHash.of(v.get_state().to_dict()), before)
	assert_eq(v.drain_events().size(), 0)


func _busy_voyage() -> Voyage:
	var rows: Array[String] = SimHelpers.empty_sea(24, 12)
	rows[5] = "..........####.........."
	var m: SeaMap = MapFixtures.from_rows(rows)
	m.home_docks = [Vector2i(0, 0), Vector2i(23, 11)] as Array[Vector2i]
	var v: Voyage = Voyage.create(m, 42, 30.0, [0, 2] as Array[int])
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(20, 8)))
	v.submit(SimHelpers.sail(v, 2, 10, Vector2i(2, 2)))
	v.submit(SimHelpers.sail(v, 1, 200, Vector2i(3, 9)))  # still pending at the snapshot
	return v


func test_state_survives_a_json_round_trip_with_equal_hash() -> void:
	var v: Voyage = _busy_voyage()
	SimHelpers.step_n(v, 50)
	var d: Dictionary = v.get_state().to_dict()
	assert_false(StateHash.has_unsupported(d))
	var parsed: Variant = JSON.parse_string(JSON.stringify(d, "", true, true))
	var back: VoyageState = VoyageState.from_dict(parsed)
	assert_not_null(back)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(d))
	assert_eq(back.pending.size(), 1)


func test_snapshot_continued_matches_the_uninterrupted_run() -> void:
	var whole: Voyage = _busy_voyage()
	whole.run_until_end()
	var first: Voyage = _busy_voyage()
	SimHelpers.step_n(first, 90)
	var parsed: Variant = JSON.parse_string(JSON.stringify(first.get_state().to_dict(), "", true, true))
	var resumed: Voyage = Voyage.from_state(VoyageState.from_dict(parsed))
	resumed.run_until_end()
	assert_eq(StateHash.of(resumed.get_state().to_dict()), StateHash.of(whole.get_state().to_dict()))
	assert_eq(whole.get_state().ships[0].cell(), Vector2i(3, 9))
	assert_eq(resumed.get_state().ships[0].cell(), Vector2i(3, 9))


func test_from_dict_rejects_malformed_state() -> void:
	var d: Dictionary = _busy_voyage().get_state().to_dict()
	var bad: Dictionary = d.duplicate(true)
	bad["pending"] = [{"type": "nope"}]
	assert_null(VoyageState.from_dict(bad))
	bad = d.duplicate(true)
	bad.erase("map")
	assert_null(VoyageState.from_dict(bad))
	bad = d.duplicate(true)
	bad["ended"] = 1
	assert_null(VoyageState.from_dict(bad))
	assert_null(VoyageState.from_dict({}))


func test_reordering_mid_cell_never_reverses_progress() -> void:
	var v: Voyage = _line()
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(5, 1)))
	SimHelpers.step_n(v, 4)  # 0.7 tiles: inside cell 1, past its start
	var ship: Ship = v.get_state().ships[0]
	assert_gt(ship.position.x, 1.0)
	assert_lt(ship.position.x, 1.5)
	v.submit(SimHelpers.sail(v, 1, 4, Vector2i(9, 1)))
	var nav := NavGrid.new(v.get_state().map)
	var last: float = ship.position.x
	for i: int in 30:
		v.step()
		assert_gte(ship.position.x, last, "reversed at step %d" % i)
		assert_true(nav.is_sailable(ship.cell()))
		last = ship.position.x


func test_reordering_to_a_diagonal_neighbour_stays_on_sea() -> void:
	var rows: Array[String] = ["....", "....", "...."]
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(3, 2)] as Array[Vector2i], [0] as Array[int])
	v.get_state().ships[0].position = Vector2(0.9, 0.9)
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(1, 1)))
	var ship: Ship = v.get_state().ships[0]
	v.step()
	assert_gt(ship.position.x, 0.9)
	assert_gt(ship.position.y, 0.9)
	SimHelpers.step_n(v, 20)
	assert_eq(ship.position, Vector2(1.5, 1.5))


func test_claim_order_persists_after_arrival_until_the_flag_is_raised() -> void:
	var v: Voyage = _claim_voyage()
	var s: Ship = v.get_state().ships[0]
	# Step until the ship has arrived (the path emptied); the claim needs 60 more ticks.
	var guard: int = 0
	v.step()
	while not s.is_stopped():
		v.step()
		guard += 1
		assert_lt(guard, 200)
	assert_eq(s.order_kind, Ship.OrderKind.CLAIM)
	assert_eq(s.order_island_id, 3)


func test_cancel_clears_a_claim_order() -> void:
	var v: Voyage = _claim_voyage()
	v.step()
	var cancel := CancelCommand.new()
	cancel.captain_id = 1
	cancel.ship_id = SimHelpers.ship_id_of(v, 1)
	cancel.tick = 1
	v.submit(cancel)
	v.step()
	var s: Ship = v.get_state().ships[0]
	assert_eq(s.order_kind, Ship.OrderKind.NONE)
	assert_eq(s.order_island_id, -1)
	assert_true(s.is_stopped())


func _claim_voyage() -> Voyage:
	var m: SeaMap = MapFixtures.from_rows(CLAIM_ROWS)
	m.home_docks = [Vector2i(0, 0)] as Array[Vector2i]
	var harbour := IslandSite.new()
	harbour.id = 3
	harbour.harbour = true
	harbour.dock = CLAIM_DOCK
	m.islands = [harbour] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 20.0, [0] as Array[int])
	var claim := ClaimCommand.new()
	claim.captain_id = 1
	claim.ship_id = SimHelpers.ship_id_of(v, 1)
	claim.island_id = 3
	v.submit(claim)
	return v


func test_one_tick_never_turns_more_than_the_turn_budget() -> void:
	# Waypoints at right angles inside one tick: the galleon (1.5 rad/s) may
	# turn at most 0.075 rad in a tick, even though it passes several waypoints.
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(6, 6),
		[Vector2i(0, 0)] as Array[Vector2i], [2] as Array[int])
	var ship: Ship = v.get_state().ships[0]
	ship.heading = 0.0
	ship.path = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]
	ship.position = Vector2(0.5, 0.5)
	var before: float = ship.heading
	v.step()
	assert_lte(absf(angle_difference(before, ship.heading)), 1.5 / 20.0 + 0.00001)


func test_create_rejects_zero_duration() -> void:
	var m: SeaMap = MapFixtures.from_rows(SimHelpers.empty_sea(10, 5))
	m.home_docks = [Vector2i(0, 0)] as Array[Vector2i]
	assert_null(Voyage.create(m, 1, 0.0, [0] as Array[int]))
	assert_null(Voyage.create(m, 1, -3.0, [0] as Array[int]))


func test_submit_rejects_commands_at_or_after_the_duration() -> void:
	var v: Voyage = _line([SLOOP], 1.0)
	assert_true(v.submit(SimHelpers.sail(v, 1, 19, Vector2i(5, 1))))
	assert_false(v.submit(SimHelpers.sail(v, 1, 20, Vector2i(5, 1))))


func test_every_event_carries_the_tick_being_run() -> void:
	var v: Voyage = _line([SLOOP], 1.0)
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 2, Vector2i(2, 1)))
	v.submit(SimHelpers.sail(v, 1, 2, Vector2i(50, 50)))
	v.run_until_end()
	for e: GameEvent in v.drain_events():
		match e.type:
			CommandSystem.EVENT_ORDER_REJECTED:
				assert_eq(e.tick, 2)
			TimerSystem.EVENT_VOYAGE_ENDED:
				assert_eq(e.tick, 19)
			MovementSystem.EVENT_SHIP_ARRIVED:
				assert_between(e.tick, 3, 19)


func test_unsupported_command_type_is_rejected() -> void:
	var v: Voyage = _line()
	var base := Command.new()
	base.captain_id = 1
	var sys := CommandSystem.new(NavGrid.new(v.get_state().map))
	var events: Array[GameEvent] = []
	v.get_state().pending.append(base)
	sys.run(v.get_state(), events)
	assert_eq(events.size(), 1)
	assert_eq(events[0].data["reason"], "unsupported_command")
	assert_eq(events[0].data["ship_id"], -1)


func test_captain_for_slot_finds_by_slot_not_id() -> void:
	var m: SeaMap = MapFixtures.from_rows(SimHelpers.empty_sea(10, 5))
	m.home_docks = [Vector2i(0, 0), Vector2i(9, 4)] as Array[Vector2i]
	var s: VoyageState = Voyage.create(m, 1, 5.0, [0, 0] as Array[int]).get_state()
	s.captains[1].id = 7
	assert_eq(s.captain_for_slot(1).id, 7)
	assert_null(s.captain_for_slot(5))


func test_state_from_dict_rejects_mismatched_ships_and_captains() -> void:
	var d: Dictionary = _busy_voyage().get_state().to_dict()
	var bad: Dictionary = d.duplicate(true)
	bad["ships"].remove_at(1)
	assert_null(VoyageState.from_dict(bad))
	bad = d.duplicate(true)
	bad["ships"][0]["captain_id"] = 2
	assert_null(VoyageState.from_dict(bad))
	bad = d.duplicate(true)
	bad["captains"].reverse()
	bad["ships"].reverse()
	assert_null(VoyageState.from_dict(bad))


func test_create_from_seed_generates_the_map_and_is_reproducible() -> void:
	var classes: Array[int] = [SLOOP, SLOOP, SLOOP]
	var a: Voyage = Voyage.create_from_seed(21, 3, 3, 30.0, classes)
	var b: Voyage = Voyage.create_from_seed(21, 3, 3, 30.0, classes)
	assert_not_null(a)
	assert_eq(a.get_state().captains.size(), 3)
	assert_eq(a.get_state().map.seed, 21)
	assert_eq(a.get_state().duration_ticks, 600)
	assert_eq(StateHash.of(a.get_state().to_dict()), StateHash.of(b.get_state().to_dict()))
	var c: Voyage = Voyage.create_from_seed(22, 3, 3, 30.0, classes)
	assert_ne(StateHash.of(a.get_state().to_dict()), StateHash.of(c.get_state().to_dict()))


func test_create_from_seed_rejects_bad_arguments() -> void:
	assert_null(Voyage.create_from_seed(1, 1, 2, 30.0, [SLOOP, SLOOP] as Array[int]))  # 2 captains
	assert_null(Voyage.create_from_seed(1, 1, 3, 30.0, [SLOOP] as Array[int]))  # class count
	assert_null(Voyage.create_from_seed(1, 1, 3, 0.0, [SLOOP, SLOOP, SLOOP] as Array[int]))
