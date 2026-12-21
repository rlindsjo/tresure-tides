extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const WRECK_CELL: Vector2i = Vector2i(5, 1)


func _voyage(wrecks: Array[WreckSite], spots: Array[TreasureSite] = [] as Array[TreasureSite],
		docks: Array[Vector2i] = [Vector2i(0, 1)] as Array[Vector2i],
		classes: Array[int] = [SLOOP]) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), docks)
	m.wrecks = wrecks
	m.treasure_spots = spots
	return SimHelpers.quiet(Voyage.create(m, 1, 60.0, classes))


func _one_wreck(cargo: Array[String], gold: int = 0, piece: bool = false) -> Voyage:
	return _voyage([SimHelpers.wreck_site(1, WRECK_CELL, cargo, gold, piece)] as Array[WreckSite])


func _plan_for(v: Voyage) -> WorkPlan:
	var p := WorkPlan.new()
	p.site_kind = "wreck"
	p.site_id = 1
	p.stop = WRECK_CELL
	p.beach = Vector2i(5, 0)
	p.boat_tiles = 1
	return p


## Events other than the port-safety recovery that every long run now includes.
func _without_port_safety(events: Array[GameEvent]) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for e: GameEvent in events:
		if e.type != PortSafety.EVENT_PORT_SAFETY_CHANGED:
			out.append(e)
	return out


func test_state_starts_with_every_wreck_and_treasure_spot_intact() -> void:
	var v: Voyage = _voyage([SimHelpers.wreck_site(3, WRECK_CELL, ["wood"] as Array[String], 2),
		SimHelpers.wreck_site(1, Vector2i(8, 1), [] as Array[String], 1)] as Array[WreckSite],
		[SimHelpers.treasure_site(2, Vector2i(9, 0), Vector2i(9, 1))] as Array[TreasureSite])
	var s: VoyageState = v.get_state()
	assert_eq(s.wrecks.size(), 2)
	assert_eq(s.wrecks[0].id, 1, "sorted by id")
	assert_eq(s.wrecks[1].gold, 2)
	assert_eq(s.treasure.size(), 1)
	assert_false(s.treasure[0].dug)


func test_beached_wreck_salvage_takes_work_ticks_and_keeps_what_does_not_fit() -> void:
	# The wreck lies on tile (5,0); the ship works it from its landing (5,1).
	var wreck: WreckSite = SimHelpers.wreck_site(1, Vector2i(5, 0),
		["wood", "fish", "wood"] as Array[String], 2, false, WRECK_CELL)
	var v: Voyage = _voyage([wreck] as Array[WreckSite])
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	ship.cargo = ["fish", "fish"] as Array[String]  # one free slot
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_kind, Ship.ActionKind.SALVAGE)
	assert_eq(ship.action_total_ticks, SalvageSystem.WORK_TICKS)
	assert_eq(ship.action_landing, WRECK_CELL)
	assert_eq(ship.action_tile, Vector2i(5, 0), "the boat goes to the wreck tile")
	SimHelpers.step_n(v, 58)
	assert_eq(ship.purse, 0)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 1)
	assert_eq(ship.purse, 2)
	assert_eq(ship.cargo, ["fish", "fish", "wood"] as Array[String])
	assert_eq(v.get_state().wrecks[0].cargo, ["fish", "wood"] as Array[String])
	assert_eq(ship.action_total_ticks, 0)
	assert_eq(ship.action_landing, Ship.NO_CELL)
	assert_eq(ship.action_tile, Ship.NO_CELL)


func test_stopped_ship_on_the_landing_finishes_on_the_sixtieth_tick() -> void:
	var v: Voyage = _one_wreck(["wood", "fish"] as Array[String], 2)
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	SimHelpers.order_work(v, ship, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 59)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 0)
	assert_eq(ship.purse, 0)
	assert_eq(ship.action_progress_ticks, 59)
	events = SimHelpers.run_events(v, 1)
	var done: Array[GameEvent] = SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED)
	assert_eq(done.size(), 1)
	assert_eq(done[0].tick, 59)
	assert_eq(ship.purse, 2)
	assert_eq(ship.cargo, ["wood", "fish"] as Array[String])
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(v.get_state().wrecks.size(), 0)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_EMPTIED).size(), 1)


