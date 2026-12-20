extends GutTest
## Work orders (M2e): planning close and far, the lifecycle and the clearing rules.

const SLOOP: int = ShipClass.Kind.SLOOP
const CLOSE_CELL: Vector2i = Vector2i(3, 2)  # within 8 tiles of the ring island
const FAR_CELL: Vector2i = Vector2i(22, 14)  # more than 8 tiles away
const WRECK_STOP: Vector2i = Vector2i(10, 3)  # the reference stops
const CRATE_STOP: Vector2i = Vector2i(11, 10)


## Ring island (x 8..13, y 5..8) with one wreck at (10,5), one wood crate at
## (11,7) and one treasure at (10,6) (known to captain 1), two sloops.
func _voyage() -> Voyage:
	var m: SeaMap = MapFixtures.ring_island([Vector2i(1, 14), Vector2i(22, 1)] as Array[Vector2i])
	var w: WreckSite = SimHelpers.wreck_site(1, Vector2i(10, 5), ["wood"] as Array[String], 2,
		false, WRECK_STOP)
	w.boat_tiles = 1
	m.wrecks = [w] as Array[WreckSite]
	var c: BeachCrateSite = SimHelpers.beach_crate_site(0, Vector2i(11, 7), CRATE_STOP)
	c.beach = Vector2i(11, 8)
	c.walk_tiles = 1
	c.boat_tiles = 1
	m.beach_crates = [c] as Array[BeachCrateSite]
	var t: TreasureSite = SimHelpers.treasure_site(1, Vector2i(10, 6), WRECK_STOP, 1)
	t.beach = Vector2i(10, 5)
	t.boat_tiles = 1
	m.treasure_spots = [t] as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 120.0, [SLOOP, SLOOP] as Array[int]))
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	return v


func _rejections(events: Array[GameEvent]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED):
		out.append(e.data["reason"])
	return out


func _cancelled(events: Array[GameEvent]) -> Array[GameEvent]:
	return SimHelpers.of_type(events, WorkOrders.EVENT_WORK_CANCELLED)


func test_work_site_rejects_unknown_site_unknown_treasure_and_unreachable() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	SimHelpers.order_work(v, ship, "wreck", 99)
	SimHelpers.order_work(v, ship, "crate", 99)
	SimHelpers.order_work(v, ship, "treasure", 99)
	v.get_state().get_captain(1).known_treasure.clear()
	SimHelpers.order_work(v, ship, "treasure", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_rejections(events), ["unknown_site", "unknown_site", "unknown_site", "not_known"])
	assert_null(ship.work)
	# A fish crate is no site; a crate that is respawning is not either.
	var fish_map: SeaMap = MapFixtures.ring_island([Vector2i(1, 14), Vector2i(22, 1)] as Array[Vector2i])
	fish_map.crate_points = [Vector2i(3, 3)] as Array[Vector2i]
	var fv: Voyage = SimHelpers.quiet(Voyage.create(fish_map, 1, 60.0, [SLOOP, SLOOP] as Array[int]))
	SimHelpers.order_work(fv, fv.get_state().ships[0], "crate", 0)
	assert_eq(_rejections(SimHelpers.run_events(fv, 1)), ["unknown_site"])
	var w: Voyage = _voyage()
	w.get_state().crates[0].respawn_at = 500
	SimHelpers.order_work(w, w.get_state().ships[0], "crate", 0)
	assert_eq(_rejections(SimHelpers.run_events(w, 1)), ["unknown_site"])
	# Unreachable: a reference stop inside a closed pool (a far order).
	var pool: SeaMap = MapFixtures.ring_island([Vector2i(1, 14), Vector2i(22, 1)] as Array[Vector2i])
	for y: int in range(9, 14):
		for x: int in range(16, 21):
			if x in [16, 20] or y in [9, 13]:
				pool.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	var far_wreck: WreckSite = SimHelpers.wreck_site(1, Vector2i(10, 5), ["wood"] as Array[String], 2,
		false, Vector2i(18, 11))
	far_wreck.boat_tiles = 1
	pool.wrecks = [far_wreck] as Array[WreckSite]
	var pv: Voyage = SimHelpers.quiet(Voyage.create(pool, 1, 60.0, [SLOOP, SLOOP] as Array[int]))
	SimHelpers.order_work(pv, pv.get_state().ships[0], "wreck", 1)
	assert_eq(_rejections(SimHelpers.run_events(pv, 1)), ["unreachable"])


