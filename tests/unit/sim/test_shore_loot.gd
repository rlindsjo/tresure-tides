extends GutTest
## Beach-crate fetch and inland dig time (spec m2c "Fetch, salvage, dig").

const SLOOP: int = ShipClass.Kind.SLOOP
const LANDING: Vector2i = Vector2i(5, 1)
const OTHER: Vector2i = Vector2i(8, 1)


## A wood crate on tile (5,0), fetched from the landing (5,1).
func _crate_voyage(docks: Array[Vector2i] = [Vector2i(0, 1)] as Array[Vector2i],
		classes: Array[int] = [SLOOP]) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), docks)
	m.beach_crates = [SimHelpers.beach_crate_site(0, Vector2i(5, 0), LANDING)] \
		as Array[BeachCrateSite]
	return SimHelpers.quiet(Voyage.create(m, 1, 60.0, classes))


func _dig_voyage(walk: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(8, 0), OTHER, walk)] \
		as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	return v


func _cancel(v: Voyage, ship: Ship) -> CancelCommand:
	var c := CancelCommand.new()
	c.captain_id = ship.captain_id
	c.ship_id = ship.id
	c.tick = v.get_state().tick
	return c


func _sail_ship_to(v: Voyage, ship: Ship, target: Vector2i) -> void:
	v.submit(SimHelpers.sail(v, ship.captain_id, v.get_state().tick, target))
	var guard: int = 0
	v.step()
	while not ship.is_stopped():
		v.step()
		guard += 1
		assert_lt(guard, 300)
		if guard >= 300:
			return


func test_beach_crate_fetch_completes_after_fetch_ticks() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 39)
	assert_true(ship.cargo.is_empty(), "not at tick 39")
	assert_eq(ship.action_kind, Ship.ActionKind.FETCH)
	assert_eq(ship.action_progress_ticks, 39)
	assert_eq(ship.action_total_ticks, SimConstants.BEACH_CRATE_FETCH_TICKS)
	assert_eq(ship.action_landing, LANDING)
	assert_eq(ship.action_tile, Vector2i(5, 0))
	events = SimHelpers.run_events(v, 1)
	assert_eq(ship.cargo, ["wood"] as Array[String])
	var got: Array[GameEvent] = SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED)
	assert_eq(got.size(), 1)
	assert_eq(got[0].tick, 39)
	assert_eq(got[0].data["fetched"], true)
	assert_eq(got[0].data["kind"], "wood")
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)


func test_beach_crate_goes_to_cargo_and_respawns_after_15_seconds() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 40)  # fetched on tick 39
	var crate: Crate = v.get_state().crates[0]
	assert_false(crate.is_present())
	assert_eq(crate.respawn_at, 39 + CrateSystem.RESPAWN_TICKS)
	ship.position = Vector2(0.5, 1.5)
	SimHelpers.step_n(v, 299)  # ticks 40..338
	assert_false(crate.is_present())
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)  # tick 339
	assert_true(crate.is_present())
	assert_eq(crate.kind, "wood")
	assert_eq(SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_SPAWNED).size(), 1)


func test_beach_crate_needs_a_free_slot_and_makes_no_progress_when_full() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	ship.cargo = ["wood", "wood", "fish"] as Array[String]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 100)
	assert_eq(events.size(), 0)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(ship.action_progress_ticks, 0)
	assert_true(v.get_state().crates[0].is_present())
	ship.cargo.pop_back()  # a slot frees up: the fetch starts from zero
	SimHelpers.step_n(v, 40)
	assert_eq(ship.cargo.size(), 3)


func test_a_slot_filled_mid_fetch_stops_the_fetch() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	ship.cargo = ["wood", "wood"] as Array[String]
	SimHelpers.step_n(v, 20)
	assert_eq(ship.action_progress_ticks, 20)
	ship.cargo.append("fish")
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(ship.action_progress_ticks, 0)


func test_ship_sailing_past_a_landing_cell_does_not_fetch() -> void:
	var v: Voyage = _crate_voyage()
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(10, 1)))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 200)
	assert_eq(SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED).size(), 0)
	assert_true(v.get_state().crates[0].is_present())


func test_ship_one_cell_off_the_landing_does_not_fetch() -> void:
	var v: Voyage = _crate_voyage()
	for cell: Vector2i in [Vector2i(4, 1), Vector2i(6, 1), Vector2i(5, 2), Vector2i(5, 0)]:
		var ship: Ship = SimHelpers.put(v, 1, cell)
		SimHelpers.step_n(v, 100)
		assert_true(ship.cargo.is_empty(), "no fetch from %s" % cell)


