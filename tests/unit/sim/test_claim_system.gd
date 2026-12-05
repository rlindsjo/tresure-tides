extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const DOCK: Vector2i = Vector2i(5, 1)


func _voyage(seconds: float = 100.0) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[Vector2i(0, 0), Vector2i(0, 2)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 0), DOCK)] as Array[IslandSite]
	var plain := IslandSite.new()
	plain.id = 2
	plain.tiles = [Vector2i(9, 0)] as Array[Vector2i]
	m.islands.append(plain)
	return Voyage.create(m, 1, seconds, [SLOOP, SLOOP] as Array[int])


func test_only_harbour_islands_get_a_claim_record_starting_unowned() -> void:
	var s: VoyageState = _voyage().get_state()
	assert_eq(s.claims.size(), 1)
	assert_eq(s.claims[0].island_id, 1)
	assert_eq(s.claims[0].owner, -1)
	assert_eq(s.claims[0].next_income_tick, -1)


func test_claim_takes_exactly_sixty_ticks_stopped_on_the_dock() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, DOCK)
	v.submit(SimHelpers.claim(1, 0, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 59)
	assert_eq(v.get_state().claims[0].owner, -1)
	assert_eq(ship.action_kind, Ship.ActionKind.CLAIM)
	assert_eq(ship.action_progress_ticks, 59)
	events = SimHelpers.run_events(v, 1)
	var claimed: Array[GameEvent] = SimHelpers.of_type(events, ClaimSystem.EVENT_ISLAND_CLAIMED)
	assert_eq(claimed.size(), 1)
	assert_eq(claimed[0].tick, 59)
	assert_eq(claimed[0].data["captain_id"], 1)
	assert_eq(claimed[0].data["island_id"], 1)
	assert_eq(claimed[0].data["previous_owner"], -1)
	assert_eq(v.get_state().claims[0].owner, 1)
	assert_eq(v.get_state().claims[0].next_income_tick, 59 + 400)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)


func test_sailing_to_the_dock_then_claiming() -> void:
	var v: Voyage = _voyage()
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.claim(1, 0, 1))
	v.run_until_end()
	assert_eq(v.get_state().claims[0].owner, 1)


func test_claim_progress_is_lost_when_the_ship_is_pulled_off_the_dock() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, DOCK)
	v.submit(SimHelpers.claim(1, 0, 1))
	SimHelpers.step_n(v, 30)
	ship.path = [Vector2i(6, 1)] as Array[Vector2i]
	v.step()
	assert_eq(ship.action_progress_ticks, 0)
	assert_eq(v.get_state().claims[0].owner, -1)


func test_ship_sailing_to_the_dock_without_a_claim_order_claims_nothing() -> void:
	var v: Voyage = _voyage()
	SimHelpers.put(v, 1, DOCK)
	SimHelpers.step_n(v, 100)
	assert_eq(v.get_state().claims[0].owner, -1)


func test_claiming_ones_own_island_only_clears_the_order() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, DOCK)
	var claim: IslandClaim = v.get_state().claims[0]
	claim.owner = 1
	claim.next_income_tick = 123
	v.submit(SimHelpers.claim(1, 0, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	assert_eq(claim.owner, 1)
	assert_eq(claim.next_income_tick, 123)
	assert_eq(SimHelpers.of_type(events, ClaimSystem.EVENT_ISLAND_CLAIMED).size(), 0)


func test_claim_command_for_a_plain_island_is_rejected() -> void:
	var v: Voyage = _voyage()
	v.submit(SimHelpers.claim(1, 0, 2))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED).size(), 1)


func test_rival_takes_the_island_in_sixty_ticks_and_restarts_the_income_clock() -> void:
	var v: Voyage = _voyage()
	SimHelpers.put(v, 1, DOCK)
	v.submit(SimHelpers.claim(1, 0, 1))
	SimHelpers.run_events(v, 500)  # captain 1 owns from tick 59 and was paid at tick 459
	assert_eq(v.get_state().get_captain(1).banked_gold, 1)
	SimHelpers.put(v, 1, Vector2i(0, 0))
	SimHelpers.put(v, 2, DOCK)
	v.submit(SimHelpers.claim(2, 500, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)  # ticks 500..559
	var claimed: Array[GameEvent] = SimHelpers.of_type(events, ClaimSystem.EVENT_ISLAND_CLAIMED)
	assert_eq(claimed.size(), 1)
	assert_eq(claimed[0].tick, 559)
	assert_eq(claimed[0].data["previous_owner"], 1)
	assert_eq(v.get_state().claims[0].owner, 2)
	assert_eq(v.get_state().claims[0].next_income_tick, 959)
	# Captain 1's next payment (tick 859) never comes; captain 2 is paid at 959.
	events = SimHelpers.run_events(v, 500)  # ticks 560..1059
	var income: Array[GameEvent] = SimHelpers.of_type(events, IncomeSystem.EVENT_ISLAND_INCOME)
	assert_eq(income.size(), 1)
	assert_eq(income[0].tick, 959)
	assert_eq(income[0].data["captain_id"], 2)
	assert_eq(v.get_state().get_captain(1).banked_gold, 1)
	assert_eq(v.get_state().get_captain(2).banked_gold, 1)


func test_two_rivals_finishing_on_the_same_tick_resolve_by_captain_id() -> void:
	var v: Voyage = _voyage()
	SimHelpers.put(v, 1, DOCK)
	SimHelpers.put(v, 2, DOCK)
	v.submit(SimHelpers.claim(1, 0, 1))
	v.submit(SimHelpers.claim(2, 0, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	var claimed: Array[GameEvent] = SimHelpers.of_type(events, ClaimSystem.EVENT_ISLAND_CLAIMED)
	assert_eq(claimed.size(), 2)
	assert_eq(claimed[0].data["captain_id"], 1)
	assert_eq(claimed[1].data["previous_owner"], 1, "the higher id finishes second and wins")
	assert_eq(v.get_state().claims[0].owner, 2)


func test_claim_waits_while_the_ship_is_busy_salvaging() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 0)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 0), DOCK)] as Array[IslandSite]
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(6, 1), [] as Array[String], 1)] as Array[WreckSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP] as Array[int])
	SimHelpers.put(v, 1, DOCK)
	v.submit(SimHelpers.claim(1, 0, 1))
	SimHelpers.step_n(v, 60)  # salvage first (action in progress is not interrupted)
	assert_eq(v.get_state().ships[0].purse, 1)
	assert_eq(v.get_state().claims[0].owner, -1)
	SimHelpers.step_n(v, 60)
	assert_eq(v.get_state().claims[0].owner, 1)