func test_ship_one_cell_off_the_stop_does_not_salvage() -> void:
	var v: Voyage = _one_wreck(["wood"] as Array[String])
	for cell: Vector2i in [Vector2i(6, 1), Vector2i(6, 2), Vector2i(7, 1)]:
		var ship: Ship = SimHelpers.put(v, 1, cell)
		ship.work = _plan_for(v)  # a plan whose stop is elsewhere
		ship.order_kind = Ship.OrderKind.WORK
		SimHelpers.step_n(v, 100)
		assert_true(ship.cargo.is_empty(), "no salvage from %s" % cell)
	assert_eq(v.get_state().wrecks.size(), 1)


func test_sailing_past_a_wreck_landing_does_not_salvage() -> void:
	var v: Voyage = _one_wreck(["wood"] as Array[String])
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(10, 1)))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 200)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 0)
	assert_eq(v.get_state().wrecks.size(), 1)


func test_returning_to_the_landing_restarts_the_salvage_at_zero() -> void:
	var v: Voyage = _voyage([SimHelpers.wreck_site(1, Vector2i(6, 1), ["wood"] as Array[String])] as Array[WreckSite])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(6, 1))
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 30)
	assert_eq(ship.action_progress_ticks, 30)
	ship.path = [Vector2i(7, 1)] as Array[Vector2i]
	v.step()
	assert_false(ship.is_stopped())
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(ship.action_progress_ticks, 0)
	var guard: int = 0
	while not ship.is_stopped():
		v.step()
		guard += 1
		assert_lt(guard, 40)
	SimHelpers.step_n(v, 10)  # stopped one cell off the landing: no work
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	ship.path = [Vector2i(6, 1)] as Array[Vector2i]
	guard = 0
	while not ship.is_stopped():
		v.step()
		guard += 1
		assert_lt(guard, 40)
	# The first stopped tick counted 1; 58 more is still short, one more completes.
	assert_eq(ship.action_progress_ticks, 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 58)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 0)
	events = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 1)


func test_partial_salvage_leaves_the_rest_in_the_wreck() -> void:
	var v: Voyage = _one_wreck(["wood", "fish", "wood"] as Array[String], 1)
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	ship.cargo = ["fish", "fish"] as Array[String]  # one free slot
	SimHelpers.order_work(v, ship, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(ship.cargo, ["fish", "fish", "wood"] as Array[String])
	assert_eq(ship.purse, 1)
	var wreck: Wreck = v.get_state().wrecks[0]
	assert_eq(wreck.cargo, ["fish", "wood"] as Array[String])
	assert_eq(wreck.gold, 0)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_EMPTIED).size(), 0)


func test_wreck_with_unfittable_cargo_only_is_cancelled_with_no_space_and_no_progress() -> void:
	var v: Voyage = _one_wreck(["wood"] as Array[String])
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	ship.cargo = ["fish", "fish", "fish"] as Array[String]
	SimHelpers.order_work(v, ship, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 200)
	var cancelled: Array[GameEvent] = SimHelpers.of_type(events, WorkOrders.EVENT_WORK_CANCELLED)
	assert_eq(cancelled.size(), 1)
	assert_eq(cancelled[0].data["reason"], "no_space")
	assert_eq(_without_port_safety(events).size(), 1)
	assert_null(ship.work)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(ship.action_progress_ticks, 0)
	assert_eq(v.get_state().wrecks[0].cargo.size(), 1)
	# Freeing a slot and ordering again works it (a full 60 ticks completes it).
	ship.cargo.pop_back()
	SimHelpers.order_work(v, ship, "wreck", 1)
	events = SimHelpers.run_events(v, 60)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 1)
	assert_eq(v.get_state().wrecks.size(), 0)


func test_wreck_left_with_only_unfittable_cargo_is_not_salvaged_again() -> void:
	var v: Voyage = _one_wreck(["wood", "wood"] as Array[String], 1)
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	ship.cargo = ["fish", "fish"] as Array[String]
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.run_events(v, 60)  # takes gold and 1 wood
	assert_eq(ship.cargo.size(), 3)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 200)
	assert_eq(_without_port_safety(events).size(), 0)
	assert_eq(v.get_state().wrecks[0].cargo.size(), 1)