func test_new_sail_order_resets_fetch_progress() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 25)
	assert_eq(ship.action_progress_ticks, 25)
	v.submit(SimHelpers.sail(v, 1, v.get_state().tick, OTHER))
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(ship.action_progress_ticks, 0)
	assert_eq(ship.action_total_ticks, 0)


func test_returning_to_the_landing_restarts_the_fetch_at_zero() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 30)
	_sail_ship_to(v, ship, OTHER)
	assert_eq(ship.cell(), OTHER)
	_sail_ship_to(v, ship, LANDING)
	assert_eq(ship.cell(), LANDING)
	assert_eq(ship.action_progress_ticks, 1, "restarted at zero, first stopped tick counts")
	SimHelpers.step_n(v, 38)
	assert_true(ship.cargo.is_empty())
	SimHelpers.step_n(v, 1)
	assert_eq(ship.cargo.size(), 1)


func test_ship_waiting_on_the_landing_fetches_the_respawned_crate_from_zero() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 40)  # fetched on tick 39, respawns on tick 339
	assert_eq(ship.cargo.size(), 1)
	SimHelpers.step_n(v, 300)  # ticks 40..339: the crate is back at the end of 339
	assert_true(v.get_state().crates[0].is_present())
	assert_eq(ship.action_progress_ticks, 0, "no progress before the respawn")
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	SimHelpers.step_n(v, 39)
	assert_eq(ship.action_progress_ticks, 39)
	assert_eq(ship.cargo.size(), 1)
	SimHelpers.step_n(v, 1)  # exactly BEACH_CRATE_FETCH_TICKS after the respawn
	assert_eq(ship.cargo.size(), 2)


func test_sail_order_to_the_ships_own_cell_clears_the_action() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 20)
	assert_eq(ship.action_progress_ticks, 20)
	v.submit(SimHelpers.sail(v, 1, v.get_state().tick, LANDING))
	SimHelpers.step_n(v, 1)
	assert_lt(ship.action_progress_ticks, 5, "the work restarted from zero")
	SimHelpers.step_n(v, 25)
	assert_true(ship.cargo.is_empty(), "20 old ticks did not count")
	SimHelpers.step_n(v, 20)
	assert_eq(ship.cargo.size(), 1)


func test_cancel_does_not_interrupt_a_working_ship() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 10)
	v.submit(_cancel(v, ship))
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_progress_ticks, 11)
	SimHelpers.step_n(v, 29)
	assert_eq(ship.cargo.size(), 1)


func test_a_ship_stopped_on_a_landing_by_cancel_starts_working() -> void:
	var v: Voyage = _crate_voyage()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(4, 1))
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(6, 1)))
	SimHelpers.step_n(v, 2)  # sailing through the landing cell
	assert_false(ship.is_stopped())
	v.submit(_cancel(v, ship))
	ship.path.clear()  # cancel clears the order; the ship halts where it is
	ship.position = Vector2(LANDING) + Vector2(0.5, 0.5)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_kind, Ship.ActionKind.FETCH)


func test_two_ships_on_one_beach_crate_lower_id_wins_a_tie() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _crate_voyage(docks, [SLOOP, SLOOP] as Array[int])
	var s1: Ship = SimHelpers.put(v, 1, LANDING)
	var s2: Ship = SimHelpers.put(v, 2, LANDING)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 40)
	var got: Array[GameEvent] = SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED)
	assert_eq(got.size(), 1)
	assert_eq(got[0].data["ship_id"], s1.id)
	assert_eq(s1.cargo.size(), 1)
	assert_true(s2.cargo.is_empty())
	assert_eq(s2.action_kind, Ship.ActionKind.NONE)


func test_earlier_ship_wins_beach_crate_and_loser_clears_its_action() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _crate_voyage(docks, [SLOOP, SLOOP] as Array[int])
	var s1: Ship = SimHelpers.put(v, 1, OTHER)
	var s2: Ship = SimHelpers.put(v, 2, LANDING)
	SimHelpers.step_n(v, 10)  # the higher id has worked 10 ticks already
	SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 30)  # s2 completes on its 40th tick, s1 has 30
	assert_eq(s2.cargo.size(), 1)
	assert_true(s1.cargo.is_empty())
	assert_eq(s1.action_progress_ticks, 30, "s1 still thinks it is working until it looks")
	SimHelpers.step_n(v, 1)
	assert_eq(s1.action_kind, Ship.ActionKind.NONE)
	assert_eq(s1.action_progress_ticks, 0)


