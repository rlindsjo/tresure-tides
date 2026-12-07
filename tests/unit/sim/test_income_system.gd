extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP


func _owned(owner: int, next_tick: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 0)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 0), Vector2i(5, 1))] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP] as Array[int])
	v.get_state().next_merchant_tick = 1000000  # these tests count island income only
	v.get_state().claims[0].owner = owner
	v.get_state().claims[0].next_income_tick = next_tick
	return v


func test_owner_is_paid_one_gold_every_400_ticks_to_the_tick() -> void:
	var v: Voyage = _owned(1, 400)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 400)  # ticks 0..399
	assert_eq(v.get_state().get_captain(1).banked_gold, 0)
	events = SimHelpers.run_events(v, 1)  # tick 400
	var paid: Array[GameEvent] = SimHelpers.of_type(events, IncomeSystem.EVENT_ISLAND_INCOME)
	assert_eq(paid.size(), 1)
	assert_eq(paid[0].tick, 400)
	assert_eq(paid[0].data["captain_id"], 1)
	assert_eq(paid[0].data["island_id"], 1)
	assert_eq(v.get_state().get_captain(1).banked_gold, 1)
	assert_eq(v.get_state().claims[0].next_income_tick, 800)
	SimHelpers.step_n(v, 399)  # ticks 401..799
	assert_eq(v.get_state().get_captain(1).banked_gold, 1)
	SimHelpers.step_n(v, 1)
	assert_eq(v.get_state().get_captain(1).banked_gold, 2)


func test_income_goes_straight_to_the_bank_not_the_purse() -> void:
	var v: Voyage = _owned(1, 0)
	v.step()
	assert_eq(v.get_state().get_captain(1).banked_gold, 1)
	assert_eq(v.get_state().ships[0].purse, 0)


func test_unowned_island_pays_nothing() -> void:
	var v: Voyage = _owned(-1, -1)
	SimHelpers.step_n(v, 1000)
	assert_eq(v.get_state().get_captain(1).banked_gold, 0)


func test_first_payment_comes_twenty_seconds_after_the_claim() -> void:
	var v: Voyage = _owned(-1, -1)
	SimHelpers.put(v, 1, Vector2i(5, 1))
	v.submit(SimHelpers.claim(v, 1, 0, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 460)  # ticks 0..459
	var paid: Array[GameEvent] = SimHelpers.of_type(events, IncomeSystem.EVENT_ISLAND_INCOME)
	assert_eq(paid.size(), 1)
	assert_eq(paid[0].tick, 59 + 400)