func test_map_piece_reveals_the_sea_nearest_unknown_spot_to_the_salvager_only() -> void:
	# A wall at x = 6 (rows 0 and 1) makes spot 1 (Euclid-nearer) far by sea.
	var rows: Array[String] = ["......#.....", "......#.....", "............"]
	var m: SeaMap = SimHelpers.map(rows, [Vector2i(0, 2), Vector2i(11, 2)] as Array[Vector2i])
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(4, 0), [] as Array[String], 0, true)] as Array[WreckSite]
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(8, 0), Vector2i(8, 0)),
		SimHelpers.treasure_site(2, Vector2i(0, 1), Vector2i(0, 1))] as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int]))
	SimHelpers.order_work(v, SimHelpers.put(v, 1, Vector2i(4, 0)), "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	var rev: Array[GameEvent] = SimHelpers.of_type(events, TreasureReveal.EVENT_TREASURE_REVEALED)
	assert_eq(rev.size(), 1)
	assert_eq(rev[0].data["captain_id"], 1)
	assert_eq(rev[0].data["spot_id"], 2)
	assert_eq(v.get_state().get_captain(1).known_treasure, [2] as Array[int])
	assert_true(v.get_state().get_captain(2).known_treasure.is_empty())
	assert_eq(v.get_state().wrecks.size(), 0, "the map piece was the only loot")


func test_map_piece_from_beached_wreck_reveals_nearest_spot() -> void:
	# The wreck lies on sand at (1,3); its landing is the open sea cell (1,1). Measured
	# from the sand tile every spot is unreachable by sea, from the landing the
	# nearer spot (id 2) is found.
	var rows: Array[String] = ["............", "............", "............", ".#..........",
		"............", "............"]
	var m: SeaMap = SimHelpers.map(rows, [Vector2i(0, 5)] as Array[Vector2i])
	var wreck: WreckSite = SimHelpers.wreck_site(1, Vector2i(1, 3), [] as Array[String], 0, true)
	wreck.landing = Vector2i(1, 1)
	m.wrecks = [wreck] as Array[WreckSite]
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(10, 3), Vector2i(10, 4)),
		SimHelpers.treasure_site(2, Vector2i(4, 3), Vector2i(4, 4))] as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	SimHelpers.order_work(v, SimHelpers.put(v, 1, Vector2i(1, 1)), "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	var rev: Array[GameEvent] = SimHelpers.of_type(events, TreasureReveal.EVENT_TREASURE_REVEALED)
	assert_eq(rev.size(), 1)
	assert_eq(rev[0].data["spot_id"], 2)
	assert_eq(v.get_state().get_captain(1).known_treasure, [2] as Array[int])


func test_equally_near_spots_reveal_the_lower_id() -> void:
	var v: Voyage = _voyage([SimHelpers.wreck_site(1, WRECK_CELL, [] as Array[String], 0, true)] as Array[WreckSite],
		[SimHelpers.treasure_site(7, Vector2i(3, 0), Vector2i(3, 1)),
		SimHelpers.treasure_site(4, Vector2i(7, 0), Vector2i(7, 1))] as Array[TreasureSite])
	SimHelpers.order_work(v, SimHelpers.put(v, 1, WRECK_CELL), "wreck", 1)
	SimHelpers.step_n(v, 60)
	assert_eq(v.get_state().get_captain(1).known_treasure, [4] as Array[int])


func test_map_piece_skips_spots_already_known_or_dug() -> void:
	var spots: Array[TreasureSite] = [SimHelpers.treasure_site(1, Vector2i(4, 0), Vector2i(4, 1)),
		SimHelpers.treasure_site(2, Vector2i(6, 0), Vector2i(6, 1)),
		SimHelpers.treasure_site(3, Vector2i(10, 0), Vector2i(10, 1))]
	var v: Voyage = _voyage([SimHelpers.wreck_site(1, WRECK_CELL, [] as Array[String], 0, true)] as Array[WreckSite], spots)
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	v.get_state().treasure[1].dug = true
	v.get_state().treasure[1].respawn_at = 1000
	SimHelpers.order_work(v, SimHelpers.put(v, 1, WRECK_CELL), "wreck", 1)
	SimHelpers.step_n(v, 60)
	assert_eq(v.get_state().get_captain(1).known_treasure, [1, 3] as Array[int])


func test_map_piece_is_consumed_even_when_no_spot_is_left() -> void:
	var v: Voyage = _one_wreck(["wood"] as Array[String], 0, true)
	SimHelpers.order_work(v, SimHelpers.put(v, 1, WRECK_CELL), "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(SimHelpers.of_type(events, TreasureReveal.EVENT_TREASURE_REVEALED).size(), 0)
	assert_eq(v.get_state().wrecks.size(), 0)


func test_contested_wreck_lower_id_completes_first_and_takes_what_fits() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _voyage([SimHelpers.wreck_site(1, WRECK_CELL, ["wood", "fish", "wood"] as Array[String], 2)] as Array[WreckSite],
		[] as Array[TreasureSite], docks, [SLOOP, SLOOP] as Array[int])
	var s1: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	var s2: Ship = SimHelpers.put(v, 2, WRECK_CELL)
	s1.cargo = ["fish"] as Array[String]  # two free slots
	SimHelpers.order_work(v, s1, "wreck", 1)
	SimHelpers.order_work(v, s2, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	var done: Array[GameEvent] = SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED)
	assert_eq(done.size(), 2)
	assert_eq(done[0].data["captain_id"], 1)
	assert_eq(s1.cargo, ["fish", "wood", "fish"] as Array[String])
	assert_eq(s1.purse, 2)
	assert_eq(s2.cargo, ["wood"] as Array[String])
	assert_eq(s2.purse, 0)
	assert_eq(v.get_state().wrecks.size(), 0)


func test_ship_whose_wreck_was_emptied_by_a_rival_is_cancelled_with_gone() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _voyage([SimHelpers.wreck_site(1, WRECK_CELL, ["wood"] as Array[String])] as Array[WreckSite],
		[] as Array[TreasureSite], docks, [SLOOP, SLOOP] as Array[int])
	var s1: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	var s2: Ship = SimHelpers.put(v, 2, WRECK_CELL)
	SimHelpers.order_work(v, s1, "wreck", 1)
	SimHelpers.order_work(v, s2, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 61)
	assert_eq(s1.cargo.size(), 1)
	assert_true(s2.cargo.is_empty())
	assert_eq(s2.action_kind, Ship.ActionKind.NONE)
	assert_null(s2.work)
	var cancelled: Array[GameEvent] = SimHelpers.of_type(events, WorkOrders.EVENT_WORK_CANCELLED)
	assert_eq(cancelled.size(), 1)
	assert_eq(cancelled[0].data["ship_id"], s2.id)
	assert_eq(cancelled[0].data["reason"], "gone")


func test_dig_gives_five_gold_after_sixty_ticks_for_a_known_spot() -> void:
	var v: Voyage = _voyage([] as Array[WreckSite],
		[SimHelpers.treasure_site(1, Vector2i(8, 0), Vector2i(8, 1))] as Array[TreasureSite])
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(8, 1))  # the access (landing) cell
	SimHelpers.order_work(v, ship, "treasure", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 59)
	assert_eq(ship.purse, 0)
	assert_eq(ship.action_kind, Ship.ActionKind.DIG)
	assert_eq(ship.action_tile, Vector2i(8, 0), "the crew goes to the treasure tile")
	events = SimHelpers.run_events(v, 1)
	assert_eq(ship.purse, 5)
	assert_true(v.get_state().treasure[0].dug)
	var dug: Array[GameEvent] = SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG)
	assert_eq(dug.size(), 1)
	assert_eq(dug[0].tick, 59)
	# A dug spot gives nothing more.
	SimHelpers.step_n(v, 100)
	assert_eq(ship.purse, 5)