func test_close_work_order_plans_the_nearest_straight_line_stop() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	SimHelpers.order_work(v, ship, "wreck", 1)
	v.step()
	assert_not_null(ship.work)
	assert_eq(ship.order_kind, Ship.OrderKind.WORK)
	assert_eq(ship.work.stop, Vector2i(6, 4), "nearest by straight line, not the reference stop")
	assert_eq(ship.work.beach, Vector2i(10, 5))
	assert_eq(ship.work.boat_tiles, 4)
	assert_eq(ship.work.walk_tiles, 0)
	# No candidate is nearer to the ship.
	var map: SeaMap = v.get_state().map
	for o: BeachOption in BeachPlanner.candidates(map, Vector2i(10, 5), 0):
		assert_gte((o.stop - CLOSE_CELL).length_squared(), (ship.work.stop - CLOSE_CELL).length_squared())
	# Treasure and wood use their own caps.
	var t: Voyage = _voyage()
	var diver: Ship = SimHelpers.put(t, 1, CLOSE_CELL)
	SimHelpers.order_work(t, diver, "treasure", 1)
	t.step()
	var expected: BeachOption = BeachPlanner.pick(
		BeachPlanner.candidates(t.get_state().map, Vector2i(10, 6), MapRules.TREASURE_MAX_WALK),
		CLOSE_CELL, func(_c: Vector2i) -> bool: return true)
	assert_eq(diver.work.stop, expected.stop)
	assert_eq(diver.work.beach, expected.beach)
	assert_eq([diver.work.boat_tiles, diver.work.walk_tiles], [expected.boat, expected.walk])


func test_far_work_order_plans_the_reference_stop_and_works_on_arrival() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	SimHelpers.order_work(v, ship, "crate", 0)
	v.step()
	assert_eq(ship.work.stop, CRATE_STOP)
	assert_eq(ship.work.beach, Vector2i(11, 8))
	assert_eq([ship.work.boat_tiles, ship.work.walk_tiles], [1, 1])
	assert_false(ship.is_stopped())
	var events: Array[GameEvent] = SimHelpers.run_until_work_done(v, ship, 1500)
	assert_eq(ship.cargo, ["wood"] as Array[String])
	assert_null(ship.work)
	assert_eq(SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED).size(), 1)
	assert_eq(ship.cell(), CRATE_STOP)


func test_ship_on_its_stop_works_on_the_next_tick() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, WRECK_STOP)  # close: the nearest stop is its own cell
	SimHelpers.order_work(v, ship, "wreck", 1)
	v.step()
	assert_eq(ship.work.stop, WRECK_STOP)
	assert_eq(ship.action_kind, Ship.ActionKind.SALVAGE)
	assert_eq(ship.action_progress_ticks, 1)
	assert_eq(ship.action_landing, WRECK_STOP)


func test_no_stall_at_the_reference_stop_after_a_far_order() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	SimHelpers.order_work(v, ship, "treasure", 1)
	var events: Array[GameEvent] = SimHelpers.run_until_work_done(v, ship, 2000)
	assert_true(v.get_state().treasure[0].dug, "the dig was done")
	assert_eq(ship.purse, SalvageSystem.TREASURE_GOLD)
	assert_eq(ship.cell(), WRECK_STOP, "worked from the reference stop")
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG).size(), 1)
	assert_eq(_cancelled(events).size(), 0)


func test_work_total_ticks_follow_the_plan_boat_and_walk() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.run_until_work_done(v, ship, 1)
	var guard: int = 0
	while ship.action_kind != Ship.ActionKind.SALVAGE and guard < 600:
		v.step()
		guard += 1
	assert_eq(ship.action_total_ticks, SimConstants.salvage_ticks(ship.work.boat_tiles))
	assert_eq(ship.action_landing, ship.work.stop)
	var t: Voyage = _voyage()
	var digger: Ship = SimHelpers.put(t, 1, CLOSE_CELL)
	SimHelpers.order_work(t, digger, "treasure", 1)
	guard = 0
	while digger.action_kind != Ship.ActionKind.DIG and guard < 600:
		t.step()
		guard += 1
	assert_eq(digger.action_total_ticks,
		SimConstants.dig_ticks(digger.work.walk_tiles, digger.work.boat_tiles))
	assert_eq(digger.action_tile, Vector2i(10, 6))


func test_row_and_walk_are_slower_than_sailing() -> void:
	var row_speed: float = float(SimConstants.TICKS_PER_SECOND) / float(SimConstants.ROW_TICKS_PER_TILE)
	var walk_speed: float = float(SimConstants.TICKS_PER_SECOND) / float(SimConstants.WALK_TICKS_PER_TILE)
	assert_eq(row_speed, 2.0)
	assert_eq(walk_speed, 1.0)
	assert_lt(row_speed, ShipClass.speed(ShipClass.Kind.SLOOP))
	assert_lt(row_speed, ShipClass.speed(ShipClass.Kind.GALLEON))
	assert_lt(walk_speed, row_speed)