func test_dock_work_beats_fetch() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.beach_crates = [SimHelpers.beach_crate_site(0, Vector2i(1, 1), Vector2i(0, 1))] \
		as Array[BeachCrateSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	var ship: Ship = v.get_state().ships[0]
	ship.cargo = ["fish"] as Array[String]
	SimHelpers.step_n(v, 5)
	assert_eq(ship.action_kind, Ship.ActionKind.BANK)
	assert_true(v.get_state().crates[0].is_present())
	SimHelpers.step_n(v, 40)  # banked: now nothing is left to bank
	assert_eq(ship.action_kind, Ship.ActionKind.FETCH, "fetch starts once dock work is done")


func test_fish_is_still_taken_by_sailing_over() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.crate_points = [Vector2i(5, 1)] as Array[Vector2i]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	var crate: Crate = v.get_state().crates[0]
	assert_eq(crate.kind, "fish")
	assert_false(crate.is_beach())
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(10, 1)))
	SimHelpers.run_events(v, 200)
	assert_eq(v.get_state().ships[0].cargo, ["fish"] as Array[String])
	assert_false(crate.is_present())


func test_fish_kind_is_fixed_and_respawn_draws_no_rng() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.crate_points = [Vector2i(5, 1)] as Array[Vector2i]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	var before: Dictionary = v.get_state().rng.to_dict()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	v.step()
	ship.position = Vector2(0.5, 1.5)
	SimHelpers.step_n(v, 305)
	var crate: Crate = v.get_state().crates[0]
	assert_true(crate.is_present())
	assert_eq(crate.kind, "fish")
	assert_eq(v.get_state().rng.to_dict(), before)


func test_voyage_creates_fish_ids_first_then_beach_crates_in_map_order() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.crate_points = [Vector2i(3, 1), Vector2i(4, 1)] as Array[Vector2i]
	m.beach_crates = [SimHelpers.beach_crate_site(0, Vector2i(5, 0), LANDING),
		SimHelpers.beach_crate_site(1, Vector2i(7, 0), Vector2i(7, 1))] as Array[BeachCrateSite]
	var s: VoyageState = Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]).get_state()
	assert_eq(s.crates.size(), 4)
	for i: int in 4:
		assert_eq(s.crates[i].id, i)
	assert_eq([s.crates[0].kind, s.crates[1].kind, s.crates[2].kind, s.crates[3].kind],
		["fish", "fish", "wood", "wood"])
	assert_eq(s.crates[2].landing, LANDING)
	assert_eq(s.crates[3].tile, Vector2i(7, 0))
	assert_eq(s.crates[0].landing, s.crates[0].tile)


func test_dig_ticks_is_base_plus_round_trip_walk() -> void:
	assert_eq(SimConstants.dig_ticks(0, 0), 60)
	assert_eq(SimConstants.dig_ticks(1, 0), 80)
	assert_eq(SimConstants.dig_ticks(4, 0), 140)
	assert_eq(SimConstants.dig_ticks(8, 0), 220)


func test_inland_dig_completes_after_dig_ticks_for_its_walk() -> void:
	for walk: int in [0, 1, 4, 8]:
		var v: Voyage = _dig_voyage(walk)
		var ship: Ship = SimHelpers.put(v, 1, OTHER)
		var total: int = SimConstants.dig_ticks(walk, 0)
		SimHelpers.step_n(v, total - 1)
		assert_false(v.get_state().treasure[0].dug, "walk %d not done at %d" % [walk, total - 1])
		assert_eq(ship.action_total_ticks, total)
		assert_eq(ship.action_tile, Vector2i(8, 0))
		SimHelpers.step_n(v, 1)
		assert_true(v.get_state().treasure[0].dug, "walk %d done at %d" % [walk, total])
		assert_eq(ship.purse, SalvageSystem.TREASURE_GOLD)


func test_leaving_mid_dig_loses_the_progress() -> void:
	var v: Voyage = _dig_voyage(2)
	var ship: Ship = SimHelpers.put(v, 1, OTHER)
	SimHelpers.step_n(v, 50)
	SimHelpers.put(v, 1, Vector2i(9, 1))
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_progress_ticks, 0)
	SimHelpers.put(v, 1, OTHER)
	SimHelpers.step_n(v, SimConstants.dig_ticks(2, 0) - 1)
	assert_false(v.get_state().treasure[0].dug)
	SimHelpers.step_n(v, 1)
	assert_true(v.get_state().treasure[0].dug)


func test_unknown_or_dug_treasure_is_not_worked() -> void:
	var v: Voyage = _dig_voyage(0)
	v.get_state().get_captain(1).known_treasure.clear()
	var ship: Ship = SimHelpers.put(v, 1, OTHER)
	SimHelpers.step_n(v, 80)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE, "unknown")
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	v.get_state().treasure[0].dug = true
	v.get_state().treasure[0].respawn_at = 1000
	SimHelpers.step_n(v, 80)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE, "dug")
	assert_eq(ship.purse, 0)