func test_digging_an_unknown_spot_is_rejected_and_does_nothing() -> void:
	var v: Voyage = _voyage([] as Array[WreckSite],
		[SimHelpers.treasure_site(1, Vector2i(8, 0), Vector2i(8, 1))] as Array[TreasureSite])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(8, 1))
	SimHelpers.order_work(v, ship, "treasure", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 120)
	var rejected: Array[GameEvent] = SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], "not_known")
	assert_eq(ship.purse, 0)
	assert_false(v.get_state().treasure[0].dug)


func test_a_spot_known_to_a_rival_cannot_be_dug_by_an_unaware_captain() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _voyage([] as Array[WreckSite],
		[SimHelpers.treasure_site(1, Vector2i(8, 0), Vector2i(8, 1))] as Array[TreasureSite],
		docks, [SLOOP, SLOOP] as Array[int])
	v.get_state().get_captain(2).known_treasure = [1] as Array[int]
	var s1: Ship = SimHelpers.put(v, 1, Vector2i(8, 1))
	var s2: Ship = SimHelpers.put(v, 2, Vector2i(8, 1))
	SimHelpers.order_work(v, s1, "treasure", 1)
	SimHelpers.order_work(v, s2, "treasure", 1)
	SimHelpers.step_n(v, 60)
	assert_eq(s1.purse, 0)
	assert_eq(s2.purse, 5)