func test_dig_tick_examples_220_and_460() -> void:
	assert_eq(SimConstants.dig_ticks(3, 2), 220)
	assert_eq(SimConstants.dig_ticks(8, 4), 460)
	assert_eq(SimConstants.salvage_ticks(1), 80)
	assert_eq(SimConstants.fetch_ticks(2, 1), 140)


func test_gone_site_cancels_plan_stops_ship_and_emits_event() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	SimHelpers.order_work(v, ship, "crate", 0)
	SimHelpers.step_n(v, 20)
	assert_false(ship.is_stopped())
	var at: Vector2 = ship.position
	v.get_state().crates[0].respawn_at = 5000  # taken by someone else
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var cancelled: Array[GameEvent] = _cancelled(events)
	assert_eq(cancelled.size(), 1)
	assert_eq(cancelled[0].data["reason"], "gone")
	assert_eq(cancelled[0].data["ship_id"], ship.id)
	assert_null(ship.work)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_true(ship.is_stopped(), "the ship stops where it is")
	assert_eq(ship.position, at, "it did not move this tick")


func test_forgotten_treasure_cancels_the_order() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	SimHelpers.order_work(v, ship, "treasure", 1)
	SimHelpers.step_n(v, 10)
	assert_not_null(ship.work)
	v.get_state().get_captain(1).known_treasure.clear()  # respawned: every captain forgets it
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_cancelled(events).size(), 1)
	assert_null(ship.work)
	assert_true(ship.is_stopped())
	# A dug spot is gone too.
	var w: Voyage = _voyage()
	var digger: Ship = SimHelpers.put(w, 1, FAR_CELL)
	SimHelpers.order_work(w, digger, "treasure", 1)
	SimHelpers.step_n(w, 5)
	w.get_state().treasure[0].dug = true
	w.get_state().treasure[0].respawn_at = 9000
	assert_eq(_cancelled(SimHelpers.run_events(w, 1)).size(), 1)


func test_two_ships_share_a_wreck_lower_id_first() -> void:
	var v: Voyage = _voyage()
	v.get_state().wrecks[0].cargo = ["wood", "fish"] as Array[String]
	var a: Ship = SimHelpers.put(v, 1, WRECK_STOP)
	var b: Ship = SimHelpers.put(v, 2, WRECK_STOP)
	a.cargo = ["fish", "fish"] as Array[String]  # one free slot: takes "wood"
	SimHelpers.order_work(v, a, "wreck", 1)
	SimHelpers.order_work(v, b, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 81)
	var done: Array[GameEvent] = SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED)
	assert_eq(done.size(), 2)
	assert_eq(done[0].data["ship_id"], a.id, "the lower ship id completes first")
	assert_eq(a.cargo, ["fish", "fish", "wood"] as Array[String])
	assert_eq(b.cargo, ["fish"] as Array[String], "the other sees what is left")
	assert_eq(a.purse + b.purse, 2)


func test_leaving_the_stop_resets_progress() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, WRECK_STOP)
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 30)
	assert_eq(ship.action_progress_ticks, 30)
	ship.position += Vector2(1.0, 0.0)  # nudged off the stop cell (the plan stays)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(ship.action_progress_ticks, 0)
	assert_not_null(ship.work, "the order is still on")
	ship.position -= Vector2(1.0, 0.0)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_progress_ticks, 1, "started over")


func test_hold_filling_en_route_is_refused_only_on_arrival() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	SimHelpers.order_work(v, ship, "crate", 0)
	SimHelpers.step_n(v, 2)
	v.drain_events()
	assert_not_null(ship.work)
	ship.cargo = ["fish", "fish", "fish"] as Array[String]
	var cancelled: Array[GameEvent] = []
	var sailed_ticks: int = 0
	for i: int in 3000:
		v.step()
		var events: Array[GameEvent] = v.drain_events()
		cancelled.append_array(_cancelled(events))
		if ship.work != null:
			sailed_ticks += 1
		if not cancelled.is_empty():
			break
	assert_gt(sailed_ticks, 20, "kept sailing with a full hold")
	assert_eq(cancelled.size(), 1)
	assert_eq(cancelled[0].data["reason"], "no_space")
	assert_eq(ship.cell(), CRATE_STOP, "refused at the stop")


func test_full_hold_at_order_time_is_refused_at_once() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	ship.cargo = ["fish", "fish", "fish"] as Array[String]
	SimHelpers.order_work(v, ship, "crate", 0)
	v.step()
	var events: Array[GameEvent] = v.drain_events()
	assert_eq(_cancelled(events).size(), 1)
	assert_null(ship.work)