func test_a_ship_works_only_the_site_it_was_ordered_to_when_sites_share_a_stop() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(5, 0), [] as Array[String], 1, false,
		WRECK_CELL)] as Array[WreckSite]
	m.beach_crates = [SimHelpers.beach_crate_site(0, Vector2i(5, 2), WRECK_CELL)] \
		as Array[BeachCrateSite]
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(4, 0), WRECK_CELL)] \
		as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	SimHelpers.order_work(v, ship, "crate", 0)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.action_kind, Ship.ActionKind.FETCH)
	SimHelpers.step_n(v, 39)
	assert_eq(ship.cargo, ["wood"] as Array[String])
	assert_eq(ship.purse, 0, "the wreck was not salvaged")
	assert_false(v.get_state().treasure[0].dug)
	assert_eq(v.get_state().wrecks.size(), 1)
	SimHelpers.step_n(v, 100)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE, "the order is done: nothing else is worked")
	assert_eq(ship.purse, 0)


func test_the_ordered_wreck_is_worked_even_when_another_shares_its_landing() -> void:
	var v: Voyage = _voyage([
		SimHelpers.wreck_site(2, Vector2i(5, 0), [] as Array[String], 2, false, WRECK_CELL),
		SimHelpers.wreck_site(1, Vector2i(5, 2), [] as Array[String], 1, false, WRECK_CELL)] as Array[WreckSite])
	var ship: Ship = SimHelpers.put(v, 1, WRECK_CELL)
	SimHelpers.order_work(v, ship, "wreck", 2)
	SimHelpers.step_n(v, 60)
	assert_eq(ship.purse, 2)
	assert_eq(v.get_state().wrecks.size(), 1)
	assert_eq(v.get_state().wrecks[0].id, 1)


func test_two_captains_digging_the_same_spot_on_the_same_tick_lower_id_gets_it() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _voyage([] as Array[WreckSite],
		[SimHelpers.treasure_site(1, Vector2i(8, 0), Vector2i(8, 1))] as Array[TreasureSite],
		docks, [SLOOP, SLOOP] as Array[int])
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	v.get_state().get_captain(2).known_treasure = [1] as Array[int]
	var s1: Ship = SimHelpers.put(v, 1, Vector2i(8, 1))
	var s2: Ship = SimHelpers.put(v, 2, Vector2i(8, 1))
	SimHelpers.order_work(v, s1, "treasure", 1)
	SimHelpers.order_work(v, s2, "treasure", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG).size(), 1)
	assert_eq(s1.purse, 5)
	assert_eq(s2.purse, 0)
	assert_eq(s2.action_kind, Ship.ActionKind.NONE)
	assert_eq(s2.action_progress_ticks, 0)


func test_crate_respawning_under_a_ship_mid_salvage_can_fill_its_hold() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(6, 1), ["fish"] as Array[String], 0, false,
		Vector2i(5, 1))] as Array[WreckSite]
	m.crate_points = [Vector2i(5, 1)] as Array[Vector2i]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	v.get_state().crates[0].respawn_at = 30
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	ship.cargo = ["wood", "wood"] as Array[String]
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 30)
	assert_eq(ship.action_kind, Ship.ActionKind.SALVAGE)
	SimHelpers.run_events(v, 2)  # crate appears at tick 30 and is taken at tick 31
	assert_eq(ship.cargo.size(), 3)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE, "nothing left that fits: salvage stops")
	var events: Array[GameEvent] = SimHelpers.run_events(v, 100)
	assert_eq(SimHelpers.of_type(events, WorkOrders.EVENT_WORK_CANCELLED).size(), 1)
	assert_eq(_without_port_safety(events).size(), 1)
	assert_eq(v.get_state().wrecks[0].cargo.size(), 1)