func test_dig_with_a_full_hold_still_works() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, WRECK_STOP)
	ship.cargo = ["wood", "wood", "fish"] as Array[String]
	SimHelpers.order_work(v, ship, "treasure", 1)
	var events: Array[GameEvent] = SimHelpers.run_until_work_done(v, ship, 600)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG).size(), 1)
	assert_eq(_cancelled(events).size(), 0)


func test_gold_only_wreck_is_salvaged_with_a_full_hold() -> void:
	var v: Voyage = _voyage()
	v.get_state().wrecks[0].cargo = [] as Array[String]
	var ship: Ship = SimHelpers.put(v, 1, WRECK_STOP)
	ship.cargo = ["wood", "wood", "fish"] as Array[String]
	SimHelpers.order_work(v, ship, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_until_work_done(v, ship, 600)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 1)
	assert_eq(ship.purse, 2)
	assert_eq(_cancelled(events).size(), 0)


func test_sail_to_claim_and_cancel_and_drench_clear_the_plan() -> void:
	var cases: Array[String] = ["sail", "claim", "cancel", "drench"]
	for kind: String in cases:
		var v: Voyage = _voyage()
		var harbour := IslandSite.new()
		harbour.id = 5
		harbour.harbour = true
		harbour.dock = Vector2i(17, 12)
		harbour.tiles = [Vector2i(18, 12)] as Array[Vector2i]
		v.get_state().map.islands.append(harbour)
		v.get_state().map.set_kind(Vector2i(18, 12), TileKind.Kind.SAND)
		v.get_state().claims.append(IslandClaim.new())
		v.get_state().claims[0].island_id = 5
		var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
		SimHelpers.order_work(v, ship, "wreck", 1)
		SimHelpers.step_n(v, 2)
		assert_not_null(ship.work, "%s: plan set first" % kind)
		match kind:
			"sail":
				v.submit(SimHelpers.sail(v, 1, v.get_state().tick, Vector2i(2, 12)))
			"claim":
				v.submit(SimHelpers.claim(v, 1, v.get_state().tick, 5))
			"cancel":
				var c := CancelCommand.new()
				c.captain_id = 1
				c.ship_id = ship.id
				c.tick = v.get_state().tick
				v.submit(c)
			"drench":
				for i: int in 4:
					PaintRules.apply_hit(ship, 2, [] as Array[GameEvent], v.get_state().tick)
		SimHelpers.step_n(v, 1)
		assert_null(ship.work, "%s clears the plan" % kind)
		assert_ne(ship.order_kind, Ship.OrderKind.WORK, kind)


func test_target_and_buy_ship_keep_the_plan() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	SimHelpers.put(v, 2, Vector2i(4, 2))  # a rival in sight
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 2)
	var plan: WorkPlan = ship.work
	assert_not_null(plan)
	var t := TargetCommand.new()
	t.captain_id = 1
	t.ship_id = ship.id
	t.tick = v.get_state().tick
	t.target_kind = TargetCommand.KIND_SHIP
	t.target_id = v.get_state().get_captain(2).id + 2
	v.submit(t)
	var buy := BuyShipCommand.new()
	buy.captain_id = 1
	buy.ship_id = ship.id
	buy.tick = v.get_state().tick
	v.submit(buy)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_rejections(events), ["not_at_own_harbour"], "the target was accepted")
	assert_eq(ship.target_kind, TargetCommand.KIND_SHIP)
	assert_eq(ship.work, plan, "both commands keep the same plan")
	assert_eq(ship.order_kind, Ship.OrderKind.WORK)


func test_arrival_keeps_a_work_order() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	SimHelpers.order_work(v, ship, "wreck", 1)
	var guard: int = 0
	while not (ship.is_stopped() and ship.cell() == WRECK_STOP) and guard < 1500:
		v.step()
		guard += 1
	assert_eq(ship.cell(), WRECK_STOP)
	assert_eq(ship.order_kind, Ship.OrderKind.WORK, "arrival clears a sail order only")
	assert_not_null(ship.work)
	assert_eq(ship.action_kind, Ship.ActionKind.SALVAGE)


func test_work_events_are_deterministic_for_the_same_commands() -> void:
	var hashes: Array[String] = []
	for i: int in 2:
		var v: Voyage = _voyage()
		SimHelpers.put(v, 1, CLOSE_CELL)
		v.submit(SimHelpers.work(v, 1, 0, "wreck", 1))
		v.submit(SimHelpers.work(v, 2, 0, "crate", 0))
		v.submit(SimHelpers.work(v, 1, 700, "treasure", 1))
		v.run_until_end()
		hashes.append(StateHash.of(v.get_state().to_dict()))
	assert_eq(hashes[0], hashes[1])
